# Siege design v1 (decided 2026-12-16, D13)

Direction A + C + D from the 2026-12-16 brainstorm: **a siege roguelite.** One run = one siege of
your keep. You draft the keep between waves, fight each wave hands-on, fall back ring by ring,
and siege engines ask for specific answers. Math gates are gone from the core loop; their job
(meaningful choices that change the army) moves to the **card draft**. The runner build stays in
the repo (`greybox_run.tres`) so we can go back; the game boots the siege run.

Pillars still hold: the trailer is "a horde smashes into the wall, towers fire, the line charges";
one finger (tap a card, tap a wall slot, three ability buttons); the keep resets every run,
so there is no persistent base to sell timers against.

## Layout (portrait, top = where waves come from)

```
   spawn  30 m ahead of the standing wall (off the top edge)
   |               |       road: one 18 m lane; every horde comes down the middle, as wide as it is big
   |     army      |       army line: right in front of the standing wall
 ==[t]===[G t]===[t]==   OUTER WALL  ring 0   800 HP   slots: left, gatehouse, right
 ==[t]===[G t]===[t]==   INNER WALL  ring 1  1000 HP  (16 m behind)
 ==[t]===[G H]===[t]==   KEEP        ring 2  1200 HP  (16 m behind; the hero holds its gatehouse)
```

- **The hero stands on the keep** (playtest 1, 2026-12-16): the last tier. It **holds fire until
  the horde breaks through to the keep** (2026-12-17): once the keep is the last wall standing it
  takes up arms, shooting the nearest enemy within 56 m ("The hero takes up arms").
- **Towers stand on the walls (2026-12-17, G13g):** 3 slots per wall (left, the gatehouse in the
  middle, right); the keep has 2, its gatehouse is the hero's post. **A wall's towers fall with
  it**, and its empty slots are gone too: build on the outer wall to hold it now, or further back
  to keep them longer (inner towers reach less of the field until the walls in front fall).
  Archer Tower 24 m, Ballista 34 m range. **The Ballista hunts big enemies** (Heavy: trolls,
  ogres; Fortified: engines) before anything else in range; its Siege bolts do 150% / 200% to them
  (D24, D25). Damage types: [stat-system-proposal.md](stat-system-proposal.md).
- **Walls 16 m apart.** The camera frames the standing wall's field (spawn line at the top) down
  to the wall behind it; the keep and the hero come into view once you fall back to the inner
  wall.

## The vanguard (decided 2026-12-17, D16, G13h)
The army outside the walls is the **vanguard**, and it is meant to be spent: how long can it hold
before the real siege of the walls?
- **Vanguard orders:** soldier cards (Militia Muster, Archer Company) and Knights' Hall reinforce
  it, **3 per run**. The card shows "Vanguard order: 2 of 3 left"; once spent, or once the
  vanguard is gone, they leave the draft. Barracks is out of the siege draft (weight 0).
- **Glory:** +1 for each wave cleared while the vanguard still holds. Bonuses at 1 (towers +10%
  damage), 3 (walls +20% HP), 5 (the hero is empowered: 2x damage). HUD: "GLORY 2 (next: walls
  +20% at 3)   orders 1/3".
- **Sound the Retreat** (once; tap twice, key G): the vanguard stops fighting and walks back
  through the gate. Each soldier who gets behind the standing wall **joins the wall's defence**
  (D17): archers go to the company with the fewest archers, everyone else to the courtyard reserve.
- Once the vanguard is gone (retreated or wiped out) the siege is towers, walls and, at the keep,
  the hero. **Brace and Charge are the vanguard's** and go dark; Volley stays (towers, garrison).
- Bots, 6 seeds, no abilities: soldiers first 2/6 (vanguard holds to wave 5), towers first 4/6,
  retreat after wave 2: 3/6, after wave 3: 1/6, after wave 4: 4/6, first card 0/6. No strategy
  dominates; the difficulty pass comes after the wall-defence redesign.

## Wall defence (decided 2026-12-17, D17, G13i, step 1 of 3)
Each wall is three **sections** (left, gate, right: thirds of the road). The wall is real ground:
**zones** field (outside), walk (on the wall, 1.4 m deep) and courtyard (behind it); soldiers and
enemies only fight inside one zone. **Two levels (D24):** the walk is level 2 (the ramparts), the
field and courtyard are level 1 (the ground). Melee only ever hits a unit on its own level; only
shots cross levels.
- **Companies:** every section starts with 6 melee and 4 archers (`company_melee`,
  `company_archers`); the **courtyard reserve** (10, `courtyard_reserve`) stands behind the gate.
  **Archers hold the walk; the melee wait at the foot of the wall inside** and only go up onto
  the walk while their section is scaled (playtest 2026-12-17: "ONLY soldiers on the wall if the
  walls have been scaled").
  All are real soldiers (`Warband.Post` WALL / ARCHER / RESERVE), killed like anyone else. When a
  wall falls the survivors fall back with the line to the next one.
- **Ladders:** goblins and skeletons (`EnemyDef.climbs`) climb at the foot of the wall for 1.5 s
  (`climb_time_s`), step onto the walk, fight whoever holds it, then drop into the courtyard and
  make for the gate, which they open from inside (they damage the wall there). Climbers don't
  batter the wall from outside; everyone else does.
- **Scaled sections:** while anyone climbs or stands on a section's walk (and for 2 s after,
  `scaled_hold_s`) its archers drop into the courtyard and its melee hold the walk.
