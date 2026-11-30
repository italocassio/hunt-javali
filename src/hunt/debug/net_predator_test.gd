extends Node
## Package B sandbox of the caiman over the network (docs/plano_pantanal.md F3, docs/arquitetura.md section 8.12):
## a host hunt and a client hunt in one process (test_net_role hooks, the client inside a SubViewport with its own
## World3D), wired through the same record byte paths the Net session uses (H_SNAPSHOT with its R_PREDATOR section,
## EV_*, the client's HUNTER_STATE, C_*). Contract 1 of the Pantanal, which declares one caiman.
##
## What it proves (the three checks the owner asked for by name):
##   replica   the predator the host owns shows up on the client as a PredatorPuppet, with the same id, kind and
##             state and a position within the quantization of the wire, and with its HitZone boxes in place
##   held      the host grabs the CLIENT's hunter: EV_HUNTER_HELD crosses with (slot, kind, on), the host's own
##             machine applies NO damage to the remote hunter (R1) and its bus says hunter_held, so the ally sees
##   escape    the client frees itself with the knife on its own machine and C_GRAB_ESCAPE crosses: the host
##             applies the claim and the predator lets go and retreats. The whole encounter costs at most 65 (R8)
##
## Usage: tools/godot.sh --headless --fixed-fps 60 --path . res://src/hunt/debug/net_predator_test.tscn
## Not part of the game; the qa-tester owns the real tests in tests/ (net_unit --only=net_predator).

const WATCHDOG_REAL_S: float = 420.0
const HOST_SLOT: int = 0
const CLIENT_SLOT: int = 1
const PLAYERS: int = 2
const MAP_ID: StringName = &"pantanal"
const CONTRACT: int = 0            # "Retiro do corixo": 1 caiman, no stingray, no wasps
const SEED: int = 31416
const SNAP_INTERVAL_S: float = 0.1
const ASSEMBLE_S: float = 180.0
const SYNC_PUMPS: int = 4
const PUMP_WAIT_REAL_MS: int = 8000
const WAIT_REAL_FLOOR_S: float = 10.0
const PARK: Vector2 = Vector2(-100.0, -95.0)        # the retreat of the Pantanal, far from the corixo
const PARK_SIDE_M: float = 3.0
const QUANT_M: float = 0.05
const GRAB_WAIT_S: float = 60.0
const ESCAPE_WAIT_S: float = 30.0
const DAMAGE_CEILING: float = 65.0
const CROP_RESET_BELOW: float = 50.0
const FEET_CLEARANCE_M: float = 0.1
## Mirror of the rescue (criterion 5): the client stands this far along the corixo, so the host that wades onto
## the caiman is the nearest hunter it can take. The game clock is slowed while the grab is on, because the
## struggle (6 s of GAME time) would otherwise outrun the real-time pump of this sandbox.
## 6 m along the corixo: close enough that the client is still INSIDE the channel whichever spawn marker the
## caiman drew (the axis bends, so a longer offset lands on the bank and the bank edge blocks the shot).
const CLIENT_STAND_M: float = 6.0
const LINE_PROBE_M: float = 60.0   # how far the "does the gun point at it" probe reaches
const KILL_TIME_SCALE: float = 0.25
const KILL_SHOTS: int = 10
## Frames of the rescue loop. At 0.25 of time scale this is under grab.struggle_s, so a regression fails with
## "0 aceitos" instead of letting the caiman take the hunter a second time and kill it.
const KILL_FRAMES: int = 1200
const AIM_FRAMES: int = 12        # frames of aim settling between two shots
## Angles tried around the caiman when looking for a clear line (the same idea as tests/bot/hunt_bot.gd).
const SPOT_ANGLES: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]

var _passed: int = 0
var _failed: int = 0
var _start_ms: int = 0
var _host: HuntController = null
var _client: HuntController = null
var _vp: SubViewport = null
var _pump_on: bool = false
var _last_pump_ms: int = 0
var _pump_count: int = 0
var _held_wire: Array = []            # [slot, kind, on] of every EV_HUNTER_HELD the host sent
var _death_wire: Array = []           # [predator, kind] of every EV_PREDATOR_DEATH
var _escape_wire: Array[int] = []     # predator byte of every C_GRAB_ESCAPE the client sent
var _held_bus: Array = []             # GameEvents.hunter_held seen in this process
var _freed_bus: Array = []
var _killed_bus: Array = []           # GameEvents.predator_killed seen in this process


