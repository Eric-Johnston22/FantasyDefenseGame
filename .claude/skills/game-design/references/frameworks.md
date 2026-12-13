# Design Frameworks, Applied to the Warband Runner

Each framework below is paraphrased, then translated into concrete questions and rules for this game. Use them as lenses for critique, not as checklists to satisfy mechanically.

---

## 1. MDA: Mechanics, Dynamics, Aesthetics (Hunicke, LeBlanc, Zubek, 2004)

**Idea.** Designers build *mechanics* (rules, data, code). Mechanics in motion with a player produce *dynamics* (run-time behavior). Dynamics produce *aesthetics* (the emotional responses the player has). Designers see the game mechanics-first; players experience it aesthetics-first. The paper proposes a vocabulary of aesthetics instead of the vague word "fun": Sensation, Fantasy, Narrative, Challenge, Fellowship, Discovery, Expression, Submission (pastime).

**Our target aesthetics (ranked).**
1. **Sensation** — the crowd swelling, gates shattering, a meteor flattening a horde.
2. **Challenge** — reading the lane and making the right gate/boon call under light time pressure.
3. **Fantasy** — commanding a high-fantasy warband against iconic monsters.
4. **Expression** — building a warband identity (fire archers, holy knights) through gates and boons.
5. **Submission** — a relaxing 3–5 minute pastime; one-finger, low friction.
6. **Discovery** — bestiary codex, new realms, secret gates.
Not targeted: Fellowship (no multiplayer in scope), Narrative (light flavor only).

**How to use it.** When a proposal arrives, trace backwards: which aesthetic is this for, what dynamic creates it, and which mechanic produces that dynamic? If you cannot name the aesthetic, the mechanic is suspect.

| Mechanic | Intended dynamic | Aesthetic |
|---|---|---|
| `x2 Archers` gate | Ranged count balloons before a harpy section | Challenge (planning), Sensation |
| Skeletons reassemble unless holy/fire | Players seek holy/fire gates before marsh segment | Challenge, Discovery |
| Promotion gate `Militia -> Knights` | Count drops but power rises; trade-off moment | Challenge, Expression |
| Hero Meteor on cooldown | Saving it for the dense goblin wave | Challenge, Sensation |
| Number pop + unit spawn burst | Every gain feels physical | Sensation |

**Pitfall MDA warns about.** Tuning a mechanic in isolation can wreck a dynamic. Example: buffing archer DPS 20% makes `x2 Archers` the dominant gate everywhere, which collapses the gate decision (dynamic) and kills Challenge (aesthetic).

---

## 2. Core loops, compulsion vs. intrinsic motivation (Self-Determination Theory)

**SDT (Ryan, Rigby, Przybylski, 2006).** Games pull players in because they satisfy three psychological needs: **Competence** (feeling effective and growing in skill), **Autonomy** (meaningful, volitional choice), and **Relatedness** (connection to others). Need satisfaction predicted enjoyment and short-term well-being in their studies; games differ in how well they satisfy these needs.

**Compulsion loops** (variable rewards, streak loss, timers) can drive return visits without satisfying needs. They produce engagement that players later resent. Pillar 4 forbids the worst of them; this section is the positive version.

**Our loops.**
- **Micro loop (seconds):** see gates/threat -> steer -> gate resolves with juice -> army changes -> clash. Competence comes from reading and steering well.
- **Run loop (3–5 min):** 3 segments -> boon pick (1 of 3) at checkpoints -> boss -> reward screen. Autonomy from boon/gate choices; Competence from beating the boss.
- **Meta loop (days):** gold -> Armory upgrade -> try harder realm/hero -> codex entries. Competence via visible growth; Autonomy via choosing upgrade paths.

