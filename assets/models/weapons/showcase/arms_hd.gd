extends RefCounted
## HD first-person arms for the showcase guns: khaki field-shirt sleeves with a buttoned cuff and folds,
## a strip of skin at the wrist and gloved hands closed around the pistol grip (right, index at the trigger)
## and under the fore-end (left, thumb along the left flank). 100% procedural, ONE material for both arms
## (hd_arms.gdshader: albedo by vertex colour, fabric / glove / skin told apart by the feature id in UV2.y).
##
## Authored in gun space (s forward from the butt plate, y up from the bore axis, x right; z = -s) from a
## small spec per gun, then shifted by the gun's hip origin, so the meshes are in the same camera space as
## RHAND / LHAND and drop into weapon_view.gd as the RightArm / LeftArm meshes (children of Gun).
##
## The .22 adds a finger blend shape to the rigid arm poses. reach() swings an arm about its (off-screen)
## shoulder so a point of the hand lands on a target (bolt knob, magazine); the sleeve follows out of view.

const HDMesh := preload("res://assets/models/weapons/showcase/hd_mesh.gd")
const RifleHD := preload("res://assets/models/weapons/showcase/rifle_308_hd.gd")
const CarbineHD := preload("res://assets/models/weapons/showcase/carbine_22_hd.gd")
const ShotgunHD := preload("res://assets/models/weapons/showcase/shotgun_12_hd.gd")
const Rifle3006HD := preload("res://assets/models/weapons/showcase/rifle_3006_hd.gd")
const Rifle338HD := preload("res://assets/models/weapons/showcase/rifle_338_hd.gd")
const SHADER: Shader = preload("res://assets/models/weapons/showcase/hd_arms.gdshader")

const RING_POINTS: int = 16
const CARBINE_RINGS: int = 24
const FINGER_SIDES: int = 12
const AO_RAYS: int = 6
const AO_RADIUS: float = 0.05

# brushes: [albedo sRGB, roughness, feature]   feature: 0 shirt twill, 1 glove, 2 glove cuff, 3 skin, 4 button, 5 glove seam
const SHIRT: Array = [Color(0.50, 0.49, 0.36), 0.92, 0]
const SHIRT_CUFF: Array = [Color(0.45, 0.44, 0.32), 0.90, 0]
const GLOVE: Array = [Color(0.34, 0.33, 0.24), 0.72, 1]
const GLOVE_SEAM: Array = [Color(0.20, 0.20, 0.15), 0.84, 5]
const GLOVE_CUFF: Array = [Color(0.105, 0.105, 0.100), 0.88, 2]
const SKIN: Array = [Color(0.56, 0.45, 0.38), 0.55, 3]
const BUTTON: Array = [Color(0.30, 0.25, 0.18), 0.40, 4]