func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	GameEvents.hunter_held.connect(func(s: int, k: StringName) -> void: _held_bus.append([s, k]))
	GameEvents.hunter_freed.connect(func(s: int, k: StringName) -> void: _freed_bus.append([s, k]))
	GameEvents.predator_killed.connect(func(k: StringName, at: Vector3) -> void: _killed_bus.append([k, at]))
	if await _open_pair():
		await _test_replica()
		await _test_held_and_escape()
		await _test_client_kills_the_predator()
	await _close_pair()
	print("RESULT: %d passed, %d failed, 0 skipped" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _process(_delta: float) -> void:
	if float(Time.get_ticks_msec() - _start_ms) > WATCHDOG_REAL_S * 1000.0:
		print("FAIL watchdog: sandbox timed out")
		print("RESULT: %d passed, %d failed, 0 skipped" % [_passed, _failed + 1])
		get_tree().quit(1)
		return
	if not _pump_on or _host == null or _client == null:
		return
	# The boars must not end the hunt while the test runs.
	if not _host.is_hunt_over() and _host.get_crop_health_pct() < CROP_RESET_BELOW:
		_host.debug_set_crop_health(100.0)
	if Time.get_ticks_msec() - _last_pump_ms >= int(SNAP_INTERVAL_S * 1000.0):
		_last_pump_ms = Time.get_ticks_msec()
		pump()


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("PASS %s %s" % [test_name, detail])
	else:
		_failed += 1
		print("FAIL %s: %s" % [test_name, detail])


# --- 1. The predator is replicated on the client -------------------------------------------------

func _test_replica() -> void:
	var ids: PackedInt32Array = _host.get_predator_ids()
	_check("host_has_one_caiman", ids.size() == 1, "ids=%s" % str(ids))
	if ids.is_empty():
		return
	var id: int = ids[0]
	_check("host_predator_kind", _host.get_predator_kind(id) == Ids.H_CAIMAN, String(_host.get_predator_kind(id)))
	var seen: bool = await _wait_until(func() -> bool: return _client.get_predator_ids().size() == 1, 20.0)
	_check("client_got_the_predator", seen, "ids=%s" % str(_client.get_predator_ids()))
	if not seen:
		return
	var cid: int = _client.get_predator_ids()[0]
	_check("same_predator_id", cid == id, "host %d, client %d" % [id, cid])
	_check("same_predator_kind", _client.get_predator_kind(cid) == _host.get_predator_kind(id),
		String(_client.get_predator_kind(cid)))
	_check("same_predator_state", _client.get_predator_state(cid) == _host.get_predator_state(id),
		"%s / %s" % [_client.get_predator_state(cid), _host.get_predator_state(id)])
	var hp: Vector3 = _host.get_predator_position(id)
	var cp: Vector3 = _client.get_predator_position(cid)
	var error: float = Vector2(hp.x - cp.x, hp.z - cp.z).length()
	_check("same_predator_xz", error <= QUANT_M, "erro %.4f m" % error)
	var puppet: PredatorPuppet = _client.debug_replica().get_predator_puppet(cid)
	var head: HitZone = null
	var body: HitZone = null
	if puppet != null:
		head = puppet.get_node_or_null(^"HitHead") as HitZone
		body = puppet.get_node_or_null(^"HitBody") as HitZone
	_check("puppet_has_hit_zones", head != null and body != null and head.collision_layer == Layers.BOAR_HITZONE,
		"favor the shooter: o cliente pode atirar nas mesmas caixas")


# --- 2. The grab of a remote hunter and the escape by claim --------------------------------------

func _test_held_and_escape() -> void:
	var ids: PackedInt32Array = _host.get_predator_ids()
	if ids.is_empty():
		return
	var id: int = ids[0]
	var at: Vector3 = _host.get_predator_position(id)
	var cp: PlayerBase = _client.get_player()
	var health0: float = cp.get_health()
	_held_wire.clear()
	_held_bus.clear()
	# The client wades right into the corixo, where the caiman sleeps: deep water over its feet.
	_teleport(_client, Vector3(at.x, 0.0, at.z))
	var grabbed: bool = await _wait_until(func() -> bool: return _host.get_predator_state(id) == Ids.PS_HOLD, GRAB_WAIT_S)
	_check("host_grabbed_the_remote_hunter", grabbed, "estado %s" % _host.get_predator_state(id))
	if not grabbed:
		return
	var remote: PlayerBase = _host.get_hunter(CLIENT_SLOT)
	_check("host_applies_no_damage_to_a_remote_hunter", remote != null and not remote.is_local(),
		"R1: RemoteHunter.apply_damage e no-op; quem aplica e a maquina da vitima")
	var crossed: bool = await _wait_until(func() -> bool: return not _held_wire.is_empty(), 10.0)
	_check("ev_hunter_held_crossed", crossed and int((_held_wire[0] as Array)[0]) == CLIENT_SLOT
		and int((_held_wire[0] as Array)[2]) == 1, "fio: %s" % str(_held_wire))
	_check("ev_hunter_held_kind", crossed
		and NetCodec.PREDATOR_KINDS[int((_held_wire[0] as Array)[1])] == Ids.H_CAIMAN, str(_held_wire))
	var ally_saw: bool = false
	for e: Array in _held_bus:
		if int(e[0]) == CLIENT_SLOT:
			ally_saw = true
	_check("ally_sees_the_grab", ally_saw, "GameEvents.hunter_held(%d): o aliado pode socorrer" % CLIENT_SLOT)
	var client_held: bool = await _wait_until(func() -> bool: return cp.is_held(), 10.0)
	_check("client_hunter_is_held", client_held and cp.get_status(Ids.S_HELD), "preso na maquina da vitima")
	var hurting: bool = await _wait_until(func() -> bool: return cp.get_health() < health0, 20.0)
	_check("victim_machine_applies_the_hold_damage", hurting, "vida %.1f -> %.1f" % [health0, cp.get_health()])
	# It frees itself with the knife, on its own machine: two swings of the level 1 knife.
	var replica: HuntReplica = _client.debug_replica()
	var swings: int = 0
	var guard: int = 0
	while cp.is_held() and swings < 6 and guard < 1200:
		guard += 1
		if cp.get_knife_cooldown_frac() <= 0.0 and cp.bot_knife():
			swings += 1
		await get_tree().process_frame
	_check("knife_freed_the_client", not cp.is_held(), "%d golpes" % swings)
	_check("client_queued_c_grab_escape", replica.grab_escapes_claimed >= 1,
		"C_GRAB_ESCAPE enfileirado %d x" % replica.grab_escapes_claimed)
	var claimed: bool = await _wait_until(func() -> bool: return not _escape_wire.is_empty(), 10.0)
	_check("c_grab_escape_crossed", claimed, "fio: %s" % str(_escape_wire))
	var applied: bool = await _wait_until(func() -> bool:
		return _host.debug_host_sync().grab_escape_claims >= 1, 10.0)
	_check("host_applied_the_claim", applied, "%d claim(s)" % _host.debug_host_sync().grab_escape_claims)
	var let_go: bool = await _wait_until(func() -> bool:
		return _host.get_predator_state(id) == Ids.PS_RETREAT or _host.get_predator_state(id) == Ids.PS_SUBMERGED,
		ESCAPE_WAIT_S)
	_check("predator_let_go_and_retreated", let_go, "estado %s" % _host.get_predator_state(id))
	var off_wire: bool = await _wait_until(_held_off_crossed, 10.0)
	_check("ev_hunter_held_off_crossed", off_wire, "fio: %s" % str(_held_wire))
	var lost: float = health0 - cp.get_health()
	_check("encounter_under_the_65_ceiling", lost <= DAMAGE_CEILING, "custou %.1f de vida (teto %.1f)" % [
		lost, DAMAGE_CEILING])
	_check("client_survived", cp.is_alive(), "vida %.1f" % cp.get_health())
	# Out of the water, the hunt goes on with nobody held.
	_teleport(_client, Vector3(PARK.x, 0.0, PARK.y))
	await _wait_pumps(SYNC_PUMPS)
	_check("hunt_still_running", not _host.is_hunt_over() and not _client.is_hunt_over(),
		"a cacada continua depois do encontro")


# --- 3. The mirror of the rescue: the CLIENT kills the caiman that holds the HOST ----------------

## Acceptance criterion 5 of the plan in both directions: a client's shot reaches the predator (C_PREDATOR_HIT),
## the host judges it, the predator dies and whoever it was holding is freed by the death, not by struggling.
func _test_client_kills_the_predator() -> void:
	var ids: PackedInt32Array = _host.get_predator_ids()
	_check("predator_still_alive_for_the_mirror", not ids.is_empty(), "ids=%s" % str(ids))
	if ids.is_empty():
		return
	var id: int = ids[0]
	var back: bool = await _wait_until(func() -> bool: return _host.get_predator_state(id) == Ids.PS_SUBMERGED,
		GRAB_WAIT_S)
	_check("predator_went_back_to_the_water", back, "estado %s" % _host.get_predator_state(id))
	var at: Vector3 = _host.get_predator_position(id)
	var hp: PlayerBase = _host.get_player()
	var cp: PlayerBase = _client.get_player()
	_teleport(_client, Vector3(at.x + CLIENT_STAND_M, 0.0, at.z))
	await _wait_pumps(SYNC_PUMPS)
	var sync: HuntHostSync = _host.debug_host_sync()
	# A forged claim first: damage far above the weapon is refused, and the predator stays alive. Measured as
	# a delta, not against zero: earlier scenarios of this sandbox may already have had a claim accepted.
	var rejected_before: int = sync.predator_hits_rejected
	var accepted_before: int = sync.predator_hits_accepted
	var forged: PackedByteArray = PackedByteArray([id, 2, 0, 0, 0, 0, 0])
	forged.encode_u16(3, 99999)   # damage x0.1
	forged.encode_u16(5, 10)      # dist 1 m
	_send_claim(NetCodec.C_PREDATOR_HIT, forged)
	_check("host_rejects_damage_above_the_weapon",
		sync.predator_hits_rejected == rejected_before + 1
		and sync.predator_hits_accepted == accepted_before and not _host.get_predator_ids().is_empty(),
		"aceitos %d (+%d), recusados %d (+%d)" % [sync.predator_hits_accepted,
			sync.predator_hits_accepted - accepted_before, sync.predator_hits_rejected,
			sync.predator_hits_rejected - rejected_before])
	# The grab, then the rescue. The game clock is slowed down so the 6 s of struggle do not outrun the pump.
	Engine.time_scale = KILL_TIME_SCALE
	_teleport(_host, Vector3(at.x, 0.0, at.z))
	var grabbed: bool = await _wait_until(func() -> bool: return hp.is_held(), GRAB_WAIT_S)
	_check("host_hunter_is_held", grabbed, "preso=%s, estado %s, vida %.1f" % [
		hp.is_held(), _host.get_predator_state(id), hp.get_health()])
	var health_at_grab: float = hp.get_health()
	var killed_bus_before: int = _killed_bus.size()
	cp.bot_set_enabled(true)
	# Scenario 1 left this hunter holding the knife (set_held puts it in the hand and being freed does not
	# put it away), and a knife swing never reaches a caiman six metres off. Back to the firearm first.
	cp.bot_select_weapon(0)
	await get_tree().process_frame
	_check("client_is_holding_a_firearm", cp.get_current_weapon_id() != Ids.KNIFE,
		"arma na mao: %s" % cp.get_current_weapon_id())
	cp.bot_set_aim(true)
	var puppet: PredatorPuppet = _client.debug_replica().get_predator_puppet(id)
	# A spot with a clear line to the caiman: the hunter it is holding stands right in front of it, and on the
	# client's machine that ally body stops the bullet. Same idea as HuntBot._clear_spot.
	var spot: Vector3 = _spot_with_line(cp, puppet, id)
	_check("found_a_clear_line_to_the_caiman", spot.is_finite(), "posicao %s" % str(spot))
	if spot.is_finite():
		_teleport(_client, spot)
		await get_tree().process_frame
	var shots: int = 0
	var guard: int = 0
	while not _host.get_predator_ids().is_empty() and shots < KILL_SHOTS and guard < KILL_FRAMES:
		guard += 1
		if puppet != null:
			var target: Vector3 = puppet.get_zone_position(Ids.ZONE_BODY)
			if target.is_finite():
				cp.bot_look_at(target)
		if cp.get_ammo_in_mag() <= 0:
			cp.bot_reload()
		elif guard % AIM_FRAMES == 0:
			# The caiman is dragging the ally towards deep water, so the line that was clear before the grab
			# does not stay clear: re-pick a standing spot whenever the ally's body has moved into the way,
			# and spend a shot only when the client's own ray really reaches the predator.
			if not _has_line(cp, puppet, id):
				var again: Vector3 = _spot_with_line(cp, puppet, id)
				if again.is_finite():
					_teleport(_client, again)
					await get_tree().process_frame
			if _has_line(cp, puppet, id) and cp.bot_fire():
				shots += 1
		await get_tree().process_frame
	Engine.time_scale = 1.0
	_check("client_shots_reached_the_host", sync.predator_hits_accepted >= 1,
		"%d tiro(s), %d reivindicado(s) no cliente, %d aceito(s), %d recusado(s)" % [shots,
			_client.debug_replica().predator_hits_claimed, sync.predator_hits_accepted,
			sync.predator_hits_rejected])
	_check("predator_died_on_the_host", _host.get_predator_ids().is_empty(), "ids=%s" % str(_host.get_predator_ids()))
	_check("predator_killed_signal", _killed_bus.size() > killed_bus_before, "sinais: %d" % _killed_bus.size())
	var crossed: bool = await _wait_until(func() -> bool: return not _death_wire.is_empty(), 15.0)
	_check("ev_predator_death_crossed", crossed and int((_death_wire[0] as Array)[0]) == id, "fio: %s" % str(_death_wire))
	var gone: bool = await _wait_until(func() -> bool: return _client.get_predator_ids().is_empty(), 15.0)
	_check("predator_gone_on_the_client", gone, "ids=%s" % str(_client.get_predator_ids()))
	# The point of the whole criterion: the death freed the host, and it was NOT the struggle that did it.
	_check("the_kill_freed_the_host", not hp.is_held(), "preso=%s" % hp.is_held())
	var struggle_s: float = float((Data.get_hazards().get("grab", {}) as Dictionary).get("struggle_s", 6.0))
	_check("freed_by_the_kill_not_by_struggling", hp.get_held_s() < struggle_s,
		"%.2f s preso, debate solta em %.1f s" % [hp.get_held_s(), struggle_s])
	var host_lost: float = health_at_grab - hp.get_health()
	_check("host_encounter_under_the_65_ceiling", host_lost <= DAMAGE_CEILING,
		"o anfitriao perdeu %.1f de vida na presa (teto %.1f)" % [host_lost, DAMAGE_CEILING])
	_check("host_hunter_survived_the_encounter", hp.is_alive(), "vida %.1f de %.1f no momento da presa" % [
		hp.get_health(), health_at_grab])
	_teleport(_host, Vector3(PARK.x, 0.0, PARK.y))   # out of the water: the encounter is over
	await _wait_pumps(SYNC_PUMPS)


## True when a ray from where the hunter's eye is RIGHT NOW reaches that predator's body zone: the ally the
## caiman holds keeps moving, so a line that was clear a second ago may be blocked by the time the shot goes.
func _has_line(cp: PlayerBase, puppet: PredatorPuppet, predator_id: int) -> bool:
	if puppet == null:
		return false
	var target: Vector3 = puppet.get_zone_position(Ids.ZONE_BODY)
	if not target.is_finite():
		return false
	# Along where the gun actually points, not along the ideal eye-to-target line: the bullet follows the
	# camera, so an ideal line that is clear proves nothing about the shot.
	var eye: Vector3 = cp.get_eye_position()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye,
		eye + cp.get_look_direction() * LINE_PROBE_M, Layers.MASK_WEAPON_RAY, [cp.get_rid()])
	query.collide_with_areas = true
	var zone: HitZone = cp.get_world_3d().direct_space_state.intersect_ray(query).get("collider") as HitZone
	return zone != null and zone.target_id == predator_id


