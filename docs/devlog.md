# Development log

Breadcrumbs through the dev cycle: one entry per working step, oldest first. Each says what
changed, why (feedback or decision), what we measured, and the commit. Decisions themselves live in
[decisions.md](decisions.md); task status in [production/greybox-plan.md](production/greybox-plan.md).

**Add an entry** at every commit that changes the game or the plan: date, title, what, why,
results (tests, bot runs, playtest notes), commit, and what's next or open. Keep each entry short.

Entries before 2026-12-17 were reconstructed from commit history and the plan.

---

## 2026-12-13: Setup and the greybox foundations
- **What:** project set up (skills, agents, plan, Godot 4.8 project, crowd spike) b8c1b90; GUT
  tests and the runner script 10e9c18; the deterministic sim core (30 Hz tick, seeded RNG,
  commands, replay) d2eb571; data definitions and greybox content 736c75b.
- **Then the run itself:** warband crowd and MultiMesh rendering 8145814; portrait camera and drag
  steering 3de294d; gates 368fc11; hordes and melee 0250f4c; archers, arrows, Burning and the Fire
  rune 910baa5; skeleton reassembly, troll regen and cleave c9d8f2f; debug overlay and console
  8b9dca0; gate colours and icons cb1cd5c.

## 2026-12-13: First self-playtest, switch to defense (D11)
- **Why:** outrunning the horde felt wrong; the army should hold a line in front of its keep.
- **What:** three lanes, gates down the sides, waves down the middle. Commit 6a0939c.

## 2026-12-14: Hero gun, growing gates, Brace / Charge (D12)
- **What:** the hero auto-fires down its lane; shot gates grow; melee buttons Brace (hold) and
  Charge (tap). Command log format 2. Commit 619bebc.

## 2026-12-16: Pivot to a siege roguelite (D13)
- **Why:** the loop needed more decisions; the user picked the recommended direction ("A+C+D").
- **What:** waves, three wall rings, towers on build spots, a draft of 1 of 3 cards between waves.
  The runner stays in the repo. Commit dd1b023.

## 2026-12-16: Siege playtest 1
- **Feedback:** "Enemy hordes should be bigger. They move a little slow or maybe spawn too far
  back"; put the hero at the final tier.
- **What:** hordes 1.5x, waves spawn 30 m ahead and march 1.35x; the hero stands on the keep;
  bigger army and stronger cards. 189 tests; bots: soldiers 6/6, towers 5/6. Commit 82f18b5.
- **Also:** art-style question (pixel vs 3D) researched, left open (D18).

## 2026-12-17: Autochess siege (D14)
- **Feedback:** the hero shouldn't fire until the horde reaches the keep; make it autochess with a
  few activated abilities.
- **What:** lane squads with a 10 s deploy window, tap abilities Brace / Volley / Charge, the hero
  holds fire until the keep is the last wall. 195 tests; smart bot 4/6, naive 1/6. Commit abff245.

## 2026-12-17: One wide road (D15)
- **Feedback:** drop the lanes; one large road where a bigger army spreads to fill it.
- **What:** squads, moves and the deploy window removed; each band is a 2-deep line widening to
  18 columns, then deepening. 195 tests; bots: towers 5/6, soldiers 3/6. Commit 444ceb2.

## 2026-12-17: Towers on the walls (D16, part 1)
- **Feedback:** "Seems to work well. The game is too easy though"; towers belong on the walls, 3 per
  wall with a gatehouse in the middle, more distance between walls.
- **What:** 3 slots per wall (keep 2), towers fall with their wall, gatehouses drawn, walls 16 m
  apart, camera frames the standing wall and the one behind. 197 tests; bots: towers first fell to
  1/6 (harder, as asked). Commit 557d34b.

## 2026-12-17: The vanguard (D16, part 2)
- **What:** 3 vanguard orders per run (Barracks out of the draft), Glory thresholds (1 towers +10%,
  3 walls +20%, 5 hero 2x), Sound the Retreat (tap twice) garrisoning the wall; Brace / Charge
  need the vanguard. 204 tests; bots: no strategy above 4/6, retreat timing matters.
  Commit 135b043.

