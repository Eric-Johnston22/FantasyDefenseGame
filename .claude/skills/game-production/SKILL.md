---
name: game-production
description: Production process for this project (Fantasy Warband Runner, Godot 4 mobile math-gate crowd runner), based on Richard Lemarchand's "A Playful Production Process" (MIT Press, 2021) plus agile-for-games, Derek Yu's "Finishing a Game", Cerny's Method, postmortem research, playtest methods and mobile soft-launch practice. Use it to decide which phase we are in (ideation, preproduction, full production, postproduction, live). Also use it to plan or review milestones (prototype, vertical slice, alpha, beta, release candidate, soft launch), write project or experience goals, build or update the macro chart, scope or cut features, keep a risk register, plan or analyze playtests, run go/no-go reviews, schedule sprints, avoid crunch, and write postmortems. Trigger on questions like "what should we build next", "are we ready for production", "is this in scope", "plan a playtest", "what's the vertical slice", and "write the milestone review".
---

# Game Production — Playful Production Process, applied to Fantasy Warband Runner

This skill sets out how this project moves from idea to shipped game and live updates. Its backbone is
Richard Lemarchand's four-phase *Playful Production Process* (PPP). All book material here is
paraphrased. Read the book for the full treatment. Other sources are folded in where they add something
specific: a solo or small team, mobile F2P, and a genre where marketing decides success.

Brief: `docs/game-brief.md`. Related skills: `game-design` (what to build), `godot-engine` and
`game-programming` (how to build it). This skill covers **when, in what order, how much, and how we know
it is working**.

## Core principles (the ones that matter most for us)

1. **Four phases, each closed by deliverables, not by a date.** Ideation → Preproduction → Full
   Production → Postproduction. Every phase ends in a *milestone review* that checks concrete
   artifacts, and the review can end in "go", "extend (timeboxed)", "pivot" or "cancel". Cancelling
   after a weak preproduction is a success of the process, not a failure (Lemarchand ch. 21; Cerny's
   Method applies the same logic to the "first playable").
2. **Project goals steer everything.** Experience goals say what the player should feel and do.
   Design goals say what we as makers want: technical, business, learning, platform. Write both down
   early. Re-read them at every milestone. Change them only on purpose and in writing.
3. **Play first, document second.** A playable toy beats a design document. Docs stay small and alive:
   project goals, the macro chart, a schedule or burndown, a bug list, playtest reports.
4. **Find the fun by watching players, not by arguing.** Playtest from the first crude prototype onward.
   Watch for what players keep wanting to do, and what they can't put down. "Fun" is a loose word.
   Judge against the experience goals instead.
5. **Concentric development.** Get the primary mechanic (steer + gates + crowd clash) complete and
   polished first. Then add secondary mechanics (formation, hero abilities), then tertiary ones
   (shootables, runes, boons). Each ring is shippable-quality before the next starts. This keeps the
   game always playable and makes cutting the outer rings painless.
6. **The vertical slice removes the last big unknowns before we commit.** It covers core loop, Three
   Cs, art style, audio, and on this project performance on a real phone. It is the price of admission
   to full production.
7. **The macro chart is the map for full production.** One spreadsheet row per chunk of the game
   (realm, level, run segment) lists what the player does, what it is for, and how it should feel.
   With it, the schedule, the content count and the cut list all become concrete.
8. **Scope is the #1 killer.** Studies of postmortems find over-ambitious scope and feature creep are
   the most-cited problems, ahead of technical ones. Budget person-hours, track burndown, and cut early.
   A level cut before art investment is cheap. One cut after polish is expensive.
9. **No crunch as a plan.** Crunch is a planning failure, and it compounds: tired teams skip playtests,
   miss problems, and crunch more. Protect postproduction time. Uncharted 2's postmortem lists zero
   postproduction time as a cause of its crunch and of its polish gaps.
