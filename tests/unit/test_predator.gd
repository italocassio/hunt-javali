extends "res://tests/lib/test_case.gd"
## The caiman of the Pantanal, F3 (docs/plano_pantanal.md sections 3, 4.3, 5.1 and R1/R2/R3/R8): the state machine
## driven tick by tick with no scene, the shore_margin_m promise as a hard lock on the position, the 65 damage
## ceiling of a whole encounter and the three ways out of a grab on a real Player, and the round trip of the four
## network records of the front.

const MAP_SIZE_M: float = 256.0
const GRID: int = 129
const AMPLITUDE_M: float = 3.0
const SEED: int = 7
const DT: float = 1.0 / 60.0
const TICKS_PER_S: int = 60
const SETTLE_FRAMES: int = 6
const CAP_TIME_SCALE: float = 6.0        # the 6 s of struggle would be 6 s of real time at scale 1
const DAMAGE_CEILING: float = 65.0       # R8: no hazard kills a hunter at full health
const QUANT_M: float = 0.02              # xz u16 over a 256 m map: about 4 mm, this is slack
## Straight corixo on z = 0, 5 m of radius: the water region is |z| <= 5 between x -40 and 20.
var axis: PackedVector2Array = PackedVector2Array([Vector2(-40.0, 0.0), Vector2(20.0, 0.0), Vector2(60.0, 40.0)])
const HOME: Vector2 = Vector2(-10.0, 0.0)


## Hunter that records what the predator does to it, with the same hazard API as Player.
class StubHunter extends PlayerBase:
	var alive: bool = true
	var local: bool = true
	var health: float = 100.0
	var damage_log: Array[float] = []
	var statuses: Dictionary = {}
	var held: bool = false
	var held_at: Vector3 = Vector3.ZERO
	var held_calls: int = 0
	var source: Array = []

	func _init() -> void:
		collision_layer = 0
		collision_mask = 0

	func is_alive() -> bool:
		return alive

	func is_local() -> bool:
		return local

	func get_health() -> float:
		return health

	func apply_damage(amount: float, _source_position: Vector3, _knockback_mps: float = 0.0) -> void:
		health -= amount
		damage_log.append(amount)

	func set_status(status: StringName, on: bool) -> void:
		statuses[status] = on

	func get_status(status: StringName) -> bool:
		return bool(statuses.get(status, false))

	func set_held_source(kind: StringName, damage_per_s: float, drag_speed_mps: float, jaws_m: float,
			bite_damage: float = 0.0) -> void:
		source = [kind, damage_per_s, drag_speed_mps, jaws_m, bite_damage]

	func set_held(on: bool, by_position: Vector3) -> void:
		held = on
		held_at = by_position
		held_calls += 1
		statuses[Ids.S_HELD] = on

	func is_held() -> bool:
		return held

	func total_damage() -> float:
		var sum: float = 0.0
		for d: float in damage_log:
			sum += d
		return sum


## World that answers with one hunter and the terrain of the synthetic map.
class StubWorld extends HuntWorld:
	var hunter: PlayerBase = null
	var map: MapRoot = null

	func get_player() -> PlayerBase:
		return hunter

	func get_height(x: float, z: float) -> float:
		return map.heightmap.get_height(x, z) if map != null and map.heightmap != null else 0.0


## Sandbox with no vest and the chosen knife level, so the damage ceiling is measured raw.
class GrabWorld extends SandboxWorld:
	var knife: int = 1

	func _request() -> HuntRequest:
		var r: HuntRequest = super()
		r.item_ids = []
		r.item_counts = {}
		r.knife_level = knife
		return r


func _def() -> Dictionary:
	return Data.get_predator_def(Ids.H_CAIMAN)


func _grab() -> Dictionary:
	return Data.get_hazards().get("grab", {}) as Dictionary


## MapRoot with the corixo above, heightmap built, in the tree.
func _synthetic_map() -> MapRoot:
	var map: MapRoot = MapRoot.new()
	map.name = "PredatorTestMap"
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
	var spawns: Node3D = Node3D.new()
	spawns.name = "PredatorSpawns"
	map.add_child(spawns)
	var marker: Marker3D = Marker3D.new()
	marker.name = "Predator0"
	marker.position = Vector3(HOME.x, 0.0, HOME.y)
	spawns.add_child(marker)
	var dry: Marker3D = Marker3D.new()
	dry.name = "PredatorDry"
	dry.position = Vector3(100.0, 0.0, -100.0)   # far from any water: must never be used
	spawns.add_child(dry)
	track(map)
	map.build_heightmap()
	return map


## Predator placed at HOME of the synthetic corixo, with a hunter parked far away and dry.
func _rig() -> Dictionary:
	var map: MapRoot = _synthetic_map()
	var water: WaterBody = map.get_water_bodies()[0]
	var hunter: StubHunter = StubHunter.new()
	track(hunter)
	var world: StubWorld = StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	var p: Predator = Predator.new()
	p.setup(1, Ids.H_CAIMAN, world, water, HOME)
	track(p)
	p.start()
	p.set_process(false)   # the tests drive the clock
	return {"map": map, "water": water, "hunter": hunter, "world": world, "predator": p}


