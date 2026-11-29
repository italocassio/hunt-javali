extends RefCounted
## HD wasp nest (prop `wasp_nest`, ninho de marimbondo): a hanging teardrop of grey-brown paper built from
## stacked, overlapping scalloped layers, a dark entrance hole at the bottom and a short stub that hangs it from a
## branch. 0.5 x 0.5 x 0.5 m, origin at the bottom centre (Y 0..0.5): the stub tip at Y = 0.5 is the attachment
## point. 100% procedural, one mesh, one shared material (prop_materials.gd).

const HDMesh := preload("res://assets/models/weapons/showcase/hd_mesh.gd")
const PM := preload("res://assets/models/props/prop_materials.gd")
const Common := preload("res://assets/models/props/prop_hd_common.gd")

const SEGS: int = 8
const AO_RAYS: int = 6
const AO_RADIUS: float = 0.12

## Paper layers, top to bottom: [y of the rim, radius of the rim, y of the lower edge, radius of the lower edge].
## Each layer is a short skirt that flares out and tucks back in, so the layers overlap like shingles.
const LAYERS: Array = [
	[0.40, 0.10, 0.31, 0.17],
	[0.34, 0.17, 0.23, 0.225],
	[0.27, 0.21, 0.15, 0.235],
	[0.19, 0.21, 0.08, 0.19],
	[0.11, 0.17, 0.03, 0.10],
]

static var _cache: Dictionary = {}


static func get_model() -> Dictionary:
	if _cache.is_empty():
		_cache = build()
	return _cache


static func build() -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var m: HDMesh = HDMesh.new()
	var k: int = 0
	for L: Array in LAYERS:
		var tone: float = 0.9 + 0.1 * float(k % 2) + 0.03 * float(k)
		Common.paint(m, Color(0.5, 0.45, 0.37) * tone, 0.95, PM.F_WOOD, PM.GRAIN_Y)
		# profile grows in Y (outside faces out): lower edge, flare, then the top edge tucked under the layer above
		var prof: Array = [Vector3(L[2], L[3], 0.0), Vector3(L[0] - 0.02, L[1], 0.0), Vector3(L[0], L[1] * 0.8, 0.0)]
		m.lathe(prof, SEGS, Vector3.ZERO, Vector3.UP)
		k += 1
	# dark entrance: an inverted cone cap under the last layer
	Common.paint(m, Color(0.12, 0.09, 0.07), 1.0, PM.F_WOOD, PM.GRAIN_Y)
	m.lathe([Vector3(0.05, 0.0, 0.0), Vector3(0.03, 0.09, 0.0)], SEGS, Vector3.ZERO, Vector3.UP)
	# stub that hangs the nest from a branch
	Common.paint(m, Color(0.4, 0.33, 0.25), 0.95, PM.F_WOOD, PM.GRAIN_Y)
	m.lathe([Vector3(0.38, 0.05, 0.0), Vector3(0.5, 0.03, 0.0)], 5, Vector3.ZERO, Vector3.UP)
	return Common.finish(m, t0, AO_RAYS, AO_RADIUS, 0.9, 0.6)
