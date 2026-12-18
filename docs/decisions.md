# Decision record

Every design, production and tech decision for this project, open or made, in one place. Newest
IDs at the bottom. A decision is never deleted: when it changes, mark it **Superseded by Dn** and
add the new one. The "why" keeps the user's own words where they gave them.

**How to add one:** next free ID; date; status (Open / Default applies / Decided / Trial /
Superseded / Parked); the question; the decision; why; alternatives weighed; what it changed
(docs, commits). Log the step in [devlog.md](devlog.md) too.

Status key: **Decided** (in force), **Trial** (in force, to be confirmed by playtests),
**Superseded** (replaced, kept for history), **Parked** (belongs to a mode we set aside),
**Open** (needs the user; the default applies meanwhile).

## Index

| ID | Question | Status | Date |
|---|---|---|---|
| D1 | Hours per week | Default applies: 12 h | 2026-12-13 |
| D2 | Project goals v1 | Default applies: draft stands | 2026-12-13 |
| D3 | Android test phone | Open (deferred to M3) | 2026-12-13 |
| D4 | When the boon comes (runner) | Parked | 2026-12-13 |
| D5 | Troll Chieftain's role | Default applies: greybox-only | 2026-12-13 |
| D6 | Lanes in the runner | Parked (runner) | 2026-12-13 |
| D7 | Loss condition (runner) | Superseded by D13 | 2026-12-13 |
| D8 | Playtester thank-you budget | Default applies: thanks + credit | 2026-12-13 |
| D9 | Remote git host | Decided: local repo only | 2026-12-13 |
| D10 | "Commercially OK", launch scope | Open (by M3) | 2026-12-13 |
| D11 | Runner or defense | Superseded by D13 | 2026-12-13 |
| D12 | What the player does besides steering | Superseded by D13/D14 (Brace, Charge kept) | 2026-12-14 |
| D13 | Core loop: gates or a siege | Trial | 2026-12-16 |
| D14 | How hands-on the siege fight is | Trial (lanes part superseded by D15) | 2026-12-17 |
| D15 | Lanes in the siege | Decided | 2026-12-17 |
| D16 | Towers on walls; the vanguard | Decided | 2026-12-17 |
| D17 | How the walls are defended | Trial | 2026-12-17 |
| D18 | Art style: pixel art or stylized 3D | Open | 2026-12-16 |
| D19 | Keep a decision record and a devlog | Decided | 2026-12-17 |
| D20 | Playtest 3: who stands on the wall, camera, one road, horde size | Decided | 2026-12-17 |
| D21 | How rams and siege towers work | Trial | 2026-12-17 |
| D22 | Kobolds, ogres, catapults; engines abandoned | Trial | 2026-12-17 |
| D23 | The player is meant to be overwhelmed | Decided | 2026-12-17 |
| D24 | Ballista hunts big enemies; ramparts and ground are separate levels | Decided | 2026-12-18 |
| D25 | Unit stat system: attack x armor types; elements Ice, Fire, Holy x natures | Accepted; phases 1-2 built | 2026-12-18 |
| D26 | Tone: classic high/low fantasy tropes, a little grimdark | Decided | 2026-12-18 |
| D27 | Balance pass 1 from bot metrics: defences and per-enemy stats, never horde or army size | Decided (trial) | 2026-12-18 |

---

## D1 Hours per week
- **Status:** Default applies (12 h/week). **Date:** 2026-12-13.
- **Decision:** plan on 12 h/week of the user's own time (~10 focus h); rescale milestones if it changes.

## D2 Project goals v1
- **Status:** Default applies (draft stands). See `production/project-goals.md`.

## D3 Android test phone
- **Status:** Open. Device spike deferred to M3; risk R1 stays red until a mid-range phone is tested.

## D4 Boon timing (runner)
- **Status:** Parked with the runner (D13). Default was: boon after segment 2.

## D5 Troll Chieftain
- **Status:** Default applies: greybox-only, not a realm-1 mini-boss.