## Per-gun spec in gun space (metres). Hands: `grip` = centre of the right fist on the pistol grip,
## `grip_axis` = down the grip, `grip_half` = half width (x) / half depth (fore-aft) of the grip,
## `trigger` = right index path ending on the trigger blade, `thumb_r` = right thumb path over the wrist.
## `fore` = centre of the fore-end section under the left palm, `fore_half` = half height / half width.
## Elbows and shoulders are in camera space (hip pose, before the depth compression) and sit outside the view. `knob` = bolt knob,
## `mag` = where the left palm goes on a reload.
const SPECS: Dictionary = {
	&"rifle_308": {
		"origin": RifleHD.HIP_ORIGIN,
		"grip": Vector3(0.0, -0.083, -0.284),
		"grip_axis": Vector3(0.0, -0.81, 0.58),
		"grip_half": Vector2(0.0185, 0.023),
		"trigger": [Vector3(0.026, -0.060, -0.300), Vector3(0.017, -0.062, -0.322), Vector3(0.010, -0.065, -0.341),
			Vector3(0.004, -0.071, -0.353), Vector3(0.000, -0.080, -0.356)],
		"thumb_r": [Vector3(0.027, -0.050, -0.258), Vector3(0.024, -0.038, -0.272), Vector3(0.018, -0.026, -0.288),
			Vector3(0.014, -0.017, -0.304), Vector3(0.012, -0.010, -0.316)],
		"fore": Vector3(0.0, -0.0235, -0.640),
		"fore_half": Vector2(0.019, 0.0225),
		# viewmodel pose (weapon_view.gd compresses depth by RifleHD.VIEW_DEPTH): the left forearm rises from the
		# bottom of the screen to the fore-end instead of crossing it; the right one leaves by the lower right corner
		"r_elbow": RifleHD.HIP_ORIGIN + Vector3(0.24, -0.23, -0.03),
		"r_shoulder": RifleHD.HIP_ORIGIN + Vector3(0.20, -0.42, 0.37),
		"l_elbow": RifleHD.HIP_ORIGIN + Vector3(-0.25, -0.22, -0.42),
		"l_shoulder": RifleHD.HIP_ORIGIN + Vector3(-0.36, -0.40, -0.10),
		"knob": Vector3(0.0535, -0.0375, -0.3335),
		"mag": Vector3(0.0, -0.090, -0.470),
	},
	# The other guns: grip / fore measured on each stock section at RHAND / LHAND; the left elbow and shoulder
	# move with the fore-end (same forearm direction as the .308), the right ones stay with the grip.
	&"carbine_22": {
		"origin": CarbineHD.HIP_ORIGIN,
		# straight sporter wrist: the fist sits in its lower half, the thumb stays on the right flank (bolt shroud on top)
		"grip": Vector3(0.0, -0.0785, -0.284),
		"grip_axis": Vector3(0.0, -0.81, 0.58),
		"grip_half": Vector2(0.0163, 0.023),
		"trigger": [Vector3(0.026, -0.0555, -0.300), Vector3(0.017, -0.0545, -0.323), Vector3(0.010, -0.0535, -0.343),
			Vector3(0.004, -0.0560, -0.3565), Vector3(0.000, -0.0610, -0.3605)],
		"thumb_r": [Vector3(0.026, -0.058, -0.256), Vector3(0.026, -0.046, -0.270), Vector3(0.025, -0.035, -0.284),
			Vector3(0.024, -0.027, -0.296), Vector3(0.023, -0.022, -0.305)],
		"fore": CarbineHD.LHAND - CarbineHD.HIP_ORIGIN,
		"fore_half": Vector2(0.014, 0.016),
		"r_elbow": CarbineHD.HIP_ORIGIN + Vector3(0.24, -0.23, -0.03),
		"r_shoulder": CarbineHD.HIP_ORIGIN + Vector3(0.20, -0.42, 0.37),
		"l_elbow": CarbineHD.HIP_ORIGIN + Vector3(-0.185, -0.248, -0.277),
		"l_shoulder": CarbineHD.HIP_ORIGIN + Vector3(-0.34, -0.430, 0.04),
		"knob": Vector3(0.0418, -0.0298, -0.313),
		"mag": Vector3(0.0, -0.060, -0.448),
	},
	&"shotgun_12": {
		"origin": ShotgunHD.HIP_ORIGIN,
		"grip": Vector3(0.0, -0.083, -0.284),
		"grip_axis": Vector3(0.0, -0.81, 0.58),
		"grip_half": Vector2(0.0185, 0.023),
		# the trigger sits far forward under the receiver: the index rests straight along the right flank
		"trigger": [Vector3(0.026, -0.060, -0.300), Vector3(0.0245, -0.055, -0.318), Vector3(0.0235, -0.050, -0.336),
			Vector3(0.0228, -0.047, -0.354), Vector3(0.0222, -0.046, -0.370)],
		"thumb_r": [Vector3(0.027, -0.052, -0.258), Vector3(0.024, -0.041, -0.272), Vector3(0.018, -0.031, -0.288),
			Vector3(0.014, -0.023, -0.304), Vector3(0.012, -0.017, -0.316)],
		"fore": Vector3(0.0, -0.0275, -0.683),
		"fore_half": Vector2(0.0237, 0.0227),
		"r_elbow": ShotgunHD.HIP_ORIGIN + Vector3(0.24, -0.23, -0.03),
		"r_shoulder": ShotgunHD.HIP_ORIGIN + Vector3(0.20, -0.42, 0.37),
		"l_elbow": ShotgunHD.HIP_ORIGIN + Vector3(-0.25, -0.224, -0.463),
		"l_shoulder": ShotgunHD.HIP_ORIGIN + Vector3(-0.36, -0.404, -0.143),
		# no bolt: `knob` unused; `mag` = under the loading port (shells are pushed in from below)
		"knob": Vector3(0.0, -0.0305, -0.512),
		"mag": Vector3(0.0, -0.062, -0.512),
	},
	&"rifle_3006": {
		"origin": Rifle3006HD.HIP_ORIGIN,
		"grip": Vector3(0.0, -0.083, -0.284),
		"grip_axis": Vector3(0.0, -0.81, 0.58),
		"grip_half": Vector2(0.0185, 0.023),
		"trigger": [Vector3(0.026, -0.060, -0.300), Vector3(0.017, -0.062, -0.325), Vector3(0.010, -0.065, -0.347),
			Vector3(0.004, -0.071, -0.362), Vector3(0.000, -0.080, -0.368)],
		# the receiver starts right behind the trigger: the thumb ends on its right flank
		"thumb_r": [Vector3(0.027, -0.050, -0.258), Vector3(0.025, -0.039, -0.272), Vector3(0.0235, -0.030, -0.286),
			Vector3(0.0225, -0.024, -0.298), Vector3(0.022, -0.020, -0.306)],
		"fore": Vector3(0.0, -0.027, -0.600),
		"fore_half": Vector2(0.0257, 0.025),
		"r_elbow": Rifle3006HD.HIP_ORIGIN + Vector3(0.24, -0.23, -0.03),
		"r_shoulder": Rifle3006HD.HIP_ORIGIN + Vector3(0.20, -0.42, 0.37),
		"l_elbow": Rifle3006HD.HIP_ORIGIN + Vector3(-0.25, -0.2235, -0.38),
		"l_shoulder": Rifle3006HD.HIP_ORIGIN + Vector3(-0.36, -0.4035, -0.06),
		"knob": Vector3(0.0345, 0.0016, -0.434),   # operating handle (semi-auto: not worked by the hands)
		"mag": Vector3(0.0, -0.088, -0.503),      # lower half of the detachable box
	},
	&"rifle_338": {
		"origin": Rifle338HD.HIP_ORIGIN,
		"grip": Vector3(0.0, -0.086, -0.284),
		"grip_axis": Vector3(0.0, -0.81, 0.58),
		"grip_half": Vector2(0.0195, 0.024),
		# long action: the trigger is 3 cm further forward than on the .308
		"trigger": [Vector3(0.026, -0.062, -0.302), Vector3(0.017, -0.068, -0.331), Vector3(0.010, -0.070, -0.356),
			Vector3(0.004, -0.074, -0.376), Vector3(0.000, -0.081, -0.386)],
		"thumb_r": [Vector3(0.028, -0.054, -0.258), Vector3(0.025, -0.044, -0.272), Vector3(0.019, -0.035, -0.288),
			Vector3(0.015, -0.027, -0.304), Vector3(0.013, -0.020, -0.316)],
		"fore": Vector3(0.0, -0.034, -0.620),
		"fore_half": Vector2(0.0187, 0.028),
		"r_elbow": Rifle338HD.HIP_ORIGIN + Vector3(0.24, -0.23, -0.03),
		"r_shoulder": Rifle338HD.HIP_ORIGIN + Vector3(0.20, -0.42, 0.37),
		"l_elbow": Rifle338HD.HIP_ORIGIN + Vector3(-0.256, -0.2305, -0.40),
		"l_shoulder": Rifle338HD.HIP_ORIGIN + Vector3(-0.366, -0.4105, -0.08),
		# the .308 bolt scaled 1.1 across and moved back by BOLT_SHIFT
		"knob": Vector3(0.0535 * 1.1, -0.0375 * 1.1, -0.3335 - Rifle338HD.BOLT_SHIFT),
		"mag": Vector3(0.0, -0.094, -0.500),
	},
}