- **Archers:** on the walk they shoot straight (range + 4 m). In the courtyard they shoot direct at
  enemies inside, or **lob over the wall**: range + 10 m, 60% land on target (a miss lands 2-3.5 m
  off and hits whoever is there), and **nothing closer than 5 m to the wall's foot** (the dead zone:
  the wall is in the way). Lobs fly a high arc.
- **Reserve:** guards the gate by default. Every 0.5 s it is split across the **breaches**: each
  section needs (enemies on its walk beyond what its company holds) + (enemies inside behind it),
  largest remainder first. It goes up onto the walk if the company is outnumbered, otherwise it
  meets them in the courtyard.
- Up to 5 enemies inside a courtyard batter its gate at once (`GATE_CROWD`); the rest wait.

## Siege engines (decided 2026-12-17, D21, G13j, step 2 of 3)
Engines lead their horde, never fight soldiers and are never stopped by one (only pushed).
They are **roofed** (flat armor per hit, at least 10% gets through: arrows and militia chip them,
ballista bolts and knights hurt) and **wooden** (Burning does 15x: Fire Arrows burn them down).
- **Battering Ram** (700 HP, armor 6): rolls to the **gate** and batters it, 40 every 2 s. A ram
  away from the gate does nothing. The vanguard can hold it off; at the gate, Ballista or fire.
- **Siege Tower** (1200 HP, armor 9): rolls to the left or right section and **docks** at the foot
  of the wall. Its section counts as scaled while it stands. Every enemy within 10 m of the wall
  and 7 m of it (in x) makes for it and crosses its **bridge** onto the walk, trolls included:
  one at a time, one every 0.4 s. Kill it to close the bridge.
- **Catapult** (step 3; 500 HP, armor 6): stops 22 m out, beyond the walk archers (16 m) and the
  courtyard's lobs, inside Archer Tower (24 m) and Ballista (34 m) range. Every 4 s a rock flies
  (visible, 14 m/s) to the wall walk in front of it: 50 to the wall, and 25 to up to 5 defenders
  within 1.6 m of where it lands.
- **Abandoned engines:** once every part of a wave is in and only engines are left of it, their
  crews flee and the engines count as destroyed ("The horde breaks!"). Engines threaten you while
  their horde attacks; they can't turn a won wave into a slow loss.

