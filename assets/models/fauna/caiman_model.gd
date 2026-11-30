extends RefCounted
## Procedural meshes and the two shared materials of the Pantanal caiman (caiman_visual.gd).
## Flat-shaded low-poly, vertex colours (dark olive back, pale belly). Built once, cached in statics, shared by every
## instance. Every triangle is oriented away from a reference point inside its solid, so winding never needs tuning.
## Axes: forward -Z, origin on the water line, y up. Length 2.4 m, the hit boxes of PredatorVisualBase.HIT_ZONES[&"caiman"].

const RING_SIDES: int = 8
const LEG_SIDES: int = 6

const BACK: Color = Color(0.13, 0.17, 0.08)
const FLANK: Color = Color(0.2, 0.25, 0.11)
const BELLY: Color = Color(0.55, 0.5, 0.3)
const MOUTH: Color = Color(0.62, 0.27, 0.25)
const TOOTH: Color = Color(0.9, 0.86, 0.72)
const SCUTE: Color = Color(0.1, 0.12, 0.06)
const FOAM: Color = Color(0.6, 0.68, 0.58)
const EYE: Color = Color(0.95, 0.72, 0.1)

## Torso rings front to back: [z, half width, half height, centre y].
const TORSO: Array = [
	[-0.6, 0.12, 0.09, 0.19], [-0.35, 0.2, 0.13, 0.2], [-0.05, 0.225, 0.145, 0.2],
	[0.3, 0.22, 0.14, 0.2], [0.5, 0.17, 0.11, 0.19],
]
## Tail rings, z relative to the tail pivot (z = 0.5 on the rig).
const TAIL: Array = [
	[0.0, 0.17, 0.11, 0.19], [0.22, 0.11, 0.08, 0.17], [0.44, 0.065, 0.055, 0.145], [0.66, 0.022, 0.03, 0.12],
]
## Head rings, z relative to the head pivot (0, 0.19, -0.6).
const HEAD: Array = [
	[0.0, 0.12, 0.09, 0.0], [-0.12, 0.14, 0.1, 0.01], [-0.3, 0.09, 0.055, -0.01],
	[-0.5, 0.07, 0.045, -0.02], [-0.62, 0.075, 0.05, -0.015],
]
## Lower jaw rings, z relative to the jaw pivot (head local (0, -0.05, -0.05)).
const JAW: Array = [
	[0.0, 0.1, 0.03, -0.015], [-0.2, 0.08, 0.026, -0.015], [-0.4, 0.062, 0.022, -0.015], [-0.52, 0.056, 0.02, -0.015],
]

static var _skin: StandardMaterial3D = null
static var _eye: StandardMaterial3D = null
static var _cache: Dictionary = {}


static func skin_material() -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.roughness = 0.8
		_skin.resource_name = "caiman_skin"
	return _skin


static func eye_material() -> StandardMaterial3D:
	if _eye == null:
		_eye = StandardMaterial3D.new()
		_eye.albedo_color = EYE
		_eye.emission_enabled = true
		_eye.emission = Color(1.0, 0.62, 0.05)
		_eye.emission_energy_multiplier = 0.9
		_eye.roughness = 0.4
		_eye.resource_name = "caiman_eye"
	return _eye


## part: &"torso" | &"tail" | &"head" | &"jaw" | &"eyes" | &"ripple".
static func part_mesh(part: StringName) -> ArrayMesh:
	if not _cache.has(part):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		match part:
			&"torso": _build_torso(st)
			&"tail": _build_tail(st)
			&"head": _build_head(st)
			&"jaw": _build_jaw(st)
			&"eyes": _build_eyes(st)
			_: _build_ripple(st)
		st.generate_normals()
		var m: ArrayMesh = st.commit()
		m.resource_name = "caiman_" + String(part)
		_cache[part] = m
	return _cache[part]


static func triangle_count() -> int:
	var total: int = 0
	for part: StringName in [&"torso", &"tail", &"head", &"jaw", &"eyes", &"ripple"]:
		total += part_mesh(part).get_faces().size() / 3
	return total


# ---- parts ----------------------------------------------------------------------------------------------------------

static func _build_torso(st: SurfaceTool) -> void:
	_loft(st, _rings(TORSO), RING_SIDES, BACK, BELLY)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.3, 0.3]:
			_leg(st, sx, z)
	_scutes(st, TORSO, 0.0, -0.45, 0.48, 9, 0.055)


