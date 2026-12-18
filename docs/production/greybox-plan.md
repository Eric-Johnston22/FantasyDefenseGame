# M2 Greybox "Find the Fun" — Plan v2 (2026-12-17, siege)

> **v2 (2026-12-17):** the game pivoted from a gate runner to a siege roguelite (D13-D21 in
> `docs/decisions.md`). Scope, proofs and the open tasks below are rewritten for the siege; done
> rows keep their original text as history. The runner run stays in the repo, parked.

**Goal:** prove the core loop is fun with capsules on PC before any art, device or meta work.
**Timebox:** 16 work weeks = **~160 user hours** (at ~10 focus h/week). Review target **2027-04-19** (optimistic 2027-03-29; one extension of max +4 weeks -> 2027-05-17). Scope is the variable, not the date.
**Plan total:** 168 h above the line -> already ~8 h over; **G26 is pre-cut** unless we are ahead at week 8.

## Scope

| IN | OUT (explicitly not doing) |
|---|---|
| PC build, portrait window, mouse drag = one finger | Android/iOS builds (except the optional perf spike G03b) |
| Capsule/box placeholder shapes, flat colors, placeholder SFX | Blender, final art, VAT, animation, music |
| Units: Militia, Archers, Knights (promotion), Hero (on the keep) | Magic row (hero's Meteor covers AoE), other unit types |
| Enemies: goblins, kobolds (grappling hooks), skeletons, trolls, ogres; engines: ram, siege tower, catapult | Harpies, cultists, shield walls, more engines |
| Siege: 3 wall rings, sections with companies + courtyard reserve, towers on wall slots, card draft, vanguard (orders, Glory, retreat), Brace / Volley / Charge, Fire rune | Gates and the runner mode (parked, D13), other runes (holy, frost) |
| 6 **handmade** waves as data + a boss wave (Troll Chieftain) | Procedural waves, daily/endless modes, Hydra, meta unlocks |
| One hero, one ability (Meteor) | Second ability, hero roster |
| Restart/Retry + results screen, debug overlay, metrics log | Menus, settings, save, meta, Armory, monetization, onboarding text |

## The five proofs (exit = all pass in 2 consecutive rounds of 5–6 testers)

| # | Proof | Pass evidence |
|---|---|---|
| P1 | The siege reads at a glance | After a run >= 4 of 5 testers describe a breach correctly (which section, how they got in, who plugged it) |
| P2 | Draft and vanguard choices are decisions, not reflexes | No card picked > 85% when offered; retreat timing varies by run; testers explain why they retreated when they did |
| P3 | The crowd clash pays off | `WOW` reactions at clashes and breaches; >= 3 of 5 name a clash, a breach or an engine as best moment |
| P4 | One full run loop holds up | 6 waves + boss in 5–8 min; >= 60% Retry within 10 s; median >= 3 voluntary runs |
| P5 | Counter-play is legible | After 2–3 runs >= 70% can say what beats rams, siege towers, catapults, trolls and skeletons, no tutorial text |

P2 or P5 failing in 2 rounds -> pivot discussion, not more polish. Art will not fix it.

## Code layout (canonical, godot-engine skill)

Sim = `res://core/` (pure RefCounted, no Node/`get_tree`/`Input`/`$`, 30 Hz fixed tick, seeded RNG). Presentation = `res://features/*` (reads sim, interpolates, writes MultiMesh, drains `SimEvents`). Data = `res://data/defs/*.gd` + `res://data/**.tres`. Also `autoload/`, `ui/`, `shaders/`, `tools/`, `tests/`. `core/` never imports `features/` or `ui/` (CI grep).

## Build order (tasks ~2–8 h; Est = user hours incl. briefing/reviewing agent work)

Status: `todo / doing / done / cut`. Record **Actual h** — it calibrates every later estimate.

| ID | Task | Owner | Est h | Depends | Status | Actual h |
|---|---|---|---|---|---|---|
| **A. Foundation (M1)** | | | | | | |
| G01 | Git repo + `.gitignore`, Godot 4.8 project, Mobile renderer, portrait window, canonical folder skeleton | godot-engineer | 3 | — | done | ~0.2 (agent-built, `game/`) |
| G02 | Test framework (GUT or gdUnit4) + headless test script + `core/` purity grep | godot-engineer | 3 | G01 | done | ~0.2 (GUT 9.7.1; `scripts/run-tests.ps1`) |
| G03 | **T4 crowd spike:** SoA move + MultiMesh capsules at 150/300/500 units, PC frame times | godot-engineer | 6 | G01 | done | ~0.3 (agent-built; results `docs/production/spikes/crowd-spike.md`) |
| G03b | Same spike exported to a mid-range Android phone (only if a phone is available) | godot-engineer | 3 | G03 | todo | |
| G04 | Agree project goals; start hours log; start tester contact list | user + production-lead | 2 | — | todo | |
| **B. Primary ring: steer + gates + clash** | | | | | | |
| G05 | `GameSim` + `SimDriver` (30 Hz, interpolation), `SeededRng`, `InputCommand`, determinism test | gameplay-programmer | 6 | G02 | done | ~0.5 (agent-built; 42 tests; run scene `features/level/run.tscn`) |
| G06 | Data defs (`UnitDef`, `EnemyDef`, `GateDef`, `BoonDef`, `AbilityDef`, `SegmentDef`) + greybox `.tres` from tuning tables | gameplay-programmer (game-designer reviews) | 5 | G05 | done | ~0.3 (21 .tres in `game/data/`, `RunDef.validate()`, 17 tests; designer review of placeholder distances in G18) |
| G07 | `Warband` SoA + formation rows (front/mid) + steering spring; `CrowdPresenter` MultiMesh capsules per type | gameplay-programmer | 7 | G06 | done | ~0.4 (`core/warband.gd`, `features/warband/crowd_presenter.gd`, debug army keys 1-5 in run scene; 16 tests) |
| G08 | Portrait camera framing + mouse-drag steer via `InputCommand` (touch-ready) | godot-engineer | 4 | G07 | done | ~0.3 (`features/level/run_camera.gd` solves framing; `steer_input.gd` relative drag + A/D; 15 tests. Note: render cap 150/type hides rear rows above that) |
| G09 | Debug overlay + console: FPS, unit counts, time scale, spawn N, jump to segment, god mode | godot-engineer | 5 | G07 | done | ~0.3 (debug builds only. `ui/debug/debug_overlay.gd` (F3, bottom-left, 4 Hz): fps/frame ms, sim ms per tick avg+worst (`SimDriver.take_timing`, also Debugger > Monitors `sim/tick_ms`), time scale, seed/tick/segment, crowds vs capacity, DQ overflow, kills/losses/collapses/regen/escaped. `ui/debug/debug_console.gd` (backtick): help, ts, pause, step, god, spawn, army, jump, clear, rune, restart [seed]. Keys: P pause, . single tick, [ ] speed. Sim hooks `GameSim.debug_*` + `CombatSystem.god_mode`; `sim.debug_used` flags runs that won't match their replay. Overlay starts visible: press F3 before playtests; 9 tests) |
| G10 | Gate ops (add, multiply, cursed, promote 3:1, Fire rune flag) + crossing; gate view with large labels/icons | gameplay-programmer | 7 | G07 | done | ~0.4 (`core/gate_track.gd`, `GameSim.apply_gate`, `features/gates/gate_presenter.gd` + rune portal shader; hero lane picks; interim cursed shooting = ranged DPS in range while in that lane, G12 replaces; 13 tests) |
| G11 | Readability materials: gate color code (gain / cursed / transform / rune), team tint + hit flash via `INSTANCE_CUSTOM` per crowd data contract | shader-artist | 4 | G07 | done | ~0.4 (gate colour code backed by shape: gain blue + up chevron, loss crimson + jagged membrane + down chevron, promotion gold + up arrow, rune = `RuneDef.tint` + diamond glyph (`GatePresenter.Kind`); long number words shrink to fit (KNIGHTS); team palette per the readability doc: army cool (Militia steel blue, Knights silver, Archers green = ranged band, hero gold), enemies warm/dark (goblin red, skeleton bone, troll violet); Burning = shader flames carried in `COLOR.a` (1 - burn), glow under the hit flash and tongues over it, fades over the last 0.5 s (contract updated in game-shaders SKILL.md + both crowd_unit copies). A test keeps team and gate colours >= 0.3 apart; it caught cursed red vs Fire orange. Hit flash itself unchanged; 7 tests) |
| G12 | `Horde` SoA + `SpatialGrid` + contacts + melee via `DamageQueue`/`CombatResolver`; goblins | gameplay-programmer | 7 | G07 | done | ~0.5 (`core/horde.gd`, `spatial_grid.gd`, `damage_queue.gd`, `combat_system.gd` (resolver inside), `encounter_track.gd`; encounters spawn 90 m ahead as idle blobs, wake at 18 m; melee soldiers charge on a 6 m leash, enemies switch to whoever blocks them; run brakes to 35% while enemies are on the army; outrun enemies leave 30 m behind; horde drawn by the shared `CrowdPresenter` with hit flash + shrink-out; archers don't attack until G14; 150 v 150 tick ~1 ms; 15 tests) |
| G13a | **Playtest pivot (user self-test 2026-12-13, D11): defense layout.** Army holds a line at its keep; 3 lanes (gates left/right, horde middle); gates slide in on the run timeline; waves spawn 42 m ahead in the middle lane, march, swing out at 18 m | gameplay-programmer | — | G12 | done | ~0.5 (`GameSim.distance` is now a timeline, `anchor_z` stays 0, clash brake removed; `GateTrack.lane_of` (middle lane = MISSED, `gate_missed` event); `EncounterTrack` releases waves at their distance (`lane_x` ignored); `Horde.step` marches unwoken waves; melee leash 6 -> 2.5 m (the line holds); road 18 m, steer limit 6 m; static road + lane lines + greybox keep that steps back as the army deepens; camera fixed on the road centre, frames `view_ahead_m` 34 m + army + keep. Feel: a wave takes ~12 s from appearing to contact (goblins), likely too slow -> G13. 158 tests) |
| G13b | **Player inputs (D12, 2026-12-14):** hero gun, gates grow when shot, Brace / Charge | gameplay-programmer | — | G13a | done | ~0.6 (hero `UnitDef` "Hero gun": 5 bolts/s, 6 dmg, 40 m/s, 36 m, straight down its lane, gold flat bolts; bolts hit the first enemy or a gate plane (swept against the gate's own movement: a fixed fire rhythm otherwise slipped every bolt through the same gap). `GateTrack.add_hit`: every `gate_hits_per_point` (2) bolts +1 on a +N gate up to max(5, N), -1 off a -N gate; a cursed gate at 0 flips into `flip_to` and keeps growing; x / promote / rune gates don't grow; labels pop as they grow. `flip_damage` and the interim archer-DPS flip are gone (G24 is covered). Brace (hold; Shift/S/Down): melee soldiers stay in their slots, take and deal x0.5. Charge (tap; Space/W/Up; 6 s cooldown): each melee soldier hits the nearest enemy within 3 m for 3x and knocks back everything it reaches (big enemies barely budge), then the line lunges 1.5 m. `InputCommand.brace` + `ABILITY_CHARGE`; `CommandLog` format 2 records brace per tick (format 1 still loads). `ui/hud/stance_buttons.gd` 220x150 buttons in the bottom corners. 171 tests) |
| G13c | **Siege pivot (D13, 2026-12-16):** waves + draft replace the gate timeline; wall rings, fall back, keep loss; build spots + towers; 8 cards; siege view + draft UI | gameplay-programmer | — | G13b | done | ~1 (`docs/siege-design.md`. `core/wave_director.gd` BUILD -> PREP 2 s -> FIGHT -> next draft, seeded deal of distinct weighted cards (`STREAM_CARDS` 7; no build cards when every spot is taken), waves of lane parts with delays. `core/fortress.gd` rings 400/500/600 HP 14 m apart, 6 build spots just off the road, Masons. Enemies march on the standing wall and only fight soldiers within 4 m (`enemy_block_range`); wall hits at their attack rate; the army holds 1.5 m in front of the standing ring and walks back at 8 m/s when it falls. Towers: nearest enemy in range, lead aim, rune applies. `InputCommand.build` (slot + spot), `CommandLog` format 3. Data by `tools/build_siege_data.gd` -> `data/towers`, `data/cards`, `runs/siege_run.tres` (6 waves); `run.tscn` boots it. `FortressPresenter` walls (tint by HP, shake on hit, rubble), spots glow + numbers while placing, greybox towers; `ui/hud/draft_panel.gd` card buttons, tap a spot for build cards; HUD wave/phase/wall HP; win/lose banners. Bot check over 6 seeds: soldiers-first 6/6, towers-first 5/6, Masons-first 2/6. 186 tests) |
| G13d | **Siege playtest 1 fixes (2026-12-16):** bigger hordes that arrive sooner, hero on the keep | gameplay-programmer | — | G13c | done | ~0.3 (hordes 1.5x, walls 800/1000/1200, rings 9 m apart, spawn 30 m ahead of the standing wall, march x1.35; hero stands on the keep's wall walk in the army's lane (`Warband.hero_offset`), gun range 56 m in a siege, drawn lifted onto the wall (`CrowdPresenter.set_lift`); camera frames keep -> spawn line; keep = tall corner towers so the hero shows; starting army 24 Militia + 8 Archers; Muster +24, Company +12, Barracks +8; Archer Tower 4/s x 10, Ballista 0.8/s x 80. Bots: soldiers 6/6, towers 5/6, Masons 2/6, first card 2/6. 189 tests) |
| G13e | **Autochess siege (D14, 2026-12-17):** lane squads + deploy window, tap abilities, hero holds fire until the keep | gameplay-programmer | — | G13d | done | ~0.5 (`Warband.lane` + `_rebuild_lanes` (one formation per lane, max 6 cols, back ranks aligned), `move_group`; `InputCommand` orders in `build`: pick / `move_value` / `READY`; `ABILITY_BRACE` 2 (4 s, 10 s cd), `ABILITY_VOLLEY` 3 (3 s at 3x rate, 12 s cd); deploy window `build_prep_s` 10 s; soldier cards take a lane, Barracks remembers its lane; hero `hero_gun_on` only when the keep is standing, aims at the nearest enemy, `hero_joins` event. View: `SquadBanners` (banners, lane glow, tap squad -> tap lane), FIGHT! button with countdown, next-wave preview in the draft, `StanceButtons` siege mode (three taps with timers). Bots over 6 seeds: lane-aware placement 4/6, all-middle 1/6 (no abilities, no moves). 195 tests) |
| G13f | **One wide road (D15, 2026-12-17):** no lanes or squads; the line widens with the army | gameplay-programmer | — | G13e | done | ~0.2 (lane squads, moves, deploy window, `SquadBanners` and lane picking removed; `Warband.wide_cols` / `line_rows`: each band a line `siege_line_rows` (2) deep, `ceil(n / 2)` columns up to 18 (the road), then deeper; 2 s pause before a wave (READY skips); runner-only lane lines; wave parts enter on the road's left / centre / right third. Bots over 6 seeds: towers first 5/6, soldiers first 3/6, Masons 1/6, first card 1/6 (no abilities). 195 tests) |
| G13g | **Towers on the walls:** 3 slots per wall (left, gatehouse, right; keep 2), towers fall with their wall, gatehouses drawn, walls 16 m apart, camera frames the standing wall's field and the wall behind | gameplay-programmer | — | G13f | done | ~0.2 (`Fortress.spot_ring` / `spot_alive`; tower range 24 / 34 m; road extended. Bots, 6 seeds, no abilities: soldiers first 3/6, towers first 1/6, first card 0/6, harder than D15 as asked; tuning waits for the vanguard (G13h). 197 tests) |
| G13h | **Vanguard:** 3 orders per run (soldier / Knights' Hall cards; Barracks out), Glory per wave held (1: towers +10%, 3: walls +20%, 5: hero 2x), Sound the Retreat (tap twice; archers shoot from the wall walk, the rest add wall HP; drawn on the wall); Brace / Charge only while the vanguard holds | gameplay-programmer | — | G13g | done | ~0.3 (bots: no strategy above 4/6; retreat timing matters. 204 tests) |
| G13i | **Wall defence step 1 (D17):** wall sections with companies (melee on the walk, archers), zones (field / walk / courtyard), ladders for goblins and skeletons, archers to the courtyard when scaled, lobbed fire with misses and a dead zone, the courtyard reserve guards the gate and plugs breaches, the retreat joins the defence | gameplay-programmer | — | G13h | done | ~0.5 (211 tests; bots win 5-6/6: too easy, tune after steps 2-3) |
| G13i2 | **Playtest 3 fixes:** melee wait in the courtyard until their section is scaled; camera shows only the standing wall, its courtyard and the field; hordes spawn in the middle as wide as they are big; hordes about 2.2x (to 220 a wave) with the army, cards and garrisons scaled to match; Horde capacity 1200, Warband 500 | gameplay-programmer | — | G13i | done | ~0.3 (212 tests; bots: soldiers 5/6, towers 0/6, towers + early retreat 6/6, first card 1/6) |
| G13j | **Wall defence step 2 (D21):** battering ram (gate only), siege towers (dock, one-at-a-time bridge onto the walk for every enemy), engine armor and Burning x15, gate crowd cap 5 | gameplay-programmer | — | G13i | done | ~0.4 (216 tests; bots: holding the vanguard to the end 0-1/6, retreating in time 5-6/6) |
| G13k | **Wall defence step 3 (D22):** kobolds with grappling hooks, ogres (4x vs walls), catapults (stand off 22 m, visible rocks, splash on the walk), engines abandoned once their horde is dead; difficulty pass | gameplay-programmer, game-designer | — | G13j | done | ~0.5 (220 tests; bots: never retreating 0/6, retreating in time 3-4/6; avg tick 1 ms, worst 2.2 ms) |
| G13l | **Stat system phase 1 (D25):** attack types (Normal, Pierce, Siege) x armor types (Light, Medium, Heavy, Fortified, Hero), % armor with diminishing returns, data re-based; ogres / rams / catapults are Siege (x2 vs walls), the ballista is Siege and hunts Heavy + Fortified | gameplay-programmer | — | G13k | done | ~0.4 (`DamageTable`, `RunConfig.damage_table`; table applied at the push, armor at the resolve; retired `wall_mult`, `prefers_big`, `big_damage_mult`, `Horde.is_big`, flat armor. 227 tests; bots unchanged: every policy loses by wave 3-4. Next phases: elements (Fire / Ice / Holy x natures), targets / splash / acquisition, element cards, damage ranges + icons) |
| G13m | **Stat system phase 2 (D25):** natures (Living, Brute, Undead, Wooden, Stone; later Fire-born, Frost-born, Demon), element table (Fire / Holy / Frost x nature, ignores armor), Burning through it (engines 20/s, trolls 3/s), Holy keeps skeletons down (6 s window; was Fire), Chilled (-40% move and attack, 3 s; kobolds 2x, undead 0.5x), pale-blue chill tint | gameplay-programmer | — | G13l | done | ~0.3 (retired `burn_mult`; rune payload is `status_amt` / `status_s` read by element. 234 tests; bots unchanged from phase 1. No Frost or Holy source in the draft yet: phase 4 cards) |
| G13n | **Balance pass 1 (D27):** baseline, one-lever sweep, packages; ladders 3 s, walls 1500/1900/2300, skeleton / troll / ogre softened, towers 20 / 120, gate cap fixed | game-designer, gameplay-programmer | — | G25, G26 | done | ~0.5 (`docs/balance/2026-12-18-pass1.md`: smart bot 3/8 wins, reaches the last wave 7/8; floor bot 0/8. 235 tests) |
| G13 | Siege feel pass; **primary-ring toy test** (3 people, informal) | game-designer | 4 | G13k | todo | v2: first look at wave approach time, whether wall sections / breaches / engines read, the camera, the retreat moment |
| **C. Secondary ring** | | | | | | |
| G14 | Archers: targeting + DIRECT projectiles; Burning status; Fire rune applies burn | gameplay-programmer | 7 | G12 | done | ~0.4 (`core/projectiles.gd` swept segment-vs-circle hits; archers pick the nearest enemy not already doomed by arrows in flight and lead it; arrows 24 m/s (`UnitDef.projectile_speed`); runes add element + Burning to their role's hits (melee too); Burning = refresh, strongest wins, FIRE DoT per tick; `ProjectilePresenter` oversized arcing sticks, white / orange; burn tint is weak under hit flashes, G11 should add a proper burn look; cursed gates still use the interim DPS rule until G24; 90+60 v 150 tick 0.64 ms; 10 tests) |
| G15 | Skeleton reassembly + troll regen with fire suppression; distinct enemy silhouettes/colors | gameplay-programmer | 5 | G14 | done | ~0.4 (`Horde.UState.DOWN` bone piles: skeletons at 0 HP roll 75% (COMBAT stream) to collapse, rise after 2 s at full HP, max 2; no roll if burning or killed by a `countered_by` element; piles aren't targets and keep their group uncleared. Regen in the status phase, blocked `regen_suppress_s` after any countering hit (Burning DoT ticks count: off while burning + 4 s). Troll cleave hits 2 more within 2 m. Looks: `EnemyDef.body` silhouettes (goblin squat red capsule, skeleton tall pale-blue box, troll violet top-heavy cylinder), piles drawn flat + dimmed, rise stretches up 0.4 s. Probe seeds 7/11/23, 1200 m: right-only 36-45 collapses, 163-207 HP regen, army 136-141; Fire path 0-3 collapses, 5-32 regen, 4-8 fewer lost, but army 93-98 because it skips +20/+30 Militia: Fire is a counter but not yet worth its gate (G13 tuning). Piles hide under the melee crowd: rise/dust cue in G16; 10 tests) |
| G16 | Siege juice: death puffs, rock impacts, wall-hit crumble + light shake (never during telegraphs), breach / section-scaled cues, placeholder SFX | godot-engineer | 4 | G13k | todo | v2 (was: gate-pass flash, count pop) |
| G17 | Hero + Meteor (tap button >= 64 pt, burn), auto-cast toggle | gameplay-programmer | 6 | G14 | todo | v2: the hero stands on the keep and fires once the keep is the standing wall; Meteor works on any ring (a reason to keep the hero alive); its button needs a spot beside Brace / Volley / Charge |
| **D. Run loop + tertiary ring** | | | | | | |
| G18 | Waves v4 + threat preview: the next wave's threats (engines, trolls, kobolds) named on the draft panel so the pick is informed | game-designer | 4 | G13k | todo | v2 (was: author 3 runner segments) |
| G19 | Wave runner | gameplay-programmer | — | — | done | v2: done as `WaveDirector` + `RunDef.waves` (G13c); runner segments parked |
| G20 | Boon checkpoint | — | — | — | **cut** | v2: the card draft and Glory thresholds fill this role (D13, D16) |
| G21 | Troll Chieftain boss wave (wave 7): `BossBrain` 2 phases, slam with a 1.0 s telegraph on a wall section (kills defenders on the walk), stuck-club weak window, add spawns | gameplay-programmer | 7 | G15 | todo | v2 (was: a boss at the end of the road) |
| G22 | Telegraph decal on a wall section / courtyard (readable over crowds, no overdraw blowout) | shader-artist | 3 | G21 | todo | |
| G23 | Run flow + HUD: start -> waves -> boss -> results (cause, waves held, Glory, vanguard fate, walls lost) -> Retry | godot-engineer | 5 | G18 | todo | v2 |
| G24 | Cursed gate flips positive after damage threshold (shootable) | gameplay-programmer | 3 | G14 | done | in G13b (hero bolts shoot it up to 0, then it flips) |
| G25 | Metrics logger: siege events (picks, retreat wave, breaches, ring falls, engines killed, cause of loss) -> JSONL/CSV per run + spreadsheet template | gameplay-programmer | 4 | G23 | done | 2026-12-18: `core/sim_metrics.gd` (damage dealt / taken / to walls by source, target and wave; kills, deaths, regen, reassembly, spawns; peaks; abilities; snapshots at wave start / end, ring falls, retreat; the whole event timeline). Every packet carries `who`. Not in the state hash |
| G26 | Headless bot runner: the ad-hoc balance bots as a tool (draft policies x retreat timing x seeds, one table) | gameplay-programmer | 2 | — | done | 2026-12-18: `tools/bot_runner.gd` (policies smart / towers / soldiers / fire / first; abilities and retreat; `--tweak` for one-batch data changes) -> `metrics/<tag>/` JSON per run, runs / dealt / taken / walls / enemies CSV, report.md |
| **E. Validate** | | | | | | |
| G27 | Self-play tuning: 10 consecutive runs, fix top 3 issues | game-designer | 5 | G23 | todo | |
| G28 | Playtest round 1: prep, 5–6 sessions, analysis, report | user + production-lead | 10 | G27 | todo | |
| G29 | Fix round from R1 (budget, prioritized by severity x frequency) | per issue | 10 | G28 | todo | |
| G30 | Playtest round 2 (fresh testers for P1/P5; returning OK for P2 depth) | user + production-lead | 10 | G29 | todo | |
| G31 | Milestone review + mini-postmortem + re-baseline `milestones.md` from actual hours | production-lead | 3 | G30 | todo | |

Totals (v1, runner): A 17, B 49, C 22, D 42 (37 without G26), E 38 -> ~163 h vs 160 h timebox. v2 re-baselines at the milestone review (G31) from actual hours: the siege pivot replaced D's segment / boon work (−15 h) and added the G13a–k siege tasks.
Checkpoint: primary ring (G05–G13) done by ~2027-02-22. If not, cut from the greybox cut list in `risks-and-cuts.md`.

## Greybox tuning targets (all "greybox, tune later" — from game-designer)

> v2: the tables below are the runner's v1 targets, kept as history. Live siege numbers (army,
> waves, cards, wall companies, engines) are in `docs/siege-design.md`; the bots' win rates per
> strategy are in `docs/devlog.md`.

**Army** — start 10 Militia + 4 Archers + Hero. The army holds its line at the keep (D11) and shifts sideways with spring smoothing.

| Unit | HP | Dmg | Rate/s | Range m | Row | Note |
|---|---|---|---|---|---|---|
| Militia | 20 | 4 | 1.0 | 1.5 | Front | Cheap mass |
| Archer | 10 | 6 | 1.0 | 12 | Mid | Fires before contact; carries Fire rune (Burning 4 s, 2 dmg/s, no stack, suppresses regen/reassembly) |
| Knight (3 Militia -> 1) | 90 | 14 | 1.0 | 1.5 | Front | ~1.3x the 3 Militia it replaces |
| Hero | 300 | 20 | 1.0 | 3 | Front centre | Loss = army reaches 0 (provisional) |

**Enemies**

| Enemy | HP | Dmg / rate | Rule | Counts |
|---|---|---|---|---|
| Goblin | 8 | 3 / 1.0 | none (count check) | seg1 20+25, seg2 15, seg3 40 |
| Skeleton | 30 | 5 / 1.0 | Reassembles after 2.0 s, 75% chance, max 2; none if burning/fire-killed (dust burst) | seg2 12+8, seg3 10 |
| Troll | 400 | 25 / 0.5, cleave 3 in 2 m arc | Regen 20 HP/s, off for 4 s after any fire hit | seg2 1, seg3 3+1 |
| Troll Chieftain | 13,500 | Slam 60, lane-third, 1.0 s telegraph | Regen 65 HP/s unless burning. P2 (<50%): alternating slams, 8 goblins / 15 s, roar doubles regen 5 s unless burning | ~60 s w/ fire, ~84 s without |

**Gates** (left | right; **bold** = trap pair where the bigger number is wrong). Caps: max one multiplier per row, max x2 (x1.5 role-specific), never two all-unit multiplier rows in a row. Cursed: -8 / -12 / -20 by segment.

| Seg | Row 1 | Row 2 | Row 3 |
|---|---|---|---|
| 1 (arrive 14) | +10 Militia \| +5 Archers | **x2 \| +20 Militia** (crossover 20; arrive 19–24) | -8 cursed (flips at 80 dmg) \| +6 Archers |
| 2 (preview: skeletons, troll) | **+Fire to arrows \| +20 Militia** | Militia -> Knights \| x2 Archers | -12 cursed (flips at 150 dmg) \| +12 Militia |
| 3 (preview: 3 trolls, boss) | **+Fire to arrows \| +30 Militia** | x1.5 \| +30 (crossover 60) | **x2 Militia \| x1.5 Archers** (slam punishes Militia clumps) |

**Pacing**

| Parameter | Value |
|---|---|
| Timeline speed / preview | 8 m/s (gates slide in at this speed); 34 m of road on screen, ~4 s of gate preview |
| Segment | ~50 s (400 m), 3 gate rows, 2 encounters |
| Boon | After seg 2 (provisional), 10 s pause, 3 of 6 |
| Boss | 45–75 s, target 60 s |
| Run total | ~3:45–4:15 |
| Army at seg 1 / 2 / 3 end | good 45 / 80 / 110; poor 22 / 35 / 40 (ratio <= 4x) |
| Peak on screen | <= 120 allies + <= 60 enemies; render cap 150 per side |

**Boons:** Kindling (burning enemies take +50%), Ember Blades (Militia attacks ignite), Piercing Volley (arrows pierce 1), Iron Line (Knights -40% slam/cleave dmg), Rally Horn (add gates +50%), Wildfire (Meteor CD -30%, radius +2 m).
**Meteor:** tap, 0.4 s cast, 6 m radius 15 m ahead in hero's lane, 60 dmg + Burning 4 s, CD 20 s; auto-cast on densest cluster, 10–25% weaker than manual.
**Win targets:** run 1 reach boss 70%, win 30–45%; run 3 reach boss 90%, win 60–75%. (v2: same targets for the siege; "boss" = the wave 7 Troll Chieftain.)

**Knobs most likely to move after round 1:** steering spring/gate width (P1 < 90%); troll regen + skeleton reassembly (fire pick < 40% or > 90%); run speed + preview distance ("didn't see it"); boss HP/regen (outside 45–75 s, or fire vs no-fire win gap > 30 pts); encounter counts (clash bland, or poor runs die in seg 1).

## Definition of done

**Per task:** runs in the PC build from main; typed GDScript, no new warnings/errors; `core/` purity grep and tests pass; numbers live in `.tres`, not code; player-facing tasks played once by someone other than the implementing agent (the user counts); actual hours logged.

**Milestone (M2):**
- [ ] One full siege (6 waves + boss wave) playable start to Retry, 5–8 min, PC 60 fps at peak counts (~250 enemies + ~300 soldiers)
- [ ] Determinism test passes; metrics file written for every run
- [x] Debug tools work (spawn, jump, god mode, time scale, overlay)
- [ ] 2 playtest reports, both rounds pass all 5 proofs (or a written pivot/extend decision)
- [ ] T4 spike numbers recorded (PC; device if available)
- [ ] Milestone review written with go / extend / pivot / cancel; calendar re-baselined from actual hours