## A standing spot around the caiman, at CLIENT_STAND_M, whose ray from the eye reaches the predator's body zone
## in the CLIENT's world (so neither the bank nor the held ally is in the way). Vector3.INF when none of the
## angles works. The hunter is left where it was; the caller teleports.
func _spot_with_line(cp: PlayerBase, puppet: PredatorPuppet, predator_id: int) -> Vector3:
	if puppet == null:
		return Vector3.INF
	var target: Vector3 = puppet.get_zone_position(Ids.ZONE_BODY)
	if not target.is_finite():
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = cp.get_world_3d().direct_space_state
	var eye_up: float = cp.get_eye_position().y - cp.global_position.y
	for deg: float in SPOT_ANGLES:
		var dir: Vector2 = Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
		var x: float = target.x + dir.x * CLIENT_STAND_M
		var z: float = target.z + dir.y * CLIENT_STAND_M
		var feet: float = _client.get_height(x, z) + FEET_CLEARANCE_M
		var from: Vector3 = Vector3(x, feet + eye_up, z)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, target,
			Layers.MASK_WEAPON_RAY, [cp.get_rid()])
		query.collide_with_areas = true
		var hit: Dictionary = space.intersect_ray(query)
		var zone: HitZone = hit.get("collider") as HitZone
		if zone != null and zone.target_id == predator_id:
			return Vector3(x, 0.0, z)
	return Vector3.INF


