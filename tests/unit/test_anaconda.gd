extends "res://tests/lib/test_case.gd"
## The anaconda of the Pantanal, F4 (docs/plano_pantanal.md sections 2, 4.3, 5.1 and R1/R2/R3/R8). It has no prey logic
## of its own: it is the F3 Predator driven by the data of "anaconda" (single_use, stalk_speed_mps 0,
## trigger_radius_m 1.8, retreat_s 999). What these tests pin down is the part that is NEW in F4:
##   - it is built from a HazardSpot and bound to the nearest water body within shore_margin_m (D1, D2);
##   - an "ambusher" goes back to resting, still armed, when it loses the target (D3.1), is never drawn under water
##     (D3.2) and drags towards the water axis (D3.3), and the caiman's drag still ends inside its own water;
##   - the warning comes at 6 m and the strike needs 1.8 m and a 0.5 s telegraph (D5);
##   - it is spent after one grab, and the whole encounter stays under the 65 damage ceiling (R8).
## The state machine is driven tick by tick with no frames, over the same stubs as test_predator.gd.

const PT: GDScript = preload("res://tests/unit/test_predator.gd")

const MAP_SIZE_M: float = 256.0
const GRID: int = 129
const AMPLITUDE_M: float = 3.0
const SEED: int = 7
const DT: float = 1.0 / 60.0
const TICKS_PER_S: int = 60
const SETTLE_FRAMES: int = 6
const CAP_TIME_SCALE: float = 6.0
const DAMAGE_CEILING: float = 65.0
## Straight corixo on z = 0, 5 m of radius: the water region is |z| <= 5 between x -40 and 20.
var axis: PackedVector2Array = PackedVector2Array([Vector2(-40.0, 0.0), Vector2(20.0, 0.0), Vector2(60.0, 40.0)])
## 2.5 m OUTSIDE the edge of the corixo (on the bank, like the Baia Seca spot).
const SNAKE_BANK: Vector3 = Vector3(-10.0, 0.0, 7.5)
## 0.4 m INSIDE the edge (like the Baia Grande spot).
const SNAKE_INSIDE: Vector3 = Vector3(-30.0, 0.0, 4.6)
## Nowhere near any water: must be dropped.
const SNAKE_DRY: Vector3 = Vector3(100.0, 0.0, 100.0)


func _def() -> Dictionary:
	return Data.get_predator_def(Ids.H_ANACONDA)


func _grab() -> Dictionary:
	return Data.get_hazards().get("grab", {}) as Dictionary


func _contract(caiman: int, anaconda: int) -> Dictionary:
	return {"hazards": {"caiman": caiman, "anaconda": anaconda, "stingray": false, "wasps": false}}


## MapRoot with the corixo above and one HazardSpot of anaconda per entry of `spots`, heightmap built, in the tree.
func _synthetic_map(spots: Array[Vector3]) -> MapRoot:
	var map: MapRoot = MapRoot.new()
	map.name = "AnacondaTestMap"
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
	var holder: Node3D = Node3D.new()
	holder.name = "HazardSpots"
	map.add_child(holder)
	var n: int = 0
	for at: Vector3 in spots:
		var spot: HazardSpot = HazardSpot.new()
		spot.name = "Snake%d" % n
		n += 1
		spot.kind = Ids.H_ANACONDA
		spot.position = at
		holder.add_child(spot)
	track(map)
	map.build_heightmap()
	return map


## A manager that builds predators over `map` for `contract`, with a stub hunter parked far away and dry.
func _rig(spots: Array[Vector3], contract: Dictionary, seed_value: int = SEED) -> Dictionary:
	var map: MapRoot = _synthetic_map(spots)
	var hunter: PT.StubHunter = PT.StubHunter.new()
	track(hunter)
	var world: PT.StubWorld = PT.StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	mgr.setup(world, map, hunter, contract, seed_value, true)
	mgr.set_physics_process(false)
	for p: Predator in mgr.get_predators():
		p.set_process(false)   # the tests drive the clock
	return {"map": map, "hunter": hunter, "world": world, "mgr": mgr}


