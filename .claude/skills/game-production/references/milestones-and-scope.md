# Milestones, scope, cut lists and risk

These are milestone definitions as this project uses them. They follow Lemarchand's placement of
milestones in *A Playful Production Process* (Alpha and Beta inside full production, then RC in
postproduction), adapted for a solo/small-team mobile F2P game. Industry definitions of alpha and
beta vary a lot. Several sources warn that teams must **define them explicitly and agree on them**.
These are ours.

## 1. Milestone definitions

| Milestone | Phase | Definition (ours) | Key evidence |
|---|---|---|---|
| **M0 Toys** | Ideation | 2–4 throwaway toys, each answering one question | Toy playtest notes, crowd perf spike numbers |
| **M1 Project goals** | Ideation exit | Experience + design goals written and agreed | `project-goals.md` v1 |
| **M2 Greybox "find the fun"** | Preproduction | One full greybox run on PC; 5 proofs (SKILL.md) | 2 rounds of playtests passing |
| **M3 Vertical slice** | Preproduction exit | One polished Elven Forest run + Hydra on device at perf targets | Formal playtest, perf capture, ad captures |
| **M3b Macro + schedule** | Preproduction exit | Macro overview + chart for all launch content; schedule fits in 80% of hours | Macro sheet, burndown baseline |
| **M3c Marketability signal** | Preproduction exit | CPI/creative test or structured 5-second tests | Results doc |
| **Production sprints** | Full production | 1–2 week increments, each a playable device build | Sprint reviews, burndown |
| **M4 Alpha** | Full production | **Feature complete + game sequence complete** (stubs allowed) + onboarding | Alpha checklist + formal playtest |
| **M5 Beta** | Full production exit | **Content complete**, no stubs, perf met, credits done; freeze on new content | Beta checklist |
| **M6 Soft launch** | Postproduction | 1–2 test markets; technical → retention → monetization | KPI dashboard vs. pre-set thresholds |
| **M7 Release candidate** | Postproduction | Shippable build, zero A/B bugs, store-compliant | Regression pass on device matrix |
| **M8 Gold / launch** | Release | Approved by stores; staged rollout | Store approval, rollout plan |
| **M9 Postmortem** | After | Written within 2 weeks | Postmortem doc |