## D6 Lanes in the runner
- **Status:** Parked (runner). **Decided 2026-12-13:** 3 lanes (gates left and right, horde in the middle).

## D7 Loss condition (runner)
- **Status:** Superseded by D13 (siege: lose = the keep falls). Was: army = 0 loses; hero death alone doesn't.

## D8 Playtester thank-you budget
- **Status:** Default applies: thanks and credit only.

## D9 Remote git host
- **Status:** Decided: local repository only, no pushes.

## D10 "Commercially OK" and launch scope
- **Status:** Open, needed by M3 (Tier 1 vs lean launch).

## D11 Runner or defense
- **Status:** Superseded by D13. **Date:** 2026-12-13 (first self-playtest).
- **Decision:** defense. The army holds a line in front of its keep and only shifts sideways; gates
  slide in down the side lanes, waves march down the middle. No clash brake, nothing to outrun.
- **Commit:** 6a0939c.

## D12 What the player does besides steering
- **Status:** Superseded by D13/D14; Brace and Charge live on as siege abilities. **Date:** 2026-12-14.
- **Decision:** the hero is the gun (auto-fire down its lane), gates grow when the hero shoots them,
  melee Brace (hold) / Charge (tap) buttons.
- **Commit:** 619bebc.

## D13 Core loop: gates or a siege
- **Status:** Trial. **Date:** 2026-12-16.
- **Question:** the runner/defense hybrid wasn't fun enough; what is the core loop?
- **Decision:** a siege roguelite. Waves come at a keep with three wall rings (fall back when one
  breaks; lose = the keep falls); between waves draft 1 of 3 cards (towers, soldiers, runes,
  masons). Gates are parked; the runner run stays in the repo.
- **Why:** the user picked the recommended options: "I love your recs. Let's try it. we can always
  change it later. A+C+D".
- **Alternatives:** keep tuning the gate runner; a lane-blocker defense without the draft.
- **Docs/commits:** `siege-design.md`; dd1b023, playtest follow-up 82f18b5 ("Enemy hordes should be
  bigger... have the hero unit at the final tier").

## D14 How hands-on the siege fight is
- **Status:** Trial; its lane squads were superseded by D15. **Date:** 2026-12-17.
- **Decision:** autochess. The fight runs itself; the player taps Brace / Volley / Charge on
  cooldowns. The hero holds fire until the horde breaks through to the keep.
- **Why:** "The hero shouldnt auto fire until the horde has broken through to the final keep...
  let's have this be kind of an autochess type combat, with a few abilities that are activated".
- **Commit:** abff245.

## D15 Lanes in the siege
- **Status:** Decided. **Date:** 2026-12-17.
- **Decision:** one wide road, no lanes or squads. The army's line widens with its size until it
  fills the road, then deepens.
- **Why:** "We should do away with multiple lanes. One large one. The bigger your army is the more
  it spreads out to fill the width of the lane."
- **Commit:** 444ceb2.

## D16 Towers on the walls; the vanguard
- **Status:** Decided. **Date:** 2026-12-17.
- **Decision:** towers stand on the walls (left, gatehouse, right; they fall with their wall); walls
  16 m apart. The army outside the outer wall is the **vanguard**: 3 reinforcement orders per run,
  Glory for each wave it holds (bonuses at 1/3/5), and a one-time Sound the Retreat.
- **Why:** "the defensive upgrades like ballista etc. should have to be placed on the walls...
  the vanguard units have a big restriction (as if you are meant to lose the vanguard)"; agreed
  "retreat and glory thresholds sound good".
- **Alternatives:** Glory as a spendable currency (not chosen: thresholds read more clearly).
- **Commits:** 557d34b (walls), 135b043 (vanguard).

## D17 How the walls are defended
- **Status:** Trial (step 1 of 3 built). **Date:** 2026-12-17.
- **Decision:** every wall has three sections, each with a company (melee on the walk, archers).
  While nobody scales a section its archers shoot from the walk; when ladders go up they drop into
  the courtyard and shoot indirect (longer reach, 60% on target, a 5 m dead zone at the wall's
  foot) while the melee hold the walk. Climbers that get over head for the gate from inside. The
  courtyard reserve guards the gate and splits across breaches by how many come through each. The
  retreat now sends the vanguard's archers to the companies and the rest to the reserve (replaces
  D16's abstract garrison).
- **Why:** "when the walls are being scaled, the archers retreat to the courtyard and the soldiers
  defend the walls... indirect fire would mean an area close to the walls would be out of the line
  of fire"; "Soldiers within the courtyard will be default guard the gate... plug the gaps
  automatically."
- **Next steps (agreed order):** 2) battering ram (gate only) and siege towers; 3) catapults,
  ogres, grappling hooks, then the difficulty pass.