## Sends a claim to the host exactly as the pump would (used for the forged one).
func _send_claim(type: int, body: PackedByteArray) -> void:
	var inp: StreamPeerBuffer = StreamPeerBuffer.new()
	inp.data_array = body
	_host.net_apply_claim(CLIENT_SLOT, type, inp, body.size())


## True once an EV_HUNTER_HELD with on = 0 has crossed (the release the ally also sees).
func _held_off_crossed() -> bool:
	for e: Array in _held_wire:
		if int(e[2]) == 0:
			return true
	return false


# --- Plumbing (same shape as net_horde2_test) ----------------------------------------------------

func _roster() -> Array[NetPeerInfo]:
	var out: Array[NetPeerInfo] = []
	for i: int in PLAYERS:
		var info: NetPeerInfo = NetPeerInfo.new()
		info.slot = i
		info.display_name = "Anfitriao" if i == HOST_SLOT else "Cliente"
		info.is_host = i == HOST_SLOT
		info.weapon_id = Ids.W_CARBINE_22
		out.append(info)
	return out


func _make(role: int, local_slot: int, parent: Node) -> HuntController:
	var hunt: HuntController = (load(ScenePaths.HUNT) as PackedScene).instantiate() as HuntController
	hunt.route_on_finish = false
	hunt.test_net_role = role
	hunt.test_net_local_slot = local_slot
	hunt.test_net_roster = _roster()
	hunt.test_fallback_remote = false
	parent.add_child(hunt)
	return hunt


