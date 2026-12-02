class_name Critter
extends Node3D
## One protected animal of the Pantanal (docs/plano_pantanal.md F5): capybara, jabiru or marsh deer. It never fights.
## It strolls around its birth spot, is startled by the local hunter and, when SHOT, charges a fine and runs off the map.
## It cannot be killed: no health, no carcass, no kill. The punishment is money, not a body on the ground.
##
## No physics body (R2, docs/arquitetura.md section 8.6): XZ is integrated by hand, Y = HuntWorld.get_height, and the
## only presence it has in the world are the two HitZone children (head and body), built from
## CritterVisualBase.hit_zones. Runs in _process and allocates nothing per frame (docs/arquitetura.md section 13.1).
##
## Runs on EVERY machine and is never on the wire: the fine is the local hunter's money, judged here.
## Every balance number comes from data/wildlife.json (Data.get_critter_def and Data.get_wildlife).
##
## States:
##   idle   standing for pause_min_s..pause_max_s (grazing, preening)
##   walk   walking to a point drawn inside wander_radius_m of its home, at walk_speed_mps
##   flee   running away from the local hunter at flee_speed_mps for flee_s. Started by the hunter coming closer than
##          flee_radius_m (then it goes back to wandering) or by a shot (then it LEAVES the map when the flight ends)

## The first HitZone hit: the manager forwards it as a fine. Emitted once per animal, whatever the number of pellets.
signal shot(critter: Critter)
## The animal ran its whole flight after the shot and was removed from the scene.
signal departed(critter: Critter)

const STATE_IDLE: StringName = &"idle"
const STATE_WALK: StringName = &"walk"
const STATE_FLEE: StringName = &"flee"

const HIT_ZONE_NODES: Dictionary = {&"head": ^"HitHead", &"body": ^"HitBody"}

# Not balance (look and steering of a stroll): how fast it turns, when it counts as arrived, how far ahead it probes.
const TURN_RATE_DEG_S: float = 240.0
const FLEE_TURN_MULT: float = 2.0
const ARRIVE_M: float = 0.5
const PROBE_AHEAD_M: float = 2.5
const WALK_TIMEOUT_MULT: float = 2.5
const WALK_TIMEOUT_SLACK_S: float = 3.0
const PROBE_ANGLES_DEG: PackedFloat32Array = [0.0, 40.0, -40.0, 80.0, -80.0, 130.0, -130.0]

var critter_id: int = -1
var species: StringName = &""
var state: StringName = STATE_IDLE

var _world: HuntWorld = null
var _ground: WildlifeGround = null
var _home: Vector2 = Vector2.ZERO
var _xz: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _visual: CritterVisualBase = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Data (cached, typed).
var _fine_money: int = 0
var _walk_speed: float = 0.0
var _flee_speed: float = 0.0
var _flee_radius: float = 0.0
var _flee_s: float = 0.0
var _wander_radius: float = 0.0
var _pause_min: float = 0.0
var _pause_max: float = 0.0
var _flees_flying: bool = false           # takes off when it flees: the HitZones are off from then on (jabiru)
var _call_sound: StringName = &""
var _call_min: float = 0.0
var _call_max: float = 0.0
var _tries: int = 1
var _startle_cooldown: float = 0.0

# State.
var _pause_left: float = 0.0
var _walk_left: float = 0.0
var _flee_left: float = 0.0
var _call_left: float = 0.0
var _cooldown_left: float = 0.0           # after a flight it cannot be startled again until this runs out
var _target: Vector2 = Vector2.ZERO
var _threat: Vector2 = Vector2.ZERO       # where the hunter was the last time it was seen (flee runs from this)
var _shot: bool = false                   # a HitZone was hit: the fine is charged, the zones are off
var _leaving: bool = false                # the current flight ends with the animal leaving the map
var _departed: bool = false


## `ground` decides where it may stand, `home_xz` is its birth spot and the centre of its stroll, `rng_seed` makes its
## own draws (pauses, stroll points) independent of every other stream of the hunt.
func setup(p_id: int, p_species: StringName, world: HuntWorld, ground: WildlifeGround, home_xz: Vector2,
		rng_seed: int) -> void:
	critter_id = p_id
	species = p_species
	_world = world
	_ground = ground
	_home = home_xz
	_xz = home_xz
	_rng.seed = rng_seed
	name = "Critter_%d" % critter_id
	_read_data(Data.get_critter_def(species), Data.get_wildlife())
	_yaw = _rng.randf_range(0.0, TAU)
	_threat = _xz - Steering.dir_from_yaw(_yaw)
	_pause_left = _roll_pause()
	_call_left = _roll_call()
	_build_visual()
	_build_hit_zones()
	_apply_pose()


func get_state() -> StringName:
	return state


func get_xz() -> Vector2:
	return _xz


func get_yaw() -> float:
	return _yaw


func get_home() -> Vector2:
	return _home


func get_fine_money() -> int:
	return _fine_money