- **Known issue:** too easy now (bots win 5-6/6); tuning waits for the siege engines.

## D18 Art style: pixel art or stylized 3D
- **Status:** Open. **Date:** 2026-12-16.
- **Research so far:** no rigorous survey exists. Stylized art dominates mobile; 3D and 2D are
  roughly even among 2024's top new games; cartoon dominates US casual top-grossing; some pixel hits
  exist. Developers caution against pixel art by default.
- **Recommendation:** don't decide yet; later a cheap "pixelated 3D" look spike, plus an ad or poll test.

## D19 Keep a decision record and a devlog
- **Status:** Decided. **Date:** 2026-12-17.
- **Decision:** this file is the single record of decisions; [devlog.md](devlog.md) leaves a dated
  breadcrumb for every working step (what changed, why, results, commit).
- **Why:** "We should keep a doc record of all decisions. also documenting the development process,
  as breadcrumbs through the dev cycle of this project".

## D20 Playtest 3: who stands on the wall, camera, one road, horde size
- **Status:** Decided. **Date:** 2026-12-17.
- **Decision:**
  - Only archers stand on the wall walk until a section is scaled; the melee wait at the foot of
    the wall inside and go up when ladders do (refines D17).
  - The siege camera frames only the standing wall, 6 m of its courtyard and the field ahead.
  - Every horde spawns in the middle of the one road, as wide as it is big (finishes D15: wave
    parts no longer come in on the left / centre / right third).
  - Hordes about 2.2x bigger (100 to 220 a wave). The vanguard, soldier cards and wall companies
    grow to match; the bots now differ by strategy instead of all winning.
- **Why:** "there should ONLY be soldiers on the wall if the walls have been scaled... We should
  only see the first courtyard + wall in the camera, it is too far away from the combat. You're
  still using 'lanes' but it should be one single lane, all enemy hordes spawn in the middle but
  will fill the width depending on the amount of units. There should be a lot more enemy units."
- **Alternatives:** 3x hordes with walls 2-3x tougher (lost every bot run: about 100 goblins
  in the courtyard batter the gate faster than any wall HP helps).

## D21 How rams and siege towers work
- **Status:** Trial (D17 step 2). **Date:** 2026-12-17.
- **Decision:** engines lead the horde and ignore soldiers. Both are roofed (flat armor) and wooden
  (Burning x15), so the counters are Ballista, knights and Fire Arrows. The **ram** batters only
  the gate. The **siege tower** docks at a side section and is a one-at-a-time bridge onto the
  walk for every enemy near it, trolls included. At most 5 enemies batter a gate from inside.
- **Why:** the user listed "ladders, grappling hook, siege towers, battering ram (on the gate
  only)..." and said "Start step 2".
- **Alternatives:** a bridge that takes everyone at once (all three walls fell in one wave); a ram
  with 900 HP / armor 9 / 30 damage a second (it survived three walls with nothing to stop it).
- **Resolved 2026-12-17: keep it harsh.** Soldier cards never reinforce the walls; once the
  vanguard is gone (retreated or wiped out) they leave the draft. A vanguard held until it dies
  adds nobody to the walls, so sounding the retreat in time is the lesson. User: "No, keep it
  harsh".

