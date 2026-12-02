class_name Predator
extends Node3D
## One biome predator of the hazards front (docs/plano_pantanal.md sections 3, 4.3 and 5.1): the caiman (F3) and
## the anaconda (F4, an "ambusher": stalk_speed_mps 0, single_use, it never moves and waits on the bank).
## Host / solo only: on a network client the HazardManager builds no Predator at all and the HuntReplica shows a
## PredatorPuppet instead.
##
## No physics body (R2, docs/arquitetura.md section 8.6): XZ is integrated by hand with src/boars/steering.gd,
## Y comes from HuntWorld.get_height and from the waterline of its WaterBody, and the only presence it has in
## the world are the two HitZone children (head and body, the same layer as a boar's). It runs in _process,
## never in _physics_process, and allocates nothing per frame (the hunter list is only walked once per
## perception interval, docs/arquitetura.md section 13.1).
##
## Every number comes from data/hazards.json "predators" (Data.get_predator_def), so the same class serves the
## anaconda of F4 with single_use / stalk_speed_mps 0 and no new code.
##
## State machine (Ids.PS_*):
##   submerged  resting in the water, only the eyes show. Nobody near.
##   basking    resting with a hunter inside warn_radius_m who has NOT stepped into the water: the animal is
##              visible on the surface, watching. (Contract note: the plan names the state and leaves its
##              meaning open; this is the reading that costs no new balance number and keeps the promise of
##              "warn before it hurts" — the hunter sees the caiman before stepping in.)
##   stalk      the hunter stood in water at least notice_depth_m deep for notice_s seconds: it closes in at
##              stalk_speed_mps, never leaving shore_margin_m of the water.
##   lunge      lunge_telegraph_s of visible wind-up (hiss + rising out of the water) and then the dash at
##              lunge_speed_mps; touching the hunter within trigger_radius_m deals lunge_damage and holds.
##   hold       the victim is held (PlayerBase.set_held): hold_damage_per_s on the victim's own machine and a
##              drag towards the middle of the water at drag_speed_mps.
##   retreat    back to the spawn point for retreat_s, deaf to everything, then submerged again.

## The predator died (health reached 0). The HazardManager drops it and the host sends EV_PREDATOR_DEATH.
signal died(predator: Predator)
## It grabbed (on = true) or let go of (false) a hunter that is NOT local to this machine: the host turns this
## into EV_HUNTER_HELD. A local victim is driven straight through PlayerBase.set_held, with no protocol.
signal held_changed(predator: Predator, victim_slot: int, on: bool)

# --- Sounds (docs/plano_pantanal.md: ids owned by the art-director; absent ids are simply not played) ---
# F4: one set per species. A kind or an id that is not here (or has no file) is simply not played (Sfx.has_sound).
const SOUND_HISS: StringName = &"hiss"
const SOUND_BITE: StringName = &"bite"
const SOUND_DEATH: StringName = &"death"
const SOUNDS: Dictionary = {
	Ids.H_CAIMAN: {&"hiss": &"caiman_hiss", &"bite": &"caiman_bite", &"death": &"caiman_death"},
	Ids.H_ANACONDA: {&"hiss": &"snake_hiss", &"bite": &"snake_bite", &"death": &"snake_death"},
}

# --- Visual submersion per state (docs/arquitetura.md section 7.14, not balance) ---
const SUB_SUBMERGED: float = 1.0
const SUB_BASKING: float = 0.6
const SUB_STALK: float = 0.85
const SUB_LUNGE: float = 0.2
const SUB_LAND: float = 0.0
const SUB_EPS: float = 0.02      # smaller changes than this are not pushed to the visual

const HIT_ZONE_NODES: Dictionary = {&"head": ^"HitHead", &"body": ^"HitBody"}

var predator_id: int = -1
var kind: StringName = &""
var state: StringName = Ids.PS_SUBMERGED
var health: float = 0.0
var max_health: float = 0.0

var _world: HuntWorld = null
var _water: WaterBody = null
var _home: Vector2 = Vector2.ZERO
var _xz: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _visual: PredatorVisualBase = null
var _zone_mults: Dictionary = {}

