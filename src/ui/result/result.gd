extends Control
## Hunt result, the reward moment: outcome, kill list (type, kg, R$), contract bonus, total, crop %.
## Reads Router.last_result (already credited by Profile.apply_hunt_result, nothing is credited here).
## Nodes: %ContinueButton -> SHOP, %RetryButton -> PREPARATION, %MenuButton -> MAIN_MENU.

const COUNT_UP_S: float = 0.9
const KILL_ROW_HEIGHT: float = 44.0
const VALUE_COLUMN_PX: float = 130.0
const WEIGHT_COLUMN_PX: float = 110.0
const TOTAL_FONT_PX: int = 52
const ROW_ICON_PX: float = 28.0
const NO_ICON: StringName = &"blank"   # keeps the caption aligned with the rows that have an icon
const TOTAL_ICON_PX: float = 44.0
const TITLE_FONT_PX: int = 52
const TITLE_FONT_LONG_PX: int = 40
const TITLE_LONG_CHARS: int = 26
const VICTORY_TITLE_COLOR: Color = UiKit.GOLD_COLOR

const TITLES: Dictionary = {
	HuntResult.Outcome.VICTORY: "Vitória! Lavoura salva",
	HuntResult.Outcome.DEFEAT_CROP: "Derrota: lavoura destruída",
	HuntResult.Outcome.DEFEAT_DEATH: "Derrota: o caçador caiu",
	HuntResult.Outcome.ABANDONED: "Caçada abandonada",
	HuntResult.Outcome.DISCONNECTED: "Conexão perdida: a caçada foi encerrada",
}
const TIPS: Dictionary = {
	HuntResult.Outcome.DEFEAT_CROP: "Os abates feitos foram pagos. Ataque primeiro o bando que já está comendo, e use a ceva de milho para segurar os outros longe da lavoura.",
	HuntResult.Outcome.DEFEAT_DEATH: "Os abates feitos foram pagos. Macho e cachaço raspam o chão antes de investir: saia da linha da corrida. O colete de couro reduz o dano.",
	HuntResult.Outcome.ABANDONED: "Os abates feitos foram pagos. O bônus do contrato só sai na vitória.",
	HuntResult.Outcome.DISCONNECTED: "O anfitrião saiu. Seus abates foram pagos.",
}
const HORDE_TITLES: Dictionary = {
	HuntResult.Outcome.VICTORY: "Celeiro defendido!",
	HuntResult.Outcome.DEFEAT_CROP: "O celeiro foi devorado",
	HuntResult.Outcome.DEFEAT_DEATH: "Derrota: os caçadores caíram",
	HuntResult.Outcome.ABANDONED: "Horda abandonada",
}
const HORDE_TIPS: Dictionary = {
	HuntResult.Outcome.DEFEAT_CROP: "Os abates feitos foram pagos. Fiquem perto do celeiro e derrubem primeiro quem já está comendo o milho. A ceva de milho afasta parte da horda.",
	HuntResult.Outcome.DEFEAT_DEATH: "Os abates feitos foram pagos. Machos e cachaços raspam o chão antes de investir: saia da linha da corrida. O colete de couro reduz o dano.",
	HuntResult.Outcome.ABANDONED: "Os abates feitos foram pagos. O bônus de defesa só sai na vitória.",
}
const NO_PROGRESS_TEXT: String = "Este contrato ainda não estava liberado para você: os prêmios foram pagos, mas o progresso não avança."
const SCORE_NAME_FALLBACK: String = "Caçador %d"
const SCORE_SWATCH_PX: float = 18.0
const SCORE_KILLS_COLUMN_PX: float = 90.0
const ZONE_NAMES: Dictionary = {"head": "cabeça", "vital": "vitais", "body": "corpo", "rear": "traseiro", "dog": "cão"}

var _result: HuntResult = null
var _total_label: Label = null
# Trophy share (roadmap A1): the card is rendered while the player reads, so the tap can share at once.
var _share_button: Button = null
var _share_feedback: Label = null
var _share_kill: KillInfo = null
var _share_mode: StringName = TrophyShare.MODE_NONE
var _share_png: PackedByteArray = PackedByteArray()
var _share_busy: bool = false
var _feedback_serial: int = 0


