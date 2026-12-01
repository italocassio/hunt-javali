extends "res://tests/lib/test_case.gd"
## Capsule water of pantanal 1.0 (docs/plano_pantanal.md section 4.1): distance to the polyline, the dig of a
## corixo (rim following the land, bowl across it), the channel NOT being a steering obstacle (the animals ford
## it, 1.0) and the minimap drawing the channel. Plus two guards:
## - a WaterBody with empty `points` digs and blocks exactly like the pond of Mato Grosso (zero regression);
## - the layout of pantanal_map.tscn holds what the plan promises (no body over 1,8 m, the footbridge spans
##   the channel, the two corn fields are on opposite banks).

const MAP_SIZE_M: float = 256.0
const GRID: int = 129
const AMPLITUDE_M: float = 3.0
const SEED: int = 7
## Straight piece on z = 0 (grid vertices land exactly on it), then a bend to the north-east.
var axis: PackedVector2Array = PackedVector2Array([Vector2(-40.0, 0.0), Vector2(20.0, 0.0), Vector2(60.0, 40.0)])
const CHANNEL_RADIUS_M: float = 5.0
const CHANNEL_DEPTH_M: float = 1.6
const MAX_WATER_DEPTH_M: float = 1.8
## Steering radius used for the land route checks, and the grid of the search.
const AGENT_R: float = 0.5
const BFS_CELL_M: float = 2.0
## docs/arquitetura.md section 8.6: steering keeps the agents this far from the border of the map.
const MAP_EDGE_MARGIN_M: float = 4.0
const POND_CENTER: Vector2 = Vector2(-70.0, -55.0)
const POND_RADIUS_M: float = 18.0
const POND_DEPTH_M: float = 1.5


## The two queries a network puppet needs for its pose, answered from a built map: the same rule as
## HuntController (get_water_depth_at is metres of water over the GROUND, every body).
class PoseWorld extends HuntWorld:
	var map: MapRoot = null

	func get_height(x: float, z: float) -> float:
		return map.heightmap.get_height(x, z) if map != null and map.heightmap != null else 0.0

	func get_water_depth_at(x: float, z: float) -> float:
		if map == null or map.heightmap == null:
			return 0.0
		var ground: float = get_height(x, z)
		var deepest: float = 0.0
		for w: WaterBody in map.get_water_bodies():
			var s: Vector2 = w.sample_xz(x, z)
			if s.x <= w.radius_m:
				deepest = maxf(deepest, s.y - MapRoot.WATER_SURFACE_BELOW_RIM_M - ground)
		return maxf(deepest, 0.0)


func _natural() -> Heightmap:
	return Heightmap.new(MAP_SIZE_M, GRID, SEED, AMPLITUDE_M)


## MapRoot with one water body, already in the tree, heightmap built.
func _map_with_water(body: WaterBody, amplitude: float = AMPLITUDE_M) -> MapRoot:
	var map: MapRoot = MapRoot.new()
	map.name = "TestMap"
	map.map_size_m = MAP_SIZE_M
	map.grid_resolution = GRID
	map.terrain_seed = SEED
	map.height_amplitude_m = amplitude
	var holder: Node3D = Node3D.new()
	holder.name = "Water"
	map.add_child(holder)
	holder.add_child(body)
	track(map)
	map.build_heightmap()
	return map


func _channel() -> WaterBody:
	var w: WaterBody = WaterBody.new()
	w.name = "Corixo"
	w.points = axis
	w.radius_m = CHANNEL_RADIUS_M
	w.depth_m = CHANNEL_DEPTH_M
	return w


func _pond() -> WaterBody:
	var w: WaterBody = WaterBody.new()
	w.name = "Pond"
	w.position = Vector3(POND_CENTER.x, 0.0, POND_CENTER.y)
	w.radius_m = POND_RADIUS_M
	w.depth_m = POND_DEPTH_M
	return w


# --- Geometry -------------------------------------------------------------------------------------