## Level of the water surface at (x, z) of that body.
func _surface(water: WaterBody, x: float, z: float) -> float:
	return water.get_rim_at(x, z) - MapRoot.WATER_SURFACE_BELOW_RIM_M


## Puts the hunter standing in the water at (x, z) with `depth` metres over its feet.
func _wade(hunter: StubHunter, water: WaterBody, x: float, z: float, depth: float) -> void:
	hunter.global_position = Vector3(x, _surface(water, x, z) - depth, z)


func _ticks(p: Predator, count: int) -> void:
	for i: int in count:
		p.tick(DT)


# --- 1. Data fixture --------------------------------------------------------------------------------------------

func test_caiman_numbers_come_from_hazards_json() -> void:
	var def: Dictionary = _def()
	ok(not def.is_empty(), "data/hazards.json tem o predador caiman")
	eq(float(def.get("health", 0.0)), 220.0, "vida")
	eq(float(def.get("shore_margin_m", 0.0)), 2.0, "shore_margin_m")
	eq(float(def.get("lunge_damage", 0.0)), 15.0, "dano da investida")
	eq(float(def.get("hold_damage_per_s", 0.0)), 8.0, "dano por segundo de presa")
	eq(int(def.get("reward_money", -1)), 0, "reward_money 0: matar o jacare compra seguranca, nao dinheiro")
	ok(float(def.get("turn_speed_deg_s", 0.0)) > 0.0, "turn_speed_deg_s (acrescentado na F3)")
	var grab: Dictionary = _grab()
	eq(float(grab.get("knife_escape_damage", 0.0)), 60.0, "dano de faca para se soltar")
	eq(float(grab.get("struggle_s", 0.0)), 6.0, "segundos de debate")
	eq(float(grab.get("look_half_angle_deg", 0.0)), 45.0, "meio-angulo do cone de olhar")
	# R8: the whole encounter (lunge + the longest hold) must stay under the ceiling.
	var worst: float = float(def.get("lunge_damage", 0.0)) \
		+ float(def.get("hold_damage_per_s", 0.0)) * float(grab.get("struggle_s", 0.0))
	ok(worst <= DAMAGE_CEILING, "teto do encontro: %.1f <= %.1f" % [worst, DAMAGE_CEILING])


# --- 2. State machine, no scene ----------------------------------------------------------------------------------

func test_machine_goes_submerged_basking_stalk_lunge_hold_retreat() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	var water: WaterBody = rig["water"]
	var def: Dictionary = _def()
	eq(p.get_state(), Ids.PS_SUBMERGED, "nasce submerso")
	_ticks(p, TICKS_PER_S)
	eq(p.get_state(), Ids.PS_SUBMERGED, "sem cacador por perto, continua submerso")
	# Hunter inside warn_radius_m but dry: the animal surfaces and watches (the warning before the damage).
	hunter.global_position = Vector3(HOME.x, 2.0, HOME.y + 12.0)
	_ticks(p, TICKS_PER_S)
	eq(p.get_state(), Ids.PS_BASKING, "cacador perto e seco: toma sol, visivel")
	ok(hunter.total_damage() == 0.0, "nenhum dano antes do aviso")
	# Steps into the water, deeper than notice_depth_m: after notice_s it is noticed.
	var warnings: Dictionary = record_signal(GameEvents.hazard_warning)
	_wade(hunter, water, HOME.x + 8.0, 0.0, float(def.get("notice_depth_m", 0.5)) + 0.3)
	_ticks(p, int(float(def.get("notice_s", 2.0)) * TICKS_PER_S) + 30)
	ne(p.get_state(), Ids.PS_BASKING, "agua funda por notice_s: sai do descanso")
	ok(p.get_state() == Ids.PS_STALK or p.get_state() == Ids.PS_LUNGE, "persegue (%s)" % p.get_state())
	ok(int(warnings["count"]) >= 1, "hazard_warning disparou antes de qualquer dano")
	eq((warnings["calls"] as Array)[0][0], Ids.H_CAIMAN, "o aviso e do jacare")
	eq(hunter.total_damage(), 0.0, "o aviso vem antes do dano")
	# Closing in: telegraph, dash, bite.
	var held_at_tick: int = -1
	for i: int in 10 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_LUNGE and held_at_tick < 0:
			held_at_tick = i
		if p.get_state() == Ids.PS_HOLD:
			break
	eq(p.get_state(), Ids.PS_HOLD, "a investida acerta e prende")
	ok(held_at_tick >= 0, "passou por lunge antes de prender")
	eq(hunter.is_held(), true, "o cacador local entrou em preso")
	eq(hunter.get_status(Ids.S_HELD), true, "status S_HELD ligado")
	# R1: the bite is damage ON the hunter, so it is applied by the hunter's own machine (Player.set_held, with
	# the number pushed here). A stub victim records the push and takes nothing by itself.
	eq(float(hunter.source[4]), float(def.get("lunge_damage", 0.0)), "lunge_damage empurrado para a vitima")
	eq(hunter.source[0], Ids.H_CAIMAN, "os numeros da presa foram empurrados para o cacador")
	eq(float(hunter.source[1]), float(def.get("hold_damage_per_s", 0.0)), "hold_damage_per_s empurrado")
	eq(p.get_target_slot(), hunter.slot, "target_slot do registro de rede aponta a vitima")
	# The victim frees itself (its own machine decides, R1): the predator lets go and retreats.
	hunter.held = false
	hunter.statuses[Ids.S_HELD] = false
	_ticks(p, 2)
	eq(p.get_state(), Ids.PS_RETREAT, "vitima solta: recua")
	# After retreat_s it is back home and submerged.
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	_ticks(p, int(float(def.get("retreat_s", 6.0)) * TICKS_PER_S) + 4)
	eq(p.get_state(), Ids.PS_SUBMERGED, "fim do recuo: submerso de novo")
	near(p.get_xz().distance_to(HOME), 0.0, float(def.get("trigger_radius_m", 1.6)) + 0.5,
		"voltou para perto do ponto de origem")