# Data (cached, typed).
var _notice_s: float = 0.0
var _notice_depth: float = 0.0
var _trigger_radius: float = 0.0
var _stalk_speed: float = 0.0
var _lunge_speed: float = 0.0
var _telegraph_s: float = 0.0
var _lunge_damage: float = 0.0
var _hold_damage_per_s: float = 0.0
var _drag_speed: float = 0.0
var _retreat_s: float = 0.0
var _shore_margin: float = 0.0
var _warn_radius: float = 0.0
var _turn_rate: float = PI
var _single_use: bool = false
var _reward_money: int = 0
var _struggle_s: float = 0.0
var _perception_interval: float = 0.2

# State.
var _state_time: float = 0.0
var _perception_timer: float = 0.0
var _notice_acc: float = 0.0
var _target: PlayerBase = null
var _victim: PlayerBase = null
var _victim_local: bool = false
var _dash_time: float = 0.0        # seconds since the telegraph ended (0 while winding up)
var _hold_time: float = 0.0
var _spent: bool = false           # single_use: this one already had its encounter
var _releasing: bool = false       # guard: we are the ones letting go, do not react to our own hunter_freed
var _warned: bool = false          # hazard_warning of this approach already sent
var _sub_shown: float = -1.0       # last submersion pushed to the visual


## `water` is the body it lives in (the Marker3D of PredatorSpawns falls inside it) and `home_xz` its resting
## spot. `world` only needs get_height / get_hunters, so a plain HuntWorld is enough for a test without a scene.
func setup(p_id: int, p_kind: StringName, world: HuntWorld, water: WaterBody, home_xz: Vector2) -> void:
	predator_id = p_id
	kind = p_kind
	_world = world
	_water = water
	_home = home_xz
	_xz = home_xz
	name = "Predator_%d" % predator_id
	_read_data(Data.get_predator_def(kind))
	_zone_mults = Data.get_boar_rules().get("zone_multipliers", {})
	_perception_interval = maxf(float(Data.get_game().get("hunt", {}).get("boar_perception_interval_s", 0.2)), 0.02)
	_perception_timer = fmod(float(maxi(predator_id, 0)) * 0.37, 1.0) * _perception_interval
	_build_visual()
	_build_hit_zones()
	if not GameEvents.hunter_freed.is_connected(_on_hunter_freed):
		GameEvents.hunter_freed.connect(_on_hunter_freed)


## Places it on its resting spot, submerged. Call after add_child.
func start() -> void:
	_set_state(Ids.PS_SUBMERGED)
	_apply_pose()


func is_alive() -> bool:
	return health > 0.0


func get_xz() -> Vector2:
	return _xz


func get_yaw() -> float:
	return _yaw


func get_state() -> StringName:
	return state


func get_reward_money() -> int:
	return _reward_money


## Slot of the hunter being held, NetCodec.NO_SLOT when none (the target_slot byte of R_PREDATOR).
func get_target_slot() -> int:
	if _victim != null and is_instance_valid(_victim):
		return _victim.slot
	return NetCodec.NO_SLOT


func is_holding() -> bool:
	return state == Ids.PS_HOLD and _victim != null and is_instance_valid(_victim)


func get_hit_zone(zone: StringName) -> HitZone:
	if not HIT_ZONE_NODES.has(zone):
		return null
	return get_node_or_null(HIT_ZONE_NODES[zone] as NodePath) as HitZone


## The hunter of `for_slot` says it got free (knife, struggle, or an ally). Any slot but the one held is ignored.
## Returns true when this predator was the one holding it.
func release_grab(for_slot: int) -> bool:
	if not is_holding() or _victim.slot != for_slot:
		return false
	_end_hold()
	_enter_retreat()
	return true


# --- Frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


## One step of the machine. Public so a test can drive the clock without frames.
func tick(delta: float) -> void:
	if not is_alive() or _world == null or _water == null:
		return
	_state_time += delta
	if state != Ids.PS_HOLD:
		_perception_timer -= delta
		if _perception_timer <= 0.0:
			_perception_timer += _perception_interval
			_perceive(_perception_interval)
	match state:
		Ids.PS_SUBMERGED, Ids.PS_BASKING:
			_tick_rest(delta)
		Ids.PS_STALK:
			_tick_stalk(delta)
		Ids.PS_LUNGE:
			_tick_lunge(delta)
		Ids.PS_HOLD:
			_tick_hold(delta)
		Ids.PS_RETREAT:
			_tick_retreat(delta)
	_apply_pose()
	_refresh_submersion()


# --- Perception ----------------------------------------------------------------------------------

