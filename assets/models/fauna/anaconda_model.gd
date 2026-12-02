extends RefCounted
## Procedural meshes and the shared materials of the Pantanal anaconda (anaconda_visual.gd).
## Flat-shaded low-poly. Colour is per quad (a sector of the tube cross-section): dark olive back, lighter flanks with two
## rows of round black blotches, yellowish-cream belly. Built once, cached in statics, shared by every instance.
## Every triangle is oriented away from a reference point inside its solid, so winding never needs tuning.
## Axes: forward -Z, origin on the ground, y up. A 4 m snake coiled into ~0.9 m x 0.4 m, with the neck and head out front
## (the hit boxes of PredatorVisualBase.HIT_ZONES[&"anaconda"]).

const SIDES: int = 8
const JAW_SIDES: int = 6
## The coil is a helix around its own centre (the Coil node sits at COIL_Z on the rig): 2.5 turns, first on the ground,
## then rising onto a second layer. It starts at the front (neck base) and ends at the rear (tail base).
const COIL_TURNS: float = 2.5
const COIL_STEPS: int = 30
const COIL_R0: float = 0.3
const COIL_R1: float = 0.2
const COIL_Y0: float = 0.105
const COIL_Y1: float = 0.27
const TUBE_R: float = 0.105

const BACK: Color = Color(0.12, 0.16, 0.06)
const FLANK: Color = Color(0.24, 0.29, 0.1)
const LOWER: Color = Color(0.43, 0.44, 0.19)
const BELLY: Color = Color(0.78, 0.7, 0.42)
const SPOT: Color = Color(0.035, 0.04, 0.025)
const MOUTH: Color = Color(0.7, 0.3, 0.3)
const TOOTH: Color = Color(0.92, 0.9, 0.78)
const TONGUE: Color = Color(0.78, 0.1, 0.14)
const EYE: Color = Color(0.9, 0.7, 0.1)

## Palettes by sector, from the back down: [top, upper flank, side, lower flank, belly].
const PAL_BODY: Array[Color] = [BACK, FLANK, LOWER, BELLY, BELLY]
const PAL_HEAD: Array[Color] = [BACK, BACK, FLANK, LOWER, BELLY]
const PAL_JAW: Array[Color] = [MOUTH, MOUTH, LOWER, BELLY, BELLY]

static var _skin: StandardMaterial3D = null
static var _eye: StandardMaterial3D = null
static var _tongue: StandardMaterial3D = null
static var _cache: Dictionary = {}


static func skin_material() -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.roughness = 0.5   # wet skin: a soft sheen, not plastic
		_skin.resource_name = "anaconda_skin"
	return _skin


static func eye_material() -> StandardMaterial3D:
	if _eye == null:
		_eye = StandardMaterial3D.new()
		_eye.albedo_color = EYE
		_eye.emission_enabled = true
		_eye.emission = Color(0.9, 0.55, 0.05)
		_eye.emission_energy_multiplier = 0.5
		_eye.roughness = 0.35
		_eye.resource_name = "anaconda_eye"
	return _eye


static func tongue_material() -> StandardMaterial3D:
	if _tongue == null:
		_tongue = StandardMaterial3D.new()
		_tongue.albedo_color = TONGUE
		_tongue.roughness = 0.6
		_tongue.resource_name = "anaconda_tongue"
	return _tongue


## Position of the coil centreline at t in 0..1, relative to the coil centre.
static func coil_point(t: float) -> Vector3:
	var ang: float = t * COIL_TURNS * TAU
	var r: float = lerpf(COIL_R0, COIL_R1, t)
	var y: float = COIL_Y0 + (COIL_Y1 - COIL_Y0) * smoothstep(0.42, 0.6, t)
	return Vector3(sin(ang) * r, y, -cos(ang) * r)


## part: &"coil" | &"neck" | &"head" | &"jaw" | &"eyes" | &"tongue" | &"tail1" | &"tail2".
static func part_mesh(part: StringName) -> ArrayMesh:
	if not _cache.has(part):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		match part:
			&"coil": _build_coil(st)
			&"neck": _build_neck(st)
			&"head": _build_head(st)
			&"jaw": _build_jaw(st)
			&"eyes": _build_eyes(st)
			&"tongue": _build_tongue(st)
			&"tail1": _build_tail(st, 0.07, 0.046)
			_: _build_tail(st, 0.046, 0.01)
		st.generate_normals()
		var m: ArrayMesh = st.commit()
		m.resource_name = "anaconda_" + String(part)
		_cache[part] = m
	return _cache[part]


static func triangle_count() -> int:
	var total: int = 0
	for part: StringName in [&"coil", &"neck", &"head", &"jaw", &"eyes", &"tongue", &"tail1", &"tail2"]:
		total += part_mesh(part).get_faces().size() / 3
	return total


