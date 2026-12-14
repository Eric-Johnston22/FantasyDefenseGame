class_name GateDef
extends Resource
## One side of a gate row. Shown as a big label the player reads at speed.

enum Op { ADD, SUBTRACT, MULTIPLY, PROMOTE, RUNE }

@export var op: Op = Op.ADD
## Unit type affected. null = every unit type (only for MULTIPLY / SUBTRACT).
@export var unit: UnitDef
## +12, -8, x2. Unused for PROMOTE and RUNE.
@export var amount: float = 1.0
@export var rune: RuneDef
@export_group("Cursed")
## A cursed gate is a -N gate the hero can shoot: each point of growth takes 1 off, and at 0 it
## turns into `flip_to` (RunConfig gate_hits_per_point bolts per point).
@export var cursed: bool = false
@export var flip_to: GateDef


func display_text() -> String:
	var who: String = unit.display_name if unit != null else ""
	match op:
		Op.ADD:
			return ("+%d %s" % [int(amount), who]).strip_edges()
		Op.SUBTRACT:
			return ("-%d %s" % [int(amount), who]).strip_edges()
		Op.MULTIPLY:
			var n: String = str(int(amount)) if is_equal_approx(amount, roundf(amount)) else str(amount)
			return ("x%s %s" % [n, who]).strip_edges()
		Op.PROMOTE:
			if unit != null and unit.promotes_to != null:
				return "%s -> %s" % [unit.display_name, unit.promotes_to.display_name]
			return "PROMOTE"
		Op.RUNE:
			return rune.display_name if rune != null else "RUNE"
	return "?"
