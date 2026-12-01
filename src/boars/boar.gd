class_name Boar
extends Node3D
## One wild boar. Kinematic steering over the heightmap (no physics body) plus the behaviour state
## machine of docs/arquitetura.md section 8.9. The four HitZone children belong to this root, not to
## the visual. Usage: instantiate -> setup() -> add_child -> start().

signal died(boar: Boar)
## A hit was applied (final damage, after the zone multiplier). Emitted before died. Network host only listens.
signal hit_applied(boar: Boar, zone: StringName, damage: float, shot_id: int)
## A charge reached a hunter (local one judged here, remote one confirmed by its C_CHARGE_HIT).
signal attacked(boar: Boar, victim_slot: int)

# --- Rules the contract fixes in text (not present in data/) ---
const VISION_CROUCH_MULT: float = 0.6
const VISION_SPRINT_MULT: float = 1.3
const SEPARATION_RADIUS_M: float = 1.5
const AVOID_LOOKAHEAD_M: float = 4.0
const MAP_MARGIN_M: float = 4.0
const CHARGE_OVERSHOOT_M: float = 4.0
const HIT_BASE_RADIUS_M: float = 0.5
const HIT_RADIUS_PER_SCALE_M: float = 0.6
## Snout tip of the reference model (scale 1), see section 7.1.
const SNOUT_OFFSET_M: float = 0.8
const EYE_HEIGHT_M: float = 0.6
const BODY_RADIUS_M: float = 0.35
## Ford of a corixo (pantanal 1.0, docs/plano_pantanal.md section 4.1): a capsule body is not an obstacle, the
## boar crosses it. How deep the origin (the feet) sinks under the waterline at scale 1, times body_scale: the
## water then reaches the same point of the body on a piglet and on the boss, around mid torso
## (BoarVisualBase.HIT_ZONES body centre 0.52, half height 0.23).
const WADE_SINK_M: float = 0.45
## Entering the water splashes at most this often per boar (a herd crossing together must stay cheap).
const WADE_SPLASH_COOLDOWN_S: float = 2.0
const WADE_SPLASH_PITCH: float = 0.85

# --- Package tuning (movement feel) ---
const SEPARATION_WEIGHT: float = 1.2
const AVOID_WEIGHT: float = 1.0
const MIN_ALIGN_SPEED_FRAC: float = 0.25
const TILT_LERP_PER_S: float = 8.0
const ARRIVE_M: float = 1.0
const SLOW_RADIUS_M: float = 2.5
const TROT_FRAC: float = 0.45

# --- Package tuning (behaviour) ---
const WANDER_RADIUS_M: float = 10.0
const WANDER_PAUSE_MIN_S: float = 1.0
const WANDER_PAUSE_MAX_S: float = 4.0
const WANDER_LEG_TIMEOUT_S: float = 12.0
const HERD_SPREAD_M: float = 7.0
const EAT_SHIFT_MIN_S: float = 8.0
const EAT_SHIFT_MAX_S: float = 16.0
const EAT_SHIFT_RADIUS_M: float = 5.0
const BAIT_RING_M: float = 0.9
const ALERT_MEMORY_S: float = 0.5
const FLEE_ARRIVE_M: float = 4.0
const FLEE_SPREAD_M: float = 5.0
const FLEE_AWAY_M: float = 45.0
const FLEE_REPLAN_S: float = 4.0
## A charge starts (scrape) at this fraction of charge_max_distance_m; farther boars close in first.
const CHARGE_START_FRAC: float = 0.6
const APPROACH_TIMEOUT_S: float = 12.0
const CHARGE_BLOCKED_FRAC: float = 0.3
const CHARGE_HEIGHT_TOLERANCE_M: float = 2.0
const RECOVER_SLIDE_S: float = 0.5
const RECOVER_SLIDE_SPEED_FRAC: float = 0.5
const RECOVER_TURN_FRAC: float = 0.35
const DISENGAGE_RANGE_MULT: float = 1.5
const GRUNT_MIN_S: float = 6.0
const GRUNT_MAX_S: float = 16.0
const EAT_SOUND_CHANCE: float = 0.5
const SNORT_CHANCE: float = 0.5
const QUIET_DB: float = -6.0
const ROAR_DB: float = 3.0
const HIT_ZONE_NODES: Dictionary = {
	&"head": ^"HitHead", &"vital": ^"HitVital", &"body": ^"HitBody", &"rear": ^"HitRear",
}
# Perception verdicts for one hunter (docs/multiplayer.md section 6.3: at most one ray per perception).
const SENSE_NONE: int = 0
const SENSE_DETECTED: int = 1
const SENSE_RAY_USED: int = 2
# Network state byte of the snapshot (docs/multiplayer.md section 4.5).
const NET_ST_STATE_MASK: int = 0x0F
const NET_ST_WOUNDED: int = 0x10
const NET_ST_EATING: int = 0x20
const NET_ST_APPROACH: int = 0x40
const NET_ST_CHARGE_TOGGLE: int = 0x80

var boar_id: int = -1
var type_id: StringName = &""
var weight_kg: float = 100.0
var state: StringName = &""
var herd: BoarHerd = null
var health: float = 100.0
var max_health: float = 100.0
var wounded: bool = false
var killing_zone: StringName = &""
var body_scale: float = 1.0
## Slot of the hunter who dealt the last damage (the killer once dead). Solo: 0.
var killer_slot: int = 0
## Horde: 0-based wave of the boar's group (set by the spawner). -1 in the contract mode.
var wave: int = -1

var _world: HuntController = null
## Horde mode (docs/horda.md section 6): read once in setup. Every horde deviation (H1-H6) is behind it.
var _horde: bool = false
var _to_barn_frac: float = 1.0
## Horde route to the eat point (docs/plano_horda_nivel2.md C2): planned once per trip in _enter_to_crop; the
## last point is the eat point (_target).
var _route: PackedVector2Array = PackedVector2Array()
var _route_i: int = 0
var _route_corner_out: float = 0.0
var _route_arrive: float = 0.0
var _visual: BoarVisualBase = null
var _zone_mults: Dictionary = {}

# Type data (cached, typed)
var _walk_speed: float = 1.4
var _run_speed: float = 7.0
var _charge_speed: float = 0.0
var _turn_rate: float = PI
var _aggression: StringName = &"never"
var _aggro_radius: float = 0.0
var _max_charges: int = 0
var _charge_damage: float = 0.0
var _telegraph_s: float = 0.8
var _charge_max_dist: float = 0.0
var _recover_s: float = 0.0
var _vision_range: float = 35.0
var _cos_half_fov: float = 0.5
var _hearing_mult: float = 1.0
var _alert_time: float = 1.0
var _drain_pct_per_s: float = 0.1
var _wounded_frac: float = 0.35
var _wounded_speed_mult: float = 0.6
var _rest_min: float = 20.0
var _rest_max: float = 35.0
var _dog_damage_per_s: float = 0.0
var _perception_interval: float = 0.2
var _sprint_threshold_mps: float = 5.0
var _knockback_mps: float = 6.0

