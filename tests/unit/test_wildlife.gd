extends "res://tests/lib/test_case.gd"
## The protected wildlife of the Pantanal, F5 (docs/plano_pantanal.md sections 2, 5 and 9, R1/R2/R3): the behaviour of
## Critter and WildlifeManager, driven tick by tick with no frames over the same stubs as test_predator.gd.
## What these tests pin down:
##   - a contract without `wildlife` builds nothing (Mato Grosso inert);
##   - the counts born match the contract and never pass max_alive; birth is dry, off the crops, far from the hunters'
##     spawn and from each other, and the water_edge species really live by the water;
##   - a hit charges the fine ONCE, two zones of the same shot charge one, and the pellets after it find no zone;
##   - a shot animal flees and LEAVES; a startled one comes back to its stroll; only the jabiru loses its boxes in flight;
##   - the wildlife seed never moves a hazard roll (the lesson of the F4 anaconda);
##   - the animal is no boar: no boar_hit, no kill; and the visual budget (<= 900 tris, 2 HitZone each).

const PT: GDScript = preload("res://tests/unit/test_predator.gd")

const MAP_SIZE_M: float = 256.0
const GRID: int = 129
const AMPLITUDE_M: float = 3.0
const SEED: int = 7
const DT: float = 1.0 / 30.0
const CORIXO_Z_RADIUS_M: float = 5.0
const SPAWN_SEEDS: int = 12
const TRIS_BUDGET: int = 900
const ZONES_PER_ANIMAL: int = 2
const GLOBAL_HITZONE_BUDGET: int = 72
## Straight corixo on z = 0, 5 m of radius, as in test_predator.gd.
var axis: PackedVector2Array = PackedVector2Array([Vector2(-40.0, 0.0), Vector2(20.0, 0.0), Vector2(60.0, 40.0)])
const SPAWN_POINT: Vector3 = Vector3(-70.0, 0.0, -60.0)
const CROP_CENTER: Vector3 = Vector3(50.0, 0.0, 50.0)
const CROP_SIZE: Vector2 = Vector2(40.0, 40.0)


## Visual that only counts what the Critter asks of it.
class Rec extends CritterVisualBase:
	var startles: int = 0
	var hits: int = 0
	var max_speed: float = 0.0
	var last_speed: float = 0.0

	func set_locomotion(speed_mps: float) -> void:
		last_speed = speed_mps
		max_speed = maxf(max_speed, speed_mps)

	func play_startle() -> void:
		startles += 1

	func play_hit(_zone: StringName) -> void:
		hits += 1


func _cfg() -> Dictionary:
	return Data.get_wildlife()


func _spawn_cfg() -> Dictionary:
	return _cfg().get("spawn", {}) as Dictionary


## MapRoot with the corixo, one crop field and the PlayerSpawn, heightmap built, in the tree.
func _synthetic_map() -> MapRoot:
	var map: MapRoot = MapRoot.new()
	map.name = "WildlifeTestMap"
	map.map_size_m = MAP_SIZE_M
	map.grid_resolution = GRID
	map.terrain_seed = SEED
	map.height_amplitude_m = AMPLITUDE_M
	var water: Node3D = Node3D.new()
	water.name = "Water"
	map.add_child(water)
	var w: WaterBody = WaterBody.new()
	w.name = "Corixo"
	w.points = axis
	w.radius_m = CORIXO_Z_RADIUS_M
	w.depth_m = 1.6
	water.add_child(w)
	var crops: Node3D = Node3D.new()
	crops.name = "CropFields"
	map.add_child(crops)
	var field: CropField = CropField.new()
	field.name = "Roca"
	field.size_m = CROP_SIZE
	field.position = CROP_CENTER
	crops.add_child(field)
	var spawn: Marker3D = Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = SPAWN_POINT
	map.add_child(spawn)
	track(map)
	map.build_heightmap()
	return map


func _real_pantanal() -> MapRoot:
	var scene: PackedScene = need_scene(ScenePaths.map_scene(&"pantanal"))
	if scene == null:
		return null
	var map: MapRoot = scene.instantiate() as MapRoot
	track(map)
	map.build_heightmap()
	return map


func _world_for(map: MapRoot, hunter: PT.StubHunter) -> PT.StubWorld:
	var world: PT.StubWorld = PT.StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	return world