## One walk of the hunter list per perception interval (no allocation per frame, section 13.1). Two candidates
## come out of it: the nearest hunter it can actually take (standing in water at least notice_depth_m deep, or
## already within trigger_radius_m, and close enough to the water for the shore margin) and, failing that, the
## nearest hunter of all, which only decides whether it suns itself or stays under.
## Co-op note: a dry hunter standing closer never shields the one who stepped into the water.
func _perceive(dt: float) -> void:
	if state == Ids.PS_RETREAT or _spent:
		return
	var prey: PlayerBase = null
	var prey_d: float = INF
	var nearest: PlayerBase = null
	var nearest_d: float = INF
	for h: PlayerBase in _world.get_hunters():
		if not _can_target(h):
			continue
		var at: Vector3 = h.global_position
		var d: float = _xz.distance_squared_to(Vector2(at.x, at.z))
		if d < nearest_d:
			nearest_d = d
			nearest = h
		var takeable: bool = _wade_depth(at) >= _notice_depth or sqrt(d) <= _trigger_radius
		if takeable and d < prey_d and _reachable(h):
			prey_d = d
			prey = h
	_target = prey if prey != null else nearest
	if nearest == null:
		_notice_acc = 0.0
		_warned = false
		return
	if prey != null:
		_notice_acc += dt
	else:
		_notice_acc = maxf(_notice_acc - dt, 0.0)
		_warned = false
	if state != Ids.PS_SUBMERGED and state != Ids.PS_BASKING:
		return
	if prey != null and _notice_acc >= _notice_s:
		_enter_stalk(prey)
	elif _distance_to(nearest) <= _warn_radius:
		if state != Ids.PS_BASKING:
			_set_state(Ids.PS_BASKING)
	elif state != Ids.PS_SUBMERGED:
		_set_state(Ids.PS_SUBMERGED)


func _can_target(h: PlayerBase) -> bool:
	return h != null and is_instance_valid(h) and h.is_inside_tree() and h.is_alive() and h.is_present()


## Metres of water over the FEET of whoever stands there, inside this body (0 = dry or out of it). Same rule as
## HazardManager.get_wade_depth_at: the Y of the feet against the waterline, never the terrain query (section 4.2).
func _wade_depth(at: Vector3) -> float:
	var s: Vector2 = _water.sample_xz(at.x, at.z)
	if s.x > _water.radius_m:
		return 0.0
	return maxf(s.y - MapRoot.WATER_SURFACE_BELOW_RIM_M - at.y, 0.0)


func _distance_to(h: PlayerBase) -> float:
	return _xz.distance_to(Vector2(h.global_position.x, h.global_position.z))


## True while the hunter is close enough to the water for the predator to get to it without breaking the
## shore_margin_m promise (docs/plano_pantanal.md R3: the margin is safe ground, always).
func _reachable(h: PlayerBase) -> bool:
	var at: Vector2 = Vector2(h.global_position.x, h.global_position.z)
	return _water.distance_xz(at.x, at.y) <= _water.radius_m + _shore_margin + _trigger_radius


# --- States --------------------------------------------------------------------------------------

func _tick_rest(_delta: float) -> void:
	pass   # it sleeps: the move out of here is decided in _perceive


func _enter_stalk(target: PlayerBase) -> void:
	_target = target
	_set_state(Ids.PS_STALK)
	_warn(target)


## Warns before it hurts (docs/plano_pantanal.md section 2): HUD message plus the hiss, once per approach and
## only when the hunter is inside warn_radius_m.
func _warn(target: PlayerBase) -> void:
	if _warned or _distance_to(target) > _warn_radius:
		return
	_warned = true
	GameEvents.hazard_warning.emit(kind, global_position)
	_play_sound(SOUND_HISS)


func _tick_stalk(delta: float) -> void:
	if not _can_target(_target) or not _reachable(_target):
		_give_up()
		return
	_warn(_target)
	var to: Vector2 = Vector2(_target.global_position.x, _target.global_position.z)
	_move(Steering.seek(_xz, to), _stalk_speed, delta)
	if _xz.distance_to(to) <= _lunge_range():
		_set_state(Ids.PS_LUNGE)
		_dash_time = 0.0
		_play_sound(SOUND_HISS)


## How far out a lunge can start: what the dash covers in its own telegraph time (derived from the data, so the
## wind-up is always long enough to be read and short enough to connect).
func _lunge_range() -> float:
	return maxf(_lunge_speed * _telegraph_s, _trigger_radius)


