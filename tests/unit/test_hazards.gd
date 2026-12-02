extends "res://tests/lib/test_case.gd"
## Zone hazards of the Pantanal, F2 (docs/plano_pantanal.md sections 3, 4.2, 5.1): wading measured against the FEET
## (the footbridge is dry although the terrain under it is 1.27 m of water), the mud, the stingray roll, the wasps,
## and a Mato Grosso that stays untouched. The manager is driven tick by tick (no frames) over a stub hunter; the
## Player side (speed, sprint, stamina, noise, statuses, heal) runs on a real Player over the sandbox.

const TICK_S: float = 0.1
const MAP_SIZE_M: float = 256.0
const GRID: int = 129
const AMPLITUDE_M: float = 3.0
const SEED: int = 7
## Straight piece on z = 0 (so a point of the axis is easy to name), then a bend to the north-east.
var axis: PackedVector2Array = PackedVector2Array([Vector2(-40.0, 0.0), Vector2(20.0, 0.0), Vector2(60.0, 40.0)])
const NEST_AT: Vector2 = Vector2(50.0, 50.0)
const FAR_XZ: Vector2 = Vector2(-100.0, -100.0)
const SEED_A: int = 12345
const SEED_B: int = 777
const STING_SEARCH_TICKS: int = 6000
## Hunter that records what the manager does to it. Same hazard API as Player.
class StubHunter extends PlayerBase:
	var alive: bool = true
	var health: float = 100.0
	var damage_log: Array[float] = []
	var statuses: Dictionary = {}
	var state: Array = []
	var state_calls: int = 0
	var request: HuntRequest = null

	func is_alive() -> bool:
		return alive

	func get_health() -> float:
		return health

	func apply_damage(amount: float, _source_position: Vector3, _knockback_mps: float = 0.0) -> void:
		if not alive:
			return
		health -= amount
		damage_log.append(amount)

	func heal(amount: float) -> void:
		statuses[Ids.S_BLEEDING] = false
		health += amount

	func set_status(status: StringName, on: bool) -> void:
		statuses[status] = on

	func get_status(status: StringName) -> bool:
		return bool(statuses.get(status, false))

	func set_hazard_state(speed_mult: float, blocks_sprint: bool, stamina_drain_per_s: float, noise_radius_m: float,
			sway_mult: float) -> void:
		state = [speed_mult, blocks_sprint, stamina_drain_per_s, noise_radius_m, sway_mult]
		state_calls += 1

	func get_request() -> HuntRequest:
		return request

	func total_damage() -> float:
		var sum: float = 0.0
		for d: float in damage_log:
			sum += d
		return sum


## Sandbox that leaves room to check the hazard push on the real Player.
class HazardWorld extends SandboxWorld:
	pass


func _hz() -> Dictionary:
	return Data.get_hazards()


func _contract(stingray: bool, wasps: bool) -> Dictionary:
	return {"hazards": {"caiman": 0, "anaconda": 0, "stingray": stingray, "wasps": wasps}}


## MapRoot with a corixo (on the axis above), a round mud zone, a mud polyline and one nest; heightmap built, in the tree.
func _synthetic_map() -> MapRoot:
	var map: MapRoot = MapRoot.new()
	map.name = "TestMap"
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
	w.radius_m = 5.0
	w.depth_m = 1.6
	water.add_child(w)
	var mud: Node3D = Node3D.new()
	mud.name = "MudZones"
	map.add_child(mud)
	var round: HazardZone = HazardZone.new()
	round.name = "Round"
	round.position = Vector3(-80.0, 0.0, 60.0)
	round.radius_m = 6.0
	mud.add_child(round)
	var band: HazardZone = HazardZone.new()
	band.name = "Band"
	band.points = PackedVector2Array([Vector2(30.0, -60.0), Vector2(70.0, -60.0)])
	band.radius_m = 4.0
	mud.add_child(band)
	var spots: Node3D = Node3D.new()
	spots.name = "HazardSpots"
	map.add_child(spots)
	var nest: HazardSpot = HazardSpot.new()
	nest.name = "Nest"
	nest.kind = &"wasp_nest"
	nest.position = Vector3(NEST_AT.x, 0.0, NEST_AT.y)
	spots.add_child(nest)
	var snake: HazardSpot = HazardSpot.new()
	snake.name = "Snake"
	snake.kind = &"anaconda"
	snake.position = Vector3(-60.0, 0.0, -60.0)
	spots.add_child(snake)
	track(map)
	map.build_heightmap()
	return map


func _corixo(map: MapRoot) -> WaterBody:
	return map.get_water_bodies()[0]


## Level of the water surface of the synthetic corixo at (x, 0).
func _surface(map: MapRoot, x: float) -> float:
	return _corixo(map).get_rim_at(x, 0.0) - MapRoot.WATER_SURFACE_BELOW_RIM_M


func _rig(map: MapRoot, contract: Dictionary, seed_value: int = SEED_A) -> Dictionary:
	var hunter: StubHunter = StubHunter.new()
	track(hunter)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	var world: HuntWorld = HuntWorld.new()
	track(world)
	mgr.setup(world, map, hunter, contract, seed_value)
	mgr.set_physics_process(false)   # the tests drive the clock
	return {"hunter": hunter, "mgr": mgr}


## Moves the hunter 0.2 m back and forth along Z around `base` every tick, so each tick counts as walking, then ticks.
func _walk(mgr: HazardManager, hunter: StubHunter, base: Vector3, ticks: int) -> void:
	for i: int in ticks:
		hunter.global_position = base + Vector3(0.0, 0.0, 0.2 if i % 2 == 1 else 0.0)
		mgr.tick(TICK_S)


func _load_map(map_id: StringName) -> MapRoot:
	var scene: PackedScene = need_scene(ScenePaths.map_scene(map_id))
	if scene == null:
		return null
	var map: MapRoot = scene.instantiate() as MapRoot
	track(map)
	map.build_heightmap()
	map.build_props_and_water()
	return map


# --- 1. The footbridge (the trap of docs/plano_pantanal.md 4.2) -----------------------------------------------------