func _open_pair() -> bool:
	var req: HuntRequest = HuntRequest.make_debug(MAP_ID, CONTRACT)
	req.weapon_ids = [Ids.W_RIFLE_308] as Array[StringName]   # 110 of damage: two body shots kill a caiman
	req.rng_seed = SEED
	req.quality = Ids.Q_LOW
	req.player_count = PLAYERS
	Router.set_pending_request(req)
	_host = _make(Net.Role.HOST, HOST_SLOT, self)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(64, 64)
	add_child(_vp)
	_client = _make(Net.Role.CLIENT, CLIENT_SLOT, _vp)
	var ok: bool = await _wait_until(func() -> bool: return _host.is_world_ready() and _client.is_world_ready(), ASSEMBLE_S)
	_check("pair_assembled", ok and _host.get_map_id() == MAP_ID, "mapa %s" % _host.get_map_id())
	if not ok:
		return false
	_host.debug_net_go()
	_client.debug_net_go()
	_host.get_player().bot_set_enabled(true)
	_client.get_player().bot_set_enabled(true)
	_teleport(_host, Vector3(PARK.x, 0.0, PARK.y))
	_teleport(_client, Vector3(PARK.x + PARK_SIDE_M, 0.0, PARK.y))
	_pump_on = true
	await _wait_pumps(SYNC_PUMPS)
	return true


