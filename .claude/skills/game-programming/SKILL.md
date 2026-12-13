---
name: game-programming
description: Engine-agnostic game programming patterns, algorithms and architecture for the fantasy crowd-runner (hundreds of units/enemies, projectiles, gates, bosses), with typed Godot 4 GDScript examples. Covers fixed timestep, interpolation, determinism and seeded RNG (daily runs, replays). Also covers Nystrom patterns (FSM/HFSM, command, event bus, pool, spatial partition, dirty flag, type object), struct-of-arrays crowds, formations and boids, spatial-hash targeting, physics-free projectiles, damage pipeline, resistances, status effects, modifier stacking, boons, abilities, boss phases and telegraphs, seeded chunk assembly with difficulty budgets and gate rules, sim/presentation split, data-driven content, save migration, debug tools, profiling, and headless balance and golden-seed tests. Use when designing or writing gameplay systems, picking a pattern, optimizing crowd code, or testing and balancing game logic. For Godot APIs use godot-engine.
---

# Game Programming for the Warband Runner

The project is a portrait 3D mobile crowd-runner in Godot 4 / GDScript (see `docs/game-brief.md`). The player steers a warband of 100 to 400 units through rune gates (add, multiply, promote, rune) into hordes of counter-specific enemies and multi-phase bosses. Runs last 3 to 5 minutes, there's a daily seeded mode, and the target is mid-range phones at 60 fps with a 30 fps floor.

This skill is about **how to structure and write the game logic**. For specific Godot APIs (nodes, rendering settings, export, input, AnimationTree) use the `godot-engine` skill. GDScript in this skill assumes **Godot 4.4+**, because it uses typed loop variables and optionally typed `Dictionary[K, V]`.

## 1. Architecture principles (non-negotiable for this project)

1. **The simulation is pure data.** `res://core/` (the sim layer; canonical layout in the godot-engine skill) holds RefCounted classes with no Nodes, SceneTree, `Input`, `Time` or rendering. It advances only through `GameSim.step(cmd: InputCommand)` at a **fixed tick (30 Hz)**. Then it can run headless, in tests, from replays and faster than real time.
2. **Presentation reads, never writes.** Nodes in `res://features/*` (the presentation layer) read sim columns once per rendered frame, interpolate `prev` to `pos` by `alpha`, write MultiMesh buffers, and drain `SimEvents`. UI listens to an `Events` autoload bus fed by a router.
3. **Crowds are arrays, not nodes.** Units, enemies and projectiles are struct-of-arrays (`PackedVector2Array`, `PackedFloat32Array`, `PackedInt32Array`, `PackedByteArray`) with fixed capacity, a `count`, and swap-remove. Only things that number in the tens (hero, boss, gates, chests) are Nodes.
4. **All randomness is seeded and owned by the sim**, split into independent streams (chunks, waves, gates, boons, combat). Cosmetic randomness uses a separate unseeded RNG. Never call global `randf()` in `sim/`.
5. **Content is data.** Unit, enemy, boon, ability, boss and chunk definitions are custom `Resource`s (`.tres`), read-only at runtime. Numbers live in data, not code.
6. **One damage pipeline.** Every hit (melee, projectile, AoE, damage over time, boss) is pushed to a `DamageQueue` and resolved in one function, in a documented stage order.
7. **Stats live on types, not units.** Boons modify per-type `StatBlock`s (flat, then additive "increased", then multiplicative "more"). The hot loop reads cached per-type arrays.
8. **Readability is a technical requirement.** Every boss attack is telegraphed with its exact hit shape, and the telegraph lasts at least 0.6 s. Each segment has at most 2 or 3 enemy kinds. Counters are guaranteed by the generator.
9. **Measure before optimizing**, on a real mid-range phone, against a reproducible worst-case `stress` scenario.