func test_footbridge_is_dry_and_the_channel_is_deep() -> void:
	var map: MapRoot = _load_map(&"pantanal")
	if map == null:
		return
	var corixo: WaterBody = null
	for w: WaterBody in map.get_water_bodies():
		if w.is_channel():
			corixo = w
	ok(corixo != null, "o Pantanal tem corixo")
	var bridge: PropSpawn = map.find_prop_spawn(&"footbridge")
	ok(bridge != null, "o Pantanal tem pinguela")
	if corixo == null or bridge == null:
		return
	var x: float = bridge.global_position.x
	var z: float = bridge.global_position.z
	# The terrain query (what get_water_depth_at is) says the point is under water: there is a channel below the deck.
	var world: HuntController = HuntController.new()
	world.heightmap = map.heightmap
	world.set("_water", map.get_water_bodies())
	ok(world.get_water_depth_at(x, z) > 1.0, "fixture: get_water_depth_at sobre a ponte = %.2f m (consulta de terreno)" % world.get_water_depth_at(x, z))
	world.free()
	var rig: Dictionary = _rig(map, Data.get_contract(&"pantanal", 2))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	ok(mgr.is_active(), "o contrato 3 do Pantanal declara perigos")
	var deck_y: float = corixo.get_rim_at(x, z)   # the top of the deck is level with the bank (height_offset_m -0.4)
	near(mgr.get_wade_depth_at(Vector3(x, deck_y, z)), 0.0, 0.0001, "pes no convés: 0 m de água")
	_walk(mgr, hunter, Vector3(x, deck_y, z), 4)
	ok(not hunter.get_status(Ids.S_WADING), "na pinguela o vau nao liga")
	ok(not hunter.get_status(Ids.S_MUD), "na pinguela o atoleiro nao liga (o chao esta 1,3 m abaixo)")
	near(float(hunter.state[0]), 1.0, 0.0001, "na pinguela a velocidade e a normal")
	eq(hunter.state[1], false, "na pinguela a corrida segue livre")
	# A point of the corixo away from the bridge, feet on the dug bed: deep wading.
	var at: Vector2 = corixo.axis_at_length(60.0)
	var bed: float = map.heightmap.get_height(at.x, at.y)
	var depth: float = mgr.get_wade_depth_at(Vector3(at.x, bed, at.y))
	ok(depth >= float(_hz()["wading"]["deep_depth_m"]), "no fundo do corixo: %.2f m de agua, vau fundo" % depth)
	_walk(mgr, hunter, Vector3(at.x, bed, at.y), 4)
	ok(hunter.get_status(Ids.S_WADING), "no corixo o vau liga")
	near(float(hunter.state[0]), float(_hz()["wading"]["deep_speed_mult"]), 0.0001, "vau fundo: velocidade")


# --- 2. Bands --------------------------------------------------------------------------------------------------------

func test_wading_bands_have_the_right_multipliers() -> void:
	var map: MapRoot = _synthetic_map()
	var rig: Dictionary = _rig(map, _contract(false, false))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	var wd: Dictionary = _hz()["wading"]
	var surface: float = _surface(map, 0.0)
	# Dry: above the waterline.
	_walk(mgr, hunter, Vector3(0.0, surface + 0.5, 0.0), 4)
	ok(not hunter.get_status(Ids.S_WADING), "seco: sem vau")
	near(float(hunter.state[0]), 1.0, 0.0001, "seco: velocidade 1")
	near(float(hunter.state[3]), 0.0, 0.0001, "seco: sem barulho extra")
	# Shallow.
	_walk(mgr, hunter, Vector3(0.0, surface - 0.2, 0.0), 4)
	ok(hunter.get_status(Ids.S_WADING), "raso: vau ligado")
	near(float(hunter.state[0]), float(wd["shallow_speed_mult"]), 0.0001, "raso: velocidade")
	eq(hunter.state[1], false, "raso: corre")
	near(float(hunter.state[2]), 0.0, 0.0001, "raso: sem dreno de folego")
	near(float(hunter.state[3]), float(wd["noise_radius_m"]), 0.0001, "raso: barulho da agua")
	near(float(hunter.state[4]), 1.0, 0.0001, "raso: mira firme")
	# Between the bands: the speed slides from the shallow to the deep multiplier.
	var mid: float = (float(wd["shallow_depth_m"]) + float(wd["deep_depth_m"])) * 0.5
	_walk(mgr, hunter, Vector3(0.0, surface - mid, 0.0), 4)
	near(float(hunter.state[0]), (float(wd["shallow_speed_mult"]) + float(wd["deep_speed_mult"])) * 0.5, 0.0001, "meio: velocidade interpolada")
	eq(hunter.state[1], false, "meio: ainda corre")
	# Deep.
	_walk(mgr, hunter, Vector3(0.0, surface - float(wd["deep_depth_m"]) - 0.2, 0.0), 4)
	ok(hunter.get_status(Ids.S_WADING), "fundo: vau ligado")
	near(float(hunter.state[0]), float(wd["deep_speed_mult"]), 0.0001, "fundo: velocidade")
	eq(hunter.state[1], bool(wd["deep_blocks_sprint"]), "fundo: corrida bloqueada")
	near(float(hunter.state[2]), float(wd["deep_stamina_drain_per_s"]), 0.0001, "fundo: dreno de folego")
	near(float(hunter.state[4]), float(wd["deep_sway_mult"]), 0.0001, "fundo: mira instavel")
	# Standing still in deep water: the drain and the noise stop (they are the cost of walking in it).
	hunter.global_position = Vector3(0.0, surface - float(wd["deep_depth_m"]) - 0.2, 0.0)
	mgr.tick(TICK_S)
	mgr.tick(TICK_S)
	near(float(hunter.state[2]), 0.0, 0.0001, "parado: sem dreno")
	near(float(hunter.state[3]), 0.0, 0.0001, "parado: sem barulho")
	near(float(hunter.state[0]), float(wd["deep_speed_mult"]), 0.0001, "parado: a velocidade segue valendo")
	# Back to dry land: everything clears.
	_walk(mgr, hunter, Vector3(0.0, surface + 0.5, 0.0), 4)
	ok(not hunter.get_status(Ids.S_WADING), "voltou a seco")
	near(float(hunter.state[0]), 1.0, 0.0001, "voltou a seco: velocidade 1")


