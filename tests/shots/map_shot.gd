extends Node
## Windowed screenshots of the REAL built world of a map (terrain, water, props, flora). Needs a window.
## Lives in a scene (not a -s script) so the autoloads exist when MapRoot and the env scripts compile.
## Usage (from the project root):
##   tools/godot.sh --path . --windowed --resolution 1280x720 res://tests/shots/map_shot.tscn -- \
##       --map=pantanal --out=C:/abs/dir/corixo [--frames=45]
## Saves <out>_<n>.png, one per viewpoint of VIEWS. Not part of the game.
##
## Predators (pantanal F3/F4): the world above has no HazardManager and no predator, so a shot of it never shows
## the caiman or the anaconda. With --predator=<kind> (caiman | anaconda) the shot also builds the REAL predators
## of that species through HazardManager.setup (anaconda on its HazardSpots, caiman on PredatorSpawns), over a
## minimal stub world, and appends two views per predator (a close one and a wide one) AFTER the views of VIEWS,
## so the numbering of the shots without the argument does not change:
##   tools/godot.sh --path . --windowed --resolution 1280x720 res://tests/shots/map_shot.tscn -- \
##       --map=pantanal --out=C:/abs/dir/sucuri --predator=anaconda [--predator-state=rest|stalk|lunge]
## --predator-state=rest (default) leaves them resting; stalk parks a stub hunter 3 m from each predator that
## stalks it; lunge parks it 1.2 m away and freezes the predator 0.3 s into the wind-up of the strike.
##
## Wildlife (pantanal F5): --critter=<species> (capybara | jabiru | marsh_deer) builds the REAL protected animals of that
## species through WildlifeManager.setup (the same birth rules as a hunt: dry, near the water for the water_edge species)
## and appends a close and a wide view per animal. --critter-state=idle (default) shows it standing, walk catches it
## mid-stride, flee parks a stub hunter 6 m away and catches it running (the jabiru takes off):
##   tools/godot.sh --path . --windowed --resolution 1280x720 res://tests/shots/map_shot.tscn -- \
##       --map=pantanal --out=C:/abs/dir/capivara --critter=capybara [--critter-state=idle|walk|flee]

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

const PREDATOR_COUNT: int = 4              # the budget of the network (NetCodec.MAX_PREDATORS_PER_HUNT)
const PREDATOR_STEP_S: float = 1.0 / 60.0
const PREDATOR_STATE_LIMIT_S: float = 20.0
const PREDATOR_CLOSE_M: float = 3.5        # the close view stands this far out on the bank side
const PREDATOR_WIDE_M: float = 10.0
const PREDATOR_STALK_HUNTER_M: float = 3.0
const PREDATOR_LUNGE_HUNTER_M: float = 1.2
const PREDATOR_LUNGE_FREEZE_S: float = 0.3
const HUNTER_PROXY_HEIGHT_M: float = 1.8
const CRITTER_COUNT: int = 2
const CRITTER_STEP_S: float = 1.0 / 30.0
const CRITTER_WALK_LIMIT_S: float = 60.0
const CRITTER_WALK_EXTRA_S: float = 2.5
const CRITTER_FLEE_S: float = 1.2
const CRITTER_FLEE_HUNTER_M: float = 6.0
const CRITTER_CLOSE_M: float = 4.0
const CRITTER_WIDE_M: float = 11.0

var _map: MapRoot = null
var _predator_kind: StringName = &""
var _predator_state: StringName = &"rest"
var _predators: Array[Predator] = []
var _extra_views: Array = []
var _critter_species: StringName = &""
var _critter_state: StringName = &"idle"


## Minimal world for the predators: they only ever ask for the terrain height and the hunter list.
class ShotWorld extends HuntWorld:
	var map: MapRoot = null
	var hunter: PlayerBase = null

	func get_height(x: float, z: float) -> float:
		return map.heightmap.get_height(x, z) if map != null and map.heightmap != null else 0.0

	func get_player() -> PlayerBase:
		return hunter


