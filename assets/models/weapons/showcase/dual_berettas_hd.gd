extends RefCounted
## Original decorative game prop; grip-centred, Y up, forward -Z.

const HDMesh = preload("res://assets/models/weapons/showcase/hd_mesh.gd")
const SHADER: Shader = preload("res://assets/models/weapons/showcase/dual_berettas_hd.gdshader")
const GOLD := Color(0.80, 0.66, 0.36)
const GOLD_LIGHT := Color(0.95, 0.82, 0.56)
const GOLD_DARK := Color(0.42, 0.31, 0.17)
const GRAPHITE := Color(0.105, 0.115, 0.13)
const BLACK := Color(0.045, 0.050, 0.058)
const PANEL := Color(0.075, 0.083, 0.092)
const SIDE_FRAME := Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO)

static var _mesh: ArrayMesh
static var _material: ShaderMaterial


static func get_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _build()
	return _mesh


static func get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


static func _paint(k: HDMesh, color: Color, metal: float = 0.0, rough: float = 0.45) -> void:
	k.paint(color, metal, rough)


static func _build() -> ArrayMesh:
	var k: HDMesh = HDMesh.new()
	k.surface(0)
	# Faceted upper silhouette: a tapered nose, raised rear and a stepped lower edge.
	_paint(k, GRAPHITE, 0.0, 0.43)
	k.extrude(PackedVector2Array([
		Vector2(-0.045, 0.046), Vector2(-0.045, 0.070), Vector2(-0.038, 0.076),
		Vector2(0.145, 0.076), Vector2(0.168, 0.072), Vector2(0.175, 0.066),
		Vector2(0.175, 0.052), Vector2(0.160, 0.046), Vector2(0.127, 0.046),
		Vector2(0.120, 0.040), Vector2(0.071, 0.040), Vector2(0.065, 0.045)]),
		SIDE_FRAME, -0.016, 0.016, 0.0028)
	# Grip profile has shaped shoulders, a swept lower edge and an inset side panel.
	_paint(k, BLACK, 0.0, 0.48)
	k.extrude(PackedVector2Array([
		Vector2(-0.040, 0.049), Vector2(0.030, 0.049), Vector2(0.037, 0.024),
		Vector2(0.026, 0.012), Vector2(0.021, -0.046), Vector2(0.012, -0.060),
		Vector2(-0.030, -0.060), Vector2(-0.039, -0.050), Vector2(-0.044, 0.006)]),
		SIDE_FRAME, -0.0148, 0.0148, 0.002)
	# Decorative open arch and a pendant volume beneath the front form one profile.
	_paint(k, GRAPHITE, 0.0, 0.48)
	var arch: Array = HDMesh.smooth_path([
		Vector3(0, 0.036, -0.024), Vector3(0, 0.017, -0.033),
		Vector3(0, 0.009, -0.046), Vector3(0, 0.009, -0.077),
		Vector3(0, 0.020, -0.094), Vector3(0, 0.039, -0.100)], 2)
	k.sweep(arch, HDMesh.rect_section(0.011, 0.0048, 0.0017), Vector3.RIGHT)
	_paint(k, GOLD_DARK, 1.0, 0.32)
	var accent := HDMesh.smooth_path([Vector3(0, 0.047, -0.045), Vector3(0, 0.036, -0.042),
		Vector3(0, 0.026, -0.046), Vector3(0, 0.019, -0.056)], 4)
	k.sweep(accent, HDMesh.rect_section(0.007, 0.004, 0.0014), Vector3.RIGHT)
	_paint(k, BLACK, 0.0, 0.46)
	k.extrude(PackedVector2Array([
		Vector2(0.108, 0.045), Vector2(0.160, 0.045), Vector2(0.166, 0.038),
		Vector2(0.157, 0.029), Vector2(0.123, 0.028), Vector2(0.110, 0.034)]),
		SIDE_FRAME, -0.0125, 0.0125, 0.0017)
	_paint(k, GOLD, 1.0, 0.29)
	k.cbox(Vector3(0, -0.0575, 0.010), Vector3(0.030, 0.005, 0.052), 0.0013)
	k.cbox(Vector3(0, 0.0768, -0.067), Vector3(0.025, 0.0044, 0.197), 0.0014)
	k.cbox(Vector3(0, 0.057, -0.172), Vector3(0.030, 0.025, 0.006), 0.002)
	# Front ornament is a graphic disc, aligned with the effect anchor.
	_paint(k, BLACK, 0.0, 0.5)
	k.lathe([Vector3(0.0, 0.0, 0), Vector3(0.0, 0.007, 0), Vector3(0.001, 0.007, 0)], 24, Vector3(0, 0.060, -0.175), Vector3.FORWARD)
	for side: float in [-1.0, 1.0]:
		# Champagne fascia and dark inset, with two continuous highlight edges.
		_paint(k, GOLD, 1.0, 0.32)
		k.cbox(Vector3(side * 0.0164, 0.061, -0.067), Vector3(0.001, 0.020, 0.191), 0.00045)
		_paint(k, GOLD_LIGHT, 1.0, 0.25)
		k.cbox(Vector3(side * 0.01705, 0.073, -0.067), Vector3(0.00045, 0.0013, 0.185), 0.0002)
		k.cbox(Vector3(side * 0.01705, 0.049, -0.067), Vector3(0.00045, 0.0013, 0.185), 0.0002)
		_paint(k, PANEL, 0.0, 0.63)
		k.cbox(Vector3(side * 0.01515, -0.014, 0.011), Vector3(0.0012, 0.071, 0.045), 0.0009)
		# Fine staggered art-deco cuts: chamfered bars instead of floating dots.
		_paint(k, GOLD_DARK, 1.0, 0.48)
		for row in 5:
			for col in 21:
				var z: float = -0.157 + float(col) * 0.0080 + float(row % 2) * 0.002
				var y: float = 0.0545 + float(row) * 0.0032
				var xf := k.xf
				var slope := -0.42 if row < 2 else (0.42 if row > 2 else 0.0)
				k.xf = Transform3D(Basis(Vector3.RIGHT, slope), Vector3(side * 0.01705, y, z))
				k.cbox(Vector3.ZERO, Vector3(0.0005, 0.0008, 0.0051), 0.00019)
				k.xf = xf
		# Grip facets are small raised strokes, seated in the dark inset.
		_paint(k, GRAPHITE, 0.0, 0.59)
		for row in 5:
			for col in 15:
				var y: float = -0.040 + float(row) * 0.012
				var z: float = -0.008 + float(col) * 0.0027 + float(row % 2) * 0.0007
				k.cbox(Vector3(side * 0.01595, y, z), Vector3(0.00055, 0.0082, 0.0015), 0.00024)
		# Own geometric crest and flanking lines, no lettering or external marks.
		_paint(k, BLACK, 0.0, 0.50)
		k.cbox(Vector3(side * 0.0160, 0.018, -0.014), Vector3(0.0011, 0.013, 0.018), 0.00045)
		_paint(k, GOLD_LIGHT, 1.0, 0.27)
		k.extrude(PackedVector2Array([Vector2(0.008, 0.018), Vector2(0.014, 0.023), Vector2(0.020, 0.018), Vector2(0.014, 0.013)]), SIDE_FRAME, side * 0.0166 - 0.0003, side * 0.0166 + 0.0003, 0.00015)
		# Beveled dark cuts and bright end caps give the back a distinctive rhythm.
		_paint(k, BLACK, 0.0, 0.42)
		for i in 6:
			k.cbox(Vector3(side * 0.0171, 0.061, 0.018 + float(i) * 0.002), Vector3(0.0007, 0.013, 0.0009), 0.00025)
		# Gilt corners wrap around the back, with dark enamel between the bevels.
		_paint(k, GOLD, 1.0, 0.28)
		k.cbox(Vector3(side * 0.0153, 0.061, 0.036), Vector3(0.0035, 0.024, 0.014), 0.0016)
		for j in 3:
			_paint(k, GRAPHITE, 0.0, 0.35)
			k.cbox(Vector3(side * 0.0170, 0.061, 0.032 + j * 0.0035), Vector3(0.0008, 0.015, 0.0014), 0.00035)
		_paint(k, GOLD_LIGHT, 1.0, 0.31)
		k.cbox(Vector3(side * 0.0132, 0.076, -0.064), Vector3(0.0024, 0.0024, 0.197), 0.001)
	# Recessed graphite top and distinct raised gold ridges: no coincident faces.
	_paint(k, BLACK, 0.0, 0.43)
	k.cbox(Vector3(0, 0.0792, -0.066), Vector3(0.010, 0.0016, 0.164), 0.00045)
	_paint(k, GOLD_LIGHT, 1.0, 0.30)
	for i in 18:
		k.cbox(Vector3(0, 0.0802, -0.144 + float(i) * 0.0087), Vector3(0.009, 0.0012, 0.0013), 0.00035)
	_paint(k, GOLD, 1.0, 0.32)
	k.cbox(Vector3(0, 0.060, 0.0457), Vector3(0.029, 0.028, 0.005), 0.002)
	_paint(k, BLACK, 0.0, 0.40)
	k.cbox(Vector3(0, 0.060, 0.0482), Vector3(0.020, 0.020, 0.0024), 0.0011)
	# Inlaid lozenge repeats the emblem on the side panels.
	_paint(k, GOLD_LIGHT, 1.0, 0.29)
	k.xf = Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 0.060, 0.0496))
	k.cbox(Vector3.ZERO, Vector3(0.010, 0.010, 0.0010), 0.0004)
	_paint(k, GRAPHITE, 0.0, 0.4)
	k.cbox(Vector3(0, 0, 0.0006), Vector3(0.006, 0.006, 0.0006), 0.0002)
	k.xf = Transform3D.IDENTITY
	_paint(k, GRAPHITE, 0.0, 0.38)
	k.cbox(Vector3(0, 0.0785, 0.030), Vector3(0.026, 0.0065, 0.014), 0.0021)
	for side: float in [-1.0, 1.0]:
		_paint(k, GOLD, 1.0, 0.30)
		k.cbox(Vector3(0.009 * side, 0.083, 0.031), Vector3(0.006, 0.007, 0.008), 0.0014)
		_paint(k, Color(0.95, 0.89, 0.70), 0.0, 0.24)
		k.sphere(Vector3(0.009 * side, 0.083, 0.035), Vector3(0.0015, 0.0015, 0.00065), 10, 6)
	_paint(k, GRAPHITE, 0.0, 0.36)
	k.cbox(Vector3(0, 0.081, -0.157), Vector3(0.006, 0.008, 0.010), 0.0014)
	var built: Dictionary = k.build()
	var mesh: ArrayMesh = ArrayMesh.new()
	HDMesh.commit(built, mesh, {0: get_material()})
	return mesh
