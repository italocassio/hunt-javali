class_name HazardManager
extends Node3D
## Zone hazards of a biome acting on the LOCAL hunter (docs/plano_pantanal.md section 3, 4.2 and 5.1): wading, mud,
## the stingray and the wasps. Builds nothing in the scene: zones are geometry read from the map markers
## (MudZones, HazardSpots) and the water bodies. Runs at 10 Hz in one loop, no allocation per tick (docs/arquitetura.md
## 13.1), and PUSHES the result to the Player (set_hazard_state / set_status), which owns the status flags.
##
## It only acts when the contract declares hazards (`contract.hazards` not empty): a map and a contract without them
## (Mato Grosso) never see any of this.
## Zone hazards are 100% local: no protocol, every machine judges its own hunter (docs/plano_pantanal.md R1).
##
## F3: it also owns the predators (src/world/hazards/predator.gd). They are built only when `run_predators` is true
## (offline and host; a network client gets PredatorPuppet from the HuntReplica instead), one per Marker3D of
## PredatorSpawns that falls inside a WaterBody (caiman) or per HazardSpot of the anaconda (F4), drawn with this
## manager's RNG, up to the count the contract declares and never past NetCodec.MAX_PREDATORS_PER_HUNT.
## The Predator runs in its own _process at full rate; only the zone hazards tick at 10 Hz.
##
## Every balance number comes from data/hazards.json (Data.get_hazards()).

const TICK_S: float = 0.1                    # 10 Hz (docs/arquitetura.md 13.1)
const MAX_TICKS_PER_FRAME: int = 3
const DAMAGE_PULSE_S: float = 1.0            # bleeding / swarm damage lands once a second, not at 10 Hz (HUD, hurt sound)
const TIME_EPS_S: float = 0.0001             # a countdown this close to 0 is over (float drift of 0.1 s steps)
const MOVING_SPEED_MIN_MPS: float = 0.5      # same threshold as Player.MOVING_SPEED_MIN
const MUD_FOOT_CLEARANCE_M: float = 0.3      # feet higher than this over the ground (a bridge deck) are not in the mud
const WASP_LOOP: StringName = &"wasp_swarm"
const WASP_FX: StringName = &"wasp_swarm"
const WASP_FX_HEIGHT_M: float = 1.3
const SOUND_STING: StringName = &"sting_hit"
const NEST_KIND: StringName = &"wasp_nest"
## Predator kinds this manager spawns from the contract, in the order of NetCodec.PREDATOR_KINDS. The caiman (F3) is
## placed on the PredatorSpawns markers, the anaconda (F4) on the HazardSpots of its kind. Order matters: it is the
## order of the RNG draws (see _spawn_predators).
const PREDATOR_KINDS: Array[StringName] = [Ids.H_CAIMAN, Ids.H_ANACONDA]

## A predator died: the HuntController pays nothing (reward_money 0) and the host sends EV_PREDATOR_DEATH.
signal predator_died(predator: Predator)
## A predator grabbed (on = true) or let go of a hunter that is not local to this machine: the host sends
## EV_HUNTER_HELD. A local victim goes straight through PlayerBase.set_held, with no protocol (R1).
signal hunter_held_changed(slot: int, kind: StringName, on: bool)

var _world: HuntWorld = null
var _map: MapRoot = null
var _player: PlayerBase = null
var _active: bool = false
var _push_ok: bool = false                   # the player has set_hazard_state / set_status (package A Player)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _acc_s: float = 0.0

# Geometry.
var _water: Array[WaterBody] = []
var _mud_center: PackedVector2Array = PackedVector2Array()
var _mud_radius: PackedFloat32Array = PackedFloat32Array()
var _mud_axis: Array[PackedVector2Array] = []      # polyline in global XZ; empty = circle
var _nests: PackedVector3Array = PackedVector3Array()
var _nest_armed: PackedByteArray = PackedByteArray()
var _predators: Array[Predator] = []       # F3: alive predators, in the order they were placed (id = index + 1)
var _next_predator_id: int = 1