## Stand-in for the hunter (invisible to the game, a capsule for scale in the picture).
class ShotHunter extends PlayerBase:
	func _init() -> void:
		collision_layer = 0
		collision_mask = 0


func _ready() -> void:
	var args: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			var pair: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
			args[pair[0]] = pair[1] if pair.size() > 1 else "1"
	var map_id: StringName = StringName(String(args.get("map", "")))
	var out: String = String(args.get("out", ""))
	var frames: int = maxi(int(String(args.get("frames", str(DEFAULT_FRAMES)))), 1)
	_predator_kind = StringName(String(args.get("predator", "")))
	_predator_state = StringName(String(args.get("predator-state", "rest")))
	_critter_species = StringName(String(args.get("critter", "")))
	_critter_state = StringName(String(args.get("critter-state", "idle")))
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

	if _predator_kind != &"":
		await _build_predators()
	if _critter_species != &"":
		await _build_critters()

	var cam: Camera3D = Camera3D.new()
	cam.fov = 70.0
	cam.far = 400.0
	add_child(cam)
	cam.make_current()

	var views: Array = VIEWS.duplicate()
	views.append_array(_extra_views)
	var shot: int = 0
	for view: Array in views:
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


## Builds the real predators of `_predator_kind` with the HazardManager (the same placement as a hunt, so the points
## and the water binding are the real ones), puts them in the wanted state and queues two views per predator.
func _build_predators() -> void:
	var world: ShotWorld = ShotWorld.new()
	world.map = _map
	add_child(world)
	var hunter: ShotHunter = ShotHunter.new()
	world.add_child(hunter)
	world.hunter = hunter
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	var hazards: Dictionary = {String(_predator_kind): PREDATOR_COUNT, "stingray": false, "wasps": false}
	var mgr: HazardManager = HazardManager.new()
	world.add_child(mgr)
	mgr.setup(world, _map, hunter, {"hazards": hazards}, 1, true)
	mgr.set_physics_process(false)
	await get_tree().process_frame
	_predators = mgr.get_predators().duplicate()
	print("map_shot: %d predador(es) de %s" % [_predators.size(), _predator_kind])
	for p: Predator in _predators:
		var at: Vector2 = p.get_xz()
		print("map_shot: %s em (%.1f, %.1f)" % [_predator_kind, at.x, at.y])
		var outward: Vector2 = at - p._axis_point_near(at)   # towards the bank, away from the water
		outward = outward.normalized() if outward.length_squared() > 0.0001 else Vector2.RIGHT
		if _predator_state == &"stalk" or _predator_state == &"lunge":
			var gap: float = PREDATOR_STALK_HUNTER_M if _predator_state == &"stalk" else PREDATOR_LUNGE_HUNTER_M
			_park_hunter(hunter, p, at + outward.rotated(0.9) * gap)
			_drive(p, hunter)
		var ground: float = p.global_position.y
		var target: Vector3 = Vector3(at.x, ground + 0.3, at.y)
		var close: Vector2 = at + outward * PREDATOR_CLOSE_M
		var wide: Vector2 = at + outward * PREDATOR_WIDE_M
		_extra_views.append(["%s de perto (%.0f, %.0f)" % [_predator_kind, at.x, at.y],
			Vector3(close.x, _map.heightmap.get_height(close.x, close.y) + 1.6, close.y), target])
		_extra_views.append(["%s de longe (%.0f, %.0f)" % [_predator_kind, at.x, at.y],
			Vector3(wide.x, _map.heightmap.get_height(wide.x, wide.y) + 4.0, wide.y), target])


