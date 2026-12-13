# Genre Analysis: Crowd Runners, Math-Gate Games, Horde Survival

Mechanics-only analysis of reference games so we can learn what makes them satisfying. **We are making an original game:** do not copy names, art, UI layouts, level layouts, or specific content from these titles.

---

## 1. Hyper-casual crowd runners (e.g. Count Masters, Crowd Evolution, Tall Man Run)

**Structure (as commonly observed).** Character or crowd runs forward automatically; player drags left/right; paired gates add, subtract or multiply the crowd; obstacles remove members; level ends in a clash with an enemy crowd or a scoring staircase. Levels are ~30 seconds.

**Why it works.**
- **Instant legibility.** The whole rule set is visible in one frame: a number on a colored gate. Industry commentary on gate runners stresses exaggerated, unmissable visual change as the hook, and notes that short clips showing many transformations make cheap, effective ads.
- **Visible accumulation.** The crowd *is* the score. Growth is spatial, not a counter.
- **Binary micro-decisions at high tempo.** Left or right every few seconds; low cognitive cost, constant agency.
- **Clash payoff.** Two crowds annihilate 1:1; the remainder count is a satisfying "did I make it?" moment.

**Weaknesses we must fix (our pillars target these).**
- **Shallow decisions.** Usually one gate is obviously better (bigger number). Pillar 2 answers this with composition-changing gates.
- **No skill expression after level ~20.** Mastery ceiling is low; retention leans on new skins and meta.
- **Number explosion.** Multiplicative chains produce absurd counts; games hide it with caps or by resetting each level.

## 2. Hybrid-casual evolution (e.g. Mob Control)

**Observed pattern.** A hyper-casual core (shoot/spawn a crowd through multiplier gates toward an enemy base) wrapped in mid-core meta: unlockable unit types, cards/upgrades, a base or chest progression, and PvP-flavored framing. Reported coverage describes Mob Control starting as a hyper-casual prototype and evolving into a hybrid title with a small team over many months, with revenue still weighted toward ads and a deeper metagame borrowed from casual games.

**Lessons.**
- The core loop sustains for years only if the meta gives it new *reasons* to be played (new unit types change the gate math).
- Hybrid titles add unit variety on top of the gate loop; this validates our composition gates.
- Retention drivers in those games often include timers and chest mechanics we refuse (Pillar 4). Our substitutes: realms, heroes, codex, daily seeded run, endless leaderboard.

## 3. The shooter-runner segments of 4X ad games

**Observed pattern.** Several large 4X/base-builder titles advertise a lane shooter where a squad shoots numbered gates and barrels to grow, then fights a horde. In the shipped games this segment is reportedly a small fraction of play; players complain the ads misrepresent the game. The UK ASA upheld a complaint against at least one zombie-survival game for ads that differed materially from available gameplay.

**Why the ads work (mechanics).**
- **Shootable gates:** gates that change value when shot add a second verb (aim/positioning) to steering.
- **Escalation visible in 5 seconds:** squad 1 -> 50 -> 200; horde density rises in step.
- **Near-failure framing:** the ad often shows a "wrong" choice, provoking viewers to think they could do better.

**Our response (Pillar 1: the ad is the game).**
- Every trailer shot must come from real gameplay of a shipped mode, unmodified rules. Store creatives must pass the "can a new player do this in their first hour?" test.
- Shootable road objects are in the core loop (runestones, chests, caged prisoners, cursed gates that flip) — exactly the verb these ads sell.
- "Near-failure" moments are real design beats: segment 3 should frequently feel close.

## 4. Horde survival / bullet heaven (Vampire Survivors, Brotato)

**Vampire Survivors (as analyzed by reviewers).**
- Auto-attack; the player's only verb is movement. Depth lives in **level-up choices** (pick 1 of 3–4 random offers) and positioning.
- The game pauses during choices, so a frantic game still allows considered decisions.
- Randomness is *managed*: banish/reroll/skip tools turn bad luck into a player-facing decision.
- Item combinations unlock evolutions; the UI flags when an offered item completes a combo. Discovery and Expression drive replay.
- Strong reward audio/visual cues (chimes, chest openings). Some commentators link these cues to gambling-industry techniques; take the satisfaction lesson but not slot-machine pacing of real-money rewards.

**Brotato (from community analysis).**
- Short timed waves with a shop between waves; build identity forms early (players commit to a weapon class by about wave 3–5).
- Sustain (lifesteal/regeneration) is a soft requirement by mid-run — a known "check" players learn.
- Rerolls cost resources and escalate, so rerolling is a real decision.
- Pivoting builds mid-run is usually worse than committing: commitment is rewarded.

