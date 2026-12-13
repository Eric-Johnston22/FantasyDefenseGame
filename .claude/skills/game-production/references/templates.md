# Templates

Copy these into `docs/production/...`. They are adapted for this project, in the spirit of
Lemarchand's companion templates (macro chart, burndown, playtest survey, bug tracker at
playfulproductionprocess.com/templates). They are not copies of them. Example rows are pre-filled
for Fantasy Warband Runner. Replace them as the design evolves.

---

## 1. Project goals (`docs/production/project-goals.md`)

```markdown
# Project Goals — v<N> (<date>)
Change log: <date> — <what changed, why, decided at which review>

## Experience goals (what players feel / do / come to understand)
Write each as: "Players will <feel/do/understand> <specific thing> when/because <situation>."
Each must be observable in a playtest.

1. Players feel a surge of power as their warband snowballs through good gates, and gasp when a
   multiplier lands. (Observe: reactions at x-gates; "best moment" answers.)
2. Players feel clever when they read a threat ahead and reshape their army to counter it — choosing
   `+Fire to arrows` before trolls over a bigger number. (Observe: composition-gate pick rate when correct.)
3. Even in the densest moment, players always know where their army is, what is coming, and where the
   next gates are. (Observe: `LOST` tag rate; post-run recall.)
4. Players finish a run wanting one more, and never feel blocked by a timer or paywall.
   (Observe: retry within 5 s; survey Q6.)
5. Each realm feels like a distinct fantasy place with its own enemies and puzzle. (Observe: one-sentence descriptions.)

## Design goals (what we, the makers, want)
- Platform/tech: Godot 4, Android + iOS, 60 fps target / 30 fps floor on mid-range phones, ~300+ units.
- Audience: casual-to-midcore mobile players who install from gameplay ads; secondary: fantasy/strategy fans.
- Business: respectful monetization (no energy/timers/loot boxes/P2W). Commercial OK = <define>.
- Marketing: every ad uses real gameplay (pillar 1).
- Scope: launch = Tier 1 of the cut list; shipped within <N> months at <H> h/week.
- Repertoire & growth: learn data-oriented crowd sim, mobile perf profiling, Blender→glTF pipeline,
  run a soft launch.
- Health: ≤ <H> h/week sustained; no crunch as a plan.

## Pillars → goals map
| Pillar | Experience goal(s) | Design goal(s) |
|---|---|---|
| The ad is the game | 1 | Marketing |
| Meaningful gates | 2 | — |
| Readable chaos | 3 | Platform/tech |
| Respectful monetization | 4 | Business |
```

---

## 2. Game design macro

### 2a. Overview (1–2 pages, `docs/production/macro-overview.md`)
```markdown
# Game Design Overview
- High concept (2 sentences)
- Player verbs: steer, choose, shoot, cast, pick
- Run structure: 3 segments → boon → boss (3–5 min)
- Progression: realms → levels; armory; heroes; codex
- Modes: campaign, daily seeded run, (endless — Tier 2)
- Difficulty philosophy: counters over stat checks; soft walls only
- Monetization summary
- Launch content count (from macro chart totals)
- What is explicitly out of scope
```

### 2b. Macro chart (`docs/production/macro-chart.csv` or Google Sheet)

One row per level (granularity). Rows go in play order. Non-linear modes get their own rows at the
bottom. Columns marked * are the three Lemarchand emphasizes.

| # | Realm | Level | Player goal* | Design goal* | Emotional beat* | New gate/mechanic | Enemies | Boss | Shootables | Target run (min) | Difficulty (1–10) | Reward/unlock | Art kit | Est. hours | Status |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Elven Forest | 1-1 | Reach the end with as big an army as possible | Teach drag-steer + add gates; zero failure risk | Effortless growth, wonder | `+N` | Goblins | — | Chest | 2 | 1 | Armory unlock | Forest A | 6 | Stub |
| 2 | Elven Forest | 1-2 | Survive the first real clash | Teach multiply vs negative gate; first loss possible | Rising confidence, first sting | `xN`, `-N` | Goblins | — | Runestone | 3 | 2 | — | Forest A | 6 | Stub |
| 3 | Elven Forest | 1-3 | Break the skeleton line | Teach rune gate (fire) by necessity | "Aha!" | `+Fire` | Skeletons | — | Cursed gate (flip) | 3 | 3 | Codex: skeletons | Forest A | 8 | Stub |
| … | | | | | | | | | | | | | | | |
| 10 | Elven Forest | 1-10 | Slay the Hydra | Exam of fire-rune + formation; boss pattern reading | Climax, triumph | — | Trolls, harpies | Hydra | Prisoners | 5 | 6 | Realm 2 + hero 2 | Forest B | 30 | Slice |
| D | (Mode) | Daily | Best score on shared seed | Retention, comparison | Competitive curiosity | seed system | mixed | random | mixed | 4 | var | Cosmetic shards | all | 20 | — |

Column sums give content totals and hours, which feed the schedule. Check the rhythm by eye. Do the
emotional beats alternate tension and release? Is each new mechanic introduced alone, then combined?
Does difficulty rise with breathers after bosses?

---

## 3. Schedule and burndown (`docs/production/schedule.md`)

