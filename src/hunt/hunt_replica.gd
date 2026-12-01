class_name HuntReplica
extends Node3D
## Client side of the boar replication (docs/multiplayer.md sections 4.5, 6.1 and 6.3). Creates, moves and
## kills BoarPuppet children from the host's H_SNAPSHOT and EV_* records, answers the boar getters of the
## world, predicts the local hunter's hits and queues the C_* claims for the host.
## Does not depend on HuntController: setup(world, heightmap, map_rect, crop) is enough (tests build it alone).

## A boar died on the host. kill.killer_slot says who gets the credit; killed/total are the team counts.
signal kill_confirmed(kill: KillInfo, killed: int, total: int)
## A bait was placed on the host (by anyone). at: XZ (Y = 0).
signal bait_received(at: Vector3, duration_s: float)
## EV_MESSAGE addressed to this machine (or everyone). msg: index of docs/multiplayer.md section 4.5.
signal message_received(msg: int)
## A dog marked a boar (EV_DOG_MARK): good for the whole team, whoever owns the dog.
signal dog_mark_received(boar_id: int, duration_s: float)
## The host ended the hunt. entries: Array of {slot, kills, money}.
signal hunt_end_received(outcome: int, crop_pct: float, killed: int, total: int, entries: Array)
## Rejoin (section 4.7.6): the EV_FULL_SYNC header was read and step 1 is done here; the world does step 2
## (baits, crop health) before the replayed records arrive.
signal full_sync_started(crop_pct: float)
## Rejoin, step 4: the last replayed record went through. killed/total are the ones of the sync header.
signal full_sync_finished(killed: int, total: int)
## Horde (docs/horda.md section 9.2): the host's wave state changed (or was replayed by a full sync).
signal horde_wave_received(wave: int, wave_count: int, phase: StringName, countdown_s: float, wave_total: int, killed_before: int)
## Horde level 2: the host accepted a revive (EV_HUNTER_REVIVED).
signal hunter_revived_received(target_slot: int, by_slot: int)
## Horde level 2: an ammo crate was taken (available false, taker = who) or came back (EV_AMMO_CRATE, also replayed).
signal ammo_crate_received(crate: int, available: bool, taker_slot: int)

const SPAWN_BYTES: int = 9
const HIT_BYTES: int = 8
const ATTACK_BYTES: int = 2
const DEATH_BYTES: int = 15
const SNAP_BOAR_BYTES: int = 7
const SNAP_DOG_BYTES: int = 8
const DOG_MARK_BYTES: int = 3
const DOG_CMD_BYTES: int = 2
const MARK_WIRE_SCALE: float = 10.0      # EV_DOG_MARK duration u8 in 0.1 s
const DOG_CMD_ATTACK: int = 0            # EV_DOG_CMD cmd: 0 "Pega!", 1 "Volta!"
const CLAIM_HEADER_BYTES: int = 12
const CLAIM_HIT_BYTES: int = 6
const WEIGHT_WIRE_SCALE: float = 100.0   # weight u16 in 0.01 kg
const DAMAGE_WIRE_SCALE: float = 10.0    # damage u16 in 0.1
const DIST_WIRE_SCALE: float = 10.0      # distance u16 in 0.1 m
const HEIGHT_WIRE_SCALE: float = 100.0   # origin_y i16 in cm
const DEATH_FLAG_ONE_SHOT: int = 1
const DEATH_FLAG_CLEAN: int = 2
const NO_INDEX: int = 255
const BAIT_BYTES: int = 5
const MESSAGE_BYTES: int = 2
const HUNT_END_HEADER_BYTES: int = 8
const HUNT_END_ENTRY_BYTES: int = 6
const FULL_SYNC_BYTES: int = 10          # t_ms u32, crop u16, killed u8, total u8, n_records u16
const CROP_WIRE_SCALE: float = 100.0     # crop u16 in 0.01 %
const PATCH_BYTES: int = 2
const HORDE_WAVE_BYTES: int = 7          # EV_HORDE_WAVE body
const COUNTDOWN_WIRE_SCALE: float = 10.0 # EV_HORDE_WAVE countdown u16 in 0.1 s
const SNAP_FLAG_CROP_ATTACK: int = 1     # H_SNAPSHOT flags b0
const HUNTER_REVIVED_BYTES: int = 2      # EV_HUNTER_REVIVED body: target_slot u8, by_slot u8
const AMMO_CRATE_BYTES: int = 3          # EV_AMMO_CRATE body: crate u8, available u8, taker_slot u8
const BOSS_HP_BYTES: int = 1             # EV_BOSS_HP body: pct u8 (0..100)
## Pantanal F3 (docs/plano_pantanal.md section 3.1): the predator section of H_SNAPSHOT and its two events.
const SNAP_PREDATOR_BYTES: int = 9       # id u8, kind u8, xz 2 x u16, yaw u8, state u8, target_slot u8
const PREDATOR_DEATH_BYTES: int = 6      # EV_PREDATOR_DEATH body: predator u8, kind u8, xz 2 x u16
const HUNTER_HELD_BYTES: int = 3         # EV_HUNTER_HELD body: slot u8, kind u8, on u8
const DEFAULT_INTERP_DELAY_MS: float = 200.0
const DEFAULT_THERMAL_RANGE_M: float = 150.0
## Host-clock estimate: follows the freshest snapshot at once, eases down slowly when packets come late.
const CLOCK_EASE_DOWN: float = 0.05

