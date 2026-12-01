class_name MapRoot
extends Node3D
## Root of every map scene (docs/arquitetura.md section 8.5). Reads its marker children and builds the
## heightmap, terrain, water, props, flora and the steering obstacle grid. The HuntController calls the
## build_* steps one per frame.

## Hard budget of static collision shapes (terrain + walls + props + trunks).
const STATIC_SHAPE_BUDGET: int = 400
const TERRAIN_SHAPES: int = 5
const CROP_FLATTEN_BLEND_M: float = 8.0
const BUILDING_FLATTEN_BLEND_M: float = 6.0
const BUILDING_FLATTEN_EXTRA_M: float = 4.0
const BUILDING_MIN_FOOTPRINT_M: float = 1.5
const POND_BLEND_M: float = 6.0
const WATER_SURFACE_BELOW_RIM_M: float = 0.3
const WATER_OBSTACLE_MARGIN_M: float = 0.5
## Corixo (pantanal 1.0, docs/plano_pantanal.md section 4.1): width of the shallow margin of a channel, kept as
## the reference of where the water stops being knee deep. A capsule body is NOT a steering obstacle any more
## (owner decision of 1.0): boars and dogs ford the channel, slowed down and with the body in the water sheet
## (ford_depth_at / ford_y). Only a pond keeps blocking them.
const WATER_SHALLOW_BAND_M: float = 1.5
## Distance between the samples of the water ribbon along a channel axis.
const CHANNEL_SURFACE_STEP_M: float = 8.0
## Spacing of the rim profile of a channel: the surface follows the land at this resolution, so a long corixo
## never becomes one plane with levees on the low stretches.
const CHANNEL_RIM_STEP_M: float = 4.0
## UV of the ribbon turns this much per metre around the centre of the pond UV disc, so the ripples of
## assets/materials/water.tres vary along the channel while rim_t (distance to the shore) stays exact.
const CHANNEL_UV_TURN_RAD_PER_M: float = 0.04
const FLORA_CROP_MARGIN_M: float = 3.0
const FLORA_WATER_MARGIN_M: float = 2.0
const FLORA_PROP_MARGIN_M: float = 2.0
const FLORA_FARM_MARGIN_M: float = 3.0
const FLORA_EDGE_MARGIN_M: float = 6.0
const FLORA_PLACE_TRIES: int = 10
const COLLIDER_PRIORITY_Z: float = -20.0
## Flora whose count scales with the quality density. Trees keep their count on every quality
## so that gameplay (cover, trunks) does not change between devices.
const DENSITY_SCALED_IDS: Array[StringName] = [&"grass_tuft", &"shrub"]
const FALLBACK_PROP_COLORS: Dictionary = {
	&"farmhouse": Color(0.92, 0.9, 0.84), &"barn": Color(0.55, 0.38, 0.25), &"water_tank": Color(0.6, 0.62, 0.65),
	&"fence_segment": Color(0.45, 0.33, 0.22), &"gate": Color(0.5, 0.36, 0.22), &"feed_trough": Color(0.5, 0.4, 0.3),
}
const FALLBACK_PROP_COLOR: Color = Color(0.6, 0.6, 0.6)
const FENCE_IDS: Array[StringName] = [&"fence_segment", &"gate"]
const WASP_NEST_PROP: StringName = &"wasp_nest"

## Map this scene is (pantanal 1.0). Only used to look for biome art: ScenePaths.water_material(map_id).
## Empty = the map uses the shared assets, which is what Mato Grosso does.
@export var map_id: StringName = &""
@export var map_size_m: float = 256.0
@export var grid_resolution: int = 129
@export var terrain_seed: int = 1
@export var height_amplitude_m: float = 6.0
@export var base_flora: Dictionary = {}
## Dirt road polyline in XZ (terrain mask only; flora keeps off it).
@export var road_points: PackedVector2Array = PackedVector2Array()
@export var road_width_m: float = 4.0

var heightmap: Heightmap
var obstacles: ObstacleGrid = ObstacleGrid.new()
var terrain: Terrain
var flora: FloraScatter

var _shapes_used: int = 0
var _farm_rect: Rect2 = Rect2()
var _has_farm_rect: bool = false
var _prop_circles: Array[Vector3] = []   # x, z, radius (flora exclusion)
var _block_crop_rects: Array[Rect2] = []
var _block_water: Array[WaterBody] = []   # flora exclusion: no plant within radius_m + margin of a body
var _flora_placements: Dictionary = {}    # StringName id -> PackedVector2Array (last build_flora)
var _minimap_image: Image = null
var _minimap_texture: ImageTexture = null
var _horde_layout: bool = false


