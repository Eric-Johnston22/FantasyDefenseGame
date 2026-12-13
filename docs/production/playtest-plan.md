# Greybox Playtest Plan — v1 (2026-12-13)

Method source: game-production skill `references/playtesting.md`. Coordinator: **the user** (production-lead agent drafts reports). Rounds: **R0** informal toy test (~2027-02-22, 3 people, primary ring only), **R1** (~2027-03-22) and **R2** (~2027-04-12), formal, 5–6 testers each. Questions to answer = the five proofs.

## Recruiting

| Item | Plan |
|---|---|
| Who | Mainly type A (casual runner/arcade, installs from ads); 1–2 type B (strategy/fantasy) per round; no game devs; no minors |
| Fresh vs returning | R1: all fresh. R2: >= 3 fresh (for P1, P5 legibility) + up to 3 returning (for P2 depth) |
| Sources | Friends of friends, coworkers of friends, local meetup attendees' friends, a mobile-games Discord (remote) |
| Lead time | Start list in G04 (Jan); confirm 8 names 2 weeks before each round (expect ~25% no-shows) |
| Thanks | Small gift card or credit-in-game; **budget TBD by user** |
| Consent | Verbal + written line: screen, voice and metrics recorded; anonymized as P1..Pn |
| Format | In person on the PC build (mouse drag, portrait window), or remote via screen share with think-aloud |

## Prep checklist (day before)

- [ ] Build from main, version tag noted; debug overlay hidden, god mode off
- [ ] Metrics log writes to a fresh folder per tester; test one run end to end
- [ ] Screen + mic recording works; sound on (placeholder SFX)
- [ ] Printed or form survey; one observation sheet per tester; tag list visible
- [ ] Ask-after-each-run card: "Which gate did you mean to take in each row?" (for P1)

## Session script (~35 min)

| Min | Step | Notes |
|---|---|---|
| 0–2 | Pre-brief (read aloud) | We test the game, not you; we made it so honest is best; think aloud; we won't help; stop any time |
| 2–4 | Warm-up | Phone games you play? How do you find new ones? Ever played a gate/crowd runner? |
| 4–24 | Play: "Play as you would at home." | **Don't help.** Unblock only after 60 s stuck on a non-target. Answer questions with "What do you think it does?" After runs 1 and 3, ask the intended-gate question (30 s) |
| 24–29 | Survey | Below |
| 29–35 | Exit interview | Below |

## Observation sheet (one per tester)

| Time | Run# | Seg | Event (what they did) | Quote / reaction | Sev 1–3 | Tag |
|---|---|---|---|---|---|---|

Tags: `STEER` miss · `GATE?` misread · `GATE!` deliberate smart pick · `COUNTER?` missed counter · `LOST` lost army/threat · `WOW` delight · `BORED` · `UI` · `PERF` · `BUG`.
Watch for: drag discovered unprompted (time to first deliberate gate < 10 s)? Look at icons or only numbers? Fire taken before skeletons/trolls on purpose? Meteor used at sensible times? Chieftain regen understood by 2nd attempt? **Retry tapped without asking (strongest signal).**

## Survey (1–5 unless noted) -> proof

| # | Question | Proof |
|---|---|---|
| 1 | How easy was it to steer where you wanted? | P1 |
| 2 | How often did you lose track of your army or what was coming? (never -> always) | P1 |
| 3 | How easy was it to understand what the gates do? | P2 |
| 4 | How often did your gate choices feel like they mattered? | P2 |
| 5 | How satisfying was it when your army grew or hit the enemy? | P3 |
| 6 | How much did you enjoy it overall? | P3, P4 |
| 7 | How likely would you be to play another run right now? | P4 |
| 8 | How clear was it what each enemy type was weak to? | P5 |
| 9 | (Open) Best moment? Most frustrating moment? | P3, P4 |
| 10 | (Open) Describe the game in one sentence to a friend. | P3 (and pillar 1) |

## Exit interview (open, neutral)

1. Walk me through your last run. (P4)
2. What were you trying to do at the second row of segment 2? (P2)
3. What does `Militia -> Knights` do? When would you pick it? (P2)
4. What beats trolls? Skeletons? How did you figure that out? (P5)
5. Was anything confusing or hard to see? (P1)
6. One "I like…", one "I wish…", one "What if…?" (collect, don't treat as spec)

## Metrics (from the log, per tester and median)

| Metric | Target | Proof |
|---|---|---|
| Steering miss rate (intended != actual) | < 10% | P1 |
| Trap-pair correct pick, run 1 -> run 3 | <= 40% -> >= 60% | P2 |
| Any gate pair picked > 85% | none | P2 |
| Median run length | 3–5 min | P4 |
| Retry within 10 s | >= 60% | P4 |
| Voluntary runs (median) | >= 3 | P4 |
| Reach boss / win, run 1 | 70% / 30–45% | P4 |
| Win run 3 | 60–75% | P4 |
| Boss fight length | 45–75 s | P4 |

## From results to decisions (within 48 h)

1. Tags + metrics into one sheet; count per tag and segment; color cells vs targets.
2. Cluster issues: frequency (x/N), severity (1 blocks a goal, 2 harms, 3 minor), proof affected. Write each as a **problem statement**, not a fix.
3. Score each proof: **pass / partial / fail** with evidence.
4. Decide per issue: fix now (G29) / later / won't fix (reason) / more data.
5. Write `playtests/YYYY-MM-DD-<build>.md` (skill template). Weigh what testers **did** over what they said; one opinion is an anecdote, three matching behaviours are data.

| Result after R2 | Decision |
|---|---|
| All 5 pass in R1 and R2 | GO to vertical slice planning |
| Only P1, P3 or P4 fail | EXTEND once (<= 4 weeks) with named closing criteria, tune knobs, R3 |
| P2 or P5 fail in both rounds | PIVOT discussion on the core (gate design or counter model); no art spend |
| Nobody asks for another run in either round and P3 fails | Consider CANCEL / rethink concept (a valid outcome) |