## true after a HitZone was hit (the fine was charged once).
func was_shot() -> bool:
	return _shot


## true once it ran off and was removed.
func has_departed() -> bool:
	return _departed


func get_hit_zone(zone: StringName) -> HitZone:
	if not HIT_ZONE_NODES.has(zone):
		return null
	return get_node_or_null(HIT_ZONE_NODES[zone] as NodePath) as HitZone


## Seconds of flight left (0 when it is not fleeing).
func get_flee_left_s() -> float:
	return _flee_left if state == STATE_FLEE else 0.0


# --- Frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


## One step of the machine. Public so a test can drive the clock without frames.
func tick(delta: float) -> void:
	if _departed or _world == null or delta <= 0.0:
		return
	var before: Vector2 = _xz
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_sense()
	match state:
		STATE_IDLE:
			_tick_idle(delta)
		STATE_WALK:
			_tick_walk(delta)
		STATE_FLEE:
			_tick_flee(delta)
	if _departed:
		return
	_tick_call(delta)
	_apply_pose()
	if _visual != null:
		_visual.set_locomotion(_xz.distance_to(before) / delta)


## The local hunter is the only one that startles it (the fine is his, and the animal runs on his machine).
func _sense() -> void:
	var hunter: PlayerBase = _world.get_player()
	if hunter == null or not is_instance_valid(hunter) or not hunter.is_inside_tree() or not hunter.is_alive():
		return
	var at: Vector3 = hunter.global_position
	_threat = Vector2(at.x, at.z)
	if state != STATE_FLEE and _cooldown_left <= 0.0 and _xz.distance_squared_to(_threat) <= _flee_radius * _flee_radius:
		_begin_flee(false)


func _tick_idle(delta: float) -> void:
	_pause_left -= delta
	if _pause_left <= 0.0:
		_begin_walk()


func _begin_walk() -> void:
	for i: int in _tries:
		var p: Vector2 = _home + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * sqrt(_rng.randf()) * _wander_radius
		if _ground.is_walkable(p) and p.distance_to(_xz) > ARRIVE_M:
			_target = p
			_walk_left = p.distance_to(_xz) / maxf(_walk_speed, 0.01) * WALK_TIMEOUT_MULT + WALK_TIMEOUT_SLACK_S
			state = STATE_WALK
			return
	_enter_idle()   # nowhere to go this time: stand a while longer


func _enter_idle() -> void:
	state = STATE_IDLE
	_pause_left = _roll_pause()


func _tick_walk(delta: float) -> void:
	_walk_left -= delta
	var to: Vector2 = _target - _xz
	if to.length() <= maxf(ARRIVE_M, _walk_speed * delta) or _walk_left <= 0.0:
		_enter_idle()
		return
	_face(to, delta, 1.0)
	if not _advance(_walk_speed, delta):
		_enter_idle()   # something is in the way (water, a crop, a building): stop and think again


func _tick_flee(delta: float) -> void:
	_flee_left -= delta
	var away: Vector2 = _free_direction(Steering.flee(_xz, _threat))
	if away != Vector2.ZERO:
		_face(away, delta, FLEE_TURN_MULT)
		_advance(_flee_speed, delta)
	if _flee_left <= 0.0:
		if _leaving:
			_depart()
		else:
			_restore_hit_zones()   # a bird that took off lands again: it is a ground target once more
			_cooldown_left = _startle_cooldown   # cornered by the shore, it must not re-startle (and call) in a loop
			_enter_idle()


## Turns `desired` aside until the way ahead is walkable (probes a few angles around it). ZERO = boxed in.
func _free_direction(desired: Vector2) -> Vector2:
	for deg: float in PROBE_ANGLES_DEG:
		var d: Vector2 = desired.rotated(deg_to_rad(deg))
		if _ground.is_walkable(_xz + d * PROBE_AHEAD_M):
			return d
	return Vector2.ZERO


func _face(dir: Vector2, delta: float, turn_mult: float) -> void:
	if dir.length_squared() > 0.000001:
		_yaw = Steering.turn_toward(_yaw, Steering.yaw_from_dir(dir.normalized()),
			deg_to_rad(TURN_RATE_DEG_S) * turn_mult * delta)


## Moves along its facing. false when the next step would leave the walkable ground (it then stays put).
func _advance(speed: float, delta: float) -> bool:
	var next: Vector2 = _xz + Steering.dir_from_yaw(_yaw) * speed * delta
	if not _ground.is_walkable(next):
		return false
	_xz = next
	return true


func _begin_flee(leaving: bool) -> void:
	var was_fleeing: bool = state == STATE_FLEE
	state = STATE_FLEE
	if leaving:
		_leaving = true
	if leaving or not was_fleeing:
		_flee_left = _flee_s
		if _visual != null:
			_visual.play_startle()
	if not was_fleeing:
		_play_call()
		if _flees_flying:
			_disable_hit_zones()   # it takes off: the boxes stay on the ground under a bird that is in the air


