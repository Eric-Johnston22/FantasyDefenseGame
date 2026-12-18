class_name EncounterTrack
extends RefCounted
## Releases each segment's encounters as waves (D11): when the run timeline reaches an encounter's
## distance, its enemies appear `encounter_spawn_ahead` metres ahead of the army in the middle lane,
## as a relaxed blob (sunflower layout + push-apart) so nobody overlaps. Horde.step marches them in.
## (EncounterDef.lane_x is ignored in the defense layout: waves always come down the middle.)

const SPACING_PAD: float = 1.15

var encounters: Array[EncounterDef] = []
var enc_dist := PackedFloat32Array() # distance from the run start, metres
var next: int = 0


func _init(run_def: RunDef) -> void:
	if run_def == null:
		return
	var start: float = 0.0
	for seg in run_def.segments:
		for enc in seg.encounters:
			encounters.append(enc)
			enc_dist.append(start + enc.at_m)
		start += seg.length_m


## Every enemy type the run's encounters use, in a stable order.
static func collect_enemy_types(run_def: RunDef) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	if run_def == null:
		return out
	var encs: Array[EncounterDef] = []
	for seg in run_def.segments:
		encs.append_array(seg.encounters)
	for w in run_def.waves:
		encs.append_array(w.parts)
	for enc in encs:
		for g in enc.groups:
			if g.enemy != null and not out.has(g.enemy):
				out.append(g.enemy)
	return out


## Spawns every encounter now within reach. Returns the indices spawned.
## `army_z` is the army's line (GameSim.anchor_z).
func spawn_due(dist: float, h: Horde, rng: SeededRng, lane_half: float, army_z: float = 0.0) -> PackedInt32Array:
	var out := PackedInt32Array()
	while next < encounters.size() and enc_dist[next] <= dist:
		_spawn_blob(next, h, rng, lane_half, army_z - h.config.encounter_spawn_ahead)
		out.append(next)
		next += 1
	return out


## Moves past encounters that start before `dist` without spawning them (debug jump).
func skip_before(dist: float) -> void:
	while next < encounters.size() and enc_dist[next] < dist:
		next += 1


func _spawn_blob(e: int, h: Horde, rng: SeededRng, lane_half: float, at_z: float) -> void:
	var enc: EncounterDef = encounters[e]
	var types := PackedInt32Array()
	for g in enc.groups:
		var t: int = h.type_index(g.enemy)
		for k in g.count:
			types.append(t)
	spawn_blob(types, Vector2(0.0, at_z), e, h, rng, lane_half)


## Places enemies of `types` (Horde type indices) as a relaxed sunflower blob around `centre`,
## all in encounter group `grp`. Also used by the debug spawn command.
static func spawn_blob(types: PackedInt32Array, centre: Vector2, grp: int, h: Horde, rng: SeededRng, lane_half: float) -> void:
	var radii := PackedFloat32Array()
	for t in types:
		radii.append(h.types[t].radius)
	var n: int = types.size()
	if n == 0:
		return
	var avg_r: float = 0.0
	for r in radii:
		avg_r += r
	avg_r /= n
	var c: float = 2.0 * avg_r * SPACING_PAD / sqrt(PI) # sunflower: ~one spacing^2 of area per enemy
	var p := PackedVector2Array()
	p.resize(n)
	for k in n:
		var rr: float = c * sqrt(float(k) + 0.5)
		var a: float = float(k) * 2.39996323 # golden angle
		var jitter := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * avg_r * 0.5
		p[k] = centre + Vector2(cos(a), sin(a)) * rr + jitter
	# Relax overlaps (big enemies in a small-enemy spiral) and keep everyone inside the lane.
	for it in 12:
		for i in n:
			for j in range(i + 1, n):
				var d: Vector2 = p[i] - p[j]
				var rsum: float = (radii[i] + radii[j]) * SPACING_PAD
				var d2: float = d.length_squared()
				if d2 >= rsum * rsum:
					continue
				var dist: float = sqrt(d2)
				var nrm: Vector2 = d / dist if dist > 0.0001 else Vector2(1.0, 0.0)
				var push: float = (rsum - dist) * 0.5
				p[i] += nrm * push
				p[j] -= nrm * push
		for i in n:
			p[i].x = clampf(p[i].x, -lane_half + radii[i], lane_half - radii[i])
	for k in n:
		h.spawn(types[k], p[k], grp)


## Siege: a horde comes down the middle of the one road as a mob that is as wide as it is big:
## about `ASPECT` enemies across for each one deep, until it fills the road, then it gets deeper.
## `front` is the middle of its front rank; the rest stand behind it (toward -z).
const BLOCK_ASPECT: float = 3.0


static func spawn_block(types: PackedInt32Array, front: Vector2, grp: int, h: Horde, rng: SeededRng, lane_half: float) -> void:
	var n: int = types.size()
	if n == 0:
		return
	var max_r: float = 0.0
	for t in types:
		max_r = maxf(max_r, h.types[t].radius)
	var s: float = 2.0 * max_r * SPACING_PAD
	var max_cols: int = maxi(1, int(floorf((2.0 * lane_half - 2.0 * max_r) / s)) + 1)
	var cols: int = clampi(ceili(sqrt(float(n) * BLOCK_ASPECT)), 1, max_cols)
	for k in n:
		var row: int = k / cols
		var in_row: int = mini(cols, n - row * cols)
		var x: float = (float(k % cols) - (in_row - 1) * 0.5) * s
		var jitter := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * s * 0.45
		var p := front + Vector2(x, -float(row) * s) + jitter
		p.x = clampf(p.x, -lane_half + max_r, lane_half - max_r)
		h.spawn(types[k], p, grp)


func hash_bytes() -> PackedByteArray:
	return PackedInt32Array([next]).to_byte_array()