## The one anaconda of a rig built from a single spot.
func _snake(spot: Vector3) -> Dictionary:
	var rig: Dictionary = _rig([spot] as Array[Vector3], _contract(0, 1))
	var mgr: HazardManager = rig["mgr"]
	var list: Array[Predator] = mgr.get_predators()
	rig["predator"] = list[0] if list.size() == 1 else null
	return rig


func _ticks(p: Predator, count: int) -> void:
	for i: int in count:
		p.tick(DT)


## Puts the hunter `dist` metres from the predator (on +X), dry.
func _park(hunter: PT.StubHunter, p: Predator, dist: float) -> void:
	hunter.global_position = Vector3(p.get_xz().x + dist, 0.0, p.get_xz().y)


# --- 1. Data -------------------------------------------------------------------------------------------------------

func test_anaconda_numbers_come_from_hazards_json() -> void:
	var def: Dictionary = _def()
	ok(not def.is_empty(), "data/hazards.json tem o predador anaconda")
	eq(bool(def.get("single_use", false)), true, "single_use")
	eq(float(def.get("stalk_speed_mps", -1.0)), 0.0, "nunca anda")
	eq(float(def.get("trigger_radius_m", 0.0)), 1.8, "so agarra a 1,8 m")
	eq(float(def.get("warn_radius_m", 0.0)), 6.0, "aviso a 6 m")
	eq(float(def.get("lunge_telegraph_s", 0.0)), 0.5, "telegrafa 0,5 s")
	eq(float(def.get("shore_margin_m", 0.0)), 6.0, "folga de margem")
	eq(float(def.get("lunge_damage", -1.0)), 0.0, "sem dano de investida")
	# R8: the whole encounter (no lunge damage + the longest hold) stays under the ceiling.
	var worst: float = float(def.get("lunge_damage", 0.0)) \
		+ float(def.get("hold_damage_per_s", 0.0)) * float(_grab().get("struggle_s", 0.0))
	near(worst, 36.0, 0.0001, "pior encontro so de debate: 6/s x 6 s")
	ok(worst <= DAMAGE_CEILING, "teto do encontro: %.1f <= %.1f" % [worst, DAMAGE_CEILING])


func test_each_species_has_its_own_sound_set() -> void:
	var caiman: Dictionary = Predator.SOUNDS[Ids.H_CAIMAN] as Dictionary
	var snake: Dictionary = Predator.SOUNDS[Ids.H_ANACONDA] as Dictionary
	eq(caiman[Predator.SOUND_HISS], &"caiman_hiss", "jacare: sibilo")
	eq(caiman[Predator.SOUND_BITE], &"caiman_bite", "jacare: mordida")
	eq(caiman[Predator.SOUND_DEATH], &"caiman_death", "jacare: morte")
	eq(snake[Predator.SOUND_HISS], &"snake_hiss", "sucuri: sibilo")
	eq(snake[Predator.SOUND_BITE], &"snake_bite", "sucuri: bote")
	eq(snake[Predator.SOUND_DEATH], &"snake_death", "sucuri: morte")


# --- 2. Built from a HazardSpot, bound to the nearest water (D1, D2) -------------------------------------------------

func test_the_manager_binds_each_spot_to_the_nearest_water_within_the_margin() -> void:
	var rig: Dictionary = _rig([SNAKE_BANK, SNAKE_INSIDE, SNAKE_DRY] as Array[Vector3], _contract(0, 3))
	var mgr: HazardManager = rig["mgr"]
	eq(mgr.get_predators().size(), 2, "o ponto sem agua na folga de 6 m foi descartado")
	var homes: Array[Vector2] = []
	for p: Predator in mgr.get_predators():
		eq(p.kind, Ids.H_ANACONDA, "tipo")
		eq(p.get_state(), Ids.PS_SUBMERGED, "nasce em repouso")
		homes.append(p.get_xz())
	ok(homes.has(Vector2(SNAKE_BANK.x, SNAKE_BANK.z)), "a sucuri da margem (fora da regiao d'agua) foi montada")
	ok(homes.has(Vector2(SNAKE_INSIDE.x, SNAKE_INSIDE.z)), "a sucuri de dentro da borda tambem")
	# is_inside_xz would have refused the bank spot: this is the whole reason for the margin lookup.
	var water: WaterBody = (rig["map"] as MapRoot).get_water_bodies()[0]
	ok(not water.is_inside_xz(SNAKE_BANK.x, SNAKE_BANK.z), "o ponto da margem esta mesmo fora da agua")


