class_name Player
extends PlayerBase
## First-person hunter (docs §6.8, §8). Origin = feet, yaw on this node, pitch on Head.
## Reads keyboard/mouse through input actions, touch through TouchControls, and exposes the
## PlayerBase contract plus the bot hooks used by the tests.

signal weapon_changed(slot: int, weapon_id: StringName)
signal aim_changed(aiming: bool)

# --- Feel constants (not balance: balance lives in data/game.json and data/weapons.json) ---
const DRAW_TIME_S: float = 0.45               # weapon switch lockout
const FIRE_BUFFER_S: float = 0.2              # a tap slightly early still fires
const RECOIL_DECAY_TIME_CONSTANTS: float = 4.6   # recover_s = this many time constants
const RECOIL_YAW_JITTER: float = 0.25         # sideways kick as a fraction of the pitch kick
const CAMERA_ROLL_PER_DEG: float = 0.35       # roll jitter (deg) per degree of recoil
const CAMERA_PUNCH_PER_DEG: float = 0.012     # camera push back (m) per degree of recoil
const CAMERA_SHAKE_RATE: float = 18.0         # 1/s decay of the shake
const SCOPE_FADE_START: float = 0.6           # ads_t where the scoped weapon starts to fade out
const SCOPE_HIDE_WEAPON_AT: float = 0.95      # docs §7.3
const ZOOM_STEPS: float = 6.0                 # wheel steps across the zoom range
const CROUCH_HOLD_S: float = 0.35             # keyboard: longer than this = hold, shorter = toggle
const SPRINT_FORWARD_MIN: float = 0.5
const MOVING_SPEED_MIN: float = 0.5
const STRIDE_M: float = 2.1
const STEP_CROUCH_DB: float = -8.0
const KNOCKBACK_DECAY: float = 7.0
const HEARTBEAT_INTERVAL_S: float = 0.9
const BREATH_INTERVAL_S: float = 1.4          # F2: panting sound repeat while exhausted
const EXHAUSTED_TEXT: String = "Sem fôlego! Ande para recuperar."
const EXHAUSTED_TEXT_DRINK_KEY: String = "Sem fôlego! Tome um energético (%s) ou ande para recuperar."   # F3, keyboard
const EXHAUSTED_TEXT_DRINK_TOUCH: String = "Sem fôlego! Toque no energético ou ande para recuperar."     # F3, touch
const STAMINA_FALLBACK: Dictionary = {        # same as the seed in data/game.json "stamina"; only if the block is missing
	"max": 100.0, "sprint_drain_per_s": 10.0, "regen_per_s": 6.0, "regen_delay_s": 1.0, "recover_threshold": 35.0,
	"exhausted_message_s": 2.5, "exhausted_message_interval_s": 30.0,
}
const DEATH_FALL_S: float = 0.8
const DEATH_EYE_HEIGHT_M: float = 0.3
const DEATH_ROLL_DEG: float = 70.0
const DOWNED_FALL_S: float = 0.6              # horde revive: camera drop to the ground when going down
const DOWNED_EYE_HEIGHT_M: float = 0.45       # docs/plano_horda_nivel2.md 4.7
const DOWNED_ROLL_DEG: float = 20.0
const REVIVE_ROLL_RECOVER_S: float = 0.5      # the downed roll fades out over this after a revive
const CONFINE_HINT_TEXT: String = "Fique dentro do cercado da fazenda."
const BOT_AIM_TIME_FALLBACK_S: float = 0.2
const SPEED_QUANT_MPS: float = 0.05           # wire: speed u8 in steps of 0.05 m/s (docs/multiplayer.md 4.5)
const NO_WEAPON_INDEX: int = 255
const DEFAULT_MAP_RECT: Rect2 = Rect2(-128.0, -128.0, 256.0, 256.0)   # only if no world was given
const STEP_FX_MAX_ACTIVE: int = 2             # pantanal 1.0: splash / mud puffs alive at once (13.1: at most 6 particle systems)
const STEP_FX_FREE_MULT: float = 1.5          # an effect is freed this many lifetimes after it starts
const SWAY_RATE_X_RAD_S: float = 1.7          # hazard aim sway: two incommensurate sines, so it never repeats visibly
const SWAY_RATE_Y_RAD_S: float = 2.3
const SWAY_FALLBACK_DEG: float = 0.5          # hazards.json "aim_sway_deg" (degrees of wobble per 1.0 of extra sway_mult)
## Held by a predator (docs/plano_pantanal.md 4.3 and 7): the context line and, on touch, the label of the Tiro
## button, which becomes the knife swing. Final PT-BR text.
const HELD_HINT_TEXT: String = "Esfaqueie para se soltar!"
const HELD_DAMAGE_PULSE_S: float = 1.0        # the hold damage lands once a second, like the other hazards (not at 60 Hz)

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _holder: WeaponHolder = $Head/Camera3D/WeaponHolder
@onready var _shape_node: CollisionShape3D = $CollisionShape3D

var _cfg: Dictionary = {}
var _request: HuntRequest = null
var _world: HuntWorld = null
var _items: ItemBelt = null
var _hands: ItemHands = null                 # item gestures in first person; weapon hides while one plays (docs/plano_itens_animados.md 2.3)
var _weapon_hidden_by_hands: bool = false     # last _update_aim saw a gesture on screen: the weapon comes back with a draw
var _knife: Knife = null                      # F4: null when the data has no knife (no swing, no touch button)
var _hud: Node = null
var _spectator: SpectatorCamera = null
var _weapons: Array[Weapon] = []
var _slot: int = 0

var _health: float = 100.0
var _max_health: float = 100.0
var _alive: bool = true
var _input_enabled: bool = true
var _reconnect_lock: bool = false             # own lock while Net reconnects; never touches _input_enabled (docs 4.7.7)
var _set_up: bool = false

var _pitch: float = 0.0
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _shake: float = 0.0
var _crouching: bool = false
var _crouch_press_t: float = -1.0
var _eye_height: float = 1.65
var _sprinting: bool = false
var _ads_t: float = 0.0
var _aim_active: bool = false
var _zoom_value: float = 1.0
var _switch_left: float = 0.0
var _fire_buffer: float = 0.0
var _ignore_fire_until_release: bool = false
var _fire_was_down: bool = false
var _was_captured: bool = false
var _knock: Vector3 = Vector3.ZERO
var _stride: float = 0.0
var _heartbeat_t: float = 0.0
var _stamina_cfg: Dictionary = {}
var _stamina: float = 100.0                   # F2: 0.._stamina_max
var _exhausted: bool = false
var _regen_wait: float = 0.0                  # seconds left before the stamina starts to come back
var _breath_t: float = 0.0
var _exhausted_msg_wait: float = 0.0          # seconds before the exhausted message may show again (0 = may show)
var _death_t: float = -1.0
var _thermal_emitted: bool = false
var _mouse_sens: float = 1.0
var _touch_sens: float = 1.0
var _invert_y: bool = false
var _speed_h: float = 0.0
var _gravity: float = 9.8
var _net_shot_seq: int = 0                    # wraps at 256; remote machines play the shot when it changes
var _weapon_ids: Array[StringName] = []       # Data order: wire index of a weapon

var _bot: bool = false
var _bot_move: Vector2 = Vector2.ZERO
var _bot_sprint: bool = false
var _bot_aim: bool = false
var _bot_interact: bool = false
var _bot_interact_pressed: bool = false       # latched by bot_set_interact(true): a one-frame press is never missed

# Horde level rules (docs/plano_horda_nivel2.md section 2). Empty level config = contract / horde level 1 behaviour.
var _ammo_infinite: bool = true               # horde only: has_infinite_reserve() = is_horde() and this
var _ammo_counted: bool = false               # horde with counted ammo: crates refill up to the cap
var _reserve_cap_mags: int = 0
var _start_reserve_mags: int = 0
var _revive_cfg: Dictionary = {}
var _confine_cfg: Dictionary = {}
var _downed: bool = false
var _down_t: float = 0.0
var _down_from_eye: float = 1.65
var _bleed_left: float = 0.0
var _hunt_over: bool = false
var _death_roll_from: float = 0.0
var _roll_extra: float = 0.0                  # leftover downed roll, fading after a revive
var _revive_target: int = -1
var _revive_progress: float = 0.0
var _reviving: bool = false                   # holding interact on a target: no move, fire, aim, reload or switch
var _revive_retry: Dictionary = {}            # slot -> seconds during which that target is ignored
var _interact_was_held: bool = false          # interact last frame: a press (edge) takes an ammo crate
var _crate_target: int = -1                   # ammo crate a press of interact takes now; -1 = none
var _confine_hint_wait: float = 0.0
# Pantanal hazards (docs/plano_pantanal.md 3, 4.2): the HazardManager pushes the state at 10 Hz, the Player applies it.
var _hz_speed_mult: float = 1.0
var _hz_blocks_sprint: bool = false
var _hz_drain_per_s: float = 0.0
var _hz_noise_m: float = 0.0
var _hz_sway_mult: float = 1.0
var _statuses: Dictionary = {}                # Ids.S_* -> bool; the only source of get_status
var _step_fx_active: int = 0
# Held by a predator (docs/plano_pantanal.md 4.3). Judged on THIS machine, whatever the role (R1): the predator
# (host) or the EV_HUNTER_HELD of the replica (client) only says "you are held, by this kind, from there".
var _held: bool = false
var _held_by: Vector3 = Vector3.ZERO          # where the jaws are: the look cone points at it and the drag pulls there
var _held_kind: StringName = &""
var _held_damage_per_s: float = 0.0
var _held_drag_mps: float = 0.0
var _held_jaws_m: float = 0.0                 # the drag stops this close to the jaws (the predator's trigger_radius_m)
var _held_bite: float = 0.0                   # lunge_damage: applied here, on the victim's machine, as the grab starts (R1)
var _held_t: float = 0.0                      # seconds held: frees itself at grab.struggle_s
var _held_knife: float = 0.0                  # knife damage dealt since the grab: frees at grab.knife_escape_damage
var _held_pulse: float = 0.0
var _held_acc: float = 0.0


