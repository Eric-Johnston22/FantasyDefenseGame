# A Playful Production Process — concepts, paraphrased, with a chapter map

Source: Richard Lemarchand, *A Playful Production Process: For Game Designers (and Everyone)*,
MIT Press, 2021. Foreword by Amy Hennig. Lemarchand was a lead designer on the Uncharted series
at Naughty Dog. He now teaches at USC Games, where the book is the textbook for the intermediate
game design and production course.

**Read this first:** everything below is a paraphrase or summary written for this project. It does
not reproduce the book. Section titles in the chapter map come from the published table of contents.
Concept notes are summaries built from the TOC structure, Lemarchand's interviews, postmortems and
talks, and secondary sources. Items marked **(verify)** are reconstructions we are less sure of. Check
them against the book before relying on the exact wording or definition.

---

## 1. The big idea

The book ties the creative side of game design (prototyping, playtesting, iterating) to plain
project management (phases, milestones, schedules, burndown, bug tracking). The aim is a *healthier*
process with no uncontrolled overwork ("crunch"). Lemarchand calls the resulting metastructure
"playful": structure is there to free creativity, not to choke it. Development is still a messy,
looping cycle of design → build → playtest → analyze. The phases simply tell you which questions you
should be answering *now*.

### The four phases (Appendix A summarizes phases, milestones and deliverables)

| Phase | Book's subtitle (paraphrased) | Core question | Ends with |
|---|---|---|---|
| 1. Ideation | making ideas | What could this game be, and what do we want it to do to players? | Prototype builds + written project goals |
| 2. Preproduction | designing by doing | Can we prove the game works at real quality, and do we know what all of it is? | Vertical slice + game design macro (+ schedule), then commit or cancel |
| 3. Full production | building and discovering | Can we build everything on the map, in a healthy way? | Alpha (feature + sequence complete) mid-phase, Beta (content complete) at end |
| 4. Postproduction | fixing and polishing | Is it as good, stable and balanced as it can be? | Release candidate → gold master / release |

Note the placement: **Alpha and Beta are both milestones inside full production.** Postproduction is
the window *after* Beta, reserved for fixing, polishing and balancing. Many studio schedules skip that
window. Lemarchand's Uncharted 2 postmortem names the missing postproduction as a direct cause of
polish gaps and crunch.

---

## 2. Concept glossary (paraphrased)

**Blue-sky thinking.** Generate ideas freely before judging them: brainstorming, automatism (fast,
unfiltered sketching or writing), and other techniques. Designers should love lists. A plain list
or spreadsheet of ideas is a strong design tool.

**Research.** Internet, image research, libraries, field trips, interviews, shadowing. Keep research
notes. *For us:* genre teardown, fantasy-army reference, and mobile readability reference.

**Mechanics, verbs and player activities.** Describe a game by what the player *does* (verbs) and the
activities those verbs combine into. *Ours:* steer, choose (gate), shoot (road objects), cast (hero
ability), pick (boon). The activity is "grow and shape a warband, then spend it against a counter
puzzle".

**Three kinds of prototyping (verify the exact taxonomy).** The book splits prototyping into kinds
that differ in medium and purpose, roughly from physical or paper to playable digital. Its key claim
is that **every developer is a game designer**: anyone who builds and tests prototypes is making
design decisions.

**Build a toy, not a game.** A first digital prototype should explore one interesting action until
it is fun to fiddle with. Do not attempt a complete game structure. Building a whole game too early
leads to burnout and muddled answers.

**Sound in prototypes.** Even crude audio feedback makes a prototype dramatically more readable and
satisfying, so add it early.

**How many prototypes / when to follow a prototype.** Make several. When one surprises you in a good
way, consider following where it leads, even away from the original plan, as long as it still serves
the goals or the goals are consciously revised.

**Masterpiece syndrome.** Creative paralysis from expecting the first attempt to be a masterpiece.
The cure is to make small, imperfect, fast things.

**Emotional side of prototype playtests.** Watching people struggle with your idea is hard. Expect it,
and separate your ego from the build.

**Communication as a design skill.** Collaboration, leadership and conflict are core skills. Use active
listening and clear, brief statements. "Sandwiching" means framing criticism between genuine positives.
Respect, trust and consent come before critique.

