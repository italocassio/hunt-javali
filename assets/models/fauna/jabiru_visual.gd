extends CritterVisualBase
## Pantanal jabiru (tuiuiu), 1.25 m (contract: src/core/critter_visual_base.gd). Rigid parts: Rig (white body) with the Neck pivot
## (neck, red collar, head, bill), two Wing pivots and two Leg pivots. Origin on the ground between the feet, forward -Z.
## Standing still = wading and probing with the bill; walking = slow long steps; at or above FLY_FROM_MPS it FLIES: wings open
## and flap, neck stretched forward, legs trailing, and the Rig climbs FLY_HEIGHT_M above the root (gameplay owns the root).
## No death: these animals never die. All animation is float math on node transforms (nothing allocates per frame).

const Model := preload("res://assets/models/fauna/jabiru_model.gd")
const Geo := preload("res://assets/models/fauna/critter_geo.gd")

## Root speed from which the bird takes off (gameplay's walk speed is below, its flee speed above).
const FLY_FROM_MPS: float = 2.5
const FLY_HEIGHT_M: float = 2.2
const FLY_PITCH: float = 0.22
const WALK_FREQ: float = 4.0
const WALK_AMP: float = 0.38
const NECK_UP: float = 0.0
const NECK_PROBE: float = -1.15
const NECK_FLY: float = -1.4
const FLAP_HZ: float = 4.5
const FLAP_AMP: float = 0.7
const FOLDED_LENGTH: float = 0.42   # wing length scale when folded
const STARTLE_S: float = 0.6
const HIT_S: float = 0.35
const SMOOTH_RATE: float = 8.0
const TAKEOFF_RATE: float = 1.6

var _species: StringName = &"jabiru"
var _speed: float = 0.0
var _rig: Node3D
var _neck: Node3D
var _wings: Array[Node3D] = []   # left, right
var _legs: Array[Node3D] = []    # left, right
var _time: float = 0.0
var _gait: float = 0.0
var _amp: float = 0.0
var _neck_pitch: float = 0.0
var _fly: float = 0.0
var _startle_t: float = -1.0
var _hit_t: float = -1.0


func _init() -> void:
	_build_nodes()


func _ready() -> void:
	_time = fposmod(float(get_instance_id() % 997) * 0.37, 30.0)


func _build_nodes() -> void:
	var mat: Material = Geo.material()
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_mesh(_rig, "Body", &"body", Vector3.ZERO, mat, true)
	_neck = Node3D.new()
	_neck.name = "Neck"
	_neck.position = Model.NECK_PIVOT
	_rig.add_child(_neck)
	_mesh(_neck, "NeckMesh", &"neck", -Model.NECK_PIVOT, mat, false)
	for i: int in 2:
		var wing: Node3D = Node3D.new()
		wing.name = "Wing" + ("L" if i == 0 else "R")
		wing.position = Model.SHOULDERS[i]
		_rig.add_child(wing)
		_mesh(wing, "WingMesh", &"wing_l" if i == 0 else &"wing_r", Vector3.ZERO, mat, false)
		_wings.append(wing)
		var leg: Node3D = Node3D.new()
		leg.name = "Leg" + ("L" if i == 0 else "R")
		leg.position = Model.HIPS[i]
		_rig.add_child(leg)
		_mesh(leg, "LegMesh", &"leg", Vector3.ZERO, mat, false)
		_legs.append(leg)


func _mesh(parent: Node3D, node_name: String, part: StringName, pos: Vector3, mat: Material, shadow: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = Model.part_mesh(part)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func setup(species: StringName) -> void:
	_species = species


func set_locomotion(speed_mps: float) -> void:
	_speed = maxf(speed_mps, 0.0)


func play_startle() -> void:
	_startle_t = 0.0


func play_hit(_zone: StringName) -> void:
	_hit_t = 0.0


func _process(delta: float) -> void:
	_time += delta
	var k: float = 1.0 - exp(-SMOOTH_RATE * delta)
	var flying: bool = _speed >= FLY_FROM_MPS
	var moving: bool = _speed > 0.05 and not flying
	_fly = move_toward(_fly, 1.0 if flying else 0.0, TAKEOFF_RATE * delta)
	var neck_target: float = NECK_UP
	var amp_target: float = 0.0
	if flying:
		neck_target = NECK_FLY
	elif moving:
		neck_target = 0.1 * sin(_gait * 2.0) - 0.05
		amp_target = WALK_AMP
	else:
		# probe the water with the bill for a few seconds, then stand tall and look around
		var probe: float = smoothstep(0.2, 0.5, sin(_time * 0.55))
		neck_target = lerpf(NECK_UP, NECK_PROBE, probe) + 0.12 * sin(_time * 5.0) * probe
	_neck_pitch = lerpf(_neck_pitch, neck_target, k)
	_amp = lerpf(_amp, amp_target, k)
	if not flying:
		_gait += delta * _speed * WALK_FREQ
	var flinch: float = 0.0
	if _hit_t >= 0.0:
		_hit_t += delta
		if _hit_t >= HIT_S:
			_hit_t = -1.0
		else:
			flinch = sin(_hit_t / HIT_S * PI)
	var startle: float = 0.0
	if _startle_t >= 0.0:
		_startle_t += delta
		if _startle_t >= STARTLE_S:
			_startle_t = -1.0
		else:
			startle = sin(_startle_t / STARTLE_S * PI)
	# a startled bird snaps the neck straight up and half opens the wings
	_neck.rotation.x = lerpf(_neck_pitch, 0.25, startle) + 0.3 * flinch
	var f: float = smoothstep(0.0, 1.0, _fly)
	var open: float = maxf(f, 0.55 * startle)
	var flap: float = sin(_time * TAU * FLAP_HZ) * FLAP_AMP * f + 0.25 * startle * sin(_time * 30.0)
	for i: int in 2:
		var sgn: float = -1.0 if i == 0 else 1.0
		var w: Node3D = _wings[i]
		w.rotation = Vector3(1.45 * (1.0 - open), -sgn * (PI * 0.5) * (1.0 - open), -sgn * (flap + 0.1 * open))
		w.scale = Vector3(lerpf(FOLDED_LENGTH, 1.0, open), 1.0, lerpf(0.7, 1.0, open))
		var leg: Node3D = _legs[i]
		var swing: float = sin(_gait + (PI if i == 0 else 0.0)) * _amp
		leg.rotation.x = lerpf(swing, -1.3, f)
	_rig.position.y = FLY_HEIGHT_M * f + 0.02 * absf(sin(_gait)) * _amp * 2.0
	_rig.rotation.x = FLY_PITCH * f - 0.1 * flinch