var _world: HuntWorld = null
var _hm: Heightmap = null
var _rect: Rect2 = Rect2()
var _crop: CropManager = null           # F5: crop mirror
var _puppets: Dictionary = {}           # boar_id -> BoarPuppet (alive and dead)
var _alive_ids: PackedInt32Array = PackedInt32Array()
var _type_ids: Array[StringName] = []
var _weapon_ids: Array[StringName] = []
var _delay_ms: float = DEFAULT_INTERP_DELAY_MS
var _clock_ms: float = 0.0
var _offset_ms: float = 0.0
var _has_offset: bool = false
var _claims: StreamPeerBuffer = StreamPeerBuffer.new()
var _pending_hits: Array = []           # [boar_id, zone index, damage q, dist q] of the shot being fired
var _pending_shot_id: int = 0
var _thermal_on: bool = false
var _thermal_range: float = DEFAULT_THERMAL_RANGE_M
var _thermal_timer: float = 0.0
var _eaten_scratch: PackedInt32Array = PackedInt32Array()
var _dogs: Dictionary = {}              # owner slot -> DogPuppet
var _dogs_seen: PackedInt32Array = PackedInt32Array()
var _predators: Dictionary = {}         # predator id -> PredatorPuppet (alive and dead)
var _predator_ids: PackedInt32Array = PackedInt32Array()   # alive ones, in the order they first showed up
var _held_by: int = -1                  # predator id that holds the local hunter; -1 = none
var _dog_breeds: Dictionary = {}        # owner slot -> breed id (roster); no entry = that slot has no dog
## Reconnecting (section 4.7.7): no charge is judged and no C_* is queued, from net_reconnect_changed(true) to
## the last replayed record of the EV_FULL_SYNC.
var _suspended: bool = false
var _replay_left: int = 0               # replayed records still to come after an EV_FULL_SYNC header
var _sync_killed: int = 0
var _sync_total: int = 0

# Counters for tests and diagnostics.
var baits_claimed: int = 0
var patches_applied: int = 0
var shots_claimed: int = 0
var hits_claimed: int = 0
var charge_hits: int = 0
var dog_commands_claimed: int = 0
var full_syncs_applied: int = 0
var revives_claimed: int = 0
var ammo_crates_claimed: int = 0
var grab_escapes_claimed: int = 0
var predator_hits_claimed: int = 0


func setup(world: HuntWorld, heightmap: Heightmap, map_rect: Rect2, crop: CropManager) -> void:
	_world = world
	_hm = heightmap
	_rect = map_rect
	_crop = crop
	_type_ids = Data.get_boar_type_ids()
	_weapon_ids = Data.get_weapon_ids()
	_delay_ms = float(Data.get_net().get("boar_interp_delay_ms", DEFAULT_INTERP_DELAY_MS))
	_thermal_range = float(Data.get_equipment(Ids.I_THERMAL_SCOPE).get("effect", {}).get("highlight_range_m",
		DEFAULT_THERMAL_RANGE_M))
	if not GameEvents.shot_fired.is_connected(_on_shot_fired):
		GameEvents.shot_fired.connect(_on_shot_fired)
	if not GameEvents.thermal_vision_changed.is_connected(_on_thermal_changed):
		GameEvents.thermal_vision_changed.connect(_on_thermal_changed)
	if not GameEvents.dog_command_requested.is_connected(request_dog_command):
		GameEvents.dog_command_requested.connect(request_dog_command)
	# Pantanal F3: the local hunter freed itself (knife or struggle, judged on this machine) -> C_GRAB_ESCAPE.
	if not GameEvents.hunter_freed.is_connected(_on_hunter_freed):
		GameEvents.hunter_freed.connect(_on_hunter_freed)


## Which slots brought which dog (the roster). The snapshot only says "slot N has a dog".
func set_dog_breeds(breeds: Dictionary) -> void:
	_dog_breeds = breeds


func _exit_tree() -> void:
	if GameEvents.hunter_freed.is_connected(_on_hunter_freed):
		GameEvents.hunter_freed.disconnect(_on_hunter_freed)
	if GameEvents.dog_command_requested.is_connected(request_dog_command):
		GameEvents.dog_command_requested.disconnect(request_dog_command)
	if GameEvents.shot_fired.is_connected(_on_shot_fired):
		GameEvents.shot_fired.disconnect(_on_shot_fired)
	if GameEvents.thermal_vision_changed.is_connected(_on_thermal_changed):
		GameEvents.thermal_vision_changed.disconnect(_on_thermal_changed)


func _process(delta: float) -> void:
	_clock_ms += delta * 1000.0
	if _thermal_on:
		_thermal_timer -= delta
		if _thermal_timer <= 0.0:
			_thermal_timer = BoarSpawner.THERMAL_REFRESH_S
			refresh_thermal()
	if not _has_offset:
		return
	var t: float = render_time_ms()
	var local: PlayerBase = _world.get_player() if _world != null else null
	var over: bool = _world == null or _world.is_hunt_over()
	for id: int in _alive_ids:
		var p: BoarPuppet = _puppets[id]
		p.update_pose(t, delta)
		if not over and not _suspended and local != null and p.try_charge_hit(local):
			charge_hits += 1
			_queue_charge_claim(id)
	for slot: int in _dogs:
		(_dogs[slot] as DogPuppet).update_pose(t, delta)
	for id: int in _predator_ids:
		var pp: PredatorPuppet = _predators[id]
		pp.update_pose(t, delta)
		# The jaws move while they drag: the local victim follows the pose this machine shows (4.3).
		if _held_by == id and local != null and local.is_held():
			local.set_held(true, pp.global_position)