func _hunter(at: Vector3) -> PT.StubHunter:
	var hunter: PT.StubHunter = PT.StubHunter.new()
	track(hunter)
	hunter.global_position = at
	return hunter


## A manager over `map` for `contract`, with a stub hunter parked at the spawn. The critters are stopped: tests tick them.
func _rig(map: MapRoot, contract: Dictionary, seed_value: int = SEED) -> Dictionary:
	var hunter: PT.StubHunter = _hunter(SPAWN_POINT)
	var world: PT.StubWorld = _world_for(map, hunter)
	var mgr: WildlifeManager = WildlifeManager.new()
	track(mgr)
	mgr.setup(world, map, hunter, contract, seed_value)
	for c: Critter in mgr.get_critters():
		c.set_process(false)
	return {"map": map, "hunter": hunter, "world": world, "mgr": mgr}


## One Critter placed by hand at `at` (a dry, free point of the synthetic map) with a recording visual.
func _solo(species: StringName, at: Vector2, hunter_at: Vector3 = Vector3(-100.0, 0.0, 100.0)) -> Dictionary:
	var map: MapRoot = _synthetic_map()
	var hunter: PT.StubHunter = _hunter(hunter_at)
	var world: PT.StubWorld = _world_for(map, hunter)
	var ground: WildlifeGround = WildlifeGround.new()
	ground.setup(map)
	var c: Critter = Critter.new()
	c.setup(1, species, world, ground, at, 99)
	track(c)
	c.set_process(false)
	var rec: Rec = Rec.new()
	c.add_child(rec)
	c._visual = rec
	return {"critter": c, "hunter": hunter, "rec": rec, "ground": ground, "map": map}


func _ticks(c: Critter, seconds: float) -> void:
	for i: int in int(seconds / DT):
		c.tick(DT)


func _hit(zone: HitZone) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = 30.0
	info.position = zone.global_position
	zone.receive_hit(info)


func _declared(map_id: StringName, index: int) -> Dictionary:
	return Data.get_contract(map_id, index).get("wildlife", {}) as Dictionary


# --- 1. The gate: no `wildlife`, no manager --------------------------------------------------------------------------

func test_a_contract_without_wildlife_builds_nothing() -> void:
	for contract: Dictionary in [{}, {"wildlife": {}}, {"wildlife": {"capybara": 0, "jabiru": 0}},
			{"wildlife": "no"}, {"wildlife": {"capybara": -3}}]:
		eq(WildlifeManager.declared_total(contract), 0, "sem fauna: %s" % str(contract))
	var map: MapRoot = _synthetic_map()
	var rig: Dictionary = _rig(map, {"hazards": {"caiman": 1}})
	var mgr: WildlifeManager = rig["mgr"]
	eq(mgr.is_active(), false, "o gerente fica inerte")
	eq(mgr.get_critter_ids().size(), 0, "e nao nasce bicho")
	eq(mgr.get_children().size(), 0, "nenhum no filho")


func test_mato_grosso_declares_no_wildlife() -> void:
	for i: int in Data.get_contract_count(&"mato_grosso"):
		eq(WildlifeManager.declared_total(Data.get_contract(&"mato_grosso", i)), 0, "Mato Grosso %d sem fauna" % i)
	for i: int in Data.get_contract_count(&"pantanal"):
		ok(WildlifeManager.declared_total(Data.get_contract(&"pantanal", i)) > 0, "Pantanal %d tem fauna" % i)


# --- 2. Counts and the cap ---------------------------------------------------------------------------------------------

func test_the_counts_born_match_each_pantanal_contract() -> void:
	var cap: int = int(_cfg().get("max_alive", 0))
	var map: MapRoot = _real_pantanal()
	if map == null:
		return
	for i: int in Data.get_contract_count(&"pantanal"):
		var declared: Dictionary = _declared(&"pantanal", i)
		var rig: Dictionary = _rig(map, {"wildlife": declared})
		var mgr: WildlifeManager = rig["mgr"]
		var got: Dictionary = {}
		for c: Critter in mgr.get_critters():
			got[c.species] = int(got.get(c.species, 0)) + 1
		for sp: Variant in declared.keys():
			eq(int(got.get(StringName(str(sp)), 0)), int(declared[sp]), "contrato %d: %s" % [i + 1, sp])
		ok(mgr.get_critter_ids().size() <= cap, "contrato %d: %d <= max_alive %d" % [i + 1, mgr.get_critter_ids().size(), cap])
		for c: Critter in mgr.get_critters():
			eq(c.get_hit_zone(&"head") != null and c.get_hit_zone(&"body") != null, true, "duas HitZone por bicho")
		mgr.queue_free()