func test_a_spot_beyond_the_margin_is_not_built() -> void:
	# 5 m of radius + 6 m of margin = 11 m from the axis; 12 m is out.
	var rig: Dictionary = _rig([Vector3(-10.0, 0.0, 12.0)] as Array[Vector3], _contract(0, 1))
	eq((rig["mgr"] as HazardManager).get_predators().size(), 0, "a 12 m do eixo: sem agua para ela")
	rig = _rig([Vector3(-10.0, 0.0, 10.5)] as Array[Vector3], _contract(0, 1))
	eq((rig["mgr"] as HazardManager).get_predators().size(), 1, "a 10,5 m do eixo (5,5 m da borda): cabe")


func test_the_contract_count_caps_the_anaconda_and_zero_builds_none() -> void:
	var spots: Array[Vector3] = [SNAKE_BANK, SNAKE_INSIDE] as Array[Vector3]
	eq((_rig(spots, _contract(0, 1))["mgr"] as HazardManager).get_predators().size(), 1, "pede 1, monta 1")
	eq((_rig(spots, _contract(0, 0))["mgr"] as HazardManager).get_predators().size(), 0, "pede 0, monta 0")
	eq((_rig(spots, _contract(0, 5))["mgr"] as HazardManager).get_predators().size(), 2, "pede 5, so ha 2 pontos")


# --- 3. Warning, trigger radius and telegraph (D5) ---------------------------------------------------------------------

func test_the_warning_comes_inside_six_metres_and_never_hurts() -> void:
	var rig: Dictionary = _snake(SNAKE_BANK)
	var p: Predator = rig["predator"]
	var hunter: PT.StubHunter = rig["hunter"]
	var warnings: Dictionary = record_signal(GameEvents.hazard_warning)
	_park(hunter, p, 8.0)
	_ticks(p, 3 * TICKS_PER_S)
	eq(int(warnings["count"]), 0, "a 8 m (fora de warn_radius_m): nenhum aviso")
	_park(hunter, p, 5.0)
	_ticks(p, 3 * TICKS_PER_S)
	eq(int(warnings["count"]), 1, "a 5 m: o aviso sai uma vez so")
	eq((warnings["calls"] as Array)[0][0], Ids.H_ANACONDA, "o aviso e da sucuri")
	eq(hunter.total_damage(), 0.0, "o aviso vem antes de qualquer dano")
	eq(hunter.is_held(), false, "e ninguem foi agarrado")
	eq(p.get_state(), Ids.PS_STALK, "de olho, esperando")
	near(p.get_xz().distance_to(Vector2(SNAKE_BANK.x, SNAKE_BANK.z)), 0.0, 0.0001, "ela nunca sai do posto")