static var _cache: Dictionary = {}
static var _material: ShaderMaterial = null


## { right: ArrayMesh, left: ArrayMesh, triangles: int, right_tris, left_tris, build_ms,
##   right_hand / left_hand / right_shoulder / left_shoulder / knob / mag: Vector3 (camera space, hip pose) }
## `occluders` = gun triangles in gun space (for the baked contact shadow of the hands); optional.
## `gun_bounds` = bounding box of those triangles (gun space); computed from them when empty.
static func get_arms(id: StringName, occluders: PackedVector3Array = PackedVector3Array(), gun_bounds: AABB = AABB()) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = build(SPECS[id], occluders, gun_bounds, id)
	return _cache[id]


static func get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		var wood: ShaderMaterial = RifleHD.get_materials()[RifleHD.SURF_WOOD]
		_material.set_shader_parameter(&"noise_tex", wood.get_shader_parameter(&"noise_tex"))
	return _material


static func build(spec: Dictionary, occluders: PackedVector3Array = PackedVector3Array(), gun_bounds: AABB = AABB(), id: StringName = &"") -> Dictionary:
	var t0: int = Time.get_ticks_msec()
	var o: Vector3 = spec["origin"]
	var right: HDMesh = HDMesh.new()
	var left: HDMesh = HDMesh.new()
	right.xf = Transform3D(Basis.IDENTITY, o)
	left.xf = Transform3D(Basis.IDENTITY, o)
	if id == &"carbine_22":
		_carbine_grip(right, spec)
		_carbine_support(left, spec)
	else:
		_right_arm(right, spec)
		_left_arm(left, spec)
	var built_r: Dictionary = right.build()
	var built_l: Dictionary = left.build()
	var faces: PackedVector3Array = right.get_faces().duplicate()
	faces.append_array(left.get_faces())
	for p: Vector3 in occluders:
		faces.push_back(p + o)
	var tm: TriangleMesh = TriangleMesh.new()
	tm.create_from_faces(faces)
	if not gun_bounds.has_surface():
		gun_bounds = AABB(occluders[0], Vector3.ZERO) if not occluders.is_empty() else AABB()
		for p: Vector3 in occluders:
			gun_bounds = gun_bounds.expand(p)
	# the gun can only shade the vertices within the AO radius of its bounding box; the rest of the sleeve only shades itself
	var near: AABB = AABB(gun_bounds.position + o, gun_bounds.size).grow(AO_RADIUS) if gun_bounds.has_surface() else AABB()
	HDMesh.bake_ao(built_r, tm, AO_RAYS, AO_RADIUS, 0.6, 0.6, near)
	HDMesh.bake_ao(built_l, tm, AO_RAYS, AO_RADIUS, 0.6, 0.6, near)
	var mats: Dictionary = {0: get_material()}
	if id == &"carbine_22":
		var cloth := get_material().duplicate() as ShaderMaterial
		cloth.set_shader_parameter(&"fill_light", 0.32)
		mats[0] = cloth
	var mesh_r: ArrayMesh = ArrayMesh.new()
	HDMesh.commit(built_r, mesh_r, mats)
	var mesh_l: ArrayMesh = ArrayMesh.new()
	if id == &"carbine_22":
		_commit_support(built_l["surfaces"][0], mesh_l, mats[0], spec["fore"] + o)
	else:
		HDMesh.commit(built_l, mesh_l, mats)
	# A cached alternative keeps the visual token attached to the glove without
	# another draw node or a per-frame mesh allocation.
	var mesh_feed: ArrayMesh = mesh_l
	if id != &"carbine_22":
		var token: HDMesh = HDMesh.new()
		token.xf = Transform3D(Basis.IDENTITY, o)
		token.surface(0)
		token.paint(Color(0.82, 0.08, 0.045) if id == &"shotgun_12" else Color(0.92, 0.63, 0.12), 0.0, 0.38, 0.0, 4)
		var c: Vector3 = (spec["fore"] as Vector3) + Vector3(-0.023, 0.010, 0.011)
		token.lathe([Vector3(-0.021, 0.0, 0), Vector3(-0.021, 0.006, 0), Vector3(0.014, 0.006, 0)], 16, c, Vector3.FORWARD)
		token.paint(Color(0.72, 0.53, 0.25) if id == &"shotgun_12" else Color(0.56, 0.42, 0.25), 0.0, 0.42, 0.0, 4)
		token.lathe([Vector3(0.014, 0.006, 0), Vector3(0.021, 0.006, 0), Vector3(0.021, 0.0, 0)], 16, c, Vector3.FORWARD)
		var built_feed: Dictionary = built_l.duplicate(true)
		var dest: Dictionary = built_feed["surfaces"][0]
		var detail: Dictionary = token.build()["surfaces"][0]
		var offset: int = (dest["pos"] as PackedVector3Array).size()
		for key: String in ["pos", "nrm", "uv", "uv2", "col", "conc"]:
			var values = dest[key]
			values.append_array(detail[key])
			dest[key] = values
		var indices: PackedInt32Array = dest["idx"]
		for index: int in detail["idx"]:
			indices.append(index + offset)
		dest["idx"] = indices
		mesh_feed = ArrayMesh.new()
		HDMesh.commit(built_feed, mesh_feed, mats)
	return {
		"right": mesh_r, "left": mesh_l, "left_feed": mesh_feed,
		"triangles": right.triangle_count() + left.triangle_count(),
		"right_tris": right.triangle_count(), "left_tris": left.triangle_count(),
		"right_hand": (spec["grip"] as Vector3) + o, "left_hand": (spec["fore"] as Vector3) + o,
		"right_shoulder": spec["r_shoulder"], "left_shoulder": spec["l_shoulder"],
		"right_elbow": spec["r_elbow"], "left_elbow": spec["l_elbow"],
		"knob": (spec["knob"] as Vector3) + o, "knob_gun": spec["knob"], "mag": (spec["mag"] as Vector3) + o,
		"build_ms": Time.get_ticks_msec() - t0,
	}