## 2026-12-17: Wall defence, step 1 (D17)
- **Feedback:** companies on each wall section; ladders, hooks, siege towers, rams, catapults,
  monsters; archers on the wall until it is scaled, then indirect fire from the courtyard with
  misses and a dead zone; the courtyard reserve guards the gate and plugs breaches.
- **What:** `WallDefense` (sections, scaled state, posts, reserve split); defenders are real
  soldiers with posts (wall, archer, reserve) beside the vanguard; zones (field / walk / courtyard)
  gate who can fight whom; goblins and skeletons carry ladders and climb (1.5 s), cross the walk
  and batter the gate from inside; courtyard archers lob arrows (KIND_LOB, 60% on target, 5 m dead
  zone, +10 m reach); the retreat sends archers to the companies and the rest to the reserve
  (replacing the abstract garrison); units on the walk drawn at wall height, climbers rise on
  ladders, lobbed arrows arc high.
- **Results:** 211 tests (7 new). Bots win 5-6/6 even with small garrisons (3 melee + 2 archers per
  section, reserve 4): too easy; wall archers shred the open approach. Tuning waits for the siege
  engines (steps 2-3).
- **Also:** started this decision record and devlog (D19).
- **Next:** step 2, battering ram (gate only) and siege towers.

## 2026-12-17: Playtest 3 fixes (D20)
- **Feedback:** melee on the wall only when it is scaled; the camera was too far from the fight;
  hordes still came in on lanes; "a lot more enemy units".
