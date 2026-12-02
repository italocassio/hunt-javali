class_name CritterVisualBase
extends Node3D
## Visual-only protected critter of the Pantanal (docs/plano_pantanal.md F5): capybara, jabiru, marsh_deer.
## Origin on the ground between the feet, forward -Z. Scale 1 = the animal of HIT_ZONES (no weight scaling:
## every individual of a species is the same size).
## Gameplay owns the root transform (position + yaw) and builds the HitZones from HIT_ZONES.
## These animals never fight: there is no death, no carcass and no attack. Being shot costs the hunter a
## fine and startles the animal, which flees and leaves the map.

## species -> zone -> [center, size] in metres. Only head and body: a critter has no vital/rear split,
## and a head shot is worth no more than a body shot — the fine is the same either way, so a roomy box is
## never an exploit. The boxes are FIXED on the root while the asset animates inside them, so each one is
## sized to the UNION of the species' poses (neutral, grazing/stooping and the startle peak), measured as
## the AABB of the visual's meshes in 1.0.0. Without that, a grazing animal dropped its head out of the
## head box and a shot at an animal in plain sight hit nothing.
## Thin extremities stay outside on purpose, as they do for a boar: legs, ear tips and the deer's antlers.
const HIT_ZONES: Dictionary = {
	&"capybara": {   # 0.60 m tall neutral; grazing drops the head to y 0.34 and 0.33 m forward
		&"head": [Vector3(0.0, 0.40, -0.53), Vector3(0.26, 0.36, 0.37)],
		&"body": [Vector3(0.0, 0.33, 0.06), Vector3(0.36, 0.50, 0.80)],
	},
	&"jabiru": {   # the bill is most of the silhouette: it swings from y 1.27 neutral down to y 0.93 stooping
		&"head": [Vector3(0.0, 1.12, -0.23), Vector3(0.20, 0.44, 0.66)],
		&"body": [Vector3(0.0, 0.84, 0.08), Vector3(0.30, 0.40, 0.70)],
	},
	&"marsh_deer": {   # head centre travels from y 1.31 neutral to y 1.01 grazing; the antlers are outside
		&"head": [Vector3(0.0, 1.12, -0.76), Vector3(0.30, 0.74, 0.49)],
		&"body": [Vector3(0.0, 0.94, 0.03), Vector3(0.42, 0.56, 1.32)],
	},
}


static func hit_zones(species: StringName) -> Dictionary:
	return HIT_ZONES.get(species, {})


func setup(_species: StringName) -> void:
	pass


## Metres per second of the root: 0 = standing (grazing, preening), walking below the species' run speed,
## fleeing above it. The asset reads the number; there is no state machine on this side.
func set_locomotion(_speed_mps: float) -> void:
	pass


## The animal noticed the hunter (or was shot): head up, one startled beat, then it runs.
func play_startle() -> void:
	pass


func play_hit(_zone: StringName) -> void:
	pass


static func create_fallback(species: StringName) -> CritterVisualBase:
	var v: CritterVisualBase = CritterVisualBase.new()
	v.name = "CritterVisualFallback"
	var zones: Dictionary = hit_zones(species)
	if zones.is_empty():
		zones = HIT_ZONES[&"capybara"]
	for zone: StringName in zones:
		var part: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = zones[zone][1]
		part.mesh = box
		part.position = zones[zone][0]
		v.add_child(part)
	return v