# --- Clock ---------------------------------------------------------------------------------------

## Host time (ms since the hunt began) this machine shows the boars at.
func render_time_ms() -> float:
	return _clock_ms + _offset_ms - _delay_ms


func _note_host_time(t_ms: float) -> void:
	var sample: float = t_ms - _clock_ms
	if not _has_offset or sample > _offset_ms:
		_offset_ms = sample
		_has_offset = true
	else:
		_offset_ms = lerpf(_offset_ms, sample, CLOCK_EASE_DOWN)


# --- Snapshot ------------------------------------------------------------------------------------

## Boar section of H_SNAPSHOT: n u8, n x { id u8, xz 2 x u16, yaw u8, st u8 }. Reads exactly that section
## (stops at a truncated entry). Unknown ids wait for their EV_BOAR_SPAWN.
func apply_snapshot_boars(inp: StreamPeerBuffer, t_ms: int) -> void:
	if inp.get_available_bytes() < 1:
		return
	var n: int = inp.get_u8()
	_note_host_time(float(t_ms))
	for i: int in n:
		if inp.get_available_bytes() < SNAP_BOAR_BYTES:
			return
		var id: int = inp.get_u8()
		var xz: Vector2 = NetCodec.get_xz(inp, _rect)
		var yaw: float = NetCodec.u8_to_angle(inp.get_u8())
		var st: int = inp.get_u8()
		var p: BoarPuppet = _puppets.get(id) as BoarPuppet
		if p != null:
			p.push_sample(float(t_ms), xz, yaw, st)


## Dog section of H_SNAPSHOT: n u8, n x { owner u8, xz 2 x u16, yaw u8, st u8, health u8 (%) }. Reads exactly that
## section (stops at a truncated entry). A dog appears the first time its slot is listed; a slot with no breed in
## the roster is ignored.
func apply_snapshot_dogs(inp: StreamPeerBuffer, t_ms: int) -> void:
	if inp.get_available_bytes() < 1:
		return
	var n: int = inp.get_u8()
	_dogs_seen.clear()
	for i: int in n:
		if inp.get_available_bytes() < SNAP_DOG_BYTES:
			return
		var owner_slot: int = inp.get_u8()
		var xz: Vector2 = NetCodec.get_xz(inp, _rect)
		var yaw: float = NetCodec.u8_to_angle(inp.get_u8())
		var st: int = inp.get_u8()
		var health: float = float(inp.get_u8())
		var p: DogPuppet = _dogs.get(owner_slot) as DogPuppet
		if p == null:
			p = _create_dog(owner_slot, xz, yaw, health)
		if p != null:
			p.push_sample(float(t_ms), xz, yaw, st, health)
			_dogs_seen.append(owner_slot)
	# A complete section that no longer lists a dog: the host removed it (its owner left).
	for slot: int in _dogs.keys():
		if not _dogs_seen.has(slot):
			remove_dog(slot)


## Predator section of H_SNAPSHOT (pantanal F3): R_PREDATOR u8, n u8, n x { id u8, kind u8, xz 2 x u16, yaw u8,
## state u8, target_slot u8 }. Absent in a hunt without predators, so the caller only gets here when the next byte
## is R_PREDATOR. A predator appears the first time it is listed (there is no spawn event for it).
func apply_snapshot_predators(inp: StreamPeerBuffer, t_ms: int) -> void:
	if inp.get_available_bytes() < 2 or inp.data_array[inp.get_position()] != NetCodec.R_PREDATOR:
		return
	inp.get_u8()
	var n: int = inp.get_u8()
	for i: int in n:
		if inp.get_available_bytes() < SNAP_PREDATOR_BYTES:
			return
		var id: int = inp.get_u8()
		var kind_index: int = inp.get_u8()
		var xz: Vector2 = NetCodec.get_xz(inp, _rect)
		var yaw: float = NetCodec.u8_to_angle(inp.get_u8())
		var state_index: int = inp.get_u8()
		var slot: int = inp.get_u8()
		if kind_index >= NetCodec.PREDATOR_KINDS.size() or state_index >= NetCodec.PREDATOR_STATES.size():
			continue
		var kind: StringName = NetCodec.PREDATOR_KINDS[kind_index]
		var p: PredatorPuppet = _predators.get(id) as PredatorPuppet
		if p == null:
			p = _create_predator(id, kind, xz, yaw)
		if p != null:
			p.push_sample(float(t_ms), xz, yaw, NetCodec.PREDATOR_STATES[state_index], slot)


func _create_predator(id: int, kind: StringName, xz: Vector2, yaw: float) -> PredatorPuppet:
	var p: PredatorPuppet = PredatorPuppet.new()
	p.setup(id, kind, xz, yaw, _world)
	p.hit_by_local.connect(_on_predator_hit_by_local)
	add_child(p)
	_predators[id] = p
	_predator_ids.append(id)
	return p