func test_it_grabs_only_inside_1_8_metres_and_telegraphs_half_a_second() -> void:
	var rig: Dictionary = _snake(SNAKE_BANK)
	var p: Predator = rig["predator"]
	var hunter: PT.StubHunter = rig["hunter"]
	var def: Dictionary = _def()
	# Just outside the trigger radius: it watches for ever and never strikes.
	_park(hunter, p, float(def.get("trigger_radius_m", 1.8)) + 0.2)
	_ticks(p, 10 * TICKS_PER_S)
	eq(hunter.is_held(), false, "a 2,0 m: nao agarra")
	ne(p.get_state(), Ids.PS_LUNGE, "nem chega a investir")
	# Inside it: a telegraph, then the grab.
	_park(hunter, p, float(def.get("trigger_radius_m", 1.8)) - 0.2)
	var lunge_tick: int = -1
	var hold_tick: int = -1
	for i: int in 5 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_LUNGE and lunge_tick < 0:
			lunge_tick = i
		if p.get_state() == Ids.PS_HOLD:
			hold_tick = i
			break
	ok(lunge_tick >= 0, "a 1,6 m: investe")
	ok(hold_tick > lunge_tick, "e agarra depois da telegrafia")
	var wait_s: float = float(hold_tick - lunge_tick) * DT
	var telegraph: float = float(def.get("lunge_telegraph_s", 0.5))
	ok(wait_s >= telegraph - 2.0 * DT and wait_s <= telegraph + 2.0 * DT,
		"telegrafia de %.2f s entre o bote e o agarrao (medido %.3f s)" % [telegraph, wait_s])
	eq(hunter.is_held(), true, "o cacador local entrou em preso")
	eq(hunter.source[0], Ids.H_ANACONDA, "os numeros da sucuri foram empurrados")
	eq(float(hunter.source[1]), float(def.get("hold_damage_per_s", 0.0)), "hold_damage_per_s")
	eq(float(hunter.source[4]), 0.0, "sem dano de investida: a sucuri aperta, nao morde")
	eq(hunter.total_damage(), 0.0, "o predador nunca aplica dano no cacador (R1)")


func test_it_is_spent_after_one_grab() -> void:
	var rig: Dictionary = _snake(SNAKE_BANK)
	var p: Predator = rig["predator"]
	var hunter: PT.StubHunter = rig["hunter"]
	_park(hunter, p, 1.0)
	for i: int in 5 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_HOLD:
			break
	eq(p.get_state(), Ids.PS_HOLD, "agarrou")
	eq(hunter.held_calls, 1, "uma chamada de set_held(true)")
	# The hunter frees itself and stays right there: the spot is resolved, it does not grab again.
	hunter.held = false
	hunter.statuses[Ids.S_HELD] = false
	_ticks(p, 2)
	eq(p.get_state(), Ids.PS_RETREAT, "solto: ela recolhe")
	eq(hunter.held_calls, 2, "set_held(true) no agarrao e set_held(false) ao soltar")
	_ticks(p, 30 * TICKS_PER_S)
	eq(hunter.held_calls, 2, "single_use: nao agarra de novo quem ficou ali (nenhum set_held a mais)")
	eq(hunter.is_held(), false, "e ninguem esta preso")
	ne(p.get_state(), Ids.PS_HOLD, "continua sem agarrar")
	eq(hunter.total_damage(), 0.0, "e nenhum dano no cacador pela mao dela")


# --- 4. D3.1: the ambusher that loses its target goes back to rest, still armed ---------------------------------------

func test_losing_the_target_rearms_instead_of_retreating() -> void:
	var rig: Dictionary = _snake(SNAKE_BANK)
	var p: Predator = rig["predator"]
	var hunter: PT.StubHunter = rig["hunter"]
	_park(hunter, p, 4.0)
	_ticks(p, 2 * TICKS_PER_S)
	eq(p.get_state(), Ids.PS_STALK, "de olho a 4 m")
	# Walks away, out of reach of the water altogether: it must NOT go to retreat (retreat_s is 999).
	hunter.global_position = Vector3(SNAKE_BANK.x, 0.0, 60.0)
	_ticks(p, 2)
	ne(p.get_state(), Ids.PS_RETREAT, "quem passou e foi embora nao a desarma")
	eq(p.get_state(), Ids.PS_SUBMERGED, "volta a descansar")
	_ticks(p, 5 * TICKS_PER_S)
	# Comes back, right on top of it: it is still armed.
	_park(hunter, p, 1.0)
	var grabbed: bool = false
	for i: int in 5 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_HOLD:
			grabbed = true
			break
	ok(grabbed, "e pega o cacador que voltar")
	eq(hunter.is_held(), true, "preso")