func get_map_rect() -> Rect2:
	return Rect2(-map_size_m * 0.5, -map_size_m * 0.5, map_size_m, map_size_m)


func get_player_spawn() -> Marker3D:
	return get_node_or_null(^"PlayerSpawn") as Marker3D


func get_crop_fields() -> Array[CropField]:
	var out: Array[CropField] = []
	var holder: Node = get_node_or_null(^"CropFields")
	if holder != null:
		for c: Node in holder.get_children():
			if c is CropField:
				out.append(c as CropField)
	return out


func get_water_bodies() -> Array[WaterBody]:
	var out: Array[WaterBody] = []
	var holder: Node = get_node_or_null(^"Water")
	if holder != null:
		for c: Node in holder.get_children():
			if c is WaterBody:
				out.append(c as WaterBody)
	return out


## Mud areas under MudZones (pantanal 1.0). Empty on a map without them (Mato Grosso).
## Axis of a mud zone in global XZ: its polyline offset by the marker, or a single point for a circular zone.
## Same convention as HazardManager.setup, on purpose: the bog the terrain mask paints (alpha = mud) is the
## very area where the hunter is slowed down.
static func mud_zone_axis(zone: HazardZone) -> PackedVector2Array:
	var at: Vector3 = zone.global_position if zone.is_inside_tree() else zone.position
	var origin: Vector2 = Vector2(at.x, at.z)
	if zone.points.is_empty():
		return PackedVector2Array([origin])
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in zone.points:
		out.append(origin + p)
	return out


func get_mud_zones() -> Array[HazardZone]:
	var out: Array[HazardZone] = []
	var holder: Node = get_node_or_null(^"MudZones")
	if holder != null:
		for c: Node in holder.get_children():
			if c is HazardZone:
				out.append(c as HazardZone)
	return out


## Fixed hazard spots of that kind under HazardSpots (Ids.H_ANACONDA, &"wasp_nest"), as XZ on the ground
## (Y = the terrain there once the heightmap is built). Empty on a map without them.
func get_hazard_spots(kind: StringName) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for spot: HazardSpot in _hazard_spot_nodes(kind):
		var p: Vector3 = spot.global_position if spot.is_inside_tree() else spot.position
		out.append(Vector3(p.x, heightmap.get_height(p.x, p.z) if heightmap != null else p.y, p.z))
	return out


## Predator spawn markers under PredatorSpawns (pantanal 1.0, docs/arquitetura.md section 8.5), as XZ with the Y of
## the marker. Each one is meant to fall inside a WaterBody; the HazardManager drops the ones that do not. Empty on
## a map without the node (Mato Grosso).
func get_predator_spawns() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var holder: Node = get_node_or_null(^"PredatorSpawns")
	if holder == null:
		return out
	for c: Node in holder.get_children():
		var m: Marker3D = c as Marker3D
		if m != null:
			out.append(m.global_position if m.is_inside_tree() else m.position)
	return out


func get_spawn_zones() -> PackedVector2Array:
	return _marker_xz(^"SpawnZones")


func get_retreat_zones() -> PackedVector2Array:
	return _marker_xz(^"RetreatZones")


## First PropSpawn with that prop id (null if none). Horde: the barn is the objective (docs/horda.md section 5.1).
func find_prop_spawn(prop_id: StringName) -> PropSpawn:
	var holder: Node = get_node_or_null(^"PropSpawns")
	if holder == null:
		return null
	for c: Node in holder.get_children():
		var p: PropSpawn = c as PropSpawn
		if p != null and p.prop_id == prop_id:
			return p
	return null


func get_static_shapes_used() -> int:
	return _shapes_used


## XZ positions placed for a flora id by the last build_flora (empty before it).
func get_flora_positions(id: StringName) -> PackedVector2Array:
	return _flora_placements.get(id, PackedVector2Array()) as PackedVector2Array


## Top-down map image for the HUD minimap (north up). Null before build_minimap.
func get_minimap_texture() -> Texture2D:
	return _minimap_texture


## The CPU-side image behind get_minimap_texture (reading the texture back from the GPU depends on the renderer).
func get_minimap_image() -> Image:
	return _minimap_image


