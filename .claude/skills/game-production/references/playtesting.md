# Playtesting — how we run, script, measure and act on playtests

This is built on Lemarchand's chapters on playtesting, formal playtests and metrics (ch. 12, 23–26).
It adds games-user-research (GUR) sample-size guidance and mobile and hybrid-casual practice. Every
line here is paraphrased guidance written for this project.

## 1. Why and what

The goal is to close the gap between three things: the **designer's model** (how we think the game
works), the **system image** (what the build actually shows), and the **user's model** (what players
come to believe). Every test should name its question in advance:

- **Legibility:** can players read the gate, the threat and the counter, at a glance, on a phone?
- **Experience:** do players feel what the experience goals describe?
- **Usability:** can they operate it (steer precision, thumb occlusion, UI taps)?
- **Balance / difficulty:** where do runs fail, and is that fair?
- **Marketability:** would a stranger install from a 5-second look?

Players are excellent at revealing *problems* and unreliable at prescribing *solutions*. Weight
what they **do** over what they **say**.

## 2. Test types and cadence (by phase)

| Type | What | When | Who | Size |
|---|---|---|---|---|
| Self / dev play | Daily play of the build on device | Always | Us | — |
| Toy test | One mechanic, 5–10 min, observe and chat | Ideation | Non-devs | 3–5 |
| Informal design test | Specific question, build in progress | Every 2–4 weeks | Friends-of-friends, Discord | 3–6 |
| **Formal playtest** | Script + survey + exit interview + metrics | Each milestone (greybox, slice, alpha, beta) | Target audience, fresh | 6–12 per player type |
| QA / regression | Bug finding, device matrix | Alpha onward | Us + testers | — |
| Remote unmoderated | TestFlight / Play internal track, metrics + short survey | Slice onward | Wider audience | 20–100 |
| Marketability | Ad creative → install rate / CPI | Slice end, pre-soft-launch | Paid traffic | 1k+ impressions per creative |
| Soft launch | Real market KPIs | Postproduction | Public | 1k+ installs per cohort cell |

**How many testers (GUR guidance):** about 6 per player type to find usability problems (about 5
after no-shows; roughly 80% of major issues surface by then). Fix, then retest rather than adding
more people to the same round. About 12 per player type to define player groups or personas. About
100 to *measure* opinions (around a ±10% margin). Even 1–2 players beat none. Many small tests add up.

**Fresh eyes are a consumable.** Each person can be a first-time player only once. Save truly fresh
testers for FTUE and onboarding questions. Reuse returning testers for depth, balance and mastery.

**Player types for us:** (A) casual runner/arcade players who install from ads, (B) mid-core strategy
or fantasy players, (C) lapsed or non-gamers (for FTUE). Recruit mainly A. B is the secondary
audience. Use C for onboarding torture tests.

## 3. Recruiting and logistics (solo-friendly)

- One person owns logistics: the **playtest coordinator**. Solo devs should still write a checklist.
- Recruit non-developers. Sources: local game meetups (ask for *their friends*), university clubs,
  Discord/Reddit communities for mobile games, coworkers of friends, family members of friends.
  Compensate where you can (gift card, credit in game).
- Consent: tell them what is recorded (screen, voice, metrics) and get a yes. Anonymize notes
  (P1, P2…). For minors, get guardian consent. Better yet, avoid minors until there is a reason.
- Devices: test on **their own phones** when possible (via TestFlight or internal track), otherwise
  on our mid-range Android test device. Always run at least one session on a small-screen phone.
- Record: phone screen capture plus a second camera on hands if feasible, or at least the screen with
  mic on. Hands matter in our game because thumb occlusion and drag range are real issues.
- Arrive early. Charge devices, install the build, clear prior saves, set volume, disable
  notifications, and check that metrics upload works.
- Remote option: video call with screen share from the phone (or mirrored capture). Ask them to
  think aloud.

## 4. Session script (formal playtest, about 30–40 min)