func test_mud_and_water_combine_by_the_smallest_multiplier() -> void:
	# A hunter in deep water that is also in a mud zone is slowed by the smaller of the two, not by their product.
	var map: MapRoot = _synthetic_map()
	var mud: HazardZone = map.get_mud_zones()[0]
	mud.global_position = Vector3(0.0, 0.0, 0.0)   # the round zone now sits over the corixo
	var rig: Dictionary = _rig(map, _contract(false, false))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	var wd: Dictionary = _hz()["wading"]
	var md: Dictionary = _hz()["mud"]
	var bed: float = map.heightmap.get_height(0.0, 0.0)
	_walk(mgr, hunter, Vector3(0.0, bed, 0.0), 4)
	ok(hunter.get_status(Ids.S_WADING) and hunter.get_status(Ids.S_MUD), "agua funda e lama ao mesmo tempo")
	near(float(hunter.state[0]), minf(float(wd["deep_speed_mult"]), float(md["speed_mult"])), 0.0001, "menor multiplicador, nao o produto")
	near(float(hunter.state[2]), maxf(float(wd["deep_stamina_drain_per_s"]), float(md["stamina_drain_per_s"])), 0.0001, "maior dreno")
	near(float(hunter.state[3]), maxf(float(wd["noise_radius_m"]), float(md["noise_radius_m"])), 0.0001, "maior barulho")


# --- 3. Mud ----------------------------------------------------------------------------------------------------------

func test_mud_zones_of_the_pantanal() -> void:
	var map: MapRoot = _load_map(&"pantanal")
	if map == null:
		return
	var zones: Array[HazardZone] = map.get_mud_zones()
	eq(zones.size(), 2, "duas MudZones")
	var rig: Dictionary = _rig(map, Data.get_contract(&"pantanal", 2))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	for z: HazardZone in zones:
		var first: Vector2 = Vector2(z.global_position.x, z.global_position.z) + z.points[0]
		var last: Vector2 = Vector2(z.global_position.x, z.global_position.z) + z.points[z.points.size() - 1]
		ok(mgr.is_in_mud(first.x, first.y), "%s: primeiro vertice e lama" % z.name)
		ok(mgr.is_in_mud(last.x, last.y), "%s: ultimo vertice e lama" % z.name)
		var off: Vector2 = Vector2(first.x, first.y + z.radius_m - 0.5)
		ok(mgr.is_in_mud(off.x, off.y), "%s: dentro do raio" % z.name)
	ok(not mgr.is_in_mud(110.0, -110.0), "longe das duas: seco")
	ok(not mgr.is_in_mud(-110.0, 100.0), "longe das duas: seco (2)")
	# On the ground inside a zone: mud status, slow, no sprint, drain and noise while walking.
	var z0: HazardZone = zones[1]
	var p: Vector2 = Vector2(z0.global_position.x, z0.global_position.z) + z0.points[1]
	var ground: float = map.heightmap.get_height(p.x, p.y)
	var md: Dictionary = _hz()["mud"]
	_walk(mgr, hunter, Vector3(p.x, ground, p.y), 4)
	ok(hunter.get_status(Ids.S_MUD), "no atoleiro: status de lama")
	near(float(hunter.state[0]), float(md["speed_mult"]), 0.0001, "atoleiro: velocidade")
	eq(hunter.state[1], bool(md["blocks_sprint"]), "atoleiro: sem corrida")
	near(float(hunter.state[2]), float(md["stamina_drain_per_s"]), 0.0001, "atoleiro: dreno")
	near(float(hunter.state[3]), float(md["noise_radius_m"]), 0.0001, "atoleiro: barulho")
	# The same XZ with the feet 1 m above the ground (a deck, a hop): no mud.
	_walk(mgr, hunter, Vector3(p.x, ground + 1.0, p.y), 4)
	ok(not hunter.get_status(Ids.S_MUD), "pes acima do chao: sem lama")
	# Out of the zone: clears.
	_walk(mgr, hunter, Vector3(110.0, map.heightmap.get_height(110.0, -110.0), -110.0), 4)
	ok(not hunter.get_status(Ids.S_MUD), "fora da zona: sem lama")
	# The hunt exposes the same query through the manager.
	ok(map.get_hazard_spots(&"wasp_nest").size() == 3, "o mapa lista os 3 ninhos")
	ok(map.get_hazard_spots(&"anaconda").size() == 2, "o mapa lista as 2 sucuris")
	eq(map.get_hazard_spots(&"nope").size(), 0, "tipo desconhecido: vazio")


func test_wasp_nests_are_hung_in_every_pantanal_contract() -> void:
	var map: MapRoot = _load_map(&"pantanal")
	if map == null:
		return
	# 0.9.13: the prop carries its own dead snag, so it stands ON the ground and the nest hangs high inside the
	# asset (the flora is scattered at random, so there is no tree to hang it from).
	var nests: int = 0
	for c: Node in map.get_node(^"PropSpawns").get_children():
		var p: PropSpawn = c as PropSpawn
		if p != null and p.prop_id == &"wasp_nest":
			nests += 1
			eq(p.collision_size, Vector3.ZERO, "%s: sem colisor" % p.name)
			near(p.footprint_radius_m, 0.0, 0.0001, "%s: sem obstaculo" % p.name)
			near(p.height_offset_m, 0.0, 0.0001, "%s: o toco nasce no chao" % p.name)
			var ground: float = map.heightmap.get_height(p.global_position.x, p.global_position.z)
			near(p.global_position.y, ground, 0.01, "%s: assentado no terreno" % p.name)
	eq(nests, 3, "um ninho por HazardSpot wasp_nest")
	# The nest itself has to read from afar: the asset hangs it between 2 m and 4 m above its own origin.
	var prop: Node3D = AssetLoader.instantiate(ScenePaths.prop(&"wasp_nest")) as Node3D
	if prop == null:
		fail("cena do prop wasp_nest nao abriu")
		return
	track(prop)
	var top: float = -INF
	for n: Node in prop.find_children("*", "VisualInstance3D", true, false):
		var vi: VisualInstance3D = n as VisualInstance3D
		var local: Transform3D = prop.global_transform.affine_inverse() * vi.global_transform
		top = maxf(top, (local * vi.get_aabb()).end.y)
	ok(top > 2.0 and top < 4.5, "o ninho fica alto no proprio toco (topo em %.2f m)" % top)