10. **Always keep the game running.** Keep a build you can play on a device at all times. Run a weekly
    "play the build together" session. Never leave main broken longer than an afternoon. This is
    Naughty Dog practice per Lemarchand's Jak X postmortem.
11. **For us: the ad is the game.** Our genre lives or dies on cost-per-install (CPI). Marketability
    evidence (capture-ready footage, CPI tests) is a production gate here. It is not left to launch.

## How to use this skill

- **"What phase are we in?"** Compare reality against the exit criteria below. The phase is the
  earliest one whose exit criteria are not all met. Unmet criteria from an earlier phase are risks.
  Log them in the risk register.
- **"Plan the next milestone."** Copy the matching checklist into `docs/production/milestones/<name>.md`.
  Use the milestone review template in `references/templates.md`.
- **"Is X in scope?"** Check it against the experience goals, then the macro chart, then the cut list
  tiers in `references/milestones-and-scope.md`. If it serves no goal, the answer is no, or "save it for
  an update".
- **"Plan a playtest."** Use `references/playtesting.md` (script, questions, metrics) and the playtest
  report template.
- **"Write the postmortem."** Use `references/templates.md`. Do one at every milestone, not only at the end.

Suggested project doc layout (create when first needed, not before):
```
docs/production/
  project-goals.md        # experience + design goals (living, versioned)
  macro-chart.csv         # or a Google Sheet link; one row per level/segment
  risk-register.md
  cut-list.md
  schedule.md             # sprint list + burndown numbers
  playtests/YYYY-MM-DD-<build>.md
  milestones/<milestone>-review.md
  postmortems/<milestone>.md
```

---

## Phase 1 — Ideation ("making ideas")

**Purpose:** generate and test many ideas cheaply, then choose a direction and write project goals.
The book covers blue-sky thinking, research, toy-like prototypes (build a toy, not a game), sound in
prototypes, and "masterpiece syndrome". That last one is the paralysis of needing the first idea to be
great.

**Where we are:** the brief, pillars and core loop are drafted. Ideation is mostly done, but two
ideation deliverables are still missing: **written project goals** and **evidence from toy
prototypes**.

**Ideation checklist**
- [ ] Research: play 5–8 genre references to the end of the first session or longer (math-gate runners,
      crowd runners, hybrid-casual "count masters" likes, plus one strategy game for counter-play).
      Log what each does in the first 30 s, gate readability, ad style, and monetization.
      Save to `docs/research/`.
- [ ] Toy prototypes (PC, placeholder shapes, 1–3 days each, throwaway). Each answers ONE question:
  - T1 **Steer + gates:** Does dragging a blob through `+N`/`xN` gates feel good on its own,
    with nothing else in?
  - T2 **Crowd clash:** Does N-vs-M unit attrition read as satisfying "number goes brrr" at 50, 200
    and 500 units?
  - T3 **Composition gates:** Does `Militia -> Knights` or `+Fire to arrows` create a real decision
    against a plain `+12`? Present a counter enemy (trolls regen unless fire) and see whether
    testers pick the rune gate on purpose.
  - T4 **Crowd tech spike:** MultiMesh + data-oriented sim. What unit count holds 60 fps on a
    mid-range Android test phone? (Tech risk belongs in ideation too.)
- [ ] Playtest each toy with 3–5 people who are not game devs (see playtesting.md, "toy test" script).
- [ ] Write `project-goals.md`: 3–5 experience goals and 3–6 design goals (template in templates.md).
- [ ] Pick the direction. Freeze pillars v1.

**Exit criteria (Ideation → Preproduction)**
- Project goals are written and agreed. Each pillar maps to at least one experience goal.
- At least one toy that fresh players *ask to play again* without being prompted.
- T4 shows a credible path to roughly 300 or more units at 30+ fps on a mid-range device. If not,
  rescope the "hundreds of units" pillar now.
- A timebox for preproduction is set (suggested: 8–12 weeks of part-time solo work; adjust to hours
  actually available).

---

## Phase 2 — Preproduction ("designing by doing")

