# Unit stat system: proposal (D25, proposed 2026-12-18)

Status: **proposal, not built.** Inspired by Warcraft 3's attack and armor types. The idea is
borrowed, but the table, the types and the numbers are our own, sized for crowds on a phone.
Decisions it would make are logged as D25 in [decisions.md](decisions.md); answer the open
questions at the end and it becomes a plan.

## Why

Today every special case is its own rule:
- engines burn 15x (`burn_mult`)
- ogres hit walls 4x (`wall_mult`)
- the ballista hits big enemies 2x (`big_damage_mult`, D24)
- armor is a flat subtraction with a 10% floor, which gives numbers like "an archer does 0.6 to a ram"

One table of **attack type x armor type** replaces most of these. It also gives the draft its
main question: *what's coming, and what kills it?*

What we take from Warcraft 3, and what we leave out:

| Take | Leave |
|---|---|
| Attack type x armor type table | Damage point / backswing, turn rate |
| Armor as a % with diminishing returns | Mana for regular units, day/night sight |
| Damage ranges (min-max) | Food, lumber, XP, levels |
| Splash with falloff and a victim cap | Hero attributes (maybe later, hero only) |
| Acquisition range per unit | Unit classifications (maybe later: Holy vs undead) |
| What a unit can target (ground / air / structure) | |
| Upgrades as +armor / +damage cards (needs your OK, see D23) | |

## 1. Attack types and armor types

**4 attack types:** Normal (hand weapons), Pierce (arrows, bolts from towers), Siege (boulders, rams,
ballista, ogre fists), Magic (fire, spells).

**5 armor types:** Light (cloth, small things), Medium (chain, bone), Heavy (plate, thick hide),
Fortified (stone, siege engines), Hero (heroes and bosses).

Damage dealt in %:

| Attack \ Armor | Light | Medium | Heavy | Fortified | Hero |
|---|---|---|---|---|---|
| **Normal** | 100 | 125 | 75 | 50 | 100 |
| **Pierce** | 150 | 50 | 75 | 15 | 75 |
| **Siege** | 50 | 50 | 150 | 200 | 50 |
| **Magic** | 100 | 100 | 200 | 50 | 75 |

What each row is for:
- **Normal**: the all-rounder; weak against stone.
- **Pierce**: shreds the small fry, does little to bone, almost nothing to stone and wood.
- **Siege**: wasted on crowds; breaks big enemies, engines and walls.
- **Magic**: the answer to Heavy (trolls, ogres).

The table lives in one Resource (`data/rules/damage_table.tres`), so it can be tuned in the
Inspector.

## 2. Armor value: % reduction with diminishing returns

`reduction = 0.06 x armor / (1 + 0.06 x armor)`

| Armor | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Reduction | 6% | 11% | 15% | 19% | 23% | 26% |

- Every armor point adds the same amount of effective HP (+6%), so upgrades never become useless or overpowered.
- The flat armor and its 10% floor go away.
- Burning ignores armor, as it does today.

## 3. Who is what

### Player side

| Unit | Attack | Armor | Armor value | Damage (now) |
|---|---|---|---|---|
| Militia | Normal | Light | 0 | 3-5 (4) |
| Knight | Normal | Heavy | 3 | 12-16 (14) |
| Archer | Pierce | Light | 0 | 4-6 (6) |
| Hero, sword | Normal | Hero | 4 | 18-22 (20) |
| Hero, bow | Pierce | | | 6 (6) |
| Archer Tower | Pierce | | | 9-11 (10) |
| Ballista | Siege, hunts Heavy and Fortified first | | | 70-90 (80) |
| Walls, gates | | Fortified | 0 | HP as now |
| Fire Arrows (Burning) | Magic, ignores armor | | | 2/s (2/s) |
| *Mage Tower (new, optional)* | *Magic, 1.5 m splash* | | | *35-45, 0.6/s, 18 m* |

### Enemies

| Enemy | Attack | Armor | Armor value | Damage (now) | Notes |
|---|---|---|---|---|---|
| Goblin | Normal | Light | 0 | 2-4 (3) | |
| Kobold | Normal | Light | 0 | 2-4 (3) | |
| Skeleton | Normal | Medium | 1 | 4-6 (5) | arrows pass through the bones |
| Troll | Normal | Heavy | 2 | 20-30 (25) | |
| Ogre | **Siege** | Heavy | 3 | 50-70 (30, x4 vs walls) | replaces `wall_mult` |
| Battering Ram | Siege | Fortified | 4 | 20 (40) | |
| Siege Tower | none | Fortified | 6 | (none) | |
| Catapult | Siege | Fortified | 4 | 25 (50) | |
| Troll Chieftain | Normal | Hero | 5 | 50-70 (60) | |

How this lands on the special cases we have now:
- **Ogre:** with a Siege attack its old wall bonus falls out of the table. 60 base becomes 30 against a militia and 120 against a wall, the same as today.
- **Ram and catapult:** they keep today's wall damage (Siege x2 against Fortified), so their base damage is halved.
- **Wooden engines:** Burning on them stays a trait (`burn_mult` 30: Magic does 50% to Fortified, so the end result is still 30/s).

## 4. What changes on the field

