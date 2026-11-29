class_name HazardSpot
extends Marker3D
## A fixed hazard point of the map (docs/plano_pantanal.md section 3): the anaconda in the reeds, the wasp
## nest in the gallery forest. Under HazardSpots in the map scene (docs/arquitetura.md section 8.5). Pure
## data: the HazardManager (F2) reads the markers, spawns the visual at the right height and triggers the
## effect inside radius_m. No logic here.

## Ids.H_ANACONDA or Ids.H_WASPS (&"wasp_nest" for the nest prop of that hazard).
@export var kind: StringName = &""
## Trigger radius in metres (the data of data/hazards.json overrides it when the kind has its own).
@export var radius_m: float = 2.5
