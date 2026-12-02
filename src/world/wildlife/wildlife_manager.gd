class_name WildlifeManager
extends Node3D
## The protected wildlife of a biome (docs/plano_pantanal.md F5): the capybaras, jabirus and marsh deer a contract
## declares in its `wildlife` block. Builds one Critter per animal, draws where they are born, and forwards the fine of
## the shot one to the HuntController. Copies the shape of the HazardManager: one manager, one place that owns the list.
##
## It only acts when the contract declares animals (`wildlife` with a positive sum): a map and a contract without them
## (Mato Grosso) never see any of this, and the HuntController does not even build the manager (declared_total == 0).
##
## Runs on EVERY machine and is never on the wire (offline, host and client each build their own from the same seed):
## the fine is the local hunter's money and is judged on his machine. No protocol, no PROTOCOL_VERSION bump.
##
## RANDOMNESS: the manager owns its OWN RandomNumberGenerator, seeded by the HuntController with a salt that differs from
## the hazards' one. Sharing a stream with the hazards moved the stingray roll of contracts 3 to 5 once (F4, the
## anaconda): no draw of a hazard or of a boar may ever change because of the wildlife.
##
## Every number comes from data/wildlife.json (Data.get_wildlife()).

## A shot animal charged its fine (once per animal): the HuntController adds it to the result and tells the HUD.
signal fine_charged(species: StringName, fine_money: int)

var _world: HuntWorld = null
var _map: MapRoot = null
var _player: PlayerBase = null
var _active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ground: WildlifeGround = WildlifeGround.new()
var _critters: Array[Critter] = []        # animals still on the map (an animal that ran off is dropped)
var _next_id: int = 1
var _anchor: Vector2 = Vector2.ZERO       # the hunters' spawn point: nothing is born near it

# Data, cached at setup.
var _max_alive: int = 0
var _min_from_hunter: float = 0.0
var _min_between: float = 0.0
var _max_tries: int = 1
var _water_edge_margin: float = 0.0


## How many animals a contract declares (negative counts ignored). 0 = the contract has no wildlife: build nothing.
## The single gate of the HuntController, so Mato Grosso (no `wildlife` key) stays untouched.
static func declared_total(contract: Dictionary) -> int:
	var declared: Variant = contract.get("wildlife")
	if not (declared is Dictionary):
		return 0
	var total: int = 0
	for key: Variant in (declared as Dictionary).keys():
		total += maxi(int((declared as Dictionary)[key]), 0)
	return total


## `contract` is the contract dictionary of the hunt (data/maps.json); `rng_seed` seeds ONLY this manager's draws.
func setup(world: HuntWorld, map: MapRoot, player: PlayerBase, contract: Dictionary, rng_seed: int) -> void:
	_world = world
	_map = map
	_player = player
	_rng.seed = rng_seed
	var cfg: Dictionary = Data.get_wildlife()
	_active = declared_total(contract) > 0 and not cfg.is_empty() and map != null
	if not _active:
		return
	var spawn: Dictionary = cfg.get("spawn", {}) as Dictionary
	_max_alive = maxi(int(cfg.get("max_alive", 0)), 0)
	_min_from_hunter = float(spawn.get("min_distance_from_hunter_m", 0.0))
	_min_between = float(spawn.get("min_distance_between_m", 0.0))
	_max_tries = maxi(int(spawn.get("max_tries", 1)), 1)
	_water_edge_margin = float(spawn.get("water_edge_margin_m", 0.0))
	_ground.setup(map)
	_anchor = _spawn_anchor()
	_spawn_all(contract.get("wildlife") as Dictionary, cfg)
	GameEvents.hunt_ended.connect(_on_hunt_ended)


func is_active() -> bool:
	return _active


## Ids of the animals still on the map, in placement order (an animal that ran off is gone from the list).
func get_critter_ids() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for c: Critter in _critters:
		out.append(c.critter_id)
	return out


func get_critter(critter_id: int) -> Critter:
	for c: Critter in _critters:
		if c.critter_id == critter_id:
			return c
	return null


func get_critters() -> Array[Critter]:
	return _critters


func get_critter_position(critter_id: int) -> Vector3:
	var c: Critter = get_critter(critter_id)
	return c.global_position if c != null and c.is_inside_tree() else Vector3.INF


func get_critter_species(critter_id: int) -> StringName:
	var c: Critter = get_critter(critter_id)
	return c.species if c != null else &""


## Dry-land test the spawn uses (tests and map_shot check the real placement with it).
func get_ground() -> WildlifeGround:
	return _ground


# --- Placement -----------------------------------------------------------------------------------

## One animal per unit of the contract count, species in the order of data/wildlife.json, never above max_alive in
## total. An animal that finds no valid spot in max_tries draws is dropped in silence (one animal fewer).
func _spawn_all(declared: Dictionary, cfg: Dictionary) -> void:
	for entry: Variant in cfg.get("species", []) as Array:
		var def: Dictionary = entry as Dictionary
		var id: StringName = StringName(str(def.get("id", "")))
		var wanted: int = maxi(int(declared.get(String(id), 0)), 0)
		for i: int in wanted:
			if _critters.size() >= _max_alive:
				return
			var at: Vector2 = _pick_spawn(bool(def.get("water_edge", false)))
			if at.is_finite():
				_add_critter(id, at)


## A dry point out of the crops, far from the hunters' spawn and from the animals already placed, and (for a species
## that lives by the water) close to the edge of a water body. Vector2.INF when every try was refused.
func _pick_spawn(water_edge: bool) -> Vector2:
	var rect: Rect2 = _ground.get_rect()
	for t: int in _max_tries:
		var p: Vector2 = Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y))
		if not _ground.is_walkable(p):
			continue
		if p.distance_to(_anchor) < _min_from_hunter:
			continue
		if water_edge and _ground.distance_to_water(p.x, p.y) > _water_edge_margin:
			continue
		if _too_close_to_another(p):
			continue
		return p
	return Vector2.INF


func _too_close_to_another(p: Vector2) -> bool:
	for c: Critter in _critters:
		if c.get_home().distance_to(p) < _min_between:
			return true
	return false


## PlayerSpawn of the map, else wherever the local hunter stands.
func _spawn_anchor() -> Vector2:
	var spawn: Marker3D = _map.get_player_spawn()
	if spawn != null:
		var at: Vector3 = spawn.global_position if spawn.is_inside_tree() else spawn.position
		return Vector2(at.x, at.z)
	if _player != null and is_instance_valid(_player):
		return Vector2(_player.global_position.x, _player.global_position.z)
	return Vector2.ZERO


func _add_critter(species: StringName, home: Vector2) -> void:
	var c: Critter = Critter.new()
	c.setup(_next_id, species, _world, _ground, home, _rng.randi())
	_next_id += 1
	add_child(c)
	c.shot.connect(_on_critter_shot)
	c.departed.connect(_on_critter_departed)
	_critters.append(c)


func _on_critter_shot(c: Critter) -> void:
	fine_charged.emit(c.species, c.get_fine_money())


func _on_critter_departed(c: Critter) -> void:
	_critters.erase(c)


## The hunt is over: the animals stand still (the result screen takes over).
func _on_hunt_ended(_result: HuntResult) -> void:
	for c: Critter in _critters:
		c.set_process(false)