func test_the_cap_is_hard_even_when_the_contract_asks_for_more() -> void:
	var cap: int = int(_cfg().get("max_alive", 0))
	var rig: Dictionary = _rig(_real_pantanal(), {"wildlife": {"capybara": 9, "jabiru": 9, "marsh_deer": 9}})
	var mgr: WildlifeManager = rig["mgr"]
	ok(mgr.get_critter_ids().size() <= cap, "%d vivos <= %d" % [mgr.get_critter_ids().size(), cap])
	ok(mgr.get_critter_ids().size() > 0, "e nasceu algum")
	# The ids are the manager's own, 1..N, in placement order, and answer the HuntWorld queries.
	var ids: PackedInt32Array = mgr.get_critter_ids()
	eq(ids[0], 1, "primeiro id e 1")
	ok(mgr.get_critter_position(ids[0]).is_finite(), "posicao valida")
	ne(mgr.get_critter_species(ids[0]), &"", "especie conhecida")
	eq(mgr.get_critter_position(999), Vector3.INF, "id inexistente: INF")
	eq(mgr.get_critter_species(999), &"", "id inexistente: vazio")


# --- 3. Where they are born ------------------------------------------------------------------------------------------------

func test_birth_is_dry_off_the_crops_far_from_the_hunter_and_from_each_other() -> void:
	var map: MapRoot = _real_pantanal()
	if map == null:
		return
	var spawn: Vector3 = map.get_player_spawn().global_position
	var anchor: Vector2 = Vector2(spawn.x, spawn.z)
	var from_hunter: float = float(_spawn_cfg().get("min_distance_from_hunter_m", 0.0))
	var between: float = float(_spawn_cfg().get("min_distance_between_m", 0.0))
	var margin: float = float(_spawn_cfg().get("water_edge_margin_m", 0.0))
	var declared: Dictionary = _declared(&"pantanal", 4)
	var seen: int = 0
	for s: int in SPAWN_SEEDS:
		var rig: Dictionary = _rig(map, {"wildlife": declared}, 1000 + s)
		var mgr: WildlifeManager = rig["mgr"]
		var ground: WildlifeGround = mgr.get_ground()
		var list: Array[Critter] = mgr.get_critters()
		for a: int in list.size():
			var c: Critter = list[a]
			seen += 1
			var h: Vector2 = c.get_home()
			ok(ground.is_dry(h.x, h.y), "seco (semente %d, %s)" % [s, c.species])
			for field: CropField in map.get_crop_fields():
				ok(not field.get_rect().has_point(h), "fora da lavoura")
			ok(h.distance_to(anchor) >= from_hunter, "a %.1f m do PlayerSpawn (>= %.0f)" % [h.distance_to(anchor), from_hunter])
			for b: int in range(a + 1, list.size()):
				ok(h.distance_to(list[b].get_home()) >= between, "a %.1f m do vizinho (>= %.0f)" % [h.distance_to(list[b].get_home()), between])
			if bool(Data.get_critter_def(c.species).get("water_edge", false)):
				ok(ground.distance_to_water(h.x, h.y) <= margin, "%s a %.1f m da borda (<= %.0f)" % [c.species, ground.distance_to_water(h.x, h.y), margin])
		mgr.queue_free()
	ok(seen >= SPAWN_SEEDS * 4, "foram examinados %d bichos" % seen)


