# Siege design v1 (decided 2026-12-16, D13)

Direction A + C + D from the 2026-12-16 brainstorm: **a siege roguelite.** One run = one siege of
your keep. You draft the keep between waves, fight each wave hands-on, fall back ring by ring,
and siege engines ask for specific answers. Math gates are gone from the core loop; their job
(meaningful choices that change the army) moves to the **card draft**. The runner build stays in
the repo (`greybox_run.tres`) so we can go back; the game boots the siege run.

Pillars still hold: the trailer is "a horde smashes into the wall, towers fire, the line charges";
one finger (tap a card, tap a build spot, drag the line, two buttons); the keep resets every run,
so there is no persistent base to sell timers against.

## Layout (portrait, top = where waves come from)

```
   spawn  30 m ahead of the standing wall (just past the top edge), in each wave's lane
   | L |  M  | R |        road: 18 m, three 6 m lanes
 [p]           [p]       build spots ("pads") just off the road, 3 per side
 [p]   army    [p]       army line: right in front of the standing wall
 [p]           [p]
 ===== OUTER WALL =====  ring 0   800 HP
 ===== INNER WALL =====  ring 1  1000 HP  (9 m behind)
 ====== KEEP [H] ======  ring 2  1200 HP  (9 m behind; the hero stands on its wall)
```

- **The hero stands on the keep** (playtest 1, 2026-12-16): the last tier, a turret on the wall
  walk. It follows the army's lane (the one drag aims both) and shoots straight up it with a
  56 m siege range. Enemies only reach it once the keep is the standing ring: then it fights.
  The camera frames the keep at the bottom and the spawn line at the top.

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
- **Siege engines (D):** rams (huge wall damage, knights / Charge stop them), ladders (skip the
  wall unless archers or Charge knock them down), siege towers (Fire), catapults (hit walls from
  range, the hero has to shoot them). Each one needs its counter in the card pool.
- Tower upgrades (pick the same card again), traps (spike pit, burning oil), wall repair between
  waves, Meteor, boss wave (Troll Chieftain), meta unlocks of card types and keep styles.