static func _leg(st: SurfaceTool, sx: float, z: float) -> void:
	var rz: Vector3 = Vector3(0.0, 0.0, 1.0)
	var rx: Vector3 = Vector3(1.0, 0.0, 0.0)
	var rings: Array = [
		[Vector3(sx * 0.19, 0.17, z), 0.065, 0.055, rz, rx],
		[Vector3(sx * 0.27, 0.075, z - 0.01), 0.055, 0.045, rz, rx],
		[Vector3(sx * 0.3, 0.018, z - 0.05), 0.075, 0.04, rz, rx],
	]
	_loft(st, rings, LEG_SIDES, FLANK, FLANK.darkened(0.15))


static func _build_tail(st: SurfaceTool) -> void:
	_loft(st, _rings(TAIL), RING_SIDES, BACK, BELLY)
	_scutes(st, TAIL, 0.0, 0.05, 0.55, 5, 0.045)


static func _build_head(st: SurfaceTool) -> void:
	_loft(st, _rings(HEAD), RING_SIDES, BACK, BELLY)
	for sx: float in [-1.0, 1.0]:
		for i: int in 6:
			var z: float = -0.2 - float(i) * 0.07
			var r: Array = _interp(HEAD, z)
			var base: Vector3 = Vector3(sx * r[1] * 0.92, r[3] - r[2] * 0.82, z)
			_pyr(st, base, base + Vector3(0.0, -0.05, 0.0), 0.012, 0.012, TOOTH)
	for sx: float in [-1.0, 1.0]:
		_pyr(st, Vector3(sx * 0.065, 0.085, -0.1), Vector3(sx * 0.065, 0.125, -0.1), 0.04, 0.045, SCUTE)


static func _build_jaw(st: SurfaceTool) -> void:
	_loft(st, _rings(JAW), 6, MOUTH, BELLY)
	for sx: float in [-1.0, 1.0]:
		for i: int in 5:
			var z: float = -0.14 - float(i) * 0.08
			var r: Array = _interp(JAW, z)
			var base: Vector3 = Vector3(sx * r[1] * 0.85, r[3] + r[2] * 0.8, z)
			_pyr(st, base, base + Vector3(0.0, 0.05, 0.0), 0.012, 0.012, TOOTH)


static func _build_eyes(st: SurfaceTool) -> void:
	for sx: float in [-1.0, 1.0]:
		_octa(st, Vector3(sx * 0.07, 0.112, -0.1), Vector3(0.026, 0.026, 0.034), EYE)


## Flat foam rings around the eyes (pivot = the eyes) and a V wake behind them. Opaque, thin, just over the water line.
static func _build_ripple(st: SurfaceTool) -> void:
	var sides: int = 12
	var down: Vector3 = Vector3(0.0, -1.0, 0.0)
	for ring: int in 2:
		var r0: float = 0.2 + float(ring) * 0.13
		var r1: float = r0 + 0.035
		for k: int in sides:
			var a0: float = TAU * float(k) / float(sides)
			var a1: float = TAU * float(k + 1) / float(sides)
			var p0: Vector3 = Vector3(sin(a0) * r0, 0.0, cos(a0) * r0 * 1.15)
			var p1: Vector3 = Vector3(sin(a1) * r0, 0.0, cos(a1) * r0 * 1.15)
			var p2: Vector3 = Vector3(sin(a1) * r1, 0.0, cos(a1) * r1 * 1.15)
			var p3: Vector3 = Vector3(sin(a0) * r1, 0.0, cos(a0) * r1 * 1.15)
			_tri(st, p0, p1, p2, FOAM, down)
			_tri(st, p0, p2, p3, FOAM, down)
	for sx: float in [-1.0, 1.0]:
		var a: Vector3 = Vector3(sx * 0.2, 0.0, 0.2)
		var b: Vector3 = Vector3(sx * 0.55, 0.0, 1.5)
		var w: Vector3 = Vector3(0.045, 0.0, 0.0)
		_tri(st, a - w, a + w, b + w, FOAM, down)
		_tri(st, a - w, b + w, b - w, FOAM, down)


# ---- helpers --------------------------------------------------------------------------------------------------------

static func _rings(table: Array) -> Array:
	var out: Array = []
	for row: Array in table:
		out.append([Vector3(0.0, row[3], row[0]), row[1], row[2], Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)])
	return out


## Linear interpolation of a ring table at z.
static func _interp(table: Array, z: float) -> Array:
	for i: int in table.size() - 1:
		var a: Array = table[i]
		var b: Array = table[i + 1]
		if z >= minf(a[0], b[0]) and z <= maxf(a[0], b[0]):
			var t: float = (z - a[0]) / (b[0] - a[0])
			return [z, lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t)]
	return table[table.size() - 1]