### Canonical tick order (inside `GameSim.step`)
```
1 apply InputCommand (steer, ability)         7 attacks & projectiles push to DamageQueue
2 hero/anchor move, gate crossing checks      8 status effects tick (DoT pushes, regen, timers)
3 warband + horde movement (prev <- pos)      9 resolve damage (deaths marked, not removed)
4 rebuild spatial grids (horde, warband)     10 boss brain / abilities / boon triggers
5 contacts (crowd-vs-horde push-apart)       11 compaction: swap-remove DYING rows past timer
6 targeting (time-sliced)                    12 append SimEvents; tick += 1
```
Rows are removed **only** in step 11, so indices are valid for the whole tick. Cross-tick references store `(index, id)` and re-validate.

## 2. Decision guide: which pattern or technique?

| Problem | Use | Not | Reference |
|---|---|---|---|
| Hundreds of similar entities | SoA columns, one batch loop, MultiMesh per type | Node per unit, `_process` per unit | data-oriented-crowds.md |
| Many kinds of units and enemies | Type Object (`UnitType`/`EnemyType` Resources) + `type_idx` column | Subclass per kind | patterns.md |
| "Who is near X?" | Uniform grid rebuilt each tick (counting sort) | Godot physics Areas for crowds, O(n²) loops | spatial-partitioning.md |
| Fast projectiles | SoA projectiles, swept segment-vs-circle, LOBBED with known landing point | RigidBody per arrow | spatial-partitioning.md |
| Smooth motion at 30 Hz sim | Store prev/pos, lerp by `alpha` in presenter | Variable-dt sim | game-loop-and-determinism.md |
| Reproducible runs, replays, daily seed | Fixed DT, seeded `SeededRng` streams, `InputCommand` log | `randf()`, `Time`, physics engine in sim | game-loop-and-determinism.md |
| Player input, bots, replays, cheats | Command (`InputCommand`) | Sim reading `Input` directly | patterns.md |
| Boss behavior | Data-driven HFSM: phases > attack pool > telegraph/active/recover | Behavior trees, ad-hoc booleans | ai-and-bosses.md |
| Horde enemy behavior | Enum column + `match` per `EnemyType.behavior` | State objects per enemy | ai-and-bosses.md |
| Army formation | Rank-by-index slots per role band (or sunflower blob) + arrival steering | Full boids for allies | data-oriented-crowds.md |
| Crowd collides with horde | Grid-based circle push-apart weighted by mass, `engaged` flag | Physics bodies | data-oriented-crowds.md |
| Buffs, boons, armory upgrades | `StatModifier` (FLAT/INCREASED/MORE) on per-type `StatBlock`, dirty flag | Mutating base stats | combat-systems.md |
| Burn, slow, regen suppression | Status columns + explicit stacking policy | `Array[StatusEffect]` per enemy | combat-systems.md |
| Unique boon behaviors | Closed Trigger/Effect enums in data; script hook only as escape hatch | One script per boon | combat-systems.md |
| UI updates | `Events` bus signals, coalesced per frame | Polling sim in `_process`, signal per hit | architecture-and-tools.md |
| Many transient VFX or numbers | Node pool | `instantiate`/`queue_free` mid-fight | patterns.md |
| Level variety | Authored chunks + seeded assembly + threat budget + gate rules + validator | Pure random layout | procedural-generation.md |
| Platform services (ads, IAP, analytics) | Service locator autoload with Null implementations | Calling SDKs from gameplay code | patterns.md |
| Persisting meta progress | JSON + version + migration chain + atomic write + backup | Saving `.tres` to `user://` (code exec risk) | architecture-and-tools.md |
| "Is it balanced?" | Headless bot sims over thousands of seeds → CSV | Gut feel alone | testing-simulation.md |
| "Did I break something?" | Unit + scenario + determinism + golden-seed tests | Manual replay | testing-simulation.md |
| "Is it fast enough?" | Profile on device, per-system timers, worst-case `stress` | Micro-optimizing by guess | performance.md |

## 3. Coding rules