# --- poses ------------------------------------------------------------------------------------------

## Rigid swing of an arm about a pivot (elbow or shoulder) so that the hand point `hand` lands on `target` (both in the
## arm's parent space at rest), blended by `weight`. `roll` turns the arm about its own axis (radians).
## The residual length change slides the arm along that axis. Returns the arm node transform.
static func reach(pivot: Vector3, hand: Vector3, target: Vector3, weight: float, roll: float = 0.0) -> Transform3D:
	var goal: Vector3 = hand.lerp(target, clampf(weight, 0.0, 1.0))
	var from: Vector3 = hand - pivot
	var to: Vector3 = goal - pivot
	var b: Basis = Basis(Quaternion(from.normalized(), to.normalized()))
	if roll != 0.0:
		b = Basis(to.normalized(), roll) * b
	var xf: Transform3D = Transform3D(b, pivot - b * pivot)
	xf.origin += to.normalized() * (to.length() - from.length())
	return xf


# --- arms -------------------------------------------------------------------------------------------

## Point on the ellipse wrapped by a hand: frame x = theta 0, y = theta 90, z = along the held part.
static func _wrap(fr: Transform3D, half: Vector2, theta_deg: float, h: float, rho: float) -> Vector3:
	var t: float = deg_to_rad(theta_deg)
	return fr * Vector3(cos(t) * (half.x + rho), sin(t) * (half.y + rho), h)


## One cached blend shape closes the thumb and fingers against the smaller
## prop during the exchange. The heel, cuff and forearm retain their volume.
static func _commit_support(data: Dictionary, mesh: ArrayMesh, mat: Material, centre: Vector3) -> void:
	var base: Array = []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX] = data["pos"]
	base[Mesh.ARRAY_NORMAL] = data["nrm"]
	base[Mesh.ARRAY_TEX_UV] = data["uv"]
	base[Mesh.ARRAY_TEX_UV2] = data["uv2"]
	base[Mesh.ARRAY_COLOR] = data["col"]
	base[Mesh.ARRAY_INDEX] = data["idx"]
	var closed: Array = []
	closed.resize(Mesh.ARRAY_MAX)
	var vertices: PackedVector3Array = data["pos"].duplicate()
	var normals: PackedVector3Array = data["nrm"].duplicate()
	for i in vertices.size():
		var v := vertices[i] - centre
		var u := clampf((v.y + 0.034) / 0.029, 0.0, 1.0)
		var curl := smoothstep(0.0, 1.0, u)
		var side := smoothstep(-0.008, 0.008, v.x)
		var inset := lerpf(0.010, -0.008, side)
		v.x += inset * curl
		v.y -= 0.004 * curl * smoothstep(0.011, 0.032, absf(v.z))
		v.z *= 1.0 - 0.14 * curl
		vertices[i] = centre + v
		var normal := normals[i]
		normal.y -= normal.x * inset * 6.0 * u * (1.0 - u) / 0.029
		normals[i] = normal.normalized()
	closed[Mesh.ARRAY_VERTEX] = vertices
	closed[Mesh.ARRAY_NORMAL] = normals
	mesh.add_blend_shape(&"Grasp")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, [closed])
	mesh.surface_set_material(0, mat)


## The .22 has a shallow stock. Shape the glove around its curved underside
## instead of wrapping three parallel fingers around a vertical ellipse.
static func _carbine_grip(k: HDMesh, spec: Dictionary) -> void:
	var o: Vector3 = spec["origin"]
	var palm: Array = [
		[Vector3(0.020, -0.070, -0.310), 0.033, 0.012],
		[Vector3(0.026, -0.067, -0.295), 0.039, 0.015],
		[Vector3(0.030, -0.065, -0.274), 0.039, 0.018],
		[Vector3(0.036, -0.063, -0.255), 0.035, 0.020],
		[Vector3(0.045, -0.065, -0.240), 0.033, 0.022],
	]
	_arm_tube(k, palm, Vector3(0.056, -0.072, -0.225), spec["r_elbow"] - o,
			spec["r_shoulder"] - o, Vector3(0, -0.89, 0.45), 1.0, CARBINE_RINGS)
	_paint(k, GLOVE)
	# Overlap the knuckles on the far side. Stagger the fingertips against the wood.
	for i in 3:
		var u := float(i)
		var z := -0.312 + u * 0.0185
		var y := -0.078 - u * 0.013 + u * u * 0.003
		var tip := -0.052 - u * 0.010
		_finger(k, [
			Vector3(0.028, -0.067 - u * 0.009, z + 0.012),
			Vector3(0.021, y, z),
			Vector3(0.007, y - 0.011, z - 0.001),
			Vector3(-0.011, y - 0.010, z - 0.005),
			Vector3(-0.021, y + 0.001, z - 0.004),
			Vector3(-0.024, tip - 0.009, z + 0.001),
			Vector3(-0.022, tip, z + 0.007 + 0.002 * u)
		], 0.0100 - 0.0009 * u, Vector3.FORWARD)
	_finger(k, spec["trigger"], 0.0095, Vector3.UP)
	_thumb_pad(k, palm[2][0], spec["thumb_r"][1], Vector3.RIGHT, o)
	_finger(k, spec["thumb_r"], 0.011, Vector3.RIGHT)