func test_mato_grosso_has_no_hazards() -> void:
	var map: MapRoot = _load_map(&"mato_grosso")
	if map == null:
		return
	eq(map.get_mud_zones().size(), 0, "Mato Grosso nao tem MudZones")
	eq(map.get_hazard_spots(&"wasp_nest").size(), 0, "nem ninhos")
	eq(map.get_node(^"PropSpawns").get_children().filter(func(n: Node) -> bool: return (n as PropSpawn).prop_id == &"wasp_nest").size(), 0, "nem props de ninho")
	for ci: int in Data.get_contract_count(&"mato_grosso"):
		var contract: Dictionary = Data.get_contract(&"mato_grosso", ci)
		ok(not contract.has("hazards"), "contrato %d de Mato Grosso nao declara perigos" % ci)
		var rig: Dictionary = _rig(map, contract)
		var mgr: HazardManager = rig["mgr"]
		var hunter: StubHunter = rig["hunter"]
		ok(not mgr.is_active(), "contrato %d: gerente inerte" % ci)
		# Right in the middle of the pond: no status, no push, no damage.
		var pond: WaterBody = map.get_water_bodies()[0]
		var c: Vector2 = pond.center_xz()
		_walk(mgr, hunter, Vector3(c.x, map.heightmap.get_height(c.x, c.y), c.y), 30)
		eq(hunter.statuses.size(), 0, "contrato %d: nenhum status" % ci)
		eq(hunter.state_calls, 0, "contrato %d: nada empurrado ao cacador" % ci)
		near(hunter.total_damage(), 0.0, 0.0001, "contrato %d: nenhum dano" % ci)
		ok(not mgr.is_in_mud(c.x, c.y), "contrato %d: sem lama" % ci)


func test_every_pantanal_contract_declares_its_hazards() -> void:
	for ci: int in Data.get_contract_count(&"pantanal"):
		var h: Variant = Data.get_contract(&"pantanal", ci).get("hazards")
		ok(h is Dictionary and not (h as Dictionary).is_empty(), "contrato %d do Pantanal declara perigos" % ci)


## Predators a manager builds over `map` for the `hazards` block with run_predators on: totals, per kind, and homes.
func _predator_count(map: MapRoot, hazards: Dictionary, seed_value: int) -> Dictionary:
	var hunter: StubHunter = StubHunter.new()
	track(hunter)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	var world: HuntWorld = HuntWorld.new()
	track(world)
	mgr.setup(world, map, hunter, {"hazards": hazards}, seed_value, true)
	mgr.set_physics_process(false)
	var out: Dictionary = {"total": mgr.get_predators().size(), "caiman": 0, "anaconda": 0, "caiman_homes": [], "snake_homes": []}
	for p: Predator in mgr.get_predators():
		p.set_process(false)
		out[String(p.kind)] = int(out[String(p.kind)]) + 1
		(out["caiman_homes" if p.kind == Ids.H_CAIMAN else "snake_homes"] as Array).append(p.get_xz())
	return out


## F4: the anaconda of each Pantanal contract comes from the contract (0, 0, 1, 1, 1) and the contract 5 closes at the
## 4 predators the network budget allows (3 caimans + 1 anaconda).
func test_pantanal_contracts_build_the_declared_predators() -> void:
	var map: MapRoot = _load_map(&"pantanal")
	if map == null:
		return
	var expected_snakes: Array[int] = [0, 0, 1, 1, 1]
	eq(Data.get_contract_count(&"pantanal"), expected_snakes.size(), "o Pantanal tem 5 contratos")
	for ci: int in expected_snakes.size():
		var declared: Dictionary = Data.get_contract(&"pantanal", ci).get("hazards", {}) as Dictionary
		eq(int(declared.get("anaconda", -1)), expected_snakes[ci], "contrato %d declara %d sucuri(s)" % [ci + 1, expected_snakes[ci]])
		for seed_value: int in [SEED_A, SEED_B, 1, 99]:
			var built: Dictionary = _predator_count(map, declared, seed_value)
			eq(int(built["anaconda"]), expected_snakes[ci], "contrato %d, semente %d: %d sucuri(s)" % [ci + 1, seed_value, expected_snakes[ci]])
			eq(int(built["caiman"]), int(declared.get("caiman", 0)), "contrato %d, semente %d: jacares" % [ci + 1, seed_value])
			ok(int(built["total"]) <= NetCodec.MAX_PREDATORS_PER_HUNT, "contrato %d: no maximo %d predadores" % [ci + 1, NetCodec.MAX_PREDATORS_PER_HUNT])
	var last: Dictionary = _predator_count(map, Data.get_contract(&"pantanal", 4).get("hazards", {}) as Dictionary, SEED_A)
	eq(int(last["total"]), NetCodec.MAX_PREDATORS_PER_HUNT, "o contrato 5 fecha em 4 predadores: 3 jacares e 1 sucuri")


## F4, RNG order is contract: the caiman draw runs first and the anaconda after it, so adding an anaconda to a
## contract never moves a caiman, and the same seed gives the same snake.
func test_the_anaconda_draw_never_moves_a_caiman() -> void:
	var map: MapRoot = _load_map(&"pantanal")
	if map == null:
		return
	var spots: Array = []
	for at: Vector3 in map.get_hazard_spots(Ids.H_ANACONDA):
		spots.append(Vector2(at.x, at.z))
	for seed_value: int in [SEED_A, SEED_B, 1, 2, 3, 99]:
		var with_snake: Dictionary = _predator_count(map, {"caiman": 2, "anaconda": 1}, seed_value)
		var without: Dictionary = _predator_count(map, {"caiman": 2, "anaconda": 0}, seed_value)
		eq(with_snake["caiman_homes"], without["caiman_homes"], "semente %d: os mesmos jacares com e sem sucuri" % seed_value)
		eq((with_snake["snake_homes"] as Array).size(), 1, "semente %d: uma sucuri" % seed_value)
		ok(spots.has((with_snake["snake_homes"] as Array)[0]), "semente %d: a sucuri nasce num HazardSpot do mapa" % seed_value)
		var again: Dictionary = _predator_count(map, {"caiman": 2, "anaconda": 1}, seed_value)
		eq(again["snake_homes"], with_snake["snake_homes"], "semente %d: mesma semente, mesma sucuri" % seed_value)
	# Both spots are valid, and across seeds both get drawn (the draw is a real shuffle).
	var seen: Dictionary = {}
	for seed_value: int in 16:
		var built: Dictionary = _predator_count(map, {"caiman": 0, "anaconda": 1}, seed_value)
		seen[(built["snake_homes"] as Array)[0]] = true
	eq(seen.size(), 2, "as duas baias aparecem com sementes diferentes")