**Project goals = experience goals + design goals.**
- *Experience goals*: the experience we want players to have. Emotions, moods, sensations, what
  players will do and come to understand. Write them down, specific enough to settle arguments.
- *Design goals*: everything else we as makers want from the project. Tech we want to use,
  platform, audience, business aims, and *repertoire and growth* (skills the team wants to build).
- Consider the possible audience, and what it means to develop for a specialized platform
  (for us: phones, touch, portrait, short sessions).
- Goals guide every later decision. You may modify them, but deliberately, and the book has a
  section on when to do so.

**End of ideation.** Timebox ideation. Final prototyping advice and a summary of deliverables. The
deliverables are prototype builds plus written project goals.

**Gaining control of the process.** Assembly-line and waterfall thinking fail for creative,
novel work. Preproduction is where you plan, but you plan by building. Mark Cerny's "Method" is the
main influence: a preproduction that produces a publishable sample and a macro design, with the
option to cancel if it fails.

**Vertical slice.** A short, high-quality, representative stretch of the game. It contains:
- the **core loop** working well;
- the **Three Cs**: character, camera, controls;
- **sample levels** built with a **blockmesh** process (layout in simple geometry first, then art);
- a **"beautiful corner"**: a small area pushed to final visual quality to set the art target;
- correct size and quality for the sample levels. Keep it small and make it excellent.

The slice is challenging but rewarding. It removes the remaining uncertainty about art style, sound
and feel before the team commits to production (Lemarchand has described it this way in writing).

**Building a vertical slice (practical rules).** Work from a prototype. Build an early sequence from
the game, but *not* the very beginning (the opening is the hardest part and gets built later). Iterate
on core elements. Commit to an engine and platform now. Practice good housekeeping (folder hierarchy,
naming). Add debug functions. Fail early, fail fast, fail often. Work together, in person or online.
Save and categorize design materials. Be guided by project goals. Preproduction can't be scheduled
conventionally, so **timebox** it.

**Playtesting (ch. 12).** Rests on Don Norman's three models. The *designer's model* is how we think
the game works. The *system image* is what the game actually shows. The *user's model* is what players
come to believe. Playtesting exposes gaps between them. Use **affordances and signifiers** to close
the gaps. Playtest for **legibility** (can players read and understand it?) and **experience** (does
it make them feel what the goals say?). Run playtests regularly. Evaluate feedback carefully: players
are good at reporting *problems* and poor at prescribing *solutions*. Use the "**I like, I wish,
What if…?**" format for structured feedback. Designers and artists have their own ways to playtest
their work.

**Concentric development (ch. 13).** Systems are organized in hierarchies (the book opens the chapter
with a fable about this). Build primary mechanics first until they are complete and polished. Then
add secondary mechanics, then tertiary ones. Expose **design parameters** for tuning. Make **test
levels** (gyms). **Polish as you go**. **Don't use defaults**, since engine defaults make games look and
feel generic. Polish doesn't need to be expensive: punk-style, scrappy polish counts. Concentric
development fits modular systems and fits agile. It helps manage time because there is always a good,
playable core to fall back on. It also lines up with the agile idea of maximizing the work you don't
do. Naughty Dog's Jak X postmortem describes the same practice: core mechanics first and polished,
then work outward, and weak weapons could be dropped without breaking anything.

**Preproduction deliverable: the vertical slice (ch. 14).** Deliver a build plus supporting
materials. Learn about scope from how long the slice took. Playtest the slice. Focus-test the
title and early key art.

**Against crunch (ch. 15).** Crunch is uncontrolled, extended overwork. It harms health, families,
careers and studios, and it often stems from underestimation and poor planning rather than real
necessity. A deliberate process with honest scheduling and scoping is the remedy.

**Story structure for game designers (ch. 16).** Aristotle, Freytag's pyramid. Game structures mirror
story structure. Story and gameplay are fractal: rising tension and release at the scale of a moment,
an encounter, a level and the whole game. *For us:* each 3–5 min run is a mini-Freytag. Segment 1
builds, segment 2 complicates, boon is the breath, boss is the climax, results screen is the
denouement. A realm is the same shape at larger scale.