# --- Build steps ---------------------------------------------------------------------------------

func build_heightmap() -> void:
	heightmap = Heightmap.new(map_size_m, grid_resolution, terrain_seed, height_amplitude_m)
	for f: CropField in get_crop_fields():
		heightmap.flatten_rect(f.get_rect(), CROP_FLATTEN_BLEND_M)
	var holder: Node = get_node_or_null(^"PropSpawns")
	if holder != null:
		for c: Node in holder.get_children():
			var p: PropSpawn = c as PropSpawn
			if p != null and p.footprint_radius_m >= BUILDING_MIN_FOOTPRINT_M:
				heightmap.flatten_circle(Vector2(p.position.x, p.position.z),
					p.footprint_radius_m + BUILDING_FLATTEN_EXTRA_M, BUILDING_FLATTEN_BLEND_M)
	for w: WaterBody in get_water_bodies():
		if w.is_channel():
			_dig_channel(w)
			continue
		var center: Vector2 = w.center_xz()
		w.set_rim_levels(PackedFloat32Array([heightmap.dig_bowl(center, w.radius_m, w.depth_m, POND_BLEND_M)]))
		obstacles.add_circle(center.x, center.y, w.radius_m + WATER_OBSTACLE_MARGIN_M)


## Digs a corixo (pantanal 1.0): the rim comes from the natural terrain on the axis, so the channel follows
## the land; across it the same bowl profile and the same POND_BLEND_M of the pond. No obstacle is registered:
## a channel cuts the map from side to side and the animals have to be able to cross it, so they ford it
## (Boar/Dog read ford_depth_at). A pond still calls obstacles.add_circle in build_heightmap.
func _dig_channel(w: WaterBody) -> void:
	var samples: int = w.rim_sample_count(CHANNEL_RIM_STEP_M)
	var levels: PackedFloat32Array = PackedFloat32Array()
	levels.resize(samples)
	for k: int in samples:
		var at: Vector2 = w.axis_at_length(float(k) * CHANNEL_RIM_STEP_M)
		levels[k] = heightmap.get_height(at.x, at.y)
	w.set_rim_levels(levels, CHANNEL_RIM_STEP_M)
	var bounds: Rect2 = w.get_bounds_xz(POND_BLEND_M)
	var spacing: float = heightmap.spacing
	var half: float = heightmap.half
	var i0: int = maxi(int(floor((bounds.position.x + half) / spacing)), 0)
	var i1: int = mini(int(ceil((bounds.end.x + half) / spacing)), heightmap.resolution - 1)
	var j0: int = maxi(int(floor((bounds.position.y + half) / spacing)), 0)
	var j1: int = mini(int(ceil((bounds.end.y + half) / spacing)), heightmap.resolution - 1)
	var radius: float = maxf(w.radius_m, 0.01)
	for j: int in range(j0, j1 + 1):
		var z: float = heightmap.grid_x(j)
		for i: int in range(i0, i1 + 1):
			var x: float = heightmap.grid_x(i)
			var s: Vector2 = w.sample_xz(x, z)
			if s.x <= radius:
				var t: float = s.x / radius
				heightmap.set_grid(i, j, s.y - w.depth_m * (1.0 - t * t))
			elif s.x < radius + POND_BLEND_M:
				var k: float = 1.0 - smoothstep(0.0, POND_BLEND_M, s.x - radius)
				heightmap.set_grid(i, j, lerpf(heightmap.get_grid(i, j), s.y, k))


## Metres of fordable water over the ground at (x, z) for whoever walks on the terrain: the deepest capsule
## body (is_channel) whose surface stands above `ground`; 0 = dry. Ponds are left out on purpose: they stay
## steering obstacles, so no animal is ever inside one (docs/plano_pantanal.md section 4.1, owner of 1.0).
## Single source of the query, and no allocation: boars and dogs call it every frame.
static func ford_depth_at(bodies: Array[WaterBody], x: float, z: float, ground: float) -> float:
	var deepest: float = 0.0
	for w: WaterBody in bodies:
		if not w.is_channel():
			continue
		var s: Vector2 = w.sample_xz(x, z)
		if s.x <= w.radius_m:
			deepest = maxf(deepest, s.y - WATER_SURFACE_BELOW_RIM_M - ground)
	return maxf(deepest, 0.0)