func _ready() -> void:
	_cfg = Data.get_game().get("player", {})
	_max_health = float(_cfg.get("max_health", 100.0))
	_health = _max_health
	_stamina_cfg = Data.get_game().get("stamina", {})
	_stamina = _stamina_value("max")
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_eye_height = float(_cfg.get("standing_eye_height_m", 1.65))
	_head.position.y = _eye_height
	_camera.fov = float(_cfg.get("base_fov_deg", 75.0))
	collision_mask = Layers.MASK_PLAYER_BODY   # terrain, props and the horde fence (docs/plano_horda_nivel2.md C1)
	_shape_node.shape = _shape_node.shape.duplicate()
	_apply_capsule(float(_cfg.get("capsule_height_m", 1.8)))
	floor_snap_length = 0.4
	_weapon_ids = Data.get_weapon_ids()
	_read_settings()
	GameEvents.settings_changed.connect(_on_settings_changed)
	GameEvents.net_reconnect_changed.connect(_on_net_reconnect_changed)
	_reconnect_lock = Net.is_reconnecting()


func _exit_tree() -> void:
	if _thermal_emitted:
		_thermal_emitted = false
		GameEvents.thermal_vision_changed.emit(false)


# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

func setup(request: HuntRequest, world: HuntWorld) -> void:
	_request = request
	_world = world
	slot = Net.get_local_slot()
	_set_up = true
	_reset_stamina()
	_items = ItemBelt.new()
	_items.name = "ItemBelt"
	add_child(_items)
	_items.setup(request, self, world)
	_items.use_started.connect(_on_item_use_started)
	_items.use_finished.connect(_on_item_use_finished)
	_items.binoculars_changed.connect(_on_binoculars_changed)

	_read_level_rules(request, world)
	var ids: Array[StringName] = request.weapon_ids.duplicate()
	if request.is_horde():
		ids = Data.get_weapon_ids()   # horde: every weapon, in file order (docs/horda.md section 7)
	if ids.is_empty():
		ids.append(Ids.W_CARBINE_22)
	for weapon_id: StringName in ids:
		var weapon: Weapon = Weapon.new()
		weapon.name = "Weapon_%s" % weapon_id
		add_child(weapon)
		if not weapon.setup(weapon_id, _items.reserve_mult, request.is_horde() and _ammo_infinite):
			push_error("Player.setup: unknown weapon '%s'" % weapon_id)
			weapon.queue_free()
			continue
		if _ammo_counted:
			weapon.ammo_reserve = roundi(float(weapon.def["mag_size"]) * float(_start_reserve_mags) * _items.reserve_mult)
		weapon.fired.connect(_on_weapon_fired.bind(weapon))
		weapon.dry_fired.connect(_on_weapon_dry_fired.bind(weapon))
		weapon.cycle_started.connect(_on_weapon_cycle.bind(weapon))
		weapon.reload_started.connect(_on_weapon_reload_started.bind(weapon))
		weapon.round_loaded.connect(_on_round_loaded.bind(weapon))
		weapon.reload_finished.connect(_on_weapon_reload_finished.bind(weapon))
		weapon.reload_cancelled.connect(_on_weapon_reload_cancelled.bind(weapon))
		_weapons.append(weapon)
		_holder.add_view(weapon_id)
	_camera.far = _resolve_view_distance(request)
	_camera.make_current()
	_slot = 0
	if not _weapons.is_empty():
		_holder.select(0)
		_holder.play_draw(DRAW_TIME_S)
		_reset_zoom()
	_setup_knife(request)
	_setup_hands()
	_hud = AssetLoader.instantiate(ScenePaths.HUD)
	if _hud != null:
		add_child(_hud)
		_hud.call("bind", self, world)
	if not GameEvents.hunt_ended.is_connected(_on_hunt_ended):
		GameEvents.hunt_ended.connect(_on_hunt_ended)
	if not GameEvents.player_died.is_connected(_on_local_died):
		GameEvents.player_died.connect(_on_local_died)
	if not GameEvents.hunt_started.is_connected(_on_hunt_started):
		GameEvents.hunt_started.connect(_on_hunt_started)


## The knife (F4, docs/plano_faca_mochila_folego.md 2.6): level from the request, clamped by the Knife to
## 1..Data.get_upgrade_level_count. No knife in the data = no Knife node at all. Built before the HUD, which
## asks get_knife_level() to decide on the touch button.
func _setup_knife(request: HuntRequest) -> void:
	var knife: Knife = Knife.new()
	knife.name = "Knife"
	add_child(knife)
	if not knife.setup(request.knife_level, _holder):
		knife.queue_free()
		return
	knife.swing_started.connect(_on_knife_swing_started)
	_knife = knife


## The knife view leaves its rest pose once the hunt starts (the pre-warm compiled its materials, risk R3).
## The hunt always begins with the weapon in the hand, never with the knife.
func _on_hunt_started(_started: HuntRequest) -> void:
	if _knife != null:
		_knife.set_equipped(false)
		_knife.set_rest_visible(false)
	if _hands != null:
		_hands.set_rest_visible(false)


## The item hands (docs/plano_itens_animados.md 2.3): built after the ItemBelt and the WeaponHolder views.
func _setup_hands() -> void:
	_hands = ItemHands.new()
	_hands.name = "ItemHands"
	add_child(_hands)
	_hands.setup(_items, _holder)


## Horde level rules: ammo, revive and confinement blocks of Data.get_horde_level(world.get_horde_level()).
func _read_level_rules(request: HuntRequest, world: HuntWorld) -> void:
	var level_cfg: Dictionary = {}
	if request.is_horde() and world != null:
		level_cfg = Data.get_horde_level(world.get_horde_level())
	var ammo: Dictionary = level_cfg.get("ammo", {})
	_ammo_infinite = bool(ammo.get("infinite", true))
	_ammo_counted = request.is_horde() and not _ammo_infinite
	_reserve_cap_mags = int(ammo.get("reserve_cap_mags", 0)) if _ammo_counted else 0
	_start_reserve_mags = int(ammo.get("start_reserve_mags", 0)) if _ammo_counted else 0
	_revive_cfg = level_cfg.get("revive", {})
	_confine_cfg = level_cfg.get("confine", {})


func _resolve_view_distance(request: HuntRequest) -> float:
	var quality: String = String(request.quality)
	if quality == "":
		var setting: Variant = Profile.get_setting("quality")
		quality = String(setting) if setting != null else "auto"
	if quality == "auto":
		quality = "low" if InputSetup.is_touch_mode() else "medium"
	var presets: Dictionary = Data.get_game().get("quality_presets", {})
	var preset: Dictionary = presets.get(quality, presets.get("medium", {}))
	return float(preset.get("view_distance_m", _camera.far))


func _read_settings() -> void:
	_mouse_sens = _setting_float("mouse_sensitivity", 1.0)
	_touch_sens = _setting_float("touch_sensitivity", 1.0)
	var inv: Variant = Profile.get_setting("invert_y")
	_invert_y = bool(inv) if inv != null else false
	_holder.left_handed = Profile.get_setting("left_handed") == true


func _setting_float(key: String, fallback: float) -> float:
	var v: Variant = Profile.get_setting(key)
	return float(v) if v != null else fallback


func _on_settings_changed(key: String, _value: Variant) -> void:
	if key in ["mouse_sensitivity", "touch_sensitivity", "invert_y", "left_handed"]:
		_read_settings()


# ---------------------------------------------------------------------------
# PlayerBase contract
# ---------------------------------------------------------------------------

func apply_damage(amount: float, source_position: Vector3, knockback_mps: float = 0.0) -> void:
	if not _alive or amount <= 0.0:
		return
	var reduction: float = _items.damage_reduction if _items != null else 0.0
	var final_amount: float = amount * (1.0 - reduction)
	_health = maxf(_health - final_amount, 0.0)
	var away: Vector3 = global_position - source_position
	away.y = 0.0
	if knockback_mps > 0.0 and away.length_squared() > 0.0001:
		_knock += away.normalized() * knockback_mps
	_shake = maxf(_shake, final_amount * 0.1)
	GameEvents.player_damaged.emit(final_amount, source_position, _health)
	if _health <= 0.0:
		if _can_go_down():
			_go_down()
		else:
			_die()
	else:
		Sfx.play(&"player_hurt")


func heal(amount: float) -> void:
	if not _alive or amount <= 0.0:
		return
	set_status(Ids.S_BLEEDING, false)   # the medkit is the answer to the stingray's bleeding (docs/plano_pantanal.md 4.3)
	var before: float = _health
	_health = minf(_health + amount, _max_health)
	var healed: float = _health - before
	if healed <= 0.0:
		return
	Sfx.play(&"player_heal")
	GameEvents.player_healed.emit(healed, _health)


func is_alive() -> bool:
	return _alive


func get_health() -> float:
	return _health


func get_max_health() -> float:
	return _max_health