- **What:** melee wait in the courtyard and climb up only while their section is scaled; the camera
  shows the standing wall, its courtyard and the field (the solver now pins the bottom edge to the
  courtyard when the road's width pushes it back, so the spare view goes ahead); hordes spawn as a
  centred block that widens with its size (`EncounterTrack.spawn_block`); hordes about 2.2x, the
  vanguard 60 + 20, soldier cards doubled, companies 6 + 4, reserve 10, and the gate reserve
  stands as a block up to 16 wide; capacities raised (Horde 1200, Warband 500, render caps).
- **Results:** 212 tests (1 new). Worst sim tick 2 ms with about 180 enemies. Bots: 3x hordes lost
  every run, whatever the wall HP; with v3: soldiers 5/6, towers 0/6, towers + retreat after
  wave 2: 6/6, first card 1/6.
- **Next:** playtest, then step 2 (ram on the gate, siege towers).

## 2026-12-17: Wall defence step 2, rams and siege towers (D21)
- **What:** `EnemyDef.siege` (RAM / TOWER), `armor`, `burn_mult`; engines spawn at the front of
  their horde (towers on the left or right section). Rams roll to the gate and batter only it.
  Siege towers dock (`Horde.docked`); nearby enemies cross their bridge onto the walk one every
  0.4 s (`Horde.bridged`); their section counts as scaled. A gate takes hits from at most 5
  enemies inside. Drawn as a wedge (ram) and a tall block (tower); Ballista and Fire Arrows card
  texts name the engines.
- **Tuning:** first cut lost every bot run by wave 4-5. A bridge taking everyone at once let a
  whole horde onto the walk, so it now takes one at a time. A 900 HP ram with armor 9 survived
  three walls, so it is now 700 HP, armor 6, 40 dmg / 2 s.
- **Results:** 216 tests (4 new; the full-siege test now retreats after wave 3). Bots: holding the
  vanguard to the end 0-1/6, retreating after wave 2-3 5-6/6.
- **Open:** should soldier cards reinforce the walls once the vanguard is gone (D21)?
- **Next:** playtest, then step 3 (catapults, ogres, grappling hooks), then the difficulty pass.

## 2026-12-17: Plan v2, and wall defence step 3 (D22)
- **Plan:** `greybox-plan.md` v2 rewrites scope, the five proofs and the open tasks for the siege
  (G19 done as the wave director, G20 cut, G21 boss as a wave-7 Troll Chieftain, G26 un-cut).
- **What:** kobolds (`EnemyDef.hooks`; hooks from 3.5 m, 0.7 s; ropes drawn), ogres
  (`EnemyDef.wall_mult` 4), catapults (`Siege.CATAPULT`: stand off at 22 m; rocks in
  `CombatSystem.rock_*` land on their tick, 50 to the wall and 25 to up to 5 defenders; drawn as
  grey stones on a high arc). Engines abandoned once their wave has nothing else left.
- **Tuning:** first cut lost every bot run (a rock hurt 37 packed defenders; a lone catapult kept
  pounding after its horde died). Fixes: 5 victims a rock, abandonment, wave 6 down to 1 catapult
  and 2 ogres.
- **Results:** 220 tests (4 new). Bots: never retreating 0/6, retreating in time 3-4/6. Avg tick
  1 ms, worst 2.2 ms at ~250 bodies.
- **Open:** D21 (soldier cards to the walls once the vanguard is gone?).
- **Next:** playtest; then G23 (results + Retry), G16 (juice).

## 2026-12-17: D21 settled: keep it harsh
- **Decision:** soldier cards don't reinforce the walls once the vanguard is gone; never
  retreating stays a losing line (bots 0/6), retreating in time wins 3-4/6. No code change.

## 2026-12-17: Hordes doubled; the player is meant to be overwhelmed (D23)
- **Feedback:** "These waves need to be like DOUBLE the size"; "You dont need to double my side.
  The point of this game is to be overwhelmed!"
- **What:** every wave's horde doubled (engines unchanged); army, cards and garrisons untouched.
  The full-siege test now checks a siege plays to an end (won or lost) instead of a win.
- **Results:** 220 tests. Bots lose every run, mostly in waves 3-5. Worst sim tick 6.5 ms,
  up to 335 enemies alive.
- **Next:** playtest. If it's unwinnable for a person too, tune defenses and tools, not army size.

## 2026-12-18: Ballista hunts big enemies; ramparts vs ground (D24)
- **Feedback (playtest):** the ballista should go for engines and big units and hit them harder;
  units on the ramparts and on the ground are separate areas and melee only fights on its own level.
- **What:** `TowerDef.prefers_big` / `big_damage_mult` (ballista: on, x2); shots carry the bonus
  and apply it only if they strike a big enemy (`Horde.is_big`, radius >= 0.75). Melee keep-target
  and swing checks now require the same level (`CombatSystem.same_level`).
- **Results:** 222 tests (new: the ballista hunts an ogre past goblins and hits it for 158; a
  rampart soldier and a ground ogre a step apart never trade blows, on one level they do).

## 2026-12-18: Stat system proposal (D25, proposed)
- **Ask:** research Warcraft 3's unit stats as a baseline; then "Draft the proposal".
- **What:** [stat-system-proposal.md](stat-system-proposal.md): attack x armor table, % armor,
  every unit and enemy mapped with today's numbers vs proposed, phases to build it, open questions.
  No code changed.

## 2026-12-18: Stat proposal rev 2: elements Ice, Fire, Holy
- **Ask:** "add attack types... ice, fire, and holy ... follow fantasy tropes regarding weakness
  and strengths".
- **What:** proposal rev 2. Elemental damage is checked against natures (what a creature is) and
  ignores armor. Fire: wood and trolls. Ice: slows, kobolds cold-blooded. Holy: undead stay dead.
  Element cards proposed. No code changed.

## 2026-12-18: Tone written down (D26)
- **Ask:** "this entire game should follow high fantasy / low fantasy tropes. A little grimdark is
  cool too ;)"; the element tropes of D25 accepted ("Sounds great").
- **What:** "Tone and setting" in the game brief, a line in CLAUDE.md, decision D26. No code changed.

## 2026-12-18: Stat system phase 1: attack x armor types (D25)
- **Ask:** "start phase 1" (after the repo went to GitHub).
- **What:** `DamageTable` (Normal / Pierce / Siege x Light / Medium / Heavy / Fortified / Hero;
  armor = 0.06a / (1 + 0.06a)). The table is applied when a hit is pushed (melee, Charge, arrows,
  lobs, towers, hero bolts, enemy swings, cleave, wall blows, rocks); armor when it resolves, on
  enemies and now soldiers too (knights 3, hero 4). Data re-based as proposed: archers 5 Pierce;
  ogre Siege 60; ram 20 and catapult 25 Siege; engines Fortified 4 / 6; skeleton Medium 1, troll
  Heavy 2, boss Hero 5. Retired `wall_mult`, `prefers_big`, `big_damage_mult`, `Horde.is_big` and
  flat armor.
