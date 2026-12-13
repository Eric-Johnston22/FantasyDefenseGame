# Testing Game Logic: Unit Tests, Simulation Tests, Headless Auto-Play, Golden Seeds

A sim that is **pure (no nodes), fixed-step and seeded** (see architecture-and-tools.md) can be tested like any other library, and can play thousands of runs overnight. That's the main payoff of the architecture.

## 1. Test pyramid for this game

| Layer | Speed | Runs | Catches |
|---|---|---|---|
| Unit tests (StatBlock, damage rules, gate ops, grid, RNG, save migrations) | ms | Every commit | Math and rule bugs |
| Scenario tests (small sim set-ups, N ticks) | 100s of ms | Every commit | Counter design broken, interaction bugs |
| Determinism and golden-seed tests | seconds | Every commit | Hidden randomness, accidental balance changes |
| Generator fuzz (10k seeds through the validator) | seconds to a minute | Every commit or nightly | Impossible or unfair levels |
| Headless balance sims (bots x seeds) | minutes | Nightly or on demand | Difficulty curve, dominant gates and boons, dead content |
| Device performance runs | manual | Per milestone | Thermal throttling, real budgets |
| Human playtests | — | Weekly | Fun, readability (no automation substitutes for this) |

## 2. Frameworks
- **GUT** (Godot Unit Test, 9.x for Godot 4): tests `extends GutTest`, with a command-line runner: `godot -s addons/gut/gut_cmdln.gd -d --path . -gdir=res://tests/unit -gexit` (add `-gjunit_xml_file=results.xml` for CI). It exits with status 1 on failure.
- **gdUnit4**: tests `extends GdUnitTestSuite` with fluent asserts (`assert_that(x).is_equal(y)`), scene runners and input simulation, plus a GitHub Action. Recent major versions require recent Godot versions, so check compatibility.
- Either works. Pick one and stay consistent. Examples below use GUT syntax.
- CI must run headless (`--headless`). A fresh checkout may need an asset import pass before tests can load resources. Recent Godot 4 versions have `godot --headless --import`. Verify on your version.

## 3. Unit tests: examples
```gdscript
extends GutTest

func test_increased_is_additive_more_is_multiplicative() -> void:
	var s := StatBlock.new(10.0)
	s.add(_mod(StatModifier.Op.INCREASED, 0.2))
	s.add(_mod(StatModifier.Op.INCREASED, 0.2))
	assert_almost_eq(s.value(), 14.0, 0.0001)          # 10 * (1 + 0.4)
	s.add(_mod(StatModifier.Op.MORE, 0.2))
	s.add(_mod(StatModifier.Op.MORE, 0.2))
	assert_almost_eq(s.value(), 20.16, 0.0001)         # 14 * 1.2 * 1.2

func test_remove_source_restores_value() -> void:
	var s := StatBlock.new(10.0)
	var m := _mod(StatModifier.Op.FLAT, 5.0)
	m.source_id = 42
	s.add(m)
	s.remove_source(42)
	assert_almost_eq(s.value(), 10.0, 0.0001)

func test_seeded_rng_is_reproducible() -> void:
	var a := SeededRng.new(1234)
	var b := SeededRng.new(1234)
	for i: int in 1000:
		assert_eq(a.next_u32(), b.next_u32())

func test_rng_known_sequence_is_stable() -> void:
	# Freezes the algorithm: if this fails, every daily seed changed.
	var r := SeededRng.new(1)
	var first: Array[int] = []
	for i: int in 3:
		first.append(r.next_u32())
	assert_eq(first, GOLDEN_FIRST_THREE)               # const recorded once, then never edited

func _mod(op: StatModifier.Op, v: float) -> StatModifier:
	var m := StatModifier.new()
	m.op = op
	m.value = v
	return m
```
(`GOLDEN_FIRST_THREE` is a `const Array[int]` you record the first time you run the test. Use `Array[int]` rather than `PackedInt32Array` because `next_u32()` values can exceed the int32 range.)