func _ready() -> void:
	_result = Router.last_result
	var title: String = "Resultado da caçada"
	if _result != null:
		title = TITLES.get(_result.outcome, title)
		if _result.is_horde():
			title = HORDE_TITLES.get(_result.outcome, title)
			if _is_solo_horde() and _result.outcome == HuntResult.Outcome.DEFEAT_DEATH:
				title = "Você caiu"
	var page: Dictionary = UiKit.build_page(self, title, true, ScenePaths.MENU_BACKGROUND, UiKit.VEIL_STRONG_ALPHA)
	_style_title(page["title"])
	var body: VBoxContainer = page["body"]
	if _result == null:
		var empty: Label = UiKit.label("Nenhuma caçada para mostrar.", "HeaderLabel")
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		body.add_child(empty)
	else:
		_build_body(body)
	_build_footer(page["footer"])
	if _result != null and _result.total_money > 0:
		_count_up(_result.total_money)


## Outcome colour (gold on victory, red on defeat) and a big size, only on this screen's title.
func _style_title(title: Label) -> void:
	title.add_theme_font_size_override("font_size", TITLE_FONT_LONG_PX if title.text.length() > TITLE_LONG_CHARS else TITLE_FONT_PX)
	if _result == null:
		return
	if _result.is_victory():
		title.add_theme_color_override("font_color", VICTORY_TITLE_COLOR)
	elif _result.outcome != HuntResult.Outcome.ABANDONED:
		title.add_theme_color_override("font_color", UiKit.DANGER_COLOR)


# --- Body ---

func _build_body(body: VBoxContainer) -> void:
	body.add_child(UiKit.muted(_contract_line()))
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	body.add_child(columns)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.25
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	if _is_horde():
		var kills_text: String = "Abates: %d" % _result.kills.size()
		if _is_network():
			kills_text = "Seus abates: %d · Equipe: %d" % [_result.kills.size(), _result.team_kills]
		left.add_child(UiKit.label(kills_text, "HeaderLabel"))
	elif _is_network():
		left.add_child(UiKit.label("Seus abates: %d · Equipe: %d de %d" % [_result.kills.size(), _result.team_kills, maxi(_result.boars_total, _result.team_kills)], "HeaderLabel"))
	else:
		left.add_child(UiKit.label("Abates: %d de %d javalis" % [_result.kills.size(), maxi(_result.boars_total, _result.kills.size())], "HeaderLabel"))
	var scroller: Array = UiKit.scroll_list(6)
	left.add_child(scroller[0])
	var list: VBoxContainer = scroller[1]
	if _result.kills.is_empty():
		list.add_child(UiKit.muted("Nenhum javali abatido desta vez."))
	for kill: KillInfo in _result.kills:
		list.add_child(_build_kill_row(kill))
	_build_share_row(left)

	var right_scroll: Array = UiKit.scroll_list(10)
	(right_scroll[0] as Control).size_flags_stretch_ratio = 1.0
	columns.add_child(right_scroll[0])
	var right: VBoxContainer = right_scroll[1]
	if _is_network() and not _result.scoreboard.is_empty():
		right.add_child(_build_scoreboard_card())
	right.add_child(_build_payment_card())
	right.add_child(_build_stats_card())


func _is_horde() -> bool:
	return _result != null and _result.is_horde()


## Level played; 0 (results saved before levels existed) counts as level 1.
func _horde_level() -> int:
	return clampi(_result.horde_level, 1, maxi(1, Data.get_horde_level_count()))


func _horde_map_name() -> String:
	if Data.get_map_ids().has(_result.map_id):
		return str(Data.get_map(_result.map_id).get("name", _result.map_id))
	return str(_result.map_id)


func _is_network() -> bool:
	return _result != null and (_result.player_count > 1 or not _result.scoreboard.is_empty())


func _is_solo_horde() -> bool:
	return _is_horde() and not _is_network() and not _in_room() and _result.outcome != HuntResult.Outcome.DISCONNECTED


