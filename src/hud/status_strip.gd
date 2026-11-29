class_name StatusStrip
extends Control
## Chips of the hunter's hazard statuses (docs/plano_pantanal.md section 7): "Preso", "Marimbondos", "Sangrando",
## "Atoleiro" and "Vau", each an icon plus a short word on the same HudPanel as the HealthStrip. Pure display: the Hud
## feeds it with set_status. The chips are placed by this script (no container that could grow the height); with no
## status on, the strip is invisible and takes no room. The first chips sit on the bottom row, the next rows grow upward.

const CHIP_HEIGHT_PX: float = HealthStrip.HEIGHT_PX
const CHIP_PAD_X_PX: float = 8.0
const CHIP_GAP_PX: float = 6.0          # chip to chip on a row
const ROW_GAP_PX: float = 4.0           # row to row
const ICON_PX: float = 20.0
const FONT_PX: int = HealthStrip.VEST_FONT_PX
const ICON_TEXT_GAP_PX: float = 4.0
const OUTLINE_PX: int = HealthStrip.OUTLINE_PX
const PANEL_RADIUS_PX: int = HealthStrip.PANEL_RADIUS_PX
const COLOR_WARN: Color = HealthStrip.COLOR_WARN
const COLOR_DANGER: Color = HealthStrip.COLOR_DANGER
const COLOR_OUTLINE: Color = HealthStrip.COLOR_OUTLINE
const COLOR_PANEL: Color = HealthStrip.COLOR_PANEL

## Fixed order of the chips, left to right and bottom row first. Text is what the player reads.
const ORDER: Array[StringName] = [Ids.S_HELD, Ids.S_SWARMED, Ids.S_BLEEDING, Ids.S_MUD, Ids.S_WADING]
const TEXTS: Dictionary = {
	Ids.S_HELD: "Preso",
	Ids.S_SWARMED: "Marimbondos",
	Ids.S_BLEEDING: "Sangrando",
	Ids.S_MUD: "Atoleiro",
	Ids.S_WADING: "Vau",
}
const ICON_IDS: Dictionary = {
	Ids.S_HELD: &"held",
	Ids.S_SWARMED: &"wasps",
	Ids.S_BLEEDING: &"bleeding",
	Ids.S_MUD: &"mud",
	Ids.S_WADING: &"wading",
}
const DANGER_STATUSES: Array[StringName] = [Ids.S_BLEEDING, Ids.S_HELD]

var max_width_px: float = 0.0     # 0 = one row, however wide; the Hud sets the room it has
var align_end: bool = false       # true: rows hug the right edge (strip placed left of something)

var _on: Dictionary = {}          # status -> bool
var _chips: Dictionary = {}       # status -> Control
var _icons: Dictionary = {}       # status -> TextureRect
var _labels: Dictionary = {}      # status -> Label
var _widths: Dictionary = {}      # status -> float, width of each chip
var _rects: Dictionary = {}       # status -> Rect2 (strip coordinates) of the chips that are on
var _panel_style: StyleBox = null


func _init() -> void:
	name = "StatusStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for status: StringName in ORDER:
		_on[status] = false
		var chip: Control = Control.new()
		chip.name = "Chip_%s" % status
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.visible = false
		var icon: TextureRect = TextureRect.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2.ONE * ICON_PX
		var icon_path: String = ScenePaths.icon(ICON_IDS[status])
		if AssetLoader.exists(icon_path):
			icon.texture = AssetLoader.load_resource(icon_path) as Texture2D
		icon.visible = icon.texture != null
		chip.add_child(icon)
		var label: Label = Label.new()
		label.name = "Text"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.theme_type_variation = &"HudLabel"
		label.add_theme_font_size_override("font_size", FONT_PX)
		label.add_theme_color_override("font_color", COLOR_DANGER if DANGER_STATUSES.has(status) else COLOR_WARN)
		label.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
		label.add_theme_constant_override("outline_size", OUTLINE_PX)
		label.text = String(TEXTS[status])
		chip.add_child(label)
		add_child(chip)
		_chips[status] = chip
		_icons[status] = icon
		_labels[status] = label


func _ready() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme != null and theme.has_stylebox(&"panel", &"HudPanel"):
		_panel_style = theme.get_stylebox(&"panel", &"HudPanel")
	else:
		var flat: StyleBoxFlat = StyleBoxFlat.new()
		flat.bg_color = COLOR_PANEL
		flat.set_corner_radius_all(PANEL_RADIUS_PX)
		_panel_style = flat
	_measure()
	_layout()


func _draw() -> void:
	if _panel_style == null:
		return
	for status: StringName in ORDER:
		if _rects.has(status):
			draw_style_box(_panel_style, _rects[status])


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


