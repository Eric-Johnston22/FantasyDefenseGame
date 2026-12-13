class_name SegmentDef
extends Resource
## One stretch of road: gate rows and encounters, in order of distance.

@export var id: StringName = &""
@export_range(10.0, 3000.0, 10.0, "suffix:m") var length_m: float = 400.0
## Threat preview banner shown on entry, e.g. "Skeletons ahead, a troll".
@export var preview_text: String = ""
@export var gate_rows: Array[GateRowDef] = []
@export var encounters: Array[EncounterDef] = []
