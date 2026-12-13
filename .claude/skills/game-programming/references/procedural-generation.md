# Procedural Segments: Authored Chunks, Seeded Assembly, Budgeted Waves, Gate Rules

A run is 3 segments, then a checkpoint boon, then the boss. For campaign realms, endless mode and the daily seeded run, use the same generator with different inputs. The principle: **humans author the pieces, code assembles them under rules, and the seed makes it reproducible.** Fully random layouts kill readability. Fully hand-made levels don't scale to daily and endless modes.

## 1. Pipeline
```
seed --derive--> chunk_rng, wave_rng, gate_rng, object_rng   (independent streams, see SeededRng.derive)
       |
RunConfig (realm, mode, segment count, difficulty tier, content_version)
       |
for each segment:
   1. pick chunk sequence     (chunk_rng)  -> lane geometry + slot markers
   2. compute threat budget   (pure function of segment, tier, mode)
   3. spend budget on groups  (wave_rng)   -> enemy groups placed in spawn slots
   4. place gate pairs        (gate_rng)   -> obeying gate rules + counter guarantees
   5. place road objects      (object_rng) -> chests, runestones, cages, cursed gates
   6. validate plan           (rules)      -> regenerate with a salted seed if invalid
       |
LevelPlan (pure data) --> sim spawns from it; presenter instantiates chunk visuals
```
Independent streams mean that adding a new road object type doesn't change any enemy or gate roll. That keeps daily runs stable across small patches and keeps bugs local.

## 2. Authored chunks
- Author each chunk as a Godot scene (greybox meshes plus `Marker3D` nodes named `Gate_*`, `Spawn_*`, `Object_*`). An `@tool` / EditorScript **bakes** the markers into a `ChunkDef` resource, so the generator and sim never load scenes and only the presenter does.
- Chunks declare **connectors** (lane half-width at the start and end) so assembled pieces line up, and **tags** for pacing.

```gdscript
class_name ChunkDef
extends Resource
@export var id: StringName
@export var scene: PackedScene                 # visuals only (presenter)
@export var length_m: float = 40.0
@export var tags: PackedStringArray = []       # "gates", "fight", "breather", "narrow", "bridge", "elite"
@export var realms: PackedStringArray = []     # empty = any realm
@export var min_tier: int = 0
@export var max_tier: int = 99
@export var weight: float = 1.0
@export var half_width_in: float = 6.0
@export var half_width_out: float = 6.0
@export var gate_slots: PackedFloat32Array = []      # local y where a gate pair can sit
@export var spawn_slots: PackedVector2Array = []     # local (x, y) for enemy groups
@export var object_slots: PackedVector2Array = []
```

### Chunk sequence selection
```gdscript
class_name SegmentGenerator
extends RefCounted

const STREAM_CHUNKS: int = 1
const STREAM_WAVES: int = 2
const STREAM_GATES: int = 3
const STREAM_OBJECTS: int = 4
const HISTORY: int = 3

var chunks: Array[ChunkDef] = []
var groups: Array[EnemyGroupDef] = []

func pick_chunks(run_seed: int, seg: int, realm: StringName, tier: int, length_m: float) -> Array[ChunkDef]:
	var rng := SeededRng.new(SeededRng.derive(run_seed, STREAM_CHUNKS, seg))
	var out: Array[ChunkDef] = []
	var y: float = 0.0
	var width: float = 6.0
	var last_was_fight: bool = false
	while y < length_m:
		var w := PackedFloat32Array()
		w.resize(chunks.size())
		var any: bool = false
		for i: int in chunks.size():
			var c: ChunkDef = chunks[i]
			var ok: bool = tier >= c.min_tier and tier <= c.max_tier \
					and (c.realms.is_empty() or c.realms.has(String(realm))) \
					and is_equal_approx(c.half_width_in, width) \
					and not _recently_used(out, c)
			var wt: float = c.weight if ok else 0.0
			if ok and last_was_fight and c.tags.has("breather"):
				wt *= 3.0                                  # pacing: breathe after a fight
			w[i] = wt
			any = any or wt > 0.0
		if not any:
			push_error("No chunk fits width %.1f at tier %d" % [width, tier])
			break
		var pick: ChunkDef = chunks[rng.pick_weighted(w)]
		out.append(pick)
		y += pick.length_m
		width = pick.half_width_out
		last_was_fight = pick.tags.has("fight")
	return out

func _recently_used(seq: Array[ChunkDef], c: ChunkDef) -> bool:
	for k: int in range(maxi(0, seq.size() - HISTORY), seq.size()):
		if seq[k] == c:
			return true
	return false
```
The `push_error` string formatting runs only on failure, not in a hot path.

## 3. Difficulty budget: "threat points", not enemy counts
Give every enemy group a **cost** in threat points, roughly `ehp * dps` normalized so a goblin is 1. Each segment gets a **budget** and the generator buys groups until it's spent. Ten goblins and ten trolls are not the same difficulty. Points capture that, and counts don't.

```gdscript
class_name EnemyGroupDef
extends Resource
enum Formation { CLUSTER, ROW, SCATTER, FLYING_LINE }
@export var enemy: EnemyType
@export var count_min: int = 6
@export var count_max: int = 20
@export var cost_per_unit: float = 1.0
@export var weight: float = 1.0
@export var min_segment: int = 0                # unlock pacing: trolls not in segment 1
@export var formation: Formation = Formation.CLUSTER
@export var requires_counter: StringName = &""  # "ranged", "fire", "holy", "aoe", "lobbed"
```