**Rules derived from SDT.**
- **Competence:** failure must be legible (show *why* you lost: "Trolls regenerated — no fire"). The defeat screen suggests a counter.
- **Competence:** progression must come mostly from player skill and knowledge, with Armory as a smoother, not a gate.
- **Autonomy:** every run must offer at least 2 viable composition strategies. No mandatory boon.
- **Autonomy:** never punish players for not returning (no streak loss, no decaying rewards).
- **Relatedness (light):** daily seeded run with a shared leaderboard and shareable end-of-run card; that is the scope.

---

## 3. Flow (Csikszentmihalyi; Jenova Chen's "Flow in Games")

**Idea.** Flow happens when challenge and skill are balanced, goals are clear, and feedback is immediate. Too hard -> anxiety; too easy -> boredom. Chen's thesis argued for difficulty that adapts *through player choice* (players choose how much risk to take) rather than hidden rubber-banding.

**Application.**
- Clear goal every few seconds: the next gate pair is always visible before the current one resolves.
- Immediate feedback: gate results apply within ~100 ms with a number pop.
- **Player-driven difficulty, Chen-style:** risky lanes (cursed gate you can shoot to flip, chest guarded by orcs) give the player optional challenge. Skilled players self-select harder lines; novices take the safe line and still progress.
- Avoid hidden dynamic difficulty adjustment in leaderboard modes (daily seeded run must be identical for all). In campaign, a mild "mercy" (e.g. after 3 failures on a level, offer a free starting boon) is acceptable if disclosed.

---

## 4. Schell's Lenses (The Art of Game Design)

Schell offers 100+ "lenses": short question sets that force you to view a design from one angle. Use them as critique prompts. The ones most relevant here, phrased for our game:

- **Essential Experience:** What exact feeling should the player have when passing a `x3` gate? What is the minimum we need to deliver it?
- **Surprise:** What will surprise a player on run 20? (Secret gates, cursed-gate flips, a boss that changes the lane.)
- **Fun / Curiosity:** What question does each segment plant ("what is behind the cage?")?
- **Problem Solving:** What problem is the player solving in this segment? If none, it is a pacing breather — is that intended?
- **Meaningful Choices / Triangularity:** Does each gate pair offer a safe low-reward option vs. a risky high-reward option?
- **Skill vs. Chance:** Where does randomness enter (boon offers, gate rolls) and can skill mitigate it (rerolls, reading previews)?
- **Simplicity/Complexity:** Is a new mechanic emergent from existing ones, or bolted on?
- **Visible Progress:** Can players see they are getting better between runs?
- **Juiciness:** Does every input produce a satisfying, proportional response?
- **The Player:** Who is this for? (Commuter, one hand, sound off, 3–5 minutes.)

How to use: in design reviews, pick 3–5 lenses relevant to the proposal and answer each in one or two lines.

---

## 5. Koster: A Theory of Fun

**Idea.** Fun is the brain's reward for learning patterns. Boredom arrives when a game stops teaching — either because it is mastered or because patterns look like noise.

**Application.**
- **Each realm teaches a new pattern.** Elven forest: gates and basic composition. Dwarven mines: shield walls (need arcing magic) and orc brutes (need sustained DPS). Undead marsh: skeletons/holy/fire and cultist conversion. Dragon peaks: flying enemies and bosses with lane-wide attacks.
- **Introduce, develop, twist, combine.** Show a mechanic alone (safe), then with pressure, then subverted (cursed gate that becomes positive), then combined with others.
- **Late-game novelty must come from combinations**, not new rules forever. Endless mode recombines enemy archetypes and gate types.
- **Noise check:** if testers cannot predict the outcome of a gate choice better than chance, the pattern is noise. Fix readability or numbers.

---

## 6. Game feel and juice (Swink; Jonasson & Purho)

Swink defines game feel as real-time control of virtual objects in a simulated space, with interactions emphasized by polish. Jonasson and Purho's GDC Europe 2012 talk showed how layering small effects (tweens, particles, screenshake, sound) transforms a bland prototype. Full treatment: `game-feel.md`.

---

## 7. Experience goals and playful production (Lemarchand)