## The local weapon hit a predator replica ("favor the shooter", docs/arquitetura.md section 8.12): the feedback is
## immediate here and the damage is claimed to the host, one C_PREDATOR_HIT per hit (predator u8, zone u8, weapon u8,
## damage u16 x0.1, dist u16 x0.1 m). A record of its own because C_SHOT's hit entries only carry boar ids.
func _on_predator_hit_by_local(p: PredatorPuppet, hit: HitInfo) -> void:
	if _suspended or _world == null or not p.alive:
		return   # reconnecting: a hit that could never be claimed is not shown either
	var zone_index: int = NetCodec.ZONES.find(hit.zone)
	var weapon_index: int = NetCodec.KNIFE_WEAPON_INDEX if hit.weapon_id == Ids.KNIFE \
		else _weapon_ids.find(hit.weapon_id)
	if zone_index < 0 or weapon_index < 0:
		return
	var at: int = _begin_claim(NetCodec.C_PREDATOR_HIT)
	_claims.put_u8(p.predator_id & 0xFF)
	_claims.put_u8(zone_index)
	_claims.put_u8(weapon_index)
	_claims.put_u16(clampi(roundi(hit.damage * DAMAGE_WIRE_SCALE), 0, 65535))
	_claims.put_u16(clampi(roundi(hit.distance_m * DIST_WIRE_SCALE), 0, 65535))
	_end_claim(at)
	predator_hits_claimed += 1
	p.play_hit(hit.zone)
	# Same signal the host's Predator emits: the hit marker and the "shot hit" of this machine (the id is a
	# predator id and no listener reads it).
	GameEvents.boar_hit.emit(p.predator_id, hit.zone, hit.damage, hit.position, hit.shot_id)


func _create_dog(owner_slot: int, xz: Vector2, yaw: float, health: float) -> DogPuppet:
	var breed: StringName = _dog_breeds.get(owner_slot, &"") as StringName
	if breed == &"" or _hm == null:
		return null
	var p: DogPuppet = DogPuppet.new()
	p.setup(owner_slot, breed, xz, yaw, _hm, _world)
	p.health_pct = health
	add_child(p)
	_dogs[owner_slot] = p
	p.set_local_owner(_world != null and owner_slot == _world.get_local_slot())
	return p


## The owner left the hunt: its dog goes with it.
func remove_dog(owner_slot: int) -> void:
	var p: DogPuppet = _dogs.get(owner_slot) as DogPuppet
	if p == null:
		return
	_dogs.erase(owner_slot)
	p.queue_free()


func get_dog_puppet(owner_slot: int) -> DogPuppet:
	return _dogs.get(owner_slot) as DogPuppet


## The dog of this machine's hunter (null until the first snapshot lists it, or if there is none).
func get_local_dog() -> DogPuppet:
	return _dogs.get(_world.get_local_slot()) as DogPuppet if _world != null else null


## C_DOG_CMD (no body): the local hunter pressed the dog key. Only if this hunter has a dog in the hunt.
func request_dog_command() -> void:
	if _suspended or _world == null or _world.is_hunt_over() or get_local_dog() == null:
		return
	var at: int = _begin_claim(NetCodec.C_DOG_CMD)
	_end_claim(at)
	dog_commands_claimed += 1


## EV_DOG_CMD: owner u8, cmd u8. The owner's HUD gets dog_command_executed; the puppet barks on "Pega!".
func _on_dog_command(inp: StreamPeerBuffer) -> void:
	var owner_slot: int = inp.get_u8()
	var cmd: int = inp.get_u8()
	var p: DogPuppet = _dogs.get(owner_slot) as DogPuppet
	if p != null:
		p.play_command(cmd)
	if _world != null and owner_slot == _world.get_local_slot():
		GameEvents.dog_command_executed.emit(Ids.CMD_ATTACK if cmd == DOG_CMD_ATTACK else Ids.CMD_RECALL)


# --- Events (host -> client) ---------------------------------------------------------------------

func apply_event(type: int, inp: StreamPeerBuffer, length: int) -> void:
	if type == NetCodec.EV_FULL_SYNC:
		if length >= FULL_SYNC_BYTES:
			_on_full_sync(inp)
		return
	_apply_record(type, inp, length)
	if _replay_left > 0:
		_replay_left -= 1
		if _replay_left == 0:
			_end_full_sync()


# --- Rejoin (sections 4.7.6 and 4.7.7) -----------------------------------------------------------

## This client lost the host and is trying to come back: stop judging charges, drop what was waiting to be
## claimed (nothing is resent on the new link) and queue no C_* until a full sync has been replayed.
func suspend() -> void:
	_suspended = true
	_replay_left = 0
	_claims.clear()
	_pending_hits.clear()
	_pending_shot_id = 0


func is_suspended() -> bool:
	return _suspended


## True from the EV_FULL_SYNC header to its last replayed record (the record being applied included).
func is_replaying() -> bool:
	return _replay_left > 0