### Property test: spatial grid equals brute force
```gdscript
func test_grid_query_matches_brute_force() -> void:
	var rng := SeededRng.new(7)
	var n: int = 500
	var pos := PackedVector2Array()
	var flags := PackedByteArray()
	pos.resize(n)
	flags.resize(n)
	for i: int in n:
		pos[i] = Vector2(rng.randf() * 24.0 - 12.0, rng.randf() * 80.0)
	var grid := SpatialGrid.new(12, 40, 2.0, n)
	grid.origin = Vector2(-12.0, 0.0)
	grid.rebuild(pos, flags, n)
	var out := PackedInt32Array()
	out.resize(n)
	for q: int in 200:
		var p := Vector2(rng.randf() * 24.0 - 12.0, rng.randf() * 80.0)
		var r: float = 0.5 + rng.randf() * 8.0
		var got: int = grid.query_radius(p, r, out)
		var expected: Array[int] = []
		for i: int in n:
			if pos[i].distance_squared_to(p) <= r * r:
				expected.append(i)
		var got_list: Array[int] = []
		for k: int in got:
			got_list.append(out[k])
		got_list.sort()
		assert_eq(got_list, expected, "query %d mismatch" % q)
```
Do the same for `nearest()` and for `segment_circle_t()` (compare against dense sampling along the segment).

### Rule tests (counter design is a contract)
```gdscript
func test_skeleton_reassembles_unless_fire_or_holy() -> void:
	var w := TestWorld.new(99)                          # tiny helper building sim pieces
	var e: int = w.spawn_enemy(&"skeleton", Vector2.ZERO)
	w.damage(e, 999.0, DamageType.PHYSICAL)
	assert_eq(w.horde.estate[e], Horde.EState.REASSEMBLING)
	w.damage(e, 1.0, DamageType.FIRE)
	assert_eq(w.horde.estate[e], Horde.EState.DYING)

func test_troll_does_not_regen_while_burning() -> void:
	var w := TestWorld.new(99)
	var e: int = w.spawn_enemy(&"troll", Vector2.ZERO)
	w.horde.hp[e] = 10.0
	w.apply_burn(e, 0.0001, 5.0)
	w.run_ticks(30)
	assert_true(w.horde.hp[e] <= 10.0)
```
Also test gate operations (capacity overflow goes to reserve, remove eats reserve, promote keeps HP fraction), formation invariants (slots unique, inside the lane), save migrations against frozen fixtures, and the generator validator on hand-made bad plans.

