extends PredatorVisualBase
## Pantanal anaconda, 4 m coiled into a 0.9 m heap (contract: src/core/predator_visual_base.gd). Rigid parts, no skeleton:
## Rig > Coil (the helix of body) + Neck1..3 (a chain of pivots, each bending a little, so the neck makes an S) > Head (with
## Eyes, Jaw, Tongue) + Tail1 > Tail2. Origin on the ground, forward -Z. Meshes and materials are shared (anaconda_model.gd).
## The anaconda is never submerged by gameplay (set_submersion gets 0): the states are poses on dry ground, nothing hides.
## All animation is float math on node transforms: nothing is allocated in set_state / set_submersion / _process.

const Model := preload("res://assets/models/fauna/anaconda_model.gd")

const SINK_M: float = 0.2             # how far the rig sinks at set_submersion(1)
const COIL_Z: float = 0.1             # coil centre on the rig
const NECK_SEG_M: float = 0.13
const NECK_Y: float = 0.105           # neck base height at the front of the coil, and the radius of that front
const TAIL_Y: float = 0.27
const NECK_TAPER: Array[float] = [1.15, 1.07, 0.98]
const HEAD_SCALE: float = 1.3
const TAIL_YAW: float = 0.7          # the tail rests off to one side of the rear, not straight back

const ATTACK_S: float = 0.55
const HIT_S: float = 0.3
const DEATH_S: float = 1.8
const SMOOTH_RATE: float = 6.0
const SPOT_FLICK_SPAN: float = 0.2    # share of a tongue period spent flicking

## Neck pitches (rad, + lifts the front) at the start of the strike (S recoil) and at its end (straight, level).
const N_RECOIL: Vector3 = Vector3(1.22, 0.52, -1.75)
const HEAD_RECOIL: float = 0.0
const N_STRIKE: Vector3 = Vector3(0.25, -0.15, -0.1)
const HEAD_STRIKE: float = -0.05
const N_DEAD: Vector3 = Vector3(0.02, 0.0, 0.0)

## State poses. neck: pitch of Neck1..3. head: head pitch on top of that. jaw: opening (rad). squash / spread: coil height and
## width scale. breath (amplitude) / breath_hz (rad/s). pulse / pulse_hz: the coil squeezing. sway / sway_hz: neck yaw.
## tongue_hz: flicks per second (0 = none). tail / tail_hz: tail whip. shake: head tremor (rad).
const POSES: Dictionary = {
	&"submerged": {&"neck": Vector3(0.7, -0.96, -0.52), &"head": 0.7, &"jaw": 0.0, &"squash": 0.92, &"spread": 1.0,
		&"breath": 0.03, &"breath_hz": 0.6, &"pulse": 0.0, &"pulse_hz": 1.0, &"sway": 0.03, &"sway_hz": 0.4,
		&"tongue_hz": 0.0, &"tail": 0.05, &"tail_hz": 0.5, &"shake": 0.0},
	&"basking": {&"neck": Vector3(1.13, -0.17, -0.52), &"head": -0.55, &"jaw": 0.0, &"squash": 1.0, &"spread": 1.0,
		&"breath": 0.03, &"breath_hz": 1.1, &"pulse": 0.0, &"pulse_hz": 1.0, &"sway": 0.06, &"sway_hz": 0.5,
		&"tongue_hz": 0.35, &"tail": 0.1, &"tail_hz": 0.7, &"shake": 0.0},
	&"stalk": {&"neck": Vector3(1.22, 0.52, -1.75), &"head": -0.05, &"jaw": 0.0, &"squash": 1.06, &"spread": 0.97,
		&"breath": 0.02, &"breath_hz": 1.6, &"pulse": 0.0, &"pulse_hz": 1.0, &"sway": 0.14, &"sway_hz": 0.9,
		&"tongue_hz": 0.8, &"tail": 0.16, &"tail_hz": 1.3, &"shake": 0.0},
	&"lunge": {&"neck": Vector3(0.45, -0.1, -0.1), &"head": -0.2, &"jaw": 0.9, &"squash": 1.1, &"spread": 0.95,
		&"breath": 0.04, &"breath_hz": 4.0, &"pulse": 0.0, &"pulse_hz": 1.0, &"sway": 0.0, &"sway_hz": 1.0,
		&"tongue_hz": 0.0, &"tail": 0.35, &"tail_hz": 5.0, &"shake": 0.0},
	&"hold": {&"neck": Vector3(0.9, -1.1, -0.6), &"head": 0.75, &"jaw": 0.15, &"squash": 1.0, &"spread": 0.96,
		&"breath": 0.0, &"breath_hz": 1.0, &"pulse": 0.14, &"pulse_hz": 2.2, &"sway": 0.04, &"sway_hz": 1.4,
		&"tongue_hz": 0.0, &"tail": 0.5, &"tail_hz": 1.6, &"shake": 0.03},
	&"retreat": {&"neck": Vector3(0.0, 0.0, 0.0), &"head": 0.05, &"jaw": 0.0, &"squash": 0.6, &"spread": 1.1,
		&"breath": 0.02, &"breath_hz": 0.8, &"pulse": 0.0, &"pulse_hz": 1.0, &"sway": 0.0, &"sway_hz": 1.0,
		&"tongue_hz": 0.0, &"tail": 0.03, &"tail_hz": 0.5, &"shake": 0.0},
}

