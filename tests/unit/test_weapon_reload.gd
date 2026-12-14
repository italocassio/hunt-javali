extends "res://tests/lib/test_case.gd"


func _weapon(mode: String = "single", infinite: bool = false) -> Weapon:
	var weapon: Weapon = Weapon.new()
	track(weapon)
	weapon.def = {"mag_size": 4, "reload_s": 4.0, "reload_mode": mode,
		"fire_interval_s": 0.5, "pellets": 0}
	weapon.ammo_in_mag = 0
	weapon.ammo_reserve = 4
	weapon.infinite_reserve = infinite
	return weapon


func _camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	track(camera)
	return camera


func test_reload_refuses_empty_reserve_full_weapon_or_repeated_request() -> void:
	var weapon: Weapon = _weapon()
	weapon.ammo_reserve = 0
	ok(not weapon.start_reload(), "sem reserva")
	weapon.ammo_reserve = 4
	weapon.ammo_in_mag = 4
	ok(not weapon.start_reload(), "sem vagas")
	weapon.ammo_in_mag = 2
	ok(weapon.start_reload())
	weapon._process(0.75)
	ok(not weapon.start_reload(), "um segundo pedido não reinicia o gesto")
	weapon._process(0.25)
	eq(weapon.ammo_in_mag, 3)
	eq(weapon.ammo_reserve, 3)


func test_individual_reload_plans_only_available_rounds_and_reports_progress() -> void:
	var weapon: Weapon = _weapon()
	weapon.ammo_reserve = 2
	var events: Array = []
	weapon.reload_started.connect(func(duration: float) -> void: events.append(duration))
	weapon.round_loaded.connect(func() -> void: events.append("round"))
	weapon.reload_finished.connect(func() -> void: events.append("finished"))
	ok(weapon.start_reload(), "recarga iniciada")
	eq(weapon.get_reload_steps(), 2, "duas inserções planejadas")
	eq(events, [2.0], "duração proporcional à reserva")
	weapon._process(0.5)
	near(weapon.get_reload_progress(), 0.25, 0.0001, "progresso contínuo")
	eq(weapon.ammo_in_mag, 0, "sem antecipar inserção")
	weapon._process(0.5)
	eq(weapon.ammo_in_mag, 1, "primeira inserção")
	eq(weapon.ammo_reserve, 1, "reserva reduzida")
	near(weapon.get_reload_progress(), 0.5, 0.0001, "progresso não reinicia")
	weapon._process(10.0)
	eq(weapon.ammo_in_mag, 2, "delta grande termina recarga")
	eq(weapon.ammo_reserve, 0, "reserva esgotada")
	eq(events, [2.0, "round", "round", "finished"], "sinais de cada inserção e término")
	ok(not weapon.is_reloading(), "recarga terminou")


func test_cancel_keeps_inserted_rounds_and_infinite_reserve_fills_all_slots() -> void:
	var weapon: Weapon = _weapon("single", true)
	weapon.ammo_reserve = 0
	ok(weapon.start_reload(), "reserva infinita mesmo com contador zero")
	weapon._process(2.25)
	eq(weapon.ammo_in_mag, 2, "duas inserções")
	weapon.cancel_reload()
	eq(weapon.ammo_in_mag, 2, "cancelamento preserva munição")
	eq(weapon.ammo_reserve, 0, "reserva infinita não é consumida")
	ok(weapon.start_reload(), "retoma recarga parcial")
	eq(weapon.get_reload_steps(), 2, "duas vagas restantes")
	weapon._process(2.0)
	eq(weapon.ammo_in_mag, 4, "reserva infinita preenche tudo")


func test_fire_interrupts_individual_reload_only_with_ammo_and_ready_cadence() -> void:
	var weapon: Weapon = _weapon()
	var camera: Camera3D = _camera()
	ok(weapon.start_reload())
	ok(not weapon.fire(camera, 0.0, 0.0, [], null), "vazio não interrompe")
	ok(weapon.is_reloading())
	weapon._process(1.0)
	weapon._cooldown_s = 0.5
	ok(not weapon.fire(camera, 0.0, 0.0, [], null), "cadência impede tiro")
	ok(weapon.is_reloading())
	weapon._process(0.5)
	ok(weapon.fire(camera, 0.0, 0.0, [], null), "bala inserida permite tiro")
	ok(not weapon.is_reloading(), "tiro cancela recarga")
	eq(weapon.ammo_in_mag, 0, "bala disparada")
	weapon._process(0.5)
	ok(weapon.is_reloading(), "último tiro inicia recarga automática")


