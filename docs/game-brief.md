# Game Brief — Fantasy Warband Runner (working title)

## One-liner
A high-fantasy "math-gate crowd runner" for mobile: you steer a growing warband down a lane, pass through rune gates that add, multiply or transform your units, and smash through monster hordes and multi-phase bosses. The game IS the action segment — no time-locked base builder.

## Pillars
1. **The ad is the game.** The thing players see in a trailer is the thing they play.
2. **Meaningful gates.** Gates change army composition (unit types, promotions, rune enchantments), not just a number.
3. **Readable chaos.** Hundreds of units on screen, but every threat and choice is legible at a glance on a phone.
4. **Respectful monetization.** No energy, no timers, no loot boxes, no pay-to-win. Cosmetics, a one-time supporter pack, optional rewarded ads, realm/hero expansions (also earnable).

## Core loop
- Portrait 3D, camera behind the warband. One-finger drag to steer left/right; units auto-attack.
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