func test_water_edge_species_live_closer_to_the_water_than_the_deer() -> void:
	var map: MapRoot = _real_pantanal()
	if map == null:
		return
	var margin: float = float(_spawn_cfg().get("water_edge_margin_m", 0.0))
	var near_sum: float = 0.0
	var near_n: int = 0
	var deer_sum: float = 0.0
	var deer_n: int = 0
	for s: int in SPAWN_SEEDS:
		var rig: Dictionary = _rig(map, {"wildlife": {"capybara": 2, "jabiru": 1, "marsh_deer": 3}}, 2000 + s)
		var mgr: WildlifeManager = rig["mgr"]
		for c: Critter in mgr.get_critters():
			var d: float = mgr.get_ground().distance_to_water(c.get_home().x, c.get_home().y)
			if c.species == Ids.WL_MARSH_DEER:
				deer_sum += d
				deer_n += 1
			else:
				near_sum += d
				near_n += 1
		mgr.queue_free()
	ok(near_n > 0 and deer_n > 0, "amostras: %d na agua, %d cervos" % [near_n, deer_n])
	if near_n == 0 or deer_n == 0:
		return
	ok(near_sum / float(near_n) <= margin, "capivara e tuiuiu: media %.1f m <= %.0f" % [near_sum / float(near_n), margin])
	ok(deer_sum / float(deer_n) > near_sum / float(near_n), "o cervo mora mais longe da agua (%.1f m contra %.1f m)" % [
		deer_sum / float(deer_n), near_sum / float(near_n)])
	ok(deer_sum / float(deer_n) > margin, "e fora da faixa de %.0f m (media %.1f)" % [margin, deer_sum / float(deer_n)])


# --- 4. The stroll ---------------------------------------------------------------------------------------------------------

func test_the_stroll_stays_inside_its_radius_on_dry_ground_and_actually_moves() -> void:
	var def: Dictionary = Data.get_critter_def(Ids.WL_CAPYBARA)
	var home: Vector2 = Vector2(0.0, -20.0)
	var rig: Dictionary = _solo(Ids.WL_CAPYBARA, home)
	var c: Critter = rig["critter"]
	var rec: Rec = rig["rec"]
	var ground: WildlifeGround = rig["ground"]
	var radius: float = float(def.get("wander_radius_m", 0.0))
	var walk: float = float(def.get("walk_speed_mps", 0.0))
	var states: Dictionary = {}
	var worst: float = 0.0
	var travelled: float = 0.0
	var last: Vector2 = c.get_xz()
	for i: int in int(300.0 / DT):
		c.tick(DT)
		states[c.get_state()] = true
		worst = maxf(worst, c.get_xz().distance_to(home))
		travelled += c.get_xz().distance_to(last)
		last = c.get_xz()
		if not ground.is_walkable(c.get_xz()):
			fail("saiu do chao andavel em %s" % str(c.get_xz()))
			break
	ok(worst <= radius + 1.0, "nunca passou de %.0f m da casa (%.1f)" % [radius, worst])
	ok(travelled > 10.0, "andou de verdade (%.1f m)" % travelled)
	ok(states.has(Critter.STATE_IDLE) and states.has(Critter.STATE_WALK), "alterna parada e caminhada")
	ok(not states.has(Critter.STATE_FLEE), "sem caçador por perto nao foge")
	ok(rec.max_speed > 0.0 and rec.max_speed <= walk * 1.05, "set_locomotion leva a velocidade real (max %.2f, andar %.2f)" % [rec.max_speed, walk])
	near(c.position.y, rig["map"].heightmap.get_height(c.get_xz().x, c.get_xz().y), 0.001, "Y = get_height")


func test_a_stroll_never_enters_the_water_or_the_crop() -> void:
	# Home on the bank of the corixo (z = 7), a crop 40 m away: the draw and the steps both refuse the wet and the planted.
	var rig: Dictionary = _solo(Ids.WL_JABIRU, Vector2(-10.0, 8.0))
	var c: Critter = rig["critter"]
	var ground: WildlifeGround = rig["ground"]
	var bad: int = 0
	for i: int in int(600.0 / DT):
		c.tick(DT)
		if not ground.is_dry(c.get_xz().x, c.get_xz().y) or ground.is_in_crop(c.get_xz().x, c.get_xz().y):
			bad += 1
	eq(bad, 0, "nenhum passo na agua nem na lavoura")


# --- 5. Startle ---------------------------------------------------------------------------------------------------------------