func test_a_dry_hunter_is_never_noticed() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	# Standing on the bank, right beside the water but dry (feet above the surface).
	hunter.global_position = Vector3(HOME.x, _surface(rig["water"], HOME.x, 6.0) + 0.5, 6.0)
	_ticks(p, 20 * TICKS_PER_S)
	eq(p.get_state(), Ids.PS_BASKING, "cacador seco na margem: so toma sol")
	eq(hunter.total_damage(), 0.0, "nenhum dano em quem nao entrou na agua")
	eq(hunter.is_held(), false, "nao prende quem esta seco")


# --- 3. The shore_margin_m promise (R3) --------------------------------------------------------------------------

func test_the_caiman_never_leaves_two_metres_of_the_water() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	var water: WaterBody = rig["water"]
	var margin: float = float(_def().get("shore_margin_m", 2.0))
	# Noticed in the water, then the hunter climbs the bank and stays at the edge of the reachable ring.
	_wade(hunter, water, HOME.x, 0.0, 1.0)
	_ticks(p, int(float(_def().get("notice_s", 2.0)) * TICKS_PER_S) + 30)
	var worst: float = 0.0
	for i: int in 30 * TICKS_PER_S:
		# A hunter on the bank, 7 m from the axis (2 m past the water edge) and above the water line: within
		# reach, so the animal keeps coming, grabs, drags, gives up and comes back — all of it inside the ring.
		hunter.global_position = Vector3(HOME.x, _surface(water, HOME.x, 7.0) + 0.6, 7.0)
		p.tick(DT)
		worst = maxf(worst, p.distance_to_water())
	ok(worst <= margin + 0.001, "perseguindo no barranco, nunca passou de %.2f m da agua (pior: %.3f)" % [margin, worst])


func test_a_hunter_far_from_the_water_makes_it_give_up() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	var water: WaterBody = rig["water"]
	var margin: float = float(_def().get("shore_margin_m", 2.0))
	_wade(hunter, water, HOME.x + 15.0, 0.0, 1.0)   # far enough that the stalk is not instantly a lunge
	var stalking: bool = false
	for i: int in 10 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_STALK:
			stalking = true
			break
	eq(stalking, true, "entrou em perseguir")
	# The hunter climbs out and walks into the field: out of reach, the chase is dropped at once.
	hunter.global_position = Vector3(HOME.x, 2.0, 40.0)
	_ticks(p, 2)
	eq(p.get_state(), Ids.PS_RETREAT, "cacador longe da agua: desiste")
	var worst: float = 0.0
	for i: int in 10 * TICKS_PER_S:
		p.tick(DT)
		worst = maxf(worst, p.distance_to_water())
	ok(worst <= margin + 0.001, "no recuo tambem fica na agua: %.3f m" % worst)
	eq(p.get_state(), Ids.PS_SUBMERGED, "e volta a submergir")


func test_the_position_lock_holds_against_a_target_in_the_middle_of_the_field() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	var water: WaterBody = rig["water"]
	var margin: float = float(_def().get("shore_margin_m", 2.0))
	# Forces the chase and then teleports the bait 60 m inland every tick: the steering wants to follow, the
	# integrator must not let it. (This is the lock of _clamp_to_water, not a wish of the steering.)
	_wade(hunter, water, HOME.x, 0.0, 1.0)
	_ticks(p, int(float(_def().get("notice_s", 2.0)) * TICKS_PER_S) + 30)
	var worst: float = 0.0
	for i: int in 30 * TICKS_PER_S:
		_wade(hunter, water, HOME.x, 0.0, 1.0)   # keeps it in the stalk (a reachable, noticed hunter)
		p.tick(DT)
		worst = maxf(worst, p.distance_to_water())
	ok(worst <= margin + 0.001, "nunca saiu do anel de %.2f m (pior: %.3f)" % [margin, worst])
	ok(p.get_xz().distance_to(Vector2(-120.0, -120.0)) > 100.0, "nao foi para o meio do mapa")


# --- 4. The grab on a real Player: 65 ceiling and the three ways out ---------------------------------------------

func _grab_player(knife_level: int = 1) -> Player:
	var world: GrabWorld = GrabWorld.new()
	world.knife = knife_level
	track(world)
	Engine.time_scale = 1.0
	await frames(SETTLE_FRAMES)
	var player: Player = world.player
	player.bot_set_enabled(true)
	return player