# Data, cached at setup.
var _stingray_on: bool = false
var _wasps_on: bool = false
var _shallow_depth: float = 0.0
var _deep_depth: float = 0.0
var _shallow_speed: float = 1.0
var _deep_speed: float = 1.0
var _deep_blocks_sprint: bool = false
var _deep_drain: float = 0.0
var _wade_noise: float = 0.0
var _deep_sway: float = 1.0
var _mud_speed: float = 1.0
var _mud_blocks_sprint: bool = false
var _mud_drain: float = 0.0
var _mud_noise: float = 0.0
var _sting_max_depth: float = 0.0
var _sting_grace: float = 0.0
var _sting_chance: float = 0.0
var _sting_cooldown: float = 0.0
var _sting_damage: float = 0.0
var _bleed_per_s: float = 0.0
var _bleed_s: float = 0.0
var _bleed_speed: float = 1.0
var _boots_mult: float = 1.0
var _wasp_trigger: float = 0.0
var _wasp_shot_radius: float = 0.0
var _wasp_damage: float = 0.0
var _wasp_duration: float = 0.0
var _wasp_escape: float = 0.0
var _wasp_sway: float = 1.0
var _boots: bool = false

# State.
var _last_pos: Vector3 = Vector3.ZERO
var _has_last: bool = false
var _water_s: float = 0.0                    # seconds inside the water (any depth); 0 on dry land
var _sting_cd: float = 0.0
var _bleed_left: float = 0.0
var _bleed_acc: float = 0.0
var _bleed_pulse: float = 0.0
var _swarm_nest: int = -1
var _swarm_left: float = 0.0
var _swarm_acc: float = 0.0
var _swarm_pulse: float = 0.0
var _swarm_fx: CPUParticles3D = null
var _cleared: bool = true


## `contract` is the contract dictionary of the hunt (data/maps.json); `rng_seed` seeds the stingray roll and the
## draw of the predator spawns. `run_predators` is "this machine decides the predators" (offline and host): it
## defaults to false so a rig that only exercises the zone hazards never puts AI in the world.
func setup(world: HuntWorld, map: MapRoot, player: PlayerBase, contract: Dictionary, rng_seed: int,
		run_predators: bool = false) -> void:
	_world = world
	_map = map
	_player = player
	_rng.seed = rng_seed
	var cfg: Dictionary = Data.get_hazards()
	var declared: Dictionary = {}
	if contract.get("hazards") is Dictionary:
		declared = contract["hazards"] as Dictionary
	_active = not declared.is_empty() and not cfg.is_empty() and map != null and player != null
	if not _active:
		set_physics_process(false)
		return
	_stingray_on = bool(declared.get("stingray", false))
	_wasps_on = bool(declared.get("wasps", false))
	_push_ok = player.has_method(&"set_hazard_state") and player.has_method(&"set_status")
	_read_data(cfg)
	_water = map.get_water_bodies()
	for zone: HazardZone in map.get_mud_zones():
		var at: Vector3 = zone.global_position if zone.is_inside_tree() else zone.position
		var center: Vector2 = Vector2(at.x, at.z)
		var axis: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in zone.points:
			axis.append(center + p)
		_mud_center.append(center)
		_mud_radius.append(zone.radius_m)
		_mud_axis.append(axis if axis.size() >= 2 else PackedVector2Array())
	if _wasps_on:
		_nests = map.get_hazard_spots(NEST_KIND)
		_nest_armed.resize(_nests.size())
		_nest_armed.fill(1)
		GameEvents.shot_fired.connect(_on_shot_fired)
	_boots = _detect_boots()
	_boots_mult = _boots_chance_mult()
	if run_predators:
		_spawn_predators(declared)
	GameEvents.hunt_ended.connect(_on_hunt_ended)
	set_physics_process(true)


func is_active() -> bool:
	return _active


## true when (x, z) is inside a mud zone. False when the manager is inactive (the contract declares no hazards).
func is_in_mud(x: float, z: float) -> bool:
	return _active and _in_any_zone(x, z)