# --- 4. Stingray -----------------------------------------------------------------------------------------------------

## Ticks in the shallows until the first sting; returns the tick index, or -1.
func _first_sting(mgr: HazardManager, hunter: StubHunter, base: Vector3, limit: int) -> int:
	for i: int in limit:
		hunter.global_position = base + Vector3(0.0, 0.0, 0.2 if i % 2 == 1 else 0.0)
		mgr.tick(TICK_S)
		if hunter.get_status(Ids.S_BLEEDING):
			return i
	return -1


func test_stingray_roll_is_reproducible_and_respects_grace() -> void:
	var map: MapRoot = _synthetic_map()
	var sd: Dictionary = _hz()["stingray"]
	var shallow: Vector3 = Vector3(0.0, _surface(map, 0.0) - float(sd["max_depth_m"]) * 0.5, 0.0)
	var first: Array[int] = []
	for run: int in 2:
		var rig: Dictionary = _rig(map, _contract(true, false), SEED_A)
		first.append(_first_sting(rig["mgr"], rig["hunter"], shallow, STING_SEARCH_TICKS))
	ok(first[0] >= 0, "o ferrao acontece (tique %d)" % first[0])
	eq(first[0], first[1], "mesma semente, mesmo tique do ferrao")
	ok(float(first[0]) * TICK_S >= float(sd["grace_s"]) - 0.001, "nunca antes de grace_s (%.1f s)" % [float(first[0]) * TICK_S])
	# Another seed gives another roll stream (not asserted different: it may coincide), but it must also respect grace.
	var other: Dictionary = _rig(map, _contract(true, false), SEED_B)
	var other_tick: int = _first_sting(other["mgr"], other["hunter"], shallow, STING_SEARCH_TICKS)
	ok(other_tick >= 0 and float(other_tick) * TICK_S >= float(sd["grace_s"]) - 0.001, "outra semente tambem respeita a carencia")
	# set_roll_seed reseeds the same stream.
	var rig3: Dictionary = _rig(map, _contract(true, false), SEED_B)
	(rig3["mgr"] as HazardManager).set_roll_seed(SEED_A)
	eq(_first_sting(rig3["mgr"], rig3["hunter"], shallow, STING_SEARCH_TICKS), first[0], "set_roll_seed reproduz a sequencia")


func test_stingray_effect_cooldown_and_bleeding() -> void:
	var map: MapRoot = _synthetic_map()
	var sd: Dictionary = _hz()["stingray"]
	var shallow: Vector3 = Vector3(0.0, _surface(map, 0.0) - float(sd["max_depth_m"]) * 0.5, 0.0)
	var rig: Dictionary = _rig(map, _contract(true, false), SEED_A)
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	var warnings: Dictionary = record_signal(GameEvents.hazard_warning)
	var tick_i: int = _first_sting(mgr, hunter, shallow, STING_SEARCH_TICKS)
	ok(tick_i >= 0, "fixture: levou o ferrao")
	eq(int(warnings["count"]), 1, "aviso do ferrao")
	eq((warnings["calls"] as Array)[0][0], Ids.H_STINGRAY, "o aviso e de arraia")
	near(hunter.total_damage(), float(sd["damage"]), 0.0001, "o impacto do ferrao")
	near(mgr.get_bleed_left_s(), float(sd["bleed_s"]), 0.0001, "sangramento por bleed_s")
	# While bleeding the hunter is slower by bleed_speed_mult (on top of the water's).
	_walk(mgr, hunter, shallow, 2)
	near(float(hunter.state[0]), float(_hz()["wading"]["shallow_speed_mult"]) * float(sd["bleed_speed_mult"]), 0.0001, "sangrando: velocidade")
	# Out of the water the bleeding runs its course: bleed_per_s x bleed_s in total.
	var dry: Vector3 = Vector3(0.0, _surface(map, 0.0) + 1.0, 0.0)
	var ticks_to_end: int = int(ceil(float(sd["bleed_s"]) / TICK_S)) + 10
	_walk(mgr, hunter, dry, ticks_to_end)
	ok(not hunter.get_status(Ids.S_BLEEDING), "o sangramento acaba")
	near(hunter.total_damage(), float(sd["damage"]) + float(sd["bleed_per_s"]) * float(sd["bleed_s"]), 0.05, "ferrao + sangramento inteiro")
	# Cooldown: back in the water, stings are never closer than cooldown_s.
	var stings: Array[int] = []
	var seen: int = hunter.damage_log.size()
	for i: int in 3000:
		hunter.global_position = shallow + Vector3(0.0, 0.0, 0.2 if i % 2 == 1 else 0.0)
		mgr.tick(TICK_S)
		while seen < hunter.damage_log.size():
			if absf(hunter.damage_log[seen] - float(sd["damage"])) < 0.001:
				stings.append(i)
			seen += 1
	ok(stings.size() >= 2, "fixture: mais de um ferrao em 300 s (%d)" % stings.size())
	for k: int in range(1, stings.size()):
		ok(float(stings[k] - stings[k - 1]) * TICK_S >= float(sd["cooldown_s"]) - 0.001,
			"ferroes %d e %d separados por >= cooldown_s (%.1f s)" % [k - 1, k, float(stings[k] - stings[k - 1]) * TICK_S])