**Purpose:** turn the chosen direction into a proven, polished sample of the real game, plus a map of
everything else. Preproduction can't be scheduled the usual way because we don't yet know what we are
making. So we **timebox** it instead: fixed time, scope is the variable.

PPP preproduction deliverables: **(1) the vertical slice, (2) the game design macro (overview + macro
chart), and a first schedule.** The phase ends in a milestone review that commits to the design or
cancels or pivots.

### 2a. Greybox prototype — "find the fun" (our next milestone)

This milestone is internal. It is the first concentric ring, at greybox quality, on PC.

**The greybox must prove (each with evidence from playtests):**
1. **Steering is precise and readable.** Testers pick the gate they intended at least 90% of the time
   (log intended vs. actual where possible, or ask right after).
2. **Gate choices are decisions, not reflexes.** At least one gate pair per segment where the "bigger
   number" is the wrong pick because of composition or counters. Testers can explain afterward why
   they chose it.
3. **The crowd clash pays off.** Testers react when the army grows or collides (observable:
   leaning in, verbal reactions). Ask after: "What was the best moment?" Most answers should name a
   gate multiplication or a clash.
4. **One full run loop holds up.** 3 segments → boon choice (1 of 3) → boss, all greybox, in about 3–5
   minutes. Testers want another run (observed or stated).
5. **Counter-play is legible.** With 2–3 enemy types (goblin swarm, skeletons, trolls), testers can say
   what beats what after 2–3 runs, without a tutorial text dump.

**Not in the greybox:** final art, meta, monetization, multiple realms, hero roster (use one hero,
one ability), menus beyond restart.

**Greybox exit:** all 5 proofs pass in 2 consecutive playtest rounds of 5–6 people. If proofs 2 or 5
fail twice, escalate to a design pivot discussion. Do not push forward hoping art will fix it.

### 2b. Vertical slice — polished sample of the real game

In PPP, the vertical slice comes at the very end of preproduction. It is a short stretch of gameplay
at near-shippable quality. It proves core loop, Three Cs (character, camera, controls), art style,
audio and game feel. It is built from a blockmesh, around a "beautiful corner" of final-quality art.
Avoid building the very first level/tutorial now. Build an early-middle sequence instead.

**Our vertical slice contains:**
- **One complete run in Realm 1 (Elven Forest)**, early-mid difficulty. 3 segments, about 4 minutes:
  - Gate set: add, multiply, cursed negative, one promotion (`Militia -> Knights`), one rune
    (`+Fire to arrows`), one cursed gate that can be shot to flip positive.
  - Enemies: goblin swarm, skeletons (reassemble unless fire/holy), trolls (regen unless fire),
    harpies (flying, ranged only). That is enough to make composition matter.
  - Shootables: runestone, chest, caged prisoners.
  - One checkpoint boon choice (1 of 3).
  - **One boss: the Hydra** (per-head HP, regrows unless burned). It exercises the rune-gate decision
    and reads well on a phone. Fallback if it runs over its timebox: Siege Giant.
- **One hero** (Battlemage: Meteor + Time Slow), with final-quality VFX and SFX on the abilities.
- **Formation** at final behavior: melee front, ranged mid, magic back.
- **Beautiful corner:** segment 2 at final art, lighting, VFX, audio and UI. Segments 1 and 3 may be
  lower fidelity but must keep the same style.
- **On-device:** Android mid-range test phone, **≥30 fps floor at peak unit count, 60 fps target
  on typical scenes**, no thermal throttle within 3 consecutive runs. Touch steering tuned for a
  thumb in portrait.
- **Minimal shell:** title → run → results → retry. A stubbed armory screen is optional.
- **Debug tools:** spawn N units, jump to segment, god mode, a gate editor or data file, FPS + unit
  count overlay, metrics logging (see playtesting.md).
- **Capture-ready:** 3–4 short (15–30 s) captures that look like a store ad *and are real gameplay*
  (pillar 1).