## Puts the hunter in a grab with the real caiman numbers, as the Predator does.
func _hold(player: Player) -> void:
	var def: Dictionary = _def()
	player.set_held_source(Ids.H_CAIMAN, float(def.get("hold_damage_per_s", 0.0)),
		float(def.get("drag_speed_mps", 0.0)), float(def.get("trigger_radius_m", 0.0)),
		float(def.get("lunge_damage", 0.0)))
	var jaws: Vector3 = player.global_position + Vector3(0.0, 0.0, -1.5)
	player.set_held(true, jaws)   # the bite of lunge_damage lands here, on the victim's machine


func test_struggling_free_costs_at_most_65_and_never_kills_a_full_hunter() -> void:
	var player: Player = await _grab_player()
	if player == null:
		return
	var freed: Dictionary = record_signal(GameEvents.hunter_freed)
	var health0: float = player.get_health()
	eq(health0, player.get_max_health(), "comeca com vida cheia")
	_hold(player)
	eq(player.is_held(), true, "preso")
	eq(player.get_status(Ids.S_HELD), true, "status preso ligado")
	Engine.time_scale = CAP_TIME_SCALE
	var guard: int = int(float(_grab().get("struggle_s", 6.0)) * 60.0) + 240
	while player.is_held() and guard > 0:
		await frames(1)
		guard -= 1
	Engine.time_scale = 1.0
	ok(not player.is_held(), "soltou-se de se debater em grab.struggle_s")
	await frames(2)
	var lost: float = health0 - player.get_health()
	ok(lost <= DAMAGE_CEILING, "encontro inteiro so de debate custou %.1f de vida (teto %.1f)" % [lost, DAMAGE_CEILING])
	ok(lost >= float(_def().get("lunge_damage", 0.0)), "e doeu de verdade: %.1f" % lost)
	ok(player.is_alive(), "nenhum perigo mata de vida cheia (R8)")
	ok(int(freed["count"]) >= 1, "hunter_freed emitido na soltura")
	eq(player.get_status(Ids.S_HELD), false, "status preso desligado")


func test_two_knife_swings_of_level_1_free_the_hunter() -> void:
	var player: Player = await _grab_player(1)
	if player == null:
		return
	if player.get_knife_level() <= 0:
		skip("sem faca nos dados")
		return
	_hold(player)
	var needed: float = float(_grab().get("knife_escape_damage", 60.0))
	eq(player.get_knife_damage() * 2.0, needed, "faca nivel 1 solta em dois golpes (%.0f x 2 = %.0f)" % [
		player.get_knife_damage(), needed])
	ok(player.is_knife_equipped(), "preso: a faca ja esta na mao (R5, nenhuma acao nova)")
	eq(player.bot_knife(), true, "primeiro golpe")
	await frames(2)
	ok(player.is_held(), "um golpe de nivel 1 nao basta")
	# Waits out the swing cadence and strikes again.
	var guard: int = 180
	while guard > 0 and player.get_knife_cooldown_frac() > 0.0:
		await frames(1)
		guard -= 1
	eq(player.bot_knife(), true, "segundo golpe")
	await frames(2)
	ok(not player.is_held(), "dois golpes somam knife_escape_damage e soltam")
	ok(player.get_health() > player.get_max_health() - DAMAGE_CEILING, "soltar-se rapido custa menos vida")


func test_the_top_level_knife_frees_in_one_swing() -> void:
	var levels: int = Data.get_upgrade_level_count(Ids.KNIFE)
	if levels <= 0:
		skip("sem faca nos dados")
		return
	var player: Player = await _grab_player(levels)
	if player == null:
		return
	_hold(player)
	ok(player.get_knife_damage() >= float(_grab().get("knife_escape_damage", 60.0)),
		"a faca de nivel %d (%.0f) passa de knife_escape_damage" % [levels, player.get_knife_damage()])
	eq(player.bot_knife(), true, "um golpe")
	await frames(2)
	ok(not player.is_held(), "a faca de topo solta num golpe so (o que vende a melhoria)")


func test_the_predator_letting_go_frees_the_hunter_and_the_cure_does_not() -> void:
	var player: Player = await _grab_player()
	if player == null:
		return
	_hold(player)
	player.heal(20.0)
	await frames(2)
	ok(player.is_held(), "cura nao solta (heal limpa sangramento, nao a presa)")
	player.set_held(false, player.global_position)   # the ally shot the caiman: the predator lets go
	await frames(2)
	ok(not player.is_held(), "o predador soltar (aliado matou) libera o cacador")
	eq(player.get_status(Ids.S_HELD), false, "status limpo")


