# Unit stat system: proposal (D25, proposed 2026-12-18, rev 2)

Status: **accepted; phases 1 and 2 built 2026-12-18.** Phase 1: physical types, the armor table, % armor, data re-based (`data/defs/damage_table.gd`). Phase 2: natures, the element table, Fire through it, Holy keeps the dead down, Chilled. Phases 3-6 to come. Rock splash is still flat 25 until phase 3 (soldier armor now applies to it). Frost Arrows and Blessed Blades (phase 4) exist since the balance pass. **The numbers in sections 4-5 are pre-balance:** D27 retuned the ballista (120), archer tower (20), ogre (30), skeleton and troll; see [balance/2026-12-18-pass1.md](balance/2026-12-18-pass1.md). The idea is inspired by Warcraft 3's attack and armor types; the table, the types and the numbers are our own, sized for crowds on a phone. Decisions it would make are logged as D25 in [decisions.md](decisions.md). Once the open questions at the end are answered, it becomes a plan.

**Rev 2:** the elements **Ice, Fire and Holy** replace the generic "Magic" attack type, each with fantasy-trope strengths and weaknesses. Elements care about what a creature *is* (its nature), not what it wears (its armor).

## Why

Today every special case is its own rule:
- engines burn 15x (`burn_mult`)
- ogres hit walls 4x (`wall_mult`)
- the ballista hits big enemies 2x (`big_damage_mult`, D24)
- fire stops both regen and reassembly (`countered_by`)
- armor is a flat subtraction with a 10% floor, which gives numbers like "an archer does 0.6 to a ram"

Two small tables replace all of these. They also give the draft its main question: *what's coming, and what kills it?*

What we take from Warcraft 3, and what we leave out:

| Take | Leave |
|---|---|
| Attack type x armor type table | Damage point / backswing, turn rate |
| Armor as a % with diminishing returns | Mana for regular units, day/night sight |
| Damage ranges (min-max) | Food, lumber, XP, levels |
| Splash with falloff and a victim cap | Hero attributes (maybe later, hero only) |
| Acquisition range per unit | |
| What a unit can target (ground / air / structure) | |
| Unit classifications, as **natures** for the elements | |
| Upgrades as +armor / +damage cards (needs your OK, see D23) | |

## 1. Two kinds of damage

Every hit is either **physical** or **elemental**:

| | Physical | Elemental |
|---|---|---|
| Types | Normal, Pierce, Siege | Fire, Ice, Holy |
| Checked against | **armor type** (what it wears) | **nature** (what it is) |
| Armor value reduces it | yes | **no**: magic goes through plate |
| Comes from | weapons, towers, engines, fists | runes on weapons (an extra effect on the hit), spells, element towers |

A rune does not change a weapon's type. Fire Arrows are still Pierce arrows; each arrow also sets the target Burning, and the Burning is Fire damage. Pure elemental sources (spells, an element tower, the Meteor) deal only elemental damage.

## 2. Physical: attack type x armor type

**5 armor types:** Light (cloth, small things), Medium (chain, bone), Heavy (plate, thick hide), Fortified (stone, siege engines), Hero (heroes and bosses).

Damage dealt in %:

| Attack \ Armor | Light | Medium | Heavy | Fortified | Hero |
|---|---|---|---|---|---|
| **Normal** (hand weapons) | 100 | 125 | 75 | 50 | 100 |
| **Pierce** (arrows, bolts) | 150 | 50 | 75 | 15 | 75 |
| **Siege** (boulders, rams, ballista, ogre fists) | 50 | 50 | 150 | 200 | 50 |

What each row is for:
- **Normal:** the all-rounder; weak against stone.
- **Pierce:** shreds the small fry, does little to bone, almost nothing to stone and wood.
- **Siege:** wasted on crowds; breaks big enemies, engines and walls.

**Armor value** is a % reduction with diminishing returns, for physical damage only:

`reduction = 0.06 x armor / (1 + 0.06 x armor)`

| Armor | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Reduction | 6% | 11% | 15% | 19% | 23% | 26% |