# Motion
var _yaw: float = 0.0
var _speed: float = 0.0
var _up: Vector3 = Vector3.UP
var _radius: float = BODY_RADIUS_M
# Ford (pantanal 1.0): water over the ground under the boar, memoised for the frame (_move_to and _settle ask
# for the same point, so there is exactly one query per frame), plus the state the speed and the splash read.
var _sink_m: float = WADE_SINK_M
var _wade_mult: float = 1.0
var _wade_min_depth: float = 0.4
var _wade_depth: float = 0.0
var _wade_xz: Vector2 = Vector2(INF, INF)
var _wading: bool = false
var _splash_until: float = -INF

# Behaviour
var _state_time: float = 0.0
var _perception_timer: float = 0.0
var _detects: bool = false
var _threat: Vector2 = Vector2.ZERO
var _target: Vector2 = Vector2.ZERO
var _pause_until: float = 0.0
var _leg_until: float = 0.0
var _eating_here: bool = false
var _eat_shift_time: float = 0.0
var _bait: Bait = null
## True while a bait slot is reserved. Never test _bait against null: a freed bait compares equal to null.
var _using_bait: bool = false
var _approaching: bool = false
var _flee_resting: bool = false
var _flee_replan_time: float = 0.0
var _charges_done: int = 0
var _engaged: bool = false
var _charge_dir: Vector2 = Vector2.ZERO
var _charge_travelled: float = 0.0
var _charge_limit: float = 0.0
var _charge_hit_done: bool = false
var _charge_serial: int = 0
## Hunter this boar reacts to. Never trusted without _can_target (it may have died, left or been freed).
var _target_hunter: PlayerBase = null
var _dog: Node3D = null
var _dog_until: float = 0.0
var _voice_time: float = 0.0
var _highlight: bool = false

# One-shot bookkeeping
var _first_shot_id: int = 0
var _multi_shot: bool = false
var _dog_damaged: bool = false

var _los_query: PhysicsRayQueryParameters3D = null


func setup(p_id: int, p_type_id: StringName, p_weight_kg: float, p_herd: BoarHerd, p_world: HuntController) -> void:
	boar_id = p_id
	type_id = p_type_id
	weight_kg = p_weight_kg
	herd = p_herd
	_world = p_world
	name = "Boar_%d" % boar_id
	_horde = _world.is_horde()
	# Horde level N3: boar_overrides of the level over data/boars.json (level 0 in the contract = the plain type).
	var def: Dictionary = Data.get_horde_boar_type(type_id, _world.get_horde_level())
	# body_scale_mult (optional, default 1.0): the boss is visibly bigger than its weight alone would make it
	# (docs/plano_horda_boss.md section 3.2). Body radius, hit zones and snout all follow this scale.
	body_scale = BoarVisualBase.scale_for_weight(weight_kg) * float(def.get("body_scale_mult", 1.0))
	_radius = BODY_RADIUS_M * body_scale
	_sink_m = WADE_SINK_M * body_scale
	_read_type(def)
	# Ford of a corixo: how much the water slows the animal and how deep it has to be to count (data only,
	# docs/plano_pantanal.md section 4.1; the hunter reads the same block).
	var wading: Dictionary = Data.get_hazards().get("wading", {}) as Dictionary
	_wade_mult = clampf(float(wading.get("animal_speed_mult", 1.0)), 0.05, 1.0)
	_wade_min_depth = maxf(float(wading.get("shallow_depth_m", 0.4)), 0.0)
	_zone_mults = Data.get_boar_rules().get("zone_multipliers", {})
	var game: Dictionary = Data.get_game()
	var hunt: Dictionary = game.get("hunt", {})
	var player_def: Dictionary = game.get("player", {})
	_perception_interval = maxf(float(hunt.get("boar_perception_interval_s", 0.2)), 0.02)
	_sprint_threshold_mps = (float(player_def.get("walk_speed_mps", 4.0)) + float(player_def.get("sprint_speed_mps", 6.5))) * 0.5
	_knockback_mps = float(player_def.get("knockback_mps", 6.0))
	_perception_timer = fmod(float(boar_id) * 0.37, 1.0) * _perception_interval
	if _horde:
		var cfg: Dictionary = Data.get_horde_level(_world.get_horde_level())
		_to_barn_frac = float(cfg.get("to_barn_speed_frac", 1.0))
		_route_corner_out = float(cfg.get("route_corner_out_m", 0.0))
		_route_arrive = float(cfg.get("route_waypoint_arrive_m", ARRIVE_M))
	_build_visual()
	_build_hit_zones()
	herd.add(self)


## Places the boar and enters the first state. Call after add_child.
func start(pos: Vector2, yaw: float) -> void:
	_yaw = yaw
	position = Vector3(pos.x, _ford_y(pos.x, pos.y), pos.y)
	# Born wet (the spawner picks dry ground, so it should not happen): wading already on, and no splash for it.
	_wading = _wade_depth > 0.0 and _wade_depth >= _wade_min_depth
	_up = _world.heightmap.get_normal(pos.x, pos.y)
	_apply_basis()
	_voice_time = _world.rng.randf_range(GRUNT_MIN_S, GRUNT_MAX_S)
	if type_id == Ids.BOSS:
		# The boss roars once as it enters the world (docs/plano_horda_boss.md section 4.4). Here and not in
		# setup: this is the first point where the body is in the tree and already on its spot.
		Sfx.play_3d(&"boar_boss_roar", global_position, ROAR_DB, _voice_pitch())
	if _horde:
		_enter_to_crop()   # H1: straight to the barn, never wanders
	else:
		_enter_wander()


func is_alive() -> bool:
	return state != Ids.BS_DEAD


func get_xz() -> Vector2:
	return Vector2(position.x, position.z)


func get_zone_position(zone: StringName) -> Vector3:
	if not BoarVisualBase.HIT_ZONES.has(zone):
		return Vector3.INF
	var def: Array = BoarVisualBase.HIT_ZONES[zone] as Array
	return to_global((def[0] as Vector3) * body_scale)


## Standing alert (not closing in for a charge).
func is_alerting() -> bool:
	return state == Ids.BS_ALERT and not _approaching


