extends RefCounted
## HD pinguela (prop `footbridge`): rustic wooden footbridge over the corixo. 12 x 1.2 x 1.5 m, long axis X,
## origin on the ground at the centre. Plank deck across two round-log stringers, a handrail and a lower rail on
## each side held by posts, and an A-frame of two legs plus a brace at each bank (the legs sink 0.15 m below Y=0;
## the middle of the span is carried by the stringers alone, because the channel under it is dug deeper than the
## contract lets a post reach). 100% procedural, one mesh, one shared material (prop_materials.gd).

const HDMesh := preload("res://assets/models/weapons/showcase/hd_mesh.gd")
const PM := preload("res://assets/models/props/prop_materials.gd")
const Common := preload("res://assets/models/props/prop_hd_common.gd")

const HALF_LEN: float = 6.0
const DECK_TOP: float = 0.4
const PLANK_T: float = 0.06
const PLANK_PITCH: float = 0.46
const PLANK_GAP: float = 0.025
const PLANK_HALF_Z: float = 0.72
const STRINGER_Z: float = 0.5
const POST_Z: float = 0.7
const POST_W: float = 0.1
const RAIL_TOP: float = 1.2
const POST_XS: Array[float] = [-5.7, -3.8, -1.9, 0.0, 1.9, 3.8, 5.7]
const LEG_X: float = 5.4
const LEG_BOTTOM: float = -0.08
const AO_RAYS: int = 6
const AO_RADIUS: float = 0.3

static var _cache: Dictionary = {}


static func get_model() -> Dictionary:
	if _cache.is_empty():
		_cache = build()
	return _cache


static func build() -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var m: HDMesh = HDMesh.new()
	_stringers_and_legs(m)
	_deck(m)
	_rails(m)
	return Common.finish(m, t0, AO_RAYS, AO_RADIUS, 0.9, 0.55)


static func _stringers_and_legs(m: HDMesh) -> void:
	Common.paint(m, PM.WOOD_RAW * 0.82, 0.92, PM.F_WOOD, PM.GRAIN_X)
	for sz: float in [-1.0, 1.0]:
		m.cbox(Vector3(0.0, DECK_TOP - PLANK_T - 0.08, sz * STRINGER_Z), Vector3(2.0 * HALF_LEN, 0.16, 0.14), 0.0)
	# bank A-frames: two legs leaning toward each other under each end, tied by a brace
	Common.paint(m, PM.WOOD_RAW * 0.7, 0.92, PM.F_WOOD, PM.GRAIN_Y)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var top: Vector3 = Vector3(sx * LEG_X, DECK_TOP - PLANK_T - 0.16, sz * STRINGER_Z)
			var bottom: Vector3 = Vector3(sx * (LEG_X + 0.3), LEG_BOTTOM, sz * (STRINGER_Z + 0.12))
			Common.beam(m, bottom, top, 0.13, 0.13, 0.0)
		Common.paint(m, PM.WOOD_RAW * 0.78, 0.92, PM.F_WOOD, PM.GRAIN_Z)
		Common.beam(m, Vector3(sx * (LEG_X + 0.15), 0.12, -STRINGER_Z - 0.06), Vector3(sx * (LEG_X + 0.15), 0.12, STRINGER_Z + 0.06), 0.07, 0.07, 0.0)
		Common.paint(m, PM.WOOD_RAW * 0.7, 0.92, PM.F_WOOD, PM.GRAIN_Y)


static func _deck(m: HDMesh) -> void:
	var count: int = int(floor(2.0 * HALF_LEN / PLANK_PITCH))
	var x0: float = -float(count - 1) * 0.5 * PLANK_PITCH
	for i: int in count:
		var k: float = 0.88 + 0.16 * fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		Common.paint(m, PM.WOOD_LIGHT * k, 0.9, PM.F_WOOD, PM.GRAIN_Z)
		m.cbox(Vector3(x0 + float(i) * PLANK_PITCH, DECK_TOP - PLANK_T * 0.5, 0.0),
			Vector3(PLANK_PITCH - PLANK_GAP, PLANK_T, PLANK_HALF_Z * 2.0), 0.0)


static func _rails(m: HDMesh) -> void:
	Common.paint(m, PM.WOOD_RAW, 0.92, PM.F_WOOD, PM.GRAIN_Y)
	for sz: float in [-1.0, 1.0]:
		for px: float in POST_XS:
			var y0: float = DECK_TOP - PLANK_T - 0.1
			m.cbox(Vector3(px, (y0 + RAIL_TOP) * 0.5, sz * POST_Z), Vector3(POST_W, RAIL_TOP - y0, POST_W), 0.0)
	Common.paint(m, PM.WOOD_RAW * 1.08, 0.92, PM.F_WOOD, PM.GRAIN_X)
	for sz: float in [-1.0, 1.0]:
		m.cbox(Vector3(0.0, RAIL_TOP - 0.04, sz * POST_Z), Vector3(2.0 * (POST_XS[POST_XS.size() - 1] + 0.1), 0.07, 0.09), 0.0)
		m.cbox(Vector3(0.0, 0.8, sz * (POST_Z + 0.02)), Vector3(2.0 * (POST_XS[POST_XS.size() - 1] + 0.1), 0.06, 0.05), 0.0)