**Game design macro (ch. 17–18).** A preproduction deliverable in two parts:
1. a short **game design overview** (a few pages) describing the whole game;
2. the **game design macro chart**: a spreadsheet with one **row** per sequential chunk of the
   game (level, area, sequence) and **columns** for the attributes that matter. For each row the book
   stresses three columns: **player goal** (what the player is trying to do), **design goal** (what
   we intend that chunk to achieve, e.g. teach X, test Y), and **emotional beat** (what it should feel
   like). Other columns vary by game (location, mechanics introduced, enemies, story beats, etc.).
- It is the *map for full production*. It enables scheduling, shows the whole game's rhythm on one
  page, and prevents feature creep.
- Once production starts it is treated as **set in stone** (at the level of what exists and in what
  order). It is *not* a design bible. Detailed **micro design** happens just in time during
  production.
- Writing it: choose the **granularity** of rows, then **sequence** them (pacing, introduction of
  mechanics, difficulty and intensity curves), make it **complete** (every part of the game has a row),
  and adapt it for **nonlinear games** (for us: modes such as endless and daily that aren't
  sequential).
- Naughty Dog's Uncharted 2 macro was roughly 70 rows (DICE 2010 coverage). The book's appendix shows
  a detail from it. The companion site offers a macro chart template and examples.

**Scheduling (ch. 19).** Start simple: count the person-hours available (people × hours/week ×
weeks, minus holidays and overhead). List tasks with estimates, owner and status. Scope by comparing
estimates to hours. Track with a **burndown chart**: remaining work plotted over time against the
ideal line. Burndown makes it obvious when to **decide what can be cut** or to **reschedule**. The book
argues burndown charts build trust and respect because everyone sees the same truth. The companion
site has a burndown template.

**Milestone reviews (ch. 20).** Run them at each milestone. They can be internal or external. Format:
present the build, play it, then give notes. Modeled on **Pixar's Braintrust**: candid, constructive
notes from peers, with the presenters keeping ownership of what to do next. A good note is specific,
actionable, and tied to goals, and it describes problems rather than dictating fixes. Presenters
should listen, take notes, and avoid defending. When presenting to stakeholders (publisher, funders),
prepare. The process is emotionally demanding, so plan for that.

**Challenge of preproduction (ch. 21).** At the end of preproduction you must commit to a design. If
preproduction did not go well, **canceling the project** is a legitimate, even healthy outcome. The
chapter ends with a summary of preproduction deliverables.

**Character of full production (ch. 22).** Present the slice and macro to the whole team. Work
through the task list. Change gears: preproduction exploration gives way to execution. Check in on
project goals. Hold **stand-up meetings**. Full production has its own milestones. The chapter covers
**what order to build the game in**, **game feel and juiciness**, focuses for full production, and
**when it's OK to take a risk** during production (rarely, deliberately, and with a fallback).

**Types of testing (ch. 23).** Informal playtesting, design-process testing, QA testing, automated
testing, public-facing testing (betas, demos).

**Formal playtests (ch. 24–25).** Naughty Dog-style formal playtesting scaled for everyone. Prepare a
**script** (what the moderator says), a **survey**, and **exit interview** questions. Focus-test the
title, key art and logo. Then logistics: finding playtesters, location, time, a **playtest
coordinator**, preparing the room, arrival, pre-briefing, the play session, the debrief, cleanup,
**analyzing results**, acting on feedback, dealing with difficult feedback, and planning the next round.
Companion site: survey template (Doc and Form) and survey-data spreadsheet.

**Game metrics (ch. 26).** Naughty Dog's use of metrics. Implementing metrics, **consent** for
metrics data, testing the metrics system, visualizing the data, an implementation checklist, and the
limits of metrics (they say *what*, rarely *why*). In the Uncharted 2 postmortem, the team uploaded
per-player timings and deaths between checkpoints. They took medians and color-coded cells above or
below targets so problem areas jumped out, then reviewed the matching gameplay video.

**Alpha phase and bug tracking (ch. 27).** A simple bug-tracking method: spreadsheet, severity,
status, owner. The companion site has a template.

**Alpha milestone (ch. 28).** Features vs. content. **Feature complete**: all features exist and
function. **Game sequence complete**: the game can be played from start to finish, with stubs where
content isn't done. A good **onboarding sequence** exists by Alpha. Choose the title at Alpha. Use the
Alpha milestone review fully, since it is a key decision point.