var _kind: StringName = &"anaconda"
var _state: StringName = &""
var _pose: Dictionary = POSES[&"submerged"]
var _dead: bool = false

var _rig: Node3D
var _coil: MeshInstance3D
var _neck_pivots: Array[Node3D] = []
var _head: Node3D
var _jaw: Node3D
var _tongue: MeshInstance3D
var _tail1: Node3D
var _tail2: Node3D

var _time: float = 0.0
var _neck: Vector3 = Vector3.ZERO
var _head_pitch: float = 0.0
var _jaw_open: float = 0.0
var _squash: float = 1.0
var _spread: float = 1.0
var _breath: float = 0.0
var _breath_hz: float = 1.0
var _pulse: float = 0.0
var _pulse_hz: float = 1.0
var _sway: float = 0.0
var _sway_hz: float = 1.0
var _tongue_hz: float = 0.0
var _tail_amp: float = 0.0
var _tail_hz: float = 1.0
var _shake: float = 0.0
var _attack_t: float = -1.0
var _hit_t: float = -1.0
var _hit_head: bool = false
var _death_t: float = 0.0
var _d_neck: Vector3 = Vector3.ZERO
var _d_head: float = 0.0
var _d_squash: float = 1.0
var _d_spread: float = 1.0
var _d_jaw: float = 0.0


func _init() -> void:
	_build_nodes()


func _ready() -> void:
	_time = fposmod(float(get_instance_id() % 997) * 0.37, 10.0)
	if _state == &"":
		set_state(&"submerged")
	_snap_to_pose()