**Supporting materials (per PPP):** a playtest report on the slice, key art and title candidates for
focus testing, and a scope estimate learned from how long the slice took to build. The slice is the
best yardstick for estimating content cost.

**Vertical slice exit criteria (Preproduction → Full Production)**
- [ ] Slice plays end-to-end on device at the perf targets above.
- [ ] Experience goals met in a formal playtest (8–12 fresh players in target audience; see
      playtesting.md). For example, at least 70% name a gate or clash moment as the highlight, and at
      least 60% say they would play another run.
- [ ] **Marketability signal:** a CPI or creative test on slice footage (see milestones-and-scope.md,
      "marketability gate"). Alternatively, if no ad budget, compare ad-style capture against 3
      competitor ads in 5-second "which would you install?" tests. Record the result.
- [ ] **Game design macro done:** a 1–2 page overview + macro chart covering every launch level,
      realm and boss (template in templates.md).
- [ ] **Schedule v1:** person-hours available vs. estimated hours per macro chart row, using
      slice-measured costs. The estimate must fit within **≤80% of available hours**, with the 20%
      buffer for unknowns.
- [ ] Risk register reviewed. No "red" risk without a mitigation owner and date.
- [ ] Engine, platform and pipeline committed: Godot version pinned, Blender → glTF pipeline
      documented, project folder conventions set.
- [ ] Milestone review held and the decision written: **go / extend (max +4 weeks once) / pivot /
      cancel**.

After full production starts, the macro chart is treated as **set in stone at the level of what
exists and in what order**. Details (micro design) are still designed just in time. Changes to the
macro go through a written change note that records what gets cut to pay for it.

---

## Phase 3 — Full Production ("building and discovering")

**Purpose:** build the rest of the game from the macro chart. Work through the task list, keep
concentric discipline, and keep measuring. PPP puts **both Alpha and Beta inside full production**.
Postproduction starts after Beta.

**Operating rhythm (solo / 2–4 people)**
- **Sprints of 1–2 weeks** (agile-for-games uses 2–4 weeks for 6–10-person teams. Shorter suits us
  while we learn). Each sprint ends with a playable build on device + a 15-minute self-review: what
  shipped, burndown, risks.
- **Daily stand-up** if 2 or more people (async text is fine): done / next / blocked.
- **Burndown chart** from the macro-chart task list, in hours. If the trend line misses the milestone,
  cut or move the date *that week*. Do not wait.
- **Playtest every 2–4 weeks** (informal), plus one **formal playtest per milestone**.
- **Metrics on from the start:** run start/end, segment reached, gate chosen, units at each checkpoint,
  death cause, boss phase reached, session length. Naughty Dog used playtest metrics to find
  difficulty spikes. That is our cheapest balancing tool.
- **Definition of done** per task: works on device, no new warnings, perf budget held, in build,
  playtested once by someone other than its author when it is player-facing.

**Build order inside production:** follow the macro chart, but do these first:
risky or unknown items (bosses with new tech, cultist "convert" mechanic, Lich raise-dead), shared
systems (save, economy, armory), then content. Onboarding (the first 60 seconds) is built
once the core is stable, before Alpha.

### Alpha milestone (mid/late full production)
PPP Alpha means **feature complete** (every feature exists and works, even if rough) **and game
sequence complete** (the game can be played start to end, with stubs standing in for unfinished
content). It also needs a decent onboarding sequence. Pick the final title around Alpha. Hold a
serious milestone review here. It is the last cheap moment to cut big things.

**Our Alpha checklist**
- [ ] All launch modes present: campaign (all launch realms, stubbed where needed), endless, daily
      seeded run.
- [ ] All gate types, enemy types, launch bosses and heroes functional. Placeholder art is OK.
- [ ] Meta functional: armory upgrades, hero roster, bestiary codex, cosmetics slot.
- [ ] Monetization *flows* functional against sandbox/test stores: supporter pack, cosmetics,
      rewarded ad hooks. No energy, timers or loot boxes, per pillar 4.
