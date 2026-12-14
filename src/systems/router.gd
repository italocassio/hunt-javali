extends Node
## Autoload "Router": the only place that changes scenes, plus the portrait-orientation warning.
## See docs/arquitetura.md §6.6 and §11.

const ORIENTATION_LAYER: int = 100
const ORIENTATION_TEXT: String = "Gire o aparelho para jogar na horizontal"

var selected_map_id: StringName = &"mato_grosso"
var selected_contract_index: int = 0
## Zero selects contracts. The solo level survives preparation, shop and retry only.
var solo_horde_level: int = 0
var last_result: HuntResult = null

var _pending_request: HuntRequest = null
var _orientation_layer: CanvasLayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_orientation_warning()
	get_viewport().size_changed.connect(_update_orientation_warning)
	_update_orientation_warning()


func goto(scene_path: String) -> void:
	get_tree().paused = false
	InputSetup.release_all_actions()
	if not ResourceLoader.exists(scene_path):
		push_error("Router.goto: scene not found: %s" % scene_path)
		return
	if scene_path in [ScenePaths.MAIN_MENU, ScenePaths.MAP_SELECT, ScenePaths.LOBBY]:
		solo_horde_level = 0
	_update_music(scene_path)
	get_tree().change_scene_to_file.call_deferred(scene_path)


## True when game.json "music.scenes" lists this scene (menu music keeps playing there).
func scene_has_music(scene_path: String) -> bool:
	var scenes: Array = Data.get_game().get("music", {}).get("scenes", [])
	return scenes.has(scene_path)


## Plays the configured track on music scenes (no restart if already playing), fades it out elsewhere.
func _update_music(scene_path: String) -> void:
	var cfg: Dictionary = Data.get_game().get("music", {})
	var track: StringName = StringName(str(cfg.get("track", "")))
	if track != &"" and scene_has_music(scene_path):
		Sfx.play_music(track, float(cfg.get("volume_db", 0.0)), float(cfg.get("fade_in_s", 1.0)))
	else:
		Sfx.stop_music(float(cfg.get("fade_out_s", 1.0)))


func get_current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	return scene.scene_file_path if scene != null else ""


func set_pending_request(request: HuntRequest) -> void:
	_pending_request = request


## Does not consume the request.
func get_pending_request() -> HuntRequest:
	return _pending_request


func prepare_solo_horde(level: int = 1) -> void:
	solo_horde_level = level
	goto(ScenePaths.PREPARATION)


func start_hunt(request: HuntRequest) -> void:
	set_pending_request(request)
	goto(ScenePaths.HUNT)


func finish_hunt(result: HuntResult) -> void:
	last_result = result
	Profile.apply_hunt_result(result)
	goto(ScenePaths.RESULT)


func _build_orientation_warning() -> void:
	_orientation_layer = CanvasLayer.new()
	_orientation_layer.name = "OrientationWarning"
	_orientation_layer.layer = ORIENTATION_LAYER
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.08, 0.07, 0.06, 0.96)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	var label: Label = Label.new()
	label.text = ORIENTATION_TEXT
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 32)
	back.add_child(label)
	_orientation_layer.add_child(back)
	_orientation_layer.visible = false
	add_child(_orientation_layer)


func _update_orientation_warning() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	_orientation_layer.visible = size.y > size.x
