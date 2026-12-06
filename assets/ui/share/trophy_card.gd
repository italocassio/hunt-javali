extends Control
## Shareable trophy card, 1080x1080. Pure 2D procedural drawing, no animation, no async loading:
## it is complete one frame after setup(). Everything comes from setup(); it reads no globals.

const CARD_SIZE := 1080.0
const GAME_NAME := "Caçada ao Javali"

const SKY_TOP := Color("#E2873A")
const SKY_MID := Color("#F2C12E")
const SKY_LOW := Color("#F7E3A1")
const HILL_FAR := Color("#6E8A4A")
const HILL_NEAR := Color("#2F5D3A")
const GROUND := Color("#A4442A")
const GROUND_DARK := Color("#7C3220")
const INK := Color("#1E1A16")
const TEXT := Color("#F4EFE6")
const GOLD := Color("#F2C12E")
const DANGER := Color("#D9452B")
const MONEY := Color("#3FAF5A")

const FALLBACK_URL := "italocassio.github.io/hunt-javali"
const FALLBACK_BOAR := "Javali"
const FALLBACK_MAP := "Mato Grosso"

## Silhouette scale per boar type (drawn facing right, ~400 x 240 design box).
const TYPE_SCALE := {
	&"piglet": 0.62,
	&"sow": 0.85,
	&"boar": 1.0,
	&"alpha": 1.12,
	&"boss": 1.28,
	&"monteiro": 0.95,
}
var BODY := PackedVector2Array([
	Vector2(10, 120), Vector2(30, 78), Vector2(80, 54), Vector2(140, 40), Vector2(205, 46),
	Vector2(255, 62), Vector2(300, 78), Vector2(338, 98), Vector2(384, 116), Vector2(392, 134),
	Vector2(372, 150), Vector2(336, 154), Vector2(306, 164), Vector2(280, 184), Vector2(230, 190),
	Vector2(150, 188), Vector2(70, 184), Vector2(28, 168), Vector2(8, 142),
])
var MANE := PackedVector2Array([
	Vector2(60, 60), Vector2(66, 34), Vector2(84, 52), Vector2(98, 22), Vector2(116, 46),
	Vector2(132, 14), Vector2(150, 40), Vector2(170, 12), Vector2(188, 42), Vector2(210, 18),
	Vector2(226, 48), Vector2(250, 28), Vector2(262, 62), Vector2(250, 70), Vector2(70, 80),
])
var EAR := PackedVector2Array([Vector2(286, 76), Vector2(300, 36), Vector2(328, 74)])
var LEGS := [
	Rect2(40, 170, 26, 64), Rect2(86, 176, 26, 58),
	Rect2(222, 176, 26, 58), Rect2(262, 168, 26, 66),
]

var _boar_type: StringName = &"boar"
var _boar_name := FALLBACK_BOAR
var _weight_kg := 0.0
var _map_name := FALLBACK_MAP
var _subtitle := ""
var _victory := true
var _url_text := FALLBACK_URL
var _font: Font


func _init() -> void:
	custom_minimum_size = Vector2(CARD_SIZE, CARD_SIZE)
	size = Vector2(CARD_SIZE, CARD_SIZE)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(info: Dictionary) -> void:
	_boar_type = StringName(info.get("boar_type_id", &"boar"))
	var nm := str(info.get("boar_name", ""))
	_boar_name = nm if not nm.is_empty() else FALLBACK_BOAR
	_weight_kg = maxf(float(info.get("weight_kg", 0.0)), 0.0)
	var mp := str(info.get("map_name", ""))
	_map_name = mp if not mp.is_empty() else FALLBACK_MAP
	_subtitle = str(info.get("subtitle", ""))
	_victory = bool(info.get("victory", true))
	var url := str(info.get("url_text", ""))
	_url_text = url if not url.is_empty() else FALLBACK_URL
	queue_redraw()


func _ready() -> void:
	size = Vector2(CARD_SIZE, CARD_SIZE)
	queue_redraw()


func _get_font() -> Font:
	if _font == null:
		_font = get_theme_default_font()
		if _font == null:
			_font = ThemeDB.fallback_font
	return _font


## Centered text with a dark outline so it reads on any background.
func _text(txt: String, cy: float, font_size: int, color: Color, outline: int = 0, cx: float = CARD_SIZE * 0.5, max_w: float = 1000.0) -> void:
	var font := _get_font()
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var fs := font_size
	if w > max_w:
		fs = int(font_size * max_w / w)
		w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(cx - w * 0.5, cy)
	if outline > 0:
		draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, INK)
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _draw() -> void:
	_draw_scenery()
	_draw_boar(Vector2(CARD_SIZE * 0.5, 520.0))
	_draw_texts()


