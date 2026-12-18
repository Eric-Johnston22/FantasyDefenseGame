# Game Brief — Fantasy Warband Runner (working title)

## One-liner
A high-fantasy "math-gate" defense for mobile: your warband holds the road in front of its keep while rune gates that add, multiply or transform your units slide down the side lanes and monster hordes and multi-phase bosses march down the middle. You shift the army across the road to catch the gates you want, then brace for the wave. The game IS the action segment — no time-locked base builder.

## Pillars
1. **The ad is the game.** The thing players see in a trailer is the thing they play.
2. **Meaningful gates.** Gates change army composition (unit types, promotions, rune enchantments), not just a number.
3. **Readable chaos.** Hundreds of units on screen, but every threat and choice is legible at a glance on a phone.
4. **Respectful monetization.** No energy, no timers, no loot boxes, no pay-to-win. Cosmetics, a one-time supporter pack, optional rewarded ads, realm/hero expansions (also earnable).

## Tone and setting (D26, 2026-12-18)
The whole game follows **classic fantasy tropes**: high fantasy and low fantasy, with **a little
grimdark**.
- **Tropes are the rules.** Every unit, enemy, element, card and boss does what a fantasy fan
  expects it to do:
  - trolls fear fire, and the dead fear holy light
  - kobolds are crafty trap-makers, and ogres smash walls
  - wood burns, and stone doesn't
  When designing anything, ask "what would a fantasy fan expect?" and do that. Depth comes from
  how the tropes combine, never from breaking them.
- **High fantasy** gives the wonder: runes, holy orders, heroes, dragons, elemental magic.
- **Low fantasy** gives the grit of a real siege: militia with spears, mud, rope-and-timber engines,
  ladders, cracked walls, a keep that can fall.
- **A little grimdark** sets the mood: the odds are hopeless (D23), the vanguard is meant to die,
  the dead don't stay buried, and every victory costs something. It's grim through stakes,
  palette and writing, not gore, so a broad mobile audience can still play.
- **Our own world:** we use the tropes, never another franchise's lore, names or look.

## Core loop
- Portrait 3D, camera behind the warband and its keep. One-finger drag shifts the army left/right; units auto-attack.
- **Siege pivot (decided 2026-12-16, D13, on trial; `docs/siege-design.md`):** the core loop is now a siege roguelite. Waves march on a keep with three wall rings; the army holds the line in front of the standing wall and falls back when it breaks; lose = the keep falls, win = survive every wave. Between waves you draft 1 of 3 cards: towers on build spots, soldiers, runes, masons, barracks. Gates are parked (the runner run stays in the repo); siege engines are next. **Vanguard (D16, 2026-12-17):** the army outside the walls is spent, not grown: 3 reinforcement orders, Glory for each wave it holds, and a one-time retreat that garrisons the wall. **Autochess fights (D14/D15, 2026-12-17):** one wide road; the army's line widens as it grows until it fills the road, and the wave fights itself; you tap Brace / Volley / Charge on cooldowns; the hero guards the keep and only fights once the horde breaks through to it. The bullets below describe the gate runner and hold where they don't conflict.
- **The hero is the player's gun (decided 2026-12-14, D12):** it auto-fires straight down its lane, so where you stand is what you shoot. Shooting a +N gate grows it, and a cursed -N gate climbs to 0 and flips into a reward (hero bolts only; archers shoot the horde). The melee line has two buttons: **Brace** (hold: shields locked, half damage taken and dealt) and **Charge** (tap when the wave is in reach: strike + knockback, then a cooldown). This is where we differ from other math-gate shooters: the army has a real melee line with its own skill moment.
- **Defense layout (decided 2026-12-13 after the first self-playtest, D11):** the army never advances; it holds a line in front of its keep. The road has three lanes: gates slide toward the army down the left and right lanes, horde waves march down the middle and swing out to hit the army wherever it stands. Fights can't be dodged; the gates you caught decide what army meets the wave. Loss = army reaches 0.
- Gates: `+12 Militia`, `x2 Archers`, `-8` (cursed), promotion (`Militia -> Knights`), rune (`+Fire to arrows`).
- Formation: melee front (blocks/absorbs), ranged mid (single target, anti-air), magic back (AoE, support).
- Hero leads the warband with 1–2 cooldown abilities (e.g. Battlemage: Meteor, Time Slow; Paladin: Shield Wall, Holy Nova).
- Shootable road objects: runestones, chests, caged prisoners, cursed gates that flip from negative to positive.
- Runs ~3–5 min: 3 segments, checkpoint boon choice (1 of 3), boss at the end.
- Modes: campaign realms (Elven forest, Dwarven mines, Undead marsh, Dragon peaks), endless, daily seeded run.

## Enemies (counter-driven)
Goblin swarm (AoE), skeletons (reassemble unless holy/fire), orc brutes (tanky), harpies (flying, ranged only), trolls (regen unless fire), dark cultists (convert units), shield walls (block frontal projectiles).
Bosses: Bone Dragon (breath sweep), Hydra (per-head HP, regrow unless burned), Siege Giant (boulders, craters), Lich King (raises your dead), Kraken (bridge fight).

## Meta (small)
Armory (permanent upgrades from run gold), hero roster, bestiary codex, cosmetics.

## Tech direction
- Engine: **Godot 4.x** (GDScript first; C#/GDExtension only where profiling demands).
- Art: low-poly stylized 3D made in **Blender**, exported as glTF.
- Target: Android + iOS, mid-range phones, 60 fps goal / 30 fps floor. Prototype on PC first with placeholder shapes.
- Crowd rendering via MultiMesh / instancing; data-oriented unit simulation.

## Current stage
Ideation → early preproduction. Next milestone: PC greybox prototype ("find the fun").