**Lessons for us.**
- Our boon checkpoints are the level-up screens: **pause the run**, offer 3, allow 1 reroll per run (Armory can add more). See `combat-enemies-bosses.md`.
- **Synergy signposting:** highlight boons that synergize with the current army composition or runes.
- **Known checks:** each realm should have 1–2 learnable checks (e.g. "you need anti-air by the harpy segment") that the game teaches through the codex and defeat screen.
- **Commitment:** reward leaning into a composition (e.g. archer-count thresholds that unlock volley boons).

## 5. Pacing curves across the genre

**Within a run (sawtooth).** Practitioner writing on pacing treats it as the ratio of intensity to rest, and recommends a sawtooth over a steady ramp: build tension, release, rebuild higher.

Target intensity profile for a 4-minute run (0 = rest, 10 = peak):

| Time | Beat | Intensity |
|---|---|---|
| 0:00–0:15 | Start, first gates, trivial enemies | 2 |
| 0:15–1:00 | Segment 1: gates + light horde | 4 -> 6 |
| 1:00–1:10 | Checkpoint boon (paused) | 0 |
| 1:10–2:10 | Segment 2: new enemy archetype + composition test | 5 -> 7 |
| 2:10–2:20 | Checkpoint boon | 0 |
| 2:20–3:20 | Segment 3: combined threats, near-failure | 6 -> 8 |
| 3:20–4:20 | Boss: 2–3 phases | 7 -> 10 |
| 4:20+ | Victory, loot, gold tally | 1 |

**Across levels.** Introduce, develop, twist, combine; insert a "victory lap" easier level after each boss/realm milestone (players replay a mechanic they now master — feels like growth).

## 6. Readability lessons from the genre

- **One number per gate**, large, high-contrast; color = sign (blue/green good, red bad) *plus* shape/icon (never color alone).
- **Gate preview distance:** next gate visible ~2–3 seconds before contact at run speed.
- **Crowd as health bar:** the size of the warband *is* the HP readout; show an exact count above the leader.
- **Enemy count readable as a number** on the enemy crowd before the clash.
- **Telegraph threats from the top of the screen** (portrait camera gives a long forward view; use it).

## 7. What to avoid from the genre

- Interstitial ads after every level (Pillar 4: rewarded-only).
- Fake difficulty spikes that push an ad-revive.
- Absurd multipliers (x50) that make every other gate irrelevant.
- Ads showing gameplay we do not have.

---

## Sources
- PocketGamer.biz, "The method in the madness: how to make a successful gate runner game": https://www.pocketgamer.biz/the-method-in-the-madness-how-to-make-a-successful-gate-runner-game/
- GameDev.net, "Admiring the Game Design in Hyper-Casuals": https://www.gamedev.net/articles/game-design/game-design-and-theory/admiring-the-game-design-in-hyper-casuals-r5146/
- Count Masters App Store listing (core loop description): https://apps.apple.com/us/app/count-masters-crowd-runner-3d/id1568245971
- PocketGamer.biz, "Mob Control: hybridising a hypercasual hit": https://www.pocketgamer.biz/mob-control-hybridising-a-hypercasual-hit
- maf.ad, Mob Control analysis: https://maf.ad/en/blog/mob-control-analysis-hybrid-casual/
- Naavik, Evolution of hybridcasual: https://naavik.co/deep-dives/evolution-of-hybridcasual-deepdive/
- Voodoo, hybrid casual: https://blog.voodoo.io/articles/hybrid-casual
- Gamewave investigation on Last War ads (FR): https://gamewave.fr/last-war-survival-game/last-war-est-il-fake-le-jeu-mobile-a-succes-est-il-une-gigantesque-arnaque-deguisee/
- Notebookcheck on a game built from fake-ad mechanics: https://www.notebookcheck.net/Someone-actually-made-one-of-those-fake-ad-games-and-it-s-pretty-good.1188256.0.html
- UK ASA ruling (Omnilojo / Dark War Survival): https://www.asa.org.uk/rulings/omnilojo-pte-ltd.html
- Epic Games Store, how Vampire Survivors built a genre: https://store.epicgames.com/news/vampire-survivors-built-genre-autoshooter-bullet-heaven
- Vampire Survivors banish mechanic analysis: https://gmdq.substack.com/p/vampire-survivors-banish-mechanic
- The Conversation on Vampire Survivors and gambling psychology: https://theconversation.com/vampire-survivors-how-developers-used-gambling-psychology-to-create-a-bafta-winning-game-203613
- Brotato build guide (community): https://choostgames.com/blog/brotato-build-guide/
- Rogueliker Brotato guide: https://rogueliker.com/brotato-guide/
- Mike Stout, "Trinity Part 6: Intensity Ramps": https://www.gamedeveloper.com/design/trinity-part-6-intensity-ramps
- Bugnet, difficulty curves (sawtooth): https://bugnet.io/blog/difficulty-curves-how-to-get-them-right
- Game Developer, "Pacing Problems in Game Design": https://www.gamedeveloper.com/design/pacing-problems-in-game-design
