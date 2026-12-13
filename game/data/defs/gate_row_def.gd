class_name GateRowDef
extends Resource
## A pair of gates side by side across the lane (two lanes in the greybox, decision D6).

## Distance from the start of the segment, metres.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var at_m: float = 0.0
@export var left: GateDef
@export var right: GateDef
## A trap pair: the bigger number is the wrong pick (proof P2). For design review and metrics.
@export var is_trap: bool = false
