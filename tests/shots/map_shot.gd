extends Node
## Windowed screenshots of the REAL built world of a map (terrain, water, props, flora). Needs a window.
## Lives in a scene (not a -s script) so the autoloads exist when MapRoot and the env scripts compile.
## Usage (from the project root):
##   tools/godot.sh --path . --windowed --resolution 1280x720 res://tests/shots/map_shot.tscn -- \
##       --map=pantanal --out=C:/abs/dir/corixo [--frames=45]
## Saves <out>_<n>.png, one per viewpoint of VIEWS. Not part of the game.

const HARD_TIMEOUT_S: float = 240.0
const DEFAULT_FRAMES: int = 45

## label, eye, look-at target (world metres, Y up). Tuned for pantanal; harmless elsewhere.
const VIEWS: Array = [
	["pinguela sobre o corixo", Vector3(-40.0, 6.0, -16.0), Vector3(-22.0, 1.0, 1.0)],
	["corixo de cima", Vector3(8.0, 24.0, -26.0), Vector3(18.0, 0.0, 16.0)],
	["roca de la, do outro lado da agua", Vector3(-26.0, 5.0, 38.0), Vector3(-20.0, 1.0, 68.0)],
	["baia grande", Vector3(-60.0, 10.0, 12.0), Vector3(-80.0, 0.0, 40.0)],
	# 1.0: the bog has to read as mud from the ground, not only on the minimap (the owner reported it invisible)
	["atoleiro da vazante", Vector3(-62.0, 3.2, 38.0), Vector3(-36.0, 0.5, 21.0)],
	["atoleiro do corixo, de perto", Vector3(-6.0, 3.0, -4.0), Vector3(14.0, 0.5, 6.0)],
	["retiro", Vector3(-68.0, 9.0, -70.0), Vector3(-92.0, 1.0, -94.0)],
	["acude de mato_grosso", Vector3(-70.0, 8.0, -37.0), Vector3(-70.0, 0.0, -55.0)],
]

var _map: MapRoot = null


func _ready() -> void:
	var args: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var pair: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
			args[pair[0]] = pair[1] if pair.size() > 1 else "1"
	var map_id: StringName = StringName(String(args.get("map", "")))
	var out: String = String(args.get("out", ""))
	var frames: int = maxi(int(String(args.get("frames", str(DEFAULT_FRAMES)))), 1)
	if out.is_empty() or map_id == &"":
		printerr("map_shot: --map e --out sao obrigatorios")
		get_tree().quit(2)
		return
	var scene_path: String = ScenePaths.map_scene(map_id)
	if not ResourceLoader.exists(scene_path):
		printerr("map_shot: cena de mapa nao encontrada: %s" % scene_path)
		get_tree().quit(2)
		return
	get_tree().create_timer(HARD_TIMEOUT_S).timeout.connect(_on_timeout)
	await _run(scene_path, map_id, out, frames)


func _run(scene_path: String, map_id: StringName, out: String, frames: int) -> void:
	var env_node: Node = AssetLoader.instantiate(ScenePaths.environment(map_id))
	if env_node == null:
		env_node = MapEnvironmentBase.create_fallback()
	add_child(env_node)
	if env_node is MapEnvironmentBase:
		(env_node as MapEnvironmentBase).apply_quality(Ids.Q_HIGH)

	_map = (load(scene_path) as PackedScene).instantiate() as MapRoot
	add_child(_map)
	print("map_shot: montando %s" % map_id)
	_map.build_heightmap()
	await get_tree().process_frame
	_map.build_terrain()
	await get_tree().process_frame
	_map.build_props_and_water()
	await get_tree().process_frame
	_map.build_flora(1.0)
	await get_tree().process_frame

	var cam: Camera3D = Camera3D.new()
	cam.fov = 70.0
	cam.far = 400.0
	add_child(cam)
	cam.make_current()

	var shot: int = 0
	for view: Array in VIEWS:
		shot += 1
		cam.global_position = view[1] as Vector3
		cam.look_at(view[2] as Vector3, Vector3.UP)
		for _i in frames:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = "%s_%d.png" % [out, shot]
		var err: Error = img.save_png(path)
		print("map_shot: %s -> %s (%s)" % [view[0], path, "ok" if err == OK else "erro %d" % err])
	get_tree().quit(0)


func _on_timeout() -> void:
	printerr("map_shot: estourou o tempo")
	get_tree().quit(3)