func _build_scoreboard_card() -> Control:
	var card: PanelContainer = UiKit.card()
	UiKit.mark(card, self, "Scoreboard")
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	box.add_child(UiKit.label("Placar da equipe", "HeaderLabel"))
	for entry: Dictionary in _result.scoreboard:
		var slot: int = int(entry.get("slot", 0))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var swatch: ColorRect = ColorRect.new()
		swatch.color = HunterVisualBase.slot_color(slot)
		swatch.custom_minimum_size = Vector2(SCORE_SWATCH_PX, SCORE_SWATCH_PX)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var player_name: String = str(entry.get("name", ""))
		if player_name == "":
			player_name = SCORE_NAME_FALLBACK % (slot + 1)
		var name_label: Label = UiKit.label(player_name)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_color_override("font_color", HunterVisualBase.slot_color(slot).lightened(0.25))
		row.add_child(name_label)
		var kills_label: Label = UiKit.label("%d abates" % int(entry.get("kills", 0)))
		kills_label.custom_minimum_size = Vector2(SCORE_KILLS_COLUMN_PX, 0)
		kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(kills_label)
		if entry.has("weight_kg"):
			var weight_label: Label = UiKit.label("%s kg" % UiKit.decimal(float(entry["weight_kg"]), 1))
			weight_label.custom_minimum_size = Vector2(WEIGHT_COLUMN_PX, 0)
			weight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(weight_label)
		box.add_child(row)
	return card


func _in_room() -> bool:
	return Net.is_in_room()


