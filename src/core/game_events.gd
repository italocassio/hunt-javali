extends Node
## Autoload "GameEvents": global signal bus. Declares signals only. See docs/arquitetura.md §5.

@warning_ignore_start("unused_signal")

# Hunt lifecycle
signal hunt_started(request: HuntRequest)
signal hunt_ended(result: HuntResult)
signal hunt_paused_changed(paused: bool)
signal hunt_abandon_requested()

# Player / weapons / items
signal shot_fired(weapon_id: StringName, origin: Vector3, direction: Vector3, noise_radius_m: float)
signal player_damaged(amount: float, source_position: Vector3, health_after: float)
signal player_healed(amount: float, health_after: float)
signal player_died()
signal item_used(item_id: StringName, position: Vector3)
signal thermal_vision_changed(active: bool)
signal dog_command_requested()
signal player_downed(bleed_out_s: float)   ## Local player went down (horde revive); A Player -> A Hud
signal player_revived(health: float)       ## Local player was revived with that health; A Player -> A Hud
signal ammo_picked_up(rounds: int)         ## Local player took rounds from an ammo crate; A Player -> A Hud

# Boars / world
signal boar_spawned(boar_id: int, type_id: StringName, weight_kg: float)
signal boar_hit(boar_id: int, zone: StringName, damage: float, hit_position: Vector3, shot_id: int)
signal boar_state_changed(boar_id: int, state: StringName)
signal boar_killed(kill: KillInfo)
signal boar_counts_changed(killed: int, total: int)
signal crop_health_changed(pct: float)
signal crop_under_attack(active: bool)
signal bait_placed(position: Vector3, duration_s: float)

# Dog
signal dog_state_changed(state: StringName)
signal dog_health_changed(pct: float)
signal dog_marked_boar(position: Vector3, duration_s: float)
signal dog_command_executed(command: StringName)

# Multiplayer (docs/multiplayer.md section 3.5)
signal hunter_joined(slot: int, display_name: String)
signal hunter_left(slot: int)
signal hunter_died(slot: int)
signal spectate_changed(slot: int)
signal net_stall_changed(stalled: bool)
signal net_reconnect_changed(active: bool)          # Net -> A Hud, A Player, B HuntController
signal hunter_away_changed(slot: int, away: bool)   # B HuntController -> A Hud
signal hunter_downed(slot: int)                     ## A hunter (any slot) went down; B HuntController -> A Hud/Spectator
signal hunter_revived(slot: int, by_slot: int)      ## A downed hunter was picked up by by_slot; B HuntController -> A Hud

# Horde mode (docs/horda.md section 4). Only emitted when HuntWorld.is_horde().
signal horde_wave_changed(wave: int, wave_count: int, phase: StringName, countdown_s: float)   # B HuntController -> A Hud
signal horde_wave_progress(remaining: int, wave_total: int)                                   # B HuntController -> A Hud
## Health of the boss of the last wave, 0..100: 100 when it appears, 0 when it dies (docs/plano_horda_boss.md
## section 4). Host and offline emit it at most at 4 Hz; the client gets it from EV_BOSS_HP. B HuntController -> A Hud
signal horde_boss_health_changed(pct: float)

# Hazards (docs/plano_pantanal.md section 3.1). Zone hazards are judged on the victim's own machine.
signal hazard_warning(kind: StringName, position: Vector3)              ## B HazardManager -> A Hud: warn before it hurts
signal hunter_status_changed(slot: int, status: StringName, on: bool)   ## Ids.S_*; local hunter, or any slot in co-op
signal hunter_held(slot: int, kind: StringName)                         ## caught by a predator (caiman, anaconda)
signal hunter_freed(slot: int, kind: StringName)
signal predator_killed(kind: StringName, position: Vector3)
## Protected wildlife (docs/plano_pantanal.md F5): the local hunter shot a capybara, jabiru or marsh deer.
## No combat and no kill: the fine is money taken off this hunter's reward. Local only, never on the wire.
signal protected_fauna_shot(species: StringName, fine_money: int)

# HUD
signal hud_message_requested(text: String, duration_s: float)

# Meta-game
signal wallet_changed(money: int, gold: int)
signal inventory_changed()
signal loadout_changed()
signal progression_changed()
signal settings_changed(key: String, value: Variant)
signal touch_mode_changed(is_touch: bool)

@warning_ignore_restore("unused_signal")