- [ ] Save/load, settings, pause and resume, interruption handling (calls, app switching).
- [ ] FTUE / onboarding: a new player understands steer + gates within 30 s without reading text.
- [ ] Analytics events firing. Crash reporting on.
- [ ] Bug tracker in use with severity levels (see milestones-and-scope.md).
- [ ] Title chosen. Store-page and ad-capture plan started (PPP ch. 30, reaching the audience).
- [ ] Formal playtest of the full sequence. Difficulty curve read from metrics.

### Beta milestone (end of full production)
PPP Beta means **content complete**: every asset is in final form, credits are in, and the remaining
work is fixing, polishing and balancing. Nothing new gets added after Beta.

**Our Beta checklist**
- [ ] All launch content final: art, audio, VFX, text and localization strings.
- [ ] No stubs remain. Credits and attributions are complete (including asset licenses).
- [ ] Performance targets met on the low-end device of the target range.
- [ ] Store metadata, privacy policy, age rating questionnaire and data-safety forms drafted.
- [ ] **Soft launch build** ready (see below). For F2P mobile, Beta is often the soft-launch entry point.
- [ ] Known-bug list triaged: no A-class (crash, progress loss, purchase failure) open.

---

## Phase 4 — Postproduction ("fixing and polishing")

**Purpose:** bug fixing, polishing and balancing in *waves*. Each wave is a full playthrough
followed by fixes. Keep "mobility of viewpoint": play as a new player, an expert, a spender and a
non-spender, on a small phone, in sunlight, with sound off. **Budget it up front.** Suggested:
about 15–20% of total production calendar time. Never zero.

**Mobile adaptation: soft launch lives here.** In PPP's console-shaped model, postproduction ends in
cert. For us it overlaps with a soft launch in 1–2 test markets:
1. **Technical** (1–2 build cycles): crash-free rate, cold start time, device coverage, fps by device.
2. **Retention** (2–4 cycles): D1 / D7 / (D30), FTUE funnel, run-completion funnel.
3. **Monetization** (only after retention is stable): payer conversion, ARPDAU, rewarded-ad opt-in.
4. **Decision:** go / extend / kill-or-pivot. Write the thresholds down *before* soft launch starts.
   Benchmarks and example thresholds are in `references/milestones-and-scope.md`.

### Release Candidate → Gold
- **Release candidate:** a build we would ship as-is. No known A/B bugs, all store requirements met.
  It passes a full regression pass on the device matrix.