func test_path_distance_and_projection() -> void:
	var on_axis: Vector3 = WaterBody.project_path(axis, Vector2(0.0, 0.0))
	near(on_axis.x, 0.0, 0.001, "ponto no eixo: distancia 0")
	eq(int(on_axis.y), 0, "no primeiro segmento")
	near(on_axis.z, 40.0 / 60.0, 0.001, "parametro do segmento")
	near(WaterBody.path_distance(axis, Vector2(0.0, 7.0)), 7.0, 0.001, "perpendicular ao segmento reto")
	near(WaterBody.path_distance(axis, Vector2(-50.0, 0.0)), 10.0, 0.001, "antes da ponta: distancia ao vertice")
	near(WaterBody.path_distance(axis, Vector2(60.0, 50.0)), 10.0, 0.001, "depois da ponta: distancia ao vertice")
	# On the second segment (direction 45 degrees): a point 4 m to its left.
	var mid: Vector2 = Vector2(40.0, 20.0)
	var off: Vector2 = mid + Vector2(-1.0, 1.0).normalized() * 4.0
	near(WaterBody.path_distance(axis, off), 4.0, 0.001, "perpendicular ao segmento inclinado")
	eq(WaterBody.path_distance(PackedVector2Array(), Vector2.ZERO), INF, "polilinha vazia: INF")
	near(WaterBody.path_distance(PackedVector2Array([Vector2(3.0, 4.0)]), Vector2.ZERO), 5.0, 0.001,
		"um ponto so: distancia ao ponto")


func test_marker_translates_the_axis_and_bounds() -> void:
	var w: WaterBody = _channel()
	w.position = Vector3(10.0, 0.0, -5.0)
	ok(w.is_channel(), "points com 3 vertices = corixo")
	near(w.distance_xz(10.0, -5.0), 0.0, 0.001, "o eixo acompanha o marcador")
	near(w.distance_xz(10.0, 2.0), 7.0, 0.001, "distancia medida do eixo transladado")
	ok(w.is_inside_xz(10.0, -5.0 + CHANNEL_RADIUS_M - 0.01), "dentro da regiao no raio")
	ok(not w.is_inside_xz(10.0, -5.0 + CHANNEL_RADIUS_M + 0.01), "fora da regiao passando do raio")
	var b: Rect2 = w.get_bounds_xz()
	near(b.position.x, 10.0 - 40.0 - CHANNEL_RADIUS_M, 0.001, "bounds: oeste")
	near(b.end.x, 10.0 + 60.0 + CHANNEL_RADIUS_M, 0.001, "bounds: leste")
	near(b.end.y, -5.0 + 40.0 + CHANNEL_RADIUS_M, 0.001, "bounds: norte")
	var pond: WaterBody = _pond()
	ok(not pond.is_channel(), "points vazio = circulo")
	near(pond.distance_xz(POND_CENTER.x + 5.0, POND_CENTER.y), 5.0, 0.001, "circulo: distancia ao centro")
	var pb: Rect2 = pond.get_bounds_xz()
	near(pb.position.x, POND_CENTER.x - POND_RADIUS_M, 0.001, "bounds do circulo: oeste")
	near(pb.size.x, POND_RADIUS_M * 2.0, 0.001, "bounds do circulo: largura")


# --- Dig ------------------------------------------------------------------------------------------