**Feature vs. content:** a *feature* is a capability (gate type, boss framework, armory, daily seed,
rewarded ad hook). *Content* is the instances (Realm 3 levels, Kraken boss, cosmetic #14).
Alpha = all features. Beta = all content.

**Cerny's comparison point:** in Cerny's Method, the preproduction deliverable is a publishable
"first playable" (two polished levels plus the macro). Funding and the greenlight hinge on it.
If it doesn't show a game worth publishing, you stop. Our M3 is the same gate.

## 2. Scope math (do this at M3, recheck every sprint)

1. **Available hours** = people × focused hours/week × weeks − holidays − overhead (about 15% for
   admin, meetings, store work).
   *Example, solo part-time:* 1 × 15 h × 40 wks = 600 h − 15% ≈ **510 h**.
2. **Unit costs measured from the slice:** e.g. hours per level (layout + set dressing + tuning),
   per enemy type, per boss, per hero, per realm art kit. *Multiply first-time costs by about 0.7
   only if you have proof that pipelines got faster. Otherwise use them unchanged.*
3. **Macro total** = Σ(rows × unit costs) + systems + shell/UI + monetization + store/marketing +
   bug fixing (≥20% of production) + postproduction (≈15–20% of calendar).
4. **Rule:** the plan must fit in **≤80% of available hours**. If it doesn't, cut *before* starting
   production, using the tiers below.
5. Track the **burndown** in hours every sprint. If the projection misses the next milestone by more
   than one sprint, decide that week: cut a tier item, or move the date (and write down which).

## 3. Cut list (tiers) — prefilled for this game

The brief describes a lot of game. A credible **launch** is a subset of it. Keep this list in
`docs/production/cut-list.md` and move items between tiers only through a milestone review or a
change note.

**Tier 0: the game (cannot be cut; if one fails, the project pivots)**
- Drag-steer, add/multiply/negative gates, crowd clash, formation (melee/ranged/magic)
- Promotion + rune gates (the "meaningful gates" pillar)
- 1 hero with 2 abilities. Checkpoint boon. Boss at end of run.
- Readability at about 300 units on a mid-range phone
- Retry loop, results screen, save

**Tier 1: launch target (cut only at the Alpha review)**
- 2 realms (Elven Forest, Undead Marsh), about 10–15 levels each, 2 bosses (Hydra, Lich King)
- 5–6 enemy types. 2 heroes.
- Armory upgrades, bestiary codex
- Daily seeded run (cheap once seeds work, and good for retention)
- Supporter pack, a small set of cosmetics, rewarded ads (optional, player-initiated)

**Tier 2: first updates (build after launch; stub nothing for these)**
- Realm 3 Dwarven Mines + Siege Giant. Realm 4 Dragon Peaks + Bone Dragon.
- Endless mode (unless trivially derived from the daily seed system)
- Heroes 3–4. Dark cultists (convert mechanic, high complexity). Shield walls.
- Kraken bridge fight (unique set piece = expensive)

**Tier 3: someday / next game**
- Anything multiplayer or social beyond leaderboards, base building (excluded by the brief anyway),
  narrative campaign with cutscenes

**Cutting heuristics:** cut whole rows (a realm, a boss) rather than thinning quality everywhere.
Cut before art investment (Uncharted 2 cut levels early "enough"). Prefer cutting features over
content variety. Never cut playtesting, performance work, or postproduction time to make room.

## 4. Marketability gate (M3c)

Our pillar 1 ("the ad is the game") and the genre make acquisition cost a first-class risk.

- **Cheap version (no budget):** cut 3–4 15-second clips of *real* slice gameplay. Show them, mixed
  with 3 competitor ads, to 15–20 target players. Ask "which would you install?" and "what is this
  game about?" The pass mark: ours is chosen at or above the competitor median, and the description
  mentions fantasy army/gates.
- **Paid version:** 4 creative variants, one variable each. Short campaign (about 6 days, once the
  ad network's learning phase settles in 3–4 days). Store page or a playable build. Read CTR, IPM and
  CPI. Vendor rules of thumb from hyper-casual (e.g. CPI in the mid-$0.30s+ US being a warning sign)
  **don't transfer directly** to hybrid-casual or mid-core fantasy. Compare against our own target
  LTV instead, and against 2–3 genre peers if we can get data.
- **Interpretation:** high CPI may mean weak demand, an expensive audience, the wrong platform or
  poor creative execution. Change one variable before concluding. Weigh it together with engagement
  from remote playtests.

## 5. Soft launch KPIs (M6)

Write thresholds **before** soft launch. These are reference points, not laws:

| Metric | Reference | Notes |
|---|---|---|
| D1 retention | GameAnalytics 2025 median about 22%, top 10% about 40%; one practitioner "go" band 28–32% Android casual | Below ~25% after 3 builds → fix the first session or pivot |
| D7 retention | Median about 4%, top 10% about 12%; practitioner "go" ~7–8%+ | Flat across 2 iterations → deepen meta |
| D30 | Practitioner floor ~3% | Needs 30+ days of data |
| Crash-free sessions | ≥ 99.5% | Technical phase gate |
| FTUE completion | > 80% reach end of first run | Funnel from remote tests |
| Payer conversion | ~1–2% typical, ~5% strong (F2P); we expect lower with no energy/loot boxes | Supporter pack attach rate matters more |
| LTV vs CPI | LTV ≥ CPI in the main market | Our model monetizes lightly, so organic/creator reach matters more |

**Structure:** technical cycles (stability, cold start, device coverage) → retention cycles (D1, then
D7/D30) → monetization (only once retention is stable) → optional scale test. Typical length: 4–12
weeks. The median is around 40 days. Use 1–2 markets: one that resembles target payers (e.g. Canada,
Australia, Nordics) and one cheap-install market for volume. About 1,000 installs per test cell is
needed for a readable D1. Budgets for paid soft launches run from roughly $10k (lean) to $100k
(full). A small team can run a cheaper, organic-heavy soft launch, accepting noisier data.

**Respectful-monetization check:** our pillar 4 rules out the usual levers (energy, timers, loot
boxes). Decide in the project goals what "commercially OK" means for us (e.g. covers costs by month
X, or attach rate Y% on supporter pack), so a soft-launch "failure" by F2P benchmarks isn't misread.

## 6. Bug severity (from Alpha)

| Class | Meaning | Ship? |
|---|---|---|
| A | Crash, progress/save loss, purchase failure, blocker, store-policy violation | Never |
| B | Major function broken, severe perf drop, wrong reward, misleading gate | Not at RC |
| C | Minor function or visual issue with a workaround | Triage |
| D | Cosmetic, polish | Backlog |

Track in a spreadsheet (ID, build, steps, expected/actual, class, owner, status, device). The
book's companion site has a simple template.

## 7. Risk register — prefilled

Score: Likelihood (1–5) × Impact (1–5). Red ≥ 15, amber 8–14, green ≤ 7. Review at every
milestone and whenever a sprint slips.

| ID | Risk | L | I | Score | Mitigation | Trigger / check | Owner |
|---|---|---|---|---|---|---|---|
| R1 | Crowd sim + rendering can't hold 30 fps at ~300 units on mid-range Android in Godot | 3 | 5 | 15 | T4 tech spike in ideation; MultiMesh + data-oriented sim; LOD/impostors; cap visible units and show the count as a number | Device fps at M2/M3 | Tech |
| R2 | Gates collapse to "pick the bigger number" (pillar 2 fails) | 3 | 5 | 15 | Counter-driven enemies; gate pick-rate metrics; design pairs where composition beats count | M2 proof #2 | Design |
| R3 | Readability breaks under chaos on small screens | 3 | 4 | 12 | Readability pass per realm; silhouette/color rules; small-phone tests | Playtest tag `LOST` | Art/Design |
| R4 | Scope: 4 realms, 5 bosses, 3 modes, meta > available hours | 5 | 4 | 20 | Tiered cut list; launch with Tier 1; burndown | M3 scope math | Production |
| R5 | High CPI / saturated genre; game doesn't stand out | 4 | 4 | 16 | Marketability gate M3c; fantasy army + transformation gates as the hook in creative | Creative test | Marketing |
| R6 | Respectful monetization doesn't cover costs | 3 | 3 | 9 | Define the commercial goal up front; supporter pack + cosmetics; low burn | Soft launch | Business |
| R7 | Solo art throughput (Blender low-poly, 4 realm kits) | 4 | 3 | 12 | Modular kits; shared rigs; asset packs where they fit the style; cut realms | Slice art hours | Art |
| R8 | Boss bespoke mechanics (Hydra regrow, Lich raise, Kraken bridge) costly | 3 | 3 | 9 | Shared boss framework; one new boss tech per boss max | Hydra hours in slice | Tech |
| R9 | Store review rejections (ads SDK, privacy, age rating) | 2 | 3 | 6 | Compliance checklist at Beta; 1–2 weeks slack | RC | Production |
| R10 | Burnout / motivation loss (solo) | 3 | 5 | 15 | Hour cap; weekly build shows; rest after milestones; scale down, not up | 2 weeks overtime in a row | Everyone |
| R11 | Godot 4 mobile export/perf quirks (renderer, thermal) | 3 | 3 | 9 | Pin version; test Compatibility vs Mobile renderer early; device matrix of 3 | M3 | Tech |

## 8. Agile in a small team

- Backlog = macro chart rows broken into tasks + system tasks + bugs. Sprint = 1–2 weeks.
  Review = play the build on device. Retro = 3 lines: keep, stop, try.
- **Definition of done** (development): on device, perf budget held, no new errors, committed,
  played by someone else if player-facing. **Stakeholder done** (milestone): passes the milestone
  checklist.
- Agile and PPP agree: working build over specs, change as opportunity, maximize work not done,
  concentric/incremental delivery. PPP adds what agile lacks for games: phase-specific questions,
  the vertical slice, and the macro as a map.

## Sources

- Lemarchand, *A Playful Production Process*, ch. 19–21, 27–29, 31–34 (TOC): https://www.gbv.de/dms/weimar/toc/1740945166_toc.pdf
- Uncharted 2 postmortem (scope, cuts, crunch, no postproduction): http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-March-2010-Uncharted-2-Postmortem.pdf
- Jak X postmortem (content natural selection, test plan lesson): http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-February-2006-Jak-X-Postmortem.pdf
- Cerny Method: https://www.slideshare.net/holtt/cerny-method
- Milestone terminology varies; define your own: https://gamesbrief.com/?p=13022 and https://mycours.es/gamedesign2021/milestone-beta/ and https://dougpennant.substack.com/p/pre-production-alpha-what
- Postmortem studies (scope and feature creep as top problems): https://www.arxiv.org/pdf/2009.02440 , https://www.gamedeveloper.com/business/what-went-wrong-learning-from-past-postmortems , https://gamedeveloper.com/audio/dissecting-the-postmortem-lessons-learned-from-two-years-of-game-development-self-reportage
- Derek Yu, "Finishing a Game": https://makegames.tumblr.com/post/1136623767/finishing-a-game
- Clinton Keith, *Agile Game Development*: https://www.mountaingoatsoftware.com/books/agile-game-development-build-play-repeat and course notes https://cs.ccsu.edu/~stan/classes/CS415/notes/02-Scrum.html
- Soft launch: https://a16z.com/mobile-game-soft-launch/ , https://gamegrowthadvisor.com/blog/2025-12-16-mobile-soft-launch-complete-guide/ , https://www.gamedeveloper.com/business/4-soft-launch-metrics-that-matter-to-the-success-of-your-mobile-game , https://gamedevreports.substack.com/p/gameanalytics-mobile-gaming-benchmarks
- Marketability testing: https://gameworldobserver.com/2023/09/22/what-is-marketability-games-engagement-cpi-test-bytebrew , https://supersonic.com/learn/blog/building-and-improving-creatives-for-marketability-testing-a-hyper-casual-developers-guide/ , https://appagent.com/blog/how-to-find-a-game-market-fit-early-and-efficiently/