func test_stingray_needs_movement_shallow_water_and_the_contract_flag() -> void:
	var map: MapRoot = _synthetic_map()
	var sd: Dictionary = _hz()["stingray"]
	var surface: float = _surface(map, 0.0)
	# Standing still in the shallows: never.
	var rig: Dictionary = _rig(map, _contract(true, false), SEED_A)
	(rig["hunter"] as StubHunter).global_position = Vector3(0.0, surface - 0.2, 0.0)
	for i: int in STING_SEARCH_TICKS:
		(rig["mgr"] as HazardManager).tick(TICK_S)
	ok(not (rig["hunter"] as StubHunter).get_status(Ids.S_BLEEDING), "parado nao leva ferrao")
	# Deeper than max_depth_m: never (the stingray lives in the shallows).
	var rig2: Dictionary = _rig(map, _contract(true, false), SEED_A)
	var deep_base: Vector3 = Vector3(0.0, surface - float(sd["max_depth_m"]) - 0.3, 0.0)
	eq(_first_sting(rig2["mgr"], rig2["hunter"], deep_base, STING_SEARCH_TICKS), -1, "agua funda nao tem arraia")
	# Contract without the stingray: never.
	var rig3: Dictionary = _rig(map, _contract(false, true), SEED_A)
	var shallow: Vector3 = Vector3(0.0, surface - 0.2, 0.0)
	eq(_first_sting(rig3["mgr"], rig3["hunter"], shallow, STING_SEARCH_TICKS), -1, "contrato sem arraia")
	# Dry land: never.
	var rig4: Dictionary = _rig(map, _contract(true, true), SEED_A)
	eq(_first_sting(rig4["mgr"], rig4["hunter"], Vector3(0.0, surface + 1.0, 0.0), STING_SEARCH_TICKS), -1, "seco nao tem arraia")


func test_rubber_boots_halve_the_chance() -> void:
	var map: MapRoot = _synthetic_map()
	var sd: Dictionary = _hz()["stingray"]
	var item: Dictionary = Data.get_equipment(Ids.I_RUBBER_BOOTS)
	ok(not item.is_empty(), "a perneira existe em equipment.json")
	var expected: float = float(item.get("effect", {}).get("sting_chance_mult", sd["boots_chance_mult"]))
	near(expected, 0.5, 0.0001, "a perneira corta pela metade")
	var rig: Dictionary = _rig(map, _contract(true, false))
	near((rig["mgr"] as HazardManager).get_sting_chance_per_s(), float(sd["chance_per_s"]), 0.00001, "sem perneira: chance do dado")
	# The manager reads the loadout from the hunter's request.
	var hunter: StubHunter = StubHunter.new()
	hunter.request = HuntRequest.new()
	hunter.request.item_ids = [Ids.I_RUBBER_BOOTS]
	track(hunter)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	var world: HuntWorld = HuntWorld.new()
	track(world)
	mgr.setup(world, map, hunter, _contract(true, false), SEED_A)
	mgr.set_physics_process(false)
	near(mgr.get_sting_chance_per_s(), float(sd["chance_per_s"]) * expected, 0.00001, "com perneira no loadout: chance pela metade")
	mgr.set_boots(false)
	near(mgr.get_sting_chance_per_s(), float(sd["chance_per_s"]), 0.00001, "set_boots(false) volta ao normal")


func test_heal_closes_the_bleeding_and_cancels_the_count() -> void:
	var map: MapRoot = _synthetic_map()
	var sd: Dictionary = _hz()["stingray"]
	var shallow: Vector3 = Vector3(0.0, _surface(map, 0.0) - 0.2, 0.0)
	var rig: Dictionary = _rig(map, _contract(true, false), SEED_A)
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	ok(_first_sting(mgr, hunter, shallow, STING_SEARCH_TICKS) >= 0, "fixture: ferrao")
	var dry: Vector3 = Vector3(0.0, _surface(map, 0.0) + 1.0, 0.0)
	_walk(mgr, hunter, dry, 25)   # 2.5 s of bleeding
	var before: float = hunter.total_damage()
	hunter.heal(30.0)
	_walk(mgr, hunter, dry, 5)
	ok(not hunter.get_status(Ids.S_BLEEDING), "curar limpa o sangramento")
	near(mgr.get_bleed_left_s(), 0.0, 0.0001, "o gerente cancela a contagem")
	_walk(mgr, hunter, dry, int(float(sd["bleed_s"]) / TICK_S))
	near(hunter.total_damage(), before, 0.0001, "nenhum dano depois de curar")


# --- 5. Wasps --------------------------------------------------------------------------------------------------------

func _nest_xyz(map: MapRoot) -> Vector3:
	return map.get_hazard_spots(&"wasp_nest")[0]


func test_wasps_trigger_by_proximity_and_end_by_time() -> void:
	var map: MapRoot = _synthetic_map()
	var wd: Dictionary = _hz()["wasps"]
	var nest: Vector3 = _nest_xyz(map)
	var rig: Dictionary = _rig(map, _contract(false, true))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	var warnings: Dictionary = record_signal(GameEvents.hazard_warning)
	var far: Vector3 = Vector3(nest.x + float(wd["trigger_radius_m"]) + 3.0, nest.y, nest.z)
	_walk(mgr, hunter, far, 5)
	ok(not hunter.get_status(Ids.S_SWARMED), "fora do raio: sem enxame")
	eq(int(warnings["count"]), 0, "fora do raio: sem aviso")
	var near_nest: Vector3 = Vector3(nest.x + float(wd["trigger_radius_m"]) - 0.5, nest.y, nest.z)
	_walk(mgr, hunter, near_nest, 2)
	ok(hunter.get_status(Ids.S_SWARMED), "dentro do raio: enxame")
	eq(int(warnings["count"]), 1, "um aviso de marimbondo")
	eq((warnings["calls"] as Array)[0][0], Ids.H_WASPS, "o aviso e de marimbondo")
	near(((warnings["calls"] as Array)[0][1] as Vector3).x, nest.x, 0.001, "o aviso marca o ninho")
	near(float(hunter.state[4]), float(wd["sway_mult"]), 0.0001, "enxameado: mira instavel")
	var ticks: int = int(float(wd["duration_s"]) / TICK_S) + 12
	_walk(mgr, hunter, near_nest, ticks)
	ok(not hunter.get_status(Ids.S_SWARMED), "o enxame acaba por duration_s")
	near(hunter.total_damage(), float(wd["damage_per_s"]) * float(wd["duration_s"]), 0.05, "dano = damage_per_s x duration_s")
	# Still inside the radius: the nest does not fire again until the hunter has gone away.
	var settled: float = hunter.total_damage()
	_walk(mgr, hunter, near_nest, 150)
	ok(not hunter.get_status(Ids.S_SWARMED), "ficar parado no raio nao reabre o enxame")
	near(hunter.total_damage(), settled, 0.0001, "sem dano repetido")
	_walk(mgr, hunter, Vector3(nest.x + float(wd["escape_distance_m"]) + 5.0, nest.y, nest.z), 3)
	_walk(mgr, hunter, near_nest, 2)
	ok(hunter.get_status(Ids.S_SWARMED), "depois de se afastar o ninho dispara de novo")


