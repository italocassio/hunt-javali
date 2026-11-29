class_name WaterBody
extends Marker3D
## A pond or a corixo (docs/plano_pantanal.md section 4.1). The terrain is dug by depth_m inside the region;
## boars and dogs treat its deep core as an obstacle (they never swim).
##
## `points` empty: the pond of always, the circle of radius_m around the marker.
## `points` not empty: a capsule, the region "distance to the polyline <= radius_m" (the corixo).
##
## MapRoot samples the natural terrain on the axis before digging (set_rim_levels), so the surface of a long
## channel follows the land instead of being one plane across the whole map. The water surface of the body is
## MapRoot.WATER_SURFACE_BELOW_RIM_M below the rim.

@export var radius_m: float = 15.0
@export var depth_m: float = 1.5
## Axis polyline in local XZ metres. Empty = circle. Only the translation of the marker is applied (no
## rotation, no scale), so these are map coordinates whenever the Water holder sits at the origin.
@export var points: PackedVector2Array = PackedVector2Array()

var _rim: PackedFloat32Array = PackedFloat32Array()
var _rim_step: float = 0.0                                # metres between rim samples (0 = a single level)
var _cum: PackedFloat32Array = PackedFloat32Array()       # axis length up to each vertex


## Nearest point of a polyline to p, in XZ: x = distance in metres, y = index of the segment,
## z = position along that segment (0..1). Fewer than two points: distance to the first, or INF.
static func project_path(path: PackedVector2Array, p: Vector2) -> Vector3:
	if path.is_empty():
		return Vector3(INF, 0.0, 0.0)
	if path.size() == 1:
		return Vector3(p.distance_to(path[0]), 0.0, 0.0)
	var best_d: float = INF
	var best_i: float = 0.0
	var best_t: float = 0.0
	for i: int in path.size() - 1:
		var ax: float = path[i].x
		var az: float = path[i].y
		var bx: float = path[i + 1].x - ax
		var bz: float = path[i + 1].y - az
		var t: float = clampf(((p.x - ax) * bx + (p.y - az) * bz) / maxf(bx * bx + bz * bz, 0.0001), 0.0, 1.0)
		var dx: float = p.x - (ax + bx * t)
		var dz: float = p.y - (az + bz * t)
		var d: float = sqrt(dx * dx + dz * dz)
		if d < best_d:
			best_d = d
			best_i = float(i)
			best_t = t
	return Vector3(best_d, best_i, best_t)


## Distance in metres from p to the polyline (XZ). Used by the terrain mask, which has the paths but not the nodes.
static func path_distance(path: PackedVector2Array, p: Vector2) -> float:
	return project_path(path, p).x


## true when `points` describes a channel (a corixo): two vertices or more.
func is_channel() -> bool:
	return points.size() >= 2


## Marker position in XZ (global while in the tree).
func center_xz() -> Vector2:
	var p: Vector3 = global_position if is_inside_tree() else position
	return Vector2(p.x, p.z)


## Axis vertices: 1 for a pond, points.size() for a corixo.
func axis_count() -> int:
	return points.size() if is_channel() else 1


## Axis vertex i in global XZ.
func axis_point(i: int) -> Vector2:
	if not is_channel():
		return center_xz()
	return center_xz() + points[clampi(i, 0, points.size() - 1)]


## x = distance in metres from (x, z) to the axis (the water region is distance <= radius_m);
## y = rim level of the axis at that nearest point (0 before MapRoot fills the profile).
## No allocation: callers run it over the whole terrain grid and every frame.
func sample_xz(x: float, z: float) -> Vector2:
	var c: Vector2 = center_xz()
	if not is_channel():
		return Vector2(Vector2(x - c.x, z - c.y).length(), _rim_level(0, 0.0))
	var pr: Vector3 = project_path(points, Vector2(x - c.x, z - c.y))
	return Vector2(pr.x, _rim_level(int(pr.y), pr.z))


func distance_xz(x: float, z: float) -> float:
	return sample_xz(x, z).x


func is_inside_xz(x: float, z: float) -> bool:
	return distance_xz(x, z) <= radius_m


## XZ bounds of the water region, grown by margin.
func get_bounds_xz(margin: float = 0.0) -> Rect2:
	var reach: float = radius_m + margin
	if not is_channel():
		var c: Vector2 = center_xz()
		return Rect2(c - Vector2(reach, reach), Vector2(reach, reach) * 2.0)
	var r: Rect2 = Rect2(axis_point(0), Vector2.ZERO)
	for i: int in range(1, points.size()):
		r = r.expand(axis_point(i))
	return r.grow(reach)


## The axis in global XZ (one point for a pond). Allocates: build steps only.
func get_axis_path() -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in axis_count():
		out.append(axis_point(i))
	return out


## Length of the axis in metres (0 for a pond).
func get_axis_length() -> float:
	var total: float = 0.0
	for i: int in range(1, axis_count()):
		total += points[i].distance_to(points[i - 1])
	return total


## Point of the axis at arclength s from the first vertex, in global XZ (clamped to the ends).
func axis_at_length(s: float) -> Vector2:
	if not is_channel():
		return center_xz()
	var left: float = maxf(s, 0.0)
	for i: int in range(1, points.size()):
		var seg: float = points[i].distance_to(points[i - 1])
		if left <= seg or i == points.size() - 1:
			return center_xz() + points[i - 1].lerp(points[i], clampf(left / maxf(seg, 0.0001), 0.0, 1.0))
		left -= seg
	return axis_point(points.size() - 1)


## Rim samples the profile needs for that spacing (MapRoot sizes its array with it).
func rim_sample_count(step_m: float) -> int:
	return int(ceil(get_axis_length() / maxf(step_m, 0.1))) + 1


## Rim profile in metres, sampled from the natural terrain before the dig. A pond passes one level (step_m 0);
## a corixo passes one level every step_m of axis length, from the first vertex, so the surface of a long
## channel follows the land. MapRoot fills it in build_heightmap.
func set_rim_levels(levels: PackedFloat32Array, step_m: float = 0.0) -> void:
	_rim = levels
	_rim_step = step_m
	_cum = PackedFloat32Array()
	if step_m <= 0.0 or not is_channel():
		return
	_cum.resize(points.size())
	_cum[0] = 0.0
	for i: int in range(1, points.size()):
		_cum[i] = _cum[i - 1] + points[i].distance_to(points[i - 1])


func get_rim_levels() -> PackedFloat32Array:
	return _rim


## Rim level of the axis nearest to (x, z); 0 before the profile is set.
func get_rim_at(x: float, z: float) -> float:
	return sample_xz(x, z).y


## Rim level at the point of segment i reached at t (0..1 inside it), read from the profile by arclength.
func _rim_level(i: int, t: float) -> float:
	if _rim.is_empty():
		return 0.0
	if _rim.size() == 1 or _rim_step <= 0.0 or _cum.size() < 2:
		return _rim[0]
	var seg: int = clampi(i, 0, _cum.size() - 2)
	var along: float = _cum[seg] + clampf(t, 0.0, 1.0) * (_cum[seg + 1] - _cum[seg])
	var s: float = along / _rim_step
	var k: int = clampi(int(s), 0, _rim.size() - 1)
	var k2: int = mini(k + 1, _rim.size() - 1)
	return lerpf(_rim[k], _rim[k2], clampf(s - float(k), 0.0, 1.0))
