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
   spawn  30 m ahead of the standing wall (just past the top edge)
   |               |       road: one 18 m lane; waves come in on its left / centre / right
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
  Archer Tower 24 m, Ballista 34 m range.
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
enemies only fight inside one zone.
- **Companies:** every section starts with 3 melee on the walk and 2 archers (`company_melee`,
  `company_archers`); the **courtyard reserve** (4, `courtyard_reserve`) stands behind the gate.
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
- Bots, 6 seeds: every strategy wins 5-6/6 (too easy: walk archers shred the open approach, and
  climbers die on the walk). Difficulty waits for steps 2 (ram on the gate, siege towers) and 3
  (catapults, ogres, grappling hooks).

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

## Enemies want the wall, not you
- Every wave marches straight down its lane to the wall and hits it (damage = its attack), at
  1.35x its EnemyDef speed (`march_speed_mult`): wave 1 is about 8 s from card to cleared.
- An enemy only fights your soldiers when one is **blocking** it (within 4 m). The army is a
  blocker, as in lane-blocker tower defense: steering the line into a wave's lane is the
  decision, and flankers in the other lanes are what towers are for.
- Waves come in all three lanes now (`EncounterDef.lane_x` is live again: -1 / 0 / 1).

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

## Waves v1 (greybox, tune in play)
Playtest 1 (2026-12-16): "hordes should be bigger; they move a little slow or spawn too far back".
v2 hordes are 1.5x v1 (2x lost every bot run), walls doubled, cards and towers scaled up.
Bot check (6 seeds, no steering, a fixed draft rule): soldiers first wins 6/6, towers first 5/6,
Masons first 2/6, the first card offered 2/6. Retune after the next playtest.

| # | Parts (lane, delay) |
|---|---|
| 1 | 45 goblins (M) |
| 2 | 33 goblins (L), 33 goblins (R, +4 s) |
| 3 | 27 skeletons (M), 27 goblins (L, +6 s) |
| 4 | 2 trolls (M), 45 goblins (R, +3 s) |
| 5 | 24 skeletons (L), 24 skeletons (R, +4 s) |
| 6 | 3 trolls (M), 45 goblins (L, +4 s), 45 goblins (R, +8 s) |

## Next (not in v1)
- **Siege engines (D17 steps 2-3):** battering ram (gate only), siege towers (a wide bridge onto
  the walk), then catapults (hit walls from range), ogres, grappling hooks. Each one needs its
  counter in the card pool. Ladders are in (step 1).
- Tower upgrades (pick the same card again), traps (spike pit, burning oil), wall repair between
  waves, Meteor, boss wave (Troll Chieftain), meta unlocks of card types and keep styles.
