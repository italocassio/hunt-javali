extends RefCounted
## Procedural meshes of the marsh deer (cervo-do-pantanal): ~1.2 m at the withers, ~2 m long, rufous coat, black legs below
## the knee, dark muzzle, double-forked antlers. Hit boxes of CritterVisualBase.HIT_ZONES[&"marsh_deer"].
## Parts: body (trunk), neck (neck, head, ears, antlers: turns about NECK_PIVOT), tail (pivot TAIL_PIVOT), leg (shared by the
## four legs, hip at its origin).

const Geo := preload("res://assets/models/fauna/critter_geo.gd")

const COAT: Color = Color(0.64, 0.31, 0.13)
const COAT_DARK: Color = Color(0.47, 0.21, 0.09)
const BELLY: Color = Color(0.85, 0.68, 0.5)
const BLACK: Color = Color(0.07, 0.06, 0.055)
const MUZZLE: Color = Color(0.12, 0.09, 0.08)
const BONE: Color = Color(0.8, 0.72, 0.56)
const EAR_IN: Color = Color(0.9, 0.78, 0.65)
const EYE: Color = Color(0.05, 0.035, 0.03)

const NECK_PIVOT: Vector3 = Vector3(0.0, 1.08, -0.46)
const TAIL_PIVOT: Vector3 = Vector3(0.0, 1.06, 0.58)
const LEG_HIPS: Array[Vector3] = [
	Vector3(-0.13, 0.78, -0.42), Vector3(0.13, 0.78, -0.42),
	Vector3(-0.13, 0.78, 0.44), Vector3(0.13, 0.78, 0.44),
]

static var _cache: Dictionary = {}


static func part_mesh(part: StringName) -> ArrayMesh:
	if not _cache.has(part):
		var st: SurfaceTool = Geo.begin()
		match part:
			&"body": _build_body(st)
			&"neck": _build_neck(st)
			&"tail": _build_tail(st)
			_: _build_leg(st)
		_cache[part] = Geo.commit(st, "marsh_deer_" + String(part))
	return _cache[part]


static func triangle_count() -> int:
	var total: int = 0
	for part: StringName in [&"body", &"neck", &"tail"]:
		total += Geo.triangles(part_mesh(part))
	return total + 4 * Geo.triangles(part_mesh(&"leg"))


static func _build_body(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_z(Vector3(0.0, 0.98, 0.6), 0.12, 0.17),
		Geo.ring_z(Vector3(0.0, 0.97, 0.45), 0.18, 0.24),
		Geo.ring_z(Vector3(0.0, 0.95, 0.15), 0.2, 0.26),
		Geo.ring_z(Vector3(0.0, 0.95, -0.15), 0.2, 0.27),
		Geo.ring_z(Vector3(0.0, 0.97, -0.38), 0.18, 0.25),
		Geo.ring_z(Vector3(0.0, 1.0, -0.55), 0.12, 0.2),
	]
	Geo.loft(st, rings, 8, COAT, BELLY)


static func _build_neck(st: SurfaceTool) -> void:
	# neck rising forward from the shoulder; the ring plane is tilted with the neck axis
	var up: Vector3 = Vector3(0.0, 0.69, 0.72)
	var neck: Array = [
		[Vector3(0.0, 1.1, -0.42), 0.14, 0.15, Vector3.RIGHT, up, COAT_DARK],
		[Vector3(0.0, 1.2, -0.52), 0.1, 0.11, Vector3.RIGHT, up, COAT],
		[Vector3(0.0, 1.3, -0.62), 0.075, 0.085, Vector3.RIGHT, up, COAT],
	]
	Geo.loft(st, neck, 7, COAT, COAT_DARK)
	# head: long wedge, dark muzzle
	var head: Array = [
		Geo.ring_z(Vector3(0.0, 1.36, -0.58), 0.08, 0.1),
		Geo.ring_z(Vector3(0.0, 1.35, -0.67), 0.09, 0.115),
		Geo.ring_z(Vector3(0.0, 1.31, -0.78), 0.07, 0.09),
		Geo.ring_z(Vector3(0.0, 1.27, -0.87), 0.05, 0.065, MUZZLE.lerp(COAT, 0.3)),
		Geo.ring_z(Vector3(0.0, 1.255, -0.93), 0.04, 0.05, MUZZLE),
	]
	Geo.loft(st, head, 7, COAT, COAT_DARK)
	for sx: float in [-1.0, 1.0]:
		Geo.octa(st, Vector3(sx * 0.085, 1.37, -0.7), Vector3(0.015, 0.02, 0.02), EYE)
		# big ears, cream inside
		Geo.cone(st, Vector3(sx * 0.08, 1.4, -0.6), Vector3(sx * 0.2, 1.48, -0.58), 0.05, COAT, EAR_IN)
		_antler(st, sx)


## Double fork: a main beam rising back and out, forking in two, each fork forking again.
static func _antler(st: SurfaceTool, sx: float) -> void:
	var base: Vector3 = Vector3(sx * 0.045, 1.44, -0.64)
	var k1: Vector3 = Vector3(sx * 0.1, 1.64, -0.66)
	var k2: Vector3 = Vector3(sx * 0.15, 1.8, -0.74)
	Geo.limb(st, base, k1, 0.031, 0.024, BONE)
	Geo.limb(st, k1, k2, 0.024, 0.017, BONE)
	# front fork (brow) and the top fork
	var f1: Vector3 = Vector3(sx * 0.12, 1.74, -0.84)
	Geo.limb(st, k1, f1, 0.020, 0.010, BONE)
	var f2: Vector3 = Vector3(sx * 0.23, 1.98, -0.78)
	Geo.limb(st, k2, f2, 0.017, 0.009, BONE)
	var f3: Vector3 = Vector3(sx * 0.1, 1.96, -0.86)
	Geo.limb(st, k2, f3, 0.017, 0.009, BONE)
	# second order of the forks
	Geo.limb(st, (k2 + f2) * 0.5, (k2 + f2) * 0.5 + Vector3(sx * 0.07, 0.06, -0.08), 0.010, 0.005, BONE)
	Geo.limb(st, (k1 + f1) * 0.5, (k1 + f1) * 0.5 + Vector3(sx * 0.0, 0.1, -0.02), 0.010, 0.005, BONE)


## Short tail hanging from TAIL_PIVOT; pale underside shown when it is raised.
static func _build_tail(st: SurfaceTool) -> void:
	Geo.cone(st, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.2, 0.08), 0.085, COAT_DARK, BELLY)


## One leg, hip at the origin, hanging down 0.78 m: rufous to the knee, black below ("meia preta").
static func _build_leg(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_y(Vector3(0.0, 0.0, 0.0), 0.075, 0.095, COAT),
		Geo.ring_y(Vector3(0.0, -0.2, 0.0), 0.055, 0.06, COAT),
		Geo.ring_y(Vector3(0.0, -0.4, 0.0), 0.04, 0.045, COAT_DARK),
		Geo.ring_y(Vector3(0.0, -0.43, 0.0), 0.04, 0.045, BLACK),
		Geo.ring_y(Vector3(0.0, -0.7, 0.0), 0.025, 0.03, BLACK),
		Geo.ring_y(Vector3(0.0, -0.76, -0.01), 0.032, 0.045, BLACK),
		Geo.ring_y(Vector3(0.0, -0.78, -0.02), 0.025, 0.05, BLACK),
	]
	Geo.loft(st, rings, 6, COAT, COAT)
