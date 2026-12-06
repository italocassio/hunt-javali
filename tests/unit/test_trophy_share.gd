extends "res://tests/lib/test_case.gd"
## TrophyShare pure rules (roadmap A1): trophy pick, message, card info, URL, platform mode.


func _kill(weight: float, slot: int, type_id: StringName = &"male") -> KillInfo:
	var k: KillInfo = KillInfo.new()
	k.weight_kg = weight
	k.killer_slot = slot
	k.type_id = type_id
	return k


func test_pick_trophy_heaviest_of_local_slot() -> void:
	var kills: Array = [_kill(80.0, 0), _kill(140.0, 1), _kill(95.5, 0), _kill(60.0, 0)]
	var best: KillInfo = TrophyShare.pick_trophy(kills, 0)
	ok(best != null and is_equal_approx(best.weight_kg, 95.5), "maior abate do slot 0 ignora o de 140 kg do slot 1")
	var other: KillInfo = TrophyShare.pick_trophy(kills, 1)
	ok(other != null and is_equal_approx(other.weight_kg, 140.0), "slot 1 pega o seu")


func test_pick_trophy_none() -> void:
	ok(TrophyShare.pick_trophy([], 0) == null, "lista vazia")
	ok(TrophyShare.pick_trophy([_kill(100.0, 1), _kill(90.0, 2)], 0) == null, "so abates de outros slots")


func test_pick_trophy_tie_keeps_first() -> void:
	var a: KillInfo = _kill(70.0, 0, &"a")
	var b: KillInfo = _kill(70.0, 0, &"b")
	eq(TrophyShare.pick_trophy([a, b], 0).type_id, &"a", "empate fica com o primeiro")


func test_weight_rounds_to_whole_kg() -> void:
	eq(TrophyShare.weight_text(87.4), "87")
	eq(TrophyShare.weight_text(87.5), "88")
	eq(TrophyShare.weight_text(-3.0), "0")


func test_message_from_data() -> void:
	var cfg: Dictionary = TrophyShare.config()
	ok(not cfg.is_empty(), "game.json tem o bloco share")
	eq(TrophyShare.build_message(112.6, &"mato_grosso", "Mato Grosso", "https://x.test/jogo/", cfg),
		"Abati um javali de 113 kg no Mato Grosso. Duvido você bater! 🐗 Jogue: https://x.test/jogo/", "Mato Grosso leva 'no'")
	ok(TrophyShare.build_message(90.0, &"pantanal", "Pantanal", "u", cfg).contains("no Pantanal"), "Pantanal leva 'no'")
	ok(TrophyShare.build_message(90.0, &"campanha_gaucha", "Campanha Gaúcha", "u", cfg).contains("em Campanha Gaúcha"), "outro mapa cai no prefixo padrao")


func test_url_resolution_and_display() -> void:
	var cfg: Dictionary = TrophyShare.config()
	eq(TrophyShare.resolve_url("https://host.test/a/", cfg), "https://host.test/a/", "URL da pagina vence")
	eq(TrophyShare.resolve_url("", cfg), str(cfg["url"]), "sem URL da pagina usa a dos dados")
	eq(TrophyShare.url_display("https://italocassio.github.io/hunt-javali/"), "italocassio.github.io/hunt-javali")
	eq(TrophyShare.url_display("http://127.0.0.1:8000/index.html"), "127.0.0.1:8000/index.html")


func test_subtitle_and_card_info() -> void:
	var cfg: Dictionary = TrophyShare.config()
	var result: HuntResult = HuntResult.new()
	result.outcome = HuntResult.Outcome.VICTORY
	result.map_id = &"mato_grosso"
	result.contract_index = 1
	var contract_name: String = str(Data.get_contract(&"mato_grosso", 1).get("name", ""))
	eq(TrophyShare.subtitle_for(result, cfg), "Contrato 2: %s" % contract_name, "subtitulo do contrato")
	var kill: KillInfo = _kill(101.2, 0, &"male")
	var info: Dictionary = TrophyShare.build_card_info(result, kill, "Macho", "Mato Grosso", "https://a.test/b/", cfg)
	eq(info["boar_type_id"], &"male")
	eq(info["boar_name"], "Macho")
	near(float(info["weight_kg"]), 101.2, 0.001)
	eq(info["map_id"], &"mato_grosso")
	eq(info["map_name"], "Mato Grosso")
	eq(info["mode"], &"contract")
	eq(info["victory"], true)
	eq(info["url_text"], "a.test/b")

	result.mode = &"horde"
	result.outcome = HuntResult.Outcome.DEFEAT_DEATH
	result.horde_waves_cleared = 4
	result.horde_wave_count = 10
	var horde_info: Dictionary = TrophyShare.build_card_info(result, kill, "Macho", "Mato Grosso", "https://a.test/b/", cfg)
	eq(horde_info["subtitle"], "Horda Javali, 4 de 10 ondas", "subtitulo da horda")
	eq(horde_info["mode"], &"horde")
	eq(horde_info["victory"], false, "derrota tambem gera cartao")


func test_platform_mode() -> void:
	eq(TrophyShare.mode_for(true, false, false), TrophyShare.MODE_WEB)
	eq(TrophyShare.mode_for(true, true, false), TrophyShare.MODE_WEB, "Chrome Android na Web compartilha")
	eq(TrophyShare.mode_for(false, true, false), TrophyShare.MODE_NONE, "Android nativo esconde")
	eq(TrophyShare.mode_for(false, false, true), TrophyShare.MODE_NONE, "iOS nativo esconde")
	eq(TrophyShare.mode_for(false, false, false), TrophyShare.MODE_DESKTOP)
