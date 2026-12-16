class_name WaveDef
extends Resource
## One siege wave (docs/siege-design.md): its parts spawn in their lanes, each after its own
## `delay_s` from the wave start. The wave ends when every enemy in it is dead.

@export var parts: Array[EncounterDef] = []


func total_count() -> int:
	var n: int = 0
	for p in parts:
		n += p.total_count()
	return n