func test_a_dead_target_rearms_too() -> void:
	var rig: Dictionary = _snake(SNAKE_BANK)
	var p: Predator = rig["predator"]
	var hunter: PT.StubHunter = rig["hunter"]
	_park(hunter, p, 4.0)
	_ticks(p, 2 * TICKS_PER_S)
	eq(p.get_state(), Ids.PS_STALK, "de olho")
	hunter.alive = false
	_ticks(p, 2)
	eq(p.get_state(), Ids.PS_SUBMERGED, "alvo morto: descansa, nao recua")
	hunter.alive = true
	_park(hunter, p, 1.0)
	_ticks(p, 3 * TICKS_PER_S)
	eq(hunter.is_held(), true, "revivido e ao alcance: ela ainda esta armada")


func test_a_dodged_strike_rearms_too() -> void:
	var rig: Dictionary = _snake(SNAKE_BANK)
	var p: Predator = rig["predator"]
	var hunter: PT.StubHunter = rig["hunter"]
	_park(hunter, p, 1.5)
	for i: int in 5 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_LUNGE:
			break
	eq(p.get_state(), Ids.PS_LUNGE, "o bote comecou")
	# Steps out of the 1.8 m during the telegraph: the strike finds nothing.
	_park(hunter, p, 4.0)
	_ticks(p, int(1.5 * float(TICKS_PER_S)))   # the wind-up (0.5 s) and the dash window that follows it (0.5 s)
	eq(hunter.is_held(), false, "esquivou: nao agarrou")
	ne(p.get_state(), Ids.PS_RETREAT, "e ela nao foi para o recuo de 999 s")
	ne(p.get_state(), Ids.PS_HOLD, "nem esta segurando")
	# The hunter is dumb enough to go back: it strikes again.
	_park(hunter, p, 1.0)
	_ticks(p, 4 * TICKS_PER_S)
	eq(hunter.is_held(), true, "voltou: agarrado")


func test_the_caiman_still_retreats_when_it_loses_the_target() -> void:
	# The generalisation is about the ambusher only: nothing changes for the caiman (stalk_speed_mps 2.5).
	var map: MapRoot = _synthetic_map([] as Array[Vector3])
	var hunter: PT.StubHunter = PT.StubHunter.new()
	track(hunter)
	var world: PT.StubWorld = PT.StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	var water: WaterBody = map.get_water_bodies()[0]
	var p: Predator = Predator.new()
	p.setup(1, Ids.H_CAIMAN, world, water, Vector2(-10.0, 0.0))
	track(p)
	p.start()
	p.set_process(false)
	var surface: float = water.get_rim_at(0.0, 0.0) - MapRoot.WATER_SURFACE_BELOW_RIM_M
	hunter.global_position = Vector3(5.0, surface - 1.0, 0.0)
	var stalking: bool = false
	for i: int in 10 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_STALK:
			stalking = true
			break
	eq(stalking, true, "o jacare persegue")
	hunter.global_position = Vector3(-10.0, 2.0, 60.0)
	_ticks(p, 2)
	eq(p.get_state(), Ids.PS_RETREAT, "o jacare perde o alvo e recua, como na F3")


# --- 5. D3.2: an ambusher is never drawn under water ---------------------------------------------------------------------

func test_the_anaconda_is_never_submerged_but_the_caiman_still_is() -> void:
	var rig: Dictionary = _rig([SNAKE_BANK, SNAKE_INSIDE] as Array[Vector3], _contract(0, 2))
	var mgr: HazardManager = rig["mgr"]
	eq(mgr.get_predators().size(), 2, "as duas sucuris")
	for p: Predator in mgr.get_predators():
		for st: StringName in [Ids.PS_SUBMERGED, Ids.PS_BASKING, Ids.PS_STALK, Ids.PS_LUNGE, Ids.PS_HOLD,
				Ids.PS_RETREAT]:
			eq(p._submersion_for(st), Predator.SUB_LAND, "sucuri em %s (a %.2f m da agua): fora d'agua" % [
				st, p.distance_to_water()])
		eq(p._sub_shown, Predator.SUB_LAND, "e o visual recebeu 0 de submersao")
	# The one 0.4 m inside the region is the trap: the caiman rule would have drawn it fully submerged.
	var inside: Predator = null
	for p: Predator in mgr.get_predators():
		if p.get_xz().is_equal_approx(Vector2(SNAKE_INSIDE.x, SNAKE_INSIDE.z)):
			inside = p
	ok(inside != null, "achou a sucuri de dentro da borda")
	if inside != null:
		eq(inside.distance_to_water(), 0.0, "ela esta dentro da regiao d'agua")
	# The caiman keeps its rule.
	var map: MapRoot = rig["map"]
	var hunter: PT.StubHunter = rig["hunter"]
	var world: PT.StubWorld = rig["world"]
	var caiman: Predator = Predator.new()
	caiman.setup(9, Ids.H_CAIMAN, world, map.get_water_bodies()[0], Vector2(-10.0, 0.0))
	track(caiman)
	caiman.start()
	caiman.set_process(false)
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	eq(caiman._submersion_for(Ids.PS_SUBMERGED), Predator.SUB_SUBMERGED, "jacare em repouso continua submerso")
	eq(caiman._submersion_for(Ids.PS_BASKING), Predator.SUB_BASKING, "e tomando sol continua a meio corpo")