**Pre-brief (2 min, read aloud):**
- Thank them. Say we are testing the *game*, not them. Nothing they do is wrong.
- Say we made it, so honest reactions help most. Criticism is useful, not rude.
- Ask them to think aloud: say what they are trying to do and what they notice. We will mostly stay
  quiet and not help, unless something is broken.
- Tell them they can stop at any time.

**Warm-up questions (2 min):** What phone games do you play most? How do you usually find new
games? Ever played a "gates/crowd runner" game? Which?

**Play (15–20 min):** "Play as you would at home. Start whenever you're ready." Observe (sheet
below). **Do not help.** If they are stuck for more than 60 s on something that is not a test
target, note it and unblock. Answer questions with a question: "What do you think it does?"

**Survey (5 min, on paper or a form; 1–5 Likert unless noted):**
1. Overall, how much did you enjoy it?
2. How easy was it to understand what the gates do?
3. How easy was it to steer where you wanted?
4. How often did you feel your choices mattered? (never → always)
5. How clear was it what each enemy type was weak to?
6. How likely would you be to play another run right now?
7. How likely would you be to install this if you saw it in an ad?
8. (Open) Describe the game in one sentence to a friend.
9. (Open) Best moment? Most frustrating moment?

**Exit interview (5–10 min). Open, neutral, no leading questions:**
- Walk me through what happened in your last run.
- What were you trying to do at the [boss / cursed gate / boon]?
- What does a gate like `Militia -> Knights` do? When would you pick it?
- What beats trolls? How did you figure that out? (legibility check)
- Was anything confusing or hard to see?
- If you could change one thing, what would it be? (Collect it; don't treat it as a spec.)
- **I like… / I wish… / What if…?** Ask for one of each.

**Avoid:** "Did you like the knights?" (leading). "Was it fun?" (vague). Explaining the design
during the session. Arguing with feedback. Asking players to design features.

## 5. Observation sheet (one per participant)

| Time | Segment | Event (what they did) | Quote / reaction | Severity (1–3) | Tag |
|---|---|---|---|---|---|

Tags: `STEER` steering miss, `GATE?` misread a gate, `GATE!` deliberate smart gate choice,
`COUNTER?` didn't get a counter, `LOST` lost track of army/threat, `WOW` visible delight,
`BORED` disengaged, `UI` UI/tap issue, `PERF` hitch/stutter, `BUG`.

**Things to watch specifically in this game:**
- First 30 s: do they discover drag-to-steer unprompted? How long until the first deliberate gate
  choice?
- Do they look at gate *icons* or only *numbers*? Do they ever choose a promotion or rune over a
  bigger number on purpose?
- Under heavy load (hundreds of units, VFX), can they still see incoming threats, projectiles and
  the next gates? (Readable chaos, pillar 3.)
- Thumb occlusion: does the finger cover gates or the hero?
- Hero ability use: do they use it, and at a sensible time?
- Boss: do they understand the mechanic (e.g. Hydra heads regrow unless burned) by the 2nd attempt?
- End of run: do they tap retry without being asked? (Strongest single signal.)

## 6. Metrics to log (from the greybox onward)

Lemarchand's Naughty Dog approach was to log per-player progress (times, deaths between
checkpoints), take medians per group, color-code cells against targets, then watch the video for the
flagged spots. Metrics show *what*. Observation and interview explain *why*. Ask for consent and
document what is collected.

**Event schema (minimum):** `session_start`, `run_start{mode, realm, level, hero, build}`,
`gate_passed{segment, gate_id, gate_type, value, army_before, army_after}`,
`gate_alternatives{offered_ids}`, `shootable_hit{type}`, `enemy_wave{type, army_before, army_after}`,
`ability_used{id, t}`, `boon_offered{ids}`, `boon_chosen{id}`, `boss_phase{boss, phase, army}`,
`run_end{result, cause, duration, segment, gold}`, `retry_tapped{delay_ms}`, `fps_sample{avg, p1, units}`.

