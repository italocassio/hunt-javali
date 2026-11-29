extends "res://tests/lib/test_case.gd"
## The hazard status strip of the HUD (docs/plano_pantanal.md section 7, F2): StatusStrip on its own (order, words,
## colours, invisible when empty, wrapping, missing icons) and the Hud wiring (hazard_warning texts, the strip fed from
## PlayerBase.get_status, layout clear of the bottom stack).

const ORDER: Array[StringName] = [&"held", &"swarmed", &"bleeding", &"mud", &"wading"]
const WORDS: Array[String] = ["Preso", "Marimbondos", "Sangrando", "Atoleiro", "Vau"]
const TWO_WEAPONS: Array[StringName] = [&"carbine_22", &"shotgun_12"]
const FRAME_SETTLE: int = 3
const WARNINGS: Dictionary = {
	&"mud": "Atoleiro.",
	&"stingray": "Ferrão de arraia!",
	&"wasps": "Marimbondos!",
	&"caiman": "Jacaré na água!",
	&"anaconda": "Sucuri!",
}


## Just enough world for the Player and the Hud (same idea as the one of test_weapon_health_hud).
class FakeWorld extends HuntWorld:
	var player: PlayerBase = null

	func get_map_rect() -> Rect2:
		return Rect2(-128.0, -128.0, 256.0, 256.0)

	func get_player() -> PlayerBase:
		return player


func _end() -> void:
	InputSetup.set_touch_override("auto")


func _strip() -> StatusStrip:
	var strip: StatusStrip = StatusStrip.new()
	track(strip)
	return strip


# --------------------------------------------------------------------------------------------
# StatusStrip on its own
# --------------------------------------------------------------------------------------------

func test_ids_used_by_the_strip_are_the_contract_ones() -> void:
	eq([Ids.S_HELD, Ids.S_SWARMED, Ids.S_BLEEDING, Ids.S_MUD, Ids.S_WADING], ORDER, "ids Ids.S_*")
	eq(StatusStrip.ORDER, ORDER, "ordem fixa dos chips")


func test_chips_follow_the_fixed_order_with_the_exact_words() -> void:
	var strip: StatusStrip = _strip()
	await frames(1)
	var order: Array[StringName] = strip.get_chip_order()
	eq(order, ORDER, "get_chip_order")
	for i: int in ORDER.size():
		eq(strip.get_chip_text(ORDER[i]), WORDS[i], "rotulo de %s" % ORDER[i])
	eq(strip.get_chip_text(&"nao_existe"), "", "status desconhecido: sem texto")


func test_strip_is_invisible_and_takes_no_room_without_status() -> void:
	var strip: StatusStrip = _strip()
	await frames(2)
	ok(not strip.visible, "sem status: invisivel")
	eq(strip.get_active_count(), 0, "zero ativos")
	eq(strip.custom_minimum_size, Vector2.ZERO, "sem espaco")
	for status: StringName in ORDER:
		ok(not strip.is_chip_visible(status), "chip %s apagado" % status)
	strip.set_status(Ids.S_MUD, true)
	ok(strip.visible, "com um status: visivel")
	ok(strip.custom_minimum_size.x > 0.0 and strip.custom_minimum_size.y > 0.0, "ocupa espaco")
	strip.set_status(Ids.S_MUD, false)
	ok(not strip.visible, "apagou o ultimo: some de novo")
	eq(strip.custom_minimum_size, Vector2.ZERO, "e devolve o espaco")


func test_active_count_follows_set_status() -> void:
	var strip: StatusStrip = _strip()
	await frames(1)
	strip.set_status(Ids.S_WADING, true)
	eq(strip.get_active_count(), 1, "um")
	strip.set_status(Ids.S_WADING, true)
	eq(strip.get_active_count(), 1, "ligar de novo nao conta duas vezes")
	strip.set_status(Ids.S_BLEEDING, true)
	strip.set_status(Ids.S_HELD, true)
	eq(strip.get_active_count(), 3, "tres")
	strip.set_status(&"nao_existe", true)
	eq(strip.get_active_count(), 3, "status desconhecido e ignorado")
	strip.set_status(Ids.S_BLEEDING, false)
	eq(strip.get_active_count(), 2, "apagar um")
	strip.set_status(Ids.S_BLEEDING, false)
	eq(strip.get_active_count(), 2, "apagar de novo nao desconta")
	ok(strip.is_chip_visible(Ids.S_HELD) and strip.is_chip_visible(Ids.S_WADING), "so os ligados aparecem")
	ok(not strip.is_chip_visible(Ids.S_BLEEDING) and not strip.is_chip_visible(Ids.S_MUD), "os apagados nao")


