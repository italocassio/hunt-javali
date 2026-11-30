class_name PredatorPuppet
extends Node3D
## Client replica of one host predator (docs/plano_pantanal.md section 3, docs/arquitetura.md section 8.12).
## Mirrors src/boars/boar_puppet.gd: root + Visual + the same two HitZone of Predator, so the local hitscan
## meets the same boxes the host owns ("favor the shooter"). It decides nothing: pose and state come from the
## R_PREDATOR section of H_SNAPSHOT, interpolated by HuntReplica's clock with a fixed delay and never
## extrapolated; the death comes as EV_PREDATOR_DEATH and the grab as EV_HUNTER_HELD.
##
## Known limit of the protocol (reported by F3): the damage a CLIENT deals to a predator has no claim record of
## its own (C_SHOT carries boar ids only), so a client's shot shows its local feedback and does not reach the
## host. hit_by_local exists for that feedback and for the day the record is added to the contract.

## The local weapon hit one of the zones (local feedback / prediction only, see the note above).
signal hit_by_local(puppet: PredatorPuppet, hit: HitInfo)

const RING: int = 8                      # snapshot samples kept per predator
const FIELDS: int = 4                    # t_ms, x, z, yaw
const MIN_SAMPLE_GAP_MS: float = 0.5

var predator_id: int = -1
var kind: StringName = &""
var state: StringName = Ids.PS_SUBMERGED
var target_slot: int = NetCodec.NO_SLOT
var alive: bool = true

var _world: HuntWorld = null
var _visual: PredatorVisualBase = null
var _zones: Array[HitZone] = []
var _samples: PackedFloat64Array = PackedFloat64Array()
var _head: int = 0                       # next write index
var _count: int = 0
var _xz: Vector2 = Vector2.ZERO
var _yaw: float = 0.0


## `world` only needs get_height (the Y of the pose); null leaves the puppet on Y = 0.
func setup(p_id: int, p_kind: StringName, xz: Vector2, yaw: float, world: HuntWorld) -> void:
	predator_id = p_id
	kind = p_kind
	_world = world
	name = "PredatorPuppet_%d" % predator_id
	_samples.resize(RING * FIELDS)
	_xz = xz
	_yaw = yaw
	_build_visual()
	_zones = Predator.make_hit_zones(self, predator_id, kind)
	for hz: HitZone in _zones:
		hz.hit_received.connect(_on_hit_received)
	_apply_pose()


func get_xz() -> Vector2:
	return _xz


func get_yaw() -> float:
	return _yaw


func get_state() -> StringName:
	return state


## Centre of that HitZone in world space (the bot and the C_PREDATOR_HIT claim aim at it); INF = no such zone.
func get_zone_position(zone: StringName) -> Vector3:
	var hz: HitZone = get_node_or_null(Predator.HIT_ZONE_NODES.get(zone, ^"") as NodePath) as HitZone
	return hz.global_position if hz != null and hz.is_inside_tree() else Vector3.INF


## Local feedback of a hit this machine resolved (prediction): the flinch and the flesh sound of the weapon are
## the same the host will play. The damage itself is judged by the host (C_PREDATOR_HIT).
func play_hit(zone: StringName) -> void:
	if alive and _visual != null:
		_visual.play_hit(zone)


## One snapshot entry at host time t_ms. Older or repeated times are dropped (the state lane may reorder).
func push_sample(t_ms: float, xz: Vector2, yaw: float, st: StringName, slot: int) -> void:
	if not alive:
		return
	if st != state:
		state = st
		_apply_state()
	target_slot = slot
	if _count > 0 and t_ms <= _samples[_index(_count - 1) * FIELDS] + MIN_SAMPLE_GAP_MS:
		return
	var at: int = _head * FIELDS
	_samples[at] = t_ms
	_samples[at + 1] = xz.x
	_samples[at + 2] = xz.y
	_samples[at + 3] = yaw
	_head = (_head + 1) % RING
	_count = mini(_count + 1, RING)


