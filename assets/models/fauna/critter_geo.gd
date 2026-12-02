extends RefCounted
## Shared low-poly helpers and the ONE material of the three protected critters (capybara, jabiru, marsh deer).
## Flat-shaded, vertex colours. Every triangle is wound away from a point inside its solid, so winding never needs tuning.
## A ring is [centre, half extent along `right`, half extent along `up`, right, up] with an optional 6th entry: a Color
## that paints the whole ring (otherwise the ring is shaded col_top -> col_bot by its angle).

static var _material: StandardMaterial3D = null


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.9
		_material.resource_name = "critter_fur"
	return _material


static func begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st


static func commit(st: SurfaceTool, mesh_name: String) -> ArrayMesh:
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	m.resource_name = mesh_name
	return m


static func triangles(mesh: ArrayMesh) -> int:
	return mesh.get_faces().size() / 3


## Ring with axes along X (right) and Y (up): for tubes running along Z.
static func ring_z(c: Vector3, hw: float, hh: float, col: Variant = null) -> Array:
	var r: Array = [c, hw, hh, Vector3.RIGHT, Vector3.UP]
	if col != null:
		r.append(col)
	return r


## Ring with axes along X and Z: for tubes running along Y (legs, necks).
static func ring_y(c: Vector3, hw: float, hd: float, col: Variant = null) -> Array:
	var r: Array = [c, hw, hd, Vector3.RIGHT, Vector3.BACK]
	if col != null:
		r.append(col)
	return r


static func _point(ring: Array, k: int, n: int, col_top: Color, col_bot: Color) -> Array:
	var a: float = (float(k % n) + 0.5) * TAU / float(n)
	var pos: Vector3 = (ring[0] as Vector3) + (ring[3] as Vector3) * (float(ring[1]) * cos(a)) + (ring[4] as Vector3) * (float(ring[2]) * sin(a))
	var col: Color
	if ring.size() > 5:
		col = ring[5]
	else:
		col = col_bot.lerp(col_top, 0.5 + 0.5 * sin(a))
	return [pos, col]


static func loft(st: SurfaceTool, rings: Array, n: int, col_top: Color, col_bot: Color) -> void:
	for i: int in rings.size() - 1:
		var mid: Vector3 = ((rings[i][0] as Vector3) + (rings[i + 1][0] as Vector3)) * 0.5
		for k: int in n:
			var a: Array = _point(rings[i], k, n, col_top, col_bot)
			var b: Array = _point(rings[i], k + 1, n, col_top, col_bot)
			var c: Array = _point(rings[i + 1], k + 1, n, col_top, col_bot)
			var d: Array = _point(rings[i + 1], k, n, col_top, col_bot)
			tri_c(st, a, b, c, mid)
			tri_c(st, a, c, d, mid)
	_cap(st, rings[0], rings[1][0], n, col_top, col_bot)
	_cap(st, rings[rings.size() - 1], rings[rings.size() - 2][0], n, col_top, col_bot)


static func _cap(st: SurfaceTool, ring: Array, inside: Vector3, n: int, col_top: Color, col_bot: Color) -> void:
	var p0: Array = _point(ring, 0, n, col_top, col_bot)
	for k: int in range(1, n - 1):
		tri_c(st, p0, _point(ring, k, n, col_top, col_bot), _point(ring, k + 1, n, col_top, col_bot), inside)


static func tri_c(st: SurfaceTool, a: Array, b: Array, c: Array, inside: Vector3) -> void:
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


## Straight tapered tube from a to b (n sides, capped).
static func limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, n: int = 4) -> void:
	var d: Vector3 = (b - a).normalized()
	var ref: Vector3 = Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var r: Vector3 = d.cross(ref).normalized()
	var u: Vector3 = d.cross(r).normalized()
	loft(st, [[a, ra, ra, r, u, col], [b, rb, rb, r, u, col]], n, col, col)


## Cone with a 4-sided base around `base`, open at the base (it sits inside another solid).
static func cone(st: SurfaceTool, base: Vector3, apex: Vector3, r: float, col: Color, base_col: Color = Color.TRANSPARENT) -> void:
	var d: Vector3 = (apex - base).normalized()
	var ref: Vector3 = Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var rv: Vector3 = d.cross(ref).normalized()
	var uv: Vector3 = d.cross(rv).normalized()
	var bc: Color = col if base_col == Color.TRANSPARENT else base_col
	var inside: Vector3 = base - (apex - base)
	var ps: Array = [base + rv * r, base + uv * r, base - rv * r, base - uv * r]
	for i: int in 4:
		tri_c(st, [apex, col], [ps[i], bc], [ps[(i + 1) % 4], bc], inside)


static func octa(st: SurfaceTool, c: Vector3, r: Vector3, col: Color) -> void:
	var px: Vector3 = c + Vector3(r.x, 0.0, 0.0)
	var nx: Vector3 = c - Vector3(r.x, 0.0, 0.0)
	var py: Vector3 = c + Vector3(0.0, r.y, 0.0)
	var ny: Vector3 = c - Vector3(0.0, r.y, 0.0)
	var pz: Vector3 = c + Vector3(0.0, 0.0, r.z)
	var nz: Vector3 = c - Vector3(0.0, 0.0, r.z)
	for top: Vector3 in [py, ny]:
		for pair: Array in [[px, pz], [pz, nx], [nx, nz], [nz, px]]:
			tri_c(st, [top, col], [pair[0], col], [pair[1], col], c)