## Metres of water over the FEET at that point (0 = dry). The waterline of a body is its rim minus
## MapRoot.WATER_SURFACE_BELOW_RIM_M, and the depth is measured against the Y of the feet, not against the terrain:
## on the footbridge (deck level with the bank, water 1.3 m below) the result is 0 (docs/plano_pantanal.md 4.2).
## HuntWorld.get_water_depth_at is the terrain query and must not be used for this.
func get_wade_depth_at(at: Vector3) -> float:
	var deepest: float = 0.0
	for w: WaterBody in _water:
		var s: Vector2 = w.sample_xz(at.x, at.z)
		if s.x <= w.radius_m:
			deepest = maxf(deepest, s.y - MapRoot.WATER_SURFACE_BELOW_RIM_M - at.y)
	return deepest


## Tests: the seed of the stingray roll.
func set_roll_seed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## Tests: whether the rubber boots count (setup reads it from the player's request).
func set_boots(on: bool) -> void:
	_boots = on
	_boots_mult = _boots_chance_mult()


## Chance per second of a sting in the shallows (hazards.json chance_per_s times the boots multiplier).
func get_sting_chance_per_s() -> float:
	return _sting_chance * _boots_mult


## Index of the nest that has the hunter swarmed, -1 when none.
func get_swarm_nest() -> int:
	return _swarm_nest


func get_bleed_left_s() -> float:
	return _bleed_left


# --- Predators (F3) ----------------------------------------------------------------------------------------------

## One predator per drawn spawn point, never more than the contract declares and never more than
## NetCodec.MAX_PREDATORS_PER_HUNT in total (data_registry already refuses a contract above it). Each species has its
## own source of points (F4): the caiman comes from the Marker3D of PredatorSpawns that fall inside a WaterBody, the
## anaconda from the HazardSpots of its kind, bound to the nearest WaterBody within its shore_margin_m.
## Every pool is shuffled with this manager's RNG, so the same seed always gives the same corixo.
## RNG ORDER IS CONTRACT: the caiman draw runs first and exactly as in F3, so a seed keeps giving the same caimans;
## the anaconda draw comes after it, and only when the contract asks for one (the stingray roll shares this stream,
## so a contract without an anaconda must leave it as untouched as before).
func _spawn_predators(declared: Dictionary) -> void:
	for kind: StringName in PREDATOR_KINDS:
		var wanted: int = maxi(int(declared.get(String(kind), 0)), 0)
		var from_spots: bool = kind == Ids.H_ANACONDA
		var spots: PackedVector3Array = _map.get_hazard_spots(kind) if from_spots else _map.get_predator_spawns()
		if spots.is_empty() or (from_spots and wanted <= 0):
			continue
		var order: PackedInt32Array = PackedInt32Array()
		for i: int in spots.size():
			order.append(i)
		for i: int in range(order.size() - 1, 0, -1):     # Fisher-Yates with the hunt's own stream
			var j: int = _rng.randi_range(0, i)
			var tmp: int = order[i]
			order[i] = order[j]
			order[j] = tmp
		var margin: float = float(Data.get_predator_def(kind).get("shore_margin_m", 0.0))
		var next: int = 0
		while wanted > 0 and next < order.size() and _predators.size() < NetCodec.MAX_PREDATORS_PER_HUNT:
			var at: Vector3 = spots[order[next]]
			next += 1
			var water: WaterBody = _water_near(at, margin) if from_spots else _water_at(at)
			if water == null:
				continue      # a point with no water to belong to: not a place for a predator
			_add_predator(kind, water, Vector2(at.x, at.z))
			wanted -= 1


func _add_predator(kind: StringName, water: WaterBody, home: Vector2) -> void:
	var p: Predator = Predator.new()
	p.setup(_next_predator_id, kind, _world, water, home)
	_next_predator_id += 1
	add_child(p)
	p.start()
	p.died.connect(_on_predator_died)
	p.held_changed.connect(_on_predator_held_changed)
	_predators.append(p)


func _water_at(at: Vector3) -> WaterBody:
	for w: WaterBody in _water:
		if w.is_inside_xz(at.x, at.z):
			return w
	return null