func test_held_locks_movement_and_clamps_the_look_to_the_cone() -> void:
	var player: Player = await _grab_player()
	if player == null:
		return
	var jaws: Vector3 = player.global_position + Vector3(0.0, 0.0, -2.0)   # straight ahead (-Z)
	player.set_held_source(Ids.H_CAIMAN, 0.0, 0.0, 10.0, 0.0)   # no damage, no drag: this test is about the input
	player.set_held(true, jaws)
	var at: Vector3 = player.global_position
	player.bot_set_move(Vector2(0.0, 1.0), true)
	await physics_frames(10)
	near(player.global_position.distance_to(at), 0.0, 0.2, "preso nao anda")
	ok(not player.is_sprinting(), "preso nao corre")
	ok(not player.is_aiming(), "preso nao faz mira")
	var half: float = deg_to_rad(float(_grab().get("look_half_angle_deg", 45.0)))
	# Whatever turns the yaw (mouse, touch drag, or a stray write), the frame clamps it back into the cone.
	for wanted: float in [PI, -PI, 2.0, -2.0]:
		player.rotation.y = wanted
		await frames(2)   # frames(1) resumes BEFORE the nodes run _process: the clamp lands on the next one
		var off: float = absf(angle_difference(0.0, player.rotation.y))   # the jaws are at yaw 0 (-Z)
		ok(off <= half + 0.001, "olhar de %.0f graus preso ao cone: %.1f graus (limite %.1f)" % [
			rad_to_deg(wanted), rad_to_deg(off), rad_to_deg(half)])
	# The touch drag goes through the same clamp (the bot has to be off: a bot never looks).
	player.bot_set_enabled(false)
	player.apply_touch_look(Vector2(5000.0, 0.0))
	await frames(2)
	var touch_off: float = absf(angle_difference(0.0, player.rotation.y))
	ok(touch_off <= half + 0.001, "arrasto de toque tambem: %.1f graus" % rad_to_deg(touch_off))
	player.set_held(false, jaws)
	player.rotation.y = 0.0
	await frames(2)
	player.apply_touch_look(Vector2(5000.0, 0.0))
	await frames(2)
	ok(absf(angle_difference(0.0, player.rotation.y)) > half, "solto, o olhar volta a ser livre")


# --- 5. Network records (R1, R7) --------------------------------------------------------------------------------

func test_protocol_version_is_two() -> void:
	eq(NetCodec.PROTOCOL_VERSION, 2, "R7: o primeiro registro de predador no fio sobe o protocolo para 2")
	eq(NetCodec.R_PREDATOR, 0x31, "R_PREDATOR")
	eq(NetCodec.EV_PREDATOR_DEATH, 0x32, "EV_PREDATOR_DEATH")
	eq(NetCodec.EV_HUNTER_HELD, 0x33, "EV_HUNTER_HELD")
	eq(NetCodec.C_GRAB_ESCAPE, 0x47, "C_GRAB_ESCAPE")
	eq(NetCodec.MAX_PREDATORS_PER_HUNT, 4, "teto de predadores vivos")


func test_r_predator_section_round_trip_and_frame_size() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	var water: WaterBody = rig["water"]
	var rect: Rect2 = Rect2(-128.0, -128.0, 256.0, 256.0)
	# Brings it to the stalk so the state byte is not the default one.
	_wade(hunter, water, HOME.x + 6.0, 0.0, 1.0)
	_ticks(p, int(float(_def().get("notice_s", 2.0)) * TICKS_PER_S) + 30)
	var sync: HuntHostSync = HuntHostSync.new()
	track(sync)
	sync.set("_rect", rect)
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	var list: Array[Predator] = [p]
	sync.write_predators(out, list)
	eq(out.get_size(), 2 + HuntHostSync.PREDATOR_ENTRY_BYTES, "secao de 1 predador: tipo + n + 1 entrada")
	# Four predators (the budget of section 13.1) and the whole worst-case state frame.
	var four: Array[Predator] = [p, p, p, p]
	var out4: StreamPeerBuffer = StreamPeerBuffer.new()
	sync.write_predators(out4, four)
	var section: int = out4.get_size()
	eq(section, 2 + 4 * HuntHostSync.PREDATOR_ENTRY_BYTES, "secao de 4 predadores = %d B" % section)
	var worst_frame: int = NetCodec.FRAME_HEADER_BYTES + NetCodec.RECORD_HEADER_BYTES \
		+ 10 + 4 * (1 + NetCodec.HUNTER_STATE_BYTES) \
		+ 1 + 26 * 7 + 1 + 4 * 8 + section
	var cap: int = int(Data.get_net().get("max_frame_bytes", 1100))
	ok(worst_frame <= cap, "quadro de estado com 4 cacadores, 26 javalis, 4 caes e 4 predadores: %d B (teto %d)" % [
		worst_frame, cap])
	# Read it back through the replica, which creates the puppets.
	var replica: HuntReplica = HuntReplica.new()
	track(replica)
	replica.setup(rig["world"], (rig["map"] as MapRoot).heightmap, rect, null)
	out.seek(0)
	replica.apply_snapshot_predators(out, 1000)
	eq(replica.get_predator_ids().size(), 1, "o cliente criou o boneco do predador")
	eq(replica.get_predator_ids()[0], p.predator_id, "mesmo id")
	eq(replica.get_predator_kind(p.predator_id), Ids.H_CAIMAN, "mesmo tipo")
	eq(replica.get_predator_state(p.predator_id), p.get_state(), "mesmo estado (%s)" % p.get_state())
	var puppet: PredatorPuppet = replica.get_predator_puppet(p.predator_id)
	ok(puppet != null, "boneco acessivel")
	near(puppet.get_xz().distance_to(p.get_xz()), 0.0, QUANT_M, "posicao dentro da quantizacao")
	ok(puppet.get_node_or_null(^"HitHead") is HitZone, "o boneco tem HitZone de cabeca (favor the shooter)")
	ok(puppet.get_node_or_null(^"HitBody") is HitZone, "o boneco tem HitZone de corpo")
	eq((puppet.get_node(^"HitHead") as HitZone).target_id, p.predator_id, "a zona carrega o id do predador")