func _tick_lunge(delta: float) -> void:
	if not _can_target(_target):
		_give_up()
		return
	var to: Vector2 = Vector2(_target.global_position.x, _target.global_position.z)
	if _state_time < _telegraph_s:
		_face(to, delta)   # visible wind-up: it rises out of the water and turns, almost still
		return
	_dash_time += delta
	_move(Steering.seek(_xz, to), _lunge_speed, delta)
	if _xz.distance_to(to) <= _trigger_radius:
		_begin_hold(_target)
		return
	if _dash_time >= _telegraph_s:
		_give_up()   # the dash missed: back to the water (an ambusher: back to its post)


## F4: an ambusher (stalk_speed_mps <= 0, the anaconda) never leaves its post, so it has nowhere to retreat to. When
## the chase ends without a grab (the target died, left reach, or slipped the lunge) it goes back to resting,
## STILL ARMED. Sending it to `retreat` (retreat_s 999 for the anaconda) would disarm it for good after a hunter who
## merely walked by, without it ever having been seen. A grab is different: single_use spends it (_spent). The caiman
## keeps its retreat.
func _give_up() -> void:
	if not _is_ambusher():
		_enter_retreat()
		return
	_target = null
	_notice_acc = 0.0
	_warned = false
	_set_state(Ids.PS_SUBMERGED)


## F4: "ambusher" = it does not move at all (stalk_speed_mps <= 0). Derived from the data, no kind is named here.
func _is_ambusher() -> bool:
	return _stalk_speed <= 0.0


func _begin_hold(victim: PlayerBase) -> void:
	_victim = victim
	_victim_local = victim.is_local()
	_hold_time = 0.0
	_set_state(Ids.PS_HOLD)
	_play_sound(SOUND_BITE)
	if _visual != null:
		_visual.play_attack()
	if _victim_local:
		# The victim's own machine judges the damage (R1): here that machine is this one. Both the bite and the
		# hold damage are applied by the Player, from the numbers pushed just below.
		_push_grab(victim)
		victim.set_held(true, global_position)
	else:
		# A remote hunter: the host only tells it (EV_HUNTER_HELD) and its machine applies everything.
		held_changed.emit(self, victim.slot, true)
	if _single_use:
		_spent = true


## Pushes the per-kind grab numbers into the Player before set_held (the same push pattern the HazardManager
## uses for set_hazard_state / set_status: package B hands the data to package A).
func _push_grab(victim: PlayerBase) -> void:
	if victim.has_method(&"set_held_source"):
		victim.call(&"set_held_source", kind, _hold_damage_per_s, _drag_speed, _trigger_radius, _lunge_damage)


func _tick_hold(delta: float) -> void:
	_hold_time += delta
	if not _can_target(_victim):
		_end_hold()
		_enter_retreat()
		return
	if _victim_local and not _victim.is_held():
		_end_hold()      # the victim got free on its own (knife, struggle)
		_enter_retreat()
		return
	if _hold_time >= _struggle_s + _retreat_s:
		_end_hold()      # watchdog: a remote victim always frees itself by struggle_s, this is that plus slack
		_enter_retreat()
		return
	# Drags towards the middle of the water; the victim's machine follows this position at drag_speed_mps.
	# F4: the target is the point of the water axis nearest to here, not _home. The caiman lives inside the water, so
	# for it this is practically the same; the anaconda's home is the bank, and _home would pull the victim OUT.
	_move(Steering.seek(_xz, _axis_point_near(_xz)), _drag_speed, delta)
	if _victim_local:
		_victim.set_held(true, global_position)


func _end_hold() -> void:
	if _victim == null:
		return
	var victim: PlayerBase = _victim
	var slot: int = victim.slot if is_instance_valid(victim) else NetCodec.NO_SLOT
	_victim = null
	_releasing = true
	if _victim_local and is_instance_valid(victim):
		victim.set_held(false, global_position)
	elif slot != NetCodec.NO_SLOT:
		held_changed.emit(self, slot, false)
	_releasing = false


func _enter_retreat() -> void:
	_target = null
	_notice_acc = 0.0
	_warned = false
	_set_state(Ids.PS_RETREAT)


func _tick_retreat(delta: float) -> void:
	if _xz.distance_to(_home) > _trigger_radius:
		_move(Steering.seek(_xz, _home), _stalk_speed, delta)
	if _state_time >= _retreat_s:
		_set_state(Ids.PS_SUBMERGED)