```markdown
## Capacity
People: 1 | Focus h/week: 15 | Weeks to Beta: 30 | Overhead 15% → Available: 382 h | Plan cap (80%): 306 h

## Task list
| ID | Task (from macro row / system) | Est h | Owner | Sprint | Status | Actual h |
|----|--------------------------------|-------|-------|--------|--------|----------|

## Burndown (update end of every sprint)
| Sprint | End date | Remaining est h | Ideal remaining | Delta | Decision |
|--------|----------|-----------------|-----------------|-------|----------|
| 0 | | 306 | 306 | 0 | baseline |
```
Decision rule: if the delta is more than one sprint's capacity, cut a tier item or move the date that
week, and record which.

---

## 4. Playtest plan + report (`docs/production/playtests/YYYY-MM-DD-<build>.md`)

```markdown
# Playtest — <build id> — <date>
Type: toy / informal / formal / remote   Milestone: <M2…>
## Questions this test must answer (max 3)
1. e.g. Do players pick composition gates deliberately by run 3?
## Setup
Testers: N (types A/B/C), recruit source, devices, consent ✓, recording ✓, metrics build ✓
Script version: playtesting.md §4 (+ changes)
## Results summary (top-line)
- Q1: <answer + evidence: X/N players, metric value>
## Metrics
| Metric | Target | Result | Pass? |
## Issues (sorted by severity × frequency)
| # | Problem statement (not solution) | Freq (x/N) | Sev 1-3 | Goal affected | Decision (fix now/later/won't/more data) |
## Quotes worth keeping (anonymized, short)
## I like / I wish / What if (clustered)
## Next test: what changes, what we re-verify
```

---

## 5. Milestone review (`docs/production/milestones/<milestone>-review.md`)

```markdown
# Milestone Review — <M#: name> — <date>
Attendees/reviewers: <names or "solo + 2 trusted peers">
Build: <id>  Platform: <device>
## 1. Goals check — re-read project-goals.md. For each experience goal: met / partly / not, with evidence.
## 2. Exit criteria checklist (paste from SKILL.md) — ✓/✗ with evidence links
## 3. Playthrough notes (reviewers play first, presenters stay quiet)
Notes format: specific, problem-not-prescription, tied to a goal. Presenters listen & record; no defending.
## 4. Scope & schedule — burndown status, hours used vs planned, slice-measured unit costs
## 5. Risk register delta — new / changed / closed risks
## 6. Decision: GO / EXTEND (timebox: __, closing criteria: __) / PIVOT (to: __) / CANCEL
Reasons:
## 7. Changes to goals, macro, or cut list (link change notes)
## 8. Mini-postmortem: 3 went right / 3 went wrong / 3 we'll try
```

---

## 6. Change note (macro chart is "set in stone" after M3)

```markdown
# Change Note <#> — <date>
Proposed change: <add/alter/remove macro rows or features>
Why (goal or playtest evidence):
Cost (h):            Paid for by cutting/deferring: <items, h>
Risk impact:
Decision & who/when:
```

---

## 7. Risk register row

```markdown
| ID | Risk (cause → effect) | L 1-5 | I 1-5 | Score | Mitigation | Trigger/check date | Owner | Status |
```
A prefilled register is in milestones-and-scope.md §7.

---

## 8. Bug report row

```markdown
| ID | Build | Device/OS | Steps | Expected | Actual | Class A-D | Owner | Status | Notes/video |
```

---

## 9. Postmortem (`docs/production/postmortems/<milestone or launch>.md`)

Write it within 2 weeks of the milestone or launch, while memory is fresh. Use data (burndown,
playtest reports, metrics), not just feelings. Blameless: describe systems and decisions, not people.

```markdown
# Postmortem — <project/milestone> — <date>
## Facts
Planned vs actual: dates, hours, scope (macro rows shipped/cut), team size.
Key metrics: playtest results, perf, (post-launch) D1/D7/D30, CPI, revenue vs commercial goal.
## Goals review — each experience & design goal: achieved? evidence?
## What went right (3–5) — each: what happened, why it worked, keep doing how
## What went wrong (3–5) — each: what happened, root cause (people/process/tech/scope), cost
  Prompt list: scope creep? features added after their freeze? playtests skipped? postproduction squeezed?
  estimates vs actuals? tech risk found late? health/overtime?
## Surprises (unexpected design, tools, market)
## Changes for next milestone/project (max 5, concrete, owned)
## Rest plan — time off before next phase
```

---

## 10. Sprint review (weekly or biweekly, 15 min)

```markdown
# Sprint <n> — <dates>
Shipped (playable on device): 
Not shipped & why:
Burndown: remaining __ h (ideal __ h)
Playtest/observations:
Risks changed:
Keep / Stop / Try:
Hours worked this sprint (health check):
```

## Sources

- Lemarchand companion templates (macro chart, burndown, survey, bug tracker): https://www.playfulproductionprocess.com/templates/
- Lemarchand, *A Playful Production Process* TOC (ch. 7, 17–20, 24–27, 36): https://www.gbv.de/dms/weimar/toc/1740945166_toc.pdf
- Cerny Method (macro chart structure): https://www.slideshare.net/holtt/cerny-method
- DICE 2010 (Naughty Dog macro spreadsheet, about 70 rows): https://www.gamedeveloper.com/game-platforms/dice-2010-naughty-dog-s-lemarchand-on-why-the-studio-has-no-producers
- Level Design Book (experience goals specificity): https://book.leveldesignbook.com/process/preproduction
- Uncharted 2 postmortem (postmortem structure, lessons): http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-March-2010-Uncharted-2-Postmortem.pdf
- Postmortem problem studies: https://www.arxiv.org/pdf/2009.02440