Every armor point adds the same amount of effective HP (+6%), so upgrades never become useless or overpowered. The flat armor and its 10% floor go away.

## 3. Elemental: Ice, Fire, Holy x nature

**Natures** (what a creature is):

| Nature | Who |
|---|---|
| Living | goblins, kobolds, our soldiers, the hero |
| Brute | trolls, ogres: big, thick-blooded, regenerating |
| Undead | skeletons (later: ghouls, wraiths, a necromancer) |
| Wooden | siege engines, and our **gates** |
| Stone | our walls |
| *Fire-born (later)* | *imps, fire elementals, a dragon* |
| *Frost-born (later)* | *frost giants, ice wraiths* |
| *Demon (later)* | *a demon boss* |

Damage dealt in %:

| Element \ Nature | Living | Brute | Undead | Wooden | Stone | *Fire-born* | *Frost-born* | *Demon* |
|---|---|---|---|---|---|---|---|---|
| **Fire** | 100 | 150 | 150 | 1000 | 25 | *0* | *200* | *50* |
| **Ice** | 100 | 100 | 50 | 100 | 50 | *200* | *0* | *100* |
| **Holy** | 100 | 100 | 250 | 25 | 0 | *100* | *100* | *250* |

### The tropes behind each element

**Fire burns.**
- Strong:
  - **wood burns** (siege engines, gates)
  - **trolls fear fire**: it stops their regeneration (the classic troll trope; we already do this)
  - **the dead burn**: bones and grave cloth
- Weak: stone doesn't burn, and fire-born things are immune.
- Effect: **Burning**, damage over time, and no regeneration while burning.

**Ice slows.**
- Its damage is modest; its strength is the **slow**, which is the strongest effect there is against a tide.
- Strong: fire-born things, and **cold-blooded kobolds** (they are reptiles: a chill lasts twice as long on them).
- Weak: **the dead don't feel the cold** (half damage, and a chill on them lasts half as long), and frost-born things are immune.
- Effect: **Chilled**, -40% move speed and attack rate for 3 s; it doesn't stack.
- *Optional:* **Shatter**: a Chilled enemy takes +25% from Siege. Frozen things break.

**Holy smites the unholy.**
- Strong: **undead and demons** (2.5x), and **the dead stay dead**: a skeleton struck by Holy in its last 6 s doesn't reassemble.
- Weak: it does nothing to stone and little to wood. You can't smite a wall or a battering ram.
- Neutral against the living: goblins are greedy, not damned.
- Effect: **Smite**, a burst of extra Holy damage on the hit.

This splits today's fire rule in two, giving each element its own job: **Fire stops regeneration (trolls), Holy stops reassembly (skeletons).** That's a real choice in the draft instead of one card that answers both.

### Where elements come from

Runes stay **one per role**, as today: archers can carry Fire *or* Ice, not both. That choice is part of the game.

| Element | Exists | Proposed cards (pick any) | Later |
|---|---|---|---|
| Fire | **Fire Arrows** (archers and towers: Burning) | | Meteor (G17), fire tower |
| Ice | | **Frost Arrows** (archers and towers: Chilled) | **Frost Tower**: slows everything in a cone in front of its wall |
| Holy | | **Blessed Blades** (melee: Smite +3 Holy per hit) | **Shrine** on a wall spot: pulses Holy damage around it (good against skeleton crowds); hero Holy ability |

Enemies don't use elements yet. Later, goblin fire-shamans could set our **gates** alight (Wooden: Fire 1000%) while our stone walls shrug it off (25%).

## 4. Who is what

### Player side

| Unit | Attack | Armor | Armor value | Nature | Damage (now) |
|---|---|---|---|---|---|
| Militia | Normal | Light | 0 | Living | 3-5 (4) |
| Knight | Normal | Heavy | 3 | Living | 12-16 (14) |
| Archer | Pierce | Light | 0 | Living | 4-6 (6) |
| Hero, sword | Normal | Hero | 4 | Living | 18-22 (20) |
| Hero, bow | Pierce | | | | 6 (6) |
| Archer Tower | Pierce | | | | 9-11 (10) |
| Ballista | Siege, hunts Heavy and Fortified first | | | | 70-90 (80) |
| Walls | | Fortified | 0 | Stone | HP as now |
| Gates | | Fortified | 0 | Wooden | HP as now |

