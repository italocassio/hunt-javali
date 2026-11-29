class_name PredatorVisualBase
extends Node3D
## Visual-only predator of the hazards front (docs/plano_pantanal.md): caiman, anaconda.
## Origin on the ground (the water line for a swimming animal), forward -Z. Scale 1 = the animal of HIT_ZONES.
## Gameplay owns the root transform (position + yaw) and builds the HitZones from HIT_ZONES.

## kind -> zone -> [center, size] in metres. Only head and body: a predator has no vital/rear split.
const HIT_ZONES: Dictionary = {
	&"caiman": {
		&"head": [Vector3(0.0, 0.18, -0.95), Vector3(0.30, 0.22, 0.60)],
		&"body": [Vector3(0.0, 0.20, 0.15), Vector3(0.45, 0.30, 1.60)],
	},
	&"anaconda": {
		&"head": [Vector3(0.0, 0.35, -0.55), Vector3(0.22, 0.20, 0.35)],
		&"body": [Vector3(0.0, 0.25, 0.10), Vector3(0.90, 0.40, 0.90)],
	},
}


static func hit_zones(kind: StringName) -> Dictionary:
	return HIT_ZONES.get(kind, {})


func setup(_kind: StringName) -> void:
	pass


func set_state(_state: StringName) -> void:      ## Ids.PS_*
	pass


## 0 = fully out of the water, 1 = under it. The caiman stalks at ~0.85 (only eyes and back show).
func set_submersion(_frac: float) -> void:
	pass


func play_attack() -> void:
	pass


func play_hit(_zone: StringName) -> void:
	pass


func play_death() -> void:
	pass


static func create_fallback(kind: StringName) -> PredatorVisualBase:
	var v: PredatorVisualBase = PredatorVisualBase.new()
	v.name = "PredatorVisualFallback"
	var zones: Dictionary = hit_zones(kind)
	if zones.is_empty():
		zones = HIT_ZONES[&"caiman"]
	for zone: StringName in zones:
		var part: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = zones[zone][1]
		part.mesh = box
		part.position = zones[zone][0]
		v.add_child(part)
	return v
