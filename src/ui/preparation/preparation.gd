extends Control
## Pick a contract or a solo Horde level (%HordeLevel_<level>) and set the loadout.
## Nodes: Contract_<index>, %WeaponSlot0/1, %DogOption, Item_<id>, %StartHuntButton, %ShopButton, %BackButton.

var _map_id: StringName = &"mato_grosso"
var _selected: int = 0
var _contract_buttons: Array[Button] = []
var _detail_box: VBoxContainer = null
var _start: Button = null
var _solo_horde: bool = false
var _horde_buttons: Array[Button] = []
var _loadout_panel: LoadoutPanel = null


func _ready() -> void:
	_solo_horde = Router.solo_horde_level > 0
	var title: String = "Horda solo"
	if not _solo_horde:
		_map_id = Router.selected_map_id
		var unlocked: int = Profile.get_unlocked_contract_count(_map_id)
		_selected = clampi(Router.selected_contract_index, 0, maxi(0, unlocked - 1))
		title = "Preparação: %s" % Data.get_map(_map_id).get("name", _map_id)

	var page: Dictionary = UiKit.build_page(self, title, true, ScenePaths.PREPARATION_BACKGROUND, UiKit.VEIL_MEDIUM_ALPHA)
	var body: VBoxContainer = page["body"]
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	body.add_child(columns)

	# Left: level or contract selection and details
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.add_theme_constant_override("separation", 10)
	columns.add_child(_wrap_in_card(left))
	left.add_child(UiKit.label("Escolha o nível" if _solo_horde else "Contratos", "HeaderLabel"))
	var list: Array = UiKit.scroll_list(8)
	left.add_child(list[0])
	var choices: VBoxContainer = list[1]
	if _solo_horde:
		for level: int in range(1, Data.get_horde_level_count() + 1):
			var button: Button = _build_horde_button(level)
			choices.add_child(button)
			_horde_buttons.append(button)
	else:
		for i: int in Data.get_contract_count(_map_id):
			var b: Button = _build_contract_button(i)
			choices.add_child(b)
			_contract_buttons.append(b)
	# Keep the contract summary pinned under the long list of contracts.
	var details_parent: VBoxContainer = choices if _solo_horde else left
	details_parent.add_child(HSeparator.new())
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 6 if _solo_horde else 4)
	details_parent.add_child(_detail_box)

	# Right: loadout
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_constant_override("separation", 10)
	columns.add_child(_wrap_in_card(right))
	right.add_child(UiKit.label("Equipamento da horda" if _solo_horde else "Equipamento da caçada", "HeaderLabel"))
	var loadout_scroll: Array = UiKit.scroll_list(10)
	right.add_child(loadout_scroll[0])
	_loadout_panel = LoadoutPanel.new()
	loadout_scroll[1].add_child(_loadout_panel)
	_loadout_panel.setup(self)

	var footer: HBoxContainer = page["footer"]
	var back: Button = UiKit.button("Voltar", "SecondaryButton", UiKit.MIN_TOUCH_PX, &"back")
	back.custom_minimum_size.x = 200
	UiKit.mark(back, self, "BackButton")
	footer.add_child(back)
	back.pressed.connect(func() -> void: Router.goto(ScenePaths.MAIN_MENU if _solo_horde else ScenePaths.MAP_SELECT))
	var shop: Button = UiKit.button("Loja", "SecondaryButton", UiKit.MIN_TOUCH_PX, &"shop")
	shop.custom_minimum_size.x = 200
	UiKit.mark(shop, self, "ShopButton")
	footer.add_child(shop)
	shop.pressed.connect(func() -> void: Router.goto(ScenePaths.SHOP))
	footer.add_child(UiKit.spacer())
	_start = UiKit.button("Iniciar horda" if _solo_horde else "Iniciar caçada", "PrimaryButton", 80, &"play")
	_start.custom_minimum_size.x = 340
	UiKit.mark(_start, self, "StartHuntButton")
	footer.add_child(_start)
	_start.pressed.connect(_on_start)

	if _solo_horde:
		_select_horde(Router.solo_horde_level)
	else:
		_select(_selected)
	if not _start.disabled:
		_start.grab_focus()
	elif not _horde_buttons.is_empty():
		_horde_buttons[0].grab_focus()


## Translucent panel behind a column so it reads over the painted background. Equal width per column.
func _wrap_in_card(content: Control) -> PanelContainer:
	var panel: PanelContainer = UiKit.card()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	return panel


func _build_horde_button(level: int) -> Button:
	var cfg: Dictionary = Data.get_horde_level(level)
	var button: Button = UiKit.button(str(cfg.get("name", "Nível %d" % level)), "SecondaryButton", UiKit.MIN_TOUCH_PX, &"", false)
	button.toggle_mode = true
	button.disabled = cfg.is_empty()
	UiKit.mark(button, self, "HordeLevel_%d" % level)
	button.pressed.connect(_select_horde.bind(level))
	return button