## EV_FULL_SYNC: t_ms u32, crop u16 (x0.01 %), killed u8, total u8, n_records u16. Step 1 of section 4.7.6; the
## n_records records that follow go through the usual handlers, all of them safe to repeat.
func _on_full_sync(inp: StreamPeerBuffer) -> void:
	inp.get_u32()   # t_ms: the clock is rebuilt from the next snapshot
	var crop_pct: float = float(inp.get_u16()) / CROP_WIRE_SCALE
	_sync_killed = inp.get_u8()
	_sync_total = inp.get_u8()
	var records: int = inp.get_u16()
	suspend()
	_replay_left = records
	_has_offset = false
	for id: int in _alive_ids:
		(_puppets[id] as BoarPuppet).clear_samples()
	for slot: int in _dogs:
		(_dogs[slot] as DogPuppet).clear_samples()
	# Predators are not replayed in the sync (as EV_BOSS_HP is not): the next snapshot lists every live one again,
	# so the puppets rebuild themselves. A grab that BEGAN while this client was cut is the gap (see the F3 report).
	for id: int in _predator_ids:
		(_predators[id] as PredatorPuppet).clear_samples()
	full_syncs_applied += 1
	full_sync_started.emit(crop_pct)
	if _replay_left == 0:
		_end_full_sync()


## Step 4: charges are judged and C_* accepted again.
func _end_full_sync() -> void:
	_suspended = false
	full_sync_finished.emit(_sync_killed, _sync_total)


func _apply_record(type: int, inp: StreamPeerBuffer, length: int) -> void:
	match type:
		NetCodec.EV_BOAR_SPAWN:
			if length >= SPAWN_BYTES:
				_on_spawn(inp)
		NetCodec.EV_BOAR_HIT:
			if length >= HIT_BYTES:
				_on_hit(inp)
		NetCodec.EV_BOAR_ATTACK:
			if length >= ATTACK_BYTES:
				_on_attack(inp)
		NetCodec.EV_BOAR_DEATH:
			if length >= DEATH_BYTES:
				_on_death(inp)
		NetCodec.EV_CROP_EATEN:
			_on_crop_eaten(inp, length)
		NetCodec.EV_BAIT:
			if length >= BAIT_BYTES:
				var xz: Vector2 = NetCodec.get_xz(inp, _rect)
				bait_received.emit(Vector3(xz.x, 0.0, xz.y), float(inp.get_u8()))
		NetCodec.EV_DOG_MARK:
			if length >= DOG_MARK_BYTES:
				inp.get_u8()   # owner: the mark is for everybody
				var marked: int = inp.get_u8()
				dog_mark_received.emit(marked, float(inp.get_u8()) / MARK_WIRE_SCALE)
		NetCodec.EV_DOG_CMD:
			if length >= DOG_CMD_BYTES:
				_on_dog_command(inp)
		NetCodec.EV_MESSAGE:
			if length >= MESSAGE_BYTES:
				var target: int = inp.get_u8()
				var msg: int = inp.get_u8()
				if target == NetCodec.NO_SLOT or (_world != null and target == _world.get_local_slot()):
					message_received.emit(msg)
		NetCodec.EV_HUNT_END:
			if length >= HUNT_END_HEADER_BYTES:
				_on_hunt_end(inp, length)
		NetCodec.EV_HORDE_WAVE:
			if length >= HORDE_WAVE_BYTES:
				_on_horde_wave(inp)
		NetCodec.EV_HUNTER_REVIVED:
			if length >= HUNTER_REVIVED_BYTES:
				var target: int = inp.get_u8()
				hunter_revived_received.emit(target, inp.get_u8())
		NetCodec.EV_AMMO_CRATE:
			if length >= AMMO_CRATE_BYTES:
				var crate: int = inp.get_u8()
				var available: bool = inp.get_u8() != 0
				ammo_crate_received.emit(crate, available, inp.get_u8())
		NetCodec.EV_BOSS_HP:
			# Horde boss: pct u8 (0..100), 4 Hz while it lives and 0 once it dies. Straight to the HUD.
			if length >= BOSS_HP_BYTES:
				GameEvents.horde_boss_health_changed.emit(float(clampi(inp.get_u8(), 0, 100)))
		NetCodec.EV_PREDATOR_DEATH:
			if length >= PREDATOR_DEATH_BYTES:
				_on_predator_death(inp)
		NetCodec.EV_HUNTER_HELD:
			if length >= HUNTER_HELD_BYTES:
				_on_hunter_held(inp)


## EV_PREDATOR_DEATH: predator u8, kind u8, xz 2 x u16. The puppet plays its death (and emits predator_killed);
## a predator that was holding somebody is no longer holding it, which the host also says with EV_HUNTER_HELD.
func _on_predator_death(inp: StreamPeerBuffer) -> void:
	var id: int = inp.get_u8()
	inp.get_u8()   # kind: the puppet already knows it
	var xz: Vector2 = NetCodec.get_xz(inp, _rect)
	var p: PredatorPuppet = _predators.get(id) as PredatorPuppet
	if p == null or not p.alive:
		return
	p.die(xz)
	var at: int = _predator_ids.find(id)
	if at >= 0:
		_predator_ids.remove_at(at)