## A cupped palm, with the wrist on the line of the sleeve. A long thenar
## contour carries the thumb forward along the visible side of the stock.
static func _carbine_support(k: HDMesh, spec: Dictionary) -> void:
	var o: Vector3 = spec["origin"]
	var c: Vector3 = spec["fore"]
	var palm: Array = [
		[c + Vector3(0.013, -0.021, -0.001), 0.037, 0.012],
		[c + Vector3(0.002, -0.026, -0.002), 0.042, 0.015],
		[c + Vector3(-0.013, -0.030, 0.000), 0.040, 0.016],
		[c + Vector3(-0.026, -0.036, 0.008), 0.037, 0.019],
		[c + Vector3(-0.037, -0.045, 0.017), 0.036, 0.024],
	]
	_arm_tube(k, palm, c + Vector3(-0.047, -0.056, 0.030), spec["l_elbow"] - o,
			spec["l_shoulder"] - o, Vector3(0, -0.30, -1), -1.0, CARBINE_RINGS)
	_paint(k, GLOVE)
	for i in 4:
		var u := float(i)
		var z := -0.029 + u * 0.019
		var y := 0.006 - 0.0015 * absf(u - 1.0)
		_finger(k, [c + Vector3(-0.006, -0.026, z * 0.88), c + Vector3(0.006, -0.024, z),
			c + Vector3(0.018, -0.020, z),
			c + Vector3(0.025, -0.008, z), c + Vector3(0.024, y, z - 0.001),
			c + Vector3(0.017, y + 0.007, z - 0.004)], 0.010 - 0.0004 * u, Vector3.FORWARD)
	var thumb: Array = [c + Vector3(-0.036, -0.043, 0.010), c + Vector3(-0.035, -0.029, 0.022),
		c + Vector3(-0.031, -0.014, 0.025), c + Vector3(-0.026, -0.004, 0.012),
		c + Vector3(-0.025, 0.000, -0.006), c + Vector3(-0.023, 0.001, -0.029)]
	_thumb_pad(k, thumb[0], thumb[2], Vector3.LEFT, o)
	_filler(k, Basis(Vector3.UP, -0.14), c + Vector3(-0.024, -0.029, 0.006),
			Vector3(0.019, 0.021, 0.032), o, 20, 12)
	_finger(k, thumb, 0.0115, Vector3.LEFT)


static func _right_arm(k: HDMesh, spec: Dictionary) -> void:
	var a: Vector3 = (spec["grip_axis"] as Vector3).normalized()
	var e0: Vector3 = Vector3.RIGHT
	# front strap direction: perpendicular to the grip axis, toward the muzzle
	var e1: Vector3 = (Vector3.FORWARD - a * Vector3.FORWARD.dot(a)).normalized()
	var g: Vector3 = spec["grip"]
	var half: Vector2 = spec["grip_half"]
	var fr: Transform3D = Transform3D(Basis(e0, e1, a), g)
	var o: Vector3 = spec["origin"]
	var wrist: Vector3 = g + e0 * 0.047 - e1 * 0.063 + a * 0.006
	var elbow: Vector3 = (spec["r_elbow"] as Vector3) - o
	var shoulder: Vector3 = (spec["r_shoulder"] as Vector3) - o
	var palm: Array = [
		[_wrap(fr, half, 32.0, 0.006, 0.012), 0.034, 0.010],
		[fr * Vector3(0.031, -0.004, 0.004), 0.040, 0.013],
		[fr * Vector3(0.033, -0.023, 0.002), 0.038, 0.016],
		[fr * Vector3(0.038, -0.040, 0.004), 0.035, 0.020],
	]
	_arm_tube(k, palm, wrist, elbow, shoulder, a, 1.0)
	# fingers wrap the front strap and end on the left flank
	k.surface(0)
	_paint(k, GLOVE)
	for f: Array in [[-0.006, 0.0098, 200.0], [0.0135, 0.0094, 196.0], [0.030, 0.0085, 186.0]]:
		var h: float = f[0]
		var r: float = f[1]
		var pts: Array = []
		for key: Vector2 in [Vector2(26.0, r + 0.008), Vector2(72.0, r + 0.001), Vector2(122.0, r), Vector2(166.0, r * 0.96), Vector2(f[2], r * 0.9)]:
			pts.append(_wrap(fr, half, key.x, h + (key.x - 26.0) * 0.00002, key.y))
		_finger(k, pts, r, a)
	# A padded thumb base joins the side of the palm, not the hollow inside the grip.
	var thumb: Array = (spec["thumb_r"] as Array).duplicate()
	_thumb_pad(k, palm[2][0], thumb[1], e0, o)
	# Bend toward the centre of the grasp without folding the last joint back.
	thumb[2] = (thumb[2] as Vector3).lerp(g, 0.06)
	thumb[3] = (thumb[3] as Vector3).lerp(g, 0.15)
	thumb[4] = (thumb[4] as Vector3).lerp(g, 0.29) + Vector3(-0.004, -0.003, -0.006)
	thumb.push_front((palm[2][0] as Vector3).lerp(thumb[0], 0.35))
	_finger(k, spec["trigger"], 0.0092, Vector3.UP)
	_finger(k, thumb, 0.0108, Vector3.RIGHT)


static func _left_arm(k: HDMesh, spec: Dictionary) -> void:
	var a: Vector3 = Vector3.FORWARD
	var e0: Vector3 = Vector3.DOWN
	var e1: Vector3 = Vector3.RIGHT
	var c: Vector3 = spec["fore"]
	var half: Vector2 = spec["fore_half"]
	var fr: Transform3D = Transform3D(Basis(e0, e1, a), c)
	var o: Vector3 = spec["origin"]
	var wrist: Vector3 = c + e0 * 0.022 - e1 * 0.060 - a * 0.012
	var elbow: Vector3 = (spec["l_elbow"] as Vector3) - o
	var shoulder: Vector3 = (spec["l_shoulder"] as Vector3) - o
	var palm: Array = [
		[_wrap(fr, half, 35.0, 0.003, 0.012), 0.039, 0.010],
		[fr * Vector3(half.x + 0.013, -0.004, 0.003), 0.040, 0.013],
		[fr * Vector3(half.x + 0.012, -0.023, 0.000), 0.038, 0.016],
		[fr * Vector3(half.x + 0.009, -0.042, -0.005), 0.034, 0.020],
	]
	_arm_tube(k, palm, wrist, elbow, shoulder, a, -1.0)
	k.surface(0)
	_paint(k, GLOVE)
	# fingers curl up the right flank; the index is the most forward
	# tips curl over the top edge, beside the barrel, where the eye sees them
	for f: Array in [[0.029, 0.0096, 172.0], [0.010, 0.0102, 178.0], [-0.009, 0.0098, 174.0], [-0.026, 0.0089, 162.0]]:
		var h: float = f[0]
		var r: float = f[1]
		var pts: Array = []
		for key: Vector2 in [Vector2(28.0, r + 0.008), Vector2(68.0, r + 0.001), Vector2(108.0, r), Vector2(145.0, r * 0.97), Vector2(f[2], r * 0.92)]:
			pts.append(_wrap(fr, half, key.x, h, key.y))
		_finger(k, pts, r, a)
	# The thenar pad overlaps both the palm and thumb root; the bent thumb wraps
	# toward the fore-end instead of sticking straight forward when the arm moves.
	var thumb_root: Vector3 = _wrap(fr, half, -62.0, -0.010, 0.017)
	_thumb_pad(k, palm[2][0], _wrap(fr, half, -87.0, 0.000, 0.013), e0, o)
	_finger(k, [(palm[2][0] as Vector3).lerp(thumb_root, 0.3), thumb_root,
		_wrap(fr, half, -87.0, 0.000, 0.013), _wrap(fr, half, -112.0, 0.010, 0.010),
		_wrap(fr, half, -142.0, 0.018, 0.006)], 0.010, Vector3.FORWARD)