**Stubbing things in (ch. 29).** A stub is a placeholder that stands in for unfinished content or
functionality, so the game is sequence-complete and testable. Stubbing content is complementary to
concentric development of mechanics.

**Reaching the audience (ch. 30).** Marketing plan, website and press kit, contacting press,
social media campaign, influencers, working with professional marketers.

**Beta milestone (ch. 31).** What's needed, and completeness: all content in, nothing new added
after. The beta phase also covers **game health** (stability, performance), credits and attribution,
the challenge of reaching Beta, and the Beta milestone review.

**Postproduction phase (ch. 32).** How long it should take. Bug fixing, polishing, balancing.
**Mobility of viewpoint**: deliberately shift perspective (new player, expert, different
abilities and contexts) to see the game freshly. **Postproduction waves**: repeated passes over
the whole game.

**Release candidate (ch. 33).** A build that could ship. From RC to gold master, then release.

**Certification (ch. 34).** Platform-holder requirements, timeline, passing or failing, updates after
cert, content ratings. *For us: App Store review + Google Play policy, IARC age ratings.*

**Unexpected game design (ch. 35).** Design opportunities that show up late or from unexpected places.
Be ready to notice them, while respecting the Beta freeze.

**After we've finished (ch. 36).** Release, a **post-project review** (postmortem), **rest**,
**post-project blues**, the next project, R&D time, starting the next project with some direction,
and knowing when to leave a team.

---

## 3. Chapter-level map → where it applies to Fantasy Warband Runner

| Part / Ch. | Title (from TOC) | Our use |
|---|---|---|
| Intro | — | Why process; anti-crunch framing |
| **Phase 1: Ideation** | | |
| 1 | How to Begin | Start now with toys |
| 2 | Blue Sky Thinking | Gate/rune/enemy idea lists → `docs/design/lists.md` |
| 3 | Research | Genre teardown, competitor ads |
| 4 | Game Prototyping: An Overview | Verbs: steer/choose/shoot/cast/pick |
| 5 | Making a Digital Game Prototype | Toys T1–T4 (SKILL.md, ideation) |
| 6 | Communication as a Game Design Skill | Feedback format, team norms |
| 7 | Project Goals | `project-goals.md` (template) |
| 8 | The End of Ideation | Ideation exit criteria |
| **Phase 2: Preproduction** | | |
| 9 | Gaining Control of the Process | Timebox preproduction |
| 10 | What Is a Vertical Slice? | Slice spec: Elven Forest run + Hydra |
| 11 | Building a Vertical Slice | Debug tools, housekeeping, commit to Godot version |
| 12 | Playtesting | playtesting.md |
| 13 | Concentric Development | Ring plan: core → formation/hero → shootables/runes/boons |
| 14 | Preproduction Deliverable — The Vertical Slice | Slice exit checklist |
| 15 | Against Crunch | Hour caps, burndown-driven cuts |
| 16 | Story Structure for Game Designers | Run = mini-Freytag; realm arcs |
| 17 | Preproduction Deliverable — The Game Design Macro | Macro overview + chart |
| 18 | Writing a Game Design Macro Chart | Granularity: one row per level; modes as extra rows |
| 19 | Scheduling | Person-hours, burndown |
| 20 | Milestone Reviews | Review template |
| 21 | The Challenge of Preproduction | Go / pivot / cancel |
| **Phase 3: Full production** | | |
| 22 | The Character of Full Production | Sprint rhythm, build order |
| 23 | Types of Testing | Test plan per milestone |
| 24 | Preparing for a Formal Playtest | Script, survey, exit interview |
| 25 | Running a Formal Playtest | Logistics checklist |
| 26 | Game Metrics | Event list, consent, dashboards |
| 27 | The Alpha Phase and Bug Tracking | Bug severity scheme |
| 28 | The Alpha Milestone | Alpha checklist |
| 29 | Stubbing Things In | Stub realms/bosses for sequence completeness |
| 30 | Reaching the Audience for Our Game | Store page, ad captures, community |
| 31 | The Beta Milestone | Beta checklist, credits/licenses |
| **Phase 4: Postproduction** | | |
| 32 | The Postproduction Phase | Polish waves; viewpoint list |
| 33 | The Release Candidate Milestone | RC criteria |
| 34 | The Certification Process | Store review prep |
| 35 | Unexpected Game Design | Late opportunities → update backlog |
| 36 | After We've Finished | Postmortem, rest, live updates |
| App. A | Four Phases, Milestones, and Deliverables | Gating table in SKILL.md |
| App. C | Uncharted 2 macro (detail) | Example of macro granularity |

