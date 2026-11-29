extends Node3D
## Preview of the Pantanal art (F1): the three new flora ids, the footbridge and the wasp nest under the
## pantanal_env. Prints triangle counts and build times. Screenshot:
##   tools/godot.sh --path . --windowed --resolution 1280x720 -s res://tools/screenshot.gd -- \
##       --scene=res://assets/preview/preview_pantanal.tscn --out=C:/abs/path/shot.png


func _tris(mesh: Mesh) -> int:
	var n: int = 0
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _mat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _box(pos: Vector3, size: Vector3, c: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.position = pos
	add_child(mi)


func _ready() -> void:
	add_child((load("res://assets/env/pantanal_env.tscn") as PackedScene).instantiate())
	var lib: Script = load("res://assets/models/flora/flora_library.gd")
	var t0: int = Time.get_ticks_usec()
	var total_tris: int = 0
	for id: String in lib.call(&"ids"):
		var ti: int = Time.get_ticks_usec()
		var m: Mesh = lib.call(&"build_mesh", StringName(id))
		total_tris += _tris(m)
		print("FLORA %s tris=%d ms=%.1f aabb=%s" % [id, _tris(m), float(Time.get_ticks_usec() - ti) / 1000.0, m.get_aabb().size])
	print("FLORA all ids build_ms=%.1f" % (float(Time.get_ticks_usec() - t0) / 1000.0))
	# ground banks and the dug channel (water surface at y = -0.3)
	var grass: Color = Color(0.28, 0.42, 0.16)
	_box(Vector3(-16, -0.5, 0), Vector3(20, 1.0, 40), grass)
	_box(Vector3(16, -0.5, 0), Vector3(20, 1.0, 40), grass)
	_box(Vector3(0, -1.9, 0), Vector3(12, 0.2, 40), Color(0.25, 0.2, 0.12))
	var water: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(12, 40)
	water.mesh = pm
	water.material_override = load("res://assets/materials/water.tres")
	water.position = Vector3(0, -0.3, 0)
	add_child(water)
	# flora
	var wind_t0: int = Time.get_ticks_usec()
	var place: Callable = func(id: StringName, pos: Vector3, scl: float = 1.0, yaw: float = 0.0) -> void:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = lib.call(&"build_mesh", id)
		mi.position = pos
		mi.scale = Vector3.ONE * scl
		mi.rotation.y = yaw
		add_child(mi)
	for p: Vector3 in [Vector3(-14, 0, -6), Vector3(-9, 0, 5), Vector3(-17, 0, 9), Vector3(13, 0, -5), Vector3(10, 0, 7)]:
		place.call(&"caranda", p, 1.0, p.x)
	for i in 14:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		place.call(&"reed_clump", Vector3(side * (5.2 + 0.4 * float(i % 3)), 0.0, -9.0 + float(i) * 1.4), 1.0, float(i))
	for p: Vector3 in [Vector3(-1.5, -0.3, -5), Vector3(1.8, -0.3, -2.4), Vector3(-1.0, -0.3, 4.0), Vector3(1.5, -0.3, 8)]:
		place.call(&"water_hyacinth", p, 1.0, p.z)
	for i in 30:
		place.call(&"grass_tuft", Vector3(-6.0 - float(i % 6) * 2.4, 0.0, -10.0 + float(i / 6) * 4.2), 1.8)
		place.call(&"grass_tuft", Vector3(6.0 + float(i % 6) * 2.4, 0.0, -10.0 + float(i / 6) * 4.2), 1.8)
	print("FLORA place_ms=%.1f" % (float(Time.get_ticks_usec() - wind_t0) / 1000.0))
	# props
	var pt0: int = Time.get_ticks_usec()
	var bridge: Node3D = (load("res://assets/models/props/footbridge.tscn") as PackedScene).instantiate()
	add_child(bridge)
	var nest: Node3D = (load("res://assets/models/props/wasp_nest.tscn") as PackedScene).instantiate()
	add_child(nest)
	nest.position = Vector3(-6.5, 1.0, 3.5)
	print("PROPS build_ms=%.1f" % (float(Time.get_ticks_usec() - pt0) / 1000.0))
	for n: Node3D in [bridge, nest]:
		var mi: MeshInstance3D = n.get_child(0) as MeshInstance3D
		print("PROP %s tris=%d aabb=%s pos=%s" % [n.name, _tris(mi.mesh), mi.get_aabb().size, mi.get_aabb().position])
	# a branch for the nest and a bright marker so the nest reads in the shot
	_box(Vector3(-6.5, 1.55, 3.5), Vector3(0.12, 0.12, 2.5), Color(0.3, 0.22, 0.14))
	# camera
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--close"):
		cam.position = Vector3(-3.5, 1.6, 6.5)
		cam.look_at(Vector3(0.5, 0.0, -1.0))
	elif args.has("--nest"):
		cam.position = Vector3(-5.2, 1.1, 4.3)
		cam.look_at(Vector3(-6.5, 1.25, 3.5))
	else:
		cam.position = Vector3(-4.0, 2.6, 13.0)
		cam.look_at(Vector3(0.0, 1.6, 0.0))
	cam.fov = 62.0
	cam.far = 300.0