## EV_HUNTER_HELD: slot u8, kind u8, on u8. For THIS machine's hunter it starts / ends the grab, which is then
## judged here (R1: hold_damage_per_s and the escape run on the victim's machine). For an ally it is only news,
## so the HUD can show it and the player can go and shoot the predator.
func _on_hunter_held(inp: StreamPeerBuffer) -> void:
	var slot: int = inp.get_u8()
	var kind_index: int = inp.get_u8()
	var on: bool = inp.get_u8() != 0
	if kind_index >= NetCodec.PREDATOR_KINDS.size():
		return
	var kind: StringName = NetCodec.PREDATOR_KINDS[kind_index]
	var local: PlayerBase = _world.get_player() if _world != null else null
	if _world == null or slot != _world.get_local_slot() or local == null:
		if on:
			GameEvents.hunter_held.emit(slot, kind)
		else:
			GameEvents.hunter_freed.emit(slot, kind)
		return
	if not on:
		_held_by = -1
		local.set_held(false, local.global_position)
		return
	var p: PredatorPuppet = _nearest_predator(kind, local.global_position)
	var at: Vector3 = p.global_position if p != null else local.global_position
	_held_by = p.predator_id if p != null else -1
	var def: Dictionary = Data.get_predator_def(kind)
	if local.has_method(&"set_held_source"):
		local.call(&"set_held_source", kind, float(def.get("hold_damage_per_s", 0.0)),
			float(def.get("drag_speed_mps", 0.0)), float(def.get("trigger_radius_m", 0.0)),
			float(def.get("lunge_damage", 0.0)))   # the bite is applied here, on the victim's machine (R1)
	local.set_held(true, at)


## Live puppet of that kind nearest to `at` (the one that grabbed: EV_HUNTER_HELD does not carry its id).
func _nearest_predator(kind: StringName, at: Vector3) -> PredatorPuppet:
	var best: PredatorPuppet = null
	var best_d: float = INF
	var from: Vector2 = Vector2(at.x, at.z)
	for id: int in _predator_ids:
		var p: PredatorPuppet = _predators[id]
		if p.kind != kind:
			continue
		var d: float = from.distance_squared_to(p.get_xz())
		if d < best_d:
			best_d = d
			best = p
	return best


## The local hunter got free (knife, struggle): tell the host so its predator lets go (C_GRAB_ESCAPE).
func _on_hunter_freed(slot: int, _kind: StringName) -> void:
	if _world == null or slot != _world.get_local_slot() or _held_by < 0:
		return
	var predator_id: int = _held_by
	_held_by = -1
	if _suspended:
		return
	var at: int = _begin_claim(NetCodec.C_GRAB_ESCAPE)
	_claims.put_u8(predator_id & 0xFF)
	_end_claim(at)
	grab_escapes_claimed += 1


## EV_HORDE_WAVE: wave u8, wave_count u8, phase u8, countdown u16 (x0.1 s), wave_total u8, killed_before u8.
## A phase index outside NetCodec.HORDE_PHASES is ignored.
func _on_horde_wave(inp: StreamPeerBuffer) -> void:
	var wave: int = inp.get_u8()
	var wave_count: int = inp.get_u8()
	var phase_index: int = inp.get_u8()
	var countdown_s: float = float(inp.get_u16()) / COUNTDOWN_WIRE_SCALE
	var wave_total: int = inp.get_u8()
	var killed_before: int = inp.get_u8()
	if phase_index >= NetCodec.HORDE_PHASES.size():
		return
	horde_wave_received.emit(wave, wave_count, NetCodec.HORDE_PHASES[phase_index], countdown_s, wave_total, killed_before)


## H_SNAPSHOT header, crop part: health (x0.01 %) and flags b0 (boars at the crop) into the crop mirror.
func apply_crop_state(crop_pct: float, flags: int) -> void:
	if _crop == null:
		return
	_crop.set_replicated_health(crop_pct)
	_crop.set_replicated_attack((flags & SNAP_FLAG_CROP_ATTACK) != 0)


## EV_CROP_EATEN: n u8, n x patch u16 -> the same patches eaten here.
func _on_crop_eaten(inp: StreamPeerBuffer, length: int) -> void:
	if length < 1:
		return
	var n: int = inp.get_u8()
	n = mini(n, (length - 1) / PATCH_BYTES)
	_eaten_scratch.resize(n)
	for i: int in n:
		_eaten_scratch[i] = inp.get_u16()
	patches_applied += n
	if _crop != null:
		_crop.apply_eaten(_eaten_scratch)


func _on_hunt_end(inp: StreamPeerBuffer, length: int) -> void:
	var outcome: int = inp.get_u8()
	var crop_pct: float = float(inp.get_u16()) / CROP_WIRE_SCALE
	inp.get_u16()   # duration_s: each machine keeps its own (more precise) clock
	var killed: int = inp.get_u8()
	var total: int = inp.get_u8()
	var n: int = inp.get_u8()
	n = mini(n, (length - HUNT_END_HEADER_BYTES) / HUNT_END_ENTRY_BYTES)
	var entries: Array = []
	for i: int in n:
		var slot: int = inp.get_u8()
		var kills: int = inp.get_u8()
		var money: int = inp.get_u32()
		entries.append({"slot": slot, "kills": kills, "money": money})
	hunt_end_received.emit(outcome, crop_pct, killed, total, entries)


func _on_spawn(inp: StreamPeerBuffer) -> void:
	var id: int = inp.get_u8()
	var type_index: int = inp.get_u8()
	var weight: float = float(inp.get_u16()) / WEIGHT_WIRE_SCALE
	var xz: Vector2 = NetCodec.get_xz(inp, _rect)
	var yaw: float = NetCodec.u8_to_angle(inp.get_u8())
	if _puppets.has(id) or type_index >= _type_ids.size():
		return
	var type_id: StringName = _type_ids[type_index]
	var p: BoarPuppet = BoarPuppet.new()
	p.setup(id, type_id, weight, xz, yaw, _hm, _world.get_horde_level() if _world != null else 0, _world)
	p.hit_by_local.connect(_on_local_hit)
	add_child(p)
	_puppets[id] = p
	_alive_ids.append(id)
	GameEvents.boar_spawned.emit(id, type_id, weight)