- **Store review** (the mobile equivalent of PPP's certification chapter). Allow 1–2 weeks of slack for
  App Store and Play review rejections (privacy labels, IAP metadata, ads SDK disclosures, age rating).
- **Gold / launch:** the submitted build is approved. Release in stages: Play staged rollout,
  App Store phased release.

---

## After launch ("after we've finished")

- **Post-project review / postmortem** within 2 weeks of launch. Template in templates.md: what went
  right, what went wrong, and what we change next time.
- **Rest.** PPP explicitly recommends recovery time and warns about post-project blues. Plan it.
- **Live updates** (realm expansions, heroes) run as mini-projects, each with its own short
  ideation → preproduction (greybox) → production → postproduction cycle and its own macro rows.

---

## Gating decisions — quick reference

| Gate | Evidence required | Possible outcomes |
|---|---|---|
| Ideation → Preprod | Project goals doc, toy playtests, crowd tech spike | go / more toys (≤2 wks) / rethink concept |
| Greybox "find the fun" | 5 proofs pass ×2 rounds | go to slice / iterate (timeboxed) / pivot core |
| Preprod → Production | Vertical slice + macro + schedule + marketability signal | go / extend once / pivot / cancel |
| Alpha | Feature + sequence complete, FTUE, formal playtest | continue / cut list tier 2 / move date |
| Beta | Content complete, perf, soft-launch build | soft launch / fix-first |
| Soft launch | Pre-agreed KPI thresholds | global launch / extend / pivot / kill |
| RC → Gold | No A/B bugs, store compliance | submit / fix |

**Rules for every gate:** decide with the written goals in front of you. Write the decision and the
reasons into the milestone review doc. If the decision is "extend", set the new timebox and the exact
criteria that will close it.

## Running a small team (solo → 4 people)

- **Roles over titles.** Someone owns each of: design direction, tech/perf, art direction, production
  (schedule, burndown, risks), and playtest coordination. Solo dev: wear the producer hat once a week
  on a fixed day.
- **Communication skills are design skills** (PPP ch. 6). Give feedback in the "I like / I wish /
  What if…?" form. Be specific about the work, not the person. Get consent before critiquing personal
  work in public.
- **Milestone reviews borrow from the Pixar Braintrust idea:** candid notes from trusted peers, given
  to help. The presenting team keeps authority over what to do with the notes. A good note is specific,
  names the problem rather than prescribing the fix, and points back to the goals.
- **Make it social to keep momentum:** a weekly build night, and showing work in progress to friends
  or the community.
- **Derek Yu's finishing rules fit a solo dev:** start with something playable, don't roll your own tech
  without need (that's why we use Godot), push forward when stuck rather than polishing one piece
  forever, save big new ideas for the next game or an update, cut when behind, and respect the last
  10%.
- **Health is a production resource.** Keep a sustainable weekly hour cap and track it. Overtime two
  weeks in a row is a signal to cut scope. It is not a badge.

## Reference files

- `references/playful-production-process.md`: Lemarchand's concepts paraphrased, with a chapter-level
  map of the book and where each idea applies to us.
- `references/playtesting.md`: playtest types, recruiting, scripts, question bank, observation sheet,
  metrics, analysis, mobile-specific tips.
- `references/milestones-and-scope.md`: milestone definitions, scope math, cut-list tiers, risk
  register (prefilled for this game), marketability gate, soft-launch KPIs.
- `references/templates.md`: project goals, macro chart, schedule/burndown, playtest report,
  milestone review, change note, postmortem.

## Sources

- Lemarchand, R. *A Playful Production Process: For Game Designers (and Everyone)*. MIT Press, 2021. https://mitpressbookstore.mit.edu/book/9780262045513
- Book table of contents (GBV scan): https://www.gbv.de/dms/weimar/toc/1740945166_toc.pdf
- Book companion templates: https://www.playfulproductionprocess.com/templates/
- Lemarchand interview (Games User Research): https://gamesuserresearch.com/richard-lemarchand-playtesting-and-a-playful-production-process/
- Lemarchand talks and articles list: https://www.richardlemarchand.com/?p=4
- Lemarchand, "From Smart to Finish: Jak X" (Game Developer, Feb 2006): http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-February-2006-Jak-X-Postmortem.pdf
- Lemarchand, "Uncharted 2 Postmortem" (Game Developer, Mar 2010): http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-March-2010-Uncharted-2-Postmortem.pdf
- DICE 2010 coverage (Naughty Dog, no producers): https://www.gamedeveloper.com/game-platforms/dice-2010-naughty-dog-s-lemarchand-on-why-the-studio-has-no-producers
- Cerny, "Method" slides: https://www.slideshare.net/holtt/cerny-method
- Derek Yu, "Finishing a Game": https://makegames.tumblr.com/post/1136623767/finishing-a-game
- Keith, *Agile Game Development* (book page): https://www.mountaingoatsoftware.com/books/agile-game-development-build-play-repeat
- Postmortem problem studies: https://www.arxiv.org/pdf/2009.02440 and https://www.gamedeveloper.com/business/what-went-wrong-learning-from-past-postmortems
- Soft launch: https://a16z.com/mobile-game-soft-launch/ and https://gamegrowthadvisor.com/blog/2025-12-16-mobile-soft-launch-complete-guide/
- Level Design Book, preproduction: https://book.leveldesignbook.com/process/preproduction