func test_channel_dig_follows_the_land() -> void:
	var natural: Heightmap = _natural()
	var w: WaterBody = _channel()
	var map: MapRoot = _map_with_water(w)
	var levels: PackedFloat32Array = w.get_rim_levels()
	eq(levels.size(), w.rim_sample_count(MapRoot.CHANNEL_RIM_STEP_M), "perfil de borda amostrado pelo eixo")
	for k: int in levels.size():
		var at: Vector2 = w.axis_at_length(float(k) * MapRoot.CHANNEL_RIM_STEP_M)
		near(levels[k], natural.get_height(at.x, at.y), 0.001, "borda da amostra %d = terreno natural" % k)
	# Grid vertices on the straight stretch sit exactly on the axis: dug by the full depth below the rim
	# there, and the rim stays within a few centimetres of the natural ground (no levee, no trench).
	for x: float in [-38.0, -20.0, 0.0, 18.0]:
		var rim: float = w.get_rim_at(x, 0.0)
		var natural_here: float = natural.get_height(x, 0.0)
		near(rim, natural_here, 0.05, "a borda acompanha o terreno em x=%.1f" % x)
		near(map.heightmap.get_height(x, 0.0), rim - CHANNEL_DEPTH_M, 0.01, "fundo do canal em x=%.1f" % x)
		var surface: float = rim - MapRoot.WATER_SURFACE_BELOW_RIM_M
		ok(surface < natural_here, "a lamina fica abaixo do barranco em x=%.1f" % x)
		near(surface - map.heightmap.get_height(x, 0.0), CHANNEL_DEPTH_M - MapRoot.WATER_SURFACE_BELOW_RIM_M,
			0.01, "fundura da agua em x=%.1f" % x)
	# Across the channel: the bowl profile, and the bank beyond the blend is untouched.
	var mid_rim: float = natural.get_height(0.0, 0.0)
	var edge: float = map.heightmap.get_height(0.0, CHANNEL_RADIUS_M)
	ok(edge > mid_rim - CHANNEL_DEPTH_M + 0.5, "a margem e mais rasa que o nucleo")
	ok(absf(edge - mid_rim) < 0.3, "na borda o fundo encosta no nivel da borda")
	for far: float in [CHANNEL_RADIUS_M + MapRoot.POND_BLEND_M + 4.0, 60.0]:
		near(map.heightmap.get_height(0.0, far), natural.get_height(0.0, far), 0.001,
			"terreno intacto a %.1f m do eixo" % far)
	ok(CHANNEL_DEPTH_M - MapRoot.WATER_SURFACE_BELOW_RIM_M <= MAX_WATER_DEPTH_M,
		"nenhum corpo d'agua passa de %.1f m" % MAX_WATER_DEPTH_M)
	# The surface follows the land along the whole axis: never above the natural ground of that stretch.
	var s: float = 0.0
	while s <= w.get_axis_length():
		var at: Vector2 = w.axis_at_length(s)
		ok(w.get_rim_at(at.x, at.y) - MapRoot.WATER_SURFACE_BELOW_RIM_M < natural.get_height(at.x, at.y),
			"a lamina a %.1f m do inicio nao sobe acima do barranco" % s)
		s += MapRoot.CHANNEL_RIM_STEP_M * 0.5


func test_channel_is_not_an_obstacle_so_the_animals_ford_it() -> void:
	## Owner decision of 1.0 (bug "o cachorro/o javali nao atravessa o rio"): a capsule body registers NO
	## steering obstacle, because a corixo cuts the map from side to side. The pond keeps blocking (the test
	## below). Crossing costs speed and puts the body in the water sheet (MapRoot.ford_y).
	var w: WaterBody = _channel()
	var map: MapRoot = _map_with_water(w)
	var boar_r: float = 0.5
	eq(map.obstacles.get_count(), 0, "o corixo nao registra nenhum circulo de obstaculo")
	for at: Vector2 in [Vector2(-40.0, 0.0), Vector2(-10.0, 0.0), Vector2(20.0, 0.0), Vector2(40.0, 20.0),
			Vector2(60.0, 40.0)]:
		ok(map.obstacles.is_free(at, boar_r), "o eixo do corixo esta livre em %s" % str(at))
	var margin: float = CHANNEL_RADIUS_M - 0.3
	for x: float in [-30.0, 0.0, 10.0]:
		ok(map.obstacles.is_free(Vector2(x, margin), boar_r), "margem rasa livre em x=%.1f" % x)
		ok(map.obstacles.is_free(Vector2(x, -margin), boar_r), "margem rasa livre (outro lado) em x=%.1f" % x)
	ok(map.obstacles.is_free(Vector2(0.0, 20.0), boar_r), "fora da agua, livre")
	# The ford query: water over the ground on the axis, nothing on the bank.
	var bodies: Array[WaterBody] = map.get_water_bodies()
	var sink: float = Boar.WADE_SINK_M
	for x: float in [-30.0, 0.0, 10.0]:
		var ground: float = map.heightmap.get_height(x, 0.0)
		var depth: float = MapRoot.ford_depth_at(bodies, x, 0.0, ground)
		near(depth, CHANNEL_DEPTH_M - MapRoot.WATER_SURFACE_BELOW_RIM_M, 0.02, "fundura no eixo em x=%.1f" % x)
		var surface: float = w.get_rim_at(x, 0.0) - MapRoot.WATER_SURFACE_BELOW_RIM_M
		near(MapRoot.ford_y(ground, depth, sink), surface - sink, 0.02,
			"o corpo vadeia na lamina (afundado %.2f m) em x=%.1f" % [sink, x])
		ok(MapRoot.ford_y(ground, depth, sink) > ground, "nunca no fundo cavado em x=%.1f" % x)
	for at: Vector2 in [Vector2(0.0, 20.0), Vector2(-80.0, -40.0), Vector2(100.0, 100.0)]:
		var dry_ground: float = map.heightmap.get_height(at.x, at.y)
		eq(MapRoot.ford_depth_at(bodies, at.x, at.y, dry_ground), 0.0, "fora da agua: 0 m em %s" % str(at))
		eq(MapRoot.ford_y(dry_ground, 0.0, sink), dry_ground, "seco: Y identico ao terreno em %s" % str(at))
	# Shallower than the sink leaves the body on the ground (no step at the shore).
	eq(MapRoot.ford_y(10.0, sink * 0.5, sink), 10.0, "agua mais rasa que o afundamento: Y do terreno")
	near(float(Data.get_hazards()["wading"]["animal_speed_mult"]), 0.55, 0.0001, "fator de vau dos animais")