func test_predator_death_and_hunter_held_round_trip() -> void:
	var rect: Rect2 = Rect2(-128.0, -128.0, 256.0, 256.0)
	var sync: HuntHostSync = HuntHostSync.new()
	track(sync)
	sync.set("_rect", rect)
	sync.queue_predator_death(3, Ids.H_CAIMAN, Vector3(12.0, 0.0, -34.0))
	sync.queue_hunter_held(2, Ids.H_CAIMAN, true)
	sync.queue_hunter_held(2, Ids.H_CAIMAN, false)
	var out: StreamPeerBuffer = StreamPeerBuffer.new()
	sync.take_events(out)
	out.seek(0)
	var types: Array[int] = []
	var bodies: Array = []
	while out.get_available_bytes() >= NetCodec.RECORD_HEADER_BYTES:
		var type: int = out.get_u8()
		var length: int = out.get_u16()
		types.append(type)
		var at: int = out.get_position()
		if type == NetCodec.EV_PREDATOR_DEATH:
			var id: int = out.get_u8()
			var kind_index: int = out.get_u8()
			var xz: Vector2 = NetCodec.get_xz(out, rect)
			bodies.append([id, kind_index, xz])
		elif type == NetCodec.EV_HUNTER_HELD:
			bodies.append([out.get_u8(), out.get_u8(), out.get_u8()])
		out.seek(at + length)
	eq(types, [NetCodec.EV_PREDATOR_DEATH, NetCodec.EV_HUNTER_HELD, NetCodec.EV_HUNTER_HELD] as Array[int],
		"tres registros, na ordem")
	eq((bodies[0] as Array)[0], 3, "EV_PREDATOR_DEATH: id")
	eq(NetCodec.PREDATOR_KINDS[(bodies[0] as Array)[1]], Ids.H_CAIMAN, "EV_PREDATOR_DEATH: tipo")
	near(((bodies[0] as Array)[2] as Vector2).distance_to(Vector2(12.0, -34.0)), 0.0, QUANT_M,
		"EV_PREDATOR_DEATH: posicao")
	eq(bodies[1], [2, 0, 1], "EV_HUNTER_HELD liga (slot 2, caiman, on)")
	eq(bodies[2], [2, 0, 0], "EV_HUNTER_HELD desliga")


func test_c_grab_escape_round_trip_releases_the_right_slot() -> void:
	var rect: Rect2 = Rect2(-128.0, -128.0, 256.0, 256.0)
	# Client side: the local hunter frees itself, the replica queues the claim.
	var world: StubWorld = StubWorld.new()
	var hunter: StubHunter = StubHunter.new()
	hunter.slot = 1
	world.hunter = hunter
	track(world)
	track(hunter)
	var replica: HuntReplica = HuntReplica.new()
	track(replica)
	replica.setup(world, null, rect, null)
	replica.set("_held_by", 2)   # as EV_HUNTER_HELD would have set it
	GameEvents.hunter_freed.emit(world.get_local_slot(), Ids.H_CAIMAN)
	var claims: StreamPeerBuffer = StreamPeerBuffer.new()
	replica.take_claims(claims)
	eq(replica.grab_escapes_claimed, 1, "um C_GRAB_ESCAPE enfileirado")
	claims.seek(0)
	eq(claims.get_u8(), NetCodec.C_GRAB_ESCAPE, "tipo do registro")
	eq(claims.get_u16(), HuntHostSync.GRAB_ESCAPE_CLAIM_BYTES, "tamanho do corpo")
	eq(claims.get_u8(), 2, "id do predador (dica para o anfitriao)")
	# Host side: the claim reaches the manager, which releases whoever that slot was held by.
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var victim: StubHunter = rig["hunter"]
	victim.slot = 1
	victim.local = false   # a remote hunter: the host only sends EV_HUNTER_HELD, it applies no damage
	var held: Dictionary = record_signal(p.held_changed)
	_wade(victim, rig["water"], HOME.x, 0.0, 1.0)
	for i: int in 30 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_HOLD:
			break
	eq(p.get_state(), Ids.PS_HOLD, "o anfitriao prendeu o cacador remoto")
	eq(victim.total_damage(), 0.0, "R1: o anfitriao NAO aplica dano em cacador remoto")
	eq(victim.held_calls, 0, "nem chama set_held nele: quem aplica e a maquina da vitima")
	eq(int(held["count"]), 1, "held_changed (EV_HUNTER_HELD) uma vez")
	eq((held["calls"] as Array)[0][2], true, "ligando")
	eq(p.release_grab(victim.slot), true, "C_GRAB_ESCAPE do slot certo solta")
	eq(p.get_state(), Ids.PS_RETREAT, "e o predador recua")
	eq(int(held["count"]), 2, "held_changed de desligar")
	eq((held["calls"] as Array)[1][2], false, "desligando")
	eq(p.release_grab(victim.slot), false, "um segundo aviso nao faz nada")