Companion templates (playfulproductionprocess.com/templates): folder hierarchies (ch. 11), macro
chart template (ch. 17), example macros (ch. 18), burndown (ch. 19), playtest survey (ch. 24), survey
data sheet (ch. 25), metrics resources (ch. 26), bug tracker (ch. 27), example cert requirements
(ch. 34). **Copy these into Google Sheets or Docs. They are the canonical versions. Ours in
templates.md are adapted, not copies.**

---

## 4. Lemarchand's practice outside the book (postmortems and talks)

- **Jak X (2006 postmortem):** started from three simple top-level goals. Kept the game always running,
  with a weekly build from the start and team play sessions. Developed concentrically. Ran short
  brainstorms (2–3 hours) over the first three weeks that produced a concise design doc, then moved
  to living wiki docs. Built level blockmeshes from paper maps so art could follow design. Made tuning
  changes in small, tracked batches rather than broad churn. Put a few experienced playtesters on the
  project early. Used metrics in focus tests to find difficulty spikes. Natural selection on content:
  about 15 events were built, 11 kept by Beta. Lesson: the team needed an explicit test plan earlier
  because the game's footprint outgrew it.
- **Uncharted 2 (2010 postmortem):** ran 15 formal playtests in the last 10 months (versus 7 over
  three years on the first game). Built a cheap in-house playtest room. Metrics plus video review found
  "progression brick walls". What went wrong: preproduction and production blurred. A big feature
  (co-op) was added mid-production. Dialogue and content went in when only fixes should have. There
  was no postproduction window. Months of unmandated but real crunch followed. Takeaways: plan the
  macro earlier, set internal deadlines, cut early enough to *coast* rather than only *survive*.
- **DICE 2010:** Naughty Dog had no dedicated producers. Designers and leads took on production
  duties. Preproduction was loose, then a roughly 70-row macro spreadsheet anchored full production,
  where levels served as milestones and detailed design happened just in time. The caveat he gave:
  this works with very senior, trusted staff. It is not universal.
- **Games User Research interview:** playtest even crude prototypes. Have one person own playtest
  logistics. Recruit fresh players rather than fellow devs. Distinguish rigorous user research from
  designer-led playtesting. Treat "fun" as too narrow a target. Crunch and skipped playtests feed each
  other.

## Sources

- MIT Press listing: https://mitpressbookstore.mit.edu/book/9780262045513
- Table of contents (GBV scan, section-level): https://www.gbv.de/dms/weimar/toc/1740945166_toc.pdf
- Retail TOC (chapter-level): https://campusstore.miamioh.edu/playful-production-process-game-designers/bk/9780262045513
- Companion site and templates: https://www.playfulproductionprocess.com/ and https://www.playfulproductionprocess.com/templates/
- Interview: https://gamesuserresearch.com/richard-lemarchand-playtesting-and-a-playful-production-process/
- Talks list: https://www.richardlemarchand.com/?p=4
- Jak X postmortem PDF: http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-February-2006-Jak-X-Postmortem.pdf
- Uncharted 2 postmortem PDF: http://www.richardlemarchand.com/wp-content/uploads/2025/11/GDM-March-2010-Uncharted-2-Postmortem.pdf
- DICE 2010 report: https://www.gamedeveloper.com/game-platforms/dice-2010-naughty-dog-s-lemarchand-on-why-the-studio-has-no-producers
- GDC 2012 "Attention, Not Immersion": http://www.gdcvault.com/play/1015745/Attention-Not-Immersion-Making-Your
- Review (Manchester Game Centre): https://manchestergamecentre.org/blog-db/2022/4/25/a-playful-production-process
- Cerny Method slides: https://www.slideshare.net/holtt/cerny-method
- Level Design Book on preproduction and experience goals: https://book.leveldesignbook.com/process/preproduction
- The Video Game Library book page: https://www.thevideogamelibrary.org/book/a-playful-production-process-for-game-designers-and-everyone