## Turns one chip on or off. Unknown statuses are ignored.
func set_status(status: StringName, on: bool) -> void:
	if not _on.has(status) or bool(_on[status]) == on:
		return
	_on[status] = on
	_layout()


func get_active_count() -> int:
	var count: int = 0
	for status: StringName in ORDER:
		if bool(_on[status]):
			count += 1
	return count


## Room the strip may use before it wraps to a new row (0 = no limit). Relays out.
func set_max_width(width_px: float) -> void:
	max_width_px = width_px
	_layout()


## Rows hug the right edge (true) or the left edge (false, default). Relays out.
func set_align_end(value: bool) -> void:
	align_end = value
	_layout()


## For tests: statuses in chip order, the text of a chip, whether it shows, its rectangle (strip coordinates, zero
## rectangle when it is off), whether its icon loaded and the colour of its word.
func get_chip_order() -> Array[StringName]:
	return ORDER.duplicate()


func get_chip_text(status: StringName) -> String:
	return (_labels[status] as Label).text if _labels.has(status) else ""


func is_chip_visible(status: StringName) -> bool:
	return _chips.has(status) and (_chips[status] as Control).visible


func get_chip_rect(status: StringName) -> Rect2:
	return _rects.get(status, Rect2()) as Rect2


func has_chip_icon(status: StringName) -> bool:
	return _icons.has(status) and (_icons[status] as TextureRect).texture != null


func get_chip_color(status: StringName) -> Color:
	return (_labels[status] as Label).get_theme_color("font_color") if _labels.has(status) else Color.TRANSPARENT


## The chip width: padding, the icon (when it loaded), the gap to the word and the word.
func _measure() -> void:
	for status: StringName in ORDER:
		var icon: TextureRect = _icons[status]
		var label: Label = _labels[status]
		var text_w: float = label.get_combined_minimum_size().x
		var text_h: float = label.get_combined_minimum_size().y
		var icon_w: float = (ICON_PX + ICON_TEXT_GAP_PX) if icon.visible else 0.0
		_widths[status] = CHIP_PAD_X_PX * 2.0 + icon_w + text_w
		icon.position = Vector2(CHIP_PAD_X_PX, (CHIP_HEIGHT_PX - ICON_PX) * 0.5)
		label.position = Vector2(CHIP_PAD_X_PX + icon_w, (CHIP_HEIGHT_PX - text_h) * 0.5)
		label.size = Vector2(text_w, text_h)
		(_chips[status] as Control).size = Vector2(float(_widths[status]), CHIP_HEIGHT_PX)


## Rows from the bottom up: a chip that does not fit in max_width_px starts the next row above. The strip's minimum
## size is the box around all rows, so the Hud's anchors and grow directions place it; with nothing on it hides.
func _layout() -> void:
	if _widths.is_empty():   # fonts are known only once the strip is in the tree (_ready measures and lays out)
		return
	var rows: Array[Array] = [[]]
	var row_w: float = 0.0
	for status: StringName in ORDER:
		if not bool(_on[status]):
			continue
		var w: float = float(_widths[status])
		var row: Array = rows[rows.size() - 1]
		if not row.is_empty() and max_width_px > 0.0 and row_w + CHIP_GAP_PX + w > max_width_px:
			rows.append([])
			row = rows[rows.size() - 1]
			row_w = 0.0
		if not row.is_empty():
			row_w += CHIP_GAP_PX
		row.append(status)
		row_w += w
	var widths: Array[float] = []
	var total_w: float = 0.0
	for row: Array in rows:
		var rw: float = 0.0
		for status: StringName in row:
			rw += float(_widths[status]) + (CHIP_GAP_PX if rw > 0.0 else 0.0)
		widths.append(rw)
		total_w = maxf(total_w, rw)
	var count: int = get_active_count()
	var row_count: int = rows.size() if count > 0 else 0
	var total_h: float = float(row_count) * CHIP_HEIGHT_PX + float(maxi(row_count - 1, 0)) * ROW_GAP_PX
	custom_minimum_size = Vector2(total_w, total_h)
	visible = count > 0
	var box_w: float = maxf(size.x, total_w)
	var box_h: float = maxf(size.y, total_h)
	_rects.clear()
	for status: StringName in ORDER:
		(_chips[status] as Control).visible = bool(_on[status])
	for r: int in rows.size():
		var y: float = box_h - float(r + 1) * CHIP_HEIGHT_PX - float(r) * ROW_GAP_PX
		var x: float = (box_w - widths[r]) if align_end else 0.0
		for status: StringName in rows[r]:
			var rect: Rect2 = Rect2(Vector2(x, y), Vector2(float(_widths[status]), CHIP_HEIGHT_PX))
			(_chips[status] as Control).position = rect.position
			_rects[status] = rect
			x += rect.size.x + CHIP_GAP_PX
	queue_redraw()
