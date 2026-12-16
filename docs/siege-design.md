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
   spawn  ~50 m ahead of the outer wall, in the lane each wave names
   | L |  M  | R |        road: 18 m, three 6 m lanes
 [p]           [p]       build spots ("pads") just off the road, 3 per side
 [p]   army    [p]       army line: right in front of the standing wall
 [p]           [p]
 ===== OUTER WALL =====  ring 0   400 HP
 ===== INNER WALL =====  ring 1   500 HP  (14 m behind)
 ======== KEEP ========  ring 2   600 HP  (14 m behind)
```

- The army holds the line in front of the **standing ring** and only shifts sideways (as before).
  When a ring falls, the army falls back to the next one. **Lose = the keep falls.** Army 0 is
  not an instant loss any more: nothing blocks, so the walls go down fast (replaces D7).
- **Win = survive every wave.**

## Enemies want the wall, not you
- Every wave marches straight down its lane to the wall and hits it (damage = its attack).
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
| Archer Tower | build | Tower on a spot: 20 m range, 3 shots/s, 8 dmg |
| Ballista | build | Tower on a spot: 28 m range, 0.6 shots/s, 60 dmg (anti-troll, anti-siege later) |
| Militia Muster | now | +12 Militia |
| Archer Company | now | +6 Archers |
| Knights' Hall | now | Promote Militia 3 -> 1 Knight |
| Fire Arrows | now | Fire rune on archers and towers (Burning; counters trolls / skeletons) |
| Masons | now | Every standing ring +25% max HP, current ring fully repaired |
| Barracks | lasting | +4 Militia at the start of every later wave |

Build cards are placed by tapping a glowing spot; if the tap misses, the nearest free spot is used.

## Waves v1 (greybox, tune in play)
Bot check (6 seeds, no steering, a fixed draft rule): soldiers first wins 6/6, towers first 5/6,
the first card offered 6/6 (a wall falls twice), Masons first 2/6. Smaller waves barely
scratched the walls; 1.5x on waves 5-6 beat every rule. Retune after the playtest.

| # | Parts (lane, delay) |
|---|---|
| 1 | 30 goblins (M) |
| 2 | 22 goblins (L), 22 goblins (R, +4 s) |
| 3 | 18 skeletons (M), 18 goblins (L, +6 s) |
| 4 | 1 troll (M), 30 goblins (R, +3 s) |
| 5 | 16 skeletons (L), 16 skeletons (R, +4 s) |
| 6 | 2 trolls (M), 30 goblins (L, +4 s), 30 goblins (R, +8 s) |

## Next (not in v1)
- **Siege engines (D):** rams (huge wall damage, knights / Charge stop them), ladders (skip the
  wall unless archers or Charge knock them down), siege towers (Fire), catapults (hit walls from
  range, the hero has to shoot them). Each one needs its counter in the card pool.
- Tower upgrades (pick the same card again), traps (spike pit, burning oil), wall repair between
  waves, Meteor, boss wave (Troll Chieftain), meta unlocks of card types and keep styles.