## D22 Kobolds, ogres, catapults; engines abandoned
- **Status:** Trial (D17 step 3). **Date:** 2026-12-17.
- **Decision:**
  - Grappling hooks belong to **kobolds**: small, quick, crafty. They throw hooks from 3.5 m
    out (inside the courtyard archers' dead zone) and are up in 0.7 s.
  - **Ogres** break walls (4x damage against stone).
  - **Catapults** stand off 22 m (only towers reach them) and throw visible rocks that hurt the
    wall and up to 5 defenders where they land.
  - Once only siege engines are left of a wave, their crews flee and the engines are destroyed.
- **Why:** "grappling hooks should belong to a particular kind of enemy (some sort of fantasy
  trope being that would be kind of crafty and dexterious)". Kobolds are the folklore trap-makers
  (alternatives weighed: ratfolk, shadow-elf raiders). Abandonment came from the bots: a lone
  catapult out of reach pounded the walls after its horde died, and a wave never ended.
- **Alternatives:** an unlimited rock splash (one rock hurt 37 of a packed reserve).

## D23 The player is meant to be overwhelmed
- **Status:** Decided. **Date:** 2026-12-17.
- **Decision:** hordes doubled (200-330 a wave). The player's army, cards and garrisons are **not**
  scaled to match. When tuning, never buff the player's numbers to keep pace with the hordes; the
  feeling is a tiny garrison against a sea of enemies. Difficulty is tuned through the hordes'
  pacing, the defenses' power and the player's tools, not by matching crowd sizes.
- **Why:** "These waves need to be like DOUBLE the size of what they are now"; then, on doubling
  the army too: "You dont need to double my side. The point of this game is to be overwhelmed!"
- **Open:** bots lose every run now (by wave 3-5). Whether a skilled player can win is for the
  playtest; if not, the levers are defenses and tools, not army size.

## D24 Ballista hunts big enemies; ramparts and ground are separate levels
- **Status:** Decided. **Date:** 2026-12-18.
- **Decision:**
  - The **Ballista** shoots big enemies first (trolls, ogres, siege engines, bosses: radius
    0.75 m or more), the nearest one not already doomed, and its bolts hit big enemies for
    **double damage** (80 -> 160). Only when no big enemy is in range does it shoot small fry.
  - **Two levels:** level 2 is the ramparts (the standing wall's walk), level 1 the ground (the
    field outside and the courtyard inside, kept apart by the wall). Melee can only hit a unit on
    its own level. This is checked on every swing, and a target that changes level is dropped.
    Only shots cross levels.
- **Why:** play-test notes: "Ballista should prioritize siege engines and other large units that it
  deals extra damage to." and "A distinction needs to be made between the units on the ramparts
  and the units on the ground. These are 2 completely seperate game areas. Melee units can only
  attack another unit when it is on the same level". The level rule existed for picking a new
  target, but a target already locked on was never re-checked, so soldiers in the courtyard kept
  hitting enemies on the walk a step away (and the other way round).
- **Replaced:** the ballista shot the nearest enemy, with no bonus.

## D25 Unit stat system: attack types x armor types
- **Status:** Proposed (not built). **Date:** 2026-12-18.
- **Proposal:** [stat-system-proposal.md](stat-system-proposal.md).
  - 4 attack types (Normal, Pierce, Siege, Magic) x 5 armor types (Light, Medium, Heavy, Fortified, Hero) in one table.
  - Armor becomes a % with diminishing returns.
  - Also: damage ranges, target flags (ground / air / structure), splash with a victim cap, acquisition range per unit.
  - The table, types and numbers are our own; the idea comes from Warcraft 3.
- **Why:** "Research the complexities of unit stats in warcraft 3 ... i think we can use that as a
  great baseline"; then "Draft the proposal". It folds today's one-off rules (`burn_mult`,
  `wall_mult`, the ballista's x2 from D24, flat armor) into one table and makes the draft about
  counters.