# --- 6. D3.3: the drag ends inside the water, the caiman's too ----------------------------------------------------------

## Ticks `seconds` of hold with a victim that never frees itself.
func _drag(p: Predator, hunter: PT.StubHunter, seconds: float) -> void:
	for i: int in int(seconds * float(TICKS_PER_S)):
		hunter.held = true   # the stub victim only frees itself when the test says so
		p.tick(DT)


func test_the_anaconda_drags_its_victim_into_the_water() -> void:
	for spot: Vector3 in [SNAKE_BANK, SNAKE_INSIDE]:
		var rig: Dictionary = _snake(spot)
		var p: Predator = rig["predator"]
		var hunter: PT.StubHunter = rig["hunter"]
		_park(hunter, p, 1.0)
		for i: int in 5 * TICKS_PER_S:
			p.tick(DT)
			if p.get_state() == Ids.PS_HOLD:
				break
		eq(p.get_state(), Ids.PS_HOLD, "agarrou")
		var start_d: float = p.distance_to_water()
		_drag(p, hunter, float(_grab().get("struggle_s", 6.0)))
		eq(p.get_state(), Ids.PS_HOLD, "segue segurando")
		eq(p.distance_to_water(), 0.0, "o arrasto termina DENTRO da agua (partiu a %.2f m da borda)" % start_d)
		ok(p.distance_to_water() <= float(_def().get("shore_margin_m", 6.0)), "e nunca passou da folga")


func test_the_real_anaconda_spots_of_the_pantanal_drag_into_their_water() -> void:
	var scene: PackedScene = need_scene(ScenePaths.map_scene(&"pantanal"))
	if scene == null:
		return
	var map: MapRoot = scene.instantiate() as MapRoot
	track(map)
	map.build_heightmap()
	var hunter: PT.StubHunter = PT.StubHunter.new()
	track(hunter)
	var world: PT.StubWorld = PT.StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	mgr.setup(world, map, hunter, _contract(0, 2), SEED, true)
	mgr.set_physics_process(false)
	eq(mgr.get_predators().size(), 2, "as duas sucuris reais do Pantanal viraram predador")
	for p: Predator in mgr.get_predators():
		p.set_process(false)
		var home: Vector2 = p.get_xz()
		_park(hunter, p, 1.0)
		for i: int in 5 * TICKS_PER_S:
			p.tick(DT)
			if p.get_state() == Ids.PS_HOLD:
				break
		eq(p.get_state(), Ids.PS_HOLD, "(%.0f, %.0f) agarrou" % [home.x, home.y])
		_drag(p, hunter, float(_grab().get("struggle_s", 6.0)))
		eq(p.distance_to_water(), 0.0, "(%.0f, %.0f): arrasto termina dentro da agua" % [home.x, home.y])
		hunter.held = false
		hunter.statuses[Ids.S_HELD] = false
		hunter.global_position = Vector3(-120.0, 0.0, -120.0)