func test_wasps_trigger_by_a_shot() -> void:
	var map: MapRoot = _synthetic_map()
	var wd: Dictionary = _hz()["wasps"]
	var nest: Vector3 = _nest_xyz(map)
	var rig: Dictionary = _rig(map, _contract(false, true))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	var stand: Vector3 = Vector3(nest.x + float(wd["trigger_radius_m"]) + 4.0, nest.y, nest.z)   # outside the trigger radius
	_walk(mgr, hunter, stand, 3)
	GameEvents.shot_fired.emit(&"rifle_308", Vector3(nest.x + float(wd["shot_radius_m"]) + 2.0, nest.y + 1.5, nest.z), Vector3.FORWARD, 60.0)
	ok(not hunter.get_status(Ids.S_SWARMED), "tiro longe do ninho nao acorda")
	GameEvents.shot_fired.emit(&"rifle_308", Vector3(nest.x + float(wd["shot_radius_m"]) - 0.5, nest.y + 1.5, nest.z), Vector3.FORWARD, 60.0)
	ok(hunter.get_status(Ids.S_SWARMED), "tiro a menos de shot_radius_m acorda o enxame")
	eq(mgr.get_swarm_nest(), 0, "o ninho que disparou")
	# A shot near a nest while the hunter is beyond the escape distance stirs nothing for him.
	var rig2: Dictionary = _rig(map, _contract(false, true))
	_walk(rig2["mgr"], rig2["hunter"], Vector3(nest.x + float(wd["escape_distance_m"]) + 10.0, nest.y, nest.z), 3)
	GameEvents.shot_fired.emit(&"rifle_308", nest, Vector3.FORWARD, 60.0)
	ok(not (rig2["hunter"] as StubHunter).get_status(Ids.S_SWARMED), "tiro de um aliado longe do cacador nao o enxameia")
	# A contract without wasps ignores the nests altogether.
	var rig3: Dictionary = _rig(map, _contract(true, false))
	_walk(rig3["mgr"], rig3["hunter"], Vector3(nest.x + 1.0, nest.y, nest.z), 3)
	GameEvents.shot_fired.emit(&"rifle_308", nest, Vector3.FORWARD, 60.0)
	ok(not (rig3["hunter"] as StubHunter).get_status(Ids.S_SWARMED), "contrato sem marimbondo: ninho inerte")


func test_wasps_end_early_when_the_hunter_runs() -> void:
	var map: MapRoot = _synthetic_map()
	var wd: Dictionary = _hz()["wasps"]
	var nest: Vector3 = _nest_xyz(map)
	var rig: Dictionary = _rig(map, _contract(false, true))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	_walk(mgr, hunter, Vector3(nest.x + 1.0, nest.y, nest.z), 2)
	ok(hunter.get_status(Ids.S_SWARMED), "fixture: enxameado")
	_walk(mgr, hunter, Vector3(nest.x + float(wd["escape_distance_m"]) - 1.0, nest.y, nest.z), 5)
	ok(hunter.get_status(Ids.S_SWARMED), "ainda dentro de escape_distance_m: segue enxameado")
	_walk(mgr, hunter, Vector3(nest.x + float(wd["escape_distance_m"]) + 1.0, nest.y, nest.z), 2)
	ok(not hunter.get_status(Ids.S_SWARMED), "passou de escape_distance_m: o enxame larga")
	ok(hunter.total_damage() < float(wd["damage_per_s"]) * float(wd["duration_s"]) - 1.0, "fugir poupa dano (%.1f)" % hunter.total_damage())
	eq(mgr.get_swarm_nest(), -1, "nenhum ninho ativo")


# --- 6. Inert without declared hazards -------------------------------------------------------------------------------

func test_without_a_hazards_block_nothing_happens() -> void:
	var map: MapRoot = _synthetic_map()
	var surface: float = _surface(map, 0.0)
	var nest: Vector3 = _nest_xyz(map)
	for contract: Dictionary in [{}, {"groups": []}, {"hazards": {}}]:
		var rig: Dictionary = _rig(map, contract)
		var mgr: HazardManager = rig["mgr"]
		var hunter: StubHunter = rig["hunter"]
		ok(not mgr.is_active(), "contrato %s: inerte" % str(contract))
		_walk(mgr, hunter, Vector3(0.0, surface - 1.0, 0.0), 30)   # deep water
		_walk(mgr, hunter, Vector3(nest.x + 1.0, nest.y, nest.z), 30)   # under the nest
		GameEvents.shot_fired.emit(&"rifle_308", nest, Vector3.FORWARD, 60.0)
		eq(hunter.statuses.size(), 0, "nenhum status")
		eq(hunter.state_calls, 0, "nada empurrado ao cacador")
		near(hunter.total_damage(), 0.0, 0.0001, "nenhum dano")
		ok(not mgr.is_in_mud(-80.0, 60.0), "is_in_mud falso mesmo sobre uma MudZone do mapa")


func test_a_dead_hunter_is_left_alone() -> void:
	var map: MapRoot = _synthetic_map()
	var surface: float = _surface(map, 0.0)
	var rig: Dictionary = _rig(map, _contract(true, true))
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	_walk(mgr, hunter, Vector3(0.0, surface - 1.0, 0.0), 4)
	ok(hunter.get_status(Ids.S_WADING), "fixture: vadeando")
	hunter.alive = false
	_walk(mgr, hunter, Vector3(0.0, surface - 1.0, 0.0), 4)
	ok(not hunter.get_status(Ids.S_WADING), "morto: os status se limpam")
	near(float(hunter.state[0]), 1.0, 0.0001, "morto: estado neutro")


# --- 7. R8: nothing kills from full health ---------------------------------------------------------------------------