func get_eye_position() -> Vector3:
	if is_inside_tree() and _head != null:
		return _head.global_position
	return global_position + Vector3(0.0, _eye_height, 0.0)


func get_look_direction() -> Vector3:
	if is_inside_tree() and _camera != null:
		return -_camera.global_transform.basis.z
	return -global_transform.basis.z


func is_crouching() -> bool:
	return _crouching


func get_noise_radius() -> float:
	if _speed_h < MOVING_SPEED_MIN:
		return 0.0
	var base: float = float(_cfg.get("noise_radius_walk_m", 0.0))
	if _crouching:
		base = float(_cfg.get("noise_radius_crouch_m", 0.0))
	elif _sprinting:
		base = float(_cfg.get("noise_radius_sprint_m", 0.0))
	return maxf(base, _hz_noise_m)   # water and mud are louder than the step, never quieter


## Pantanal hazards (docs/plano_pantanal.md 3, 4.2). The HazardManager (a package B node) pushes this at 10 Hz; the
## Player applies it in movement (speed, sprint, stamina drain), in the noise it makes and in the aim wobble.
## speed_mult 1 / sway_mult 1 / the rest 0 or false = nothing is acting on the hunter.
func set_hazard_state(speed_mult: float, blocks_sprint: bool, stamina_drain_per_s: float, noise_radius_m: float,
		sway_mult: float) -> void:
	_hz_speed_mult = maxf(speed_mult, 0.0)
	_hz_blocks_sprint = blocks_sprint
	_hz_drain_per_s = maxf(stamina_drain_per_s, 0.0)
	_hz_noise_m = maxf(noise_radius_m, 0.0)
	_hz_sway_mult = maxf(sway_mult, 1.0)


## Turns a status (Ids.S_*) on or off; emits GameEvents.hunter_status_changed only when it changes.
func set_status(status: StringName, on: bool) -> void:
	if bool(_statuses.get(status, false)) == on:
		return
	_statuses[status] = on
	GameEvents.hunter_status_changed.emit(slot, status, on)


func get_status(status: StringName) -> bool:
	return bool(_statuses.get(status, false))


## Numbers of the predator that is grabbing (pushed by the Predator on the host, or by the HuntReplica from the
## kind byte of EV_HUNTER_HELD) right before set_held(true, ...). Package B hands package A the data, the same
## way set_hazard_state does; grab.struggle_s and grab.knife_escape_damage are read here from hazards.json.
func set_held_source(kind: StringName, damage_per_s: float, drag_speed_mps: float, jaws_m: float,
		bite_damage: float = 0.0) -> void:
	_held_kind = kind
	_held_damage_per_s = maxf(damage_per_s, 0.0)
	_held_drag_mps = maxf(drag_speed_mps, 0.0)
	_held_jaws_m = maxf(jaws_m, 0.0)
	_held_bite = maxf(bite_damage, 0.0)


## Caught by a predator (docs/plano_pantanal.md 4.3): movement locked, look clamped to a cone of
## grab.look_half_angle_deg around by_position, Ids.S_HELD on, hold_damage_per_s per second and a drag towards
## the jaws. Calling it again while held only updates where the jaws are (the predator moves while it drags).
## Three ways out, all decided here: the knife (grab.knife_escape_damage), struggling (grab.struggle_s) and the
## predator letting go (an ally killed it) — the last one is this same method with held = false.
func set_held(held: bool, by_position: Vector3) -> void:
	if held and (not _alive or _downed):
		return
	if held:
		_held_by = by_position
		if _held:
			return
		_held = true
		_held_t = 0.0
		_held_knife = 0.0
		_held_pulse = 0.0
		_held_acc = 0.0
		set_status(Ids.S_HELD, true)
		_fire_buffer = 0.0
		_reset_revive()
		set_knife_equipped(true)   # R5: no new action — `fire` already swings whatever is in the hand
		_clamp_held_look()
		GameEvents.hunter_held.emit(slot, _held_kind)
		GameEvents.hud_message_requested.emit(HELD_HINT_TEXT, _grab_value("struggle_s", 0.0))
		# The bite that caught him is damage on the hunter, so it is applied here and nowhere else (R1). Last of
		# all, because it may kill or down him, and both paths clear the grab.
		if _held_bite > 0.0:
			apply_damage(_held_bite, by_position)
		return
	if not _held:
		return
	_held = false
	_flush_held_damage()
	set_status(Ids.S_HELD, false)
	set_knife_equipped(false)
	GameEvents.hunter_freed.emit(slot, _held_kind)


func is_held() -> bool:
	return _held


## Knife damage accumulated since the grab (tests and HUD).
func get_held_knife_damage() -> float:
	return _held_knife


## Seconds held so far (tests): the hunter frees itself at grab.struggle_s.
func get_held_s() -> float:
	return _held_t


func _grab_value(key: String, fallback: float) -> float:
	return float((Data.get_hazards().get("grab", {}) as Dictionary).get(key, fallback))


## One frame of the grab: the damage pulse, the struggle clock and the look cone tracking the jaws.
func _update_held(delta: float) -> void:
	if not _held:
		return
	_clamp_held_look()
	_held_t += delta
	_held_acc += _held_damage_per_s * delta
	_held_pulse += delta
	if _held_pulse >= HELD_DAMAGE_PULSE_S:
		_held_pulse = 0.0
		_flush_held_damage()
	if _held and _held_t >= _grab_value("struggle_s", 0.0):
		set_held(false, _held_by)   # struggled free


func _flush_held_damage() -> void:
	if _held_acc <= 0.0:
		return
	var amount: float = _held_acc
	_held_acc = 0.0
	apply_damage(amount, _held_by)


## A knife swing while held counts towards grab.knife_escape_damage, whether or not the blade found a HitZone:
## the hunter is stabbing what has him. The predator's own health is only touched by the hit the weapon resolves.
func _note_held_knife_swing() -> void:
	if not _held:
		return
	_held_knife += get_knife_damage()
	if _held_knife >= _grab_value("knife_escape_damage", 0.0):
		set_held(false, _held_by)


## Yaw clamped to a cone of grab.look_half_angle_deg around the direction to the jaws.
func _clamp_held_look() -> void:
	if not _held or not is_inside_tree():
		return
	var to: Vector2 = Vector2(_held_by.x - global_position.x, _held_by.z - global_position.z)
	if to.length_squared() < 0.0001:
		return
	var center: float = atan2(-to.x, -to.y)   # yaw that faces the jaws (forward = -Z, as on this node)
	var half: float = deg_to_rad(_grab_value("look_half_angle_deg", 180.0))
	rotation.y = center + clampf(angle_difference(center, rotation.y), -half, half)


## Stamina 0..1 (F2).
func get_stamina_frac() -> float:
	return _stamina / maxf(_stamina_value("max"), 0.001)


## Where the exhaustion ends, as a fraction of the maximum (the mark on the HUD bar).
func get_stamina_recover_frac() -> float:
	return clampf(_stamina_value("recover_threshold") / maxf(_stamina_value("max"), 0.001), 0.0, 1.0)


func is_exhausted() -> bool:
	return _exhausted


## Adds frac x max stamina (capped at the maximum); reaching the recover threshold ends the exhaustion. Dead or downed: nothing.
func restore_stamina(frac: float) -> void:
	if not _alive or frac <= 0.0:
		return
	_stamina = minf(_stamina + frac * _stamina_value("max"), _stamina_value("max"))
	if _exhausted and _stamina >= _stamina_value("recover_threshold"):
		_exhausted = false


## Sandbox and tests only: clamps to 0..max; 0 turns the exhaustion on, at or above the threshold turns it off.
func debug_set_stamina(value: float) -> void:
	_stamina = clampf(value, 0.0, _stamina_value("max"))
	if _stamina <= 0.0:
		_exhausted = true
	elif _stamina >= _stamina_value("recover_threshold"):
		_exhausted = false


## F3: the exhausted message names the energy drink when one is left in the backpack (docs/plano 2.11).
func _exhausted_text() -> String:
	if _items == null or _items.get_count(Ids.I_ENERGY_DRINK) <= 0:
		return EXHAUSTED_TEXT
	if InputSetup.is_touch_mode():
		return EXHAUSTED_TEXT_DRINK_TOUCH
	return EXHAUSTED_TEXT_DRINK_KEY % InputSetup.get_key_label(&"use_energy_drink")


func _stamina_value(key: String) -> float:
	return float(_stamina_cfg.get(key, STAMINA_FALLBACK[key]))


func _reset_stamina() -> void:
	_stamina = _stamina_value("max")
	_exhausted = false
	_regen_wait = 0.0
	_breath_t = 0.0


## F2, once per physics frame, alive only (docs/plano_faca_mochila_folego.md 2.6). _sprinting was already decided with
## `not _exhausted`, so an exhausted hunter walks and makes walking noise even with sprint held.
func _update_stamina(delta: float) -> void:
	if not _alive:
		return
	_exhausted_msg_wait = maxf(_exhausted_msg_wait - delta, 0.0)
	var drain: float = _hz_drain_per_s + (_stamina_value("sprint_drain_per_s") if _sprinting else 0.0)
	if drain > 0.0:   # sprinting, and/or deep water or mud (HazardManager)
		_stamina = maxf(_stamina - drain * delta, 0.0)
		_regen_wait = _stamina_value("regen_delay_s")
		if _stamina <= 0.0:
			_exhausted = true
			if _exhausted_msg_wait <= 0.0:
				_exhausted_msg_wait = _stamina_value("exhausted_message_interval_s")
				GameEvents.hud_message_requested.emit(_exhausted_text(), _stamina_value("exhausted_message_s"))
	else:
		_regen_wait = maxf(_regen_wait - delta, 0.0)
		if _regen_wait <= 0.0:
			_stamina = minf(_stamina + _stamina_value("regen_per_s") * delta, _stamina_value("max"))
	if _exhausted and _stamina >= _stamina_value("recover_threshold"):
		_exhausted = false
	if _exhausted:
		_breath_t -= delta
		if _breath_t <= 0.0:
			_breath_t = BREATH_INTERVAL_S
			Sfx.play(&"breath_tired")
	else:
		_breath_t = 0.0