## Soft elongated thenar pad embedded in the palm and the first thumb joint.
static func _thumb_pad(k: HDMesh, palm_point: Vector3, thumb_point: Vector3, outward: Vector3, origin: Vector3) -> void:
	var axis: Vector3 = (thumb_point - palm_point).normalized()
	var side: Vector3 = (outward - axis * outward.dot(axis)).normalized()
	if side.length_squared() < 0.0001:
		side = axis.cross(Vector3.UP).normalized()
	var third: Vector3 = side.cross(axis).normalized()
	var basis: Basis = Basis(side, axis, third)
	var half_len: float = maxf(palm_point.distance_to(thumb_point) * 0.75, 0.022)
	_filler(k, basis, palm_point.lerp(thumb_point, 0.48), Vector3(0.016, half_len, 0.016), origin, 18, 12)


## Closed fists on the knife and handheld items use a simpler internal pad.
static func _filler(k: HDMesh, basis: Basis, center: Vector3, radii: Vector3, origin: Vector3, segments: int = 8, rings: int = 5) -> void:
	var keep: Transform3D = k.xf
	k.xf = Transform3D(basis, origin + center)
	_paint(k, GLOVE)
	k.sphere(Vector3.ZERO, radii, segments, rings)
	k.xf = keep


static func _paint(k: HDMesh, brush: Array, wear: float = 0.0) -> void:
	k.paint(brush[0], 0.0, brush[1], wear, brush[2])