func is_one_shot() -> bool:
	return _first_shot_id != 0 and not _multi_shot and not _dog_damaged


func is_aggressive_type() -> bool:
	return _aggression == &"provoked" or _aggression == &"always"


## Damage per second this boar deals to a dog within DOG_DAMAGE_RANGE_M (only provoked/always).
func get_dog_damage_per_s() -> float:
	return _dog_damage_per_s if is_aggressive_type() else 0.0


func hearing_radius(noise_radius_m: float) -> float:
	return noise_radius_m * _hearing_mult


func set_highlight(on: bool) -> void:
	if on == _highlight or state == Ids.BS_DEAD:
		return
	_highlight = on
	_visual.set_highlight(on)


# --- Network interface (docs/multiplayer.md section 6.3) ------------------------------------------

func get_yaw() -> float:
	return _yaw


func get_hit_zone(zone: StringName) -> HitZone:
	if not HIT_ZONE_NODES.has(zone):
		return null
	return get_node_or_null(HIT_ZONE_NODES[zone] as NodePath) as HitZone


## st byte of H_SNAPSHOT: b0-3 state, b4 wounded, b5 eating in place, b6 closing in, b7 flips per charge.
func net_state_byte() -> int:
	var st: int = clampi(NetCodec.BOAR_STATES.find(state), 0, NET_ST_STATE_MASK)
	if wounded:
		st |= NET_ST_WOUNDED
	if _eating_here:
		st |= NET_ST_EATING
	if _approaching:
		st |= NET_ST_APPROACH
	if (_charge_serial & 1) == 1:
		st |= NET_ST_CHARGE_TOGGLE
	return st


## A remote victim says this charge hit it (judged on its machine). Accepted once per charge, while
## charging or right after (the claim arrives late): the boar recovers as if it had hit here.
func net_confirm_charge_hit(victim_slot: int) -> bool:
	if state != Ids.BS_CHARGE and state != Ids.BS_RECOVER:
		return false
	if _charge_hit_done:
		return false
	_charge_hit_done = true
	_visual.play_attack()
	attacked.emit(self, victim_slot)
	if state == Ids.BS_CHARGE:
		_enter_recover()
	return true


# --- Shared geometry (also used by BoarPuppet) ---------------------------------------------------

## Creates (or reuses) the four HitZone children of `parent`, sized for the weight scale. Box shapes come
## already multiplied by the scale; physics nodes are never scaled.
static func make_hit_zones(parent: Node3D, p_boar_id: int, p_body_scale: float) -> Array[HitZone]:
	var out: Array[HitZone] = []
	for zone: StringName in HIT_ZONE_NODES.keys():
		var path: NodePath = HIT_ZONE_NODES[zone] as NodePath
		var hz: HitZone = parent.get_node_or_null(path) as HitZone
		if hz == null:
			hz = HitZone.new()
			hz.name = String(path)
			parent.add_child(hz)
		var def: Array = BoarVisualBase.HIT_ZONES[zone] as Array
		hz.zone = zone
		hz.target_id = p_boar_id
		hz.position = (def[0] as Vector3) * p_body_scale
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = (def[1] as Vector3) * p_body_scale
		var cs: CollisionShape3D = hz.get_node_or_null(^"Shape") as CollisionShape3D
		if cs == null:
			cs = CollisionShape3D.new()
			cs.name = "Shape"
			hz.add_child(cs)
		cs.shape = shape
		out.append(hz)
	return out


## Body basis for a heading (forward = -Z) tilted to the ground normal.
static func basis_for(yaw: float, up: Vector3) -> Basis:
	var f2: Vector2 = Steering.dir_from_yaw(yaw)
	var fwd: Vector3 = Vector3(f2.x, 0.0, f2.y)
	var right: Vector3 = fwd.cross(up)
	if right.length_squared() < 0.0001:
		return Basis(Vector3.UP, yaw)
	right = right.normalized()
	var forward: Vector3 = up.cross(right).normalized()
	return Basis(right, up, -forward)


## Section 8.3: the snout within reach of `target` (feet) and the target in the frontal half-circle.
static func charge_hits(pos: Vector2, dir: Vector2, p_body_scale: float, boar_y: float, target: Vector3) -> bool:
	if absf(target.y - boar_y) > CHARGE_HEIGHT_TOLERANCE_M:
		return false
	var txz: Vector2 = Vector2(target.x, target.z)
	if (txz - pos).dot(dir) <= 0.0:
		return false
	var snout: Vector2 = pos + dir * SNOUT_OFFSET_M * p_body_scale
	return snout.distance_to(txz) < HIT_BASE_RADIUS_M + HIT_RADIUS_PER_SCALE_M * p_body_scale


# --- Herd interface ------------------------------------------------------------------------------

## Shared alert: a herd mate saw or heard the player.
func receive_alert(threat: Vector2) -> void:
	if not _is_calm():
		return
	_threat = threat
	_retarget_near(threat)
	_enter_alert(false)


## Shared reaction (shot heard, a member hit, or an alert that ended still detecting).
func react(threat: Vector2, herd_hit: bool) -> void:
	if state == Ids.BS_DEAD or state == Ids.BS_BAYED or state == Ids.BS_HELD:
		return
	_threat = threat
	_retarget_near(threat)
	if herd_hit and is_aggressive_type():
		_engaged = true
	if state == Ids.BS_SCRAPE or state == Ids.BS_CHARGE or state == Ids.BS_RECOVER:
		return
	if state == Ids.BS_ALERT and _approaching:
		return
	if state == Ids.BS_FLEE and not _flee_resting and not (herd_hit and is_aggressive_type()):
		return
	_decide(threat, herd_hit)


# --- Dog interface -------------------------------------------------------------------------------

## Foxhound: the boar stops and faces the dog. Alpha breaks free earlier.
func start_bayed(dog: Node3D, duration_s: float, alpha_break_free_s: float) -> void:
	if state == Ids.BS_DEAD:
		return
	_leave_activity()
	_dog = dog
	_dog_until = _now() + _dog_time(duration_s, alpha_break_free_s)
	_set_state(Ids.BS_BAYED)
	_visual.play_alert()


## Dogo: the boar cannot move. Alpha breaks free earlier.
func start_held(dog: Node3D, duration_s: float, alpha_break_free_s: float) -> void:
	if state == Ids.BS_DEAD:
		return
	_leave_activity()
	_dog = dog
	_dog_until = _now() + _dog_time(duration_s, alpha_break_free_s)
	_set_state(Ids.BS_HELD)


func release_from_dog() -> void:
	if state == Ids.BS_BAYED or state == Ids.BS_HELD:
		_dog = null
		_reevaluate()