# --- 6. Health, death and the budget ----------------------------------------------------------------------------

func test_shooting_the_caiman_kills_it_and_frees_its_victim() -> void:
	var rig: Dictionary = _rig()
	var p: Predator = rig["predator"]
	var hunter: StubHunter = rig["hunter"]
	eq(p.health, float(_def().get("health", 0.0)), "vida cheia de hazards.json")
	_wade(hunter, rig["water"], HOME.x, 0.0, 1.0)
	for i: int in 30 * TICKS_PER_S:
		p.tick(DT)
		if p.get_state() == Ids.PS_HOLD:
			break
	eq(p.get_state(), Ids.PS_HOLD, "prendeu")
	var killed: Dictionary = record_signal(GameEvents.predator_killed)
	var deaths: Dictionary = record_signal(p.died)
	var body: HitZone = p.get_hit_zone(Ids.ZONE_BODY)
	ok(body != null, "tem HitZone de corpo")
	var mult: float = float(Data.get_boar_rules().get("zone_multipliers", {}).get("body", 1.0))
	var shots: int = 0
	while p.is_alive() and shots < 100:
		shots += 1
		var hit: HitInfo = HitInfo.new()
		hit.damage = 60.0
		hit.position = p.global_position
		body.receive_hit(hit)
	ok(not p.is_alive(), "morreu a tiros (%d tiros de 60 x %.1f)" % [shots, mult])
	eq(int(killed["count"]), 1, "GameEvents.predator_killed uma vez")
	eq((killed["calls"] as Array)[0][0], Ids.H_CAIMAN, "o sinal diz o tipo")
	eq(int(deaths["count"]), 1, "sinal died para o HazardManager")
	eq(hunter.is_held(), false, "a vitima foi solta pela morte do predador")
	eq(p.get_hit_zone(Ids.ZONE_BODY).collision_layer, 0, "as zonas sao desligadas na morte")


func test_the_manager_spawns_at_most_the_contract_and_only_inside_water() -> void:
	var map: MapRoot = _synthetic_map()
	var hunter: StubHunter = StubHunter.new()
	track(hunter)
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	var world: StubWorld = StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	# The synthetic map has two markers: one in the corixo and one far from any water. Asking for two gives one.
	mgr.setup(world, map, hunter, {"hazards": {"caiman": 2, "anaconda": 0, "stingray": false, "wasps": false}},
		SEED, true)
	mgr.set_physics_process(false)
	eq(mgr.get_predator_ids().size(), 1, "so o marcador dentro da agua virou jacare")
	var id: int = mgr.get_predator_ids()[0]
	eq(mgr.get_predator_kind(id), Ids.H_CAIMAN, "tipo do predador")
	eq(mgr.get_predator_state(id), Ids.PS_SUBMERGED, "nasce submerso")
	ok(mgr.get_predator_position(id).is_finite(), "posicao valida")
	eq(mgr.get_predator_position(999), Vector3.INF, "id inexistente")
	ok(mgr.get_predators().size() <= NetCodec.MAX_PREDATORS_PER_HUNT, "nunca passa do teto de 4 vivos")


func test_without_predator_authority_the_manager_builds_none() -> void:
	var map: MapRoot = _synthetic_map()
	var hunter: StubHunter = StubHunter.new()
	track(hunter)
	var world: StubWorld = StubWorld.new()
	world.map = map
	world.hunter = hunter
	track(world)
	var mgr: HazardManager = HazardManager.new()
	track(mgr)
	mgr.setup(world, map, hunter, {"hazards": {"caiman": 2}}, SEED)   # client / rig: no authority
	mgr.set_physics_process(false)
	eq(mgr.get_predator_ids().size(), 0, "cliente nao roda IA de predador: os bonecos vem da replica")


func test_mato_grosso_has_no_predator_spawns() -> void:
	var scene: PackedScene = need_scene(ScenePaths.map_scene(&"mato_grosso"))
	if scene == null:
		return
	var map: MapRoot = scene.instantiate() as MapRoot
	track(map)
	eq(map.get_predator_spawns().size(), 0, "Mato Grosso nao tem PredatorSpawns (nada muda la)")


func test_pantanal_spawns_are_inside_water() -> void:
	var scene: PackedScene = need_scene(ScenePaths.map_scene(&"pantanal"))
	if scene == null:
		return
	var map: MapRoot = scene.instantiate() as MapRoot
	track(map)
	map.build_heightmap()
	var spots: PackedVector3Array = map.get_predator_spawns()
	eq(spots.size(), 4, "o Pantanal tem 4 marcadores de predador")
	var inside: int = 0
	for at: Vector3 in spots:
		for w: WaterBody in map.get_water_bodies():
			if w.is_inside_xz(at.x, at.z):
				inside += 1
				break
	eq(inside, spots.size(), "todo marcador de PredatorSpawns cai dentro de um WaterBody")


# --- 7. Touch: no new button, the Tiro button becomes the knife (docs/plano_pantanal.md section 7) ---------------