## F4: the water body NEAREST to the point whose edge is at most `margin` metres away (inside counts as 0), null when
## none is. The anaconda waits on the bank, so its HazardSpot is not required to fall inside the water region: the
## Baia Seca one is 1.00 m outside its edge, the Baia Grande one 0.37 m inside.
func _water_near(at: Vector3, margin: float) -> WaterBody:
	var best: WaterBody = null
	var best_d: float = INF
	for w: WaterBody in _water:
		var edge: float = maxf(w.distance_xz(at.x, at.z) - w.radius_m, 0.0)
		if edge <= margin and edge < best_d:
			best_d = edge
			best = w
	return best


## Ids of the live predators, in placement order (the id is the one that goes on the wire).
func get_predator_ids() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for p: Predator in _predators:
		if p.is_alive():
			out.append(p.predator_id)
	return out


func get_predator(predator_id: int) -> Predator:
	for p: Predator in _predators:
		if p.predator_id == predator_id:
			return p
	return null


## Every live predator (the host walks this to write the snapshot).
func get_predators() -> Array[Predator]:
	return _predators


func get_predator_position(predator_id: int) -> Vector3:
	var p: Predator = get_predator(predator_id)
	return p.global_position if p != null and p.is_inside_tree() else Vector3.INF


func get_predator_kind(predator_id: int) -> StringName:
	var p: Predator = get_predator(predator_id)
	return p.kind if p != null else &""


func get_predator_state(predator_id: int) -> StringName:
	var p: Predator = get_predator(predator_id)
	return p.get_state() if p != null else &""


## A hunter reports it got free (C_GRAB_ESCAPE from its machine, or the local Player's hunter_freed). The
## predator byte of the claim is only a hint: whichever predator holds that slot is the one that lets go.
func release_grab(for_slot: int, _predator_id: int = -1) -> bool:
	for p: Predator in _predators:
		if p.release_grab(for_slot):
			return true
	return false


func _on_predator_died(p: Predator) -> void:
	_predators.erase(p)
	predator_died.emit(p)


## Only ever called for a victim that is NOT local (the local one is driven by set_held and emits its own
## signals): the host turns it into EV_HUNTER_HELD and the HUD of this machine sees the ally caught.
func _on_predator_held_changed(p: Predator, victim_slot: int, on: bool) -> void:
	hunter_held_changed.emit(victim_slot, p.kind, on)
	if on:
		GameEvents.hunter_held.emit(victim_slot, p.kind)
	else:
		GameEvents.hunter_freed.emit(victim_slot, p.kind)


func _physics_process(delta: float) -> void:
	_acc_s += delta
	var ticks: int = 0
	while _acc_s >= TICK_S and ticks < MAX_TICKS_PER_FRAME:
		_acc_s -= TICK_S
		ticks += 1
		tick(TICK_S)
	if _acc_s >= TICK_S:
		_acc_s = 0.0   # a long stall: do not replay it


