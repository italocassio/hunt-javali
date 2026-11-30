class_name NetCodec
extends RefCounted
## Wire constants and quantization shared by packages A, B and N. See docs/multiplayer.md section 4.

const PROTOCOL_VERSION: int = 2   ## 2 since 0.9.16 (F3 of docs/plano_pantanal.md): R_PREDATOR / EV_HUNTER_HELD / C_GRAB_ESCAPE on the wire
const LANE_STATE: int = 0
const LANE_EVENT: int = 1
const FRAME_HEADER_BYTES: int = 5      # lane u8, seq u16, ack u16
const RECORD_HEADER_BYTES: int = 3     # type u8, len u16
const HUNTER_STATE_BYTES: int = 14
const NO_SLOT: int = 255

# Link / lobby (event lane)
const L_READY: int = 0x10
const L_LOBBY: int = 0x11
const L_START: int = 0x12
const L_LOADED: int = 0x13
const L_GO: int = 0x14
const L_NEED_RELAY: int = 0x15
# Host -> client
const H_SNAPSHOT: int = 0x20           # state lane
const EV_BOAR_SPAWN: int = 0x21
const EV_BOAR_HIT: int = 0x22
const EV_BOAR_ATTACK: int = 0x23
const EV_BOAR_DEATH: int = 0x24
const EV_CROP_EATEN: int = 0x25
const EV_BAIT: int = 0x26
const EV_DOG_MARK: int = 0x27
const EV_DOG_CMD: int = 0x28
const EV_MESSAGE: int = 0x29
const EV_HUNT_END: int = 0x2A
const EV_FULL_SYNC: int = 0x2B         # header of a rejoin sync, followed by replayed records (section 4.7.6)
const EV_HORDE_WAVE: int = 0x2C        # horde wave state (docs/horda.md section 9)
const EV_HUNTER_REVIVED: int = 0x2D    ## Horde level 2: target_slot u8, by_slot u8
const EV_AMMO_CRATE: int = 0x2E        ## Horde level 2: crate u8, available u8, taker_slot u8 (255 = nobody)
const EV_BOSS_HP: int = 0x2F           ## Horde level 2: health of the boss of the last wave, pct u8 (0..100)
## Pantanal hazards (docs/plano_pantanal.md section 3.1). R_PREDATOR rides inside the H_SNAPSHOT body;
## the two EV_* are their own records. The host alone decides predators; zone hazards never go on the wire.
const R_PREDATOR: int = 0x31           ## in H_SNAPSHOT: id u8, kind u8, x u16, z u16, yaw u8, state u8, target_slot u8
const EV_PREDATOR_DEATH: int = 0x32    ## predator u8, kind u8, x u16, z u16
const EV_HUNTER_HELD: int = 0x33       ## slot u8, kind u8, on u8
# Client -> host
const C_STATE: int = 0x40              # state lane
const C_SHOT: int = 0x41
const C_CHARGE_HIT: int = 0x42
const C_BAIT: int = 0x43
const C_DOG_CMD: int = 0x44
const C_REVIVE: int = 0x45             ## Horde level 2: target_slot u8
const C_AMMO_CRATE: int = 0x46         ## Horde level 2: crate u8
const C_GRAB_ESCAPE: int = 0x47        ## Pantanal: the client freed itself from a predator — predator u8
## Pantanal: the client's weapon hit a predator. C_SHOT carries boar ids only, so a predator needs its own
## claim, or no client could ever kill one (acceptance criterion 5 of docs/plano_pantanal.md: the ally kills
## the caiman and frees whoever it holds). Validated like a C_SHOT hit: alive, damage <= weapon damage,
## dist <= weapon range, and the host's own distance within net.hit_claim_tolerance_m.
const C_PREDATOR_HIT: int = 0x48       ## predator u8, zone u8, weapon u8, damage u16 (x0.1), dist u16 (x0.1 m)
const KNIFE_WEAPON_INDEX: int = 254    ## C_SHOT weapon byte of a knife swing (data/weapons.json never reaches 254 entries)

# Hunter state flags
const HF_CROUCH: int = 1
const HF_AIM: int = 2
const HF_SPRINT: int = 4
const HF_ALIVE: int = 8
const HF_RELOAD: int = 16
const HF_UNARMED: int = 32             # binoculars / item in hand
const HF_AWAY: int = 64                # set by the host for a hunter that is silent / reconnecting
const HF_DOWNED: int = 128             ## Horde level 2: down and bleeding out (HF_ALIVE clear)

const BOAR_STATES: Array[StringName] = [&"wander", &"to_crop", &"eat", &"to_bait", &"alert", &"flee",
	&"scrape", &"charge", &"recover", &"bayed", &"held", &"dead"]
const DOG_STATES: Array[StringName] = [&"follow", &"seek", &"point", &"bay", &"hold", &"retreat", &"return"]
const ZONES: Array[StringName] = [&"head", &"vital", &"body", &"rear", &"dog"]
# Horde (docs/horda.md section 9). Wire index = position in the array; unknown index = contract / intermission.
const MODES: Array[StringName] = [&"contract", &"horde"]              # mode u8 of L_LOBBY and L_START
const HORDE_PHASES: Array[StringName] = [&"intermission", &"wave"]    # phase u8 of EV_HORDE_WAVE
const MAX_BOARS_PER_HUNT: int = 255    # boar ids are u8 on the wire (1..255): total of a whole hunt
# Pantanal hazards (docs/plano_pantanal.md). Wire index = position in the array, like BOAR_STATES.
const PREDATOR_KINDS: Array[StringName] = [&"caiman", &"anaconda"]
const PREDATOR_STATES: Array[StringName] = [&"submerged", &"basking", &"stalk", &"lunge", &"hold", &"retreat"]
const MAX_PREDATORS_PER_HUNT: int = 4  # also the draw-call budget of section 13.1


static func make_shot_id(slot: int, counter: int) -> int:
	return (slot << 24) | (counter & 0xFFFFFF)


static func shot_slot(shot_id: int) -> int:
	return (shot_id >> 24) & 0xFF


static func put_xz(out: StreamPeerBuffer, rect: Rect2, x: float, z: float) -> void:
	out.put_u16(clampi(roundi((x - rect.position.x) / rect.size.x * 65535.0), 0, 65535))
	out.put_u16(clampi(roundi((z - rect.position.y) / rect.size.y * 65535.0), 0, 65535))


static func get_xz(inp: StreamPeerBuffer, rect: Rect2) -> Vector2:
	var qx: int = inp.get_u16()
	var qz: int = inp.get_u16()
	return Vector2(rect.position.x + float(qx) / 65535.0 * rect.size.x,
		rect.position.y + float(qz) / 65535.0 * rect.size.y)


static func angle_to_u8(rad: float) -> int:
	return posmod(roundi(rad / TAU * 256.0), 256)


static func u8_to_angle(q: int) -> float:
	return float(q) / 256.0 * TAU


static func angle_to_u16(rad: float) -> int:
	return posmod(roundi(rad / TAU * 65536.0), 65536)


static func u16_to_angle(q: int) -> float:
	return float(q) / 65536.0 * TAU


## Wrap-aware "a is newer than b" for u16 sequence numbers.
static func seq_newer(a: int, b: int) -> bool:
	return ((a - b) & 0xFFFF) != 0 and ((a - b) & 0xFFFF) < 0x8000