func _build_kill_row(kill: KillInfo) -> Control:
	var panel: PanelContainer = UiKit.card()
	panel.custom_minimum_size = Vector2(0, KILL_ROW_HEIGHT)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var icon: TextureRect = UiKit.icon_rect(&"boar", 32)
	if icon != null:
		row.add_child(icon)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	texts.add_child(UiKit.label(UiKit.boar_name(kill.type_id)))
	var detail: String = _kill_detail(kill)
	if detail != "":
		texts.add_child(UiKit.muted(detail))
	var weight: Label = UiKit.label("%s kg" % UiKit.decimal(kill.weight_kg, 1))
	weight.custom_minimum_size = Vector2(WEIGHT_COLUMN_PX, 0)
	weight.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weight.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	weight.size_flags_vertical = Control.SIZE_FILL
	row.add_child(weight)
	var value: Label = UiKit.label(UiKit.money_text(kill.reward_money), "MoneyLabel")
	value.custom_minimum_size = Vector2(VALUE_COLUMN_PX, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.size_flags_vertical = Control.SIZE_FILL
	row.add_child(value)
	return panel


func _kill_detail(kill: KillInfo) -> String:
	var parts: PackedStringArray = []
	var zone: String = ZONE_NAMES.get(String(kill.killing_zone), "")
	if kill.clean_kill:
		parts.append("Tiro limpo (%s)" % zone if zone != "" else "Tiro limpo")
	elif zone != "":
		parts.append("Acerto final: %s" % zone)
	if kill.one_shot:
		parts.append("um tiro só")
	return "  |  ".join(parts)


func _build_payment_card() -> Control:
	var card: PanelContainer = UiKit.card()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	box.add_child(UiKit.label("Pagamento", "HeaderLabel"))
	box.add_child(_value_row("Abates", UiKit.money_text(_result.money_from_kills), &"target"))
	var contract: Dictionary = _contract()
	var bonus_max: int = int(contract.get("bonus_money", 0))
	var horde: bool = _is_horde()
	var bonus_caption: String = "Bônus de defesa" if horde else "Bônus do contrato"
	var stock_caption: String = "Celeiro" if horde else "Lavoura"
	if horde:
		bonus_max = Profile.horde_bonus(100.0, _horde_level())
	if _result.is_victory():
		box.add_child(_value_row(bonus_caption, UiKit.money_text(_result.contract_bonus), &"barn" if horde else &"crop"))
		box.add_child(UiKit.muted("%s em %d%% de %s" % [stock_caption, int(roundf(_result.crop_health_pct)), UiKit.money_text(bonus_max)]))
	else:
		box.add_child(_value_row(bonus_caption, UiKit.money_text(0), &"barn" if horde else &"crop"))
		box.add_child(UiKit.muted("Só na vitória (até %s)" % UiKit.money_text(bonus_max)))
	if _result.fines_money > 0:
		box.add_child(_value_row("Multas", "-" + UiKit.money_text(_result.fines_money), &"coins"))
		box.add_child(UiKit.muted("Fauna protegida"))
	box.add_child(HSeparator.new())
	var total_row: HBoxContainer = HBoxContainer.new()
	total_row.add_theme_constant_override("separation", 12)
	var total_icon: TextureRect = UiKit.icon_rect(&"coins", TOTAL_ICON_PX)
	if total_icon != null:
		total_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		total_row.add_child(total_icon)
	var total_caption: Label = UiKit.label("Total recebido", "HeaderLabel")
	total_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_caption.size_flags_vertical = Control.SIZE_FILL
	total_row.add_child(total_caption)
	_total_label = UiKit.label(UiKit.money_text(_result.total_money), "MoneyLabel")
	_total_label.add_theme_font_size_override("font_size", TOTAL_FONT_PX)
	_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.mark(_total_label, self, "TotalLabel")
	total_row.add_child(_total_label)
	box.add_child(total_row)
	return card


func _build_stats_card() -> Control:
	var card: PanelContainer = UiKit.card()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	if _is_horde():
		box.add_child(_value_row("Ondas vencidas", "%d de %d" % [_result.horde_waves_cleared, _result.horde_wave_count], &"trophy"))
	box.add_child(_value_row("Celeiro preservado" if _is_horde() else "Lavoura preservada", "%d%%" % int(roundf(clampf(_result.crop_health_pct, 0.0, 100.0))), &"barn" if _is_horde() else &"crop"))
	if _result.shots_fired > 0:
		var pct: int = int(roundf(clampf(100.0 * float(_result.shots_hit) / float(_result.shots_fired), 0.0, 100.0)))
		box.add_child(_value_row("Tiros certeiros", "%d%% (%d tiros)" % [pct, _result.shots_fired], &"target"))
	box.add_child(_value_row("Tempo de caçada", _duration_text(_result.duration_s), NO_ICON))
	var heaviest: KillInfo = null
	for kill: KillInfo in _result.kills:
		if heaviest == null or kill.weight_kg > heaviest.weight_kg:
			heaviest = kill
	if heaviest != null:
		box.add_child(_value_row("Maior abate", "%s, %s kg" % [UiKit.boar_name(heaviest.type_id), UiKit.decimal(heaviest.weight_kg, 1)], &"weight"))
	var progress: String = _progress_text()
	if progress != "":
		box.add_child(HSeparator.new())
		box.add_child(UiKit.label(progress, "", true))
	var goal: String = UiKit.next_purchase_hint()
	if goal != "":
		box.add_child(UiKit.label(goal, "MoneyLabel", true))
	return card


func _value_row(caption: String, value: String, icon_id: StringName = &"") -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if icon_id != &"":
		var icon: Control = Control.new() if icon_id == NO_ICON else UiKit.icon_rect(icon_id, ROW_ICON_PX)
		if icon != null:
			icon.custom_minimum_size = Vector2(ROW_ICON_PX, ROW_ICON_PX)
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(icon)
	var left: Label = UiKit.label(caption)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right: Label = UiKit.label(value)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	return row


# --- Trophy share ---

## "Compartilhar troféu" under the kill list (always visible, not in the scroll). Only when the local hunter killed a
## boar and the platform can share. Starts disabled ("Preparando…") until the card image is ready.
func _build_share_row(parent: VBoxContainer) -> void:
	var cfg: Dictionary = TrophyShare.config()
	_share_mode = TrophyShare.current_mode()
	if _result == null or cfg.is_empty() or _share_mode == TrophyShare.MODE_NONE:
		return
	_share_kill = TrophyShare.pick_trophy(_result.kills, Net.get_local_slot())
	if _share_kill == null:
		return
	_share_button = UiKit.button(str(cfg.get("button_busy_text", "")), "SecondaryButton", UiKit.MIN_TOUCH_PX, &"trophy")
	_share_button.disabled = true
	UiKit.mark(_share_button, self, "ShareButton")
	_share_button.pressed.connect(_on_share)
	parent.add_child(_share_button)
	_share_feedback = UiKit.muted("")
	_share_feedback.visible = false
	UiKit.mark(_share_feedback, self, "ShareFeedback")
	parent.add_child(_share_feedback)
	_prepare_share.call_deferred()


func _prepare_share() -> void:
	var cfg: Dictionary = TrophyShare.config()
	await get_tree().create_timer(float(cfg.get("prerender_delay_s", 0.0))).timeout
	if not is_inside_tree():
		return
	var url: String = TrophyShare.resolve_url(ShareBridge.page_url(), cfg)
	var map_name: String = _horde_map_name()
	var info: Dictionary = TrophyShare.build_card_info(_result, _share_kill, UiKit.boar_name(_share_kill.type_id), map_name, url, cfg)
	var text: String = TrophyShare.build_message(_share_kill.weight_kg, _result.map_id, map_name, url, cfg)
	var png: PackedByteArray = await TrophyRenderer.render_png(self, info, int(cfg.get("card_size_px", 0)))
	if not is_inside_tree():
		return
	var staged: bool = not png.is_empty()
	if staged and _share_mode == TrophyShare.MODE_WEB:
		staged = ShareBridge.stage(png, str(cfg.get("file_name", "")), text)
	if not staged:
		_share_button.visible = false   # no image to offer (e.g. no renderer): better no button than a dead one
		return
	_share_png = png
	_share_button.text = UiKit.action_text(str(cfg.get("button_text", "")))
	_share_button.disabled = false


func _on_share() -> void:
	if _share_busy or _share_png.is_empty():
		return
	var cfg: Dictionary = TrophyShare.config()
	if _share_mode == TrophyShare.MODE_WEB:
		# One synchronous eval right here: navigator.share needs the tap's user activation.
		if ShareBridge.trigger(float(cfg.get("url_revoke_delay_s", 0.0))) == "none":
			_show_feedback(str(cfg.get("feedback_failed", "")))
			return
		_wait_share_result()
	else:
		_save_to_pictures()


func _wait_share_result() -> void:
	var cfg: Dictionary = TrophyShare.config()
	var interval: float = maxf(float(cfg.get("result_poll_interval_s", 0.0)), 0.05)
	var timeout: float = float(cfg.get("result_poll_timeout_s", 0.0))
	_share_busy = true
	_share_button.disabled = true
	var waited: float = 0.0
	while ShareBridge.result() == ShareBridge.RESULT_PENDING and waited < timeout:
		await get_tree().create_timer(interval).timeout
		if not is_inside_tree():
			return
		waited += interval
	_share_busy = false
	_share_button.disabled = false
	match ShareBridge.result():
		ShareBridge.RESULT_SHARED:
			_show_feedback(str(cfg.get("feedback_shared", "")))
		ShareBridge.RESULT_DOWNLOADED:
			_show_feedback(str(cfg.get("feedback_downloaded", "")))
		ShareBridge.RESULT_FAILED:
			_show_feedback(str(cfg.get("feedback_failed", "")))


func _save_to_pictures() -> void:
	var cfg: Dictionary = TrophyShare.config()
	var dir: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	var path: String = dir.path_join(str(cfg.get("desktop_file_name", "")).format({"stamp": int(Time.get_unix_time_from_system())}))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE) if dir != "" else null
	if file == null:
		_show_feedback(str(cfg.get("feedback_failed", "")))
		return
	file.store_buffer(_share_png)
	file.close()
	_show_feedback(str(cfg.get("feedback_saved", "")).format({"path": path}))


