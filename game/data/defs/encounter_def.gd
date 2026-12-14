class_name EncounterDef
extends Resource
## A horde wave placed on the road.

enum Formation { BLOB, LINE, COLUMN }

## Distance from the start of the segment, metres.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var at_m: float = 0.0
@export var groups: Array[SpawnGroupDef] = []
@export var formation: Formation = Formation.BLOB
## Centre across the lane, -1 = left edge, 0 = middle, 1 = right edge. Unused in the defense
## layout (D11): waves always come down the middle lane.
@export_range(-1.0, 1.0, 0.05) var lane_x: float = 0.0


func total_count() -> int:
	var n: int = 0
	for g in groups:
		n += g.count
	return n