func test_the_hunter_inside_the_radius_startles_it_and_it_runs_away_then_goes_back_to_wandering() -> void:
	var def: Dictionary = Data.get_critter_def(Ids.WL_CAPYBARA)
	var radius: float = float(def.get("flee_radius_m", 0.0))
	var flee_s: float = float(def.get("flee_s", 0.0))
	var flee_speed: float = float(def.get("flee_speed_mps", 0.0))
	var at: Vector2 = Vector2(0.0, -20.0)
	var rig: Dictionary = _solo(Ids.WL_CAPYBARA, at, Vector3(at.x + radius + 4.0, 0.0, at.y))
	var c: Critter = rig["critter"]
	var rec: Rec = rig["rec"]
	var hunter: PT.StubHunter = rig["hunter"]
	_ticks(c, 20.0)
	ne(c.get_state(), Critter.STATE_FLEE, "a %.0f m (fora do raio de %.0f): passeia" % [radius + 4.0, radius])
	eq(rec.startles, 0, "sem susto")
	hunter.global_position = Vector3(c.get_xz().x + radius - 2.0, 0.0, c.get_xz().y)
	var before: float = c.get_xz().distance_to(Vector2(hunter.global_position.x, hunter.global_position.z))
	c.tick(DT)
	eq(c.get_state(), Critter.STATE_FLEE, "dentro do raio: foge")
	eq(rec.startles, 1, "play_startle uma vez")
	_ticks(c, 1.5)
	var gap: float = c.get_xz().distance_to(Vector2(hunter.global_position.x, hunter.global_position.z))
	ok(gap > before + 3.0, "corre para longe do caçador (%.1f m -> %.1f m)" % [before, gap])
	ok(rec.max_speed > float(def.get("walk_speed_mps", 0.0)) and rec.max_speed <= flee_speed * 1.05,
		"set_locomotion a velocidade de fuga (max %.2f, fuga %.2f)" % [rec.max_speed, flee_speed])
	ok(c.get_flee_left_s() > 0.0 and c.get_flee_left_s() < flee_s, "a fuga dura flee_s (%.1f s restam de %.1f)" % [c.get_flee_left_s(), flee_s])
	# The hunter goes away: when the flight ends it wanders again and is NOT gone.
	hunter.global_position = Vector3(-100.0, 0.0, 100.0)
	_ticks(c, flee_s + 1.0)
	ne(c.get_state(), Critter.STATE_FLEE, "passada a fuga, volta a passear")
	eq(c.was_shot(), false, "nao levou tiro")
	eq(c.has_departed(), false, "e nao saiu do mapa")
	eq(rec.startles, 1, "um susto so")


func test_a_hunter_that_stays_inside_the_radius_cannot_re_startle_it_in_a_loop() -> void:
	var cooldown: float = float(_cfg().get("startle_cooldown_s", 0.0))
	ok(cooldown > 0.0, "o intervalo vem de wildlife.json (%.1f s)" % cooldown)
	for species: StringName in [Ids.WL_CAPYBARA, Ids.WL_JABIRU, Ids.WL_MARSH_DEER]:
		var def: Dictionary = Data.get_critter_def(species)
		var flee_s: float = float(def.get("flee_s", 0.0))
		var at: Vector2 = Vector2(0.0, -20.0)
		var rig: Dictionary = _solo(species, at, Vector3(at.x + 3.0, 0.0, at.y))
		var c: Critter = rig["critter"]
		var rec: Rec = rig["rec"]
		var hunter: PT.StubHunter = rig["hunter"]
		var flee_started: Array[float] = []
		var flee_ended: Array[float] = []
		var was_fleeing: bool = false
		var t: float = 0.0
		for i: int in int(300.0 / DT):
			# The hunter keeps 3 m from it, whatever it does: the animal can never get out of the radius.
			hunter.global_position = Vector3(c.get_xz().x + 3.0, 0.0, c.get_xz().y)
			c.tick(DT)
			t += DT
			var fleeing: bool = c.get_state() == Critter.STATE_FLEE
			if fleeing and not was_fleeing:
				flee_started.append(t)
			elif was_fleeing and not fleeing:
				flee_ended.append(t)
			was_fleeing = fleeing
		ok(flee_started.size() >= 2, "%s: fugiu mais de uma vez (%d)" % [species, flee_started.size()])
		for k: int in range(1, flee_started.size()):
			ok(flee_started[k] - flee_ended[k - 1] >= cooldown - DT, "%s: %.2f s entre duas fugas (>= %.1f)" % [
				species, flee_started[k] - flee_ended[k - 1], cooldown])
		var most: int = int(300.0 / (flee_s + cooldown)) + 1
		ok(rec.startles <= most, "%s: %d sustos em 300 s (no maximo %d)" % [species, rec.startles, most])
		eq(rec.startles, flee_started.size(), "%s: um play_startle por fuga" % species)