## One 10 Hz step. Public so tests can drive the clock without frames.
func tick(dt: float) -> void:
	if not _active or _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	if not _player.is_alive():
		_clear_all()   # dead or downed: nothing acts, and a revived hunter starts clean
		return
	_cleared = false
	var pos: Vector3 = _player.global_position
	var moving: bool = false
	if _has_last:
		moving = Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() >= MOVING_SPEED_MIN_MPS * dt
	_last_pos = pos
	_has_last = true

	var depth: float = get_wade_depth_at(pos)
	var wading: bool = depth > 0.0
	var deep: bool = wading and depth >= _deep_depth
	var in_mud: bool = _mud_at(pos)
	_water_s = _water_s + dt if wading else 0.0
	_sting_cd = maxf(_sting_cd - dt, 0.0)

	_set_status(Ids.S_WADING, wading)
	_set_status(Ids.S_MUD, in_mud)
	_tick_bleeding(pos, dt)
	if _stingray_on:
		_tick_stingray(pos, depth, moving)
	if _wasps_on:
		_tick_wasps(pos, dt)

	# Combine (docs: the smallest speed multiplier, the largest drain / sway / noise, never the product).
	var speed: float = 1.0
	var blocks: bool = false
	var drain: float = 0.0
	var noise: float = 0.0
	var sway: float = 1.0
	if wading:
		speed = minf(speed, _wade_speed_mult(depth))
		noise = maxf(noise, _wade_noise)
		if deep:
			blocks = blocks or _deep_blocks_sprint
			drain = maxf(drain, _deep_drain)
			sway = maxf(sway, _deep_sway)
	if in_mud:
		speed = minf(speed, _mud_speed)
		blocks = blocks or _mud_blocks_sprint
		drain = maxf(drain, _mud_drain)
		noise = maxf(noise, _mud_noise)
	if _bleed_left > 0.0:
		speed *= _bleed_speed
	if _swarm_nest >= 0:
		sway = maxf(sway, _wasp_sway)
	if not moving:
		drain = 0.0   # the cost is of walking in it; standing still the hunter recovers
		noise = 0.0
	_push(speed, blocks, drain, noise, sway)


# --- Stingray ----------------------------------------------------------------------------------------------------

func _tick_stingray(pos: Vector3, depth: float, moving: bool) -> void:
	if not moving or depth <= 0.0 or depth > _sting_max_depth:
		return
	if _water_s < _sting_grace or _sting_cd > 0.0:
		return
	if _rng.randf() >= _sting_chance * _boots_mult * TICK_S:
		return
	_sting_cd = _sting_cooldown
	_bleed_left = _bleed_s
	_bleed_acc = 0.0
	_bleed_pulse = 0.0
	GameEvents.hazard_warning.emit(Ids.H_STINGRAY, pos)
	if Sfx.has_sound(SOUND_STING):
		Sfx.play(SOUND_STING)
	_player.apply_damage(_sting_damage, pos)
	_set_status(Ids.S_BLEEDING, true)


func _tick_bleeding(pos: Vector3, dt: float) -> void:
	if _bleed_left <= 0.0:
		return
	if not _player.get_status(Ids.S_BLEEDING):
		_bleed_left = 0.0   # the medkit (Player.heal) closed it: the count is cancelled
		_bleed_acc = 0.0
		return
	var step: float = minf(dt, _bleed_left)
	_bleed_left -= step
	_bleed_acc += _bleed_per_s * step
	_bleed_pulse += step
	var ended: bool = _bleed_left <= TIME_EPS_S
	if (_bleed_pulse >= DAMAGE_PULSE_S or ended) and _bleed_acc > 0.0:
		_bleed_pulse = 0.0
		var amount: float = _bleed_acc
		_bleed_acc = 0.0
		_player.apply_damage(amount, pos)
	if ended:
		_bleed_left = 0.0
		_set_status(Ids.S_BLEEDING, false)


# --- Wasps -------------------------------------------------------------------------------------------------------

func _tick_wasps(pos: Vector3, dt: float) -> void:
	if _nests.is_empty():
		return
	# A nest that already fired stays quiet until the hunter has gone past the escape distance.
	for i: int in _nests.size():
		if i != _swarm_nest and _nest_armed[i] == 0 and _xz_distance(pos, _nests[i]) > _wasp_escape:
			_nest_armed[i] = 1
	if _swarm_nest >= 0:
		var nest: Vector3 = _nests[_swarm_nest]
		if _xz_distance(pos, nest) > _wasp_escape:
			_end_swarm()   # ran away: the rest of the swarm is spared
			return
		var step: float = minf(dt, _swarm_left)
		_swarm_left -= step
		_swarm_acc += _wasp_damage * step
		_swarm_pulse += step
		var ended: bool = _swarm_left <= TIME_EPS_S
		if (_swarm_pulse >= DAMAGE_PULSE_S or ended) and _swarm_acc > 0.0:
			_swarm_pulse = 0.0
			var amount: float = _swarm_acc
			_swarm_acc = 0.0
			_player.apply_damage(amount, nest)
		if ended:
			_end_swarm()
		return
	for i: int in _nests.size():
		if _nest_armed[i] == 1 and _xz_distance(pos, _nests[i]) <= _wasp_trigger:
			_begin_swarm(i)
			return