### Enemies

| Enemy | Attack | Armor | Armor value | Nature | Damage (now) | Notes |
|---|---|---|---|---|---|---|
| Goblin | Normal | Light | 0 | Living | 2-4 (3) | |
| Kobold | Normal | Light | 0 | Living, cold-blooded | 2-4 (3) | a chill lasts 2x |
| Skeleton | Normal | Medium | 1 | Undead | 4-6 (5) | reassembly stopped by **Holy** (was Fire) |
| Troll | Normal | Heavy | 2 | Brute | 20-30 (25) | regen stopped by Fire |
| Ogre | **Siege** | Heavy | 3 | Brute | 50-70 (30, x4 vs walls) | replaces `wall_mult` |
| Battering Ram | Siege | Fortified | 4 | Wooden | 20 (40) | |
| Siege Tower | none | Fortified | 6 | Wooden | (none) | |
| Catapult | Siege | Fortified | 4 | Wooden | 25 (50) | |
| Troll Chieftain | Normal | Hero | 5 | Brute | 50-70 (60) | |

How this lands on the special cases we have now:
- **Ogre:** with a Siege attack its old wall bonus falls out of the table. 60 base becomes 30 against a militia and 120 against a wall, the same as today.
- **Ram and catapult:** they keep today's wall damage (Siege x2 against Fortified), so their base damage is halved.
- **Wooden engines:** they burn through the table: Fire 1000% replaces `burn_mult`.

## 5. What changes on the field

Numbers are average damage per hit (or per second for Burning). "Today" includes D24's ballista bonus.

**Unchanged on purpose:**

| Hit | Today | Proposed |
|---|---|---|
| Militia on a goblin | 4 | 4 |
| Archer on a goblin | 6 (2 arrows) | 7.5 (still 2 arrows) |
| Archer Tower on a goblin | 10 (1 shot) | 15 (1 shot) |
| Goblin / troll on a militia | 3 / 25 | 3 / 25 |
| Ogre on a militia / on a wall | 30 / 120 | 30 / 120 |
| Ram on the gate, catapult on a wall | 40 / 50 | 40 / 50 |

**Changes on purpose (each is a call for you):**

| Hit | Today | Proposed | Why |
|---|---|---|---|
| Archer on a skeleton | 6 | 2.4 | Arrows rattle through bone. Melee and Holy are the answer. |
| Militia on a skeleton | 4 | 4.7 | Clubs smash bones. |
| Blessed militia on a skeleton | (none) | 4.7 + 7.5 Holy | Holy smites the dead, and they stay dead. |
| Archer on a troll | 6 | 3.3 | Thick hide. |
| Knight on a troll | 14 | 9.4 | Plate against plate. Knights hold trolls; they don't kill them. |
| Troll / goblin on a knight | 25 / 3 | 16 / 1.9 | Knights finally have armor. |
| Ogre on a knight | 30 | 76 | Ogre fists crush plate. Don't send knights at ogres. |
| Hordes battering the gate by hand | 3 | 1.5 | Hand weapons against stone. The gate lasts longer against crowds and falls fast to rams and ogres. |
| Ballista on a troll / ogre | 160 / 158 | 107 / 102 | Still the best single hit on them, now through the table. |
| Ballista on a ram / siege tower | 154 / 151 | 129 / 118 | |
| Ballista on a goblin | 80 | 40 | Wasted on small fry, which it now skips anyway. |
| Catapult rock on soldiers | 25 | 12.5 (Light), 32 (Knight) | Splash goes through the table too. |
| Burning on a troll | 2/s | 3/s | Trolls fear fire. |
| Burning on a skeleton | 2/s, and no reassembly | 3/s, **reassembly allowed** | Holy now has that job. |
| Burning on an engine | 30/s | 20/s | The ballista is now the main engine killer; fire helps. |