func test_active_chips_keep_the_fixed_order_left_to_right_whatever_the_order_they_came_in() -> void:
	var strip: StatusStrip = _strip()
	await frames(1)
	strip.set_status(Ids.S_WADING, true)
	strip.set_status(Ids.S_HELD, true)
	strip.set_status(Ids.S_BLEEDING, true)
	var held: Rect2 = strip.get_chip_rect(Ids.S_HELD)
	var bleeding: Rect2 = strip.get_chip_rect(Ids.S_BLEEDING)
	var wading: Rect2 = strip.get_chip_rect(Ids.S_WADING)
	ok(held.end.x <= bleeding.position.x, "Preso antes de Sangrando")
	ok(bleeding.end.x <= wading.position.x, "Sangrando antes de Vau")
	near(held.position.y, wading.position.y, 0.01, "mesma fileira")
	near(held.size.y, HealthStrip.HEIGHT_PX, 0.01, "altura do chip = a da barra de vida")
	near(strip.custom_minimum_size.x, wading.end.x - held.position.x, 0.01, "a largura e a caixa dos chips")
	near(strip.custom_minimum_size.y, HealthStrip.HEIGHT_PX, 0.01, "uma fileira")


func test_bleeding_and_held_are_danger_red_and_the_rest_amber() -> void:
	var strip: StatusStrip = _strip()
	await frames(1)
	for status: StringName in [Ids.S_BLEEDING, Ids.S_HELD]:
		ok(strip.get_chip_color(status).is_equal_approx(HealthStrip.COLOR_DANGER), "%s em vermelho de perigo" % status)
	for status: StringName in [Ids.S_SWARMED, Ids.S_MUD, Ids.S_WADING]:
		ok(strip.get_chip_color(status).is_equal_approx(HealthStrip.COLOR_WARN), "%s em ambar de aviso" % status)


func test_missing_icon_leaves_only_the_word_and_raises_no_error() -> void:
	var mark: int = error_mark()
	var strip: StatusStrip = _strip()
	for status: StringName in ORDER:
		strip.set_status(status, true)
	await frames(2)
	eq(errors_since(mark).size(), 0, "nenhum erro no console")
	eq(strip.get_active_count(), 5, "os cinco ligados")
	for status: StringName in ORDER:
		var icon_path: String = ScenePaths.icon(StatusStrip.ICON_IDS[status])
		eq(strip.has_chip_icon(status), AssetLoader.exists(icon_path), "icone de %s so se o arquivo existe" % status)
		ok(strip.get_chip_rect(status).size.x > 0.0, "chip de %s tem largura" % status)
	# a strip whose icons are all absent still lays out: hide every icon as the missing file would
	var bare: StatusStrip = _strip()
	for status: StringName in ORDER:
		(bare.get_node("Chip_%s/Icon" % status) as TextureRect).texture = null
		(bare.get_node("Chip_%s/Icon" % status) as TextureRect).visible = false
	bare.call("_measure")
	bare.set_status(Ids.S_MUD, true)
	ok(bare.get_chip_rect(Ids.S_MUD).size.x > 0.0, "sem icone, o chip ainda tem o rotulo")
	ok(bare.get_chip_rect(Ids.S_MUD).size.x < strip.get_chip_rect(Ids.S_MUD).size.x or not strip.has_chip_icon(Ids.S_MUD),
		"sem icone o chip nao e mais largo que com icone")


func test_chips_wrap_upward_in_the_room_they_have() -> void:
	var strip: StatusStrip = _strip()
	await frames(1)
	strip.set_max_width(260.0)
	for status: StringName in ORDER:
		strip.set_status(status, true)
	var first: Rect2 = strip.get_chip_rect(Ids.S_HELD)
	var last: Rect2 = strip.get_chip_rect(Ids.S_WADING)
	ok(last.position.y < first.position.y, "o excesso sobe para a fileira de cima")
	ok(strip.custom_minimum_size.x <= 260.0 + 0.01, "nenhuma fileira passa da largura dada")
	near(strip.custom_minimum_size.y, first.end.y - last.position.y, 0.01, "a altura e a caixa das fileiras")
	for status: StringName in ORDER:
		ok(not strip.get_chip_rect(status).intersects(strip.get_chip_rect(Ids.S_HELD)) or status == Ids.S_HELD,
			"%s nao encosta em Preso" % status)
	strip.set_max_width(0.0)
	near(strip.custom_minimum_size.y, HealthStrip.HEIGHT_PX, 0.01, "sem limite: uma fileira")