func _on_hit(inp: StreamPeerBuffer) -> void:
	var id: int = inp.get_u8()
	var zone_index: int = inp.get_u8()
	var shot_id: int = inp.get_u32()
	var damage: float = float(inp.get_u16()) / DAMAGE_WIRE_SCALE
	var p: BoarPuppet = _puppets.get(id) as BoarPuppet
	if p == null or not p.alive or zone_index >= NetCodec.ZONES.size():
		return
	if _world != null and NetCodec.shot_slot(shot_id) == _world.get_local_slot():
		return   # this machine already showed its own hit (prediction)
	var zone: StringName = NetCodec.ZONES[zone_index]
	p.play_hit_feedback(zone)
	GameEvents.boar_hit.emit(id, zone, damage, p.get_zone_position(zone), shot_id)


func _on_attack(inp: StreamPeerBuffer) -> void:
	var id: int = inp.get_u8()
	var victim: int = inp.get_u8()
	var p: BoarPuppet = _puppets.get(id) as BoarPuppet
	if p == null or (_world != null and victim == _world.get_local_slot()):
		return   # the local victim already played it when it judged the charge
	p.play_attack()


func _on_death(inp: StreamPeerBuffer) -> void:
	var id: int = inp.get_u8()
	var xz: Vector2 = NetCodec.get_xz(inp, _rect)
	var yaw: float = NetCodec.u8_to_angle(inp.get_u8())
	var killer: int = inp.get_u8()
	var zone_index: int = inp.get_u8()
	var flags: int = inp.get_u8()
	var reward: int = inp.get_u32()
	var killed: int = inp.get_u8()
	var total: int = inp.get_u8()
	var p: BoarPuppet = _puppets.get(id) as BoarPuppet
	if p == null or not p.alive:
		return
	p.die(xz, yaw)
	var at: int = _alive_ids.find(id)
	if at >= 0:
		_alive_ids.remove_at(at)
	var kill: KillInfo = KillInfo.new()
	kill.boar_id = id
	kill.type_id = p.type_id
	kill.weight_kg = p.weight_kg
	kill.killing_zone = NetCodec.ZONES[zone_index] if zone_index < NetCodec.ZONES.size() else Ids.ZONE_BODY
	kill.one_shot = (flags & DEATH_FLAG_ONE_SHOT) != 0
	kill.clean_kill = (flags & DEATH_FLAG_CLEAN) != 0
	kill.reward_money = reward
	kill.position = p.global_position
	kill.killer_slot = killer
	kill_confirmed.emit(kill, killed, total)


# --- Prediction and claims (client -> host) ------------------------------------------------------

## The local weapon hit a puppet zone: show it now and keep it for this shot's C_SHOT.
func _on_local_hit(p: BoarPuppet, hit: HitInfo) -> void:
	var zone_index: int = NetCodec.ZONES.find(hit.zone)
	if zone_index < 0 or _suspended:
		return   # reconnecting: the hit could never be claimed, so it is not shown either
	if _pending_hits.is_empty():
		_pending_shot_id = hit.shot_id
	elif hit.shot_id != _pending_shot_id:
		_pending_hits.clear()   # a shot that never reached shot_fired: drop it
		_pending_shot_id = hit.shot_id
	_pending_hits.append([p.boar_id, zone_index,
		clampi(roundi(hit.damage * DAMAGE_WIRE_SCALE), 0, 65535),
		clampi(roundi(hit.distance_m * DIST_WIRE_SCALE), 0, 65535)])
	p.play_hit_feedback(hit.zone)
	GameEvents.boar_hit.emit(p.boar_id, hit.zone, hit.damage * p.zone_multiplier(hit.zone), hit.position, hit.shot_id)


## shot_fired comes after the pellets of the same shot (weapon.gd): close its C_SHOT. A miss is claimed
## too (n = 0): the host's boars hear every shot.
## C_SHOT: shot_id u32, weapon u8, origin xz 2 x u16, origin_y i16 (cm), n u8, n x { boar u8, zone u8,
## damage u16 (x0.1), dist u16 (x0.1 m) }.
func _on_shot_fired(weapon_id: StringName, origin: Vector3, _direction: Vector3, _noise_radius_m: float) -> void:
	if _world == null or not is_inside_tree():
		return
	if _suspended:
		_pending_hits.clear()
		_pending_shot_id = 0
		return
	var shot_id: int = _pending_shot_id if not _pending_hits.is_empty() \
		else NetCodec.make_shot_id(_world.get_local_slot(), 0)
	var n: int = mini(_pending_hits.size(), 255)
	var weapon_index: int = NetCodec.KNIFE_WEAPON_INDEX if weapon_id == Ids.KNIFE else _weapon_ids.find(weapon_id)
	var at: int = _begin_claim(NetCodec.C_SHOT)
	_claims.put_u32(shot_id)
	_claims.put_u8(weapon_index if weapon_index >= 0 and weapon_index < NO_INDEX else NO_INDEX)
	NetCodec.put_xz(_claims, _rect, origin.x, origin.z)
	_claims.put_16(clampi(roundi(origin.y * HEIGHT_WIRE_SCALE), -32768, 32767))
	_claims.put_u8(n)
	for i: int in n:
		var h: Array = _pending_hits[i]
		_claims.put_u8(int(h[0]) & 0xFF)
		_claims.put_u8(int(h[1]))
		_claims.put_u16(int(h[2]))
		_claims.put_u16(int(h[3]))
	_end_claim(at)
	shots_claimed += 1
	hits_claimed += n
	_pending_hits.clear()
	_pending_shot_id = 0