func apply_dog_damage(amount: float) -> void:
	if state == Ids.BS_DEAD or amount <= 0.0:
		return
	_dog_damaged = true
	killer_slot = (_dog as Dog).owner_slot if _dog is Dog else _world.get_local_slot()   # a dog's kills go to its owner (section 6.5)
	health -= amount
	if health <= 0.0:
		_die(Ids.ZONE_DOG)
		return
	_update_wounded()


# --- Debug ---------------------------------------------------------------------------------------

func debug_kill() -> void:
	if state == Ids.BS_DEAD:
		return
	health = 0.0
	_multi_shot = true
	_die(Ids.ZONE_BODY)


## Horde: the route of the current trip to the barn (last point = eat point); empty outside the horde.
func debug_route() -> PackedVector2Array:
	return _route


# --- Frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if state == Ids.BS_DEAD or _world == null:
		return
	_state_time += delta
	_speed = 0.0
	_update_wade()
	_perception_timer -= delta
	if _perception_timer <= 0.0:
		_perception_timer += _perception_interval
		_perceive()
		_after_perception()
		if state == Ids.BS_DEAD:
			return
	match state:
		Ids.BS_WANDER:
			_tick_wander(delta)
		Ids.BS_TO_CROP:
			_tick_to_crop(delta)
		Ids.BS_TO_BAIT:
			_tick_to_bait(delta)
		Ids.BS_EAT:
			_tick_eat(delta)
		Ids.BS_ALERT:
			_tick_alert(delta)
		Ids.BS_FLEE:
			_tick_flee(delta)
		Ids.BS_SCRAPE:
			_tick_scrape(delta)
		Ids.BS_CHARGE:
			_tick_charge(delta)
		Ids.BS_RECOVER:
			_tick_recover(delta)
		Ids.BS_BAYED, Ids.BS_HELD:
			_tick_dog_locked(delta)
	_settle(delta)
	_visual.set_locomotion(_speed)
	_tick_voice(delta)


# --- Perception ----------------------------------------------------------------------------------

## Tests the live, present hunters from the nearest to the farthest and stops at the first one detected.
## Only the nearest candidate inside vision range and cone gets the line-of-sight ray (one ray at most).
## Solo: exactly the single-player test of before.
func _perceive() -> void:
	_detects = false
	var hunters: Array[PlayerBase] = _world.get_hunters()
	var count: int = hunters.size()
	var done: int = 0          # bitmask of hunters already tested (at most 4)
	var ray_left: bool = true
	for _k: int in count:
		var best: int = -1
		var best_d: float = INF
		for i: int in count:
			if (done & (1 << i)) != 0:
				continue
			var h: PlayerBase = hunters[i]
			if not _can_target(h):
				done |= 1 << i
				continue
			var d: float = Vector2(h.global_position.x - position.x, h.global_position.z - position.z).length_squared()
			if d < best_d:
				best_d = d
				best = i
		if best < 0:
			return
		done |= 1 << best
		var verdict: int = _sense(hunters[best], ray_left)
		if verdict == SENSE_DETECTED:
			_detects = true
			_target_hunter = hunters[best]
			return
		if verdict == SENSE_RAY_USED:
			ray_left = false


func _sense(hunter: PlayerBase, ray_allowed: bool) -> int:
	var hpos: Vector3 = hunter.global_position
	var to: Vector2 = Vector2(hpos.x - position.x, hpos.z - position.z)
	var dist: float = to.length()
	if dist < hunter.get_noise_radius():
		return SENSE_DETECTED
	var vision: float = _vision_range
	if hunter.is_crouching():
		vision *= VISION_CROUCH_MULT
	elif Vector2(hunter.velocity.x, hunter.velocity.z).length() > _sprint_threshold_mps:
		vision *= VISION_SPRINT_MULT
	if dist > vision:
		return SENSE_NONE
	if dist > 0.5 and Steering.dir_from_yaw(_yaw).dot(to / dist) < _cos_half_fov:
		return SENSE_NONE
	if not ray_allowed:
		return SENSE_NONE
	return SENSE_DETECTED if _has_line_of_sight(hunter) else SENSE_RAY_USED


func _can_target(hunter: PlayerBase) -> bool:
	return is_instance_valid(hunter) and hunter.is_alive() and hunter.is_present()


## The current target while it is still valid; otherwise the nearest live hunter (null if none).
func _acquire_target() -> PlayerBase:
	if not _can_target(_target_hunter):
		_target_hunter = _nearest_hunter(get_xz())
	return _target_hunter


func _nearest_hunter(point: Vector2) -> PlayerBase:
	var best: PlayerBase = null
	var best_d: float = INF
	for h: PlayerBase in _world.get_hunters():
		if not _can_target(h):
			continue
		var d: float = point.distance_squared_to(Vector2(h.global_position.x, h.global_position.z))
		if d < best_d:
			best_d = d
			best = h
	return best


## A shared alert or reaction points at a place: the hunter standing nearest to it becomes the target.
func _retarget_near(point: Vector2) -> void:
	var h: PlayerBase = _nearest_hunter(point)
	if h != null:
		_target_hunter = h


func _target_xz() -> Vector2:
	return Vector2(_target_hunter.global_position.x, _target_hunter.global_position.z)


func _has_line_of_sight(player: PlayerBase) -> bool:
	if not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return true
	if _los_query == null:
		_los_query = PhysicsRayQueryParameters3D.new()
		_los_query.collision_mask = Layers.MASK_LINE_OF_SIGHT
		_los_query.collide_with_areas = false
		_los_query.collide_with_bodies = true
	_los_query.from = global_position + Vector3(0.0, EYE_HEIGHT_M * body_scale, 0.0)
	_los_query.to = player.get_eye_position()
	return space.intersect_ray(_los_query).is_empty()


func _after_perception() -> void:
	if _detects:
		_threat = _target_xz()
		# H6: in the horde a calm boar only alerts its herd if it would charge that hunter; otherwise it keeps
		# running to the barn (the detection is ignored).
		var ignored: bool = _horde and _is_calm() and not _wants_charge(get_xz().distance_to(_threat), false)
		if not ignored:
			herd.last_detect_time = _now()
			if _is_calm():
				herd.raise_alert(self, _threat)
				return
	if state == Ids.BS_WANDER or state == Ids.BS_TO_CROP or (state == Ids.BS_EAT and not _using_bait):
		if _try_take_bait():
			_enter_to_bait()