# ---- parts ----------------------------------------------------------------------------------------------------------

static func _build_coil(st: SurfaceTool) -> void:
	var pts: Array[Vector3] = []
	var radii: Array[Vector2] = []
	for i: int in COIL_STEPS + 1:
		var t: float = float(i) / float(COIL_STEPS)
		pts.append(coil_point(t))
		# thin at the neck base, full body through the middle, narrowing toward the tail
		var r: float = TUBE_R * (0.82 + 0.18 * smoothstep(0.0, 0.25, t)) * (1.0 - 0.32 * smoothstep(0.6, 1.0, t))
		radii.append(Vector2(r, r))
	_tube(st, pts, radii, SIDES, Vector3.UP, PAL_BODY, 3)


## One neck segment, 0.13 m along -Z from its pivot, overlapping the next one a little so a bend shows no gap.
static func _build_neck(st: SurfaceTool) -> void:
	var pts: Array[Vector3] = [Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.0, -0.06), Vector3(0.0, 0.0, -0.13)]
	var radii: Array[Vector2] = [Vector2(0.058, 0.058), Vector2(0.078, 0.078), Vector2(0.066, 0.066)]
	_tube(st, pts, radii, SIDES, Vector3.UP, PAL_BODY, 2)


## Head, local to the neck tip: snout toward -Z, wide at the jaw hinge, flat on top. Two fangs under the upper lip.
static func _build_head(st: SurfaceTool) -> void:
	var pts: Array[Vector3] = [Vector3(0.0, 0.0, 0.04), Vector3(0.0, 0.0, -0.03), Vector3(0.0, -0.005, -0.1),
		Vector3(0.0, -0.01, -0.17), Vector3(0.0, -0.012, -0.215)]
	var radii: Array[Vector2] = [Vector2(0.055, 0.045), Vector2(0.08, 0.05), Vector2(0.07, 0.042),
		Vector2(0.045, 0.03), Vector2(0.03, 0.022)]
	_tube(st, pts, radii, SIDES, Vector3.UP, PAL_HEAD, 0)
	for sx: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(sx * 0.026, -0.03, -0.15)
		_pyr(st, base, base + Vector3(0.0, -0.045, 0.0), 0.01, 0.01, TOOTH)


## Lower jaw, local to the jaw pivot (head local (0, -0.035, 0)); the mouth interior (pink) shows from above when it opens.
static func _build_jaw(st: SurfaceTool) -> void:
	var pts: Array[Vector3] = [Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.0, -0.07), Vector3(0.0, 0.0, -0.14),
		Vector3(0.0, 0.0, -0.2)]
	var radii: Array[Vector2] = [Vector2(0.06, 0.022), Vector2(0.065, 0.022), Vector2(0.042, 0.018), Vector2(0.028, 0.015)]
	_tube(st, pts, radii, JAW_SIDES, Vector3.UP, PAL_JAW, 0)


static func _build_eyes(st: SurfaceTool) -> void:
	for sx: float in [-1.0, 1.0]:
		_octa(st, Vector3(sx * 0.064, 0.026, -0.075), Vector3(0.014, 0.014, 0.019), EYE)


## Forked tongue lying flat, root at the origin, tip toward -Z (scaled along Z to flick). Two-sided.
static func _build_tongue(st: SurfaceTool) -> void:
	var w: float = 0.006
	var root_l: Vector3 = Vector3(-w, 0.0, 0.0)
	var root_r: Vector3 = Vector3(w, 0.0, 0.0)
	var mid_l: Vector3 = Vector3(-w, 0.0, -0.09)
	var mid_r: Vector3 = Vector3(w, 0.0, -0.09)
	var tip_l: Vector3 = Vector3(-0.02, 0.0, -0.15)
	var tip_r: Vector3 = Vector3(0.02, 0.0, -0.15)
	for dir: Vector3 in [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 1.0, 0.0)]:
		_tri(st, root_l, root_r, mid_r, TONGUE, dir)
		_tri(st, root_l, mid_r, mid_l, TONGUE, dir)
		_tri(st, mid_l, mid_l + Vector3(0.0, 0.0, -0.01), tip_l, TONGUE, dir)
		_tri(st, mid_r, mid_r + Vector3(0.0, 0.0, -0.01), tip_r, TONGUE, dir)


## Tail piece lying along +Z from its pivot, 0.22 m long, tapering from r0 to r1.
static func _build_tail(st: SurfaceTool, r0: float, r1: float) -> void:
	var pts: Array[Vector3] = [Vector3(0.0, 0.0, -0.02), Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.0, 0.22)]
	var radii: Array[Vector2] = [Vector2(r0, r0), Vector2(lerpf(r0, r1, 0.5), lerpf(r0, r1, 0.5)), Vector2(r1, r1)]
	_tube(st, pts, radii, SIDES, Vector3.UP, PAL_BODY, 0)