func test_only_the_jabiru_loses_its_boxes_when_it_flees_and_gets_them_back_when_it_lands() -> void:
	var layer: int = Layers.BOAR_HITZONE
	for species: StringName in [Ids.WL_CAPYBARA, Ids.WL_JABIRU, Ids.WL_MARSH_DEER]:
		var def: Dictionary = Data.get_critter_def(species)
		var flying: bool = bool(def.get("flees_flying", false))
		var at: Vector2 = Vector2(0.0, -20.0)
		var rig: Dictionary = _solo(species, at, Vector3(at.x + 6.0, 0.0, at.y))
		var c: Critter = rig["critter"]
		var hunter: PT.StubHunter = rig["hunter"]
		eq(c.get_hit_zone(&"body").collision_layer, layer, "%s: caixa ligada antes do susto" % species)
		c.tick(DT)
		eq(c.get_state(), Critter.STATE_FLEE, "%s: assustado" % species)
		eq(flying, species == Ids.WL_JABIRU, "%s: so o tuiuiu foge voando (flees_flying)" % species)
		for zone: StringName in [&"head", &"body"]:
			eq(c.get_hit_zone(zone).collision_layer, 0 if flying else layer, "%s/%s durante a fuga" % [species, zone])
		hunter.global_position = Vector3(-100.0, 0.0, 100.0)
		_ticks(c, float(def.get("flee_s", 0.0)) + 1.0)
		ne(c.get_state(), Critter.STATE_FLEE, "%s: pousou/parou" % species)
		for zone: StringName in [&"head", &"body"]:
			eq(c.get_hit_zone(zone).collision_layer, layer, "%s/%s: caixa de volta ao ficar no chao" % [species, zone])


# --- 6. The shot ----------------------------------------------------------------------------------------------------------------

func test_a_hit_charges_the_fine_once_and_two_zones_of_the_same_shot_charge_one() -> void:
	var rig: Dictionary = _rig(_synthetic_map(), {"wildlife": {"marsh_deer": 1}})
	var mgr: WildlifeManager = rig["mgr"]
	eq(mgr.get_critter_ids().size(), 1, "um bicho")
	var c: Critter = mgr.get_critters()[0]
	var fines: Dictionary = record_signal(mgr.fine_charged)
	var boar_hits: Dictionary = record_signal(GameEvents.boar_hit)
	var killed: Dictionary = record_signal(GameEvents.boar_killed)
	# Head and body of the SAME shot, then the pellets that follow, then a later shot.
	_hit(c.get_hit_zone(&"head"))
	_hit(c.get_hit_zone(&"body"))
	_hit(c.get_hit_zone(&"body"))
	eq(int(fines["count"]), 1, "duas zonas no mesmo tiro: uma multa so")
	eq((fines["calls"] as Array)[0][0], Ids.WL_MARSH_DEER, "a multa diz a especie")
	eq((fines["calls"] as Array)[0][1], int(Data.get_critter_def(Ids.WL_MARSH_DEER).get("fine_money", -1)), "e o valor de wildlife.json")
	for zone: StringName in [&"head", &"body"]:
		eq(c.get_hit_zone(zone).collision_layer, 0, "zona %s desligada na hora" % zone)
	c.tick(DT)
	_hit(c.get_hit_zone(&"body"))
	eq(int(fines["count"]), 1, "um tiro seguinte tambem nao cobra")
	eq(int(boar_hits["count"]), 0, "o bicho nao e javali: nenhum boar_hit (nao conta acerto)")
	eq(int(killed["count"]), 0, "e nenhum abate")