## 6. The other stats

- **Damage ranges** (`damage_min` / `damage_max`):
  - A uniform roll from the COMBAT random stream, so replays stay exact.
  - It stops ranks dying on the same tick and makes fights less mechanical.
- **What a unit can target** (flags `GROUND`, `AIR`, `STRUCTURE`):
  - Replaces `can_hit_air` and the code that keeps engines from fighting soldiers.
  - Ram and catapult target `STRUCTURE` only; the siege tower targets nothing.
- **Acquisition range per unit** (`acquire_range`):
  - Replaces the two global values (`enemy_block_range` 4 m, and the unit's reach + 5 m).
  - Defaults keep today's behaviour.
- **Splash** (`splash_radius`, `splash_edge` = damage factor at the edge, `splash_max` = most victims):
  - One rule for the catapult rock (1.6 m, 5 victims), the troll's cleave (2 m, 3 victims), the Shrine and later spells.
- **Tower target priority** (`prefers_armor`, a mask of armor types):
  - Ballista: Heavy and Fortified.
  - Replaces `prefers_big` and the 0.75 m size rule from D24.
- **Upgrade cards**, for example:
  - Forge: +1 armor for militia and knights
  - Fletchers: +1 archer damage
  - Masons' Mortar: walls +1 armor

  These make your soldiers better, never more numerous, but they are still a buff to your side, so D23 says to ask first.

## 7. Showing it on a phone

- Each type has an icon and a colour, never a number:
  - physical attacks: sword (grey), arrow (green), boulder (brown)
  - elements: flame (orange), snowflake (pale blue), sun (gold)
  - armor: cloth, chain, plate, stone, crown
  - nature: a small badge (skull for Undead, horns for Brute, plank for Wooden)
- Cards say what they're good against, for example "Fire: burns wood and trolls; useless on stone".
- The threat preview (G18) shows the armor and nature icons of the next wave, which is where the draft decision is made.
- Each element shows on the units it touches: Burning flames, a pale-blue tint while Chilled, a golden flash on a Smite. Strong and weak hits could look different too (juice, G16).

## 8. Building it (phases)

1. **Physical types, the armor table and % armor, with the data re-based** as in section 4.
   - No new content.
   - A test for each matchup in section 5.
   - Bot runs before and after.
2. **Elements and natures:**
   - the nature table
   - Fire re-based through it
   - Holy takes over reassembly
   - the Chilled status
   - retires `burn_mult` and the reassembly half of `countered_by`
3. **Targets, splash and acquisition range per unit.**
   - A refactor: behaviour stays the same except splash going through the table.
   - Retires `wall_mult`, `big_damage_mult`, `prefers_big`, `rock_splash_damage` and the siege-engine targeting special cases.
4. **Element cards:** Frost Arrows and Blessed Blades (runes, so little new code); the Frost Tower and the Shrine if you want them.
5. **Damage ranges, and icons** on cards, the threat preview and the debug overlay.
6. **Optional:** upgrade cards (only if you OK them).

Cost: the two per-hit table lookups and the armor formula are trivial next to the neighbour queries. The data files are rebuilt by `tools/build_siege_data.gd`. `RuneDef.Element` already has FIRE, HOLY and FROST.

## Open questions

1. ~~The element tropes~~: accepted 2026-12-18. Still open: should Fire also stop skeletons rising, or is that only Holy's job now? (Proposed: only Holy.)
2. **Which element cards:**
   - Frost Arrows and Blessed Blades (cheap: runes)?
   - The Frost Tower and the Shrine (new towers)?
   - Ice Shatter (+25% Siege on a Chilled enemy)?
3. **The physical table and the deliberate changes in section 5.** The biggest ones: arrows are weak against skeletons, knights are weak against ogres, and crowds batter gates at half strength.
4. **Upgrade cards** (+armor / +damage, never more soldiers): are they allowed under D23?
5. **Knights vs trolls:** should knights *hold* trolls rather than *kill* them (14 -> 9.4)?