func test_puppets_ford_the_channel_like_the_host() -> void:
	## Co-op (docs/multiplayer.md 6.3 and 6.5): the client derives the Y of a BoarPuppet/DogPuppet from the
	## replicated XZ. On the bottom of the corixo that Y is 1,3 m under the waterline, so without the ford rule
	## the ally would watch the boar and the dog cross the channel drowned. Fails if anyone goes back to the
	## plain heightmap query.
	var w: WaterBody = _channel()
	var map: MapRoot = _map_with_water(w)
	var world: PoseWorld = PoseWorld.new()
	world.map = map
	track(world)
	var wet: Vector2 = Vector2(0.0, 0.0)        # on the axis: deepest point of the channel
	var dry: Vector2 = Vector2(0.0, 30.0)       # untouched bank
	var ground: float = map.heightmap.get_height(wet.x, wet.y)
	var surface: float = w.get_rim_at(wet.x, wet.y) - MapRoot.WATER_SURFACE_BELOW_RIM_M
	ok(surface - ground > 1.0, "o fundo cavado esta %.2f m abaixo da lamina" % [surface - ground])
	var boar: BoarPuppet = BoarPuppet.new()
	boar.setup(1, Ids.BOAR, 100.0, wet, 0.0, map.heightmap, 0, world)
	track(boar)
	var boar_sink: float = Boar.WADE_SINK_M * boar.body_scale
	near(boar.position.y, surface - boar_sink, 0.02,
		"boneco de javali na lamina (afundado %.2f m)" % boar_sink)
	ok(boar.position.y > ground + 0.5, "boneco de javali acima do fundo cavado (%.2f m acima)" % [boar.position.y - ground])
	var dog: DogPuppet = DogPuppet.new()
	dog.setup(0, Ids.D_FOXHOUND, wet, 0.0, map.heightmap, world)
	track(dog)
	near(dog.position.y, surface - Dog.WADE_SINK_M, 0.02,
		"boneco de cao na lamina (afundado %.2f m)" % Dog.WADE_SINK_M)
	ok(dog.position.y > ground + 0.5, "boneco de cao acima do fundo cavado (%.2f m acima)" % [dog.position.y - ground])
	# Out of the water nothing changed, and without a world the pose is the terrain Y of before.
	var dry_ground: float = map.heightmap.get_height(dry.x, dry.y)
	var boar_dry: BoarPuppet = BoarPuppet.new()
	boar_dry.setup(2, Ids.BOAR, 100.0, dry, 0.0, map.heightmap, 0, world)
	track(boar_dry)
	near(boar_dry.position.y, dry_ground, 0.001, "em terra seca o boneco fica no terreno")
	var dog_no_world: DogPuppet = DogPuppet.new()
	dog_no_world.setup(1, Ids.D_FOXHOUND, wet, 0.0, map.heightmap)
	track(dog_no_world)
	near(dog_no_world.position.y, ground, 0.001, "sem world (teste isolado): Y de terreno, sem erro")


func test_pond_is_not_forded_it_stays_an_obstacle() -> void:
	## Zero regression in Mato Grosso: the acude is a circle, so it never answers the ford query and it keeps
	## its obstacle (the boars walk around it, as the hunt self-test still checks).
	var map: MapRoot = _map_with_water(_pond(), 6.0)
	var bodies: Array[WaterBody] = map.get_water_bodies()
	var ground: float = map.heightmap.get_height(POND_CENTER.x, POND_CENTER.y)
	eq(MapRoot.ford_depth_at(bodies, POND_CENTER.x, POND_CENTER.y, ground), 0.0,
		"o acude nao e vau: a consulta devolve 0 no centro")
	eq(map.obstacles.get_count(), 1, "o acude continua um obstaculo")