## Knife level 1..max (F4); 0 when the data has no knife: there is no swing and no touch button.
func get_knife_level() -> int:
	return _knife.get_level() if _knife != null else 0


## Damage of one swing of the current level, before the zone multiplier.
func get_knife_damage() -> float:
	return _knife.get_damage() if _knife != null else 0.0


## True during the swing_s lock: no shot, no aim, no reload, no weapon switch and no item.
func is_knife_swinging() -> bool:
	return _knife != null and _knife.is_swinging()


## 1 right after a swing .. 0 ready (the veil of the touch button).
func get_knife_cooldown_frac() -> float:
	return _knife.get_cooldown_frac() if _knife != null else 0.0


## True while the knife is in the hand (jogo 0.9.9): the weapon view is hidden, `fire` swings and there is no aim,
## no reload and no gun shot until the hunter asks for a weapon again.
func is_knife_equipped() -> bool:
	return _knife != null and _knife.is_equipped()


## Puts the knife in the hand, or the weapon back. Instant, no draw time. Equipping is refused without a knife in the
## data, dead, downed, spectating, while reviving an ally, with the binoculars up, with an item in use, during a weapon
## switch and during the swing lock; putting it back is refused only during the swing lock. Returns true when the knife
## is in the requested state after the call.
func set_knife_equipped(on: bool) -> bool:
	if _knife == null:
		return not on
	if on == _knife.is_equipped():
		return true
	if is_knife_swinging():
		return false
	if _held and not on:
		return false   # held by a predator: the knife cannot go back on the belt until he is free (4.3)
	if on and not _can_equip_knife():
		return false
	if not _knife.set_equipped(on):
		return false
	if on:
		_holster_weapon()
	return true


## The `knife` action (X / the Faca button): knife in the hand, or back to the weapon that was in the hand.
## Returns the state after the call (true = knife in the hand).
func toggle_knife() -> bool:
	set_knife_equipped(not is_knife_equipped())
	return is_knife_equipped()


## Gates of equipping: the blocks of docs 1.4 minus the cadence (which only holds back the swing).
func _can_equip_knife() -> bool:
	if not _alive or _downed or _reviving or is_spectating():
		return false
	if not _input_open() and not _bot:
		return false
	return _switch_left <= 0.0 and not _items_busy() and not is_binocular_view()


func get_display_name() -> String:
	var name_setting: Variant = Profile.get_setting("player_name")
	return String(name_setting) if name_setting != null else ""


## Writes exactly NetCodec.HUNTER_STATE_BYTES (docs/multiplayer.md 4.5, HUNTER_STATE).
func net_write_state(out: StreamPeerBuffer) -> void:
	var rect: Rect2 = _world.get_map_rect() if _world != null else DEFAULT_MAP_RECT
	NetCodec.put_xz(out, rect, global_position.x, global_position.z)
	out.put_16(clampi(roundi(global_position.y * 100.0), -32768, 32767))
	out.put_u16(NetCodec.angle_to_u16(rotation.y))
	out.put_8(clampi(roundi(get_pitch_deg()), -127, 127))
	out.put_u8(clampi(roundi(_speed_h / SPEED_QUANT_MPS), 0, 255))
	var flags: int = 0
	if _crouching:
		flags |= NetCodec.HF_CROUCH
	if _aim_active:
		flags |= NetCodec.HF_AIM
	if _sprinting:
		flags |= NetCodec.HF_SPRINT
	if _alive:
		flags |= NetCodec.HF_ALIVE
	if _downed:
		flags |= NetCodec.HF_DOWNED
	if is_reloading():
		flags |= NetCodec.HF_RELOAD
	if is_binocular_view() or _items_busy():
		flags |= NetCodec.HF_UNARMED
	out.put_u8(flags)
	var w: Weapon = _weapon()
	var index: int = _weapon_ids.find(w.weapon_id) if w != null else -1
	out.put_u8(index if index >= 0 else NO_WEAPON_INDEX)
	out.put_u8(clampi(ceili(_health), 0, 255))
	out.put_u8(_net_shot_seq & 0xFF)


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	if not enabled:
		_fire_buffer = 0.0
		if _thermal_emitted:
			_thermal_emitted = false
			GameEvents.thermal_vision_changed.emit(false)


## True while gameplay input is read: enabled by the owner and not locked by a reconnection.
func _input_open() -> bool:
	return _input_enabled and not _reconnect_lock


## Reconnecting client (docs/multiplayer.md 4.7.7): input reads behave as set_input_enabled(false) through a lock of
## its own, so the pause can open and close without unlocking. The pause itself keeps working ("Sair da cacada").
func _on_net_reconnect_changed(active: bool) -> void:
	_reconnect_lock = active
	if active:
		_fire_buffer = 0.0
		_fire_was_down = false
		if _set_up and not _bot:
			InputSetup.release_all_actions()
		_update_thermal()


func is_input_locked_by_reconnect() -> bool:
	return _reconnect_lock


func get_current_weapon_id() -> StringName:
	var w: Weapon = _weapon()
	return w.weapon_id if w != null else &""


func get_ammo_in_mag() -> int:
	var w: Weapon = _weapon()
	return w.ammo_in_mag if w != null else 0


func get_ammo_reserve() -> int:
	var w: Weapon = _weapon()
	return w.ammo_reserve if w != null else 0


func is_reloading() -> bool:
	var w: Weapon = _weapon()
	return w != null and w.is_reloading()


# ---------------------------------------------------------------------------
# Extra public API used by the HUD and touch controls (same package)
# ---------------------------------------------------------------------------

func get_weapon() -> Weapon:
	return _weapon()


func get_weapon_count() -> int:
	return _weapons.size()


## Ids of the carried weapons in slot order: index i is the action weapon_{i+1} and the value of get_weapon_slot().
func get_weapon_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for weapon: Weapon in _weapons:
		ids.append(weapon.weapon_id)
	return ids


## Sandbox and tests only: sets the health without a signal, without damage and never to zero.
func debug_set_health(hp: float) -> void:
	_health = clampf(hp, 1.0, get_max_health())


func has_infinite_reserve() -> bool:
	return _request != null and _request.is_horde() and _ammo_infinite


## True if some weapon's reserve is below mag_size x reserve_cap_mags (counted-ammo horde level only).
func needs_ammo() -> bool:
	if not _ammo_counted:
		return false
	for weapon: Weapon in _weapons:
		if weapon.ammo_reserve < _reserve_cap(weapon):
			return true
	return false


## Ammo crate: every weapon gets mags magazines into its reserve, up to the cap. Returns the rounds added.
func add_ammo_mags(mags: int) -> int:
	if not _ammo_counted or mags <= 0:
		return 0
	var total: int = 0
	for weapon: Weapon in _weapons:
		var added: int = mini(mags * int(weapon.def["mag_size"]), _reserve_cap(weapon) - weapon.ammo_reserve)
		if added <= 0:
			continue
		weapon.ammo_reserve += added
		total += added
		weapon.ammo_changed.emit()
	if total > 0:
		GameEvents.ammo_picked_up.emit(total)
		Sfx.play(&"ammo_pickup")
	return total


func _reserve_cap(weapon: Weapon) -> int:
	return int(weapon.def["mag_size"]) * _reserve_cap_mags


func is_downed() -> bool:
	return _downed


## Stands a downed hunter up with that health. No-op unless downed (a bleed-out that won the race stays dead).
func revive(health: float) -> void:
	if not _downed:
		return
	_downed = false
	_alive = true
	_health = clampf(health, 1.0, _max_health)
	_bleed_left = 0.0
	_eye_height = _head.position.y          # rises back from the ground at the crouch rate
	_roll_extra = _camera.rotation.z
	_heartbeat_t = 0.0
	_reset_stamina()
	_ignore_fire_until_release = true       # a fire button still held must not shoot on the way up
	_fire_buffer = 0.0
	_bot_interact_pressed = false           # a press made while down takes no crate on the way up
	for weapon: Weapon in _weapons:
		weapon.set_process(true)
	_switch_left = DRAW_TIME_S
	_holder.set_weapon_hidden(false)
	_holder.play_draw(DRAW_TIME_S)
	Sfx.play(&"revive_done")
	GameEvents.player_revived.emit(_health)


func get_bleed_out_left_s() -> float:
	return _bleed_left if _downed and _bleed_out_s() > 0.0 else 0.0


func get_revive_target_slot() -> int:
	return _revive_target if _alive else -1


func get_revive_progress() -> float:
	return _revive_progress if _alive else 0.0


func get_ammo_crate_target() -> int:
	return _crate_target if _alive else -1


func get_weapon_slot() -> int:
	return _slot


func get_items() -> ItemBelt:
	return _items


func get_camera() -> Camera3D:
	return _camera


func get_weapon_holder() -> WeaponHolder:
	return _holder


