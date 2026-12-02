extends CritterVisualBase
## Pantanal capybara (contract: src/core/critter_visual_base.gd). Rigid parts, no skeleton: Rig (barrel), Neck pivot
## (head), four leg pivots. Origin on the ground between the feet, forward -Z. Standing still = grazing with the head down and
## now and then a head-up look; walking = short steps; at or above RUN_FROM_MPS = the hurried trot of a capybara fleeing.
## No death: these animals never die. All animation is float math on node transforms (nothing allocates per frame).

const Model := preload("res://assets/models/fauna/capybara_model.gd")
const Geo := preload("res://assets/models/fauna/critter_geo.gd")

## Root speed above which the animal is fleeing (gameplay's flee speed is above this, its walk speed below).
const RUN_FROM_MPS: float = 2.5
const WALK_FREQ: float = 7.0       # gait rad per metre walked
const WALK_AMP: float = 0.5
const RUN_AMP: float = 0.85
const GRAZE_PITCH: float = -0.6
const WALK_PITCH: float = -0.2
const RUN_PITCH: float = 0.05
const LOOK_UP_PITCH: float = 0.12
const STARTLE_S: float = 0.55
const HIT_S: float = 0.35
const SMOOTH_RATE: float = 8.0

var _species: StringName = &"capybara"
var _speed: float = 0.0
var _rig: Node3D
var _neck: Node3D
var _legs: Array[Node3D] = []
var _time: float = 0.0
var _gait: float = 0.0
var _amp: float = 0.0
var _pitch: float = GRAZE_PITCH
var _startle_t: float = -1.0
var _hit_t: float = -1.0


func _init() -> void:
	_build_nodes()


func _ready() -> void:
	_time = fposmod(float(get_instance_id() % 997) * 0.37, 20.0)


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
	_mesh(_neck, "Head", &"head", -Model.NECK_PIVOT, mat, false)
	for i: int in 4:
		var leg: Node3D = Node3D.new()
		leg.name = "Leg%d" % i
		leg.position = Model.LEG_HIPS[i]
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
	var running: bool = _speed >= RUN_FROM_MPS
	var moving: bool = _speed > 0.05
	var pitch_target: float = GRAZE_PITCH
	var amp_target: float = 0.0
	if running:
		pitch_target = RUN_PITCH
		amp_target = RUN_AMP
	elif moving:
		pitch_target = WALK_PITCH
		amp_target = WALK_AMP
	else:
		# head-up look every few seconds, chewing bob otherwise
		var look: float = smoothstep(0.8, 0.97, sin(_time * 0.37))
		pitch_target = lerpf(GRAZE_PITCH, LOOK_UP_PITCH, look) + 0.04 * sin(_time * 9.0) * (1.0 - look)
	_pitch = lerpf(_pitch, pitch_target, k)
	_amp = lerpf(_amp, amp_target, k)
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
	_neck.rotation.x = _pitch + 0.5 * startle + 0.25 * flinch
	var bob: float = absf(sin(_gait)) * 0.02 * (2.0 if running else 1.0) * clampf(_amp * 2.0, 0.0, 1.0)
	_rig.position.y = bob + 0.05 * startle
	_rig.rotation.x = (sin(_gait * 2.0) * 0.04 if running else 0.0) - 0.12 * flinch
	var s: float = sin(_gait) * _amp
	_legs[0].rotation.x = s
	_legs[1].rotation.x = -s
	_legs[2].rotation.x = -s
	_legs[3].rotation.x = s