## 4. Scenario tests (micro-simulations)
Set up a tiny world deterministically, run a fixed number of ticks, and assert on outcomes with **tolerant bounds**:
- "50 archers vs 20 harpies: all harpies dead within 15 s." "50 militia vs 20 harpies: harpies alive after 15 s" (melee can't hit flyers).
- "Shield wall takes 0 damage from DIRECT arrows fired from the front, and > 0 from a lobbed fireball."
- "Boss phase 2 starts within 1 tick of crossing 50% HP, and is invulnerable during TRANSITION."
These are the design document turned into executable checks. When a designer changes the counters, the tests are updated on purpose.

## 5. Determinism and golden-seed regression
**Determinism test:** run the same seed and the same scripted inputs twice in one process and compare state hashes. This catches global `randf()`, time-dependent code and order-dependent containers.

**Golden seeds:** a list of about 10 seeds times scripted bots. For each, record a state hash every 300 ticks and the final summary (victory, ticks, army size). Store it in `tests/golden/*.json`. CI compares.
- If a golden test fails **and you didn't intend a sim change**, you have a regression or a determinism leak.
- If you did intend it (a balance tweak), regenerate with `--update-golden` and commit the new goldens **with** the change. The diff in review shows exactly which seeds changed outcome.

```gdscript
static func state_hash(w: Warband, h: Horde, tick: int) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(PackedInt32Array([tick, w.count, h.count]).to_byte_array())
	ctx.update(w.pos.slice(0, w.count).to_byte_array())   # slice allocates: fine in tests
	ctx.update(w.hp.slice(0, w.count).to_byte_array())
	ctx.update(h.pos.slice(0, h.count).to_byte_array())
	ctx.update(h.hp.slice(0, h.count).to_byte_array())
	return ctx.finish().hex_encode()
```
Float results can differ across CPU architectures and compilers (game-loop-and-determinism.md). Generate and check goldens **on the same platform**, meaning the CI runner, and treat a desktop-vs-CI mismatch as expected. Content generation (integer RNG) should match everywhere, so hash the `LevelPlan` separately. That golden must hold on every platform.

## 6. Headless auto-play for balance
Bots produce `InputCommand`s, which is the same path as players and replays.

```gdscript
# res://tools/balance_sim.gd
# Usage: godot --headless --path . --script res://tools/balance_sim.gd -- --runs=500 --policy=greedy
extends SceneTree

const MAX_TICKS: int = 30 * 60 * 8          # 8 minutes at 30 Hz: hard stop

func _initialize() -> void:
	var args: Dictionary = _parse(OS.get_cmdline_user_args())
	var runs: int = int(args.get("runs", "100"))
	var policy: String = args.get("policy", "greedy")
	var base_seed: int = int(args.get("seed", "1"))
	var f := FileAccess.open("user://balance_%s.csv" % policy, FileAccess.WRITE)
	f.store_line("seed,policy,victory,segment,ticks,peak_army,final_army,boss_ttk_s")
	for r: int in runs:
		var seed_r: int = SeededRng.derive(base_seed, 99, r)
		var sim := GameSim.new(GameSimConfig.campaign(seed_r))
		var bot := BotPolicy.create(policy, seed_r)
		var cmd := InputCommand.new()
		while not sim.is_finished() and sim.tick < MAX_TICKS:
			bot.decide(sim, cmd)
			sim.step(cmd)
		var s: Dictionary = sim.summary()
		f.store_line("%d,%s,%d,%d,%d,%d,%d,%.2f" % [seed_r, policy, int(s.victory), s.segment,
				sim.tick, s.peak_army, s.final_army, s.boss_ttk_s])
	f.close()
	quit(0)

func _parse(user_args: PackedStringArray) -> Dictionary:
	var d: Dictionary = {}
	for a: String in user_args:
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			d[kv[0]] = kv[1]
	return d
```
- With `--script`, your script replaces the main loop and **autoloads may not be set up the way they are in a normal run**. A pure sim with no autoload dependencies sidesteps that. If you need autoloads, make a `balance_runner.tscn` scene and run `godot --headless res://tools/balance_runner.tscn -- --runs=500`.
- **Bot policies**: `random` (a lower bound), `always_left` (a degenerate check), `greedy_value` (picks the higher-value gate by the generator's own value function), `counter_aware` (greedy plus prefers counters for upcoming enemy groups). The **gap between random and counter_aware is your skill expression**. If it's tiny, gate choices don't matter.
- **What to read from the CSVs** (a spreadsheet or a small Python notebook): win rate per realm and segment, army-size curve against budget curve, boss time-to-kill distribution, death causes by enemy type, gate and boon **pick rate against win rate** (dominant or never-picked options), and any never-chosen boss attack (dead content).
- Run nightly over a few thousand seeds and chart the trends. A balance change should come with before/after numbers.
- Speed: headless with no rendering, the sim runs many times faster than real time. Budget about 1 to 3 s per 4-minute run in GDScript on a desktop CPU as a ballpark, and measure your own. Run policies in parallel OS processes rather than threads.

## 7. Performance regression tests
A headless benchmark that runs `sim.step()` for 600 ticks with every store at capacity, and reports the median and 95th-percentile ms per tick. CI hardware isn't a phone, so track the **trend** and fail on a >20% regression. Validate real budgets on a reference mid-range Android device each milestone (performance.md).

## Sources
- GUT command line docs: https://gut.readthedocs.io/en/latest/Command-Line.html
- GUT repository: https://github.com/bitwes/Gut
- gdUnit4 repository: https://github.com/MikeSchulze/gdUnit4
- gdUnit4 docs: https://mikeschulze.github.io/gdUnit4/latest
- Godot docs, Command line tutorial (--headless, --script, user args): https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html
- Godot docs, HashingContext: https://docs.godotengine.org/en/stable/classes/class_hashingcontext.html
- Godot docs, OS.get_cmdline_user_args: https://docs.godotengine.org/en/stable/classes/class_os.html
- Glenn Fiedler, "Floating Point Determinism": https://gafferongames.com/post/floating_point_determinism/