func get_ads_t() -> float:
	return _ads_t


func is_aiming() -> bool:
	return _aim_active


func is_sprinting() -> bool:
	return _sprinting


func is_binocular_view() -> bool:
	return _items != null and _items.is_binoculars_active()


## 0..1 opacity of the scope overlay (scoped weapons) or binocular view.
func get_scope_t() -> float:
	if is_binocular_view():
		return smoothstep(0.0, 1.0, _ads_t)
	var w: Weapon = _weapon()
	if w != null and w.is_scoped():
		return smoothstep(SCOPE_FADE_START, 1.0, _ads_t)
	return 0.0


func get_zoom_value() -> float:
	return _zoom_value


func get_zoom_range() -> Vector2:
	if is_binocular_view():
		var z: float = _items.get_binoculars_zoom()
		return Vector2(z, z)
	var w: Weapon = _weapon()
	if w == null:
		return Vector2.ONE
	return Vector2(w.get_def_float("ads_zoom_min"), w.get_def_float("ads_zoom_max"))


func has_zoom_range() -> bool:
	var r: Vector2 = get_zoom_range()
	return r.y > r.x + 0.001


func get_zoom_fraction() -> float:
	var r: Vector2 = get_zoom_range()
	if r.y <= r.x:
		return 0.0
	return clampf((_zoom_value - r.x) / (r.y - r.x), 0.0, 1.0)


func set_zoom_fraction(t: float) -> void:
	var r: Vector2 = get_zoom_range()
	_zoom_value = lerpf(r.x, r.y, clampf(t, 0.0, 1.0))


func step_zoom(direction: int) -> void:
	var r: Vector2 = get_zoom_range()
	if r.y <= r.x:
		return
	_zoom_value = clampf(_zoom_value + float(direction) * (r.y - r.x) / ZOOM_STEPS, r.x, r.y)


func get_fov_deg() -> float:
	return _camera.fov


## Current half-angle of the bullet cone in degrees (dynamic crosshair).
func get_spread_deg() -> float:
	var w: Weapon = _weapon()
	if w == null:
		return 0.0
	return w.get_spread_deg(_ads_t, _move_frac()) + _sway_deg()


## Half-angle of the aim wobble in degrees (0 = steady). It also widens the dynamic crosshair.
func _sway_deg() -> float:
	if _hz_sway_mult <= 1.0:
		return 0.0
	return (_hz_sway_mult - 1.0) * float(Data.get_hazards().get("aim_sway_deg", SWAY_FALLBACK_DEG))


func has_thermal() -> bool:
	return _items != null and _items.thermal_range_m > 0.0


func get_world() -> HuntWorld:
	return _world


## Camera pitch in degrees (positive = looking up), without recoil.
func get_pitch_deg() -> float:
	return rad_to_deg(_pitch)


func get_request() -> HuntRequest:
	return _request


func is_bot() -> bool:
	return _bot


## Touch look pad feeds raw pixel deltas here.
func apply_touch_look(rel_px: Vector2) -> void:
	if not _can_look():
		return
	var step: Vector2 = Vector2(rel_px.x, rel_px.y * float(_cfg.get("touch_pitch_mult", 1.0)))
	_apply_look(step * deg_to_rad(float(_cfg.get("touch_deg_per_px", 0.115))) * _touch_sens)


func request_pause() -> void:
	if _hud != null and (_alive or _downed) and not _bot:
		_hud.call("open_pause")


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _bot or not _input_open() or not (_alive or _downed):
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if motion.device == InputEvent.DEVICE_ID_EMULATION or InputSetup.is_touch_active() \
				or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_apply_look(motion.relative * deg_to_rad(float(_cfg.get("mouse_deg_per_px", 0.12))) * _mouse_sens)
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.device != InputEvent.DEVICE_ID_EMULATION \
				and not InputSetup.is_touch_mode() and not InputSetup.is_touch_active() and not get_tree().paused \
				and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_ignore_fire_until_release = true   # the capturing click must not shoot


func _can_look() -> bool:
	return (_alive or _downed) and _input_open() and not _bot


func _apply_look(rel_rad: Vector2) -> void:
	var scale_factor: float = _sensitivity_scale()
	var dy: float = rel_rad.y * (1.0 if _invert_y else -1.0)
	rotation.y -= rel_rad.x * scale_factor
	var max_pitch: float = deg_to_rad(float(_cfg.get("max_pitch_deg", 85.0)))
	_pitch = clampf(_pitch + dy * scale_factor, -max_pitch, max_pitch)
	_holder.add_look(Vector2(rel_rad.x, -dy) * scale_factor)
	_clamp_held_look()   # held by a predator: the look never leaves the cone around the jaws (4.3)


## Sensitivity shrinks in proportion to the zoom (tan(fov/2) ratio).
func _sensitivity_scale() -> float:
	var base: float = deg_to_rad(float(_cfg.get("base_fov_deg", 75.0)))
	return tan(deg_to_rad(_camera.fov) * 0.5) / tan(base * 0.5)


func _read_move() -> Vector2:
	if _downed or _reviving or _held:
		return Vector2.ZERO   # held by a predator: the only way out is the knife or struggling (4.3)
	if _bot:
		return _bot_move
	if not _input_open() or not _alive:
		return Vector2.ZERO
	var v: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return Vector2(v.x, -v.y)


func _want_aim() -> bool:
	if not _alive or _reviving or _held or is_knife_equipped():
		return false   # the knife drops the aim as if the button had been released; it comes back when it goes away
	if _bot:
		return _bot_aim
	return _input_open() and Input.is_action_pressed(&"aim")


func _fire_allowed_by_input() -> bool:
	if _bot or InputSetup.is_touch_mode():
		return true
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _ignore_fire_until_release


# ---------------------------------------------------------------------------
# Frame update
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _death_t >= 0.0:
		_update_death(delta)
		return
	if _downed:
		_update_downed(delta)
		_update_web_pause()
		return
	if _knife != null:
		_knife.tick(delta)
	_update_held(delta)
	_pump_discrete_input(delta)
	_update_revive(delta)
	_update_ammo_crate()
	_update_aim(delta)
	_update_camera(delta)
	_update_web_pause()
	_update_heartbeat(delta)
	_holder.ads_t = _ads_t
	_holder.move_frac = _move_frac() if is_on_floor() else 0.0


func _pump_discrete_input(delta: float) -> void:
	_switch_left = maxf(_switch_left - delta, 0.0)
	_fire_buffer = maxf(_fire_buffer - delta, 0.0)
	if not _input_open() or not _alive or _bot:
		return
	if Input.is_action_just_released(&"fire"):
		_ignore_fire_until_release = false
	if not Input.is_action_pressed(&"fire"):
		_ignore_fire_until_release = false
	var fire_down: bool = Input.is_action_pressed(&"fire")
	var fire_pressed: bool = fire_down and not _fire_was_down and _fire_allowed_by_input()   # edge: robust to event order
	_fire_was_down = fire_down
	if is_knife_equipped():
		# Knife in the hand (0.9.9): one click of fire is one swing, never a buffered one and never a burst while held.
		_fire_buffer = 0.0
		if fire_pressed:
			_try_knife()
	elif fire_pressed:
		_fire_buffer = FIRE_BUFFER_S
	if _reviving:
		_fire_buffer = 0.0
	if _fire_buffer > 0.0 and _fire_allowed_by_input() and _try_fire():
		_fire_buffer = 0.0
	if Input.is_action_just_pressed(&"reload"):
		_start_reload()
	if Input.is_action_just_pressed(&"weapon_1"):
		_select_weapon(0)
	if Input.is_action_just_pressed(&"weapon_2"):
		_select_weapon(1)
	if Input.is_action_just_pressed(&"weapon_3"):
		_select_weapon(2)
	if Input.is_action_just_pressed(&"weapon_4"):
		_select_weapon(3)
	if Input.is_action_just_pressed(&"weapon_5"):
		_select_weapon(4)
	if Input.is_action_just_pressed(&"weapon_6"):
		_select_weapon(5)
	if Input.is_action_just_pressed(&"weapon_swap"):
		_select_weapon((_slot + 1) % maxi(_weapons.size(), 1))
	if Input.is_action_just_pressed(&"knife"):
		toggle_knife()
	if _items != null and not _reviving and not is_knife_swinging():
		for item_id: StringName in InputSetup.ITEM_ACTIONS:
			if Input.is_action_just_pressed(InputSetup.ITEM_ACTIONS[item_id] as StringName) and _item_allowed(item_id):
				_items.use_item(item_id)
	if Input.is_action_just_pressed(&"dog_command"):
		GameEvents.dog_command_requested.emit()
	if Input.is_action_just_pressed(&"zoom_in"):
		step_zoom(1)
	if Input.is_action_just_pressed(&"zoom_out"):
		step_zoom(-1)
	_update_crouch_input(delta)


func _update_crouch_input(delta: float) -> void:
	if Input.is_action_just_pressed(&"crouch"):
		_crouching = not _crouching
		_crouch_press_t = 0.0
	elif Input.is_action_pressed(&"crouch") and _crouch_press_t >= 0.0:
		_crouch_press_t += delta
	elif Input.is_action_just_released(&"crouch"):
		# Keyboard: holding Ctrl crouches only while held. Touch button toggles.
		if _crouch_press_t >= CROUCH_HOLD_S and not InputSetup.is_touch_mode():
			_crouching = false
		_crouch_press_t = -1.0


