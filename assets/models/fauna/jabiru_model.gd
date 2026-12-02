extends RefCounted
## Procedural meshes of the jabiru (tuiuiu), 1.25 m: white body, bare black head and neck, the vivid red collar at the base
## of the neck, a very long thick black bill curving slightly up, long dark legs. Hit boxes of CritterVisualBase.HIT_ZONES[&"jabiru"].
## Parts: body (white body + tail), neck (neck, red collar, head, bill, eyes: turns about NECK_PIVOT), wing_r / wing_l (pivot at the
## shoulder, built pointing sideways), leg (shared by both legs, hip at its origin).

const Geo := preload("res://assets/models/fauna/critter_geo.gd")

const WHITE: Color = Color(0.95, 0.94, 0.9)
const SHADE: Color = Color(0.72, 0.72, 0.72)
const BLACK: Color = Color(0.07, 0.065, 0.07)
const SKIN: Color = Color(0.2, 0.17, 0.17)
const RED: Color = Color(0.93, 0.05, 0.04)
const RED_DARK: Color = Color(0.62, 0.02, 0.03)
const EYE: Color = Color(0.9, 0.78, 0.35)
const LEG: Color = Color(0.13, 0.12, 0.12)

const NECK_PIVOT: Vector3 = Vector3(0.0, 0.93, -0.13)
const SHOULDERS: Array[Vector3] = [Vector3(-0.145, 0.93, -0.05), Vector3(0.145, 0.93, -0.05)]   # left, right
const HIPS: Array[Vector3] = [Vector3(-0.06, 0.7, 0.04), Vector3(0.06, 0.7, 0.04)]
const WING_SPAN_M: float = 0.95

static var _cache: Dictionary = {}


static func part_mesh(part: StringName) -> ArrayMesh:
	if not _cache.has(part):
		var st: SurfaceTool = Geo.begin()
		match part:
			&"body": _build_body(st)
			&"neck": _build_neck(st)
			&"wing_r": _build_wing(st, 1.0)
			&"wing_l": _build_wing(st, -1.0)
			_: _build_leg(st)
		_cache[part] = Geo.commit(st, "jabiru_" + String(part))
	return _cache[part]


static func triangle_count() -> int:
	var total: int = 0
	for part: StringName in [&"body", &"neck", &"wing_r", &"wing_l"]:
		total += Geo.triangles(part_mesh(part))
	return total + 2 * Geo.triangles(part_mesh(&"leg"))


static func _build_body(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_z(Vector3(0.0, 0.79, 0.4), 0.02, 0.03),
		Geo.ring_z(Vector3(0.0, 0.8, 0.32), 0.06, 0.05),
		Geo.ring_z(Vector3(0.0, 0.83, 0.17), 0.11, 0.13),
		Geo.ring_z(Vector3(0.0, 0.85, 0.0), 0.14, 0.17),
		Geo.ring_z(Vector3(0.0, 0.89, -0.12), 0.12, 0.16),
		Geo.ring_z(Vector3(0.0, 0.93, -0.21), 0.07, 0.1),
	]
	Geo.loft(st, rings, 8, WHITE, SHADE)


static func _build_neck(st: SurfaceTool) -> void:
	# bare black neck, slightly S-curved, then the head and the bill
	var neck: Array = [
		Geo.ring_y(Vector3(0.0, 1.0, -0.15), 0.045, 0.045, SKIN),
		Geo.ring_y(Vector3(0.0, 1.1, -0.17), 0.036, 0.036, BLACK),
		Geo.ring_y(Vector3(0.0, 1.18, -0.13), 0.034, 0.034, BLACK),
		Geo.ring_y(Vector3(0.0, 1.235, -0.07), 0.04, 0.04, BLACK),
	]
	Geo.loft(st, neck, 6, BLACK, BLACK)
	# red collar: a fat flared band at the base of the neck, the first thing seen from far away
	var collar: Array = [
		Geo.ring_y(Vector3(0.0, 0.88, -0.165), 0.1, 0.1, RED_DARK),
		Geo.ring_y(Vector3(0.0, 0.94, -0.17), 0.125, 0.12, RED),
		Geo.ring_y(Vector3(0.0, 1.03, -0.175), 0.1, 0.095, RED),
		Geo.ring_y(Vector3(0.0, 1.1, -0.175), 0.055, 0.055, RED),
	]
	Geo.loft(st, collar, 8, RED, RED_DARK)
	# head + bill (along -z, slightly up-curved)
	var head: Array = [
		Geo.ring_z(Vector3(0.0, 1.24, 0.04), 0.03, 0.035, BLACK),
		Geo.ring_z(Vector3(0.0, 1.245, -0.01), 0.048, 0.055, BLACK),
		Geo.ring_z(Vector3(0.0, 1.24, -0.07), 0.05, 0.055, BLACK),
		Geo.ring_z(Vector3(0.0, 1.235, -0.14), 0.045, 0.05, BLACK),
		Geo.ring_z(Vector3(0.0, 1.235, -0.22), 0.03, 0.036, BLACK),
		Geo.ring_z(Vector3(0.0, 1.25, -0.29), 0.022, 0.026, BLACK),
		Geo.ring_z(Vector3(0.0, 1.275, -0.345), 0.008, 0.01, BLACK),
	]
	Geo.loft(st, head, 6, BLACK, BLACK)
	for sx: float in [-1.0, 1.0]:
		Geo.octa(st, Vector3(sx * 0.047, 1.26, -0.045), Vector3(0.012, 0.014, 0.014), EYE)


## Right wing for sign = 1, left for -1: a flat panel pointing sideways from the shoulder; white, black flight feathers.
static func _build_wing(st: SurfaceTool, sign_x: float) -> void:
	var rings: Array = []
	var xs: Array = [0.0, 0.2 * WING_SPAN_M, 0.45 * WING_SPAN_M, 0.72 * WING_SPAN_M, WING_SPAN_M]
	var chord: Array = [0.12, 0.18, 0.17, 0.13, 0.05]
	var cols: Array = [WHITE, WHITE, WHITE, WHITE.lerp(BLACK, 0.5), BLACK]
	for i: int in xs.size():
		rings.append([Vector3(sign_x * float(xs[i]), 0.0, 0.05 + 0.02 * float(i)), float(chord[i]), 0.014,
			Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), cols[i]])
	Geo.loft(st, rings, 6, WHITE, WHITE)


## One leg, hip at the origin, hanging down 0.7 m: long and dark, with the foot pointing forward.
static func _build_leg(st: SurfaceTool) -> void:
	var rings: Array = [
		Geo.ring_y(Vector3(0.0, 0.0, 0.0), 0.04, 0.04, SHADE),
		Geo.ring_y(Vector3(0.0, -0.08, 0.0), 0.03, 0.03, LEG),
		Geo.ring_y(Vector3(0.0, -0.36, 0.0), 0.016, 0.016, LEG),
		Geo.ring_y(Vector3(0.0, -0.66, 0.0), 0.014, 0.014, LEG),
		Geo.ring_y(Vector3(0.0, -0.7, -0.03), 0.02, 0.05, LEG),
	]
	Geo.loft(st, rings, 5, LEG, LEG)
	for ang: float in [-0.4, 0.0, 0.4]:
		Geo.cone(st, Vector3(0.0, -0.695, -0.04), Vector3(sin(ang) * 0.1, -0.7, -0.14), 0.012, LEG)
