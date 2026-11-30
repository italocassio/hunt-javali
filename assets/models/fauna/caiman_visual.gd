extends PredatorVisualBase
## Pantanal caiman, 2.4 m (contract: src/core/predator_visual_base.gd). Rigid parts, no skeleton: Rig (torso + legs) with
## the Tail, Head (with Eyes) and Jaw pivots, plus a Ripple of foam rings on the water line. Origin on the water line,
## forward -Z. Submersion sinks the Rig under the line: at ~0.85 only the eyes and the ridge of the back stay out, at 1
## only the eyes and the ripple (the body is hidden). Meshes and the two materials are shared (caiman_model.gd).
## All animation is float math on node transforms: nothing is allocated in set_state / set_submersion / _process.

const Model := preload("res://assets/models/fauna/caiman_model.gd")

const STALK_SUBMERSION: float = 0.85
## How far the rig sinks at STALK_SUBMERSION and at 1.
const SINK_STALK_M: float = 0.29
const SINK_FULL_M: float = 0.32
const BODY_HIDE_FROM: float = 0.97
const RIPPLE_FROM: float = 0.4

const TAIL_PIVOT: Vector3 = Vector3(0.0, 0.0, 0.5)
const HEAD_PIVOT: Vector3 = Vector3(0.0, 0.19, -0.6)
const JAW_PIVOT: Vector3 = Vector3(0.0, -0.05, -0.05)
const EYES_ON_WATER: Vector3 = Vector3(0.0, 0.015, -0.7)

const ATTACK_S: float = 0.45
const ATTACK_OPEN_END: float = 0.55   # share of the attack spent opening the jaw, the rest is the snap
const HIT_S: float = 0.3
const DEATH_S: float = 1.0
const DEATH_ROLL: float = 2.9
const SMOOTH_RATE: float = 8.0

## State poses: jaw opening (rad), head pitch (rad, + lifts the snout), tail sway amplitude (rad) and speed (rad/s),
## head shake (rad), rig pitch (rad, + lifts the front).
const POSE_JAW: Dictionary = {&"submerged": 0.0, &"basking": 0.42, &"stalk": 0.0, &"lunge": 0.85, &"hold": 0.08, &"retreat": 0.0}
const POSE_HEAD: Dictionary = {&"submerged": 0.0, &"basking": 0.12, &"stalk": -0.05, &"lunge": 0.25, &"hold": 0.1, &"retreat": -0.1}
const POSE_TAIL_AMP: Dictionary = {&"submerged": 0.15, &"basking": 0.04, &"stalk": 0.35, &"lunge": 0.5, &"hold": 0.6, &"retreat": 0.5}
const POSE_TAIL_SPEED: Dictionary = {&"submerged": 1.5, &"basking": 0.6, &"stalk": 2.6, &"lunge": 7.0, &"hold": 9.0, &"retreat": 5.0}
const POSE_SHAKE: Dictionary = {&"submerged": 0.0, &"basking": 0.0, &"stalk": 0.0, &"lunge": 0.0, &"hold": 0.3, &"retreat": 0.0}
const POSE_PITCH: Dictionary = {&"submerged": 0.0, &"basking": 0.0, &"stalk": 0.0, &"lunge": 0.12, &"hold": 0.05, &"retreat": 0.0}

var _kind: StringName = &"caiman"
var _state: StringName = &""
var _submersion: float = 0.0
var _body_shown: bool = true
var _dead: bool = false

var _rig: Node3D
var _torso: MeshInstance3D
var _tail: Node3D
var _head: Node3D
var _jaw: Node3D
var _ripple: MeshInstance3D

var _time: float = 0.0
var _jaw_open: float = 0.0
var _head_pitch: float = 0.0
var _tail_amp: float = 0.1
var _tail_speed: float = 1.0
var _shake: float = 0.0
var _pitch: float = 0.0
var _attack_t: float = -1.0
var _hit_t: float = -1.0
var _death_t: float = 0.0


func _init() -> void:
	_build_nodes()


func _ready() -> void:
	_time = fposmod(float(get_instance_id() % 997) * 0.37, 10.0)
	if _state == &"":
		set_state(&"stalk")
	_apply_submersion()