## Palm + wrist + glove cuff + skin + shirt cuff + sleeve, one smooth tube from the knuckles to the
## shoulder. `palm` = [[point, half width, half thickness], ...] from the knuckles to the wrist.
static func _arm_tube(k: HDMesh, palm: Array, wrist: Vector3, elbow: Vector3, shoulder: Vector3, width_axis: Vector3, side: float, points: int = RING_POINTS) -> void:
	var fdir: Vector3 = (elbow - wrist).normalized()
	# [point, half width, half thickness, brush, folds]
	var keys: Array = []
	for i in palm.size():
		var p: Array = palm[i]
		keys.append([p[0], p[1], p[2], GLOVE, 0.0])
		if i < palm.size() - 1:
			var before: Vector3 = palm[maxi(i - 1, 0)][0]
			var after: Vector3 = palm[mini(i + 2, palm.size() - 1)][0]
			var mid: Vector3 = (p[0] as Vector3).cubic_interpolate(palm[i + 1][0], before, after, 0.5)
			keys.append([mid, lerpf(p[1], palm[i + 1][1], 0.5), lerpf(p[2], palm[i + 1][2], 0.5), GLOVE, 0.0])
	keys.append([wrist, 0.030, 0.023, GLOVE, 0.0])
	if points == CARBINE_RINGS:   # bound edge and a narrow contrasting cuff stripe
		keys.append([wrist + fdir * 0.006, 0.030, 0.023, GLOVE, 0.0])
		keys.append([wrist + fdir * 0.010, 0.031, 0.024, GLOVE_SEAM, 0.0])
		keys.append([wrist + fdir * 0.012, 0.032, 0.025, GLOVE_CUFF, 0.0])
		keys.append([wrist + fdir * 0.014, 0.032, 0.025, SHIRT_CUFF, 0.0])
		keys.append([wrist + fdir * 0.016, 0.032, 0.025, GLOVE_CUFF, 0.0])
		keys.append([wrist + fdir * 0.028, 0.031, 0.024, GLOVE_CUFF, 0.0])
	else:
		keys.append([wrist + fdir * 0.020, 0.029, 0.021, GLOVE, 0.0])
	keys.append([wrist + fdir * 0.032, 0.031, 0.0235, GLOVE_CUFF, 0.0])
	keys.append([wrist + fdir * 0.034, 0.027, 0.020, SKIN, 0.0])
	keys.append([wrist + fdir * 0.040, 0.0275, 0.0205, SKIN, 0.0])
	# buttoned shirt cuff with a rolled rim at both ends
	keys.append([wrist + fdir * 0.040, 0.0275, 0.0205, SHIRT_CUFF, 0.0])
	keys.append([wrist + fdir * 0.043, 0.0355, 0.0285, SHIRT_CUFF, 0.0])
	keys.append([wrist + fdir * 0.052, 0.0340, 0.0270, SHIRT_CUFF, 0.0])
	keys.append([wrist + fdir * 0.086, 0.0350, 0.0280, SHIRT_CUFF, 0.02])
	keys.append([wrist + fdir * 0.091, 0.0365, 0.0295, SHIRT_CUFF, 0.0])
	# sleeve: pinched at the cuff seam, two bunched volume folds, widening to the elbow
	keys.append([wrist + fdir * 0.094, 0.031, 0.025, SHIRT, 0.0])
	keys.append([wrist + fdir * 0.118, 0.043, 0.033, SHIRT, 0.10])
	keys.append([wrist + fdir * 0.150, 0.038, 0.030, SHIRT, 0.04])
	keys.append([wrist + fdir * 0.190, 0.046, 0.035, SHIRT, 0.12])
	var fore_len: float = wrist.distance_to(elbow)
	keys.append([wrist + fdir * maxf(fore_len * 0.70, 0.24), 0.046, 0.036, SHIRT, 0.06])
	keys.append([elbow, 0.050, 0.040, SHIRT, 0.09])
	keys.append([shoulder, 0.056, 0.048, SHIRT, 0.0])
	var n: int = keys.size()
	# Spread the wrist turn along the heel of the palm. Abrupt changes of
	# tangent between nearby rings can fold the inside of the glove over itself.
	var wrist_index: int = palm.size() * 2 - 1
	var palm_dir: Vector3 = (wrist - (palm[0][0] as Vector3)).normalized()
	var tans: Array[Vector3] = []
	for i in n:
		var prev: Vector3 = keys[maxi(i - 1, 0)][0]
		var next: Vector3 = keys[mini(i + 1, n - 1)][0]
		var t: Vector3 = next - prev
		if i <= wrist_index + 1:
			var blend: float = smoothstep(0.025, 0.105, (keys[i][0] as Vector3).distance_to(palm[0][0]))
			t = palm_dir.slerp(fdir, blend)
		if t.length_squared() < 1e-10:
			t = fdir
		tans.append(t.normalized())
	# rings with a parallel-transported frame (no twist flips through the bent wrist)
	var u: Vector3 = (width_axis - tans[0] * width_axis.dot(tans[0])).normalized()
	var rings: Array = []
	var centers: Array[Vector3] = []
	var along: PackedFloat32Array = PackedFloat32Array()
	var perim: PackedFloat32Array = PackedFloat32Array()
	var dist: float = 0.0
	for i in n:
		if i > 0:
			u = Quaternion(tans[i - 1], tans[i]) * u
			u = (u - tans[i] * u.dot(tans[i])).normalized()
			dist += (keys[i][0] as Vector3).distance_to(keys[i - 1][0])
		var v: Vector3 = tans[i].cross(u).normalized() * side
		var p: Vector3 = keys[i][0]
		var w: float = keys[i][1]
		var d: float = keys[i][2]
		var fold: float = keys[i][4]
		var exp_n: float = 2.2 if i < wrist_index else 2.0
		var ring: PackedVector3Array = PackedVector3Array()
		for j in points:
			var ang: float = TAU * float(j) / float(points)
			var cs: float = cos(ang)
			var sn: float = sin(ang)
			var x: float = w * signf(cs) * pow(absf(cs), 2.0 / exp_n)
			var y: float = d * signf(sn) * pow(absf(sn), 2.0 / exp_n)
			# cloth folds: a few soft lobes that drift from ring to ring
			var f: float = 1.0 + fold * (0.55 * sin(ang * 3.0 + float(i) * 1.9) + 0.45 * sin(ang * 2.0 - float(i) * 1.3 + 0.7))
			ring.push_back(p + (u * x + v * y) * f)
		rings.append(ring)
		centers.append(p)
		along.push_back(dist)
		perim.push_back(PI * (w + d))
	k.surface(0)
	k.begin_part()
	# knuckle end: rounded cap
	k.crease_deg = 82.0
	_paint(k, GLOVE)
	var cap: PackedVector3Array = PackedVector3Array()
	var tip: Vector3 = centers[0] - tans[0] * 0.008
	for q: Vector3 in rings[0]:
		cap.push_back(centers[0] + (q - centers[0]) * 0.72 - tans[0] * 0.006)
	_skin(k, [cap, rings[0]], [centers[0] - tans[0] * 0.006, centers[0]], PackedFloat32Array([0.0, 0.006]), PackedFloat32Array([perim[0], perim[0]]))
	for q in points:
		k.tri(tip, cap[q], cap[(q + 1) % points], -tans[0])
	for i in n - 1:
		_paint(k, keys[i + 1][3])
		_skin(k, [rings[i], rings[i + 1]], [centers[i], centers[i + 1]], along.slice(i, i + 2), perim.slice(i, i + 2))
	k.crease_deg = 50.0
	# cuff button on the outer side of the shirt cuff
	_paint(k, BUTTON)
	var bi: int = 0
	for i in n:
		if keys[i][3] == SHIRT_CUFF:
			bi = i
	var bc: Vector3 = (centers[bi] + centers[bi - 1]) * 0.5
	var bring: PackedVector3Array = rings[bi]
	var bdir: Vector3 = (bring[points >> 2] - centers[bi]).normalized()
	k.sphere(bc + bdir * (0.027 + 0.002), Vector3(0.004, 0.004, 0.004), 6, 4)


## Quads between consecutive rings, UV = (around, along) in metres for the fabric weave.
static func _skin(k: HDMesh, rings: Array, centers: Array, along: PackedFloat32Array, perim: PackedFloat32Array) -> void:
	for i in rings.size() - 1:
		var ra: PackedVector3Array = rings[i]
		var rb: PackedVector3Array = rings[i + 1]
		var points: int = ra.size()
		var cmid: Vector3 = ((centers[i] as Vector3) + (centers[i + 1] as Vector3)) * 0.5
		for j in points:
			var jn: int = (j + 1) % points
			var fa: float = float(j) / float(points)
			var fb: float = float(j + 1) / float(points)
			var mid: Vector3 = (ra[j] + ra[jn] + rb[j] + rb[jn]) * 0.25
			var out: Vector3 = mid - cmid
			if out.length_squared() < 1e-12:
				out = (ra[j] - (centers[i] as Vector3))
			k.quad(ra[j], ra[jn], rb[jn], rb[j], out,
				Vector2(fa * perim[i], along[i]), Vector2(fb * perim[i], along[i]),
				Vector2(fb * perim[i + 1], along[i + 1]), Vector2(fa * perim[i + 1], along[i + 1]))