**GDScript style for `sim/`**
- Static types everywhere (`var x: float`, `-> void`, typed `for i: int in n`, `Array[UnitType]`). Turn on the `UNTYPED_DECLARATION` warning.
- No `Node`, `get_tree()`, `$`, `Input`, `Time`, `Engine`, `randf()`/`randi()`, `print` in hot paths, or signals inside `sim/`. CI greps for these.
- Rates are per second (`speed_mps`, `dps`, `cooldown_s`) and multiplied by the constant `DT`. Timers prefer integer "ready at tick" values.
- Preallocate every array at capacity in `_init`. No `append`, `Array`/`Dictionary` literals, `RefCounted.new()`, String formatting or lambdas per entity per tick. Use caller-owned scratch buffers for queries.
- Hot loops: index loops (`for i: int in count`), hoist member and type lookups into locals, inline tiny helpers, and prefer `Vector2` math over paired floats.
- Swap-remove only in the compaction phase, iterating backwards.
- Capacity overflow is an explicit, graceful policy: units go to reserves, cosmetic events are dropped, and real queues warn. Never crash and never grow silently.

**Data**
- Every tunable lives in a Resource with `@export`. Named `const` only for engine-level constants and readability floors (e.g. `MIN_TELEGRAPH_S`).
- Content Resources are never mutated at runtime. Use `duplicate()` if a mutable copy is required.
- Refer to content by stable `id: StringName` in saves, replays and telemetry, never by index or path.

**Determinism**
- Fixed DT, fixed iteration order, one seeded stream per purpose, and quantized ints in `InputCommand`.
- Content generation uses integer-only `SeededRng` (stable across Godot versions). Store `content_version` and `build` with daily scores and replays.
- Add a determinism test (same seed twice gives the same hash) before writing the second system.

**Presentation**
- Interpolate everything the sim moves. Set `prev = pos` on spawn or teleport.
- Animation and VFX react to events and never gate gameplay timing.
- Push MultiMesh data as one buffer per type per frame. Verify the buffer float layout once on your Godot version and renderer.

**Process**
- Build the debug console, time-scale controls and stats overlay in the first prototype week.
- Every balance change ships with before/after headless sim numbers, and goldens are regenerated on purpose.
- Before porting anything to GDExtension or C#, show the profiler capture that justifies it. Port one system and keep the SoA interface.

## 4. How this maps onto the brief

| Brief feature | Systems involved |
|---|---|
| `+12 Militia`, `x2 Archers`, `-8`, `Militia -> Knights` | `Warband.add_units / multiply_type / remove_units / promote`, reserves for overflow, formation dirty flag |
| `+Fire to arrows` rune | Per-type flag or modifier, extra FIRE packet + burn payload in `DamageQueue` |
| Melee front / ranged mid / magic back | Role bands in `_rebuild_formation()`, contacts only for front ranks |
| Goblins (AoE), skeletons (holy/fire), trolls (fire), harpies (ranged), shield walls (lobbed) | `damage_taken` table, REASSEMBLES/REGENERATES/FLYING/SHIELD flags, DIRECT vs LOBBED projectiles |
| Dark cultists convert units | CHANNEL behavior with `(idx, id)` target, visible beam event, ranged `target_bias` |
| Hero abilities (Meteor, Time Slow, Shield Wall, Holy Nova) | `AbilityDef` + `ready_tick`, `densest_point()`, timed `StatModifier`s, `enemy_time_scale` |
| Bosses (Bone Dragon sweep, Hydra heads, Siege Giant craters, Lich raises dead, Kraken bridge) | `BossBrain` HFSM + `BossAttackDef` shapes, head sub-entities, crater hazard zones, death ring buffer |
| Checkpoint boon (1 of 3) | `BoonDef` filter, weight and synergy, seeded pick without replacement |
| Campaign / endless / daily seeded | `SegmentGenerator` with seed streams, threat budget, gate rules, validator |
| Readable chaos at 60 fps on phones | SoA + grid + time-slicing + MultiMesh, telegraph floor, ≤ 3 enemy kinds per segment |