**Derived metrics and starting targets** (tune per milestone; these are hypotheses):
| Metric | Greybox target | Why |
|---|---|---|
| Median time to first deliberate gate choice | < 10 s | FTUE legibility |
| Steering "miss" rate (intended ≠ actual gate) | < 10% | Steer precision |
| % composition/rune gates picked when they are the better choice | > 50% by run 3 | Meaningful gates pillar |
| Run completion rate (early level) | 60–80% | Difficulty sanity |
| Boss first-attempt win rate | 30–60% | Challenge without a wall |
| Retry within 5 s of loss | > 60% | "One more run" |
| Median run length | 3–5 min | Brief spec |
| p1 frame time at peak units (device) | ≤ 33 ms | 30 fps floor |

**Visualization:** a spreadsheet with one row per player and one column per segment (times, army
size, deaths). Apply conditional colors against targets. Funnels: run start → seg1 → seg2 → boon →
boss → win. A per-gate pick-rate table shows which gates are never picked (cut or rework candidates).

## 7. Analysis → action (within 48 h of the test)

1. Transcribe tags into one sheet. Count by tag and by segment.
2. Cluster issues. For each, record **frequency** (how many of N players), **severity** (1 = blocks
   progress or goal, 2 = harms experience, 3 = minor), and the **goal affected**.
3. Prioritize by severity × frequency, and by whether it threatens an experience goal or a pillar.
4. For each top issue, write one *problem statement*, not a solution, then brainstorm fixes.
5. Decide: fix now / fix later (backlog) / won't fix (with a reason) / need more data.
6. Fill in the playtest report (templates.md). Link it from the milestone review.
7. Plan the next round to verify the fixes. Use new testers for legibility issues.

**Dealing with difficult feedback:** wait a day before acting on harsh notes. Look for the
underlying problem behind the angry phrasing. One strong opinion is an anecdote. Three players
showing the same behavior is data.

## 8. Mobile- and genre-specific notes

- Test **portrait one-handed**, on a bus or couch, with sound off. Ad-sourced players often play muted,
  so every critical cue needs a visual channel.
- Test in **bright light** and on a **small screen** (readability of gate text and icons).
- Test **interruptions**: notification, call, app switch mid-run.
- **Thermals and battery:** play 3 runs back-to-back on device and watch fps and heat.
- **FTUE funnels** in remote tests: launch → first input → first gate → first clash → run end → retry.
  The biggest losses happen before the first run ends.
- **Marketability test (hybrid-casual practice):** the creative must show the gameplay at once
  (in the first frame) and why it is compelling within about 3–5 s. Test about 4 creative variants,
  changing one variable at a time (camera angle, palette, UI clutter, unit model). Track CTR, IPM
  and CPI. If CPI and playtime look fine but retention lags, suspect the depth of the mechanic.
  If early levels show sharp drop-off, suspect clarity. Don't judge a prototype on marketability
  alone or engagement alone.

## Sources

- Lemarchand, *A Playful Production Process*, ch. 12, 23–26 (TOC): https://www.gbv.de/dms/weimar/toc/1740945166_toc.pdf
- Companion playtest survey and data templates: https://www.playfulproductionprocess.com/templates/
- Lemarchand interview on playtesting: https://gamesuserresearch.com/richard-lemarchand-playtesting-and-a-playful-production-process/
- Uncharted 2 postmortem (playtest room, metrics method): http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-March-2010-Uncharted-2-Postmortem.pdf
- GDC 2012, "Attention, Not Immersion" (playtesting and metrics): http://www.gdcvault.com/play/1015745/Attention-Not-Immersion-Making-Your
- How many playtesters (Games User Research): https://gamesuserresearch.com/how-many-players-do-i-need-for-a-playtest/
- Cornell CS3152 playtesting lectures (think-aloud): https://www.cs.cornell.edu/courses/cs3152/2021sp/lessons/lesson23/slides-23.pdf
- Marketability and engagement testing (ByteBrew via Game World Observer): https://gameworldobserver.com/2023/09/22/what-is-marketability-games-engagement-cpi-test-bytebrew
- Supersonic creative/marketability guidance: https://supersonic.com/learn/blog/building-and-improving-creatives-for-marketability-testing-a-hyper-casual-developers-guide/
- Cerny Method (small observed playtests over broad focus tests): https://www.slideshare.net/holtt/cerny-method
