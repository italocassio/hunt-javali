class_name HazardZone
extends Marker3D
## A hazard area of the map (docs/plano_pantanal.md section 3): mud for now, under MudZones in the map scene
## (docs/arquitetura.md section 8.5). Pure data, with the same capsule geometry as WaterBody: `points` empty
## means the circle of radius_m around the marker, `points` not empty means "distance to the polyline <=
## radius_m". The HazardManager (F2) reads these markers and applies the effect; there is no logic here.

## Axis polyline in local XZ metres. Empty = circle.
@export var points: PackedVector2Array = PackedVector2Array()
@export var radius_m: float = 8.0
## Ids.H_MUD for now.
@export var kind: StringName = &"mud"