static func _scutes(st: SurfaceTool, table: Array, z_offset: float, z0: float, z1: float, count: int, size: float) -> void:
	for i: int in count:
		var z: float = lerpf(z0, z1, float(i) / float(count - 1))
		var r: Array = _interp(table, z - z_offset)
		var top: float = r[3] + r[2] * 0.92
		var s: float = size * (1.0 - 0.35 * float(i) / float(count))
		_pyr(st, Vector3(0.0, top - 0.01, z), Vector3(0.0, top + s * 0.9, z + s * 0.4), s * 0.55, s * 0.5, SCUTE)


static func _point(ring: Array, k: int, n: int, col_top: Color, col_bot: Color) -> Array:
	var a: float = (float(k % n) + 0.5) * TAU / float(n)
	var pos: Vector3 = (ring[0] as Vector3) + (ring[3] as Vector3) * (float(ring[1]) * cos(a)) + (ring[4] as Vector3) * (float(ring[2]) * sin(a))
	return [pos, col_bot.lerp(col_top, 0.5 + 0.5 * sin(a))]


static func _loft(st: SurfaceTool, rings: Array, n: int, col_top: Color, col_bot: Color) -> void:
	for i: int in rings.size() - 1:
		var mid: Vector3 = ((rings[i][0] as Vector3) + (rings[i + 1][0] as Vector3)) * 0.5
		for k: int in n:
			var a: Array = _point(rings[i], k, n, col_top, col_bot)
			var b: Array = _point(rings[i], k + 1, n, col_top, col_bot)
			var c: Array = _point(rings[i + 1], k + 1, n, col_top, col_bot)
			var d: Array = _point(rings[i + 1], k, n, col_top, col_bot)
			_tri_c(st, a, b, c, mid)
			_tri_c(st, a, c, d, mid)
	_cap(st, rings[0], rings[1][0], n, col_top, col_bot)
	_cap(st, rings[rings.size() - 1], rings[rings.size() - 2][0], n, col_top, col_bot)


static func _cap(st: SurfaceTool, ring: Array, inside: Vector3, n: int, col_top: Color, col_bot: Color) -> void:
	var p0: Array = _point(ring, 0, n, col_top, col_bot)
	for k: int in range(1, n - 1):
		_tri_c(st, p0, _point(ring, k, n, col_top, col_bot), _point(ring, k + 1, n, col_top, col_bot), inside)


## Triangle of [pos, colour] vertices, wound so the face looks away from `inside`.
static func _tri_c(st: SurfaceTool, a: Array, b: Array, c: Array, inside: Vector3) -> void:
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pc: Vector3 = c[0]
	var nrm: Vector3 = (pc - pa).cross(pb - pa)
	if nrm.dot(pa - inside) < 0.0:
		var t: Array = b
		b = c
		c = t
	for v: Array in [a, b, c]:
		st.set_color(v[1])
		st.add_vertex(v[0])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, inside_dir: Vector3) -> void:
	_tri_c(st, [a, col], [b, col], [c, col], a + inside_dir)


## Open three-sided pyramid (no base): base triangle in the XZ plane around `base`, apex above or below it.
static func _pyr(st: SurfaceTool, base: Vector3, apex: Vector3, sx: float, sz: float, col: Color) -> void:
	var p0: Vector3 = base + Vector3(-sx, 0.0, sz)
	var p1: Vector3 = base + Vector3(sx, 0.0, sz)
	var p2: Vector3 = base + Vector3(0.0, 0.0, -sz)
	var inside: Vector3 = base - (apex - base)
	_tri_c(st, [apex, col], [p0, col], [p1, col], inside)
	_tri_c(st, [apex, col], [p1, col], [p2, col], inside)
	_tri_c(st, [apex, col], [p2, col], [p0, col], inside)


static func _octa(st: SurfaceTool, c: Vector3, r: Vector3, col: Color) -> void:
	var px: Vector3 = c + Vector3(r.x, 0.0, 0.0)
	var nx: Vector3 = c - Vector3(r.x, 0.0, 0.0)
	var py: Vector3 = c + Vector3(0.0, r.y, 0.0)
	var ny: Vector3 = c - Vector3(0.0, r.y, 0.0)
	var pz: Vector3 = c + Vector3(0.0, 0.0, r.z)
	var nz: Vector3 = c - Vector3(0.0, 0.0, r.z)
	for top: Vector3 in [py, ny]:
		for pair: Array in [[px, pz], [pz, nx], [nx, nz], [nz, px]]:
			_tri_c(st, [top, col], [pair[0], col], [pair[1], col], c)
