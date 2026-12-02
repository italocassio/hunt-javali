class_name WildlifeGround
extends RefCounted
## What the protected wildlife may stand on (docs/plano_pantanal.md F5): dry land, inside the map, clear of the crop
## fields and of the steering obstacles. One instance per hunt, shared by every Critter and by the WildlifeManager's
## spawn draw. Geometry only, no balance number: the distances that decide where an animal is BORN come from
## data/wildlife.json "spawn"; the constants below are about not clipping into things.

const EDGE_MARGIN_M: float = 6.0        # stays this far from the map border (the meshes are not clipped by the rect)
const CROP_MARGIN_M: float = 2.0        # and this far from any crop field
const SHORE_CLEARANCE_M: float = 1.0    # and this far from the waterline of any water body
const BODY_RADIUS_M: float = 0.6        # radius it asks the ObstacleGrid for

var _rect: Rect2 = Rect2()
var _water: Array[WaterBody] = []
var _crops: Array[Rect2] = []
var _obstacles: ObstacleGrid = null


## Reads everything it needs from the map once. Call after the map is in the tree (crop rects use global positions).
func setup(map: MapRoot) -> void:
	_rect = map.get_map_rect().grow(-EDGE_MARGIN_M)
	_water = map.get_water_bodies()
	_crops.clear()
	for field: CropField in map.get_crop_fields():
		_crops.append(field.get_rect().grow(CROP_MARGIN_M))
	_obstacles = map.obstacles


## Metres from (x, z) to the edge of the nearest water body (0 inside any). INF when the map has no water.
func distance_to_water(x: float, z: float) -> float:
	var best: float = INF
	for w: WaterBody in _water:
		best = minf(best, maxf(w.distance_xz(x, z) - w.radius_m, 0.0))
	return best


## True when (x, z) is outside every water body (the same region test as HuntWorld.get_water_depth_at).
func is_dry(x: float, z: float) -> bool:
	for w: WaterBody in _water:
		if w.distance_xz(x, z) <= w.radius_m:
			return false
	return true


func is_in_crop(x: float, z: float) -> bool:
	var p: Vector2 = Vector2(x, z)
	for r: Rect2 in _crops:
		if r.has_point(p):
			return true
	return false


## Where an animal may stand or walk: inside the map, dry (with a clearance), outside the crops, off the obstacles.
func is_walkable(p: Vector2) -> bool:
	if not _rect.has_point(p):
		return false
	for w: WaterBody in _water:
		if w.distance_xz(p.x, p.y) <= w.radius_m + SHORE_CLEARANCE_M:
			return false
	if is_in_crop(p.x, p.y):
		return false
	return _obstacles == null or _obstacles.is_free(p, BODY_RADIUS_M)


## The map rect an animal can be drawn in (already shrunk by EDGE_MARGIN_M).
func get_rect() -> Rect2:
	return _rect
