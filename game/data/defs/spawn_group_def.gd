class_name SpawnGroupDef
extends Resource
## Some number of one enemy type inside an encounter.

@export var enemy: EnemyDef
@export_range(1, 999) var count: int = 1