func test_the_caiman_drag_still_ends_inside_its_own_water() -> void:
	var map: MapRoot = _synthetic_map([] as Array[Vector3])
	var water: WaterBody = map.get_water_bodies()[0]
	var hunter: PT.StubHunter = PT.StubHunter.new()
	track(hunter)
	var world: PT.StubWorld = PT.StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	var caiman_def: Dictionary = Data.get_predator_def(Ids.H_CAIMAN)
	for home: Vector2 in [Vector2(-10.0, 0.0), Vector2(0.0, 3.0), Vector2(-30.0, -4.0)]:
		hunter.held = false
		hunter.held_calls = 0
		hunter.statuses[Ids.S_HELD] = false
		var p: Predator = Predator.new()
		p.setup(1, Ids.H_CAIMAN, world, water, home)
		track(p)
		p.start()
		p.set_process(false)
		# Noticed in the water 12 m away (far enough that it stalks instead of lunging at once), then taken on the
		# bank, 1 m from the edge.
		var hx: float = home.x + 12.0
		var surface: float = water.get_rim_at(hx, 0.0) - MapRoot.WATER_SURFACE_BELOW_RIM_M
		hunter.global_position = Vector3(hx, surface - 1.0, 0.0)
		_ticks(p, int(float(caiman_def.get("notice_s", 2.0)) * TICKS_PER_S) + 30)
		for i: int in 30 * TICKS_PER_S:
			hunter.global_position = Vector3(hx, surface + 0.6, 6.0)
			p.tick(DT)
			if p.get_state() == Ids.PS_HOLD:
				break
		eq(p.get_state(), Ids.PS_HOLD, "o jacare de (%.0f, %.0f) prendeu" % [home.x, home.y])
		var worst: float = 0.0
		for i: int in int(float(_grab().get("struggle_s", 6.0)) * float(TICKS_PER_S)):
			hunter.held = true
			p.tick(DT)
			worst = maxf(worst, p.distance_to_water())
		eq(p.distance_to_water(), 0.0, "o arrasto do jacare termina dentro da agua")
		ok(worst <= float(caiman_def.get("shore_margin_m", 2.0)) + 0.001, "e nunca passa da folga dele (%.3f)" % worst)
		p.queue_free()


# --- 7. R8 on a real Player ---------------------------------------------------------------------------------------------

func test_a_whole_anaconda_encounter_costs_at_most_65() -> void:
	var world: PT.GrabWorld = PT.GrabWorld.new()
	world.knife = 1
	track(world)
	Engine.time_scale = 1.0
	await frames(SETTLE_FRAMES)
	var player: Player = world.player
	if player == null:
		return
	player.bot_set_enabled(true)
	var def: Dictionary = _def()
	var freed: Dictionary = record_signal(GameEvents.hunter_freed)
	var health0: float = player.get_health()
	player.set_held_source(Ids.H_ANACONDA, float(def.get("hold_damage_per_s", 0.0)),
		float(def.get("drag_speed_mps", 0.0)), float(def.get("trigger_radius_m", 0.0)),
		float(def.get("lunge_damage", 0.0)))
	player.set_held(true, player.global_position + Vector3(0.0, 0.0, -1.5))
	eq(player.is_held(), true, "preso")
	Engine.time_scale = CAP_TIME_SCALE
	var guard: int = int(float(_grab().get("struggle_s", 6.0)) * 60.0) + 240
	while player.is_held() and guard > 0:
		await frames(1)
		guard -= 1
	Engine.time_scale = 1.0
	ok(not player.is_held(), "soltou-se de se debater em grab.struggle_s")
	await frames(2)
	var lost: float = health0 - player.get_health()
	ok(lost > 0.0, "o aperto doeu (%.1f)" % lost)
	ok(lost <= DAMAGE_CEILING, "encontro inteiro so de debate custou %.1f (teto %.1f)" % [lost, DAMAGE_CEILING])
	ok(lost <= 36.0 + 1.0, "e dentro do que os dados prometem: 6/s x 6 s = 36 (custou %.1f)" % lost)
	ok(player.is_alive(), "nenhum perigo mata de vida cheia (R8)")
	ok(int(freed["count"]) >= 1, "hunter_freed emitido na soltura")