Lemarchand's *A Playful Production Process* (MIT Press, 2021) recommends stating **experience goals** early: short descriptions of what the player should feel and do, used as the yardstick for every decision and every playtest. Paired with frequent playtesting and phase gates (ideation -> preproduction -> full production -> polish), it keeps a small team focused and avoids crunch.

**Our experience goals (draft; revise after greybox).**
1. "I feel like a warlord whose army visibly snowballs because of my choices."
2. "I can tell, in under a second, what each gate does and what threat is coming."
3. "When I lose, I know what I would do differently next time."
4. "One more run" feels like my choice, not the game's pressure.

**Process rules.**
- Every design doc starts with the experience goal it serves (see `design-doc-templates.md`).
- Playtests ask whether goals were met ("What did you feel when the army doubled?"), not "did you like it".
- Preproduction exit criterion: the greybox (placeholder shapes) is fun for 10 consecutive runs with no art.

---

## 8. Interesting decisions (Sid Meier)

Meier's oft-repeated line, "a game is a series of interesting decisions" (GDC 1989, revisited at GDC 2012). His later talk lists traits of interesting decisions: trade-offs, situational value (best choice depends on context), personal style/customization, and short- vs. long-term considerations. A decision with an obviously correct answer is not interesting.

**Gate-pair audit.** For each gate pair, write which option is better *and in which situations*. If one answer covers every situation, redesign:
- **Trade-off:** `+15 Militia` vs `Militia -> Knights` (count vs. quality).
- **Situational:** `x2 Archers` beats `+20 Militia` only if harpies are next. Show the next segment's enemies in a preview banner so the choice is informed.
- **Short vs. long term:** take gold chest (meta) vs. take `+10` (survival now).
- **Style:** fire runes vs. holy runes both solve skeletons, but lead to different boon synergies.

**Decisions that are not decisions** (avoid): a `+5` next to `x3` with army of 20; a choice whose outcome is invisible; a choice made at a speed the player cannot read.

---

## Sources
- Hunicke, LeBlanc, Zubek, "MDA: A Formal Approach to Game Design and Game Research" (2004): https://users.cs.northwestern.edu/~hunicke/MDA.pdf
- AAAI listing of MDA paper: https://aaai.org/papers/ws04-04-001-mda-a-formal-approach-to-game-design-and-game-research/
- Ryan, Rigby, Przybylski, "The Motivational Pull of Video Games: A Self-Determination Theory Approach" (2006): https://link.springer.com/content/pdf/10.1007%2Fs11031-006-9051-8.pdf
- Tyack & Mekler on SDT in games HCI research (2024): https://arxiv.org/html/2405.12639v1
- Jenova Chen's flow/DDA thesis coverage: https://www.engadget.com/2006-09-12-flow-in-games-an-interactive-thesis-on-dynamic-difficulty.html
- Jenova Chen overview: https://en.wikipedia.org/wiki/Jenova_Chen
- Schell, The Art of Game Design: A Book of Lenses (3rd ed.): https://www.routledge.com/The-Art-of-Game-Design-A-Book-of-Lenses-Third-Edition/Schell/p/book/9781315208435
- Koster, A Theory of Fun for Game Design (O'Reilly listing): https://oreilly.com/library/view/theory-of-fun/9781449363208
- Swink, Game Feel (Gamasutra feature): https://GamaSutra.com/design/game-feel-the-secret-ingredient
- Jonasson & Purho, "Juice It or Lose It" (GDC Vault): https://gdcvault.com/play/1016487/
- Lemarchand, A Playful Production Process (publisher page): https://penguinrandomhouse.com/books/675860/a-playful-production-process-by-richard-lemarchand
- Lemarchand interview on playtesting: https://gamesuserresearch.com/richard-lemarchand-playtesting-and-a-playful-production-process/
- Sid Meier GDC 2012 "Interesting Decisions" coverage: https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions
- GDC Vault, Interesting Decisions: https://gdcvault.com/play/1015756/Interesting