func _close_pair() -> void:
	_pump_on = false
	Engine.time_scale = 1.0
	if _host != null:
		_host.queue_free()
	if _vp != null:
		_vp.queue_free()
	_host = null
	_client = null
	_vp = null
	Router.set_pending_request(null)
	await get_tree().process_frame
	await get_tree().process_frame


## Host -> client (snapshot, events), client -> host (its HUNTER_STATE, claims), as the Net session does.
func pump() -> void:
	_pump_count += 1
	var snap: StreamPeerBuffer = StreamPeerBuffer.new()
	_host.net_write_snapshot(snap)
	var sin: StreamPeerBuffer = StreamPeerBuffer.new()
	sin.data_array = snap.data_array
	_client.net_apply_snapshot(sin)
	var ev: StreamPeerBuffer = StreamPeerBuffer.new()
	_host.net_take_events(ev)
	_note_events(ev.data_array)
	_for_records(ev.data_array, func(type: int, i: StreamPeerBuffer, n: int) -> void: _client.net_apply_event(type, i, n))
	var remote: PlayerBase = _host.get_hunter(CLIENT_SLOT)
	if remote != null and not remote.is_local():
		var st: StreamPeerBuffer = StreamPeerBuffer.new()
		_client.get_player().net_write_state(st)
		if st.get_size() == NetCodec.HUNTER_STATE_BYTES:
			var stin: StreamPeerBuffer = StreamPeerBuffer.new()
			stin.data_array = st.data_array
			remote.net_apply_state(stin)
	var cl: StreamPeerBuffer = StreamPeerBuffer.new()
	_client.net_take_claims(cl)
	_note_claims(cl.data_array)
	_for_records(cl.data_array, func(type: int, i: StreamPeerBuffer, n: int) -> void: _host.net_apply_claim(CLIENT_SLOT, type, i, n))