func _depart() -> void:
	_departed = true
	set_process(false)
	departed.emit(self)
	queue_free()


## The sound it makes at ease, at random intervals (and the alarm when it is startled).
func _tick_call(delta: float) -> void:
	_call_left -= delta
	if _call_left <= 0.0:
		_call_left = _roll_call()
		_play_call()


func _play_call() -> void:
	if _call_sound != &"" and Sfx.has_sound(_call_sound):
		Sfx.play_3d(_call_sound, global_position if is_inside_tree() else position)


func _roll_pause() -> float:
	return _rng.randf_range(_pause_min, maxf(_pause_max, _pause_min))


func _roll_call() -> float:
	return _rng.randf_range(_call_min, maxf(_call_max, _call_min))


func _apply_pose() -> void:
	position = Vector3(_xz.x, _world.get_height(_xz.x, _xz.y), _xz.y)
	basis = Basis.from_euler(Vector3(0.0, _yaw, 0.0))


# --- Shot ----------------------------------------------------------------------------------------

## The first bullet (or blade) that lands on either HitZone. Everything after it is ignored: the pellets of the same
## cartridge and any later shot find the zones already off, and this flag is the second lock.
func _on_hit_received(hit: HitInfo) -> void:
	if _shot or _departed:
		return
	_shot = true
	_disable_hit_zones()
	if _visual != null:
		_visual.play_hit(hit.zone)
	_begin_flee(true)
	shot.emit(self)


func _disable_hit_zones() -> void:
	for path: NodePath in HIT_ZONE_NODES.values():
		var hz: HitZone = get_node_or_null(path) as HitZone
		if hz != null:
			hz.disable()


## Gives the zones back after a flight that only startled it (never after a shot: the fine is already charged).
func _restore_hit_zones() -> void:
	if not _flees_flying or _shot:
		return
	for path: NodePath in HIT_ZONE_NODES.values():
		var hz: HitZone = get_node_or_null(path) as HitZone
		if hz != null:
			hz.collision_layer = Layers.BOAR_HITZONE
			hz.monitorable = true


# --- Internals -----------------------------------------------------------------------------------

func _read_data(def: Dictionary, root: Dictionary) -> void:
	_fine_money = int(def.get("fine_money", 0))
	_walk_speed = float(def.get("walk_speed_mps", 0.0))
	_flee_speed = float(def.get("flee_speed_mps", 0.0))
	_flee_radius = float(def.get("flee_radius_m", 0.0))
	_flee_s = float(def.get("flee_s", 0.0))
	_wander_radius = float(def.get("wander_radius_m", 0.0))
	_pause_min = float(def.get("pause_min_s", 0.0))
	_pause_max = float(def.get("pause_max_s", 0.0))
	_flees_flying = bool(def.get("flees_flying", false))
	_call_sound = StringName(str(def.get("call_sound", "")))
	_call_min = float(def.get("call_min_s", 0.0))
	_call_max = float(def.get("call_max_s", 0.0))
	_startle_cooldown = maxf(float(root.get("startle_cooldown_s", 0.0)), 0.0)
	_tries = maxi(int((root.get("spawn", {}) as Dictionary).get("max_tries", 1)), 1)


func _build_visual() -> void:
	var node: Node = AssetLoader.instantiate(ScenePaths.critter_visual(species))
	_visual = node as CritterVisualBase
	if _visual == null:
		if node != null:
			node.free()
		_visual = CritterVisualBase.create_fallback(species)
	_visual.name = "Visual"
	_visual.setup(species)
	add_child(_visual)


func _build_hit_zones() -> void:
	for hz: HitZone in make_hit_zones(self, critter_id, species):
		if not hz.hit_received.is_connected(_on_hit_received):
			hz.hit_received.connect(_on_hit_received)


## Creates (or reuses) the head and body HitZone children of `parent` from CritterVisualBase.hit_zones(species).
static func make_hit_zones(parent: Node3D, p_id: int, p_species: StringName) -> Array[HitZone]:
	var out: Array[HitZone] = []
	var zones: Dictionary = CritterVisualBase.hit_zones(p_species)
	for zone: StringName in HIT_ZONE_NODES.keys():
		if not zones.has(zone):
			continue
		var path: NodePath = HIT_ZONE_NODES[zone] as NodePath
		var hz: HitZone = parent.get_node_or_null(path) as HitZone
		if hz == null:
			hz = HitZone.new()
			hz.name = String(path)
			parent.add_child(hz)
		var def: Array = zones[zone] as Array
		hz.zone = zone
		hz.target_id = p_id
		hz.position = def[0] as Vector3
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = def[1] as Vector3
		var cs: CollisionShape3D = hz.get_node_or_null(^"Shape") as CollisionShape3D
		if cs == null:
			cs = CollisionShape3D.new()
			cs.name = "Shape"
			hz.add_child(cs)
		cs.shape = shape
		out.append(hz)
	return out