func _mesh(parent: Node3D, node_name: String, part: StringName, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = Model.part_mesh(part)
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part == &"torso" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _build_nodes() -> void:
	var skin: Material = Model.skin_material()
	_rig = _pivot(self, "Rig", Vector3.ZERO)
	_torso = _mesh(_rig, "Torso", &"torso", skin)
	_tail = _pivot(_rig, "Tail", TAIL_PIVOT)
	var tail_mesh: MeshInstance3D = _mesh(_tail, "TailMesh", &"tail", skin)
	_head = _pivot(_rig, "Head", HEAD_PIVOT)
	_mesh(_head, "HeadMesh", &"head", skin)
	_mesh(_head, "Eyes", &"eyes", Model.eye_material())
	_jaw = _pivot(_head, "Jaw", JAW_PIVOT)
	_mesh(_jaw, "JawMesh", &"jaw", skin)
	_ripple = _mesh(self, "Ripple", &"ripple", skin)
	_ripple.position = EYES_ON_WATER
	_ripple.visible = false
	tail_mesh.name = "TailMesh"


func setup(kind: StringName) -> void:
	_kind = kind


func set_state(state: StringName) -> void:
	if state == _state or _dead:
		return
	_state = state
	if not POSE_JAW.has(state):
		_state = &"stalk"


## 0 = out of the water, 1 = under it; 0.85 is the stalk (eyes + back out).
func set_submersion(frac: float) -> void:
	var f: float = clampf(frac, 0.0, 1.0)
	if is_equal_approx(f, _submersion):
		return
	_submersion = f
	_apply_submersion()


func play_attack() -> void:
	if _dead:
		return
	_attack_t = 0.0


func play_hit(_zone: StringName) -> void:
	if _dead:
		return
	_hit_t = 0.0


func play_death() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 0.0
	_attack_t = -1.0
	_ripple.visible = false


func _apply_submersion() -> void:
	var f: float = _submersion
	var sink: float
	if f <= STALK_SUBMERSION:
		sink = f / STALK_SUBMERSION * SINK_STALK_M
	else:
		sink = SINK_STALK_M + (f - STALK_SUBMERSION) / (1.0 - STALK_SUBMERSION) * (SINK_FULL_M - SINK_STALK_M)
	_rig.position.y = -sink
	var show_body: bool = f < BODY_HIDE_FROM
	if show_body != _body_shown:
		_body_shown = show_body
		_torso.visible = show_body
		_tail.visible = show_body
		_jaw.visible = show_body
	_ripple.visible = f >= RIPPLE_FROM and not _dead


func _process(delta: float) -> void:
	_time += delta
	var k: float = 1.0 - exp(-SMOOTH_RATE * delta)
	if _dead:
		_process_death(delta)
		return
	var st: StringName = _state
	var jaw_target: float = POSE_JAW.get(st, 0.0)
	_head_pitch = lerpf(_head_pitch, POSE_HEAD.get(st, 0.0), k)
	_tail_amp = lerpf(_tail_amp, POSE_TAIL_AMP.get(st, 0.1), k)
	_tail_speed = lerpf(_tail_speed, POSE_TAIL_SPEED.get(st, 1.0), k)
	_shake = lerpf(_shake, POSE_SHAKE.get(st, 0.0), k)
	_pitch = lerpf(_pitch, POSE_PITCH.get(st, 0.0), k)
	var lunge_z: float = 0.0
	if _attack_t >= 0.0:
		_attack_t += delta
		var p: float = _attack_t / ATTACK_S
		if p >= 1.0:
			_attack_t = -1.0
		elif p < ATTACK_OPEN_END:
			jaw_target = 0.95 * (p / ATTACK_OPEN_END)
			_jaw_open = jaw_target
			lunge_z = -0.1 * (p / ATTACK_OPEN_END)
		else:
			var q: float = (p - ATTACK_OPEN_END) / (1.0 - ATTACK_OPEN_END)
			jaw_target = 0.95 * (1.0 - q * q * q)
			_jaw_open = jaw_target
			lunge_z = -0.1 * (1.0 - q)
	if _attack_t < 0.0:
		_jaw_open = lerpf(_jaw_open, jaw_target, k)
	var flinch: float = 0.0
	if _hit_t >= 0.0:
		_hit_t += delta
		if _hit_t >= HIT_S:
			_hit_t = -1.0
		else:
			flinch = sin(_hit_t / HIT_S * PI)
	_jaw.rotation.x = -_jaw_open
	_head.position.z = HEAD_PIVOT.z + lunge_z
	_head.rotation.x = _head_pitch + flinch * 0.25
	_head.rotation.z = sin(_time * 14.0) * _shake
	_head.rotation.y = sin(_time * 7.0) * _shake * 0.6 + flinch * 0.2
	_tail.rotation.y = sin(_time * _tail_speed) * _tail_amp
	_rig.rotation.y = sin(_time * _tail_speed + 1.2) * _tail_amp * 0.18
	_rig.rotation.x = _pitch + flinch * 0.06
	_rig.rotation.z = sin(_time * 14.0) * _shake * 0.2
	if _ripple.visible:
		var pulse: float = 1.0 + 0.1 * sin(_time * 3.0)
		_ripple.scale.x = pulse
		_ripple.scale.z = pulse


func _process_death(delta: float) -> void:
	_death_t = minf(_death_t + delta, DEATH_S)
	var p: float = _death_t / DEATH_S
	var e: float = 1.0 - (1.0 - p) * (1.0 - p)
	_rig.rotation.z = DEATH_ROLL * e
	_rig.rotation.x = 0.0
	_rig.rotation.y = 0.0
	_jaw.rotation.x = -0.5 * e
	_head.rotation.x = 0.0
	_head.rotation.y = 0.0
	_head.rotation.z = 0.0
	_head.position.z = HEAD_PIVOT.z
	_tail.rotation.y = 0.25 * e