# ---- helpers --------------------------------------------------------------------------------------------------------

## Tube along `pts` with an elliptical cross-section (half width, half height) per point. Sector colours by palette; with
## spot_mod > 0 the two upper-flank sectors get black blotches, staggered, one ring in spot_mod.
static func _tube(st: SurfaceTool, pts: Array[Vector3], radii: Array[Vector2], n: int, up_hint: Vector3,
		pal: Array[Color], spot_mod: int) -> void:
	var m: int = pts.size()
	var rights: Array[Vector3] = []
	var ups: Array[Vector3] = []
	for i: int in m:
		var tangent: Vector3 = (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var right: Vector3 = tangent.cross(up_hint).normalized()
		rights.append(right)
		ups.append(right.cross(tangent).normalized())
	for i: int in m - 1:
		var mid: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for k: int in n:
			var a: Vector3 = _ring_point(pts, radii, rights, ups, i, k, n)
			var b: Vector3 = _ring_point(pts, radii, rights, ups, i, k + 1, n)
			var c: Vector3 = _ring_point(pts, radii, rights, ups, i + 1, k + 1, n)
			var d: Vector3 = _ring_point(pts, radii, rights, ups, i + 1, k, n)
			var col: Color = _sector_color(k, n, pal)
			if spot_mod > 0 and n == SIDES:
				if (k == 0 and i % spot_mod == 0) or (k == 2 and (i + 1) % spot_mod == 0):
					col = SPOT
				elif i % 2 == 1:
					col = col.darkened(0.07)
			_tri_c(st, a, b, c, mid, col)
			_tri_c(st, a, c, d, mid, col)
	for end: int in [0, m - 1]:
		var inner: Vector3 = pts[1] if end == 0 else pts[m - 2]
		var p0: Vector3 = _ring_point(pts, radii, rights, ups, end, 0, n)
		for k: int in range(1, n - 1):
			_tri_c(st, p0, _ring_point(pts, radii, rights, ups, end, k, n),
				_ring_point(pts, radii, rights, ups, end, k + 1, n), inner, pal[0])


static func _ring_point(pts: Array[Vector3], radii: Array[Vector2], rights: Array[Vector3], ups: Array[Vector3],
		i: int, k: int, n: int) -> Vector3:
	var a: float = (float(k % n) + 0.5) * TAU / float(n)
	return pts[i] + rights[i] * (radii[i].x * cos(a)) + ups[i] * (radii[i].y * sin(a))


## Colour of quad k: its middle angle runs from the right side (k = n - 1 .. 0) over the back (k = n / 4) and down the belly.
static func _sector_color(k: int, n: int, pal: Array[Color]) -> Color:
	var s: float = sin(float(k + 1) * TAU / float(n))
	if s > 0.9:
		return pal[0]
	if s > 0.5:
		return pal[1]
	if s > -0.1:
		return pal[2]
	if s > -0.9:
		return pal[3]
	return pal[4]


## Triangle wound so the face looks away from `inside`.
static func _tri_c(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).dot(a - inside) < 0.0:
		var t: Vector3 = b
		b = c
		c = t
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, inside_dir: Vector3) -> void:
	_tri_c(st, a, b, c, a + inside_dir, col)


## Open three-sided pyramid (no base): base triangle in the XZ plane around `base`, apex above or below it.
static func _pyr(st: SurfaceTool, base: Vector3, apex: Vector3, sx: float, sz: float, col: Color) -> void:
	var p0: Vector3 = base + Vector3(-sx, 0.0, sz)
	var p1: Vector3 = base + Vector3(sx, 0.0, sz)
	var p2: Vector3 = base + Vector3(0.0, 0.0, -sz)
	var inside: Vector3 = base - (apex - base)
	_tri_c(st, apex, p0, p1, inside, col)
	_tri_c(st, apex, p1, p2, inside, col)
	_tri_c(st, apex, p2, p0, inside, col)


static func _octa(st: SurfaceTool, c: Vector3, r: Vector3, col: Color) -> void:
	var px: Vector3 = c + Vector3(r.x, 0.0, 0.0)
	var nx: Vector3 = c - Vector3(r.x, 0.0, 0.0)
	var py: Vector3 = c + Vector3(0.0, r.y, 0.0)
	var ny: Vector3 = c - Vector3(0.0, r.y, 0.0)
	var pz: Vector3 = c + Vector3(0.0, 0.0, r.z)
	var nz: Vector3 = c - Vector3(0.0, 0.0, r.z)
	for top: Vector3 in [py, ny]:
		for pair: Array in [[px, pz], [pz, nx], [nx, nz], [nz, px]]:
			_tri_c(st, top, pair[0], pair[1], c, col)