## Rejoin (docs/multiplayer.md section 4.7.6): forgets the samples from before the drop and keeps the pose.
func clear_samples() -> void:
	_count = 0
	_head = 0


## Moves the puppet to the pose at host time render_t_ms. Holds the oldest / newest pose outside the buffer.
func update_pose(render_t_ms: float, _delta: float) -> void:
	if not alive:
		return
	if _count > 0:
		_sample_at(render_t_ms)
	_apply_pose()


## EV_PREDATOR_DEATH: final pose from the host, zones off, death animation and sound.
func die(xz: Vector2) -> void:
	if not alive:
		return
	alive = false
	_xz = xz
	_apply_pose()
	for hz: HitZone in _zones:
		hz.disable()
	if _visual != null:
		_visual.play_death()
	if Sfx.has_sound(Predator.SOUND_DEATH):
		Sfx.play_3d(Predator.SOUND_DEATH, global_position)
	GameEvents.predator_killed.emit(kind, global_position)


## The host says it bit someone: the bite sound and the attack pose, on every machine that can see it.
func play_attack() -> void:
	if not alive:
		return
	if _visual != null:
		_visual.play_attack()
	if Sfx.has_sound(Predator.SOUND_BITE):
		Sfx.play_3d(Predator.SOUND_BITE, global_position)


# --- Internals -----------------------------------------------------------------------------------

func _index(k: int) -> int:
	# k = 0 oldest .. _count - 1 newest
	return (_head - _count + k + RING) % RING


func _sample_at(t: float) -> void:
	var newest: int = _index(_count - 1) * FIELDS
	var oldest: int = _index(0) * FIELDS
	if t >= _samples[newest] or _count == 1:
		_set_from(newest, newest, 0.0)
		return
	if t <= _samples[oldest]:
		_set_from(oldest, oldest, 0.0)
		return
	for k: int in range(_count - 2, -1, -1):
		var a: int = _index(k) * FIELDS
		if _samples[a] <= t:
			var b: int = _index(k + 1) * FIELDS
			var span: float = _samples[b] - _samples[a]
			_set_from(a, b, (t - _samples[a]) / span if span > 0.0 else 1.0)
			return


func _set_from(a: int, b: int, f: float) -> void:
	_xz = Vector2(lerpf(_samples[a + 1], _samples[b + 1], f), lerpf(_samples[a + 2], _samples[b + 2], f))
	_yaw = lerp_angle(_samples[a + 3], _samples[b + 3], f)


func _apply_state() -> void:
	if _visual == null:
		return
	_visual.set_state(state)
	_visual.set_submersion(_submersion_for(state))
	if state == Ids.PS_HOLD:
		_visual.play_attack()


## Same reading of the states as Predator (docs/arquitetura.md section 7.14).
func _submersion_for(st: StringName) -> float:
	match st:
		Ids.PS_BASKING:
			return Predator.SUB_BASKING
		Ids.PS_STALK:
			return Predator.SUB_STALK
		Ids.PS_LUNGE, Ids.PS_HOLD:
			return Predator.SUB_LUNGE
		_:
			return Predator.SUB_SUBMERGED


## Origin on the waterline inside a body, on the ground outside it: get_water_depth_at is metres of water over
## the terrain, so ground + depth is the surface (cosmetic; the host owns the real pose).
func _apply_pose() -> void:
	var y: float = 0.0
	if _world != null:
		y = _world.get_height(_xz.x, _xz.y) + _world.get_water_depth_at(_xz.x, _xz.y)
	position = Vector3(_xz.x, y, _xz.y)
	basis = Basis.from_euler(Vector3(0.0, _yaw, 0.0))


func _build_visual() -> void:
	var node: Node = AssetLoader.instantiate(ScenePaths.predator_visual(kind))
	_visual = node as PredatorVisualBase
	if _visual == null:
		if node != null:
			node.free()
		_visual = PredatorVisualBase.create_fallback(kind)
	_visual.name = "Visual"
	_visual.setup(kind)
	add_child(_visual)
	_apply_state()


func _on_hit_received(hit: HitInfo) -> void:
	if alive:
		hit_by_local.emit(self, hit)