## C_CHARGE_HIT: boar u8.
func _queue_charge_claim(boar_id: int) -> void:
	var at: int = _begin_claim(NetCodec.C_CHARGE_HIT)
	_claims.put_u8(boar_id & 0xFF)
	_end_claim(at)


## C_BAIT: xz 2 x u16. The local hunter used a corn bait; the host places the one that attracts boars.
func queue_bait_claim(at: Vector3) -> void:
	if _suspended:
		return
	var pos: int = _begin_claim(NetCodec.C_BAIT)
	NetCodec.put_xz(_claims, _rect, at.x, at.z)
	_end_claim(pos)
	baits_claimed += 1


## Horde level 2, C_REVIVE: target_slot u8. The local hunter finished holding interact next to that hunter.
func queue_revive_claim(target_slot: int) -> void:
	if _suspended:
		return
	var at: int = _begin_claim(NetCodec.C_REVIVE)
	_claims.put_u8(target_slot & 0xFF)
	_end_claim(at)
	revives_claimed += 1


## Horde level 2, C_AMMO_CRATE: crate u8. The local hunter pressed interact at that available crate and needs ammo.
func queue_ammo_crate_claim(crate: int) -> void:
	if _suspended:
		return
	var at: int = _begin_claim(NetCodec.C_AMMO_CRATE)
	_claims.put_u8(crate & 0xFF)
	_end_claim(at)
	ammo_crates_claimed += 1


func take_claims(out: StreamPeerBuffer) -> void:
	if _claims.get_size() == 0 or _suspended:
		return
	out.put_data(_claims.data_array)
	_claims.clear()


func _begin_claim(type: int) -> int:
	var at: int = _claims.get_position()
	_claims.put_u8(type)
	_claims.put_u16(0)
	return at


func _end_claim(at: int) -> void:
	var end: int = _claims.get_position()
	_claims.seek(at + 1)
	_claims.put_u16(end - at - NetCodec.RECORD_HEADER_BYTES)
	_claims.seek(end)


# --- Thermal scope (local item, section 6.6): same rule as BoarSpawner on the host -----------------

func _on_thermal_changed(active: bool) -> void:
	_thermal_on = active
	_thermal_timer = 0.0
	if not active:
		for id: int in _alive_ids:
			(_puppets[id] as BoarPuppet).set_highlight(false)


## Highlights the live puppets within highlight_range_m of the local hunter.
func refresh_thermal() -> void:
	var local: PlayerBase = _world.get_player() if _world != null else null
	if local == null:
		return
	var from: Vector2 = Vector2(local.global_position.x, local.global_position.z)
	for id: int in _alive_ids:
		var p: BoarPuppet = _puppets[id]
		p.set_highlight(from.distance_to(p.get_xz()) <= _thermal_range)


func is_thermal_on() -> bool:
	return _thermal_on


# --- Getters for the world (same answers the spawner gives on the host) --------------------------

func get_alive_ids() -> PackedInt32Array:
	return _alive_ids


func get_puppet(boar_id: int) -> BoarPuppet:
	return _puppets.get(boar_id) as BoarPuppet


func get_boar_position(boar_id: int) -> Vector3:
	var p: BoarPuppet = _puppets.get(boar_id) as BoarPuppet
	return p.global_position if p != null and p.is_inside_tree() else Vector3.INF


func get_boar_type(boar_id: int) -> StringName:
	var p: BoarPuppet = _puppets.get(boar_id) as BoarPuppet
	return p.type_id if p != null else &""


func get_boar_zone_position(boar_id: int, zone: StringName) -> Vector3:
	var p: BoarPuppet = _puppets.get(boar_id) as BoarPuppet
	return p.get_zone_position(zone) if p != null and p.is_inside_tree() else Vector3.INF


## --- Predator getters (the same answers the HazardManager gives on the host) ---

func get_predator_ids() -> PackedInt32Array:
	return _predator_ids


func get_predator_puppet(predator_id: int) -> PredatorPuppet:
	return _predators.get(predator_id) as PredatorPuppet


func get_predator_position(predator_id: int) -> Vector3:
	var p: PredatorPuppet = _predators.get(predator_id) as PredatorPuppet
	return p.global_position if p != null and p.is_inside_tree() else Vector3.INF


func get_predator_kind(predator_id: int) -> StringName:
	var p: PredatorPuppet = _predators.get(predator_id) as PredatorPuppet
	return p.kind if p != null else &""


func get_predator_state(predator_id: int) -> StringName:
	var p: PredatorPuppet = _predators.get(predator_id) as PredatorPuppet
	return p.get_state() if p != null else &""


func get_nearest_boar_position(from: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	var best_d: float = INF
	var at: Vector2 = Vector2(from.x, from.z)
	for id: int in _alive_ids:
		var p: BoarPuppet = _puppets[id]
		var d: float = at.distance_squared_to(p.get_xz())
		if d < best_d:
			best_d = d
			best = p.global_position
	return best