## Builds the real animals of `_critter_species` with the WildlifeManager (the placement of a hunt), puts them in the
## wanted state and queues a close and a wide view per animal.
func _build_critters() -> void:
	var world: ShotWorld = ShotWorld.new()
	world.map = _map
	add_child(world)
	var hunter: ShotHunter = ShotHunter.new()
	world.add_child(hunter)
	world.hunter = hunter
	hunter.global_position = Vector3(-120.0, 0.0, -120.0)
	var mgr: WildlifeManager = WildlifeManager.new()
	world.add_child(mgr)
	mgr.setup(world, _map, hunter, {"wildlife": {String(_critter_species): CRITTER_COUNT}}, 1)
	await get_tree().process_frame
	var list: Array[Critter] = mgr.get_critters().duplicate()
	print("map_shot: %d bicho(s) de %s" % [list.size(), _critter_species])
	for c: Critter in list:
		c.set_process(false)
		var at: Vector2 = c.get_xz()
		if _critter_state == &"walk":
			var waited: float = 0.0
			while c.get_state() != Critter.STATE_WALK and waited < CRITTER_WALK_LIMIT_S:
				c.tick(CRITTER_STEP_S)
				waited += CRITTER_STEP_S
			var extra: float = 0.0
			while extra < CRITTER_WALK_EXTRA_S:
				c.tick(CRITTER_STEP_S)
				extra += CRITTER_STEP_S
		elif _critter_state == &"flee":
			var side: Vector2 = Vector2.RIGHT.rotated(0.7) * CRITTER_FLEE_HUNTER_M
			_park_hunter(hunter, null, at + side)
			var run: float = 0.0
			while run < CRITTER_FLEE_S:
				c.tick(CRITTER_STEP_S)
				run += CRITTER_STEP_S
		at = c.get_xz()
		print("map_shot: %s em (%.1f, %.1f), estado %s" % [_critter_species, at.x, at.y, c.get_state()])
		var facing: Vector2 = Steering.dir_from_yaw(c.get_yaw())
		var side_dir: Vector2 = facing.rotated(PI * 0.5)   # looks at the animal's flank
		var target: Vector3 = Vector3(at.x, c.global_position.y + 0.7, at.y)
		var close: Vector2 = at + side_dir * CRITTER_CLOSE_M
		var wide: Vector2 = at + side_dir * CRITTER_WIDE_M
		_extra_views.append(["%s de perto (%.0f, %.0f) %s" % [_critter_species, at.x, at.y, c.get_state()],
			Vector3(close.x, _map.heightmap.get_height(close.x, close.y) + 1.4, close.y), target])
		_extra_views.append(["%s de longe (%.0f, %.0f) %s" % [_critter_species, at.x, at.y, c.get_state()],
			Vector3(wide.x, _map.heightmap.get_height(wide.x, wide.y) + 3.5, wide.y), target])


func _park_hunter(hunter: ShotHunter, _p: Predator, xz: Vector2) -> void:
	hunter.global_position = Vector3(xz.x, _map.heightmap.get_height(xz.x, xz.y), xz.y)
	if hunter.get_node_or_null(^"Proxy") == null:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = "Proxy"
		var capsule: CapsuleMesh = CapsuleMesh.new()
		capsule.height = HUNTER_PROXY_HEIGHT_M
		capsule.radius = 0.3
		mesh.mesh = capsule
		mesh.position = Vector3(0.0, HUNTER_PROXY_HEIGHT_M * 0.5, 0.0)
		hunter.add_child(mesh)


## Ticks the predator by hand until it reaches the wanted state, then stops it there (stalk) or a moment into the
## wind-up (lunge). The hunter stays where it was parked.
func _drive(p: Predator, hunter: ShotHunter) -> void:
	p.set_process(false)
	var want: StringName = Ids.PS_STALK if _predator_state == &"stalk" else Ids.PS_LUNGE
	var elapsed: float = 0.0
	while p.get_state() != want and elapsed < PREDATOR_STATE_LIMIT_S:
		p.tick(PREDATOR_STEP_S)
		elapsed += PREDATOR_STEP_S
	if p.get_state() != want:
		printerr("map_shot: o predador nao chegou a %s (ficou em %s)" % [want, p.get_state()])
		return
	if want == Ids.PS_LUNGE:
		var held: float = 0.0
		while held < PREDATOR_LUNGE_FREEZE_S:
			p.tick(PREDATOR_STEP_S)
			held += PREDATOR_STEP_S
	print("map_shot: predador em %s" % p.get_state())


func _on_timeout() -> void:
	printerr("map_shot: estourou o tempo")
	get_tree().quit(3)
