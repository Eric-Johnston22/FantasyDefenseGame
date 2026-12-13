---
name: game-design
description: Game design craft for the fantasy math-gate crowd-runner (Godot 4, portrait mobile). Covers design frameworks (MDA, Self-Determination Theory, flow, Schell's lenses, Koster, Meier's interesting decisions, Lemarchand's experience goals), crowd-runner and horde-survival genre lessons, army roles and counters, enemy/boss/hero/boon design, gate math and difficulty curves, Armory economy, DPS/EHP modeling, game feel/juice, one-finger portrait UX and onboarding, fantasy theming and readability, and ethical monetization including loot-box regulation. Use when designing or reviewing mechanics, gates, enemies, bosses, hero abilities, boons, levels, balance numbers, economy/Armory, HUD/controls/FTUE, juice, or any monetization proposal; when writing design docs; or when evaluating a proposal against the game's four pillars.
---

# Game Design Skill: Fantasy Warband Runner

The game (see `docs/game-brief.md`): a high-fantasy math-gate crowd runner. Portrait 3D, one-finger lateral steering, auto-attacking warband (melee front, ranged mid, magic back), a hero with 1–2 cooldown abilities, gates that add/multiply/transform units, shootable road objects, 3 segments + 2 boon checkpoints + boss in 3–5 minutes. Meta: Armory, heroes, codex, cosmetics.

## The four pillars (the tie-breakers)

1. **The ad is the game.** What a trailer shows is what players play in their first hour.
2. **Meaningful gates.** Gates change army *composition* (types, promotions, runes), not just a number.
3. **Readable chaos.** Hundreds of units, but every threat and choice is legible at a glance on a phone.
4. **Respectful monetization.** No energy, timers, loot boxes, or pay-to-win.

When two good ideas conflict, the pillar decides. Priority for conflicts inside the action: **Readability > Decision quality > Spectacle > Content volume.**

## Experience goals (Lemarchand-style; every feature must serve one)

1. "My warband visibly snowballs because of *my* choices."
2. "I can tell in under a second what each gate does and what threat is coming."
3. "When I lose, I know what I would do differently."
4. "One more run" feels like my choice, not the game's pressure.

## How to use this skill

1. Read the brief and any existing design docs in `docs/` for the area you are touching.
2. Pick the relevant reference file(s) below; do not load all of them by default.
3. For new features, draft with a template from `references/design-doc-templates.md`.
4. Run the **Proposal evaluation** below and report results as a short table.
5. Put numbers in named parameters with formulas (see balance), never as unexplained magic values.
6. Be specific: name the enemy, gate, realm, segment, and the decision it creates.

## Reference map

| File | Read when |
|---|---|
| `references/frameworks.md` | Critiquing a design; framing goals; MDA trace; SDT; flow; Schell lenses; Koster; Meier |
| `references/crowd-runner-genre.md` | Pacing a run; learning from Count Masters / Mob Control / 4X ad runners / Vampire Survivors / Brotato |
| `references/combat-enemies-bosses.md` | Unit roles, counters, enemy archetypes, boss phases, hero abilities, boon system |
| `references/balance-and-math.md` | Gate values, crossover math, number caps, Lanchester, EHP/TTK, boss HP, difficulty curves, Armory economy, spreadsheet workflow |
| `references/mobile-ux.md` | Controls, HUD layout, thumb zones, readability, sessions, FTUE, accessibility |
| `references/game-feel.md` | Juice, steering feel, camera, audio, haptics, VFX budgets |
| `references/fantasy-theming-readability.md` | Trope-to-mechanic mapping, realm identity, silhouette and color language |
| `references/monetization-ethics.md` | Any store, ad, pricing, or reward proposal; loot box regulation |
| `references/design-doc-templates.md` | Writing one-pagers and enemy/boss/boon/gate/hero/level/playtest docs |

## Core principles

### Decisions
- A game is a series of interesting decisions (Meier). Every gate pair, boon offer, and ability press should have a situation where each option is right.
- **Composition beats arithmetic.** After realm 1, most gate pairs should be decided by the *upcoming threat* (previewed in the segment banner), not by which number is bigger.
- **Preview before the check.** Show upcoming enemy icons before the gates that counter them. Uninformed choices are coin flips.
- **Two answers per problem** (skeletons: holy *or* fire; shield walls: magic *or* melee). Preserves autonomy and build variety.
- **Soft counters by default** (1.5–3x efficiency swing). Hard counters only when the run guarantees access to the answer first.

### Readability
- Silhouette first, then value/color, then motion. Never color alone; pair with shape/icon.
- Environment muted; units, gates, telegraphs saturated. Telegraphs live on their own top layer.
- Threats and gates in the upper two-thirds of the screen; the thumb lives at the bottom.
- Read masses, not individuals: number plates on groups, role counts in the HUD.

### Feel
- Each core action (gate, clash, ability, boss hit) gets layered feedback within 100 ms, proportional to its importance.
- Juice never hides information. Cut juice before cutting readability or frame rate (60 target, 30 floor).
- Steering must feel good with capsules in the greybox before any art.

### Numbers
- Gate crossover `N* = a / (k - 1)`: put additive-vs-multiplier pairs near the expected crowd.
- Multipliers: max one per row; x2/x3 general, x1.5–x2 role-specific (ranged scales like Lanchester's square law).
- Best/worst path ratio 1.5–2.5 per segment, ≤ 4x per run. Promotions convert count into power to keep counts sane.
- Render cap with banner stacks; the displayed count stays truthful.
- Difficulty: sawtooth across levels (`B(L) = B0 * g^(L-1)`, g ≈ 1.06–1.10, realm resets with new mechanics); intensity sawtooth inside a run.
- Economy: one soft currency, upgrade cost `100 * 1.25^n`, 1–3 runs per upgrade, capped tracks so skill stays the main lever.

### Motivation and respect
- Serve competence, autonomy, relatedness (SDT); avoid compulsion loops.
- Failure is legible: the defeat screen names the check and the counters.
- No energy, timers, loot boxes, premium currency, pay-to-win, urgency offers, interstitials, or fake ads.
- Leaderboard modes (daily seeded run) use normalized loadouts, no ad revives.

## Proposal evaluation (run for any design proposal)

Score each row **Pass / Concern / Fail** with one line of reasoning. Any Fail on a pillar blocks the proposal until redesigned.

| # | Check | Question |
|---|---|---|
| P1 | Ad is the game | Would this look good in a real gameplay trailer, and is it in the shipped game exactly as shown? |
| P2 | Meaningful gates | Does it create or enrich composition decisions (not just bigger numbers)? |
| P3 | Readable chaos | Can a new player read it in < 1 s on a 6-inch phone, sound off, colorblind? |
| P4 | Respectful monetization | Does it avoid selling power, randomness, or relief from friction? |
| E | Experience goal | Which of the 4 goals does it serve? |
| M | MDA trace | Mechanic -> dynamic -> aesthetic is coherent and the aesthetic is one we target? |
| D | Decision quality | Is there a situation where each option is best? Is the choice informed? |
| C | Controls | Still one finger? No new gestures? Thumb-zone safe? |
| N | Numbers | Formula-driven? Interaction with multipliers, render cap, curve checked? |
| F | Feel | Feedback defined? VFX/perf cost declared? |
| S | Scope | Can a solo/small team build and tune it? Smallest testable version? |
| T | Test | What playtest result would make us cut it? |

Output format for reviews:
```
## Evaluation: <proposal>
| Check | Result | Note |
...
**Verdict:** Accept / Revise / Reject
**Top 3 changes:** ...
**Greybox test:** ...
```

## Design checklists

### New gate type
- [ ] Operation defined as a formula on army state (counts by role, tags).
- [ ] Label is one short token + icon; shape backs color.
- [ ] Crossover or situational value analysis written; the other side of the pair is sometimes better.
- [ ] Max impact on count checked vs. render cap and the 4x run spread.
- [ ] Juice entry and sound defined.

### New enemy
- [ ] Forces a decision (gate preference, lane position, ability timing, shooting priority).
- [ ] Passes 40 px black-silhouette test; telegraph ≥ 0.6 s for big damage.
- [ ] Counters listed (soft/hard) with guaranteed access if hard.
- [ ] Distinct feedback when the counter works (e.g. skeleton fails to reassemble).
- [ ] Pairs interestingly with ≥ 2 other archetypes.
- [ ] Codex hint written.

### New boss
- [ ] 2–3 phases; each adds or twists one learned pattern.
- [ ] Every big attack: telegraph -> one-finger response -> reward window.
- [ ] Weak point opens as a consequence of its own attacks.
- [ ] HP from `DPS_expected × T_target × uptime`; 45–75 s; counter comp 25–35% faster, non-counter still winnable.
- [ ] Steering stays relevant in the arena.
- [ ] Defeat screen messages for top failure causes.

### New hero ability
- [ ] Cooldown 15–30 s; impact visible at a glance.
- [ ] Clearly better in some segments than others.
- [ ] Big tap button (≥ 64 pt), no gesture; auto-cast option within 10–25% of manual value.

### New boon
- [ ] ≤ 12 words + icon; "best pick" run state exists; no trap.
- [ ] Changes *how* the army plays, not just count.
- [ ] Synergy tags, rarity, and offer weighting defined; telemetry targets set.

### New level
- [ ] Teaching role: introduce / develop / twist / combine.
- [ ] Budget from curve; intensity sawtooth across segments; breather after bosses.
- [ ] Simulated P10/P50/P90 army at checkpoints; first-attempt win-rate target set.

### UI / UX change
- [ ] Critical info in upper two-thirds; touch targets ≥ 44 pt (≥ 64 pt in combat).
- [ ] Safe areas respected; left-hand mirror; works with sound off.
- [ ] No extra taps between "Retry" and playing.

### Monetization proposal
- [ ] Run the checklist in `references/monetization-ethics.md` §4. Any power-for-money, randomized purchase, premium currency, or urgency pattern is an automatic Reject.

## Greybox priorities ("find the fun")

The next milestone is a PC greybox with placeholder shapes. Prove, in this order:
1. Steering a crowd of capsules feels good (spring smoothing, crowd ripple, camera framing).
2. Gate pairs produce real decisions: arithmetic pairs near crossover, then one composition pair tied to a previewed threat (e.g. fire runes -> trolls/skeletons; harpies -> archers once harpies exist).
3. Clash and attrition read clearly; ranged pre-contact fire matters.
4. One boon checkpoint changes how the next segment plays.
5. One 2-phase boss with telegraphs and a weak point.
6. 10 consecutive runs remain fun with zero art. If not, change rules, not visuals.

Instrument from day one: gate pick rates, cause of death, army size per checkpoint, run duration.

## Anti-patterns to flag immediately

- Gate pairs where one side always wins (pick rate > 85%).
- Mechanics only explainable by text popups.
- Hard counters without guaranteed access.
- Long bosses (> 90 s) with auto-attack and little steering.
- Effects that hide telegraphs; shake during telegraphs.
- Numbers growing past readability (x50 gates, 5-digit counts).
- Difficulty spikes that coincide with an ad/revive prompt.
- Any feature that needs a second finger or a gesture during combat.
- Copying specific content, names, or layouts from reference games (analyze mechanics only; the game is original).

## Writing style for design output

- Paraphrase sources; cite URLs. At most one short attributed quote per document.
- Lead with the decision or recommendation; then the reasoning; then numbers.
- Prefer tables for parameters, phases, and comparisons.
- Mark assumptions and starting values clearly as "greybox, tune later".

## Sources
- Game brief: `docs/game-brief.md`
- MDA paper: https://users.cs.northwestern.edu/~hunicke/MDA.pdf
- SDT and games (Ryan, Rigby, Przybylski 2006): https://link.springer.com/content/pdf/10.1007%2Fs11031-006-9051-8.pdf
- Sid Meier, Interesting Decisions (GDC 2012): https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions
- Lemarchand, A Playful Production Process: https://penguinrandomhouse.com/books/675860/a-playful-production-process-by-richard-lemarchand
- Jonasson & Purho, Juice It or Lose It: https://gdcvault.com/play/1016487/
- Gate runner design (PocketGamer.biz): https://www.pocketgamer.biz/the-method-in-the-madness-how-to-make-a-successful-gate-runner-game/
- Lanchester's laws: https://en.wikipedia.org/wiki/Lanchester%27s_laws
- Hoober, how users hold mobile devices: https://uxmatters.com/mt/archives/2013/02/how-do-users-really-hold-mobile-devices.php
- Valve, Illustrative Rendering in TF2: https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf
- FTC guidance on HoYoverse loot-box settlement: https://ftc.gov/business-guidance/blog/2025/01/level-tips-businesses-ftcs-settlement-genshin-impact-developer-hoyoverse
- Full source lists are at the end of each reference file.
