extends RefCounted
## HD wasp nest (prop `wasp_nest`, ninho de marimbondo): a free-standing prop. A thin, leaning dead tree snag rises
## from the ground (origin at its foot, Y up), a short side branch near the top carries the nest, a hanging teardrop
## of grey-brown paper built from stacked scalloped layers with a dark entrance at the bottom. The nest centre is at
## Y = NEST_CENTER_Y (about 3 m). No collision. 100% procedural, one mesh, one shared material (prop_materials.gd).

const HDMesh := preload("res://assets/models/weapons/showcase/hd_mesh.gd")
const PM := preload("res://assets/models/props/prop_materials.gd")
const Common := preload("res://assets/models/props/prop_hd_common.gd")

const SEGS: int = 8
const NEST_BASE := Vector3(0.95, 2.78, 0.05)  ## bottom centre of the nest; its centre is 0.25 m above
const NEST_CENTER_Y: float = 3.03
const TRUNK_PATH: Array = [Vector3(0.0, -0.05, 0.0), Vector3(0.04, 1.0, 0.0), Vector3(0.12, 2.0, 0.02), Vector3(0.25, 3.0, 0.03), Vector3(0.33, 3.6, 0.03)]
const TRUNK_SCALES: Array = [1.0, 0.85, 0.7, 0.55, 0.3]
const BRANCH_PATH: Array = [Vector3(0.2, 2.9, 0.03), Vector3(0.6, 3.25, 0.05), Vector3(0.95, 3.36, 0.05)]
const BRANCH_SCALES: Array = [0.5, 0.38, 0.26]
const TRUNK_RADIUS: float = 0.12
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
		m.lathe(prof, SEGS, NEST_BASE, Vector3.UP)
		k += 1
	# dark entrance: an inverted cone cap under the last layer
	Common.paint(m, Color(0.12, 0.09, 0.07), 1.0, PM.F_WOOD, PM.GRAIN_Y)
	m.lathe([Vector3(0.05, 0.0, 0.0), Vector3(0.03, 0.09, 0.0)], SEGS, NEST_BASE, Vector3.UP)
	# stub that hangs the nest from a branch
	Common.paint(m, Color(0.4, 0.33, 0.25), 0.95, PM.F_WOOD, PM.GRAIN_Y)
	m.lathe([Vector3(0.38, 0.05, 0.0), Vector3(0.5, 0.03, 0.0)], 5, NEST_BASE, Vector3.UP)
	# dead snag and the branch that carries the nest
	Common.paint(m, Color(0.36, 0.3, 0.24), 0.95, PM.F_WOOD, PM.GRAIN_Y)
	m.sweep(TRUNK_PATH, HDMesh.circle_section(TRUNK_RADIUS, 5), Vector3.BACK, PackedFloat32Array(TRUNK_SCALES))
	m.sweep(BRANCH_PATH, HDMesh.circle_section(TRUNK_RADIUS, 4), Vector3.BACK, PackedFloat32Array(BRANCH_SCALES))
	return Common.finish(m, t0, AO_RAYS, AO_RADIUS, 0.9, 0.6)