func test_the_physics_boxes_are_hittable_and_a_later_pellet_goes_through() -> void:
	var rig: Dictionary = _rig(_synthetic_map(), {"wildlife": {"marsh_deer": 1}})
	var mgr: WildlifeManager = rig["mgr"]
	var c: Critter = mgr.get_critters()[0]
	await physics_frames(3)
	var space: PhysicsDirectSpaceState3D = host.get_viewport().world_3d.direct_space_state
	var body: HitZone = c.get_hit_zone(&"body")
	var from: Vector3 = body.global_position + Vector3(0.0, 4.0, 0.0)
	var none: Array[RID] = []
	var first: Dictionary = Hitscan.cast(space, from, Vector3.DOWN, 10.0, none)
	ok(not first.is_empty() and first["collider"] is HitZone, "o raio da arma acerta a HitZone do bicho")
	if first.is_empty() or not (first["collider"] is HitZone):
		return
	var fines: Dictionary = record_signal(mgr.fine_charged)
	_hit(first["collider"] as HitZone)
	# The second pellet of the same cartridge is resolved in the same frame: the zone is already off.
	var second: Dictionary = Hitscan.cast(space, from, Vector3.DOWN, 10.0, none)
	ok(second.is_empty() or not (second["collider"] is HitZone), "o chumbo seguinte, no mesmo quadro, atravessa")
	eq(int(fines["count"]), 1, "uma multa")


func test_a_shot_animal_flees_for_flee_s_and_then_leaves_the_map() -> void:
	var rig: Dictionary = _rig(_synthetic_map(), {"wildlife": {"marsh_deer": 1}})
	var mgr: WildlifeManager = rig["mgr"]
	var c: Critter = mgr.get_critters()[0]
	var id: int = c.critter_id
	var flee_s: float = float(Data.get_critter_def(Ids.WL_MARSH_DEER).get("flee_s", 0.0))
	var gone: Dictionary = record_signal(c.departed)
	var rec: Rec = Rec.new()
	c.add_child(rec)
	c._visual = rec
	var start: Vector2 = c.get_xz()
	_hit(c.get_hit_zone(&"body"))
	eq(c.get_state(), Critter.STATE_FLEE, "foge")
	eq(rec.hits, 1, "play_hit")
	eq(rec.startles, 1, "play_startle")
	eq(mgr.get_critter_ids().has(id), true, "ainda esta no mapa enquanto foge")
	eq(c.was_shot(), true, "marcado como atingido")
	_ticks(c, flee_s * 0.5)
	eq(mgr.get_critter_ids().has(id), true, "no meio da fuga continua listado")
	ok(c.get_xz().distance_to(start) > 5.0, "e correndo (%.1f m)" % c.get_xz().distance_to(start))
	_ticks(c, flee_s * 0.5 + 0.5)
	eq(int(gone["count"]), 1, "saiu uma vez")
	eq(mgr.get_critter_ids().has(id), false, "get_critter_ids deixa de listar")
	eq(mgr.get_critter_position(id), Vector3.INF, "e a posicao some")
	eq(mgr.get_critter(id), null, "o gerente solta o bicho")
	await frames(2)
	eq(is_instance_valid(c), false, "e o no sai da cena")
	eq(mgr.get_critter_ids().size(), 0, "nenhum bicho restou")


func test_a_flying_jabiru_cannot_be_hit_in_the_air() -> void:
	var rig: Dictionary = _solo(Ids.WL_JABIRU, Vector2(0.0, -20.0), Vector3(6.0, 0.0, -20.0))
	var c: Critter = rig["critter"]
	c.tick(DT)
	eq(c.get_state(), Critter.STATE_FLEE, "decolou")
	await physics_frames(3)
	var space: PhysicsDirectSpaceState3D = host.get_viewport().world_3d.direct_space_state
	var from: Vector3 = c.get_hit_zone(&"body").global_position + Vector3(0.0, 4.0, 0.0)
	var none: Array[RID] = []
	var hit: Dictionary = Hitscan.cast(space, from, Vector3.DOWN, 10.0, none)
	ok(hit.is_empty() or not (hit["collider"] is HitZone), "a caixa no chao sob o bicho no ar nao recebe tiro")


# --- 7. The seed of the wildlife never moves a hazard roll -------------------------------------------------------------