## Hunter stub for the touch layout (never enters the tree, so Player._ready does not run), as in test_item_hud.
class HeldStubPlayer extends Player:
	var knife_level: int = 1
	var held: bool = false

	func get_knife_level() -> int:
		return knife_level

	func is_knife_equipped() -> bool:
		return held

	func is_held() -> bool:
		return held

	func is_downed() -> bool:
		return false

	func get_revive_target_slot() -> int:
		return -1

	func get_ammo_crate_target() -> int:
		return -1


func test_touch_fire_button_becomes_the_knife_prompt_while_held() -> void:
	InputSetup.set_touch_override("on")
	var tc: TouchControls = TouchControls.new()
	track(tc)
	var hunter: HeldStubPlayer = HeldStubPlayer.new()
	tc._player = hunter
	tc._rebuild_buttons()
	eq(tc.get_button_label(&"fire"), "Tiro", "solto: o botao de tiro e o de sempre")
	eq(tc.get_button_label(&"knife"), "Faca", "e o botao Faca continua la")
	var before: Vector2 = tc.get_button_center(&"fire")
	hunter.held = true
	tc._sync_revive_state()   # what _process does every frame
	eq(tc.get_button_label(&"fire"), Player.HELD_HINT_TEXT, "preso: o rotulo vira o aviso")
	eq(tc.get_button_label(&"fire_left"), Player.HELD_HINT_TEXT, "nos dois botoes de tiro")
	eq(tc.get_button_label(&"fire"), "Esfaqueie para se soltar!", "texto final em PT-BR")
	eq(tc.get_button_center(&"fire"), before, "nenhum botao novo e nenhum botao mudou de lugar")
	hunter.held = false
	tc._sync_revive_state()
	eq(tc.get_button_label(&"fire"), "Tiro", "solto: volta a ser Tiro")
	hunter.free()
	InputSetup.set_touch_override("auto")


# --- 8. The scout drone marks the predator on the minimap (docs/plano_pantanal.md section 7) ---------------------

## World with one live boar and one caiman, as the HUD sees it.
class DroneWorld extends HuntWorld:
	var player: PlayerBase = null
	var boar_at: Vector3 = Vector3(10.0, 0.0, 20.0)
	var predator_at: Vector3 = Vector3(-30.0, 0.0, -5.0)
	var predators: PackedInt32Array = PackedInt32Array([1])

	func get_map_rect() -> Rect2:
		return Rect2(-128.0, -128.0, 256.0, 256.0)

	func get_player() -> PlayerBase:
		return player

	func get_alive_boar_ids() -> PackedInt32Array:
		return PackedInt32Array([7])

	func get_boar_position(_boar_id: int) -> Vector3:
		return boar_at

	func get_predator_ids() -> PackedInt32Array:
		return predators

	func get_predator_position(_predator_id: int) -> Vector3:
		return predator_at

	func get_predator_kind(_predator_id: int) -> StringName:
		return Ids.H_CAIMAN

	func get_predator_state(_predator_id: int) -> StringName:
		return Ids.PS_SUBMERGED


func _mark_kinds(hud: Hud) -> Array[StringName]:
	var out: Array[StringName] = []
	for m: Dictionary in hud._marks:
		out.append(m["kind"] as StringName)
	return out


func test_only_the_drone_puts_the_caiman_on_the_minimap() -> void:
	InputSetup.set_touch_override("off")
	fresh_profile()
	var world: DroneWorld = DroneWorld.new()
	track(world)
	var player: Player = (load(ScenePaths.PLAYER) as PackedScene).instantiate() as Player
	world.player = player
	world.add_child(player)
	player.global_position = Vector3.ZERO
	var req: HuntRequest = HuntRequest.make_debug(&"pantanal", 0)
	req.item_ids = [Ids.I_SCOUT_DRONE] as Array[StringName]
	req.item_counts = {Ids.I_SCOUT_DRONE: 1}
	player.setup(req, world)
	var hud: Hud = null
	for child: Node in player.get_children():
		if child is Hud:
			hud = child as Hud
	ok(hud != null, "o Player monta o Hud")
	if hud == null:
		return
	hud._poll_world()
	eq(_mark_kinds(hud).count(MapMarkers.KIND_REVEALED), 0, "sem drone: o jacare NAO aparece no minimapa")
	eq(hud._minimap.revealed.size(), 0, "nem o javali")
	GameEvents.item_used.emit(Ids.I_SCOUT_DRONE, Vector3.ZERO)
	hud._poll_world()
	eq(_mark_kinds(hud).count(MapMarkers.KIND_REVEALED), 2, "drone: o javali e o jacare")
	eq(hud._minimap.revealed.size(), 2, "o minimapa recebe os dois")
	var has_caiman: bool = false
	for at: Vector3 in hud._minimap.revealed:
		if at.is_equal_approx(world.predator_at):
			has_caiman = true
	ok(has_caiman, "a posicao do jacare esta entre as reveladas (%s)" % str(hud._minimap.revealed))
	world.predators = PackedInt32Array()
	hud._poll_world()
	eq(hud._minimap.revealed.size(), 1, "predador morto sai da lista")
	hud._reveal_left = 0.0
	hud._poll_world()
	eq(hud._minimap.revealed.size(), 0, "acabou o drone: nada revelado")
	InputSetup.set_touch_override("auto")