func _update_aim(delta: float) -> void:
	var binoc: bool = is_binocular_view()
	var wants: bool = (_want_aim() or binoc) and _alive and _can_aim()
	var w: Weapon = _weapon()
	var time_s: float = BOT_AIM_TIME_FALLBACK_S
	if w != null:
		time_s = maxf(w.get_def_float("ads_time_s"), 0.01)
	var previous: float = _ads_t
	_ads_t = move_toward(_ads_t, 1.0 if wants else 0.0, delta / time_s)
	var aim_now: bool = wants and not binoc
	if aim_now != _aim_active:
		_aim_active = aim_now
		aim_changed.emit(_aim_active)
		if w != null and w.is_scoped():
			Sfx.play(&"scope_in" if aim_now else &"scope_out")
		_update_thermal()
	if is_zero_approx(previous - _ads_t) and not wants:
		pass
	# Scoped weapon disappears once the overlay is (almost) opaque; binoculars hide it entirely.
	# The knife hides it too: it takes its place for as long as it is in the hand (F4, 0.9.9).
	var hide_weapon: bool = binoc or (w != null and w.is_scoped() and _ads_t >= SCOPE_HIDE_WEAPON_AT)
	var hands_showing: bool = _hands != null and _hands.is_showing()
	_weapon_hidden_by_hands = hands_showing
	_holder.set_weapon_hidden(hide_weapon or not _alive or is_knife_equipped() or hands_showing)


func _can_aim() -> bool:
	return not _items_busy() and not is_reloading()


func _items_busy() -> bool:
	return _items != null and _items.is_busy()


## The binoculars and the knife are exclusive (0.9.9): the binoculars never come up with the knife in the hand, and
## the knife never comes out with the binoculars up (_can_equip_knife). Every other item works with the knife out.
func _item_allowed(item_id: StringName) -> bool:
	if _held:
		return false   # held by a predator: both hands are on the knife (4.3)
	return not (is_knife_equipped() and item_id == Ids.I_BINOCULARS)


func _update_thermal() -> void:
	var active: bool = has_thermal() and _aim_active and _alive and _input_open()
	if active != _thermal_emitted:
		_thermal_emitted = active
		GameEvents.thermal_vision_changed.emit(active)


func _update_camera(delta: float) -> void:
	var zoom_target: float = _zoom_value
	if is_binocular_view():
		zoom_target = _items.get_binoculars_zoom()
	var zoom_eff: float = lerpf(1.0, maxf(zoom_target, 1.0), smoothstep(0.0, 1.0, _ads_t))
	var base: float = deg_to_rad(float(_cfg.get("base_fov_deg", 75.0)))
	_camera.fov = rad_to_deg(2.0 * atan(tan(base * 0.5) / zoom_eff))
	# Recoil recovery (exponential), camera shake decay.
	var w: Weapon = _weapon()
	var recover_s: float = 0.2 if w == null else maxf(w.get_def_float("recoil_recover_s"), 0.02)
	var k: float = 1.0 - exp(-RECOIL_DECAY_TIME_CONSTANTS / recover_s * delta)
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, k)
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, k)
	_shake = lerpf(_shake, 0.0, 1.0 - exp(-CAMERA_SHAKE_RATE * delta))
	_head.rotation.x = _pitch + _recoil_pitch
	_head.rotation.y = _recoil_yaw
	if _hz_sway_mult > 1.0 and _alive:   # swarmed or in deep water: the aim wobbles (the shot follows the camera)
		var wobble: float = deg_to_rad(_sway_deg())
		var sway_t: float = float(Time.get_ticks_msec()) * 0.001
		_head.rotation.x += wobble * sin(sway_t * SWAY_RATE_X_RAD_S)
		_head.rotation.y += wobble * sin(sway_t * SWAY_RATE_Y_RAD_S + 1.3)
	_roll_extra = move_toward(_roll_extra, 0.0, deg_to_rad(DOWNED_ROLL_DEG) / REVIVE_ROLL_RECOVER_S * delta)
	_camera.rotation.z = deg_to_rad(_shake * CAMERA_ROLL_PER_DEG) * sin(Time.get_ticks_msec() * 0.05) + _roll_extra
	_camera.position.z = _shake * CAMERA_PUNCH_PER_DEG
	# Eye height follows the crouch.
	var stand_h: float = float(_cfg.get("standing_eye_height_m", 1.65))
	var crouch_h: float = float(_cfg.get("crouch_eye_height_m", 1.05))
	var rate: float = (stand_h - crouch_h) / maxf(float(_cfg.get("crouch_transition_s", 0.2)), 0.01)
	_eye_height = move_toward(_eye_height, crouch_h if _crouching else stand_h, rate * delta)
	_head.position.y = _eye_height
	var cap_stand: float = float(_cfg.get("capsule_height_m", 1.8))
	var cap_crouch: float = float(_cfg.get("crouch_capsule_height_m", 1.2))
	var t: float = inverse_lerp(stand_h, crouch_h, _eye_height)
	_apply_capsule(lerpf(cap_stand, cap_crouch, clampf(t, 0.0, 1.0)))


func _apply_capsule(height: float) -> void:
	var capsule: CapsuleShape3D = _shape_node.shape as CapsuleShape3D
	capsule.height = height
	_shape_node.position.y = height * 0.5


func _update_web_pause() -> void:
	if _bot or not _set_up:
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _was_captured and not captured and (_alive or _downed) and _input_enabled and not InputSetup.is_touch_mode() \
			and not get_tree().paused:
		request_pause()   # browser released the pointer lock (docs §11)
	_was_captured = captured


func _update_heartbeat(delta: float) -> void:
	if not _alive:
		return
	if _health / maxf(_max_health, 1.0) > float(_cfg.get("low_health_frac", 0.3)):
		_heartbeat_t = 0.0
		return
	_heartbeat_t -= delta
	if _heartbeat_t <= 0.0:
		_heartbeat_t = HEARTBEAT_INTERVAL_S
		Sfx.play(&"heartbeat")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _set_up and not _bot and (_alive or _downed) and _input_enabled:
		request_pause()


func _physics_process(delta: float) -> void:
	var move_in: Vector2 = _read_move()
	if move_in.length() > 1.0:
		move_in = move_in.normalized()
	var want_aim: bool = _want_aim() or is_binocular_view()
	var want_sprint: bool = _bot_sprint if _bot else (_input_open() and Input.is_action_pressed(&"sprint"))
	_sprinting = want_sprint and move_in.y > SPRINT_FORWARD_MIN and not _crouching and not want_aim \
		and _alive and not _items_busy() and not _exhausted and not _hz_blocks_sprint
	_update_stamina(delta)
	var speed: float = float(_cfg.get("walk_speed_mps", 4.0))
	if _crouching:
		speed = float(_cfg.get("crouch_speed_mps", 2.0))
	elif _sprinting:
		speed = float(_cfg.get("sprint_speed_mps", 6.5))
	if want_aim:
		speed *= float(_cfg.get("aim_speed_mult", 0.6))
	speed *= _hz_speed_mult
	var basis_yaw: Basis = global_transform.basis
	var wish: Vector3 = (basis_yaw.x * move_in.x + (-basis_yaw.z) * move_in.y) * speed
	if _held:
		wish = _held_drag_wish()   # the predator drags: the hunter's own input is already zero (_read_move)
	var h: Vector3 = Vector3(velocity.x - _knock.x, 0.0, velocity.z - _knock.z)
	h = h.move_toward(wish, float(_cfg.get("acceleration_mps2", 30.0)) * delta)
	_knock = _knock.lerp(Vector3.ZERO, 1.0 - exp(-KNOCKBACK_DECAY * delta))
	velocity.x = h.x + _knock.x
	velocity.z = h.z + _knock.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	h = _apply_confine(delta, h)
	_speed_h = Vector2(h.x, h.z).length()
	_update_footsteps(delta)


## Drag of a grab (4.3): towards the jaws at drag_speed_mps, stopping once they are reached. It goes through the
## usual move_and_slide, so collision, gravity and slopes still apply (no teleporting the hunter).
func _held_drag_wish() -> Vector3:
	var to: Vector3 = Vector3(_held_by.x - global_position.x, 0.0, _held_by.z - global_position.z)
	var distance: float = to.length()
	if distance <= _held_jaws_m or distance < 0.0001 or _held_drag_mps <= 0.0:
		return Vector3.ZERO
	return to / distance * _held_drag_mps


## Horde level confinement (N2): after move_and_slide the feet are clamped into world.get_player_bounds() (this also
## closes the gate, which has no collision). Pushing against the edge asks the HUD for a hint at most every
## confine.hint_interval_s. Returns the wished velocity without the blocked components.
func _apply_confine(delta: float, h: Vector3) -> Vector3:
	_confine_hint_wait = maxf(_confine_hint_wait - delta, 0.0)
	if _world == null or _request == null or not _request.is_horde():
		return h
	var bounds: Rect2 = _world.get_player_bounds()
	if not bounds.has_area():
		return h
	var x: float = clampf(global_position.x, bounds.position.x, bounds.end.x)
	var z: float = clampf(global_position.z, bounds.position.y, bounds.end.y)
	var clamped: bool = false
	if x != global_position.x:
		velocity.x = 0.0
		_knock.x = 0.0
		h.x = 0.0
		clamped = true
	if z != global_position.z:
		velocity.z = 0.0
		_knock.z = 0.0
		h.z = 0.0
		clamped = true
	if not clamped:
		return h
	global_position = Vector3(x, global_position.y, z)
	if _alive and _confine_hint_wait <= 0.0:
		_confine_hint_wait = float(_confine_cfg.get("hint_interval_s", 0.0))
		GameEvents.hud_message_requested.emit(CONFINE_HINT_TEXT, float(_confine_cfg.get("hint_s", 0.0)))
	return h