## Y an animal that fords the water sits at: the dry ground when `depth` is 0 (identical to today, by
## construction), otherwise sink_m under the waterline, so it wades with the body in the water sheet instead
## of walking the dug bottom. Shallower than sink_m leaves it on the ground. Shared by Boar and Dog.
static func ford_y(ground: float, depth: float, sink_m: float) -> float:
	if depth <= 0.0:
		return ground
	return maxf(ground, ground + depth - sink_m)


## Points along the axis of a channel, at most step_m apart, first and last vertex included.
func _channel_samples(w: WaterBody, step_m: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = w.axis_count()
	for i: int in range(n - 1):
		var a: Vector2 = w.axis_point(i)
		var b: Vector2 = w.axis_point(i + 1)
		var steps: int = maxi(int(ceil(a.distance_to(b) / maxf(step_m, 0.5))), 1)
		for k: int in steps:
			out.append(a.lerp(b, float(k) / float(steps)))
	out.append(w.axis_point(n - 1))
	return out


func build_terrain() -> void:
	var rects: Array[Rect2] = []
	for f: CropField in get_crop_fields():
		rects.append(f.get_rect())
	var centers: PackedVector2Array = PackedVector2Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var paths: Array[PackedVector2Array] = []
	for w: WaterBody in get_water_bodies():
		centers.append(w.center_xz())
		radii.append(w.radius_m)
		paths.append(w.get_axis_path() if w.is_channel() else PackedVector2Array())
	var mud_paths: Array[PackedVector2Array] = []
	var mud_radii: PackedFloat32Array = PackedFloat32Array()
	for z: HazardZone in get_mud_zones():
		mud_paths.append(mud_zone_axis(z))
		mud_radii.append(z.radius_m)
	terrain = Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	var mat: Material = AssetLoader.load_resource(ScenePaths.TERRAIN_MATERIAL) as Material
	terrain.build(heightmap, rects, road_points, road_width_m, centers, radii, mat, paths, mud_paths, mud_radii)
	_shapes_used = TERRAIN_SHAPES


func build_props_and_water() -> void:
	_build_water_meshes()
	var holder: Node = get_node_or_null(^"PropSpawns")
	if holder == null:
		return
	_add_wasp_nest_props(holder)
	# Props that repeat share one MultiMeshInstance3D (one draw call) when their mesh is a single MeshInstance3D.
	var counts: Dictionary = {}
	for c: Node in holder.get_children():
		if c is PropSpawn:
			counts[(c as PropSpawn).prop_id] = int(counts.get((c as PropSpawn).prop_id, 0)) + 1
	var templates: Dictionary = {}   # template key -> Dictionary ({} = not groupable)
	var groups: Dictionary = {}      # template key -> Array[Transform3D] in MapRoot space
	for c: Node in holder.get_children():
		var p: PropSpawn = c as PropSpawn
		if p == null:
			continue
		var gx: float = p.global_position.x
		var gz: float = p.global_position.z
		p.global_position = Vector3(gx, _prop_ground(gx, gz) + p.height_offset_m, gz)
		var grouped: bool = false
		if int(counts[p.prop_id]) > 1:
			var key: String = _template_key(p, templates)
			if not (templates[key] as Dictionary).is_empty():
				if not groups.has(key):
					groups[key] = [] as Array[Transform3D]
				(groups[key] as Array[Transform3D]).append(global_transform.affine_inverse() * p.global_transform
					* ((templates[key] as Dictionary)["xf"] as Transform3D))
				grouped = true
		if not grouped:
			var visual: Node = AssetLoader.instantiate(ScenePaths.prop(p.prop_id))
			if visual == null or not visual is Node3D:
				if visual != null:
					visual.queue_free()
				visual = FallbackMeshes.box(_fallback_size(p), FALLBACK_PROP_COLORS.get(p.prop_id, FALLBACK_PROP_COLOR) as Color)
			visual.name = "Visual"
			p.add_child(visual)
		if _horde_layout and not p.horde_collision_boxes.is_empty():
			_build_horde_body(p)
		elif p.collision_size != Vector3.ZERO and _shapes_used < STATIC_SHAPE_BUDGET:
			var body: StaticBody3D = StaticBody3D.new()
			body.name = "Body"
			# Horde (docs/plano_horda_nivel2.md C1): the fence blocks the hunter only, never a bullet or a gaze.
			body.collision_layer = Layers.FENCE if _horde_layout and FENCE_IDS.has(p.prop_id) else Layers.STATIC
			body.collision_mask = 0
			var cs: CollisionShape3D = CollisionShape3D.new()
			var box: BoxShape3D = BoxShape3D.new()
			box.size = p.collision_size
			cs.shape = box
			cs.position = Vector3(0.0, p.collision_size.y * 0.5, 0.0)
			body.add_child(cs)
			p.add_child(body)
			_shapes_used += 1
		if _horde_layout and not p.horde_obstacle_circles.is_empty():
			for circle: Vector3 in p.horde_obstacle_circles:
				var at: Vector3 = p.global_transform * Vector3(circle.x, 0.0, circle.y)
				obstacles.add_circle(at.x, at.z, circle.z)
		elif p.footprint_radius_m > 0.0:
			obstacles.add_circle(gx, gz, p.footprint_radius_m)
		if p.footprint_radius_m > 0.0:
			_prop_circles.append(Vector3(gx, gz, p.footprint_radius_m))
		if FENCE_IDS.has(p.prop_id):
			var pt: Rect2 = Rect2(Vector2(gx, gz), Vector2.ZERO)
			_farm_rect = _farm_rect.merge(pt) if _has_farm_rect else pt
			_has_farm_rect = true
	for key: String in groups.keys():
		_build_prop_group(key, templates[key] as Dictionary, groups[key] as Array[Transform3D])


## Pantanal 1.0: every HazardSpot of kind wasp_nest gets its prop, standing on the ground. The prop carries its own
## dead snag and hangs the nest about 3 m up (0.9.13: the flora is scattered at random, so there is no tree to hang it
## from; the height lives in the asset, like every other prop dimension). The nest is scenery of the biome and shows in
## every contract (the contract only turns the swarm on or off); no collider and no steering obstacle. Goes through the
## same PropSpawn path as any prop. Nothing happens on a map without spots.
func _add_wasp_nest_props(holder: Node) -> void:
	var spots: Array[HazardSpot] = _hazard_spot_nodes(WASP_NEST_PROP)
	if spots.is_empty():
		return
	for spot: HazardSpot in spots:
		var p: PropSpawn = PropSpawn.new()
		p.name = "Nest_%s" % spot.name
		p.prop_id = WASP_NEST_PROP
		p.height_offset_m = 0.0
		p.collision_size = Vector3.ZERO
		p.footprint_radius_m = 0.0
		holder.add_child(p)
		var at: Vector3 = spot.global_position if spot.is_inside_tree() else spot.position
		p.global_position = Vector3(at.x, 0.0, at.z)   # Y is set by the prop loop (ground + height_offset_m)


## Horde layout: one StaticBody3D "Body" (layer static) with one box shape per horde_collision_boxes entry, each
## counted in the static shape budget (boxes past the budget are left out).
func _build_horde_body(p: PropSpawn) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Layers.STATIC
	body.collision_mask = 0
	for b: AABB in p.horde_collision_boxes:
		if _shapes_used >= STATIC_SHAPE_BUDGET:
			break
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = b.size
		cs.shape = box
		cs.position = b.get_center()
		body.add_child(cs)
		_shapes_used += 1
	p.add_child(body)


# --- Horde layout (docs/plano_horda_nivel2.md section 4.3) ----------------------------------------

## Call before build_props_and_water. true: fence bodies on Layers.FENCE, horde_collision_boxes and
## horde_obstacle_circles replace collision_size / footprint_radius_m. false = the layout of always.
func set_horde_layout(on: bool) -> void:
	_horde_layout = on


## XZ rect through the centers of the fence segments and gates; Rect2() if the map has no fence. Valid after
## build_props_and_water.
func get_farm_rect() -> Rect2:
	return _farm_rect if _has_farm_rect else Rect2()


## Rectangles the horde route goes around (HordeRoute.plan): every crop field whose crop is in avoid_crops (grown
## crop_margin_m, no exit) and every PropSpawn with horde_collision_boxes (XZ bounds of its boxes; exit in front
## of the open side, at -Z local, collision_size.z / 2 + corner_out_m from the marker). Valid after
## build_props_and_water.
func get_horde_route_obstacles(avoid_crops: Array, crop_margin_m: float, corner_out_m: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: CropField in get_crop_fields():
		if avoid_crops.has(String(f.crop)) or avoid_crops.has(f.crop):
			out.append({"rect": f.get_rect().grow(crop_margin_m), "exit": Vector2.INF})
	var holder: Node = get_node_or_null(^"PropSpawns")
	if holder == null:
		return out
	for c: Node in holder.get_children():
		var p: PropSpawn = c as PropSpawn
		if p == null or p.horde_collision_boxes.is_empty():
			continue
		var xf: Transform3D = p.global_transform
		var rect: Rect2 = Rect2()
		var first: bool = true
		for b: AABB in p.horde_collision_boxes:
			for corner: Vector2 in [Vector2(b.position.x, b.position.z), Vector2(b.end.x, b.position.z),
					Vector2(b.end.x, b.end.z), Vector2(b.position.x, b.end.z)]:
				var g: Vector3 = xf * Vector3(corner.x, 0.0, corner.y)
				var pt: Rect2 = Rect2(Vector2(g.x, g.z), Vector2.ZERO)
				rect = pt if first else rect.merge(pt)
				first = false
		var exit3: Vector3 = xf.origin + xf.basis * Vector3(0.0, 0.0, -(p.collision_size.z * 0.5 + corner_out_m))
		out.append({"rect": rect, "exit": Vector2(exit3.x, exit3.z)})
	return out


## Level a prop stands on: the terrain, or the rim of the water body it is inside. The footbridge crosses a
## dug channel and has trestles on the banks only, so snapping it to the bottom would sink it (pantanal 1.0).
func _prop_ground(x: float, z: float) -> float:
	for w: WaterBody in get_water_bodies():
		if w.is_inside_xz(x, z):
			return w.get_rim_at(x, z)
	return heightmap.get_height(x, z)


func _fallback_size(p: PropSpawn) -> Vector3:
	return p.collision_size if p.collision_size != Vector3.ZERO else Vector3.ONE


## Returns the key of the template to use for this spawn, building it on first use. The template entry is
## {} when the prop cannot be grouped (caller then instantiates it per spawn, as before).
func _template_key(p: PropSpawn, templates: Dictionary) -> String:
	var akey: String = String(p.prop_id)
	var missing_key: String = "~missing|" + akey
	if templates.has(akey):
		return akey
	if not templates.has(missing_key):
		var visual: Node = AssetLoader.instantiate(ScenePaths.prop(p.prop_id))
		if visual != null and visual is Node3D:
			# The asset builds its mesh in _ready, so it must be in the tree while it is inspected.
			add_child(visual)
			templates[akey] = _extract_template(visual as Node3D)
			remove_child(visual)
			visual.free()
			return akey
		if visual != null:
			visual.free()
		templates[missing_key] = {}
	var fkey: String = "%s|%s" % [akey, _fallback_size(p)]
	if not templates.has(fkey):
		var box: MeshInstance3D = FallbackMeshes.box(_fallback_size(p), FALLBACK_PROP_COLORS.get(p.prop_id, FALLBACK_PROP_COLOR) as Color)
		templates[fkey] = _extract_template(box)
		box.free()
	return fkey


## Copies mesh, materials, shadow and visibility settings of the single MeshInstance3D under `root`.
## Local transform is relative to `root`'s parent (the PropSpawn). Empty dictionary if not a single mesh.
func _extract_template(root: Node3D) -> Dictionary:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	if meshes.size() != 1 or meshes[0].mesh == null:
		return {}
	var mi: MeshInstance3D = meshes[0]
	var xf: Transform3D = mi.transform
	var n: Node = mi.get_parent()
	while n != null and n != root.get_parent():
		if not n is Node3D:
			return {}
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return {
		"mesh": mi.mesh, "xf": xf, "material_override": mi.material_override, "material_overlay": mi.material_overlay,
		"cast_shadow": mi.cast_shadow, "vis_begin": mi.visibility_range_begin, "vis_end": mi.visibility_range_end,
		"vis_begin_margin": mi.visibility_range_begin_margin, "vis_end_margin": mi.visibility_range_end_margin,
		"vis_fade": mi.visibility_range_fade_mode, "layers": mi.layers,
	}


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for ch: Node in n.get_children():
		_collect_meshes(ch, out)


func _build_prop_group(key: String, t: Dictionary, xforms: Array[Transform3D]) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = t["mesh"] as Mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Group_" + key.replace("|", "_").replace(" ", "").replace("(", "").replace(")", "").replace(",", "_")
	mmi.multimesh = mm
	mmi.material_override = t["material_override"] as Material
	mmi.material_overlay = t["material_overlay"] as Material
	mmi.cast_shadow = t["cast_shadow"] as GeometryInstance3D.ShadowCastingSetting
	mmi.visibility_range_begin = t["vis_begin"] as float
	mmi.visibility_range_end = t["vis_end"] as float
	mmi.visibility_range_begin_margin = t["vis_begin_margin"] as float
	mmi.visibility_range_end_margin = t["vis_end_margin"] as float
	mmi.visibility_range_fade_mode = t["vis_fade"] as GeometryInstance3D.VisibilityRangeFadeMode
	mmi.layers = t["layers"] as int
	add_child(mmi)


## sync_layout (network hunts, docs/multiplayer.md section 6.4): the loop always draws the full count
## (density 1.0) and only keeps the first round(count x density) of the density-scaled ids, so the RNG
## stream, and with it every trunk, termite mound and obstacle, is the same on every quality.
## Solo passes false: the layout of before, draw for draw.
func build_flora(density: float, sync_layout: bool = false) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = terrain_seed * 7919 + 13
	var placements: Dictionary = {}
	_block_crop_rects.clear()
	for f: CropField in get_crop_fields():
		_block_crop_rects.append(f.get_rect().grow(FLORA_CROP_MARGIN_M))
	_block_water = get_water_bodies()
	var rect: Rect2 = get_map_rect().grow(-FLORA_EDGE_MARGIN_M)
	for key: Variant in base_flora.keys():
		var id: StringName = StringName(String(key))
		var keep: int = _scaled_count(id, int(base_flora[key]), density)
		var draws: int = int(base_flora[key]) if sync_layout else keep
		var list: PackedVector2Array = _list(placements, id)
		for i: int in draws:
			for t: int in FLORA_PLACE_TRIES:
				var p: Vector2 = Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
				if not _flora_blocked(p):
					if i < keep:
						list.append(p)
					break
		placements[id] = list
	var zones_holder: Node = get_node_or_null(^"FloraZones")
	if zones_holder != null:
		for c: Node in zones_holder.get_children():
			var z: FloraZone = c as FloraZone
			if z == null:
				continue
			for key: Variant in z.counts.keys():
				var id: StringName = StringName(String(key))
				var keep: int = _scaled_count(id, int(z.counts[key]), density)
				var draws: int = int(z.counts[key]) if sync_layout else keep
				var list: PackedVector2Array = _list(placements, id)
				for i: int in draws:
					for t: int in FLORA_PLACE_TRIES:
						var ang: float = rng.randf_range(0.0, TAU)
						var rad: float = sqrt(rng.randf()) * z.radius_m
						var p: Vector2 = Vector2(z.position.x + cos(ang) * rad, z.position.z + sin(ang) * rad)
						if rect.has_point(p) and not _flora_blocked(p):
							if i < keep:
								list.append(p)
							break
				placements[id] = list
	_flora_placements = placements
	flora = FloraScatter.new()
	flora.name = "Flora"
	add_child(flora)
	var budget: int = maxi(STATIC_SHAPE_BUDGET - _shapes_used, 0)
	_shapes_used += flora.build(placements, heightmap, rng, obstacles, budget, COLLIDER_PRIORITY_Z)


## Bakes the minimap image (section 8.4). Call after build_flora; cfg = Data.get_game().get("minimap", {}).
func build_minimap(cfg: Dictionary) -> void:
	_minimap_image = MinimapBaker.bake(self, cfg)
	_minimap_texture = ImageTexture.create_from_image(_minimap_image) if _minimap_image != null else null


# --- Internals -----------------------------------------------------------------------------------

func _hazard_spot_nodes(kind: StringName) -> Array[HazardSpot]:
	var out: Array[HazardSpot] = []
	var holder: Node = get_node_or_null(^"HazardSpots")
	if holder != null:
		for c: Node in holder.get_children():
			var spot: HazardSpot = c as HazardSpot
			if spot != null and spot.kind == kind:
				out.append(spot)
	return out


func _marker_xz(path: NodePath) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var holder: Node = get_node_or_null(path)
	if holder != null:
		for c: Node in holder.get_children():
			if c is Node3D:
				out.append(Vector2((c as Node3D).global_position.x, (c as Node3D).global_position.z))
	return out


func _scaled_count(id: StringName, count: int, density: float) -> int:
	if DENSITY_SCALED_IDS.has(id):
		return int(round(float(count) * density))
	return count


func _list(placements: Dictionary, id: StringName) -> PackedVector2Array:
	if placements.has(id):
		return placements[id] as PackedVector2Array
	return PackedVector2Array()


func _flora_blocked(p: Vector2) -> bool:
	for r: Rect2 in _block_crop_rects:
		if r.has_point(p):
			return true
	for w: WaterBody in _block_water:
		if w.distance_xz(p.x, p.y) < w.radius_m + FLORA_WATER_MARGIN_M:
			return true
	if _has_farm_rect and _farm_rect.grow(FLORA_FARM_MARGIN_M).has_point(p):
		return true
	for c: Vector3 in _prop_circles:
		if p.distance_to(Vector2(c.x, c.y)) < c.z + FLORA_PROP_MARGIN_M:
			return true
	for k: int in range(road_points.size() - 1):
		var a: Vector2 = road_points[k]
		var ab: Vector2 = road_points[k + 1] - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if p.distance_to(a + ab * t) < road_width_m * 0.5 + 1.0:
			return true
	return false


func _build_water_meshes() -> void:
	var water_mat: Material = null
	if map_id != &"":   # biome water (pantanal 1.0); missing file falls back to the shared material
		water_mat = AssetLoader.load_resource(ScenePaths.water_material(map_id)) as Material
	if water_mat == null:
		water_mat = AssetLoader.load_resource(ScenePaths.WATER_MATERIAL) as Material
	if water_mat == null:
		var sm: StandardMaterial3D = StandardMaterial3D.new()
		sm.albedo_color = Color(0.2, 0.42, 0.55, 0.75)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.roughness = 0.2
		water_mat = sm
	for w: WaterBody in get_water_bodies():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Surface"
		mi.material_override = water_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if w.is_channel():
			# Corixo: the marker keeps its Y and the ribbon carries the rim of each sample (pantanal 1.0).
			mi.mesh = _channel_surface_mesh(w)
			w.add_child(mi)
			continue
		var disc: CylinderMesh = CylinderMesh.new()
		disc.top_radius = w.radius_m
		disc.bottom_radius = w.radius_m
		disc.height = 0.02
		disc.radial_segments = 40
		disc.rings = 1
		mi.mesh = disc
		w.add_child(mi)
		var center: Vector2 = w.center_xz()
		var rim: float = w.get_rim_at(center.x, center.y)
		w.global_position = Vector3(w.global_position.x, rim - WATER_SURFACE_BELOW_RIM_M, w.global_position.z)


## Water surface of a corixo: one quad strip along the axis, WATER_SURFACE_BELOW_RIM_M below the rim of each
## sample, in the local space of the marker. One ArrayMesh with one surface = 1 draw call, like the pond disc.
## UV: the shader of assets/materials/water.tres reads the distance to the shore as the distance to the centre
## of the pond UV disc, so each cross section is a diameter of that disc, turned a little along the channel.
func _channel_surface_mesh(w: WaterBody) -> ArrayMesh:
	var samples: PackedVector2Array = _channel_samples(w, CHANNEL_SURFACE_STEP_M)
	if samples.size() < 2:
		return null
	var origin: Vector3 = w.global_position
	var uv_center: Vector2 = Vector2(0.25, 0.75)
	var uv_radius: float = 0.25
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var along: float = 0.0
	for i: int in samples.size():
		var at: Vector2 = samples[i]
		if i > 0:
			along += at.distance_to(samples[i - 1])
		var dir: Vector2 = samples[mini(i + 1, samples.size() - 1)] - samples[maxi(i - 1, 0)]
		if dir.length_squared() < 0.0001:
			dir = Vector2.RIGHT
		var side: Vector2 = Vector2(-dir.y, dir.x).normalized() * w.radius_m
		var y: float = w.get_rim_at(at.x, at.y) - WATER_SURFACE_BELOW_RIM_M - origin.y
		var turn: Vector2 = Vector2.from_angle(along * CHANNEL_UV_TURN_RAD_PER_M) * uv_radius
		verts.append(Vector3(at.x + side.x - origin.x, y, at.y + side.y - origin.z))
		verts.append(Vector3(at.x - side.x - origin.x, y, at.y - side.y - origin.z))
		norms.append(Vector3.UP)
		norms.append(Vector3.UP)
		uvs.append(uv_center + turn)
		uvs.append(uv_center - turn)
		if i > 0:
			# Same winding as the terrain quads (left_i, right_i, left_i+1 / right_i, right_i+1, left_i+1).
			var b: int = (i - 1) * 2
			idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
