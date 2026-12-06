class_name TrophyRenderer
extends RefCounted
## Renders the trophy card (assets/ui/share/trophy_card.tscn, or a plain fallback when the art is missing) in an
## offscreen SubViewport and returns it as PNG bytes. Empty bytes when the renderer produces no image (headless).

const FALLBACK_BG: Color = Color(0.118, 0.102, 0.086)
const FALLBACK_TITLE_PX: int = 72
const FALLBACK_WEIGHT_PX: int = 160
const FALLBACK_LINE_PX: int = 48
const FALLBACK_URL_PX: int = 40
const FALLBACK_BAND_COUNT: int = 5
const FALLBACK_VICTORY_TITLE: String = "Troféu de caça"
const FALLBACK_DEFEAT_TITLE: String = "Caçada encerrada"
const FRAMES_TO_WAIT: int = 2


## Card node for `info` (docs/roteiro.md A1 contract). Never null: falls back to a code-built card.
static func build_card(info: Dictionary, size_px: int) -> Control:
	var card: Control = AssetLoader.instantiate(TrophyShare.CARD_SCENE_PATH) as Control
	if card != null and card.has_method("setup"):
		card.call("setup", info)
		return card
	if card != null:
		card.queue_free()
	return _fallback_card(info, size_px)


## `host` must be in the tree. The SubViewport is added and removed here.
static func render_png(host: Node, info: Dictionary, size_px: int) -> PackedByteArray:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(size_px, size_px)
	viewport.transparent_bg = false
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.add_child(viewport)
	var card: Control = build_card(info, size_px)
	viewport.add_child(card)
	card.size = Vector2(size_px, size_px)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tree: SceneTree = host.get_tree()
	for i: int in FRAMES_TO_WAIT:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(host) or not host.is_inside_tree():
			break
	var png: PackedByteArray = PackedByteArray()
	if is_instance_valid(viewport) and tree != null:
		var image: Image = viewport.get_texture().get_image()
		if image != null and not image.is_empty() and image.get_width() == size_px and image.get_height() == size_px:
			png = image.save_png_to_buffer()
	if is_instance_valid(viewport):
		viewport.queue_free()
	return png


static func _fallback_card(info: Dictionary, size_px: int) -> Control:
	var root: Control = Control.new()
	root.custom_minimum_size = Vector2(size_px, size_px)
	var bg: ColorRect = ColorRect.new()
	bg.color = FALLBACK_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(float(size_px) / float(FALLBACK_BAND_COUNT * 4)))
	root.add_child(column)
	var victory: bool = bool(info.get("victory", true))
	_add_line(column, FALLBACK_VICTORY_TITLE if victory else FALLBACK_DEFEAT_TITLE, FALLBACK_TITLE_PX, UiKit.GOLD_COLOR)
	_add_line(column, str(info.get("boar_name", "")), FALLBACK_LINE_PX, UiKit.TEXT_COLOR)
	_add_line(column, "%s kg" % TrophyShare.weight_text(float(info.get("weight_kg", 0.0))), FALLBACK_WEIGHT_PX, UiKit.TEXT_COLOR)
	_add_line(column, str(info.get("map_name", "")), FALLBACK_LINE_PX, UiKit.TEXT_COLOR)
	_add_line(column, str(info.get("subtitle", "")), FALLBACK_LINE_PX, UiKit.MUTED_COLOR)
	_add_line(column, str(info.get("url_text", "")), FALLBACK_URL_PX, UiKit.MUTED_COLOR)
	return root


static func _add_line(column: VBoxContainer, text: String, font_px: int, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_px)
	label.add_theme_color_override("font_color", color)
	column.add_child(label)