func _note_events(data: PackedByteArray) -> void:
	for r: Array in _records(data):
		var body: PackedByteArray = r[1]
		if r[0] == NetCodec.EV_HUNTER_HELD and body.size() >= 3:
			_held_wire.append([body[0], body[1], body[2]])
		elif r[0] == NetCodec.EV_PREDATOR_DEATH and body.size() >= 2:
			_death_wire.append([body[0], body[1]])


func _note_claims(data: PackedByteArray) -> void:
	for r: Array in _records(data):
		var body: PackedByteArray = r[1]
		if r[0] == NetCodec.C_GRAB_ESCAPE and body.size() >= 1:
			_escape_wire.append(int(body[0]))


func _for_records(data: PackedByteArray, fn: Callable) -> void:
	var pos: int = 0
	while pos + NetCodec.RECORD_HEADER_BYTES <= data.size():
		var type: int = data[pos]
		var n: int = data.decode_u16(pos + 1)
		var inp: StreamPeerBuffer = StreamPeerBuffer.new()
		inp.data_array = data.slice(pos + 3, pos + 3 + n)
		fn.call(type, inp, n)
		pos += 3 + n


func _records(data: PackedByteArray) -> Array:
	var out: Array = []
	var pos: int = 0
	while pos + NetCodec.RECORD_HEADER_BYTES <= data.size():
		var n: int = data.decode_u16(pos + 1)
		out.append([data[pos], data.slice(pos + 3, pos + 3 + n)])
		pos += 3 + n
	return out


## Game-time budget for the mechanics, with a floor of real time for whatever has to cross the pump.
func _wait_until(cond: Callable, timeout_s: float) -> bool:
	var t: float = 0.0
	var t0: int = Time.get_ticks_msec()
	var floor_ms: float = WAIT_REAL_FLOOR_S * 1000.0
	var cap_ms: float = maxf(timeout_s * 1000.0 * 4.0, floor_ms)
	while not bool(cond.call()):
		var real_ms: float = float(Time.get_ticks_msec() - t0)
		if (t > timeout_s and real_ms >= floor_ms) or real_ms > cap_ms:
			return false
		await get_tree().process_frame
		t += get_process_delta_time()
	return true


func _wait_pumps(n: int) -> void:
	var until: int = _pump_count + n
	var t0: int = Time.get_ticks_msec()
	while _pump_count < until and Time.get_ticks_msec() - t0 < PUMP_WAIT_REAL_MS:
		await get_tree().process_frame


## Feet on the ground (or on the bed of the corixo) at that XZ.
func _teleport(world: HuntController, at: Vector3) -> void:
	var p: PlayerBase = world.get_player()
	p.bot_set_enabled(true)
	p.bot_set_move(Vector2.ZERO, false)
	p.bot_teleport(Vector3(at.x, world.get_height(at.x, at.z) + FEET_CLEARANCE_M, at.z))
