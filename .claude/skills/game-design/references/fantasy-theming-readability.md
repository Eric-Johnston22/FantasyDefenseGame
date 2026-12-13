# Fantasy Theming and Readability

High-fantasy tropes are a gift: players already know that fire burns trolls and holy light smites undead. **Map mechanics onto expectations players already have**, so rules need no explanation (Koster: familiar patterns are learnable; noise is not).

---

## 1. Trope -> mechanic mapping

| Trope players know | Mechanic | Where used |
|---|---|---|
| Holy light destroys undead | Holy damage stops skeleton reassembly; cancels Lich raising | Undead marsh, Lich King |
| Fire stops regeneration | Fire suppresses troll regen; burns Hydra stumps | Trolls, Hydra |
| Flying creatures can only be reached by arrows/spells | Flying tag: melee cannot target | Harpies, Bone Dragon flight phase |
| Shield wall blocks arrows | Blocks frontal projectiles; magic arcs over; melee breaks it | Dwarven mines, orc warbands |
| Goblins come in swarms | Many weak units; AoE counters | Elven forest, mines |
| Orcs are brutes | High HP/damage, slow | Mines, peaks |
| Necromancers raise the dead | Your losses become enemies | Cultists, Lich King |
| Cultists corrupt the faithful | Channel to convert your units | Marsh |
| Dwarven runes empower weapons | Rune gates add elemental tags | Everywhere |
| Knights outclass peasants | Promotion gates (fewer, stronger) | Everywhere |
| Dragons breathe in cones | Telegraphed sweeping cone | Bone Dragon, Dragon peaks |
| Hydra grows two heads | Regrowth unless burned | Hydra |
| Giants hurl boulders | Targeted area denial that persists (craters) | Siege Giant |
| Krakens grab from the water | Lane-edge tentacles; bridge breaking | Kraken |
| Prisoners freed join you | Caged prisoner objects: shoot to free units | Road objects |
| Treasure chests | Shoot for gold | Road objects |

**Rule:** if a mechanic contradicts a trope (e.g. holy *heals* skeletons), it needs a strong reason and explicit teaching. Default to the trope.

**Elemental/tag set (keep small):** Fire, Holy, Frost (optional later: slow), Arcane (pierces shields). Four tags max at launch. Each tag should have at least two enemies it matters against and one boss.

## 2. Realm identity

| Realm | Palette (environment) | New pattern taught | Signature check |
|---|---|---|---|
| Elven forest | Desaturated greens, soft gold light | Gates, clash, cursed gates, basic composition | Goblin swarms (AoE), first harpies |
| Dwarven mines | Warm browns, torch orange, dark | Shield walls, orc brutes, runes | Shield walls (magic/melee), brutes (sustained DPS) |
| Undead marsh | Teal fog, sickly green, low contrast | Skeleton reassembly, cultist conversion, holy | Holy/fire access; protect count |
| Dragon peaks | Cold blues and whites, high sky | Flying-heavy waves, lane-wide boss attacks | Anti-air, steering under pressure |

Environment palettes stay **muted**; units, gates, and telegraphs carry the saturated colors so they pop against any realm.

## 3. Readability: silhouette, color, motion

Valve's Team Fortress 2 art papers argue that class differentiation must be readable by silhouette and proportions first, with color and value as secondary layers. Apply the same order to us:

**1. Silhouette (strongest).**
- Melee: wide, low, shield shape. Ranged: tall thin with bow arc. Magic: robe triangle with staff/orb. Hero: 1.5–2x scale with a banner or cape.
- Enemies by archetype: goblins tiny and spiky; skeletons thin/angular; orcs wide-shouldered hunched; harpies winged and elevated (cast a ground shadow so altitude reads); trolls tall, long-armed; cultists hooded with a glowing channel circle; shield walls flat rectangular.
- Test: render each unit as a solid black shape at 40 px tall. Every archetype must be distinguishable.

**2. Value and color.**
- **Team color language:** player warband = cool/bright (blue + white banners); enemies = warm/dark (red, purple, bone). Never give enemies the player's team color.
- **Role tint bands** on player units (e.g. melee steel, ranged green, magic violet) kept subtle but consistent; matching HUD icons.
- **Tag colors:** fire = orange with ember particles, holy = gold with glow, frost = pale cyan, arcane = magenta. Tags also show as an icon above the role count in HUD.
- **Gates:** positive = blue + rounded arch + up-chevron; negative = red + jagged arch + down-chevron; promotion = gold + arrow icon; rune = element color + rune glyph. Shape always backs color (colorblind safety).

**3. Motion and telegraph.**
- Telegraphs are a **dedicated high-contrast layer** (e.g. pulsing red/white ground decals with crisp edges) that renders above unit VFX and is never used for decoration.
- Wind-up >= 0.6 s for anything that can cost > 10% of the army; >= 1.0 s for boss lane-wide attacks.
- The same attack always uses the same telegraph shape. Learnable = fair.

## 4. Crowd-specific readability

- With hundreds of units, read **masses**, not individuals: show enemy group counts as a number plate over the group, and role composition as small icons.
- Give enemy groups a ground ring or banner in their faction color so the group boundary is clear.
- Thin out decorative props on the lane when hordes are present.
- LOD: distant enemies render as simpler shapes but keep silhouette class.

## 5. Naming and tone

- Unit and boon names: short, evocative, readable at small sizes (Sunfire, Bonebreaker, Oathsworn). Avoid names that require lore knowledge to parse.
- Original IP: create our own names for realms, heroes, factions; avoid names and visual signatures tied to well-known franchises (e.g. no faction designs that closely mirror a specific tabletop or MMO property).

## 6. Readability review checklist

- [ ] Black-silhouette test at 40 px passes for all units and enemies.
- [ ] Grayscale screenshot test: threats and gates still readable.
- [ ] Colorblind simulator test (protanopia, deuteranopia, tritanopia).
- [ ] Busiest-moment screenshot (max units + boss + ability): can a new tester point to the threat in < 1 s?
- [ ] Cosmetics checked against the same tests.

---

## Sources
- Mitchell, Francke, Eng, "Illustrative Rendering in Team Fortress 2" (Valve, 2007): https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf
- Valve, "Stylization with a Purpose" (GDC 2008 slides): https://cdn.fastly.steamstatic.com/apps/valve/2008/GDC2008_StylizationWithAPurpose_TF2.pdf
- Character readability in TF2 and Overwatch (commentary): https://medium.com/@xavierck/character-readability-in-team-fortress-2-and-overwatch-68c41d454465
- Game Accessibility Guidelines, colour: https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/
- Game Developer, "Enemy Attacks and Telegraphing": https://gamedeveloper.com/design/enemy-attacks-and-telegraphing
- Koster, A Theory of Fun (patterns vs. noise): https://oreilly.com/library/view/theory-of-fun/9781449363208
