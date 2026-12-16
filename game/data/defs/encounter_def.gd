class_name EncounterDef
extends Resource
## A horde wave placed on the road.

enum Formation { BLOB, LINE, COLUMN }

## Distance from the start of the segment, metres.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var at_m: float = 0.0
@export var groups: Array[SpawnGroupDef] = []
@export var formation: Formation = Formation.BLOB
## Lane: -1 = left, 0 = middle, 1 = right. Siege waves use it; the runner's defense layout (D11)
## ignored it (its waves always came down the middle).
@export_range(-1.0, 1.0, 0.05) var lane_x: float = 0.0
## Siege: seconds after its wave starts before this part spawns.
@export_range(0.0, 120.0, 0.5, "suffix:s") var delay_s: float = 0.0


func total_count() -> int:
	var n: int = 0
	for g in groups:
		n += g.count
	return n