func _select_horde(level: int) -> void:
	var cfg: Dictionary = Data.get_horde_level(level)
	var valid: bool = not cfg.is_empty()
	_start.disabled = not valid
	if valid:
		Router.solo_horde_level = level
	for i: int in _horde_buttons.size():
		_horde_buttons[i].set_pressed_no_signal(valid and i + 1 == level)
	for child: Node in _detail_box.get_children():
		_detail_box.remove_child(child)
		child.queue_free()
	if not valid:
		_detail_box.add_child(UiKit.label("Escolha um nível disponível para começar.", "", true))
		return
	var map_id: StringName = StringName(str(cfg.get("map_id", "")))
	var infinite: bool = bool((cfg.get("ammo", {}) as Dictionary).get("infinite", true))
	_detail_box.add_child(UiKit.label("%s · %d ondas" % [Data.get_map(map_id).get("name", map_id), (cfg.get("waves", []) as Array).size()], "HeaderLabel", true))
	_detail_box.add_child(UiKit.label("Defenda o celeiro. Se o milho acabar ou você cair, a horda termina.", "", true))
	if bool((cfg.get("confine", {}) as Dictionary).get("enabled", false)):
		_detail_box.add_child(UiKit.label("Fique dentro do cercado. O cachaço rei chega na última onda.", "", true))
	_detail_box.add_child(UiKit.label("Preserve o milho para ganhar até %s na vitória." % UiKit.money_text(int(cfg.get("victory_bonus_money", 0))), "MoneyLabel", true))
	_loadout_panel.set_weapons_locked("Todas as armas liberadas · munição infinita." if infinite else "Todas as armas liberadas · munição limitada. Reabasteça no celeiro.")


# --- Contracts ---

func _build_contract_button(index: int) -> Button:
	var c: Dictionary = Data.get_contract(_map_id, index)
	var unlocked: bool = Profile.is_contract_unlocked(_map_id, index)
	var b: Button = UiKit.button("", "SecondaryButton", 76, &"", false)
	b.name = "Contract_%d" % index
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = not unlocked
	var status: String
	if not unlocked:
		status = "Trancado: vença o contrato anterior"
	elif Profile.is_contract_completed(_map_id, index):
		status = "Vencido (lavoura %d%%)" % int(roundf(Profile.get_best_crop_pct(_map_id, index)))
	else:
		status = "Disponível"
	b.text = "%d. %s  |  %d javalis\n%s" % [index + 1, c.get("name", ""), _boar_total(c), status]
	b.pressed.connect(_select.bind(index))
	return b


func _select(index: int) -> void:
	if not Profile.is_contract_unlocked(_map_id, index):
		return
	_selected = index
	Router.selected_contract_index = index
	for i: int in _contract_buttons.size():
		_contract_buttons[i].set_pressed_no_signal(i == index)
	_fill_detail()


func _fill_detail() -> void:
	for child: Node in _detail_box.get_children():
		child.queue_free()
	var c: Dictionary = Data.get_contract(_map_id, _selected)
	_detail_box.add_child(UiKit.label(str(c.get("name", "")), "HeaderLabel"))
	_detail_box.add_child(UiKit.label(str(c.get("description", "")), "", true))
	var comp: Dictionary = {}
	for g: Dictionary in c.get("groups", []):
		for m: Variant in g.get("members", []):
			comp[str(m)] = int(comp.get(str(m), 0)) + 1
	var parts: PackedStringArray = []
	for type_id: StringName in Data.get_boar_type_ids():
		if comp.has(String(type_id)):
			parts.append("%d x %s" % [comp[String(type_id)], UiKit.boar_name(type_id)])
	_detail_box.add_child(UiKit.label("Alvos (%d): %s" % [_boar_total(c), ", ".join(parts)], "", true))
	_detail_box.add_child(UiKit.label("Prêmio por abate: x%s   |   Bônus de lavoura: até %s" % [UiKit.decimal(float(c.get("reward_mult", 1.0)), 2), UiKit.money_text(int(c.get("bonus_money", 0)))], "MoneyLabel", true))


func _boar_total(c: Dictionary) -> int:
	var total: int = 0
	for g: Dictionary in c.get("groups", []):
		total += (g.get("members", []) as Array).size()
	return total



func _on_start() -> void:
	if _solo_horde:
		var request: HuntRequest = Profile.build_solo_horde_request(Router.solo_horde_level)
		if request == null:
			Sfx.play(&"ui_error")
			return
		Router.start_hunt(request)
		return
	if not Profile.is_contract_unlocked(_map_id, _selected):
		Sfx.play(&"ui_error")
		return
	Router.selected_contract_index = _selected
	Router.start_hunt(Profile.build_hunt_request(_map_id, _selected))