func _is_calm() -> bool:
	return state == Ids.BS_WANDER or state == Ids.BS_TO_CROP or state == Ids.BS_TO_BAIT \
		or state == Ids.BS_EAT or (state == Ids.BS_FLEE and _flee_resting)


# --- Decisions -----------------------------------------------------------------------------------

func _wants_charge(dist: float, herd_hit: bool) -> bool:
	if _charge_speed <= 0.0 or _charges_done >= _max_charges:
		return false
	if _acquire_target() == null or _world.is_hunt_over():
		return false
	match _aggression:
		&"always":
			return true
		&"provoked":
			return _engaged or herd_hit or dist <= _aggro_radius
		&"defend_in_herd":
			return not wounded and herd.alive_count() >= 2 and dist <= _aggro_radius
	return false


func _decide(threat: Vector2, herd_hit: bool) -> void:
	var dist: float = get_xz().distance_to(threat)
	if _wants_charge(dist, herd_hit):
		_engaged = true
		_begin_attack(dist)
	else:
		_enter_flee()


func _begin_attack(dist: float) -> void:
	if dist <= _charge_max_dist * CHARGE_START_FRAC:
		_enter_scrape()
	else:
		_enter_approach()


## After recover / dog release: charge again, flee, or go back to feeding.
func _reevaluate() -> void:
	if _acquire_target() == null or _world.is_hunt_over():
		_resume()
		return
	_threat = _target_xz()
	var dist: float = get_xz().distance_to(_threat)
	var in_reach: bool = dist <= maxf(_vision_range, _aggro_radius) * DISENGAGE_RANGE_MULT
	if in_reach and _wants_charge(dist, false):
		_begin_attack(dist)
	elif _aggression == &"always":
		_resume()
	else:
		_enter_flee()


## Back to the calm routine without resetting the feeding trip.
func _resume() -> void:
	_end_encounter()
	if _bait_valid():
		_enter_to_bait()
	elif _now() < herd.wander_end_time:
		_enter_wander()
	else:
		_enter_to_crop()


func _begin_feeding_trip() -> void:
	_end_encounter()
	if _bait_valid() or _try_take_bait():
		_enter_to_bait()
	else:
		_enter_to_crop()


func _end_encounter() -> void:
	_charges_done = 0
	_engaged = false
	_approaching = false


# --- States: calm --------------------------------------------------------------------------------

func _enter_wander() -> void:
	_leave_activity()
	_pick_wander_target()
	_set_state(Ids.BS_WANDER)


func _pick_wander_target() -> void:
	var rng: RandomNumberGenerator = _world.rng
	var ang: float = rng.randf_range(0.0, TAU)
	var rad: float = sqrt(rng.randf()) * WANDER_RADIUS_M
	_target = Steering.clamp_to_rect(herd.anchor + Vector2(cos(ang), sin(ang)) * rad, _world.get_map_rect(), MAP_MARGIN_M)
	_leg_until = _now() + WANDER_LEG_TIMEOUT_S
	_pause_until = 0.0


func _tick_wander(delta: float) -> void:
	var now: float = _now()
	if now >= herd.wander_end_time:
		_begin_feeding_trip()
		return
	if now < _pause_until:
		return
	if _pause_until > 0.0:
		_pick_wander_target()
	var dist: float = get_xz().distance_to(_target)
	if dist < ARRIVE_M or now > _leg_until:
		_pause_until = now + _world.rng.randf_range(WANDER_PAUSE_MIN_S, WANDER_PAUSE_MAX_S)
		return
	_steer(Steering.seek(get_xz(), _target), _speed_for(_walk_speed), delta)


func _enter_to_crop() -> void:
	_leave_activity()
	if _horde:
		_target = _world.get_horde_eat_point(boar_id)   # H2: its own spot on the eat ring of the barn
		# C2: around the corn and out of the barn shed, planned once for the whole trip.
		_route = HordeRoute.plan(get_xz(), _target, _world.horde_route_obstacles, _route_corner_out)
		_route_i = 0
		_set_state(Ids.BS_TO_CROP)
		return
	herd.ensure_crop_target(_world.crop.get_rects(), _now(), _world.rng)
	_target = _spread_point(herd.crop_target, HERD_SPREAD_M, herd.crop_rect)
	_set_state(Ids.BS_TO_CROP)


func _tick_to_crop(delta: float) -> void:
	var dist: float = get_xz().distance_to(_target)
	if dist < ARRIVE_M:
		_enter_eat()
		return
	# H3: the horde runs to the barn (limping if wounded).
	var base: float = _run_speed * _to_barn_frac if _horde else _walk_speed
	if _horde:
		# C2: detour points first (the last route point is _target, reached with ARRIVE_M as always).
		while _route_i < _route.size() - 1 and get_xz().distance_to(_route[_route_i]) < _route_arrive:
			_route_i += 1
		if _route_i < _route.size() - 1:
			_steer(Steering.seek(get_xz(), _route[_route_i]), _speed_for(base), delta)
			return
		# Eat points next to the barn corners sit right by its steering circles: circles beyond the eat point do not
		# push the boar aside (resolve still keeps it out of them).
		_steer(Steering.seek(get_xz(), _target), _speed_for(base) * Steering.arrive_scale(dist, SLOW_RADIUS_M), delta,
			minf(AVOID_LOOKAHEAD_M, dist))
		return
	_steer(Steering.seek(get_xz(), _target), _speed_for(base) * Steering.arrive_scale(dist, SLOW_RADIUS_M), delta)


func _enter_to_bait() -> void:
	_leave_activity()
	var ang: float = float(boar_id) * 2.4
	_target = _bait.get_xz() + Vector2(cos(ang), sin(ang)) * (BAIT_RING_M + _radius)
	_set_state(Ids.BS_TO_BAIT)


func _tick_to_bait(delta: float) -> void:
	if not _bait_valid():
		_drop_bait()
		_begin_feeding_trip()
		return
	var dist: float = get_xz().distance_to(_target)
	if dist < ARRIVE_M:
		_enter_eat()
		return
	var trot: float = lerpf(_walk_speed, _run_speed, TROT_FRAC)
	_steer(Steering.seek(get_xz(), _target), _speed_for(trot) * Steering.arrive_scale(dist, SLOW_RADIUS_M), delta)


func _enter_eat() -> void:
	_eat_shift_time = _now() + _world.rng.randf_range(EAT_SHIFT_MIN_S, EAT_SHIFT_MAX_S)
	_target = get_xz()
	_set_state(Ids.BS_EAT)
	_set_eating_here(true)