func test_holster_prevents_delayed_auto_reload() -> void:
	var weapon: Weapon = _weapon()
	var camera: Camera3D = _camera()
	weapon.ammo_in_mag = 1
	ok(weapon.fire(camera, 0.0, 0.0, [], null))
	weapon.holster()
	weapon._process(1.0)
	ok(not weapon.is_reloading(), "arma guardada não inicia recarga automática")
	eq(weapon.ammo_in_mag, 0)


func test_auto_reload_only_consumes_time_after_cooldown() -> void:
	var weapon: Weapon = _weapon()
	var camera: Camera3D = _camera()
	weapon.ammo_in_mag = 1
	ok(weapon.fire(camera, 0.0, 0.0, [], null))
	weapon._process(1.5)
	ok(weapon.is_reloading())
	eq(weapon.ammo_in_mag, 1, "um segundo após o cooldown carrega só uma bala")
	near(weapon.get_reload_progress(), 0.25, 0.0001, "cooldown não conta como recarga")


func test_reload_timing_for_each_weapon_and_available_slot_count() -> void:
	var expected_modes: Dictionary = {&"carbine_22": "magazine", &"shotgun_12": "single",
		&"rifle_308": "single", &"rifle_3006": "single", &"rifle_338": "single", &"dual_berettas": "magazine"}
	eq(Data.get_weapon_ids().size(), expected_modes.size(), "todos os modelos classificados")
	for id: StringName in Data.get_weapon_ids():
		var definition: Dictionary = Data.get_weapon(id)
		eq(definition.get("reload_mode"), expected_modes.get(id), "%s: tipo de recarga" % id)
		var capacity: int = int(definition["mag_size"])
		for missing: int in range(1, capacity + 1):
			var weapon: Weapon = _weapon()
			weapon.def = definition.duplicate(true)
			weapon.ammo_in_mag = capacity - missing
			weapon.ammo_reserve = missing
			ok(weapon.start_reload(), "%s: %d vagas" % [id, missing])
			var duration: float = float(definition["reload_s"])
			if definition.get("reload_mode") == "single":
				duration *= float(missing) / float(capacity)
			if missing == 1:
				weapon._process(duration - 0.001)
				eq(weapon.ammo_in_mag, capacity - 1, "%s: falta uma unidade antes do prazo" % id)
				weapon._process(0.001)
			else:
				weapon._process(duration)
			eq(weapon.ammo_in_mag, capacity, "%s: %d vagas preenchidas" % [id, missing])
			eq(weapon.ammo_reserve, 0, "%s: reserva consumida" % id)
			ok(not weapon.is_reloading(), "%s: fim no prazo" % id)


func test_magazine_reload_remains_atomic_and_cannot_be_interrupted_by_fire() -> void:
	var weapon: Weapon = _weapon("magazine")
	var camera: Camera3D = _camera()
	weapon.ammo_in_mag = 1
	ok(weapon.start_reload())
	eq(weapon.get_reload_steps(), 0)
	weapon._process(3.0)
	eq(weapon.ammo_in_mag, 1, "carregador atômico")
	ok(not weapon.fire(camera, 0.0, 0.0, [], null), "carregador bloqueia tiro")
	weapon._process(1.0)
	eq(weapon.ammo_in_mag, 4)
	eq(weapon.ammo_reserve, 1)


func test_dual_alternates_only_on_accepted_shots_and_reloads_together() -> void:
	var weapon := _weapon()
	var camera := _camera()
	var id := Ids.W_DUAL_BERETTAS
	ok(weapon.setup(id))
	weapon.def = weapon.def.duplicate(true)
	weapon.def.pellets = 0
	var scene := need_scene(ScenePaths.weapon_view(id))
	var view := track(scene.instantiate()) as WeaponViewBase
	view.setup(id)
	weapon.fired.connect(func(_shot_id: int) -> void: view.play_fire())
	eq([weapon.ammo_in_mag, weapon.ammo_reserve], [20, 80])
	ok(weapon.fire(camera, 0.0, 0.0, [], null))
	ok(view.get_muzzle().position.x > 0.0, "primeira mão")
	ok(not weapon.fire(camera, 0.0, 0.0, [], null))
	eq(weapon.ammo_in_mag, 19)
	weapon._process(0.23)
	ok(weapon.fire(camera, 0.0, 0.0, [], null))
	ok(view.get_muzzle().position.x < 0.0, "o comando recusado não inverte a ordem")
	weapon._process(0.23)
	ok(weapon.start_reload())
	weapon._process(2.3)
	eq([weapon.ammo_in_mag, weapon.ammo_reserve], [18, 80])
	weapon.holster()
	ok(not weapon.is_reloading(), "guardar cancela a recarga")
	ok(weapon.start_reload())
	weapon._process(2.41)
	eq([weapon.ammo_in_mag, weapon.ammo_reserve], [20, 78])
