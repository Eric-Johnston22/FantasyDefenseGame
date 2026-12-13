# Milestones and Calendar — v1 (2026-12-13)

Milestones close on **evidence, not dates**. Each review ends in go / extend (timeboxed, once) / pivot / cancel, written into `milestones/<name>-review.md`. Full checklists live in the game-production skill (`SKILL.md`, `references/milestones-and-scope.md`); this page is the summary we track against.

## Phase and milestone map

| # | Milestone | Phase | Key deliverables | Exit criteria (summary) |
|---|---|---|---|---|
| M1 | Project goals + tech spike | Ideation exit | `project-goals.md` agreed; crowd perf spike (T4) numbers | Goals agreed, each pillar maps to a goal. PC spike holds 60 fps at 300+ capsules; device numbers if a test phone exists (else carried as risk R1) |
| **M2** | **Greybox "find the fun"** | Preproduction | One full PC greybox run: 3 segments, boon, boss; metrics log; 2 playtest reports | **All 5 proofs pass in 2 consecutive rounds of 5–6 testers** (see `greybox-plan.md`). Proof 2 or 5 failing twice -> pivot discussion |
| M3 | Vertical slice | Preproduction exit | One polished Elven Forest run + Hydra, Battlemage (Meteor + Time Slow), 4 enemy types, formation incl. magic row, beautiful-corner art in segment 2, audio, minimal shell, debug tools, 3–4 ad-style captures | On mid-range Android: 30 fps floor at peak, 60 fps typical, no throttle in 3 runs. Formal playtest 8–12 fresh players: >= 70% name gate/clash highlight, >= 60% want another run |
| M3b | Macro + schedule v1 | Preproduction exit | Macro overview + macro chart for all launch content; schedule from slice-measured unit costs | Plan fits in <= 80% of available hours. **Launch scope decided here** |
| M3c | Marketability signal | Preproduction exit | 5-second "which would you install?" test vs 3 competitor ads (or paid CPI test) | Ours chosen at or above competitor median; descriptions mention fantasy army/gates |
| — | Production sprints | Full production | 2-week sprints, each a playable device build + 15-min review | Burndown on track (rule in README) |
| M4 | Alpha | Full production | Feature complete + sequence complete (stubs OK), onboarding, analytics, crash reporting, monetization flows in sandbox, title chosen | Alpha checklist in skill; formal playtest; last cheap moment for big cuts |
| M5 | Beta | Full production exit | Content complete, no stubs, perf on low-end target, credits/licences, store forms drafted, soft-launch build | No A-class bugs open |
| M6 | Soft launch | Postproduction | 1–2 test markets: technical -> retention -> monetization cycles | KPI thresholds **written before** launch (skill §5) |
| M7 | Release candidate | Postproduction | Shippable build, regression on device matrix | Zero A/B bugs, store compliant |
| M8 | Gold / launch | Release | Store approval, staged rollout | Approved; 1–2 weeks review slack used or banked |
| M9 | Postmortem + rest | After | Postmortem within 2 weeks | Written; rest taken |

Concentric rule: the primary ring (steer + gates + clash) is finished first; secondary (formation, hero abilities) next; tertiary (shootables, runes variety, boons) last. Each ring is solid before the next.

## Rough calendar

**Assumption: 12 h/week -> ~10 focus h/week**, plus ~4 low/no-work weeks per year (holidays, life). Start 2026-12-14. Hours are the user's hours with agent help. **These are guesses until M2 measures real throughput; re-baseline at M2, properly at M3 with slice-measured unit costs.**

| Milestone | User hours (low / likely / high) | Work weeks | Finish date: optimistic | **likely** | pessimistic |
|---|---|---|---|---|---|
| M1 goals + spike | inside M2 budget | — | 2027-01-11 | **2027-01-25** | 2027-02-15 |
| M2 greybox (timebox 160 h) | 130 / 160 / 200 | 13 / 16 / 20 | 2027-03-29 | **2027-04-19** | 2027-05-17 |
| M3 slice + macro + marketability | 250 / 350 / 500 | 25 / 35 / 50 | 2027-10 | **2028-02** | 2028-05 |
| M4 Alpha | 450 / 650 / 950 | 45 / 65 / 95 | 2028-09 | **2029-05** | 2030-05 |
| M5 Beta | 250 / 350 / 500 | 25 / 35 / 50 | 2029-03 | **2030-02** | 2031-06 |
| M6–M7 soft launch + RC | 120 / 180 / 260 (10–26 calendar wks) | — | 2029-06 | **2030-06** | 2031-12 |
| M8 launch | store review 2–6 wks | — | 2029-07 | **2030-07** | 2032-01 |

**Read this honestly:** at 12 h/week, Tier 1 launch scope (2 realms, ~25 levels, 2 bosses, 2 heroes, meta, daily mode, monetization) lands around **3.5 years out (likely)**, range ~2.5 to 5 years. Levers, in order of size:

1. **Launch scope (decide at M3):** a "lean launch" of 1 realm (~12 levels), 1–2 bosses, 2 heroes, daily seeded run, Armory, supporter pack saves an estimated 300–450 h (~8–11 months). Realm 2 becomes the first update.
2. **Agent leverage:** if M2 shows agents cut user hours per task by more than planned, all later rows shrink. Measure it: log actual hours per greybox task.
3. **Hours per week:** every +3 h/week moves launch roughly 9–12 months earlier on the likely path.
4. **Asset packs** for environment kits (R7) instead of hand-building every kit in Blender.

Never pay for the schedule with playtests, performance work or postproduction time.

## Next checkpoints

| Date (likely) | Event |
|---|---|
| 2026-12-20 | User agrees project goals v1 + open decisions (see report / README) |
| 2027-01-25 | M1: tech spike numbers in; ideation closed |
| ~2027-02-22 | Internal "primary ring" check: steer + gates + clash playable; informal toy test (3 people) |
| ~2027-03-22 | Playtest round 1 |
| ~2027-04-12 | Playtest round 2 |
| 2027-04-19 | **M2 greybox milestone review** (extend max +4 weeks once, to 2027-05-17) |