Numbers are average damage per hit. "Today" includes D24's ballista bonus.

**Unchanged on purpose:**

| Hit | Today | Proposed |
|---|---|---|
| Militia on a goblin | 4 | 4 |
| Archer on a goblin | 6 (2 arrows) | 7.5 (still 2 arrows) |
| Archer Tower on a goblin | 10 (1 shot) | 15 (1 shot) |
| Goblin / troll on a militia | 3 / 25 | 3 / 25 |
| Ogre on a militia / on a wall | 30 / 120 | 30 / 120 |
| Ram on the gate, catapult on a wall | 40 / 50 | 40 / 50 |
| Fire on an engine | 30/s | 30/s |

**Changes on purpose (each is a call for you):**

| Hit | Today | Proposed | Why |
|---|---|---|---|
| Archer on a skeleton | 6 | 2.4 | Arrows rattle through bone. Melee and fire are the answer. |
| Militia on a skeleton | 4 | 4.7 | Clubs smash bones. |
| Archer on a troll | 6 | 3.3 | Thick hide. |
| Knight on a troll | 14 | 9.4 | Plate against plate. Knights hold trolls; they don't kill them. |
| Troll / goblin on a knight | 25 / 3 | 16 / 1.9 | Knights finally have armor. |
| Ogre on a knight | 30 | 76 | Ogre fists crush plate. Don't send knights at ogres. |
| Hordes battering the gate by hand | 3 | 1.5 | Hand weapons against stone. The gate lasts longer against crowds and falls fast to rams and ogres. |
| Ballista on a troll / ogre | 160 / 158 | 107 / 102 | Still the best single hit on them, now through the table. |
| Ballista on a ram / siege tower | 154 / 151 | 129 / 118 | |
| Ballista on a goblin | 80 | 40 | Wasted on small fry, which it now skips anyway. |
| Catapult rock on soldiers | 25 | 12.5 (Light), 32 (Knight) | Splash goes through the table too. |
| Fire on a troll | 2/s | 4/s | Magic vs Heavy. |

## 5. The other stats

- **Damage ranges** (`damage_min` / `damage_max`):
  - A uniform roll from the COMBAT random stream, so replays stay exact.
  - It stops ranks dying on the same tick and makes fights less mechanical.
- **What a unit can target** (flags `GROUND`, `AIR`, `STRUCTURE`):
  - Replaces `can_hit_air` and the code that keeps engines from fighting soldiers.
  - Ram and catapult target `STRUCTURE` only; the siege tower targets nothing.
- **Acquisition range per unit** (`acquire_range`):
  - Replaces the two global values (`enemy_block_range` 4 m, and the unit's reach + 5 m).
  - Defaults keep today's behaviour. Later: knights hold their post while archers notice enemies from far off.
- **Splash** (`splash_radius`, `splash_edge` = damage factor at the edge, `splash_max` = most victims):
  - One rule for the catapult rock (1.6 m, 5 victims), the troll's cleave (2 m, 3 victims) and the Mage Tower.
- **Tower target priority** (`prefers_armor`, a mask of armor types):
  - Ballista: Heavy and Fortified.
  - Replaces `prefers_big` and the 0.75 m size rule from D24.
- **Upgrade cards**, for example:
  - Forge: +1 armor for militia and knights
  - Fletchers: +1 archer damage
  - Masons' Mortar: walls +1 armor

  These make your soldiers better, never more numerous, but they are still a buff to your side, so D23 says to ask first.

## 6. Showing it on a phone

- Each type has an icon and a colour, never a number:
  - attacks: sword (grey), arrow (green), boulder (brown), star (purple)
  - armor: cloth, chain, plate, stone, crown
- Cards say what they're good against, for example "Pierce: strong vs Light".
- The threat preview (G18) shows the armor icons of the next wave, which is where the draft decision is made.
- When the hit lands, a strong hit could flash brighter and a weak one could spark grey (juice, G16).

## 7. Building it (phases)

1. **Types, the table and % armor, with the data re-based** as in section 3.
   - No new content.
   - A test for each matchup in section 4.
   - Bot runs before and after.
2. **Targets, splash and acquisition range per unit.**
   - A refactor: behaviour stays the same except splash going through the table.
   - Retires `wall_mult`, `big_damage_mult`, `prefers_big`, `rock_splash_damage` and the siege-engine targeting special cases.
3. **Damage ranges.**
4. **Icons** on cards, the threat preview and the debug overlay.
5. **Optional content:** the Mage Tower, and upgrade cards (only if you OK them).

Cost: the per-hit table lookup and armor formula are trivial next to the neighbour queries.
The data files are rebuilt by `tools/build_siege_data.gd`.

## Open questions

1. Are the table and the deliberate changes in section 4 right? The biggest ones: arrows are weak against skeletons, knights are weak against ogres, and crowds batter gates at half strength.
2. Should we add a **Mage Tower** card as the player's Magic source? Without it, Magic is only Fire Arrows and later the hero's spells.
3. Are **upgrade cards** (+armor / +damage, never more soldiers) allowed under D23?
4. Should knights *hold* trolls rather than *kill* them (Knight on a troll: 14 -> 9.4)?