## Kobolds and ogres (decided 2026-12-17, D22, G13k, step 3)
- **Kobolds** (crafty, quick: 6 HP, speed 3.4): **grappling hooks**. Thrown from 3.5 m out
  (inside the courtyard archers' 5 m dead zone: only the walk can hit them) and climbed in 0.7 s
  (a ladder takes 1.5 s). Drawn with a rope to the top of the wall.
- **Ogres** (500 HP, armor 2, slow): wall-breakers, 4x damage against walls (120 every 2 s) from
  anywhere along the wall. They fight whoever blocks them; Ballista and knights answer them.

## Difficulty pass (2026-12-17, after step 3)
- Bots, 6 seeds: never retreating loses every run (0/6; the vanguard dies by wave 4-5 and adds
  nobody to the walls). Retreating after wave 2-3 wins 3-4/6 whatever the draft rule (soldiers,
  towers, fire + towers, first card). In the plan's win band (run 1: 30-45%, run 3: 60-75%).
- Decided (D21): soldier cards never reinforce the walls. Keep it harsh: the retreat is the lesson.

## Autochess combat (decided 2026-12-17, D14)
The fight runs itself; the player's skill is the **setup** and the **timing**.
- **One wide road (2026-12-17, D15; replaces squads per lane).** No lanes: the army is one line in
  the middle of the 18 m road, 2 ranks deep per band, and **widens as it grows** until it fills the
  road (18 columns); only a bigger army than that gets deeper. A small army leaves the edges open,
  so flankers walk past to the wall and towers / archers have to deal with them. No steering.
- **Draft** shows the next wave and where across the road each part comes in ("Next: 33 Goblins
  (left), 33 Goblins (right)"). Tower cards go on a wall slot; soldier cards just join the line.
  A 2 s pause follows the pick (READY skips it).
- **Abilities** are taps with cooldowns, used by the whole army (one finger, no targeting):
  BRACE (4 s shield wall, half damage taken and dealt, 10 s cooldown), VOLLEY (3 s of archers
  and towers shooting 3x as fast, the first arrows on the tap, 12 s cooldown), CHARGE (strike +
  knockback, 6 s cooldown). Keys: S, E / V, Space.
- Orders ride in `InputCommand.build` (card pick / READY), so replays need no new track.

- The army holds the line in front of the **standing ring** and only shifts sideways (as before).
  When a ring falls, the army falls back to the next one. **Lose = the keep falls.** Army 0 is
  not an instant loss any more: nothing blocks, so the walls go down fast (replaces D7).
- **Win = survive every wave.**
- **Camera (playtest 2026-12-17):** only the standing wall, 6 m of its courtyard (bottom) and the
  field in front (`siege_view_ahead_m` 20 m at least; a road this wide gives more). Hordes walk in
  from off the top. The next wall back is off screen; the keep shows once it is the standing wall.

## Enemies want the wall, not you
- Every horde marches straight down the road to the wall and hits it (damage = its attack), at
  1.35x its EnemyDef speed (`march_speed_mult`): wave 1 is about 8 s from card to cleared.
- An enemy only fights your soldiers when one is **blocking** it (within 4 m).
- **One road (playtest 2026-12-17):** every horde spawns in the middle of the road as a block about
  3 across for each 1 deep, so a small horde is narrow and a big one fills the road and gets deeper
  (`EncounterTrack.spawn_block`). `EncounterDef.lane_x` is unused in the siege.

## Wave loop
`BUILD` (draft: pick 1 of 3 cards, place it) -> 2 s -> `FIGHT` (wave spawns, parts staggered by
`delay_s`) -> all its enemies dead -> next `BUILD`. The first draft happens before wave 1.

## Cards v1 (the pool; 3 different ones offered, seeded)
| Card | Kind | Effect |
|---|---|---|
| Archer Tower | build | Tower on a spot: 20 m range, 4 shots/s, 10 dmg |
| Ballista | build | Tower on a spot: 30 m range, 0.8 shots/s, 80 dmg (anti-troll, anti-siege later) |
| Militia Muster | now | +24 Militia |
| Archer Company | now | +12 Archers |
| Knights' Hall | now | Promote Militia 3 -> 1 Knight |
| Fire Arrows | now | Fire rune on archers and towers (Burning; counters trolls / skeletons) |
| Masons | now | Every standing ring +25% max HP, current ring fully repaired |
| Barracks | lasting | +8 Militia at the start of every later wave |

Starting army: 24 Militia + 8 Archers (the hero is on the keep).

Build cards are placed by tapping a glowing spot; if the tap misses, the nearest free spot is used.

## Waves v3 (greybox, tune in play)
Playtest 1 (2026-12-16): "hordes should be bigger"; v2 was 1.5x v1. Playtest 3 (2026-12-17):
"There should be a lot more enemy units": v3 is about 2.2x v2. The player's side grew to match:
vanguard 60 Militia + 20 Archers (was 24 + 8), Militia Muster +50 (was +24), Archer Company +24
(was +12), wall companies 6 + 4 and reserve 10. 3x hordes lost every bot run by wave 3; 120
reassembling skeletons in wave 5 was a wall nobody passed, so it is 90. Each part comes down the
middle; later parts arrive behind the first.

**v5 (playtest 2026-12-17, D23): every wave doubled, the army not.** "The point of this game is to
be overwhelmed!" Engines stay as they were.

| # | Parts (delay) — v5 |
|---|---|
| 1 | 200 goblins |
| 2 | 150 goblins, 100 kobolds (+4 s) |
| 3 | ram + 100 skeletons, 160 goblins (+6 s) |
| 4 | siege tower + catapult + 8 trolls, 180 goblins + 80 kobolds (+3 s) |
| 5 | ram + siege tower + 90 skeletons, 4 ogres + 80 skeletons (+5 s) |
| 6 | ram + 2 siege towers + catapult + 8 trolls, 200 goblins (+4 s), 4 ogres + 120 kobolds (+8 s) |

Bots (6 seeds, no abilities, fixed tower spot): every strategy loses, mostly in waves 3-5
(retreating in time reaches wave 5-6 at best). Worst sim tick 6.5 ms with up to 335 enemies alive.

## Next (not in v1)
- **Siege threats:** all of D17 is in (ladders, hooks, rams, siege towers, catapults, ogres).
  Next: brainstorm more (sappers under the wall, burning oil on the defenders' side, a drake?).
- Tower upgrades (pick the same card again), traps (spike pit, burning oil), wall repair between
  waves, Meteor, boss wave (Troll Chieftain), meta unlocks of card types and keep styles.