func _move_frac() -> float:
	return _speed_h / maxf(float(_cfg.get("walk_speed_mps", 4.0)), 0.1)


func _update_footsteps(delta: float) -> void:
	if not is_on_floor() or _speed_h < MOVING_SPEED_MIN:
		return
	_stride += _speed_h * delta
	if _stride >= STRIDE_M:
		_stride = 0.0
		var sound: StringName = &"step_grass"
		var fx_id: StringName = &""
		if get_status(Ids.S_MUD):
			sound = &"mud_step"
			fx_id = &"mud_puff"
		elif get_status(Ids.S_WADING):
			sound = &"water_splash"
			fx_id = &"splash_water"
		if not Sfx.has_sound(sound):
			sound = &"step_grass"
		Sfx.play(sound, STEP_CROUCH_DB if _crouching else 0.0)
		if fx_id != &"":
			_spawn_step_fx(fx_id)


## Splash or mud puff at the feet. The art is optional (no file, no effect) and at most STEP_FX_MAX_ACTIVE live at once.
func _spawn_step_fx(fx_id: StringName) -> void:
	if _step_fx_active >= STEP_FX_MAX_ACTIVE or not is_inside_tree() or get_parent() == null:
		return
	var path: String = ScenePaths.vfx(fx_id)
	if not ResourceLoader.exists(path):
		return
	var fx: CPUParticles3D = AssetLoader.instantiate(path) as CPUParticles3D
	if fx == null:
		return
	get_parent().add_child(fx)
	fx.global_position = global_position
	fx.emitting = true
	_step_fx_active += 1
	get_tree().create_timer(fx.lifetime * STEP_FX_FREE_MULT).timeout.connect(_free_step_fx.bind(fx))


## Untyped on purpose: the effect may already be freed (scene change) when the timer fires.
func _free_step_fx(fx: Variant) -> void:
	_step_fx_active = maxi(_step_fx_active - 1, 0)
	if is_instance_valid(fx):
		(fx as Node).queue_free()


# ---------------------------------------------------------------------------
# Weapons and items
# ---------------------------------------------------------------------------

func _weapon() -> Weapon:
	if _slot < 0 or _slot >= _weapons.size():
		return null
	return _weapons[_slot]


func _reset_zoom() -> void:
	_zoom_value = get_zoom_range().x


## The `fire` action: a gun shot, or a knife swing while the knife is in the hand (0.9.9).
func _try_fire() -> bool:
	if is_knife_equipped():
		return _try_knife()
	var w: Weapon = _weapon()
	if w == null or not _alive or _reviving or not _input_open() and not _bot:
		return false
	if _switch_left > 0.0 or _items_busy() or is_binocular_view() or is_knife_swinging():
		return false
	var exclude: Array[RID] = [get_rid()]
	return w.fire(_camera, _ads_t, _move_frac(), exclude, get_parent())


## One knife swing (F4), asked by `fire` with the knife in the hand. Blocked without the knife in the hand, while
## dead, downed, spectating, reviving an ally, with the binoculars up, an item in use, a weapon switch in progress
## or the knife still on cooldown (docs 1.4, "Bloqueios").
func _try_knife() -> bool:
	if _knife == null or not _knife.is_equipped() or not _alive or _downed or _reviving or is_spectating():
		return false
	if not _input_open() and not _bot:
		return false
	if _switch_left > 0.0 or _items_busy() or is_binocular_view():
		return false
	return _knife.swing(_camera, [get_rid()], get_parent())


## Free both hands and cancel pending automatic reloads as well as the current animation.
func _holster_weapon() -> void:
	var w: Weapon = _weapon()
	if w != null:
		w.holster()
	_fire_buffer = 0.0


func _on_knife_swing_started(_duration_s: float) -> void:
	_fire_buffer = 0.0
	_note_held_knife_swing()   # held by a predator: the swing is also the way out (4.3)


func _start_reload() -> void:
	var w: Weapon = _weapon()
	if w == null or not _alive or _reviving or _held or _items_busy() or is_binocular_view() or _switch_left > 0.0 or is_knife_equipped():
		return
	w.start_reload()


## weapon_1..weapon_6 / weapon_swap (on touch, a tap on a weapon card). With the knife in the hand it goes back to
## the belt first (0.9.9), so asking for the weapon already in the hand is how the hunter drops the knife.
func _select_weapon(slot: int) -> void:
	if slot < 0 or slot >= _weapons.size() or not _alive or _reviving or _items_busy() or is_knife_swinging():
		return
	if _held:
		return   # held by a predator: the knife stays in the hand until he is free (4.3)
	if is_knife_equipped() and not set_knife_equipped(false):
		return
	if slot == _slot:
		return
	_holster_weapon()
	_slot = slot
	_holder.select(slot)
	_holder.play_draw(DRAW_TIME_S)
	_switch_left = DRAW_TIME_S
	_reset_zoom()
	Sfx.play(&"weapon_swap")
	weapon_changed.emit(slot, _weapons[slot].weapon_id)
	if _aim_active:
		_update_thermal()


func _on_weapon_fired(_shot_id: int, weapon: Weapon) -> void:
	if weapon != _weapon():
		return
	_net_shot_seq = (_net_shot_seq + 1) & 0xFF
	var recoil_deg: float = weapon.get_def_float("recoil_pitch_deg")
	_holder.play_fire(recoil_deg)
	_recoil_pitch += deg_to_rad(recoil_deg)
	var jitter: float = randf_range(-1.0, 1.0) * RECOIL_YAW_JITTER * deg_to_rad(recoil_deg)
	_recoil_yaw += jitter
	_shake = maxf(_shake, recoil_deg)
	Sfx.play(StringName(str(weapon.def.get("shot_sfx", ""))))


func _on_weapon_dry_fired(weapon: Weapon) -> void:
	if weapon == _weapon():
		Sfx.play(&"dry_fire")


func _on_weapon_cycle(duration_s: float, weapon: Weapon) -> void:
	if weapon != _weapon():
		return
	_holder.play_cycle(duration_s)
	var cycle_sfx: String = str(weapon.def.get("cycle_sfx", ""))
	if cycle_sfx != "":
		Sfx.play(StringName(cycle_sfx))


func _on_weapon_reload_started(duration_s: float, weapon: Weapon) -> void:
	if weapon != _weapon():
		return
	var steps: int = weapon.get_reload_steps()
	_holder.play_reload(duration_s, steps)
	if steps == 0:
		Sfx.play(&"reload_start")


func _on_round_loaded(weapon: Weapon) -> void:
	if weapon == _weapon():
		var sound: StringName = StringName(weapon.def["insert_sfx"])
		Sfx.play(sound, -9.0 if sound == &"reload_shell" else -5.0)


func _on_weapon_reload_finished(weapon: Weapon) -> void:
	if weapon == _weapon() and weapon.def["reload_mode"] == "magazine":
		Sfx.play(&"reload_end")


func _on_weapon_reload_cancelled(weapon: Weapon) -> void:
	if weapon == _weapon():
		_holder.stop_reload()


## A timed use began (docs/plano_itens_animados.md 2.3): the hands are busy, so the knife goes back to the belt and
## the reload in progress is dropped. The callers never start a use in the middle of a knife swing, so this cannot fail.
func _on_item_use_started(_item_id: StringName, _duration_s: float) -> void:
	if is_knife_equipped():
		set_knife_equipped(false)
	_holster_weapon()


## The gesture ended (or was cut short with &""): the weapon, hidden by _update_aim meanwhile, comes back with a draw.
## Runs before ItemHands hides its view (connected first), but the flag does not depend on that order.
func _on_item_use_finished(_item_id: StringName) -> void:
	if _weapon_hidden_by_hands:
		_weapon_hidden_by_hands = false
		if _alive:
			_holder.set_weapon_hidden(false)
			_holder.play_draw(DRAW_TIME_S)


## Cuts a gesture in progress: nothing is applied or spent before its beat (ItemBelt) and the view snaps back.
func _cancel_item_use() -> void:
	if _items != null:
		_items.cancel_use()
	if _hands != null:
		_hands.cancel()


func _on_binoculars_changed(active: bool) -> void:
	if active:
		_holster_weapon()
		_zoom_value = _items.get_binoculars_zoom()
	else:
		_reset_zoom()
		_holder.play_draw(DRAW_TIME_S)
	_update_thermal()


# ---------------------------------------------------------------------------
# Death and end of hunt
# ---------------------------------------------------------------------------

## Horde level with revive (N4): health 0 goes down instead of dying when revive is enabled and the hunt has at least
## two hunters. A one-hunter room dies as before (nobody could revive).
func _can_go_down() -> bool:
	return _request != null and _request.is_horde() and bool(_revive_cfg.get("enabled", false)) \
		and _world != null and _world.get_hunters().size() >= 2


func _bleed_out_s() -> float:
	return float(_revive_cfg.get("bleed_out_s", 0.0))