## 5. Prototype build order (greybox "find the fun")
1. `SimDriver` + `GameSim` skeleton + `SeededRng` + `InputCommand` + a determinism test.
2. `Warband` SoA + formation + `CrowdPresenter` (capsules via MultiMesh) + steering input.
3. Gates (add, multiply, remove) + HUD count via the `Events` bus.
4. `Horde` + `SpatialGrid` + contacts + melee damage through `DamageQueue`/`CombatResolver`.
5. Ranged units + projectiles (DIRECT), then mages (LOBBED AoE).
6. Debug console, time scale and overlay (do this earlier if anything feels off).
7. Chunks + `SegmentGenerator` + threat budget + gate rules.
8. One boss with `BossBrain` (2 phases, 3 attacks, telegraphs).
9. Boons + one hero with 2 abilities.
10. Headless balance runner + golden seeds, then device profiling.

## 6. Reference files
Read the one matching the task. Each ends with its sources.
- `references/game-loop-and-determinism.md`: fixed timestep and accumulator, interpolation, delta rules, determinism scope, `SeededRng`, daily seed, replays.
- `references/patterns.md`: Nystrom patterns mapped to this game, with GDScript sketches (component, FSM, command, observer/event bus, pool, dirty flag, service locator, type object, flyweight).
- `references/data-oriented-crowds.md`: complete `Warband` SoA, gate operations, formation slots, sunflower layout, boids and separation, crowd-vs-horde contacts, MultiMesh presenter, per-tick budgets.
- `references/spatial-partitioning.md`: `SpatialGrid` (counting-sort rebuild, radius, nearest, densest), targeting and overkill avoidance, projectiles (DIRECT swept, LOBBED), shield blocking, gate triggers.
- `references/combat-systems.md`: damage types and resistances, `DamageQueue` and `CombatResolver`, status effects and stacking policies, `StatBlock` (flat/increased/more), boons, hero abilities.
- `references/ai-and-bosses.md`: horde behaviors per enemy, cultist conversion, data-driven boss HFSM (`BossBrain`), telegraph rules, per-boss notes.
- `references/procedural-generation.md`: chunk authoring and baking, seeded assembly, threat-budget wave spending, gate placement rules, counter guarantee, validation, daily and endless.
- `references/architecture-and-tools.md`: sim/presentation split, `SimEvents`, folder layout, event-driven UI, data-driven content, versioned saves with migration, debug console, overlay, tuning without rebuilding.
- `references/performance.md`: profiling workflow, mobile frame budget, GDScript cost model, allocation avoidance table, float vs fixed-point, thermal.
- `references/testing-simulation.md`: GUT/gdUnit4, unit and property tests, scenario tests, determinism and golden seeds, headless bot balance runner, performance regression.

## Sources
- Robert Nystrom, *Game Programming Patterns* (free online): https://gameprogrammingpatterns.com/contents.html
- Glenn Fiedler, "Fix Your Timestep!": https://gafferongames.com/post/fix_your_timestep/
- Glenn Fiedler, "Floating Point Determinism": https://gafferongames.com/post/floating_point_determinism/
- Craig Reynolds, Boids: https://www.red3d.com/cwr/boids/
- Richard Fabian, *Data-Oriented Design*: https://www.dataorienteddesign.com/dodbook/
- Godot docs, Optimization using MultiMeshes: https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- Godot docs, RandomNumberGenerator: https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html
- Godot docs, GDScript static typing: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
- Godot docs, Physics interpolation: https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_introduction.html
- GUT command line: https://gut.readthedocs.io/en/latest/Command-Line.html
- gdUnit4: https://github.com/MikeSchulze/gdUnit4
- Path of Exile wiki, Increase (increased vs more stacking): https://pathofexile.gamepedia.com/Increase
