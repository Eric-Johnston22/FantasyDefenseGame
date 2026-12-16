class_name RunDef
extends Resource
## Everything one run is made of. The greybox has one: res://data/runs/greybox_run.tres.

@export var id: StringName = &""
@export var config: RunConfig
@export var hero: UnitDef
@export var hero_ability: AbilityDef
@export var starting_units: Dictionary[UnitDef, int] = {}
@export var segments: Array[SegmentDef] = []
@export var boss: EnemyDef
@export_group("Boons")
## Boon choice appears after this segment (1-based; greybox decision D4 default: after segment 2).
@export_range(1, 10) var boon_after_segment: int = 2
@export var boon_pool: Array[BoonDef] = []
@export_range(1, 6) var boon_choices: int = 3
@export_range(0.0, 60.0, 0.5, "suffix:s") var boon_pause_s: float = 10.0
@export_group("Siege")
## A siege run (docs/siege-design.md) has waves instead of segments.
@export var waves: Array[WaveDef] = []
@export var card_pool: Array[CardDef] = []
@export_range(1, 5) var card_choices: int = 3


func is_siege() -> bool:
	return not waves.is_empty()


## Returns human-readable problems; empty means the run data is usable.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if config == null:
		errors.append("run: missing config")
	if hero == null or not hero.is_hero:
		errors.append("run: hero missing or not marked is_hero")
	if hero_ability == null:
		errors.append("run: missing hero_ability")
	if starting_units.is_empty():
		errors.append("run: no starting units")
	for u: UnitDef in starting_units:
		if starting_units[u] <= 0:
			errors.append("run: starting count for %s must be > 0" % u.id)
	if boss == null or not boss.is_boss:
		errors.append("run: boss missing or not marked is_boss")
	if is_siege():
		errors.append_array(_validate_siege())
	elif segments.is_empty():
		errors.append("run: no segments (and no siege waves)")
	if not is_siege() and boon_after_segment > segments.size():
		errors.append("run: boon_after_segment %d is past the last segment" % boon_after_segment)
	if boon_pool.size() < boon_choices:
		errors.append("run: boon pool (%d) smaller than choices offered (%d)" % [boon_pool.size(), boon_choices])
	var prev_all_mult := false
	for s in segments:
		errors.append_array(_validate_segment(s))
		# Gate cap: never two all-unit multiplier rows in a row (across segment boundaries too).
		for r in s.gate_rows:
			var all_mult := _is_all_mult(r.left) or _is_all_mult(r.right)
			if all_mult and prev_all_mult:
				errors.append("%s: two all-unit multiplier rows in a row (at %.0f m)" % [s.id, r.at_m])
			prev_all_mult = all_mult
	return errors


func _validate_siege() -> PackedStringArray:
	var e := PackedStringArray()
	for wi in waves.size():
		var w := waves[wi]
		if w == null or w.parts.is_empty():
			e.append("wave %d: no parts" % (wi + 1))
			continue
		for p in w.parts:
			if p.groups.is_empty():
				e.append("wave %d: a part has no enemies" % (wi + 1))
			for grp in p.groups:
				if grp.enemy == null:
					e.append("wave %d: spawn group without enemy" % (wi + 1))
	var offerable: int = 0
	for c in card_pool:
		if c == null:
			e.append("card pool: empty entry")
			continue
		if c.weight > 0:
			offerable += 1
		match c.effect:
			CardDef.Effect.TOWER:
				if c.tower == null:
					e.append("card %s: TOWER needs a tower" % c.id)
			CardDef.Effect.ADD_UNITS, CardDef.Effect.BARRACKS:
				if c.unit == null or c.amount <= 0:
					e.append("card %s: needs a unit and an amount" % c.id)
			CardDef.Effect.PROMOTE:
				if c.unit == null or c.unit.promotes_to == null:
					e.append("card %s: PROMOTE needs a unit that promotes" % c.id)
			CardDef.Effect.RUNE:
				if c.rune == null:
					e.append("card %s: RUNE needs a rune" % c.id)
	if offerable < card_choices:
		e.append("card pool: %d offerable cards for %d choices" % [offerable, card_choices])
	if config != null and config.ring_hp.size() < 1:
		e.append("config: ring_hp needs at least one ring")
	return e


static func _is_all_mult(g: GateDef) -> bool:
	return g != null and g.op == GateDef.Op.MULTIPLY and g.unit == null


func _validate_segment(s: SegmentDef) -> PackedStringArray:
	var e := PackedStringArray()
	var last: float = -1.0
	for r in s.gate_rows:
		if r.at_m <= last:
			e.append("%s: gate rows must be in increasing distance" % s.id)
		last = r.at_m
		if r.at_m >= s.length_m:
			e.append("%s: gate row at %.0f m is past the segment end" % [s.id, r.at_m])
		for g: GateDef in [r.left, r.right]:
			e.append_array(_validate_gate(s.id, g))
	last = -1.0
	for enc in s.encounters:
		if enc.at_m <= last:
			e.append("%s: encounters must be in increasing distance" % s.id)
		last = enc.at_m
		if enc.at_m >= s.length_m:
			e.append("%s: encounter at %.0f m is past the segment end" % [s.id, enc.at_m])
		if enc.groups.is_empty():
			e.append("%s: encounter at %.0f m has no enemies" % [s.id, enc.at_m])
		for grp in enc.groups:
			if grp.enemy == null:
				e.append("%s: spawn group without enemy" % s.id)
	return e


func _validate_gate(where: StringName, g: GateDef) -> PackedStringArray:
	var e := PackedStringArray()
	if g == null:
		e.append("%s: gate row with a missing side" % where)
		return e
	match g.op:
		GateDef.Op.ADD:
			if g.unit == null or g.amount < 1.0:
				e.append("%s: ADD gate needs a unit and amount >= 1" % where)
		GateDef.Op.SUBTRACT:
			if g.amount < 1.0:
				e.append("%s: SUBTRACT gate needs amount >= 1" % where)
		GateDef.Op.MULTIPLY:
			if g.amount <= 1.0 or g.amount > 2.0:
				e.append("%s: MULTIPLY must be in (1, 2] (greybox cap x2), got %s" % [where, g.amount])
		GateDef.Op.PROMOTE:
			if g.unit == null or g.unit.promotes_to == null:
				e.append("%s: PROMOTE gate needs a unit that promotes" % where)
		GateDef.Op.RUNE:
			if g.rune == null:
				e.append("%s: RUNE gate needs a rune" % where)
	if g.cursed and (g.op != GateDef.Op.SUBTRACT or g.amount < 1.0 or g.flip_to == null or g.flip_to.cursed):
		e.append("%s: cursed gate needs to be a -N gate with a non-cursed flip_to" % where)
	return e
