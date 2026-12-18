class_name WaveDirector
extends RefCounted
## Runs a siege (docs/siege-design.md): BUILD (the player picks 1 of the offered cards) -> PREP
## (a short breath) -> FIGHT (the wave's parts spawn in their lanes, each after its delay) -> the
## wave is dead -> BUILD again, until the last wave falls (WON) or the keep does (LOST).
## Pure data. GameSim applies the picked card and owns the horde; this class decides when.

enum Phase { BUILD, PREP, FIGHT, WON, LOST }

var run: RunDef
var phase: Phase = Phase.BUILD
## Index of the current (FIGHT) or next (BUILD / PREP) wave.
var wave: int = 0
## Seconds in the current phase.
var t: float = 0.0
## Card pool indices on offer during BUILD.
var offer := PackedInt32Array()
## Every card picked so far (pool indices), in order.
var picked := PackedInt32Array()
## Horde group of each part of the current wave (-1 = not spawned yet).
var part_group := PackedInt32Array()
## Next free horde group id (waves, parts and debug spawns all take one).
var next_group: int = 0
## Barracks: (unit type index, amount) added at the start of every wave.
var barracks_type := PackedInt32Array()
var barracks_amount := PackedInt32Array()


func _init(run_def: RunDef) -> void:
	run = run_def


func wave_count() -> int:
	return run.waves.size()


func current_wave() -> WaveDef:
	return run.waves[mini(wave, run.waves.size() - 1)]


func alloc_group() -> int:
	next_group += 1
	return next_group - 1


## Deals a new seeded offer: `card_choices` different cards, weighted. Build cards are left out
## when no spot is free, vanguard orders when `orders_open` is false.
func deal(rng: SeededRng, free_spots: int, orders_open: bool = true) -> void:
	offer.clear()
	var pool := PackedInt32Array()
	var weights := PackedInt32Array()
	for k in run.card_pool.size():
		var c: CardDef = run.card_pool[k]
		if c == null or c.weight <= 0 or (c.needs_spot() and free_spots <= 0) \
				or (c.is_vanguard_order() and not orders_open):
			continue
		pool.append(k)
		weights.append(c.weight)
	for n in mini(run.card_choices, pool.size()):
		var total: int = 0
		for w in weights:
			total += w
		var roll: int = rng.randi_range(0, total - 1)
		var k: int = 0
		while roll >= weights[k]:
			roll -= weights[k]
			k += 1
		offer.append(pool[k])
		pool.remove_at(k)
		weights.remove_at(k)


## The card in offer slot `slot`, or null.
func offered(slot: int) -> CardDef:
	if phase != Phase.BUILD or slot < 0 or slot >= offer.size():
		return null
	return run.card_pool[offer[slot]]


func take(slot: int) -> void:
	picked.append(offer[slot])
	offer.clear()
	phase = Phase.PREP
	t = 0.0


func begin_fight() -> void:
	phase = Phase.FIGHT
	t = 0.0
	part_group.resize(current_wave().parts.size())
	part_group.fill(-1)


## Parts of the current wave whose delay has passed and that haven't spawned yet.
func due_parts() -> PackedInt32Array:
	var out := PackedInt32Array()
	if phase != Phase.FIGHT:
		return out
	var parts := current_wave().parts
	for k in parts.size():
		if part_group[k] < 0 and parts[k].delay_s <= t:
			out.append(k)
	return out


## True once every part has spawned and every enemy of the wave is dead.
func wave_cleared(h: Horde) -> bool:
	if phase != Phase.FIGHT:
		return false
	for g in part_group:
		if g < 0:
			return false
		if g < h.group_alive.size() and h.group_alive[g] > 0:
			return false
	return true


func hash_bytes() -> PackedByteArray:
	var b := PackedInt32Array([phase, wave, next_group]).to_byte_array()
	b.append_array(PackedFloat64Array([t]).to_byte_array())
	b.append_array(offer.to_byte_array())
	b.append_array(picked.to_byte_array())
	b.append_array(part_group.to_byte_array())
	b.append_array(barracks_type.to_byte_array())
	b.append_array(barracks_amount.to_byte_array())
	return b