- **Results:** 227 tests (new `test_damage_table.gd`: every matchup in the proposal). Bots before
  / after, 6 seeds each: everything still loses, by wave 3 (soldiers + early retreat now reach wave
  3-4 instead of 3-5: arrows on wave 3's skeletons are weaker). The hero's Pierce bolt now
  one-shots a goblin (9 on 8 HP).
- **Next:** phase 2, elements (Fire / Ice / Holy x natures).

## 2026-12-18: Stat system phase 2: elements against natures (D25)
- **Ask:** "yes push each commit, then start phase 2". From now on every commit is pushed.
- **What:** `DamageTable.Nature` and `elem_percent` (Fire / Holy / Frost x 8 natures);
  `EnemyDef.nature`, `cold_blooded`; `burn_mult` retired (Fire x Wooden 1000%). Rune payload renamed
  `status_amt` / `status_s` and read by element in `CombatSystem.hit_rune`: Fire = Burning, Frost =
  Chilled (`Horde.chill_t`; `CombatSystem.pace` slows moves and swings 40%), Holy = Smite +
  `Horde.holy_t` (6 s: the dead don't rise). Skeletons are countered by Holy, no longer Fire.
  Burning: engines 30 -> 20/s, trolls 2 -> 3/s. Chilled enemies tinted pale blue.
- **Results:** 234 tests (Holy kill / window / steel-after-Holy, fire no longer stops rising, the
  table, chill durations, slower march and swings, Smite through armor). Bots unchanged from phase 1
  (Fire Arrows bots still lose at wave 3). No Frost or Holy card yet: phase 4.
- **Next:** phase 3 (targets, splash, acquisition range per unit).

## 2026-12-18: Balance metrics, bot runner, gate fix, Frost and Holy cards (G25, G26)
- **Ask:** "Your tests should take the data regarding difficulty (still losing by wave 3) to
  rebalance the game. We can look into every variable. We should log all damage and any other
  metrics that can help us make sense and balance things."
- **What:**
  - `SimMetrics` (core): damage dealt / taken / to walls by source x target x wave, kills, deaths,
    regen, reassembly, spawns, peaks, abilities, snapshots, the event timeline. Every damage
    packet and projectile carries `who`.
  - `tools/bot_runner.gd`: five bot policies (smart counter-picks, uses Brace / Volley / Charge,
    retreats at 30); writes JSON per run, CSV tables and report.md to `metrics/<tag>/`
    (git-ignored); `--tweak` changes data for one batch.
  - Bug found by the metrics: the gate crowd cap counted swings per tick, so dozens battered the
    gate each second. Now 5 at a time. (My first fix broke an if/elif chain and stalled waves; the
    runner's timeouts caught it; fixed, with a test.)
  - Frost Arrows and Blessed Blades cards pulled forward from D25 phase 4: without Holy nothing
    could stop skeletons rising.
- **Results:** 235 tests. Baseline after fixes (6 seeds x 5 bots): 0/30 wins; 15 of 24 runs die in
  wave 3, 8 in wave 4. By the end of wave 3 the vanguard and the garrison are gone; the inner rings
  then fall to a handful of enemies.
- **Next:** a one-lever sensitivity sweep, then tuning rounds.

## 2026-12-18: Balance pass 1 (D27)
- **What:** baseline -> one-lever sweep (11 levers) -> package 1 -> sweep on top -> package 3,
  written into the data. Ladders 3 s; walls 1500 / 1900 / 2300; skeleton 25 HP / 4 dmg / rises 40%
  once; troll 300 HP / regen 5; ogre 30; Archer Tower 20; Ballista 120. The smart bot now puts its
  third tower and later ones on the next wall in. Mechanics tests pin their own enemy numbers so
  tuning doesn't move them.
- **Results:** 8 seeds: smart 3/8 wins (reaches the last wave 7/8), towers 2/8, soldiers 0/8,
  fire 0/8, first 0/8 (dies by wave 3-4). 235 tests. Report: docs/balance/2026-12-18-pass1.md.
- **Open:** the army is spent by wave 4 in every run (waves 5-6 are a tower check); rune-first
  play never wins; run 20+ seeds before locking; playtest.