func test_worst_f2_encounter_leaves_a_full_health_hunter_alive() -> void:
	var sd: Dictionary = _hz()["stingray"]
	var wd: Dictionary = _hz()["wasps"]
	var sting_encounter: float = float(sd["damage"]) + float(sd["bleed_per_s"]) * float(sd["bleed_s"])
	var wasp_encounter: float = float(wd["damage_per_s"]) * float(wd["duration_s"])
	var cap: float = 65.0   # docs/plano_pantanal.md R8: the damage ceiling of one whole encounter
	ok(sting_encounter <= cap, "ferrao + sangramento inteiro = %.1f <= %.0f" % [sting_encounter, cap])
	ok(wasp_encounter <= cap, "nuvem inteira = %.1f <= %.0f" % [wasp_encounter, cap])
	var max_health: float = float(Data.get_game().get("player", {}).get("max_health", 100.0))
	ok(sting_encounter + wasp_encounter < max_health, "a soma dos dois (%.1f) e menor que a vida cheia (%.0f)" % [sting_encounter + wasp_encounter, max_health])
	# And in motion: a sting, the bleeding to the end, then a full swarm.
	var map: MapRoot = _synthetic_map()
	var nest: Vector3 = _nest_xyz(map)
	var rig: Dictionary = _rig(map, _contract(true, true), SEED_A)
	var mgr: HazardManager = rig["mgr"]
	var hunter: StubHunter = rig["hunter"]
	var shallow: Vector3 = Vector3(0.0, _surface(map, 0.0) - 0.2, 0.0)
	ok(_first_sting(mgr, hunter, shallow, STING_SEARCH_TICKS) >= 0, "fixture: ferrao")
	var dry: Vector3 = Vector3(0.0, _surface(map, 0.0) + 1.0, 0.0)
	_walk(mgr, hunter, dry, int(float(sd["bleed_s"]) / TICK_S) + 10)
	_walk(mgr, hunter, Vector3(nest.x + 1.0, nest.y, nest.z), int(float(wd["duration_s"]) / TICK_S) + 12)
	ok(hunter.health > 0.0, "o pior encontro deixa o cacador vivo (%.1f de 100)" % hunter.health)
	near(hunter.total_damage(), sting_encounter + wasp_encounter, 0.1, "dano total medido = soma dos dados")


# --- 8. The Player side (real Player over the sandbox) ----------------------------------------------------------------

func _player_world() -> HazardWorld:
	var world: HazardWorld = HazardWorld.new()
	track(world)
	await frames(6)
	world.player.bot_set_enabled(true)
	Engine.time_scale = 1.0
	return world


func _cruise_speed(player: Player) -> float:
	player.bot_set_move(Vector2(0.0, 1.0), false)
	await physics_frames(20)
	var v: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.bot_set_move(Vector2.ZERO, false)
	await physics_frames(12)
	return v


func test_player_applies_the_pushed_hazard_state() -> void:
	var world: HazardWorld = await _player_world()
	var player: Player = world.player
	var normal: float = await _cruise_speed(player)
	ok(normal > 3.0, "fixture: velocidade normal %.2f m/s" % normal)
	player.set_hazard_state(0.5, true, 0.0, 0.0, 1.0)
	var slow: float = await _cruise_speed(player)
	near(slow / normal, 0.5, 0.05, "o multiplicador de zona vale na velocidade (%.2f / %.2f)" % [slow, normal])
	# Sprint blocked.
	player.set_hazard_state(1.0, true, 0.0, 0.0, 1.0)
	player.bot_set_move(Vector2(0.0, 1.0), true)
	await physics_frames(10)
	ok(not player.is_sprinting(), "corrida bloqueada pela zona")
	player.set_hazard_state(1.0, false, 0.0, 0.0, 1.0)
	await physics_frames(10)
	ok(player.is_sprinting(), "sem o bloqueio, corre")
	player.bot_set_move(Vector2.ZERO, false)
	await physics_frames(10)
	# Stamina drains while the zone says so, even walking.
	player.debug_set_stamina(100.0)
	player.set_hazard_state(1.0, true, 40.0, 0.0, 1.0)
	player.bot_set_move(Vector2(0.0, 1.0), false)
	await physics_frames(20)
	ok(player.get_stamina_frac() < 0.9, "o dreno da zona gasta folego andando (%.2f)" % player.get_stamina_frac())
	# Noise: the zone's radius when it is louder than the step, only while moving.
	player.set_hazard_state(1.0, false, 0.0, 40.0, 1.0)
	await physics_frames(10)
	ok(player.get_noise_radius() >= 40.0, "andando na agua: barulho da zona (%.1f)" % player.get_noise_radius())
	player.bot_set_move(Vector2.ZERO, false)
	await physics_frames(15)
	near(player.get_noise_radius(), 0.0, 0.0001, "parado: sem barulho")
	player.set_hazard_state(1.0, false, 0.0, 0.0, 1.0)


func test_player_statuses_emit_only_on_change_and_heal_clears_bleeding() -> void:
	var world: HazardWorld = await _player_world()
	var player: Player = world.player
	ok(not player.get_status(Ids.S_BLEEDING), "comeca sem status")
	var rec: Dictionary = record_signal(GameEvents.hunter_status_changed)
	player.set_status(Ids.S_BLEEDING, true)
	player.set_status(Ids.S_BLEEDING, true)
	eq(int(rec["count"]), 1, "ligar duas vezes emite uma vez")
	eq((rec["calls"] as Array)[0][1], Ids.S_BLEEDING, "o status")
	eq((rec["calls"] as Array)[0][2], true, "ligado")
	ok(player.get_status(Ids.S_BLEEDING), "get_status le a bandeira")
	player.apply_damage(30.0, Vector3.ZERO)
	player.heal(10.0)
	ok(not player.get_status(Ids.S_BLEEDING), "heal() limpa o sangramento")
	eq(int(rec["count"]), 2, "e emite o desligamento")
	eq((rec["calls"] as Array)[1][2], false, "desligado")
	player.heal(10.0)
	eq(int(rec["count"]), 2, "curar de novo nao emite")
	player.set_status(Ids.S_MUD, true)
	ok(player.get_status(Ids.S_MUD) and not player.get_status(Ids.S_WADING), "cada status e independente")