## Rounded padded glove finger with a broad root, tapered tip and raised stitched seam.
## The root overlaps the palm; extra tip rings produce a hemisphere instead of a flat fan.
static func _finger(k: HDMesh, pts: Array, radius: float, right_ref: Vector3, compact: bool = false) -> void:
	# Two-handed consumables share the pose with fewer samples and no piping.
	var path: Array = HDMesh.smooth_path(pts, 2 if compact else 3)
	var n: int = path.size()
	var last: Vector3 = path[n - 1]
	var dir: Vector3 = (last - (path[n - 2] as Vector3)).normalized()
	var scales: PackedFloat32Array = PackedFloat32Array()
	for i in n:
		var u: float = float(i) / float(n - 1)
		var joint: float = exp(-pow((u - 0.45) * 11.0, 2.0)) + exp(-pow((u - 0.78) * 12.0, 2.0))
		scales.push_back(lerpf(1.14, 0.82, u) + 0.065 * joint)
	# Rounded end built from several progressively smaller rings.
	var tip: Array = [Vector2(0.22, 0.81), Vector2(0.39, 0.66), Vector2(0.51, 0.43), Vector2(0.57, 0.10)]
	if compact:
		tip = [Vector2(0.35, 0.68), Vector2(0.56, 0.22)]
	for cap: Vector2 in tip:
		path.append(last + dir * radius * cap.x)
		scales.push_back(cap.y)
	k.crease_deg = 80.0
	k.sweep(path, HDMesh.circle_section(radius, 8 if compact else FINGER_SIDES), right_ref, scales)
	if compact:
		k.crease_deg = 50.0
		return
	# Follow the outward side of the finger with a narrow stitched piping, ending before the tip.
	var seam: Array = []
	for i in range(1, n - 2):
		var tangent: Vector3 = ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		var outward: Vector3 = right_ref - tangent * right_ref.dot(tangent)
		if outward.length_squared() < 0.000001:
			outward = tangent.cross(Vector3.FORWARD)
		if outward.length_squared() < 0.000001:
			outward = tangent.cross(Vector3.UP)
		seam.append((path[i] as Vector3) + outward.normalized() * radius * (scales[i] * 0.98))
	_paint(k, GLOVE_SEAM)
	k.sweep(seam, HDMesh.circle_section(0.00065, 4), right_ref)
	_paint(k, GLOVE)
	k.crease_deg = 50.0


## Where the centre of the right fist sits relative to the bolt knob while working the bolt.
const KNOB_GRAB: Vector3 = Vector3(-0.004, -0.0185, 0.0255)


## Arm transforms of a bolt gun for the current animation state: [RightArm, LeftArm] (parent = Gun).
## `cycle_t` / `reload_t` are normalised 0..1 (negative = not playing). `knob_now` = bolt knob in Gun
## space right now (Mover transform * arms["knob_gun"]). Bolt cycle: the right fist leaves the grip, rides
## the knob up, back, forward and down, and returns. During reload the right fist holds the bolt
## while the left hand performs either individual feed pulses or a magazine swap.
static func bolt_pose(arms: Dictionary, cycle_t: float, reload_t: float, knob_now: Vector3, feeds: int = 0) -> Array[Transform3D]:
	var w_r: float = 0.0
	if cycle_t >= 0.0:
		w_r = smoothstep(0.0, 0.14, cycle_t) * (1.0 - smoothstep(0.86, 1.0, cycle_t))
	if reload_t >= 0.0:
		w_r = maxf(w_r, smoothstep(0.0, 0.12, reload_t) * (1.0 - smoothstep(0.88, 1.0, reload_t)))
	# pivot at the elbows (just outside the view): the forearm tilts toward the target instead of
	# translating with the hand, the way a real forearm does
	var r: Transform3D = reach(arms["right_elbow"], arms["right_hand"], knob_now + KNOB_GRAB, w_r, 0.6 * w_r)
	return [r, feed_reach(arms, reload_t, feeds) if feeds > 0 else mag_reach(arms, reload_t)]


## LeftArm transform of a magazine swap (`reload_t` 0..1, negative = at rest on the fore-end): the hand leaves
## the fore-end, drops to the magazine, pulls it down, brings it back and returns.
static func mag_reach(arms: Dictionary, reload_t: float) -> Transform3D:
	if reload_t < 0.0:
		return Transform3D.IDENTITY
	var w_l: float = smoothstep(0.08, 0.28, reload_t) * (1.0 - smoothstep(0.72, 0.92, reload_t))
	var dip: float = sin(clampf((reload_t - 0.32) / 0.36, 0.0, 1.0) * PI)
	var target: Vector3 = (arms["mag"] as Vector3) + Vector3(-0.01, -0.08 * dip, 0.01 * dip)
	return reach(arms["left_elbow"], arms["left_hand"], target, w_l)


## Each pulse finishes at the corresponding unit confirmation time. The outer envelope
## keeps the arm in the loading pose between pulses and blends in and out once.
static func feed_reach(arms: Dictionary, reload_t: float, feeds: int) -> Transform3D:
	if reload_t < 0.0 or feeds <= 0:
		return Transform3D.IDENTITY
	var w: float = smoothstep(0.0, 0.12, reload_t) * (1.0 - smoothstep(0.88, 1.0, reload_t))
	var dip: float = 0.5 - 0.5 * cos(TAU * reload_t * float(feeds))
	var target: Vector3 = (arms["mag"] as Vector3) + Vector3(-0.004, -0.075 * dip, 0.012 * dip)
	return reach(arms["left_elbow"], arms["left_hand"], target, w)


## Pump gun: the left hand follows the fore-end during a cycle or pulses during reload.
static func pump_pose(arms: Dictionary, pump_z: float, reload_t: float, feeds: int = 1) -> Array[Transform3D]:
	var l: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, pump_z))
	if reload_t >= 0.0:
		l = feed_reach(arms, reload_t, maxi(feeds, 1))
	return [Transform3D.IDENTITY, l]