func test_pond_digs_and_blocks_exactly_like_before() -> void:
	## Regression guard of criterion 1: Mato Grosso must not change. A WaterBody with empty points has to
	## produce the same grid as a direct Heightmap.dig_bowl and the same obstacle radius as always.
	var reference: Heightmap = Heightmap.new(MAP_SIZE_M, GRID, SEED, 6.0)
	var rim: float = reference.dig_bowl(POND_CENTER, POND_RADIUS_M, POND_DEPTH_M, MapRoot.POND_BLEND_M)
	var w: WaterBody = _pond()
	var map: MapRoot = _map_with_water(w, 6.0)
	var same: bool = true
	for j: int in GRID:
		for i: int in GRID:
			if absf(map.heightmap.get_grid(i, j) - reference.get_grid(i, j)) > 0.00001:
				same = false
				break
	ok(same, "grade identica a dig_bowl direto")
	eq(w.get_rim_levels().size(), 1, "um nivel de borda para o acude")
	near(w.get_rim_levels()[0], rim, 0.00001, "nivel da borda = retorno de dig_bowl")
	eq(map.obstacles.get_count(), 1, "um circulo de obstaculo para o acude")
	ok(not map.obstacles.is_free(POND_CENTER, 0.5), "o acude inteiro bloqueia")
	ok(not map.obstacles.is_free(POND_CENTER + Vector2(POND_RADIUS_M + 0.2, 0.0), 0.2),
		"a margem do acude continua bloqueada (raio + WATER_OBSTACLE_MARGIN_M)")
	ok(map.obstacles.is_free(POND_CENTER + Vector2(POND_RADIUS_M + 1.5, 0.0), 0.5), "fora do acude, livre")