- **Rev 2 (2026-12-18):** "I think we should add attack types... we can start with ice, fire, and
  holy. each of these attack types should follow fantasy tropes regarding weakness and strengths".
  - The generic Magic type is replaced by three **elements** (Fire, Ice, Holy). They are checked against a creature's **nature** (Living, Brute, Undead, Wooden, Stone; later Fire-born, Frost-born, Demon), not its armor, and they ignore armor value.
  - **Fire** burns wood and trolls (stops regen).
  - **Ice** slows (Chilled); kobolds are cold-blooded, the dead don't feel it.
  - **Holy** smites the undead and stops skeletons reassembling (a job taken from Fire).
  - The Mage Tower idea is dropped for element cards: Frost Arrows, Blessed Blades, and optionally a Frost Tower and a Shrine.
- **Element tropes accepted (2026-12-18):** "Sounds great."
- **Accepted, phase 1 built (2026-12-18):** "start phase 1". The physical table, % armor and the
  re-based numbers went in as proposed, including the deliberate changes (arrows weak against
  skeletons, knights armored but crushed by ogres, crowds batter the gate at half strength). This
  supersedes D24's ballista x2: the ballista is Siege and hunts Heavy and Fortified armor.
- **Phase 2 built (2026-12-18):** "start phase 2". Natures and the element table as proposed; Fire
  no longer stops reassembly (only Holy, within 6 s of the strike; proposed default for that open
  question); a chill on the undead lasts half as long (how "half the slow" was built).
- **Open:** which element cards, the deliberate balance changes, upgrade
  cards under D23, knights vs trolls (questions at the end of the proposal). If accepted, it supersedes D24's ballista bonus
  (the targeting stays, through `prefers_armor`).

## D26 Tone: classic high/low fantasy tropes, a little grimdark
- **Status:** Decided. **Date:** 2026-12-18.
- **Decision:** the whole game follows classic fantasy tropes, high and low fantasy, with a little
  grimdark (game brief, "Tone and setting").
  - Units, enemies, elements, cards and bosses behave as a fantasy fan expects; depth comes from
    combining the tropes, not breaking them.
  - Grim through stakes, palette and writing, not gore.
  - Our own world: no other franchise's lore, names or look.
- **Why:** "we should make note that this entire game should follow high fantasy / low fantasy
  tropes. A little grimdark is cool too ;)". It grew out of the element tropes in D25.
- **Added by us:** "not gore", to keep a broad mobile audience; tell us if you want it darker.

## D27 Balance pass 1 from bot metrics
- **Status:** Decided (trial: the playtest has the last word). **Date:** 2026-12-18.
- **Decision:** tune difficulty from measured data. Every pass logs all damage and the run's
  events (SimMetrics), plays bot policies over many seeds (bot_runner), sweeps one lever at a time,
  and keeps a report in `docs/balance/`. Pass 1:
  - ladders 3 s (was 1.5)
  - walls 1500 / 1900 / 2300 (was 800 / 1000 / 1200)
  - skeleton 25 HP, 4 damage, rises 40% once (was 30 HP, 5 damage, 75% twice)
  - troll 300 HP, regen 5/s (was 400 HP, 20/s)
  - ogre damage 30 (was 60)
  - Archer Tower 20, Ballista 120 (was 10 and 80)
  - the gate crowd cap fixed (5 at a time, not 5 swings per tick)
  - Frost Arrows and Blessed Blades pulled forward
  - Result (8 seeds): the smart bot wins 38% and reaches the last wave 88% (target 30-45% / 70%);
    the floor bot still loses by wave 3-4.
- **Why:** "Your tests should take the data regarding difficulty (still losing by wave 3) to
  rebalance the game. We can look into every variable. We should log all damage and any other
  metrics that can helps us make sense and balance things."
- **Kept:** D23. Horde sizes, the army, cards and garrisons are unchanged; the levers are defences,
  per-enemy stats and pacing.
- **Replaced:** the numbers above, and D25's proposal values for the ballista, ogre and archer
  tower (the proposal's tables show the pre-pass numbers).
- **Report:** [balance/2026-12-18-pass1.md](balance/2026-12-18-pass1.md).