func _tick_eat(delta: float) -> void:
	if _using_bait:
		if not _bait_valid():
			_drop_bait()
			_set_eating_here(false)
			_begin_feeding_trip()
		return
	var now: float = _now()
	var dist: float = get_xz().distance_to(_target)
	if dist > ARRIVE_M:
		_steer(Steering.seek(get_xz(), _target), _speed_for(_walk_speed), delta)
		return
	if not _eating_here:
		_set_eating_here(true)
	if _horde:
		return   # H4: eats in place at the barn, never shifts
	if now >= _eat_shift_time:
		_eat_shift_time = now + _world.rng.randf_range(EAT_SHIFT_MIN_S, EAT_SHIFT_MAX_S)
		_target = _spread_point(get_xz(), EAT_SHIFT_RADIUS_M, herd.crop_rect)
		if get_xz().distance_to(_target) > ARRIVE_M:
			_set_eating_here(false)


## Head down + crop drain (the bait holds the boar without draining).
func _set_eating_here(on: bool) -> void:
	_eating_here = on
	_visual.set_eating(on)
	if on and not _using_bait:
		_world.crop.register_eater(boar_id, _drain_pct_per_s * _world.crop_drain_mult, get_xz())
	else:
		_world.crop.unregister_eater(boar_id)


# --- States: alert / approach --------------------------------------------------------------------

func _enter_alert(is_source: bool) -> void:
	_leave_activity()
	_approaching = false
	_set_state(Ids.BS_ALERT)
	_visual.play_alert()
	if is_source or _world.rng.randf() < SNORT_CHANCE:
		Sfx.play_3d(&"boar_snort_alert", global_position, 0.0, _voice_pitch())


## Aggressive boar too far for a charge: runs at the player, then scrapes. Reported as "alert"
## (the contract has no state id for closing in).
func _enter_approach() -> void:
	_leave_activity()
	_approaching = true
	if state != Ids.BS_ALERT:
		_set_state(Ids.BS_ALERT)
	_state_time = 0.0


func _tick_alert(delta: float) -> void:
	if _approaching:
		_tick_approach(delta)
		return
	_face(_threat, delta, 1.0)
	if _state_time < _alert_time:
		return
	# The herd acts as one: members wait for the leader's verdict.
	var leader: Boar = herd.get_leader()
	if leader != null and leader != self and leader.is_alerting():
		return
	if _now() - herd.last_detect_time <= ALERT_MEMORY_S:
		herd.raise_reaction(_threat, false)
		if state == Ids.BS_ALERT and not _approaching:
			_decide(_threat, false)
	else:
		_resume()


func _tick_approach(delta: float) -> void:
	if _acquire_target() == null or _world.is_hunt_over():
		_resume()
		return
	_threat = _target_xz()
	var dist: float = get_xz().distance_to(_threat)
	if dist <= _charge_max_dist * CHARGE_START_FRAC:
		_enter_scrape()
		return
	if _state_time > APPROACH_TIMEOUT_S:
		if _aggression == &"always":
			_resume()
		else:
			_enter_flee()
		return
	_steer(Steering.seek(get_xz(), _threat), _speed_for(_run_speed), delta)


# --- States: flee --------------------------------------------------------------------------------

func _enter_flee() -> void:
	if _horde:
		_horde_regroup()
		return
	_leave_activity()
	_release_bait()
	_approaching = false
	_flee_resting = false
	_plan_flee()
	if state != Ids.BS_FLEE:
		_set_state(Ids.BS_FLEE)
		if type_id == Ids.PIGLET or wounded:
			Sfx.play_3d(&"boar_squeal", global_position, QUIET_DB, _voice_pitch())
	_state_time = 0.0


## H5: nobody flees in the horde. A boar on its way to (or eating at) the barn carries on; any other goes back
## to the barn, letting go of a bait.
func _horde_regroup() -> void:
	_approaching = false
	_end_encounter()
	if (state == Ids.BS_TO_CROP or state == Ids.BS_EAT) and not _using_bait:
		return
	_release_bait()
	_enter_to_crop()


func _plan_flee() -> void:
	var pos: Vector2 = get_xz()
	var retreat: Vector2 = herd.get_retreat(_threat, pos, _world.retreat_zones, _now())
	if pos.distance_to(retreat) < FLEE_ARRIVE_M * 2.0:
		# Already at the refuge and still threatened: run straight away from the hunter.
		retreat = pos + Steering.flee(pos, _threat) * FLEE_AWAY_M
	_target = Steering.clamp_to_rect(_spread_point(retreat, FLEE_SPREAD_M, _world.get_map_rect()),
		_world.get_map_rect(), MAP_MARGIN_M)
	_flee_replan_time = _now() + FLEE_REPLAN_S


func _tick_flee(delta: float) -> void:
	var now: float = _now()
	if _flee_resting:
		if now >= herd.rest_until:
			_begin_feeding_trip()
		return
	var dist: float = get_xz().distance_to(_target)
	if dist < FLEE_ARRIVE_M:
		_flee_resting = true
		if herd.rest_until < now:
			herd.rest_until = now + _world.rng.randf_range(_rest_min, _rest_max)
		return
	_steer(Steering.seek(get_xz(), _target), _speed_for(_run_speed), delta)


# --- States: scrape / charge / recover -----------------------------------------------------------

func _enter_scrape() -> void:
	_leave_activity()
	_approaching = false
	_set_state(Ids.BS_SCRAPE)
	_visual.play_scrape()
	Sfx.play_3d(&"boar_scrape", global_position, 0.0, _voice_pitch())
	Sfx.play_3d(&"boar_grunt", global_position, 0.0, _voice_pitch())


func _tick_scrape(delta: float) -> void:
	if _acquire_target() == null or _world.is_hunt_over():
		_resume()
		return
	_threat = _target_xz()
	_face(_threat, delta, 1.0)
	if _state_time >= _telegraph_s:
		_enter_charge()


func _enter_charge() -> void:
	var pos: Vector2 = get_xz()
	var to: Vector2 = _threat - pos
	var dist: float = to.length()
	_charge_dir = to / dist if dist > 0.01 else Steering.dir_from_yaw(_yaw)
	_yaw = Steering.yaw_from_dir(_charge_dir)   # direction is locked from here on
	_charge_travelled = 0.0
	_charge_limit = minf(dist + CHARGE_OVERSHOOT_M, _charge_max_dist)
	_charge_hit_done = false
	_charges_done += 1
	_charge_serial += 1
	_set_state(Ids.BS_CHARGE)
	Sfx.play_3d(&"boar_charge_roar", global_position, ROAR_DB, _voice_pitch())