func _on_shot_fired(_weapon_id: StringName, origin: Vector3, _direction: Vector3, _noise_radius_m: float) -> void:
	if not _active or _swarm_nest >= 0 or _player == null or not is_instance_valid(_player) 			or not _player.is_inside_tree() or not _player.is_alive():
		return
	var pos: Vector3 = _player.global_position
	for i: int in _nests.size():
		if _nest_armed[i] == 1 and _xz_distance(origin, _nests[i]) <= _wasp_shot_radius \
				and _xz_distance(pos, _nests[i]) <= _wasp_escape:   # a shot too far to reach the hunter stirs nothing
			_begin_swarm(i)
			return


func _begin_swarm(nest_index: int) -> void:
	_swarm_nest = nest_index
	_swarm_left = _wasp_duration
	_swarm_acc = 0.0
	_swarm_pulse = 0.0
	_nest_armed[nest_index] = 0
	GameEvents.hazard_warning.emit(Ids.H_WASPS, _nests[nest_index])
	_set_status(Ids.S_SWARMED, true)
	if Sfx.has_sound(WASP_LOOP):
		Sfx.play_loop(WASP_LOOP)
	_show_swarm_fx(true)


func _end_swarm() -> void:
	_swarm_nest = -1
	_swarm_left = 0.0
	_swarm_acc = 0.0
	_swarm_pulse = 0.0
	_set_status(Ids.S_SWARMED, false)
	Sfx.stop_loop(WASP_LOOP)
	_show_swarm_fx(false)


## The particle cloud rides on the hunter (a child of the player), so it needs no per-tick work.
func _show_swarm_fx(on: bool) -> void:
	if not on:
		if _swarm_fx != null and is_instance_valid(_swarm_fx):
			_swarm_fx.emitting = false
		return
	if _swarm_fx == null or not is_instance_valid(_swarm_fx):
		var path: String = ScenePaths.vfx(WASP_FX)
		if not ResourceLoader.exists(path) or _player == null or not _player.is_inside_tree():
			return
		_swarm_fx = AssetLoader.instantiate(path) as CPUParticles3D
		if _swarm_fx == null:
			return
		_player.add_child(_swarm_fx)
		_swarm_fx.position = Vector3(0.0, WASP_FX_HEIGHT_M, 0.0)
	_swarm_fx.emitting = true


# --- Helpers -----------------------------------------------------------------------------------------------------

func _clear_all() -> void:
	if _cleared:
		return
	_cleared = true
	_has_last = false
	_water_s = 0.0
	_bleed_left = 0.0
	_bleed_acc = 0.0
	if _swarm_nest >= 0:
		_end_swarm()
	for status: StringName in [Ids.S_WADING, Ids.S_MUD, Ids.S_BLEEDING, Ids.S_SWARMED]:
		_set_status(status, false)
	_push(1.0, false, 0.0, 0.0, 1.0)


func _set_status(status: StringName, on: bool) -> void:
	if _push_ok:
		_player.call(&"set_status", status, on)


func _push(speed: float, blocks: bool, drain: float, noise: float, sway: float) -> void:
	if _push_ok:
		_player.call(&"set_hazard_state", speed, blocks, drain, noise, sway)


func _wade_speed_mult(depth: float) -> float:
	if depth >= _deep_depth:
		return _deep_speed
	if depth >= _shallow_depth:   # between the two bands the speed slides from one to the other
		return lerpf(_shallow_speed, _deep_speed, inverse_lerp(_shallow_depth, _deep_depth, depth))
	return _shallow_speed


## Mud under the feet: inside a zone and standing on the ground, not above it (a bridge deck).
func _mud_at(pos: Vector3) -> bool:
	if _mud_center.is_empty() or not _in_any_zone(pos.x, pos.z):
		return false
	if _map != null and _map.heightmap != null:
		return pos.y <= _map.heightmap.get_height(pos.x, pos.z) + MUD_FOOT_CLEARANCE_M
	return true