func _show_feedback(text: String) -> void:
	_feedback_serial += 1
	var serial: int = _feedback_serial
	_share_feedback.text = text
	_share_feedback.visible = text != ""
	await get_tree().create_timer(float(TrophyShare.config().get("feedback_s", 0.0))).timeout
	if is_inside_tree() and serial == _feedback_serial:
		_share_feedback.visible = false


func _exit_tree() -> void:
	if _share_mode == TrophyShare.MODE_WEB and not _share_png.is_empty():
		ShareBridge.release()


# --- Footer ---

func _build_footer(footer: HBoxContainer) -> void:
	var victory: bool = _result != null and _result.is_victory()
	var menu: Button = UiKit.button("Menu", "SecondaryButton", UiKit.MIN_TOUCH_PX, &"home")
	menu.custom_minimum_size.x = 200
	UiKit.mark(menu, self, "MenuButton")
	footer.add_child(menu)
	menu.pressed.connect(_on_menu)
	var retry_text: String = "Caçar de novo" if victory else "Tentar de novo"
	var retry: Button = UiKit.button("Repetir horda" if _is_solo_horde() else retry_text, "SecondaryButton", UiKit.MIN_TOUCH_PX, &"retry")
	retry.custom_minimum_size.x = 240
	UiKit.mark(retry, self, "RetryButton")
	footer.add_child(retry)
	retry.pressed.connect(_on_retry)
	retry.visible = _is_solo_horde() or (not _in_room() and not _is_horde())
	footer.add_child(UiKit.spacer())
	var cont: Button = UiKit.button("Voltar à sala" if _in_room() else "Continuar para a loja", "PrimaryButton", 80, &"back" if _in_room() else &"next")
	cont.custom_minimum_size.x = 360
	UiKit.mark(cont, self, "ContinueButton")
	footer.add_child(cont)
	cont.pressed.connect(_on_continue)
	cont.grab_focus()