func test_strip_never_catches_the_mouse() -> void:
	var strip: StatusStrip = _strip()
	eq(strip.mouse_filter, Control.MOUSE_FILTER_IGNORE, "faixa ignora o mouse")
	for status: StringName in ORDER:
		eq((strip.get_node("Chip_%s" % status) as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, "chip %s" % status)


# --------------------------------------------------------------------------------------------
# Hud wiring: a real Player, a fake world
# --------------------------------------------------------------------------------------------

func _spawn(touch: bool) -> Hud:
	InputSetup.set_touch_override("on" if touch else "off")
	fresh_profile()
	var world: FakeWorld = FakeWorld.new()
	track(world)
	var player: Player = (load(ScenePaths.PLAYER) as PackedScene).instantiate() as Player
	world.player = player
	world.add_child(player)
	player.global_position = Vector3.ZERO
	var req: HuntRequest = HuntRequest.make_debug(&"mato_grosso", 0, Ids.MODE_CONTRACT)
	req.weapon_ids = TWO_WEAPONS
	req.item_ids = [] as Array[StringName]
	player.setup(req, world)
	for child: Node in player.get_children():
		if child is Hud:
			await frames(FRAME_SETTLE)
			return child as Hud
	fail("o Player nao criou o Hud")
	return null


func _strip_of(hud: Hud) -> StatusStrip:
	return hud.get("_status_strip") as StatusStrip


func _rect_of(c: Control) -> Rect2:
	return Rect2(c.global_position, c.size)


func test_hazard_warning_shows_the_final_text_on_the_context_line() -> void:
	var hud: Hud = await _spawn(false)
	if hud == null:
		_end()
		return
	var ctx: KillMessage = hud.get("_ctx_msg") as KillMessage
	for kind: StringName in WARNINGS:
		GameEvents.hazard_warning.emit(kind, Vector3.ZERO)
		eq(ctx.get_text(), WARNINGS[kind], "aviso de %s" % kind)
	var before: String = ctx.get_text()
	GameEvents.hazard_warning.emit(&"tipo_que_nao_existe", Vector3.ZERO)
	eq(ctx.get_text(), before, "perigo desconhecido nao escreve nada")
	_end()


func test_hud_feeds_the_strip_from_get_status_on_the_poll() -> void:
	var hud: Hud = await _spawn(false)
	if hud == null:
		_end()
		return
	var strip: StatusStrip = _strip_of(hud)
	ok(strip != null, "o Hud monta a StatusStrip")
	eq(strip.get_active_count(), 0, "o jogador sem status: faixa vazia")
	ok(not strip.visible, "e invisivel")
	_end()


func test_strip_sits_clear_of_the_bottom_stack_on_the_desktop() -> void:
	var hud: Hud = await _spawn(false)
	if hud == null:
		_end()
		return
	var strip: StatusStrip = _strip_of(hud)
	for status: StringName in ORDER:
		strip.set_status(status, true)
	await frames(3)
	var rect: Rect2 = _rect_of(strip)
	var screen: Rect2 = Rect2(Vector2.ZERO, hud.get_viewport().get_visible_rect().size)
	ok(screen.encloses(rect), "a faixa cabe na tela (%s em %s)" % [rect, screen])
	for member: String in ["_health", "_quickbar", "_weapon_frame", "_objectives_panel", "_hint_banner", "_ctx_msg", "_crop_panel"]:
		var other: Control = hud.get(member) as Control
		if other == null or not other.visible:
			continue
		ok(not rect.intersects(_rect_of(other)), "a faixa nao encosta em %s (%s x %s)" % [member, rect, _rect_of(other)])
	ok(rect.end.x < _rect_of(hud.get_node("Root/HealthStrip") as Control).position.x, "fica a esquerda da barra de vida")
	_end()


func test_strip_sits_over_the_weapon_cards_on_touch_clear_of_the_buttons() -> void:
	var hud: Hud = await _spawn(true)
	if hud == null:
		_end()
		return
	var strip: StatusStrip = _strip_of(hud)
	for status: StringName in [Ids.S_HELD, Ids.S_BLEEDING, Ids.S_MUD]:
		strip.set_status(status, true)
	await frames(3)
	var rect: Rect2 = _rect_of(strip)
	var frame: Rect2 = _rect_of(hud.get_node("Root/WeaponFrame") as Control)
	ok(rect.end.y <= frame.position.y, "acima dos cartoes da arma (%s / %s)" % [rect, frame])
	ok(rect.position.x >= frame.position.x - 0.5, "na largura dos cartoes")
	var touch: TouchControls = hud.get_node("TouchControls") as TouchControls
	for button_id: StringName in touch.get_probe_buttons():
		var circle: Vector3 = touch.get_probe_buttons()[button_id]
		var center: Vector2 = Vector2(circle.x, circle.y)
		var closest: Vector2 = Vector2(clampf(center.x, rect.position.x, rect.end.x), clampf(center.y, rect.position.y, rect.end.y))
		ok(closest.distance_to(center) >= circle.z, "botao %s fora da faixa" % button_id)
	_end()