func _draw_scenery() -> void:
	# Sky: three bands blended with vertical gradient strips.
	var strips := 36
	var horizon := 640.0
	for i in strips:
		var t := float(i) / float(strips - 1)
		var c := SKY_TOP.lerp(SKY_MID, minf(t * 2.0, 1.0)) if t < 0.5 else SKY_MID.lerp(SKY_LOW, (t - 0.5) * 2.0)
		draw_rect(Rect2(0, horizon * i / strips, CARD_SIZE, horizon / strips + 2.0), c)
	# Sun
	draw_circle(Vector2(790, 520), 150.0, Color(1, 0.93, 0.7, 0.35))
	draw_circle(Vector2(790, 520), 105.0, Color("#FBE9A8"))
	# Far and near hills
	draw_colored_polygon(_hill(560.0, 40.0, 0.0), HILL_FAR)
	draw_colored_polygon(_hill(610.0, 34.0, 1.7), HILL_NEAR)
	# Ground
	draw_rect(Rect2(0, 640, CARD_SIZE, 440), GROUND)
	draw_rect(Rect2(0, 640, CARD_SIZE, 14), GROUND_DARK)
	for i in 6:
		var y := 700.0 + i * 52.0
		draw_rect(Rect2(0, y, CARD_SIZE, 4 + i), GROUND_DARK.lerp(GROUND, 0.4))
	# Cerrado trees silhouettes
	for tx in [90.0, 210.0, 930.0, 1010.0]:
		_draw_tree(Vector2(tx, 626.0), 0.8 + 0.25 * fmod(tx, 3.0) / 3.0)


func _hill(base_y: float, amp: float, phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 18
	for i in n + 1:
		var x := CARD_SIZE * i / n
		pts.append(Vector2(x, base_y - amp * (0.5 + 0.5 * sin(x * 0.006 + phase))))
	pts.append(Vector2(CARD_SIZE, 660.0))
	pts.append(Vector2(0, 660.0))
	return pts


func _draw_tree(base: Vector2, s: float) -> void:
	draw_rect(Rect2(base.x - 5 * s, base.y - 60 * s, 10 * s, 60 * s), Color("#3A2A1E"))
	draw_circle(base + Vector2(0, -78) * s, 38.0 * s, HILL_NEAR.darkened(0.15))
	draw_circle(base + Vector2(-26, -60) * s, 26.0 * s, HILL_NEAR.darkened(0.15))
	draw_circle(base + Vector2(26, -62) * s, 26.0 * s, HILL_NEAR.darkened(0.15))


func _draw_boar(center: Vector2) -> void:
	var k := float(TYPE_SCALE.get(_boar_type, 1.0)) * 1.05
	var origin := center - Vector2(200, 120) * k  # box center to origin
	var xf := Transform2D(0.0, Vector2(k, k), 0.0, origin)
	# Ground shadow
	draw_set_transform_matrix(Transform2D(0.0, Vector2(1, 1), 0.0, Vector2.ZERO))
	draw_set_transform(center + Vector2(0, 120 * k + 4), 0.0, Vector2(1.0, 0.16))
	draw_circle(Vector2.ZERO, 215.0 * k, Color(0, 0, 0, 0.35))
	draw_set_transform_matrix(xf)
	var col := Color("#2A1D16")
	for r in LEGS:
		draw_rect(r, col.darkened(0.15))
	draw_colored_polygon(MANE, col.lightened(0.08))
	draw_colored_polygon(BODY, col)
	draw_colored_polygon(EAR, col.lightened(0.08))
	# Tusk, eye, tail, belly highlight, snout disk
	draw_colored_polygon(PackedVector2Array([Vector2(352, 146), Vector2(366, 112), Vector2(372, 150)]), Color("#F4EFE6"))
	draw_circle(Vector2(322, 100), 7.0, Color("#F2C12E"))
	draw_circle(Vector2(323, 100), 3.0, INK)
	draw_circle(Vector2(386, 126), 6.0, Color("#4A342A"))
	draw_line(Vector2(14, 112), Vector2(-14, 92), col, 6.0, true)
	draw_line(Vector2(60, 150), Vector2(230, 156), col.lightened(0.14), 5.0, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_texts() -> void:
	# Top ribbon
	var ribbon := "TROFÉU DE CAÇA" if _victory else "ÚLTIMA CAÇADA"
	draw_rect(Rect2(0, 0, CARD_SIZE, 120), Color(INK, 0.82))
	draw_rect(Rect2(0, 116, CARD_SIZE, 6), GOLD if _victory else DANGER)
	_text(ribbon, 84.0, 66, GOLD if _victory else TEXT, 0, CARD_SIZE * 0.5 + 40.0)
	draw_circle(Vector2(240, 62), 26.0, GOLD if _victory else DANGER)
	draw_circle(Vector2(240, 62), 14.0, INK)
	# Boar name above silhouette
	_text(_boar_name.to_upper(), 214.0, 78, TEXT, 12)
	# Weight, the hero of the thumbnail
	var kg := "%d kg" % int(round(_weight_kg))
	draw_rect(Rect2(0, 684, CARD_SIZE, 264), Color(INK, 0.72))
	_text(kg, 832.0, 200, GOLD, 12)
	# Context lines
	var sub := _subtitle if not _subtitle.is_empty() else _map_name
	_text(sub, 930.0, 40, TEXT, 6, CARD_SIZE * 0.5, 960.0)
	if not _subtitle.is_empty() and not _subtitle.contains(_map_name):
		_text(_map_name, 300.0, 54, TEXT, 8, CARD_SIZE * 0.5, 960.0)
	# Footer: game name and URL
	draw_rect(Rect2(0, 948, CARD_SIZE, 132), INK)
	draw_rect(Rect2(0, 948, CARD_SIZE, 5), GOLD)
	_text(GAME_NAME, 1008.0, 56, GOLD, 0)
	_text(_url_text, 1058.0, 40, TEXT, 0, CARD_SIZE * 0.5, 1000.0)