## The hunter of that slot reported itself free (knife, struggle, or an ally's bullet). Only for a LOCAL victim:
## a remote one is released by its C_GRAB_ESCAPE through release_grab, which is the only authority that counts
## (on its machine the bus says nothing to this one).
func _on_hunter_freed(slot: int, _kind: StringName) -> void:
	if _releasing or not is_holding() or not _victim_local or _victim.slot != slot:
		return
	_victim = null
	_enter_retreat()


# --- Motion (no physics body, R2) ----------------------------------------------------------------

## Integrates XZ towards `dir` at `speed`, turning at turn_speed_deg_s, and never lets the animal get farther
## than shore_margin_m from the water region: that clamp is a hard lock on the position, not a wish of the
## steering (docs/plano_pantanal.md R3).
func _move(dir: Vector2, speed: float, delta: float) -> void:
	if speed <= 0.0:
		return   # the anaconda (stalk_speed_mps 0) never moves: it waits in the reeds
	if dir.length_squared() > 0.000001:
		_yaw = Steering.turn_toward(_yaw, Steering.yaw_from_dir(dir.normalized()), _turn_rate * delta)
	var fwd: Vector2 = Steering.dir_from_yaw(_yaw)
	_xz = _clamp_to_water(_xz + fwd * speed * delta)


func _face(point: Vector2, delta: float) -> void:
	var to: Vector2 = point - _xz
	if to.length_squared() > 0.000001:
		_yaw = Steering.turn_toward(_yaw, Steering.yaw_from_dir(to.normalized()), _turn_rate * delta)


## Pulls a position back inside "distance to the water region <= shore_margin_m".
func _clamp_to_water(p: Vector2) -> Vector2:
	var limit: float = _water.radius_m + _shore_margin
	var d: float = _water.distance_xz(p.x, p.y)
	if d <= limit:
		return p
	var axis: Vector2 = _axis_point_near(p)
	var out: Vector2 = p - axis
	if out.length_squared() < 0.000001:
		return axis
	return axis + out.normalized() * limit


## Point of the body's axis nearest to p (the centre for a pond, the projection on the polyline for a corixo).
func _axis_point_near(p: Vector2) -> Vector2:
	var c: Vector2 = _water.center_xz()
	if not _water.is_channel():
		return c
	var pr: Vector3 = WaterBody.project_path(_water.points, p - c)
	var i: int = clampi(int(pr.y), 0, _water.points.size() - 2)
	return c + _water.points[i].lerp(_water.points[i + 1], clampf(pr.z, 0.0, 1.0))


## Distance from this predator to the water region (0 = inside it). Tests check it never passes shore_margin_m.
func distance_to_water() -> float:
	if _water == null:
		return 0.0
	return maxf(_water.distance_xz(_xz.x, _xz.y) - _water.radius_m, 0.0)


func _apply_pose() -> void:
	var ground: float = _world.get_height(_xz.x, _xz.y)
	var y: float = ground
	var s: Vector2 = _water.sample_xz(_xz.x, _xz.y)
	if s.x <= _water.radius_m:
		y = maxf(ground, s.y - MapRoot.WATER_SURFACE_BELOW_RIM_M)
	position = Vector3(_xz.x, y, _xz.y)
	basis = Basis.from_euler(Vector3(0.0, _yaw, 0.0))


# --- Damage --------------------------------------------------------------------------------------

## A bullet (or a knife) landed: the same path for a local shot and for a client's accepted C_PREDATOR_HIT.
## boar_hit is what gives the shooter its hit marker and counts the shot as a hit; its id is a PREDATOR id here,
## which is safe because no listener reads the id (Hud._on_boar_hit and HuntController._on_boar_hit ignore it)
## and both ends filter by NetCodec.shot_slot, so only the machine that fired reacts.
func _on_hit_received(hit: HitInfo) -> void:
	if not is_alive():
		return
	var final: float = hit.damage * float(_zone_mults.get(String(hit.zone), 1.0))
	health = maxf(health - final, 0.0)
	GameEvents.boar_hit.emit(predator_id, hit.zone, final, hit.position, hit.shot_id)
	if _visual != null:
		_visual.play_hit(hit.zone)
	if health <= 0.0:
		_die()


func _die() -> void:
	health = 0.0
	for path: NodePath in HIT_ZONE_NODES.values():
		var hz: HitZone = get_node_or_null(path) as HitZone
		if hz != null:
			hz.disable()
	if is_holding():
		_end_hold()   # the ally's bullet frees whoever it was holding
	_victim = null
	_target = null
	if _visual != null:
		_visual.play_death()
	_play_sound(SOUND_DEATH)
	GameEvents.predator_killed.emit(kind, global_position)
	set_process(false)
	died.emit(self)


