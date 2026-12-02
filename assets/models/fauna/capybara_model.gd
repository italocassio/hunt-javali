extends RefCounted
## Procedural meshes of the Pantanal capybara (capybara_visual.gd). ~1.1 m long, ~0.55 m at the withers: the hit boxes of
## CritterVisualBase.HIT_ZONES[&"capybara"]. Rest pose coordinates (head level, forward -Z, origin between the feet).
## Parts: body (barrel), head (square head, eyes, nose), leg (one mesh shared by the four legs, hip at its origin).

const Geo := preload("res://assets/models/fauna/critter_geo.gd")

const FUR: Color = Color(0.53, 0.385, 0.2)
const FUR_BELLY: Color = Color(0.68, 0.54, 0.34)
const FUR_HEAD: Color = Color(0.46, 0.33, 0.17)
const NOSE: Color = Color(0.17, 0.11, 0.08)
const EAR: Color = Color(0.36, 0.25, 0.13)
const EYE: Color = Color(0.06, 0.04, 0.03)

## The head turns about this point (neck base).
const NECK_PIVOT: Vector3 = Vector3(0.0, 0.40, -0.30)
const LEG_HIPS: Array[Vector3] = [
	Vector3(-0.115, 0.2, -0.2), Vector3(0.115, 0.2, -0.2),
	Vector3(-0.115, 0.2, 0.32), Vector3(0.115, 0.2, 0.32),
]

static var _cache: Dictionary = {}


static func part_mesh(part: StringName) -> ArrayMesh:
	if not _cache.has(part):
		var st: SurfaceTool = Geo.begin()
		match part:
			&"body": _build_body(st)
			&"head": _build_head(st)
			_: _build_leg(st)
		_cache[part] = Geo.commit(st, "capybara_" + String(part))
	return _cache[part]


static func triangle_count() -> int:
	var total: int = 0
	for part: StringName in [&"body", &"head", &"leg"]:
		total += Geo.triangles(part_mesh(part))
	return total + 3 * Geo.triangles(part_mesh(&"leg"))


static func _build_body(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_z(Vector3(0.0, 0.32, 0.46), 0.07, 0.09),
		Geo.ring_z(Vector3(0.0, 0.33, 0.40), 0.14, 0.15),
		Geo.ring_z(Vector3(0.0, 0.34, 0.22), 0.18, 0.2),
		Geo.ring_z(Vector3(0.0, 0.35, 0.0), 0.18, 0.21),
		Geo.ring_z(Vector3(0.0, 0.35, -0.18), 0.175, 0.2),
		Geo.ring_z(Vector3(0.0, 0.37, -0.3), 0.13, 0.17),
	]
	Geo.loft(st, rings, 8, FUR, FUR_BELLY)


static func _build_head(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_z(Vector3(0.0, 0.44, -0.27), 0.105, 0.12),
		Geo.ring_z(Vector3(0.0, 0.45, -0.38), 0.115, 0.125),
		Geo.ring_z(Vector3(0.0, 0.44, -0.52), 0.115, 0.115),
		Geo.ring_z(Vector3(0.0, 0.42, -0.64), 0.1, 0.1, NOSE.lerp(FUR_HEAD, 0.35)),
		Geo.ring_z(Vector3(0.0, 0.415, -0.665), 0.085, 0.085, NOSE),
	]
	Geo.loft(st, rings, 8, FUR_HEAD, FUR_BELLY.darkened(0.15))
	for sx: float in [-1.0, 1.0]:
		Geo.octa(st, Vector3(sx * 0.108, 0.5, -0.47), Vector3(0.016, 0.02, 0.02), EYE)
		Geo.cone(st, Vector3(sx * 0.07, 0.545, -0.35), Vector3(sx * 0.085, 0.6, -0.37), 0.032, EAR)


## One leg, hip at the origin, hanging down 0.2 m to the ground.
static func _build_leg(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_y(Vector3(0.0, 0.0, 0.0), 0.065, 0.075, FUR),
		Geo.ring_y(Vector3(0.0, -0.1, 0.0), 0.048, 0.055, FUR_HEAD),
		Geo.ring_y(Vector3(0.0, -0.185, -0.01), 0.045, 0.06, NOSE),
		Geo.ring_y(Vector3(0.0, -0.2, -0.02), 0.04, 0.07, NOSE),
	]
	Geo.loft(st, rings, 6, FUR, FUR)
