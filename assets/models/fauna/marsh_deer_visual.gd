extends CritterVisualBase
## Pantanal marsh deer (contract: src/core/critter_visual_base.gd), 1.2 m at the withers. Rigid parts: Rig (trunk) with the Neck
## pivot (neck, head, ears, antlers), the Tail pivot and four leg pivots. Origin on the ground between the feet, forward -Z.
## Standing still = grazing with the head down and now and then a head-up look; walking = slow stride; at or above RUN_FROM_MPS =
## the bounding gallop of a fleeing deer, tail up showing its white underside. No death: these animals never die.
## All animation is float math on node transforms (nothing allocates per frame).

const Model := preload("res://assets/models/fauna/marsh_deer_model.gd")
const Geo := preload("res://assets/models/fauna/critter_geo.gd")

## Root speed above which the animal is fleeing (gameplay's flee speed is above this, its walk speed below).
const RUN_FROM_MPS: float = 3.0
const WALK_FREQ: float = 3.2
const WALK_AMP: float = 0.38
const RUN_AMP: float = 0.8
const GRAZE_PITCH: float = -0.85
const WALK_PITCH: float = -0.05
const RUN_PITCH: float = 0.1
const LOOK_UP_PITCH: float = 0.12
const TAIL_DOWN: float = 0.0
const TAIL_UP: float = -2.3
const STARTLE_S: float = 0.7
const HIT_S: float = 0.35
const SMOOTH_RATE: float = 8.0

var _species: StringName = &"marsh_deer"
var _speed: float = 0.0
var _rig: Node3D
var _neck: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _time: float = 0.0
var _gait: float = 0.0
var _amp: float = 0.0
var _pitch: float = GRAZE_PITCH
var _tail_a: float = TAIL_DOWN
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
	_mesh(_neck, "NeckMesh", &"neck", -Model.NECK_PIVOT, mat, false)
	_tail = Node3D.new()
	_tail.name = "Tail"
	_tail.position = Model.TAIL_PIVOT
	_rig.add_child(_tail)
	_mesh(_tail, "TailMesh", &"tail", Vector3.ZERO, mat, false)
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
	var tail_target: float = TAIL_DOWN
	if running:
		pitch_target = RUN_PITCH
		amp_target = RUN_AMP
		tail_target = TAIL_UP
	elif moving:
		pitch_target = WALK_PITCH
		amp_target = WALK_AMP
	else:
		var look: float = smoothstep(0.8, 0.97, sin(_time * 0.3))
		pitch_target = lerpf(GRAZE_PITCH, LOOK_UP_PITCH, look)
		tail_target = TAIL_DOWN + 0.25 * sin(_time * 2.0) * (1.0 - look)
	_pitch = lerpf(_pitch, pitch_target, k)
	_amp = lerpf(_amp, amp_target, k)
	_tail_a = lerpf(_tail_a, tail_target, k)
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
	_neck.rotation.x = lerpf(_pitch, 0.3, startle) + 0.2 * flinch
	_tail.rotation.x = lerpf(_tail_a, TAIL_UP, startle)
	var bob: float = absf(sin(_gait)) * (0.06 if running else 0.015) * clampf(_amp * 2.0, 0.0, 1.0)
	_rig.position.y = bob + 0.04 * startle
	_rig.rotation.x = (sin(_gait) * 0.06 if running else 0.0) - 0.1 * flinch
	var s: float = sin(_gait) * _amp
	_legs[0].rotation.x = s
	_legs[1].rotation.x = -s if not running else s * 0.9
	_legs[2].rotation.x = -s if not running else s * 0.8
	_legs[3].rotation.x = s