func _in_any_zone(x: float, z: float) -> bool:
	for i: int in _mud_center.size():
		if _in_zone(i, x, z):
			return true
	return false


func _in_zone(i: int, x: float, z: float) -> bool:
	var axis: PackedVector2Array = _mud_axis[i]
	if axis.is_empty():
		return Vector2(x - _mud_center[i].x, z - _mud_center[i].y).length() <= _mud_radius[i]
	return WaterBody.path_distance(axis, Vector2(x, z)) <= _mud_radius[i]


static func _xz_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _detect_boots() -> bool:
	if _player == null or not _player.has_method(&"get_request"):
		return false
	var request: HuntRequest = _player.call(&"get_request") as HuntRequest
	return request != null and request.item_ids.has(Ids.I_RUBBER_BOOTS)


## Multiplier of the stingray chance: the item's own `effect.sting_chance_mult`, else the default of hazards.json.
func _boots_chance_mult() -> float:
	if not _boots:
		return 1.0
	var fallback: float = float((Data.get_hazards().get("stingray", {}) as Dictionary).get("boots_chance_mult", 1.0))
	var effect: Dictionary = Data.get_equipment(Ids.I_RUBBER_BOOTS).get("effect", {}) as Dictionary
	return float(effect.get("sting_chance_mult", fallback))


func _read_data(cfg: Dictionary) -> void:
	var wading: Dictionary = cfg.get("wading", {}) as Dictionary
	_shallow_depth = float(wading.get("shallow_depth_m", 0.0))
	_deep_depth = float(wading.get("deep_depth_m", 0.0))
	_shallow_speed = float(wading.get("shallow_speed_mult", 1.0))
	_deep_speed = float(wading.get("deep_speed_mult", 1.0))
	_deep_blocks_sprint = bool(wading.get("deep_blocks_sprint", false))
	_deep_drain = float(wading.get("deep_stamina_drain_per_s", 0.0))
	_wade_noise = float(wading.get("noise_radius_m", 0.0))
	_deep_sway = float(wading.get("deep_sway_mult", 1.0))
	var mud: Dictionary = cfg.get("mud", {}) as Dictionary
	_mud_speed = float(mud.get("speed_mult", 1.0))
	_mud_blocks_sprint = bool(mud.get("blocks_sprint", false))
	_mud_drain = float(mud.get("stamina_drain_per_s", 0.0))
	_mud_noise = float(mud.get("noise_radius_m", 0.0))
	var sting: Dictionary = cfg.get("stingray", {}) as Dictionary
	_sting_max_depth = float(sting.get("max_depth_m", 0.0))
	_sting_grace = float(sting.get("grace_s", 0.0))
	_sting_chance = float(sting.get("chance_per_s", 0.0))
	_sting_cooldown = float(sting.get("cooldown_s", 0.0))
	_sting_damage = float(sting.get("damage", 0.0))
	_bleed_per_s = float(sting.get("bleed_per_s", 0.0))
	_bleed_s = float(sting.get("bleed_s", 0.0))
	_bleed_speed = float(sting.get("bleed_speed_mult", 1.0))
	var wasps: Dictionary = cfg.get("wasps", {}) as Dictionary
	_wasp_trigger = float(wasps.get("trigger_radius_m", 0.0))
	_wasp_shot_radius = float(wasps.get("shot_radius_m", 0.0))
	_wasp_damage = float(wasps.get("damage_per_s", 0.0))
	_wasp_duration = float(wasps.get("duration_s", 0.0))
	_wasp_escape = float(wasps.get("escape_distance_m", 0.0))
	_wasp_sway = float(wasps.get("sway_mult", 1.0))


func _on_hunt_ended(_result: HuntResult) -> void:
	Sfx.stop_loop(WASP_LOOP)
	set_physics_process(false)


func _exit_tree() -> void:
	if _swarm_nest >= 0:
		Sfx.stop_loop(WASP_LOOP)