**Budget curve:** `budget(seg) = base * pow(growth, global_segment_index) * realm_mult * mode_mult`.
- Campaign: hand-tune `base` and `growth` per realm, with a sawtooth inside a segment (small, medium, then a big fight before the checkpoint).
- Endless: same formula with an unbounded index, plus unlocking chunk and group tags at milestones.
- **Daily run:** budget depends only on segment and tier, **never on the live army**. Everyone faces the same threats, which is what makes the leaderboard fair.
- Optional light adaptivity for campaign: `budget *= clampf(army_power / expected_power, 0.85, 1.15)`, evaluated when the segment *starts*. Keep it gentle. Strong adaptive difficulty punishes good gate choices, and players notice.

**Spending the budget:**
```gdscript
func spend_budget(budget: float, seg: int, rng: SeededRng, max_types: int) -> Array[Dictionary]:
	# Returns [{group, count}] in spawn order. Dictionaries are fine: this runs once per segment.
	var out: Array[Dictionary] = []
	var used: Array[EnemyType] = []
	var remaining: float = budget
	for _guard: int in 32:
		var w := PackedFloat32Array()
		w.resize(groups.size())
		var any: bool = false
		for i: int in groups.size():
			var g: EnemyGroupDef = groups[i]
			var ok: bool = seg >= g.min_segment and g.cost_per_unit * g.count_min <= remaining
			if ok and used.size() >= max_types and not used.has(g.enemy):
				ok = false                       # readability: at most N enemy kinds per segment
			w[i] = g.weight if ok else 0.0
			any = any or ok
		if not any:
			break
		var g: EnemyGroupDef = groups[rng.pick_weighted(w)]
		var affordable: int = mini(g.count_max, floori(remaining / g.cost_per_unit))
		var n: int = rng.randi_range(g.count_min, affordable)
		out.append({"group": g, "count": n})
		remaining -= float(n) * g.cost_per_unit
		if not used.has(g.enemy):
			used.append(g.enemy)
	return out
```
- `max_types` of 2 or 3 per segment keeps it readable ("this is the skeleton segment").
- Sort purchases so the costliest group lands in the last spawn slot (a crescendo).

## 4. Gate placement rules
Gates are the main decision, so they need rules, not raw randomness.

1. **Always a pair** (left/right), with a short single-gate exception for tutorials.
2. **Reaction distance**: the gate must be visible for at least about 1.5 s before arrival (`distance >= march_speed * 1.5 + camera_lead`). Don't place a gate within N meters after a fight ends.
3. **Different in kind, close in value.** The interesting choice is "+15 Militia" against "Militia to Knights", not "+10" against "+12". Compute `value(gate, expected_army)` in power units and keep the pair within about ±30%, *or* make the kinds different (count vs composition vs rune).
4. **Math sanity**: x2 on a tiny army is weak and x2 late is huge, so scale multipliers by segment. Cap a subtract so it never exceeds about 60% of the expected army unless the pair is a deliberate "lesser evil" choice, at most once per segment.
5. **Counter guarantee**: if a group with `requires_counter = "ranged"` (harpies) is coming, then within the same segment and *before* it, at least one gate offers that counter (an archer gate or a "+Fire" rune), unless the expected army already has it. This is the single most important fairness rule for a counter-driven game.
6. **Cursed gates** (negative, flippable by shooting) appear only where ranged units can reach them in time: place them at least `range + flip_time * march_speed` ahead.
7. **No dominated pair** where one side is strictly better in both value and kind. The validator rejects it.

**Static or just-in-time gate values?**
- *Static* (computed at generation from an **expected** army curve) is fully seed-determined, gives the same daily run for everyone, and is easy to preview and test. **Use this for daily and endless runs.**
- *Just-in-time* (gate amounts computed from the live army when the gate comes into view, using `gate_rng`) is still deterministic given the inputs, so replays work, and it's always well-tuned. It's acceptable in campaign if fairness rules are kept. Many crowd runners do something like this.

## 5. Validation and regeneration
The generator produces a `LevelPlan` (pure data). A `PlanValidator` checks every rule above, plus total length, reachable slots, and a budget within ±10% of target. If a plan fails, regenerate with `derive(seed, STREAM_*, seg + 1000 * attempt)`. Log the attempt count, and if it's often above 1, fix the content rather than the retry loop. Fuzz 10,000 seeds headless in CI and assert zero validator failures (testing-simulation.md).

## 6. Endless and daily specifics
- **Daily**: `seed = daily_seed()`, fixed hero and loadout options, fixed tier. Store `content_version` with scores. Don't use adaptive budget.
- **Endless**: increase the tier every K segments, widen the pool of tags, and add "elite" modifiers to groups (data: hp x1.5, plus a rune). Keep the boss rotation seeded.
- **Preview**: since the plan is data, a debug "minimap" overlay can render the next segment's gates and enemy groups. That's great for tuning (architecture-and-tools.md).

## Sources
- Robert Nystrom, "Type Object" (data-driven content): https://gameprogrammingpatterns.com/type-object.html
- GamineAI, "Reusable enemy spawn director in Unity 6 and Godot 4: wave curves, budgets, cooldowns": https://gamineai.com/blog/how-to-build-a-reusable-enemy-spawn-director-in-unity-6-and-godot-4-wave-curves-budgets-cooldowns
- "The Anatomy Of A Roguelike Endless Mode" (gamedev.net devlog): https://gamedev.net/blogs/entry/2263243-dev-log-4
- "A balancing act between too random and too hard" (itch.io blog): https://itch.io/blog/636726/a-balancing-act-between-too-random-and-too-hard
- Godot docs, RandomNumberGenerator (seed/state): https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html
- Godot docs, Running code in the editor (@tool, for chunk baking): https://docs.godotengine.org/en/stable/tutorials/plugins/running_code_in_the_editor.html
- Spelunky-style chunk assembly explained (Derek Yu's design, analysis by Darius Kazemi): https://tinysubversions.com/spelunkyGen/
