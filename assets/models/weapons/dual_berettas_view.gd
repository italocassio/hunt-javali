extends "res://assets/models/weapons/weapon_view.gd"
## One inventory slot, two mirrored poses. Body and Mover share one mesh,
## as do the gloves. The holder mirrors the pair for left-handed players.

const Pair := preload("res://assets/models/weapons/showcase/dual_berettas_hd.gd")
const HDMesh := preload("res://assets/models/weapons/showcase/hd_mesh.gd")
const EFFECT := Vector3(0.0, 0.060, -0.176)
const AIM_LIFT := 0.037
const DEPTH := Basis(Vector3.RIGHT, Vector3.UP, Vector3(0, 0, 0.72))

static var _glove: ArrayMesh
var _next_right := true
var _fired_right := true


func setup(id: StringName) -> void:
	weapon_id = id
	_body.mesh = Pair.get_mesh()
	_mover.mesh = _body.mesh
	if _glove == null:
		_glove = _make_glove(_body.mesh)
	_rarm.mesh = _glove
	_larm.mesh = _glove
	_ads.position = Vector3(0.0, -AIM_LIFT, -0.28)
	_flash.pixel_size = 0.0024
	_apply_pose(0.0)


static func _make_glove(prop: Mesh) -> ArrayMesh:
	var k := HDMesh.new()
	ArmsHD._right_arm(k, {
		"origin": Vector3.ZERO, "grip": Vector3(0, -0.009, 0.005),
		"grip_axis": Vector3(0, -0.985, 0.17), "grip_half": Vector2(0.016, 0.030),
		"r_elbow": Vector3(0.12, -0.16, 0.30), "r_shoulder": Vector3(0.14, -0.29, 0.52),
		"trigger": [Vector3(0.028, 0.012, -0.012), Vector3(0.024, 0.018, -0.031),
			Vector3(0.018, 0.021, -0.050), Vector3(0.008, 0.020, -0.058), Vector3(0.001, 0.015, -0.059)],
		"thumb_r": [Vector3(0.019, 0.011, 0.046), Vector3(0.001, 0.016, 0.045),
			Vector3(-0.017, 0.020, 0.041), Vector3(-0.026, 0.024, 0.025), Vector3(-0.030, 0.026, 0.002)],
	})
	var built := k.build()
	var faces := k.get_faces().duplicate()
	faces.append_array(prop.get_faces())
	var occluders := TriangleMesh.new()
	occluders.create_from_faces(faces)
	HDMesh.bake_ao(built, occluders, ArmsHD.AO_RAYS, ArmsHD.AO_RADIUS, 0.6, 0.6, prop.get_aabb().grow(ArmsHD.AO_RADIUS))
	var glove := ArrayMesh.new()
	HDMesh.commit(built, glove, {0: ArmsHD.get_material()})
	return glove


func play_fire() -> void:
	# Weapon.fired is emitted only for an accepted shot. Empty clicks never advance the pair.
	_fired_right = _next_right
	_next_right = not _next_right
	super()
	_apply_pose(0.0)


func _apply_pose(_delta: float) -> void:
	var aim := clampf(position.y / AIM_LIFT, 0.0, 1.0)
	var draw := 0.0 if _draw_t < 0.0 else 1.0 - smoothstep(0.0, _draw_d, _draw_t)
	var reload_phase := -1.0 if _reload_t < 0.0 else _reload_t / _reload_d
	_body.transform = _hand_pose(true, aim, draw, reload_phase)
	_mover.transform = _hand_pose(false, aim, draw, reload_phase)
	_rarm.transform = _body.transform
	_larm.transform = _mover.transform
	_muzzle.position = (_body.transform if _fired_right else _mover.transform) * EFFECT


func _hand_pose(right: bool, aim: float, draw: float, phase: float) -> Transform3D:
	var kick := _recoil * _recoil if right == _fired_right else 0.0
	# Stagger the two dips, with both hands back in place at the shared reload event.
	var t := clampf((phase - (0.0 if right else 0.32)) / 0.68, 0.0, 1.0)
	var dip := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.55, 1.0, t))
	var lift := sin(PI * smoothstep(0.55, 1.0, t))
	var sway := sin(_time * SWAY_FREQ + (0.0 if right else 0.5)) * SWAY_AMP
	var offset := Vector3(0.192 - 0.048 * aim + 0.026 * dip,
			-0.170 + sway + 0.020 * kick - 0.170 * dip - 0.29 * draw + 0.014 * lift,
			-0.418 + 0.048 * kick + 0.056 * dip)
	var angles := Vector3(0.072 + 0.19 * kick + 0.35 * dip - 0.42 * draw,
			0.235 - 0.055 * aim + 0.28 * dip, 0.105 - 0.07 * aim + 0.04 * kick - 0.69 * dip)
	var mirror := Basis.IDENTITY if right else Basis.FLIP_X
	return Transform3D(DEPTH * mirror * Basis.from_euler(angles), DEPTH * mirror * offset)