func _mesh(parent: Node3D, node_name: String, part: StringName, material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = Model.part_mesh(part)
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part == &"coil" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	_coil = _mesh(_rig, "Coil", &"coil", skin)
	_coil.position = Vector3(0.0, 0.0, COIL_Z)
	var parent: Node3D = _rig
	for i: int in 3:
		var seg: Node3D = _pivot(parent, "Neck%d" % (i + 1), Vector3(0.0, 0.0, 0.0 if i == 0 else -NECK_SEG_M))
		var mi: MeshInstance3D = _mesh(seg, "NeckMesh", &"neck", skin)
		mi.scale = Vector3(NECK_TAPER[i], NECK_TAPER[i], 1.0)
		_neck_pivots.append(seg)
		parent = seg
	_head = _pivot(parent, "Head", Vector3(0.0, 0.0, -NECK_SEG_M))
	_head.scale = Vector3.ONE * HEAD_SCALE
	_mesh(_head, "HeadMesh", &"head", skin)
	_mesh(_head, "Eyes", &"eyes", Model.eye_material())
	_jaw = _pivot(_head, "Jaw", Vector3(0.0, -0.035, 0.0))
	_mesh(_jaw, "JawMesh", &"jaw", skin)
	_tongue = _mesh(_head, "Tongue", &"tongue", Model.tongue_material())
	_tongue.position = Vector3(0.0, -0.03, -0.19)
	_tongue.visible = false
	_tail1 = _pivot(_rig, "Tail1", Vector3(0.0, TAIL_Y, COIL_Z + Model.COIL_R1))
	_mesh(_tail1, "TailMesh", &"tail1", skin)
	_tail2 = _pivot(_tail1, "Tail2", Vector3(0.0, 0.0, 0.22))
	_mesh(_tail2, "TailMesh", &"tail2", skin)


func setup(kind: StringName) -> void:
	_kind = kind


func set_state(state: StringName) -> void:
	if state == _state or _dead:
		return
	_state = state
	if not POSES.has(state):
		_state = &"stalk"
	_pose = POSES[_state]


## The anaconda is always called with 0. Kept for the contract: it only sinks the rig, it never hides a part.
func set_submersion(frac: float) -> void:
	_rig.position.y = -clampf(frac, 0.0, 1.0) * SINK_M


func play_attack() -> void:
	if _dead:
		return
	_attack_t = 0.0


## zone &"head": the neck recoils and the head shakes. Any other zone: the coil squashes and shivers.
func play_hit(zone: StringName) -> void:
	if _dead:
		return
	_hit_t = 0.0
	_hit_head = zone == &"head"


func play_death() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 0.0
	_attack_t = -1.0
	_hit_t = -1.0
	_d_neck = _neck
	_d_head = _head_pitch
	_d_squash = _squash
	_d_spread = _spread
	_d_jaw = _jaw_open
	_tongue.visible = false


## Jump the smoothed values to the current pose, so a new instance starts in it instead of easing from zero.
func _snap_to_pose() -> void:
	var p: Dictionary = _pose
	_neck = p[&"neck"]
	_head_pitch = p[&"head"]
	_jaw_open = p[&"jaw"]
	_squash = p[&"squash"]
	_spread = p[&"spread"]
	_breath = p[&"breath"]
	_breath_hz = p[&"breath_hz"]
	_pulse = p[&"pulse"]
	_pulse_hz = p[&"pulse_hz"]
	_sway = p[&"sway"]
	_sway_hz = p[&"sway_hz"]
	_tongue_hz = p[&"tongue_hz"]
	_tail_amp = p[&"tail"]
	_tail_hz = p[&"tail_hz"]
	_shake = p[&"shake"]


func _process(delta: float) -> void:
	_time += delta
	if _dead:
		_process_death(delta)
		return
	var k: float = 1.0 - exp(-SMOOTH_RATE * delta)
	var p: Dictionary = _pose
	_neck = _neck.lerp(p[&"neck"], k)
	_head_pitch = lerpf(_head_pitch, p[&"head"], k)
	_jaw_open = lerpf(_jaw_open, p[&"jaw"], k)
	_squash = lerpf(_squash, p[&"squash"], k)
	_spread = lerpf(_spread, p[&"spread"], k)
	_breath = lerpf(_breath, p[&"breath"], k)
	_breath_hz = lerpf(_breath_hz, p[&"breath_hz"], k)
	_pulse = lerpf(_pulse, p[&"pulse"], k)
	_pulse_hz = lerpf(_pulse_hz, p[&"pulse_hz"], k)
	_sway = lerpf(_sway, p[&"sway"], k)
	_sway_hz = lerpf(_sway_hz, p[&"sway_hz"], k)
	_tongue_hz = lerpf(_tongue_hz, p[&"tongue_hz"], k)
	_tail_amp = lerpf(_tail_amp, p[&"tail"], k)
	_tail_hz = lerpf(_tail_hz, p[&"tail_hz"], k)
	_shake = lerpf(_shake, p[&"shake"], k)

	var neck: Vector3 = _neck
	var head: float = _head_pitch
	var jaw: float = _jaw_open
	var reach: float = 1.0
	if _attack_t >= 0.0:
		_attack_t += delta
		var a: float = _attack_t / ATTACK_S
		if a >= 1.0:
			_attack_t = -1.0
		elif a < 0.3:
			# wind-up: pull back into the S, mouth starting to open
			var w: float = a / 0.3
			neck = neck.lerp(N_RECOIL, w)
			head = lerpf(head, HEAD_RECOIL, w)
			reach = 1.0 - 0.15 * w
			jaw = maxf(jaw, 0.5 * w)
		elif a < 0.5:
			# the strike: the neck straightens and the head is thrown forward
			var q: float = (a - 0.3) / 0.2
			var qe: float = 1.0 - (1.0 - q) * (1.0 - q)
			neck = N_RECOIL.lerp(N_STRIKE, qe)
			head = lerpf(HEAD_RECOIL, HEAD_STRIKE, qe)
			reach = lerpf(0.85, 1.6, qe)
			jaw = maxf(jaw, lerpf(0.5, 0.95, qe))
		else:
			# snap shut and recover
			var q: float = (a - 0.5) / 0.5
			var qe: float = q * q * (3.0 - 2.0 * q)
			neck = N_STRIKE.lerp(neck, qe)
			head = lerpf(HEAD_STRIKE, head, qe)
			reach = lerpf(1.6, 1.0, qe)
			jaw = maxf(jaw, 0.95 * (1.0 - q * q * q))

	var flinch: float = 0.0
	if _hit_t >= 0.0:
		_hit_t += delta
		if _hit_t >= HIT_S:
			_hit_t = -1.0
		else:
			flinch = sin(_hit_t / HIT_S * PI)
	var head_flinch: float = flinch if _hit_head else 0.0
	var body_flinch: float = 0.0 if _hit_head else flinch

	_apply_pose(neck, head, jaw, reach, head_flinch, body_flinch)


func _apply_pose(neck: Vector3, head: float, jaw: float, reach: float, head_flinch: float, body_flinch: float) -> void:
	var sway_phase: float = _time * _sway_hz
	var yaw1: float = sin(sway_phase) * _sway + head_flinch * 0.25
	var yaw2: float = sin(sway_phase + 0.9) * _sway * 0.8
	var yaw3: float = sin(sway_phase + 1.8) * _sway * 0.6
	_neck_pivots[0].rotation = Vector3(neck.x + head_flinch * 0.45, yaw1, 0.0)
	_neck_pivots[1].rotation = Vector3(neck.y, yaw2, 0.0)
	_neck_pivots[2].rotation = Vector3(neck.z, yaw3, 0.0)
	_neck_pivots[1].position.z = -NECK_SEG_M * reach
	_neck_pivots[2].position.z = -NECK_SEG_M * reach
	_head.position.z = -NECK_SEG_M * reach
	_head.rotation = Vector3(head - head_flinch * 0.3, sin(_time * 31.0) * head_flinch * 0.3, sin(_time * 17.0) * _shake)
	_jaw.rotation.x = -jaw

	# coil: breathing, the slow squeeze of the hold, the shiver of a body hit
	var br: float = _breath * sin(_time * _breath_hz)
	var squeeze: float = _pulse * (0.5 + 0.5 * sin(_time * _pulse_hz))
	var sxz: float = _spread * (1.0 - 0.5 * br) * (1.0 - squeeze) * (1.0 + 0.1 * body_flinch)
	var sy: float = _squash * (1.0 + br + squeeze * 0.6) * (1.0 - 0.08 * body_flinch)
	_coil.scale = Vector3(sxz, sy, sxz)
	_rig.rotation.z = sin(_time * 38.0) * body_flinch * 0.05
	_neck_pivots[0].position = Vector3(0.0, Model.COIL_Y0 * sy, COIL_Z - Model.COIL_R0 * sxz)
	_tail1.position = Vector3(0.0, TAIL_Y * sy, COIL_Z + Model.COIL_R1 * sxz)
	_tail1.rotation = Vector3(0.35, TAIL_YAW + sin(_time * _tail_hz) * _tail_amp, 0.0)
	_tail2.rotation = Vector3(0.4, 0.4 + sin(_time * _tail_hz - 0.8) * _tail_amp * 1.4, 0.0)

	# tongue: a quick flick once per period
	var flick: float = 0.0
	if _tongue_hz > 0.02:
		var phase: float = fposmod(_time * _tongue_hz, 1.0)
		if phase < SPOT_FLICK_SPAN:
			flick = sin(phase / SPOT_FLICK_SPAN * PI)
	_tongue.scale.z = maxf(flick, 0.001)
	_tongue.visible = flick > 0.02 and jaw < 0.5


func _process_death(delta: float) -> void:
	_death_t = minf(_death_t + delta, DEATH_S)
	var p: float = _death_t / DEATH_S
	var e: float = 1.0 - (1.0 - p) * (1.0 - p)
	var drop: float = p * p
	_neck = _d_neck.lerp(N_DEAD, drop)
	var head: float = lerpf(_d_head, 0.1, drop)
	var jaw: float = lerpf(_d_jaw, 0.45, e)
	_neck_pivots[0].rotation = Vector3(_neck.x, 0.0, 0.0)
	_neck_pivots[1].rotation = Vector3(_neck.y, 0.0, 0.0)
	_neck_pivots[2].rotation = Vector3(_neck.z, 0.0, 0.0)
	for i: int in 3:
		_neck_pivots[i].position.z = 0.0 if i == 0 else -NECK_SEG_M
	_head.position.z = -NECK_SEG_M
	# the head rolls onto its side as it falls, with a last tremor early on
	_head.rotation = Vector3(head, 0.0, 1.1 * e + sin(_time * 25.0) * (1.0 - p) * 0.15 * (1.0 - e))
	_jaw.rotation.x = -jaw
	# the coil loosens: it flattens and spreads, twisting a little as the turns slacken
	var squash: float = lerpf(_d_squash, 0.42, e)
	var spread: float = lerpf(_d_spread, 1.3, e)
	_coil.scale = Vector3(spread, squash, spread)
	_coil.rotation.y = 0.9 * e
	_rig.rotation.z = 0.0
	_neck_pivots[0].position = Vector3(0.0, Model.COIL_Y0 * squash, COIL_Z - Model.COIL_R0 * spread)
	_tail1.position = Vector3(0.0, TAIL_Y * squash, COIL_Z + Model.COIL_R1 * spread)
	_tail1.rotation = Vector3(0.25 + 0.2 * e, TAIL_YAW + 0.5 * e, 0.0)
	_tail2.rotation = Vector3(0.6, 0.7 * e, 0.0)