func _on_menu() -> void:
	if _in_room():
		Net.leave_room()
	Router.goto(ScenePaths.MAIN_MENU)


func _on_retry() -> void:
	if _is_solo_horde():
		Router.prepare_solo_horde(_horde_level())
		return
	if _result != null:
		Router.selected_map_id = _result.map_id
		Router.selected_contract_index = _result.contract_index
	Router.goto(ScenePaths.PREPARATION)


func _on_continue() -> void:
	if _in_room():
		Router.goto(ScenePaths.LOBBY)
		return
	if _is_solo_horde():
		Router.solo_horde_level = _horde_level()
	elif _result != null and not _is_horde():
		Router.selected_map_id = _result.map_id
		# After a win the next hunt is the next contract (if there is one).
		var next: int = _result.contract_index + (1 if _result.is_victory() else 0)
		Router.selected_contract_index = clampi(next, 0, maxi(0, Profile.get_unlocked_contract_count(_result.map_id) - 1))
	Router.goto(ScenePaths.SHOP)


# --- Texts ---

func _contract() -> Dictionary:
	if _result == null or not Data.get_map_ids().has(_result.map_id):
		return {}
	if _result.contract_index < 0 or _result.contract_index >= Data.get_contract_count(_result.map_id):
		return {}
	return Data.get_contract(_result.map_id, _result.contract_index)


func _contract_line() -> String:
	if _is_horde():
		return "Horda Javali · %s  |  %s" % [Data.get_horde_level(_horde_level()).get("name", ""), _horde_map_name()]
	var contract: Dictionary = _contract()
	if contract.is_empty():
		return ""
	var map_name: String = str(Data.get_map(_result.map_id).get("name", _result.map_id))
	return "Contrato %d: %s  |  %s" % [_result.contract_index + 1, contract.get("name", ""), map_name]


func _progress_text() -> String:
	if _is_horde():
		if _result.is_victory():
			return ""
		if _is_solo_horde() and _result.outcome == HuntResult.Outcome.DEFEAT_CROP:
			return "Seus abates foram pagos. Fique perto do celeiro e use a ceva de milho para afastar parte da horda."
		return HORDE_TIPS.get(_result.outcome, TIPS.get(_result.outcome, ""))
	if _result.is_victory() and not _result.counts_for_progression:
		return NO_PROGRESS_TEXT
	if not _result.is_victory():
		return TIPS.get(_result.outcome, "")
	var count: int = Data.get_contract_count(_result.map_id) if Data.get_map_ids().has(_result.map_id) else 0
	var next: int = _result.contract_index + 1
	if next < count:
		return "Próximo contrato liberado: %d. %s" % [next + 1, Data.get_contract(_result.map_id, next).get("name", "")]
	if count > 0:
		return "Você venceu o último contrato deste mapa. A fazenda está livre dos javalis!"
	return ""


func _duration_text(seconds: float) -> String:
	var total: int = int(roundf(maxf(seconds, 0.0)))
	@warning_ignore("integer_division")
	var minutes: int = total / 60
	if minutes <= 0:
		return "%d s" % total
	return "%d min %02d s" % [minutes, total % 60]


# --- Reward animation ---

func _count_up(total: int) -> void:
	if _total_label == null:
		return
	Sfx.play(&"ui_coin")
	_set_total(0.0)
	var tween: Tween = create_tween()
	tween.tween_method(_set_total, 0.0, float(total), COUNT_UP_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_set_total.bind(float(total)))


func _set_total(value: float) -> void:
	_total_label.text = UiKit.money_text(int(roundf(value)))