func _tick_charge(delta: float) -> void:
	var speed: float = _speed_for(_charge_speed)
	var before: Vector2 = get_xz()
	_move_to(before + _charge_dir * speed * delta)
	var moved: float = get_xz().distance_to(before)
	_speed = speed
	_charge_travelled += moved
	if _try_charge_hit():
		_enter_recover()
		return
	if _charge_travelled >= _charge_limit or moved < speed * delta * CHARGE_BLOCKED_FRAC:
		_enter_recover()


## Section 8.3: snout within reach and a hunter in the frontal half-circle; once per charge.
## Only hunters of this machine are judged here; a remote victim judges on its own machine (C_CHARGE_HIT).
func _try_charge_hit() -> bool:
	if _charge_hit_done or _world.is_hunt_over():
		return false
	for h: PlayerBase in _world.get_hunters():
		if not h.is_local() or not h.is_alive():
			continue
		if not charge_hits(get_xz(), _charge_dir, body_scale, position.y, h.global_position):
			continue
		_charge_hit_done = true
		h.apply_damage(_charge_damage, global_position, _knockback_mps)
		_visual.play_attack()
		attacked.emit(self, h.slot)
		return true
	return false


func _enter_recover() -> void:
	_set_state(Ids.BS_RECOVER)


func _tick_recover(delta: float) -> void:
	if _state_time < RECOVER_SLIDE_S:
		# Momentum carries it past the hunter before it can turn around.
		var k: float = 1.0 - _state_time / RECOVER_SLIDE_S
		var speed: float = _speed_for(_charge_speed) * RECOVER_SLIDE_SPEED_FRAC * k
		_move_to(get_xz() + Steering.dir_from_yaw(_yaw) * speed * delta)
		_speed = speed
	else:
		_face(_threat, delta, RECOVER_TURN_FRAC)
	if _state_time >= maxf(_recover_s, RECOVER_SLIDE_S):
		_reevaluate()


# --- States: dog ---------------------------------------------------------------------------------

func _tick_dog_locked(delta: float) -> void:
	if _dog == null or not is_instance_valid(_dog) or _now() >= _dog_until:
		_dog = null
		_reevaluate()
		return
	if state == Ids.BS_BAYED:
		_face(Vector2(_dog.global_position.x, _dog.global_position.z), delta, 1.0)


func _dog_time(duration_s: float, alpha_break_free_s: float) -> float:
	# The boss breaks free like the alpha (docs/plano_horda_boss.md section 4.2 item 2).
	if (type_id == Ids.ALPHA or type_id == Ids.BOSS) and alpha_break_free_s > 0.0:
		return minf(duration_s, alpha_break_free_s)
	return duration_s


# --- Damage --------------------------------------------------------------------------------------

func _on_hit_received(hit: HitInfo) -> void:
	if state == Ids.BS_DEAD:
		return
	var final: float = hit.damage * float(_zone_mults.get(String(hit.zone), 1.0))
	if _first_shot_id == 0:
		_first_shot_id = hit.shot_id
	elif hit.shot_id != _first_shot_id:
		_multi_shot = true
	health -= final
	var shooter_slot: int = NetCodec.shot_slot(hit.shot_id)
	killer_slot = shooter_slot
	GameEvents.boar_hit.emit(boar_id, hit.zone, final, hit.position, hit.shot_id)
	hit_applied.emit(self, hit.zone, final, hit.shot_id)
	if health <= 0.0:
		_die(hit.zone)
		return
	_visual.play_hit(hit.zone)
	Sfx.play_3d(&"boar_squeal", global_position, 0.0, _voice_pitch())
	_update_wounded()
	if is_aggressive_type():
		_engaged = true
	var shooter: PlayerBase = _world.get_hunter(shooter_slot)
	var threat: Vector2 = Vector2(hit.origin.x, hit.origin.z)
	if is_instance_valid(shooter):
		threat = Vector2(shooter.global_position.x, shooter.global_position.z)
		if _can_target(shooter):
			_target_hunter = shooter
	herd.last_detect_time = _now()
	herd.raise_reaction(threat, true)


func _update_wounded() -> void:
	if wounded or health >= max_health * _wounded_frac:
		return
	wounded = true
	_visual.set_wounded(true)


func _die(zone: StringName) -> void:
	killing_zone = zone
	health = 0.0
	_leave_activity()
	_release_bait()
	for path: NodePath in HIT_ZONE_NODES.values():
		var hz: HitZone = get_node_or_null(path) as HitZone
		if hz != null:
			hz.disable()
	if _highlight:
		_visual.set_highlight(false)
		_highlight = false
	_dog = null
	_speed = 0.0
	_set_state(Ids.BS_DEAD)
	_visual.set_locomotion(0.0)
	_visual.play_death()
	Sfx.play_3d(&"boar_death", global_position, 0.0, _voice_pitch())
	set_process(false)
	died.emit(self)


# --- Motion --------------------------------------------------------------------------------------

## Base speed after the wounded penalty and the ford of a corixo (every state goes through here, so the
## charge is slowed in the water too and _tick_charge still judges "blocked" against the speed it got).
func _speed_for(base: float) -> float:
	var v: float = base * _wounded_speed_mult if wounded else base
	return v * _wade_mult if _wading else v


## Steers toward `desired` (unit XZ direction) with herd separation and obstacle avoidance.
func _steer(desired: Vector2, speed: float, delta: float, lookahead_m: float = AVOID_LOOKAHEAD_M) -> void:
	var pos: Vector2 = get_xz()
	var fwd: Vector2 = Steering.dir_from_yaw(_yaw)
	var dir: Vector2 = desired
	dir += Steering.separation(pos, self, herd.members, SEPARATION_RADIUS_M) * SEPARATION_WEIGHT
	dir += _world.obstacles.avoidance(pos, fwd, lookahead_m, _radius) * AVOID_WEIGHT
	var align: float = 1.0
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
		_yaw = Steering.turn_toward(_yaw, Steering.yaw_from_dir(dir), _turn_rate * delta)
		fwd = Steering.dir_from_yaw(_yaw)
		align = clampf(fwd.dot(dir), 0.0, 1.0)
	var v: float = speed * lerpf(MIN_ALIGN_SPEED_FRAC, 1.0, align)
	_move_to(pos + fwd * v * delta)
	_speed = v


func _face(point: Vector2, delta: float, rate_frac: float) -> void:
	var to: Vector2 = point - get_xz()
	if to.length_squared() < 0.01:
		return
	_yaw = Steering.turn_toward(_yaw, Steering.yaw_from_dir(to), _turn_rate * rate_frac * delta)