func _go_down() -> void:
	if not _alive:
		return
	if _held:
		set_held(false, _held_by)   # a downed hunter is no longer held (the predator hears hunter_freed)
	_alive = false
	_downed = true
	_down_t = 0.0
	_down_from_eye = _head.position.y
	_bleed_left = _bleed_out_s()
	_crouching = false
	_sprinting = false
	_ads_t = 0.0
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_fire_buffer = 0.0
	_reset_revive()
	if _aim_active:
		_aim_active = false
		aim_changed.emit(false)
	_cancel_item_use()
	if _items != null:
		_items.set_binoculars(false)
	_holster_weapon()
	if _knife != null:
		_knife.abort_swing()
		_knife.set_equipped(false)   # a hunter who falls comes back up with the weapon, never with the knife
	for weapon: Weapon in _weapons:
		weapon.set_process(false)   # no auto reload while down
	_holder.stop_reload()
	_holder.set_weapon_hidden(true)
	if _thermal_emitted:
		_thermal_emitted = false
		GameEvents.thermal_vision_changed.emit(false)
	InputSetup.release_all_actions()
	Sfx.play(&"player_death")
	GameEvents.player_downed.emit(_bleed_left)


## Down: camera on the ground, can look and pause; bleeds out after revive.bleed_out_s (0 = never).
func _update_downed(delta: float) -> void:
	_down_t = minf(_down_t + delta, DOWNED_FALL_S)
	var t: float = smoothstep(0.0, 1.0, _down_t / DOWNED_FALL_S)
	_head.position.y = lerpf(_down_from_eye, DOWNED_EYE_HEIGHT_M, t)
	_head.rotation = Vector3(_pitch, 0.0, 0.0)
	_camera.rotation.z = deg_to_rad(DOWNED_ROLL_DEG) * t
	_camera.position.z = 0.0
	_camera.fov = lerpf(_camera.fov, float(_cfg.get("base_fov_deg", 75.0)), t)
	if _hunt_over or _bleed_out_s() <= 0.0:
		return
	_bleed_left = maxf(_bleed_left - delta, 0.0)
	if _bleed_left <= 0.0:
		_die()


## Reviving a downed ally (N4): nearest downed hunter within revive.radius_m (XZ); holding interact fills the
## progress over revive.hold_s, then world.request_revive(slot) and that slot is ignored for revive.retry_s.
func _update_revive(delta: float) -> void:
	for s: int in _revive_retry.keys():
		var left: float = float(_revive_retry[s]) - delta
		if left <= 0.0:
			_revive_retry.erase(s)
		else:
			_revive_retry[s] = left
	var target: int = _find_revive_target()
	var held: bool = _interact_held()
	if target != _revive_target or not held or target < 0:
		_revive_progress = 0.0
	_revive_target = target
	if held and target >= 0 and not _reviving:
		_holster_weapon()
	_reviving = held and target >= 0
	if not _reviving:
		return
	_revive_progress += delta / maxf(float(_revive_cfg.get("hold_s", 0.0)), 0.001)
	if _revive_progress < 1.0:
		return
	_revive_progress = 0.0
	_reviving = false
	_revive_retry[target] = float(_revive_cfg.get("retry_s", 0.0))
	_world.request_revive(target)


func _find_revive_target() -> int:
	if not _alive or _world == null or not bool(_revive_cfg.get("enabled", false)):
		return -1
	var radius: float = float(_revive_cfg.get("radius_m", 0.0))
	var best: int = -1
	var best_d2: float = radius * radius
	for hunter: PlayerBase in _world.get_hunters():
		if hunter == self or not is_instance_valid(hunter) or not hunter.is_downed() or _revive_retry.has(hunter.slot):
			continue
		var d2: float = Vector2(hunter.global_position.x - global_position.x,
			hunter.global_position.z - global_position.z).length_squared()
		if d2 <= best_d2 and (best < 0 or d2 < best_d2):
			best = hunter.slot
			best_d2 = d2
	return best


## Ammo crate (owner's Q4: taken with a button): with no revive target, a press of interact (edge, not a hold) next to
## an available crate while some weapon is below its cap asks world.request_ammo_crate(crate). The world validates.
func _update_ammo_crate() -> void:
	var held: bool = _interact_held()
	var pressed: bool = held and not _interact_was_held
	if _bot:
		pressed = pressed or _bot_interact_pressed
	elif _input_open() and Input.is_action_just_pressed(&"interact"):
		pressed = true   # a tap pressed and released inside one frame
	_bot_interact_pressed = false
	_interact_was_held = held
	_crate_target = _find_ammo_crate_target()
	if pressed and _crate_target >= 0:
		_world.request_ammo_crate(_crate_target)


func _find_ammo_crate_target() -> int:
	if not _alive or _world == null or _revive_target >= 0 or not needs_ammo():
		return -1
	return _world.get_ammo_crate_in_reach(global_position)


func _interact_held() -> bool:
	if _bot:
		return _bot_interact
	return _input_open() and Input.is_action_pressed(&"interact")


func _reset_revive() -> void:
	_revive_target = -1
	_revive_progress = 0.0
	_reviving = false
	_crate_target = -1


func _die() -> void:
	if _death_t >= 0.0:
		return
	if _held:
		set_held(false, _held_by)   # a dead hunter is no longer held: the predator hears hunter_freed and lets go
	var was_downed: bool = _downed
	_alive = false
	_downed = false
	_bleed_left = 0.0
	_input_enabled = false
	_death_t = 0.0
	_holster_weapon()
	_death_roll_from = _camera.rotation.z if was_downed else 0.0
	_eye_height = _head.position.y
	_reset_revive()
	_crouching = false
	_ads_t = 0.0
	_cancel_item_use()
	if _items != null:
		_items.set_binoculars(false)
	if _knife != null:
		_knife.abort_swing()
		_knife.set_equipped(false)   # death (and the spectator view that follows it) leaves the knife on the belt
	_holder.set_weapon_hidden(true)
	if _thermal_emitted:
		_thermal_emitted = false
		GameEvents.thermal_vision_changed.emit(false)
	InputSetup.release_all_actions()
	Sfx.play(&"player_death")
	GameEvents.player_died.emit()


## Online with an ally still standing, the fall hands the view to a SpectatorCamera (docs/multiplayer.md 6.8) after
## coop.spectate_delay_s. Solo has no ally, so nothing is created there.
func _on_local_died() -> void:
	if _alive or _spectator != null or _world == null:
		return
	for hunter: PlayerBase in _world.get_hunters():
		if hunter != self and not hunter.is_local() and hunter.is_alive() and hunter.is_present():
			_spectator = SpectatorCamera.new()
			_spectator.name = "SpectatorCamera"
			add_child(_spectator)
			_spectator.begin(self, _world, _camera)
			return


func get_spectator() -> SpectatorCamera:
	return _spectator


func is_spectating() -> bool:
	return _spectator != null and _spectator.is_active()


func _update_death(delta: float) -> void:
	_death_t = minf(_death_t + delta, DEATH_FALL_S)
	var t: float = smoothstep(0.0, 1.0, _death_t / DEATH_FALL_S)
	_head.position.y = lerpf(_eye_height, DEATH_EYE_HEIGHT_M, t)
	_camera.rotation.z = lerpf(_death_roll_from, deg_to_rad(DEATH_ROLL_DEG), t)
	_camera.fov = lerpf(_camera.fov, float(_cfg.get("base_fov_deg", 75.0)), t)


func _on_hunt_ended(_result: HuntResult) -> void:
	_hunt_over = true   # a downed hunter stops bleeding out: no death after the result
	if _held:
		set_held(false, _held_by)
	_cancel_item_use()
	_holster_weapon()
	set_input_enabled(false)
	_aim_active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	InputSetup.release_all_actions()
	if _hud != null:
		_hud.call("on_hunt_ended")


# ---------------------------------------------------------------------------
# Bot hooks (tests). Bot mode ignores real input and never captures the mouse.
# ---------------------------------------------------------------------------

func bot_set_enabled(enabled: bool) -> void:
	_bot = enabled
	if not enabled:
		_bot_move = Vector2.ZERO
		_bot_sprint = false
		_bot_aim = false
		_bot_interact = false
		_bot_interact_pressed = false


func bot_set_move(direction: Vector2, sprint: bool) -> void:
	_bot_move = direction.limit_length(1.0)
	_bot_sprint = sprint


func bot_look_at(point: Vector3) -> void:
	var d: Vector3 = point - get_eye_position()
	if d.length_squared() < 0.0001:
		return
	rotation.y = atan2(-d.x, -d.z)
	var max_pitch: float = deg_to_rad(float(_cfg.get("max_pitch_deg", 85.0)))
	_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -max_pitch, max_pitch)
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_head.rotation = Vector3(_pitch, 0.0, 0.0)


func bot_set_aim(aiming: bool) -> void:
	_bot_aim = aiming


func bot_fire() -> bool:
	if not _alive:
		return false
	return _try_fire()


## One knife swing (F4): puts the knife in the hand if it is not already there, then swings once (it stays in the
## hand afterwards, as it does for the player). True when the swing happened.
func bot_knife() -> bool:
	if not is_knife_equipped() and not set_knife_equipped(true):
		return false
	return _try_knife()


func bot_reload() -> void:
	_start_reload()


## Slot is 0-based (same as Profile.set_loadout_weapon).
func bot_select_weapon(slot: int) -> void:
	_select_weapon(slot)


func bot_use_item(item_id: StringName) -> bool:
	if _items == null or not _alive or is_knife_swinging() or not _item_allowed(item_id):
		return false
	return _items.use_item(item_id)


func bot_dog_command() -> void:
	if _downed:
		return
	GameEvents.dog_command_requested.emit()


func bot_set_interact(held: bool) -> void:
	if held and not _bot_interact:
		_bot_interact_pressed = true
	_bot_interact = held