func test_channel_surface_is_one_draw_call_facing_up() -> void:
	## Headless cannot render, so the winding is checked against a mesh that is known to render right: the top
	## cap of the CylinderMesh used for the pond. For a front face (a, b, c) the engine takes (c - a) x (b - a).
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 8
	disc.rings = 1
	var cap_up: int = 0
	var cap_down: int = 0
	for tri: Array in _triangles(disc):
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		if a.y <= 0.0 or b.y <= 0.0 or c.y <= 0.0:
			continue
		if (c - a).cross(b - a).y > 0.0:
			cap_up += 1
		else:
			cap_down += 1
	ok(cap_up > 0 and cap_down == 0, "convencao conferida na tampa do disco (%d para cima, %d para baixo)" % [cap_up, cap_down])
	var w: WaterBody = _channel()
	var map: MapRoot = _map_with_water(w)
	map.build_props_and_water()
	var surface: MeshInstance3D = w.get_node_or_null(^"Surface") as MeshInstance3D
	ok(surface != null and surface.mesh != null, "o corixo tem a fita de agua")
	if surface == null or surface.mesh == null:
		return
	eq(surface.mesh.get_surface_count(), 1, "uma superficie = 1 draw call")
	eq(surface.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a agua nao projeta sombra")
	var up: int = 0
	var down: int = 0
	for tri: Array in _triangles(surface.mesh):
		if (tri[2] as Vector3 - tri[0] as Vector3).cross(tri[1] as Vector3 - tri[0] as Vector3).y > 0.0:
			up += 1
		else:
			down += 1
	ok(up > 0 and down == 0, "toda a fita olha para cima (%d para cima, %d para baixo)" % [up, down])
	# The UV of the ribbon has to keep the shore distance the shader reads: |UV - centre| / 0.25 in [0, 1].
	var arrays: Array = surface.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	ok(uvs.size() > 0, "a fita tem UV")
	for uv: Vector2 in uvs:
		near(uv.distance_to(Vector2(0.25, 0.75)) / 0.25, 1.0, 0.001, "UV na borda do disco do shader")


## Triangles of a mesh as [Vector3, Vector3, Vector3] in the order they are indexed.
func _triangles(mesh: Mesh) -> Array:
	var out: Array = []
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			for k: int in range(0, verts.size() - 2, 3):
				out.append([verts[k], verts[k + 1], verts[k + 2]])
			continue
		for k: int in range(0, idx.size() - 2, 3):
			out.append([verts[idx[k]], verts[idx[k + 1]], verts[idx[k + 2]]])
	return out


func test_minimap_draws_the_channel() -> void:
	var w: WaterBody = _channel()
	var map: MapRoot = _map_with_water(w)
	map.build_minimap({})
	var img: Image = map.get_minimap_image()
	if img == null:
		fail("build_minimap nao gerou imagem")
		return
	var rect: Rect2 = map.get_map_rect()
	var water: Color = Color.from_string(String(MinimapBaker.DEFAULT_COLORS["water"]), Color.BLACK)
	var edge: Color = Color.from_string(String(MinimapBaker.DEFAULT_COLORS["water_edge"]), Color.BLACK)
	for at: Vector2 in [Vector2(-30.0, 0.0), Vector2(0.0, 0.0), Vector2(40.0, 20.0)]:
		var px: Vector2i = MinimapBaker.world_to_pixel(rect, img.get_width(), at.x, at.y)
		var got: Color = img.get_pixelv(px)
		ok(got.is_equal_approx(water) or got.is_equal_approx(edge), "pixel de agua no corixo em %s" % str(at))
	var dry: Vector2i = MinimapBaker.world_to_pixel(rect, img.get_width(), 0.0, 30.0)
	var dry_color: Color = img.get_pixelv(dry)
	ok(not dry_color.is_equal_approx(water) and not dry_color.is_equal_approx(edge),
		"30 m do eixo nao e agua")


# --- The map of the Pantanal ----------------------------------------------------------------------

func test_pantanal_has_a_land_corridor_around_the_corixo() -> void:
	## Since 1.0 the corixo is not an obstacle (the animals ford it), so the steering grid has to be open along
	## its whole axis. The dry corridor west of the channel tip is kept as a second route: every spawn zone
	## still reaches both corn fields without ever getting its feet wet, which is what keeps a herd that picked
	## the far field from pushing against a wall of props. Measured on the real ObstacleGrid of the built map.
	var scene: PackedScene = need_scene(ScenePaths.map_scene(&"pantanal"))
	if scene == null:
		return
	var map: MapRoot = scene.instantiate() as MapRoot
	track(map)
	map.build_heightmap()
	map.build_props_and_water()
	map.build_flora(1.0, false)
	var corixo: WaterBody = null
	for w: WaterBody in map.get_water_bodies():
		if w.is_channel():
			corixo = w
	if corixo == null:
		fail("o mapa nao tem corixo")
		return
	# The channel is no wall any more: every point of its axis is walkable (and wet, so crossing costs).
	var free_axis: int = 0
	var wet_axis: int = 0
	var bodies: Array[WaterBody] = map.get_water_bodies()
	var axis_steps: int = int(corixo.get_axis_length() / 4.0)
	for k: int in axis_steps + 1:
		var p: Vector2 = corixo.axis_at_length(float(k) * 4.0)
		if map.obstacles.is_free(p, AGENT_R):
			free_axis += 1
		if MapRoot.ford_depth_at(bodies, p.x, p.y, map.heightmap.get_height(p.x, p.y)) > 0.3:
			wet_axis += 1
	eq(free_axis, axis_steps + 1, "o eixo do corixo esta livre de ponta a ponta (%d amostras)" % [axis_steps + 1])
	eq(wet_axis, axis_steps + 1, "e tem agua de ponta a ponta (o vau custa velocidade)")
	var rect: Rect2 = map.get_map_rect().grow(-MAP_EDGE_MARGIN_M)
	# Dry corridor west of the tip, on the line of the tip.
	var tip: Vector2 = corixo.axis_point(0)
	var corridor_m: float = 0.0
	var x: float = rect.position.x
	while x < tip.x:
		if map.obstacles.is_free(Vector2(x, tip.y), AGENT_R):
			corridor_m += BFS_CELL_M
		x += BFS_CELL_M
	ok(corridor_m >= 8.0, "corredor livre a oeste da ponta do corixo: %.1f m" % corridor_m)
	ok(corixo.distance_xz(rect.position.x, tip.y) > corixo.radius_m,
		"o corredor esta em terra seca (fora da regiao de agua)")
	# Every spawn zone reaches every field by land.
	var cols: int = int(rect.size.x / BFS_CELL_M) + 1
	var rows: int = int(rect.size.y / BFS_CELL_M) + 1
	var free: PackedByteArray = PackedByteArray()
	free.resize(cols * rows)
	for j: int in rows:
		for i: int in cols:
			var at: Vector2 = rect.position + Vector2(float(i), float(j)) * BFS_CELL_M
			free[j * cols + i] = 1 if map.obstacles.is_free(at, AGENT_R) else 0
	var zones: PackedVector2Array = map.get_spawn_zones()
	var fields: Array[Rect2] = []
	for f: CropField in map.get_crop_fields():
		fields.append(f.get_rect())
	eq(zones.size(), 4, "quatro zonas de nascimento")
	eq(fields.size(), 2, "duas rocas")
	for zi: int in zones.size():
		# Boars appear within 8 m of the marker and steering pushes them off a trunk, so the route starts at
		# the free cell nearest to the zone.
		var start: Vector2i = _free_cell_near(free, cols, rows, _cell_of(rect, zones[zi], cols, rows), 4)
		if start.x < 0:
			fail("zona %d nao tem celula livre a 8 m" % zi)
			continue
		var reached: PackedByteArray = _flood(free, cols, rows, start)
		for fi: int in fields.size():
			var goal: Vector2i = _free_cell_near(free, cols, rows,
				_cell_of(rect, fields[fi].get_center(), cols, rows), 4)
			ok(goal.x >= 0 and reached[goal.y * cols + goal.x] == 1,
				"zona %d chega na roca %d por terra" % [zi, fi])


## Free cell closest to `at` inside a square of `reach` cells; (-1, -1) when the whole square is blocked.
func _free_cell_near(free: PackedByteArray, cols: int, rows: int, at: Vector2i, reach: int) -> Vector2i:
	for ring: int in reach + 1:
		for dj: int in range(-ring, ring + 1):
			for di: int in range(-ring, ring + 1):
				if maxi(absi(di), absi(dj)) != ring:
					continue
				var i: int = at.x + di
				var j: int = at.y + dj
				if i < 0 or j < 0 or i >= cols or j >= rows:
					continue
				if free[j * cols + i] == 1:
					return Vector2i(i, j)
	return Vector2i(-1, -1)


func _cell_of(rect: Rect2, at: Vector2, cols: int, rows: int) -> Vector2i:
	return Vector2i(clampi(roundi((at.x - rect.position.x) / BFS_CELL_M), 0, cols - 1),
		clampi(roundi((at.y - rect.position.y) / BFS_CELL_M), 0, rows - 1))


## Cells reachable from `start` walking the free cells (4-neighbourhood).
func _flood(free: PackedByteArray, cols: int, rows: int, start: Vector2i) -> PackedByteArray:
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(cols * rows)
	var queue: PackedInt32Array = PackedInt32Array([start.y * cols + start.x])
	seen[start.y * cols + start.x] = 1
	var head: int = 0
	while head < queue.size():
		var k: int = queue[head]
		head += 1
		var ci: int = k % cols
		var cj: int = k / cols
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = ci + d.x
			var nj: int = cj + d.y
			if ni < 0 or nj < 0 or ni >= cols or nj >= rows:
				continue
			var nk: int = nj * cols + ni
			if seen[nk] == 1 or free[nk] == 0:
				continue
			seen[nk] = 1
			queue.append(nk)
	return seen


func test_pantanal_layout() -> void:
	var scene: PackedScene = need_scene(ScenePaths.map_scene(&"pantanal"))
	if scene == null:
		return
	var map: Node = scene.instantiate()   # not in the tree: only the exported properties
	var bodies: Array[Node] = map.get_node(^"Water").get_children()
	var channel: WaterBody = null
	for n: Node in bodies:
		var w: WaterBody = n as WaterBody
		ok(w != null, "filho de Water e WaterBody")
		if w == null:
			continue
		ok(w.depth_m - MapRoot.WATER_SURFACE_BELOW_RIM_M <= MAX_WATER_DEPTH_M,
			"%s: %.2f m de fundura (<= %.1f, da para atravessar a pe)" % [w.name, w.depth_m - MapRoot.WATER_SURFACE_BELOW_RIM_M, MAX_WATER_DEPTH_M])
		if w.is_channel():
			channel = w
	ok(channel != null, "o mapa tem um corixo (WaterBody com points)")
	if channel == null:
		map.free()
		return
	# The footbridge: centred on the axis, long axis across the channel, deck spanning both banks.
	var bridge: PropSpawn = null
	for n: Node in map.get_node(^"PropSpawns").get_children():
		var p: PropSpawn = n as PropSpawn
		if p != null and p.prop_id == &"footbridge":
			bridge = p
	ok(bridge != null, "o mapa tem a pinguela")
	if bridge != null:
		var at: Vector2 = Vector2(bridge.position.x, bridge.position.z)
		near(channel.distance_xz(at.x, at.y), 0.0, 0.6, "a pinguela esta no eixo do corixo")
		ok(bridge.collision_size.x >= channel.radius_m * 2.0,
			"o vao (%.1f m) cobre a largura do canal (%.1f m)" % [bridge.collision_size.x, channel.radius_m * 2.0])
		var pr: Vector3 = WaterBody.project_path(channel.points, at)
		var i: int = clampi(int(pr.y), 0, channel.points.size() - 2)
		var dir: Vector2 = (channel.points[i + 1] - channel.points[i]).normalized()
		var deck: Vector2 = Vector2(cos(bridge.rotation.y), -sin(bridge.rotation.y))
		near(absf(deck.dot(dir)), 0.0, 0.05, "a pinguela cruza o canal em angulo reto")
		eq(bridge.footprint_radius_m, 0.0, "a pinguela nao e obstaculo de steering")
	# The two corn fields are on opposite banks (decision of the plan: one crossing per hunt).
	var sides: Array[float] = []
	for n: Node in map.get_node(^"CropFields").get_children():
		var f: CropField = n as CropField
		if f == null:
			continue
		eq(String(f.crop), "corn", "%s: milho nas duas rocas" % f.name)
		var at: Vector2 = Vector2(f.position.x, f.position.z)
		var pr: Vector3 = WaterBody.project_path(channel.points, at)
		var i: int = clampi(int(pr.y), 0, channel.points.size() - 2)
		var a: Vector2 = channel.points[i]
		var dir: Vector2 = (channel.points[i + 1] - a).normalized()
		sides.append(signf(dir.cross(at - a)))
		ok(channel.distance_xz(at.x, at.y) > channel.radius_m + f.size_m.y * 0.5,
			"%s: a lavoura nao entra na agua" % f.name)
	eq(sides.size(), 2, "duas rocas")
	if sides.size() == 2:
		ok(sides[0] != sides[1], "as rocas ficam em margens opostas do corixo")
	# Spawn zones of the plan, in order (the contracts of data/maps.json depend on the indexes).
	var zones: Array[Node] = map.get_node(^"SpawnZones").get_children()
	eq(zones.size(), 4, "quatro zonas de nascimento")
	var want: Array[Vector2] = [Vector2(0.0, 115.0), Vector2(115.0, 60.0), Vector2(-110.0, 95.0),
		Vector2(110.0, -110.0)]
	for i: int in mini(zones.size(), want.size()):
		var at: Vector2 = Vector2((zones[i] as Node3D).position.x, (zones[i] as Node3D).position.z)
		ok(at.is_equal_approx(want[i]), "zona %d em %s" % [i, str(want[i])])
		for n: Node in bodies:
			var w: WaterBody = n as WaterBody
			if w != null:
				ok(not w.is_inside_xz(at.x, at.y), "zona %d fora da agua (%s)" % [i, w.name])
	# Hazard markers exist as data only (the HazardManager is F2).
	var mud: Array[Node] = map.get_node(^"MudZones").get_children()
	ok(mud.size() >= 1, "MudZones com pelo menos uma zona")
	for n: Node in mud:
		var zone: HazardZone = n as HazardZone
		ok(zone != null and zone.kind == &"mud" and zone.radius_m > 0.0, "%s: atoleiro valido" % n.name)
	var kinds: Dictionary = {}
	for n: Node in map.get_node(^"HazardSpots").get_children():
		var spot: HazardSpot = n as HazardSpot
		ok(spot != null, "%s e HazardSpot" % n.name)
		if spot != null:
			kinds[String(spot.kind)] = int(kinds.get(String(spot.kind), 0)) + 1
	eq(int(kinds.get("anaconda", 0)), 2, "duas sucuris marcadas")
	eq(int(kinds.get("wasp_nest", 0)), 3, "tres ninhos de marimbondo marcados")
	var predators: Array[Node] = map.get_node(^"PredatorSpawns").get_children()
	ok(predators.size() >= 1, "PredatorSpawns com pelo menos um ponto")
	for n: Node in predators:
		var at: Vector2 = Vector2((n as Node3D).position.x, (n as Node3D).position.z)
		var inside: bool = false
		for b: Node in bodies:
			var w: WaterBody = b as WaterBody
			if w != null and w.is_inside_xz(at.x, at.y):
				inside = true
		ok(inside, "%s nasce dentro de um corpo d'agua" % n.name)
	map.free()