func _move_to(pos: Vector2) -> void:
	var p: Vector2 = Steering.clamp_to_rect(pos, _world.get_map_rect(), MAP_MARGIN_M)
	p = _world.obstacles.resolve(p, _radius)
	position = Vector3(p.x, _ford_y(p.x, p.y), p.y)


## Keeps the feet on the ground (or the body in the water sheet of a corixo) and tilts it with the slope.
func _settle(delta: float) -> void:
	position.y = _ford_y(position.x, position.z)
	var n: Vector3 = _world.heightmap.get_normal(position.x, position.z)
	_up = _up.lerp(n, clampf(TILT_LERP_PER_S * delta, 0.0, 1.0)).normalized()
	_apply_basis()


func _apply_basis() -> void:
	basis = basis_for(_yaw, _up)


# --- Ford (pantanal 1.0, docs/plano_pantanal.md section 4.1) --------------------------------------

## Water over the ground at (x, z), memoised for the point: _move_to and _settle land on the same XZ, so a
## boar costs one query per frame. Dry (and every map without a corixo) answers 0 with no work at all.
func _wade_depth_at(x: float, z: float) -> float:
	if x != _wade_xz.x or z != _wade_xz.y:
		_wade_xz = Vector2(x, z)
		_wade_depth = _world.get_ford_depth_at(x, z)
	return _wade_depth


## Y of the body at (x, z): the terrain when dry — the exact value of before — or the waterline minus the sink.
func _ford_y(x: float, z: float) -> float:
	return MapRoot.ford_y(_world.heightmap.get_height(x, z), _wade_depth_at(x, z), _sink_m)


## Ford state of this frame: the speed penalty while the water is at least knee deep, and one splash when it
## gets in (nothing while it stays in, nothing when it walks out).
func _update_wade() -> void:
	var depth: float = _wade_depth_at(position.x, position.z)
	var wading: bool = depth > 0.0 and depth >= _wade_min_depth
	if wading and not _wading and _now() >= _splash_until:
		_splash_until = _now() + WADE_SPLASH_COOLDOWN_S
		Sfx.play_3d(&"water_splash", global_position, QUIET_DB, WADE_SPLASH_PITCH)
	_wading = wading


func _spread_point(center: Vector2, radius: float, rect: Rect2) -> Vector2:
	var rng: RandomNumberGenerator = _world.rng
	var ang: float = rng.randf_range(0.0, TAU)
	var rad: float = sqrt(rng.randf()) * radius
	var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * rad
	return Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))


# --- Helpers -------------------------------------------------------------------------------------

func _now() -> float:
	return _world.get_elapsed_s()


func _bait_valid() -> bool:
	return _using_bait and is_instance_valid(_bait) and _bait.active


func _try_take_bait() -> bool:
	var bait: Bait = _world.find_bait(get_xz(), boar_id)
	if bait == null:
		return false
	_bait = bait
	_using_bait = true
	return true


func _drop_bait() -> void:
	_bait = null
	_using_bait = false


func _release_bait() -> void:
	if _using_bait and is_instance_valid(_bait):
		_bait.release(boar_id)
	_drop_bait()


## Stops eating (head up, crop drain off). Keeps the bait reservation.
func _leave_activity() -> void:
	if _eating_here or state == Ids.BS_EAT:
		_set_eating_here(false)


func _set_state(new_state: StringName) -> void:
	if state == new_state:
		return
	state = new_state
	_state_time = 0.0
	GameEvents.boar_state_changed.emit(boar_id, state)


func _voice_pitch() -> float:
	# Heavier animals sound deeper.
	return clampf(1.0 / body_scale, 0.75, 1.5)


func _tick_voice(delta: float) -> void:
	_voice_time -= delta
	if _voice_time > 0.0:
		return
	_voice_time = _world.rng.randf_range(GRUNT_MIN_S, GRUNT_MAX_S)
	if state == Ids.BS_EAT and _eating_here:
		if _world.rng.randf() < EAT_SOUND_CHANCE:
			Sfx.play_3d(&"boar_eat", global_position, QUIET_DB, _voice_pitch())
	elif state == Ids.BS_WANDER or state == Ids.BS_TO_CROP or state == Ids.BS_TO_BAIT:
		Sfx.play_3d(&"boar_grunt", global_position, QUIET_DB, _voice_pitch())


func _read_type(def: Dictionary) -> void:
	max_health = maxf(weight_kg * float(def.get("health_per_kg", 1.0)), 1.0)
	health = max_health
	_walk_speed = float(def.get("walk_speed_mps", 1.4))
	_run_speed = float(def.get("run_speed_mps", 7.0))
	_charge_speed = float(def.get("charge_speed_mps", 0.0))
	_turn_rate = deg_to_rad(float(def.get("turn_speed_deg_s", 200.0)))
	_aggression = StringName(String(def.get("aggression", "never")))
	_aggro_radius = float(def.get("aggro_radius_m", 0.0))
	_max_charges = int(def.get("max_charges", 0))
	_charge_damage = float(def.get("charge_damage", 0.0))
	_telegraph_s = float(def.get("charge_telegraph_s", 0.8))
	_charge_max_dist = float(def.get("charge_max_distance_m", 0.0))
	_recover_s = float(def.get("recover_s", 0.0))
	_vision_range = float(def.get("vision_range_m", 35.0))
	_cos_half_fov = cos(deg_to_rad(float(def.get("vision_fov_deg", 120.0)) * 0.5))
	_hearing_mult = float(def.get("hearing_mult", 1.0))
	_alert_time = float(def.get("alert_time_s", 1.0))
	_drain_pct_per_s = float(def.get("crop_drain_pct_per_s", 0.1))
	_wounded_frac = float(def.get("wounded_health_frac", 0.35))
	_wounded_speed_mult = float(def.get("wounded_speed_mult", 0.6))
	_rest_min = float(def.get("flee_rest_min_s", 20.0))
	_rest_max = maxf(float(def.get("flee_rest_max_s", 35.0)), _rest_min)
	_dog_damage_per_s = float(def.get("dog_damage_per_s", 0.0))


func _build_visual() -> void:
	var node: Node = AssetLoader.instantiate(ScenePaths.BOAR_VISUAL)
	_visual = node as BoarVisualBase
	if _visual == null:
		if node != null:
			node.free()
		_visual = BoarVisualBase.create_fallback()
	_visual.name = "Visual"
	_visual.setup(type_id, weight_kg)
	_visual.scale = Vector3.ONE * body_scale
	add_child(_visual)


func _build_hit_zones() -> void:
	for hz: HitZone in make_hit_zones(self, boar_id, body_scale):
		if not hz.hit_received.is_connected(_on_hit_received):
			hz.hit_received.connect(_on_hit_received)