## Where the hazard manager puts the predators and the next stingray rolls, with or without wildlife built around it.
func _hazard_signature(with_wildlife: bool, seed_value: int) -> Array:
	var map: MapRoot = _real_pantanal()
	if map == null:
		return []
	var hunter: PT.StubHunter = _hunter(Vector3(-120.0, 0.0, -120.0))
	var world: PT.StubWorld = _world_for(map, hunter)
	if with_wildlife:
		var fauna: WildlifeManager = WildlifeManager.new()
		track(fauna)
		fauna.setup(world, map, hunter, {"wildlife": _declared(&"pantanal", 4)}, seed_value ^ HuntController.WILDLIFE_SEED_SALT)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	mgr.setup(world, map, hunter, Data.get_contract(&"pantanal", 4), seed_value ^ HuntController.HAZARD_SEED_SALT, true)
	mgr.set_physics_process(false)
	var sig: Array = []
	for p: Predator in mgr.get_predators():
		sig.append(p.get_xz())
	for i: int in 8:
		sig.append(mgr._rng.randf())
	return sig


func test_the_wildlife_seed_does_not_change_the_hazard_draws() -> void:
	ne(HuntController.WILDLIFE_SEED_SALT, HuntController.HAZARD_SEED_SALT, "sal proprio, diferente do dos perigos")
	for s: int in [12345, 1, 987654]:
		var alone: Array = _hazard_signature(false, s)
		var with_fauna: Array = _hazard_signature(true, s)
		ok(alone.size() > 8, "semente %d: o contrato 5 monta predadores (%d itens)" % [s, alone.size()])
		eq(with_fauna, alone, "semente %d: predadores e rolagens da arraia identicos com e sem fauna" % s)


func test_two_runs_of_the_same_seed_draw_the_same_animals() -> void:
	var map: MapRoot = _real_pantanal()
	if map == null:
		return
	var a: Array[Vector2] = []
	var b: Array[Vector2] = []
	for pass_index: int in 2:
		var rig: Dictionary = _rig(map, {"wildlife": _declared(&"pantanal", 4)}, 31337)
		var mgr: WildlifeManager = rig["mgr"]
		for c: Critter in mgr.get_critters():
			(a if pass_index == 0 else b).append(c.get_home())
		mgr.queue_free()
	ok(a.size() > 0, "nasceu fauna")
	eq(a, b, "a mesma semente sorteia os mesmos pontos")


# --- 8. Budget (R3, docs/arquitetura.md section 13.1) -------------------------------------------------------------------------

func _tris_of(node: Node) -> int:
	var total: int = 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		total += (node as MeshInstance3D).mesh.get_faces().size() / 3
	for child: Node in node.get_children():
		total += _tris_of(child)
	return total


func test_each_animal_fits_the_budget() -> void:
	var cap: int = int(_cfg().get("max_alive", 0))
	for species: StringName in [Ids.WL_CAPYBARA, Ids.WL_JABIRU, Ids.WL_MARSH_DEER]:
		var scene: PackedScene = need_scene(ScenePaths.critter_visual(species))
		if scene == null:
			continue
		var visual: Node = scene.instantiate()
		track(visual as Node3D)
		ok(visual is CritterVisualBase, "%s: visual e um CritterVisualBase" % species)
		var tris: int = _tris_of(visual)
		print("INFO orcamento: %s = %d tris" % [species, tris])
		ok(tris <= TRIS_BUDGET, "%s: %d tris <= %d" % [species, tris, TRIS_BUDGET])
		eq(CritterVisualBase.hit_zones(species).size(), ZONES_PER_ANIMAL, "%s: duas HitZone" % species)
	ok(cap * ZONES_PER_ANIMAL <= GLOBAL_HITZONE_BUDGET, "%d bichos x 2 HitZone = %d de %d do teto global" % [
		cap, cap * ZONES_PER_ANIMAL, GLOBAL_HITZONE_BUDGET])


func test_the_critter_uses_the_real_visual_not_the_fallback() -> void:
	var rig: Dictionary = _rig(_synthetic_map(), {"wildlife": {"marsh_deer": 1}})
	var c: Critter = (rig["mgr"] as WildlifeManager).get_critters()[0]
	var visual: Node = c.get_node_or_null(^"Visual")
	ok(visual != null and visual is CritterVisualBase, "tem Visual")
	if visual != null:
		var path: String = (visual.get_script() as Script).resource_path
		ok(path.begins_with(ScenePaths.FAUNA_DIR), "o visual e o do art-director: %s" % path)