# --- Internals -----------------------------------------------------------------------------------

func _set_state(next: StringName) -> void:
	if state == next:
		return
	state = next
	_state_time = 0.0
	if _visual != null:
		_visual.set_state(state)
	_refresh_submersion()


## How much of the animal is under water now (docs/arquitetura.md section 7.14): it also follows the position (on
## the bank it is out of the water) and the wind-up of a lunge, where it rises before the dash.
func _submersion_for(st: StringName) -> float:
	# F4: an ambusher waits on the bank (the anaconda in the reeds), never under water, even when its post is a few
	# decimetres inside the water region. Without this it would be invisible there. The caiman does not change.
	if _is_ambusher() or distance_to_water() > 0.0:
		return SUB_LAND
	match st:
		Ids.PS_BASKING:
			return SUB_BASKING
		Ids.PS_STALK:
			return SUB_STALK
		Ids.PS_LUNGE:
			if _telegraph_s > 0.0 and _state_time < _telegraph_s:
				return lerpf(SUB_STALK, SUB_LUNGE, _state_time / _telegraph_s)   # the visible rise of the telegraph
			return SUB_LUNGE
		Ids.PS_HOLD:
			return SUB_LUNGE
		_:
			return SUB_SUBMERGED


## Pushes the submersion to the visual only when it moved enough to be seen (no allocation, one compare a frame).
func _refresh_submersion() -> void:
	if _visual == null:
		return
	var want: float = _submersion_for(state)
	if absf(want - _sub_shown) <= SUB_EPS:
		return
	_sub_shown = want
	_visual.set_submersion(want)


## Plays the species' sound for `slot` (SOUND_HISS / SOUND_BITE / SOUND_DEATH).
func _play_sound(slot: StringName) -> void:
	var ids: Dictionary = SOUNDS.get(kind, {}) as Dictionary
	var id: StringName = ids.get(slot, &"") as StringName
	if id != &"" and Sfx.has_sound(id):
		Sfx.play_3d(id, global_position)


func _read_data(def: Dictionary) -> void:
	max_health = float(def.get("health", 1.0))
	health = max_health
	_notice_s = float(def.get("notice_s", 0.0))
	_notice_depth = float(def.get("notice_depth_m", 0.0))
	_trigger_radius = float(def.get("trigger_radius_m", 0.0))
	_stalk_speed = float(def.get("stalk_speed_mps", 0.0))
	_lunge_speed = float(def.get("lunge_speed_mps", 0.0))
	_telegraph_s = float(def.get("lunge_telegraph_s", 0.0))
	_lunge_damage = float(def.get("lunge_damage", 0.0))
	_hold_damage_per_s = float(def.get("hold_damage_per_s", 0.0))
	_drag_speed = float(def.get("drag_speed_mps", 0.0))
	_retreat_s = float(def.get("retreat_s", 0.0))
	_shore_margin = float(def.get("shore_margin_m", 0.0))
	_warn_radius = float(def.get("warn_radius_m", 0.0))
	_turn_rate = deg_to_rad(float(def.get("turn_speed_deg_s", 180.0)))
	_single_use = bool(def.get("single_use", false))
	_reward_money = int(def.get("reward_money", 0))
	_struggle_s = float((Data.get_hazards().get("grab", {}) as Dictionary).get("struggle_s", 0.0))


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
	_visual.set_state(state)
	_refresh_submersion()


func _build_hit_zones() -> void:
	for hz: HitZone in make_hit_zones(self, predator_id, kind):
		if not hz.hit_received.is_connected(_on_hit_received):
			hz.hit_received.connect(_on_hit_received)


## Creates (or reuses) the head and body HitZone children of `parent` from PredatorVisualBase.hit_zones(kind).
## Shared with PredatorPuppet, so the client shoots exactly the boxes the host owns.
static func make_hit_zones(parent: Node3D, p_id: int, p_kind: StringName) -> Array[HitZone]:
	var out: Array[HitZone] = []
	var zones: Dictionary = PredatorVisualBase.hit_zones(p_kind)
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


func _exit_tree() -> void:
	if GameEvents.hunter_freed.is_connected(_on_hunter_freed):
		GameEvents.hunter_freed.disconnect(_on_hunter_freed)
