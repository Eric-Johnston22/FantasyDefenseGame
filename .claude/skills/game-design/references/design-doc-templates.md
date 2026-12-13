# Design Doc Templates

Short templates. A design that does not fit on one page is usually two designs. Store finished docs in `docs/design/` (e.g. `docs/design/enemies/troll.md`). Each template starts with the experience goal (Lemarchand) and the pillars it serves.

---

## 1. One-page design (any feature)

```markdown
# <Feature name>
Status: idea | greybox | tuned | final        Owner:        Date:

## Experience goal
One sentence: what the player feels/does. ("I feel clever when I pick fire before the trolls.")

## Pillars served
- [ ] The ad is the game  - [ ] Meaningful gates  - [ ] Readable chaos  - [ ] Respectful monetization
Conflicts with any pillar? Explain.

## MDA trace
Mechanic -> Dynamic -> Aesthetic (one line each)

## Player decision(s)
What choice does this create? When is option A better than B? (Meier test)

## Rules
Bullet list, numbers as named parameters (link to the spreadsheet tab).

## Readability
How is it shown? Silhouette/color/icon/telegraph. Works with sound off? Colorblind-safe?

## Controls / UX
Any new input? (Default answer: none.) Thumb zone impact?

## Risks & open questions

## Greybox test plan
What would make us cut it? Metric + threshold (e.g. pick rate 20–80%).
```

## 2. Enemy spec

```markdown
# Enemy: <name>           Realm(s):          Threat points:

## Fantasy & trope
One line. Which trope does it embody?

## Decision it forces
(gate preference / lane position / ability timing / shooting priority)

## Stats (link to sheet)
HP | Armor/DR | DPS | Range | Speed | Flying? | Tags | Group size

## Behavior
Approach -> engage -> special action (with wind-up time) -> death

## Counters
| Counter | Type (soft/hard) | Efficiency gain | Guaranteed access before it? |

## Readability
Silhouette description (40 px test) | Color/value | Telegraph shape & duration | Distinct death/counter feedback

## Pairings
Good combos with other enemies and why.

## Codex entry (1–2 lines, player-facing hint)

## Performance
Rendered via MultiMesh? Per-unit shader effects? Max count on screen.

## Test
Expected losses for a median army; counter vs. no-counter TTK ratio target.
```

## 3. Boss spec

```markdown
# Boss: <name>      Realm:      Target duration: 45–75 s      HP: (formula)

## Experience goal

## Arena
Lane width, hazards, how steering stays relevant.

## Phases
| Phase | HP range | Attacks (new/changed) | Telegraph (shape, duration, sound) | Player response | Weak point window |
| P1 | 100–60% | | | | |
| P2 | 60–25% | | | | |
| P3 | 25–0% | | | | |

## Counter composition
What the realm's counter does here (target 25–35% faster), and how a non-counter army can still win.

## Hero ability moments
Where should each hero's abilities shine?

## Failure feedback
What the defeat screen says for the top 3 failure causes.

## HP sizing
HP = DPS_expected × T_target × uptime (show numbers). P25/P75 army clear times from sim.

## Juice
Phase transitions, weak-point hit-stop, death sequence (skippable).

## Readability risks
Which effects could hide telegraphs? How handled?
```

## 4. Boon spec

```markdown
# Boon: <name>       Rarity: Common | Rare | Epic | Legendary       Category: stat | rule | gate | rune | hero

## Text (<= 12 words) + icon
"Arrows pierce one extra enemy."

## Effect (precise)
Parameters and stacking behavior.

## Synergies
Tags/roles/boons it combines with; prerequisites (Legendary only).

## Offer weighting
Role affinity, counter affinity, realm restrictions.

## When is it the best pick?
At least one concrete run state. (If none: cut.)

## Risks
Dominance? Trap? Readability of the effect in combat?

## Telemetry targets
Pick rate 10–60%; win-rate delta within ±15 points.
```

## 5. Gate spec (for new gate types)

```markdown
# Gate type: <name>     Example label: "x2 Archers"

## Operation
Formula on army state (counts by role, tags).

## Label & icon
Readable at 7% screen width? Shape + color coding?

## Where it appears
Realms/segments, frequency, pairing rules (what it is paired with).

## Decision analysis
Crossover point / situational value. When is the other side better?

## Number sanity
Max effect on count; interaction with render cap and promotions.

## Feel
Juice entry (see game-feel catalog).
```

## 6. Hero spec

```markdown
# Hero: <name>      Fantasy:      Unlock: earnable (how) / purchasable (price)

## Passive (leadership aura)
## Ability 1 (defensive/panic): effect, cooldown (15–30 s), telegraph/feedback
## Ability 2 (offensive spike): effect, cooldown, feedback
## Situational strengths/weaknesses by realm
## Synergy boons (hero modifiers)
## Auto-cast behavior
## Power check: not stronger than other heroes in normalized daily run
```

## 7. Level / segment layout

```markdown
# Level <realm>-<n>      Budget B(L):      Intensity target per segment:

| Seg | Row/Event | Left | Right | Enemies | Road objects | Expected army (P10/P50/P90) |

Checkpoint boons: weighting notes
Boss: link to spec
Teaching goal of this level (Koster): introduce | develop | twist | combine
```

## 8. Playtest plan / report

```markdown
# Playtest <date>   Build:   Testers: (n, experience)

## Questions (tied to experience goals)
1. Could testers say what each gate did? (Goal 2)
2. After losing, could they say why? (Goal 3)

## Observations (what they did, not what they said)
## Metrics: wins per level, attempts, gate pick rates, boon picks, cause of death, time per run
## Quotes (short)
## Decisions: keep / change / cut, with owner
```

---

## Sources
- Lemarchand, A Playful Production Process (experience goals, playtesting): https://penguinrandomhouse.com/books/675860/a-playful-production-process-by-richard-lemarchand
- Lemarchand interview on playtesting: https://gamesuserresearch.substack.com/p/richard-lemarchand-an-exclusive-interview
- Scott Rogers, Level Up! boss design template chapter (O'Reilly listing): https://www.safaribooksonline.com/library/view/level-up-the/9780470688670/ch25.html
- Hunicke, LeBlanc, Zubek, MDA paper: https://users.cs.northwestern.edu/~hunicke/MDA.pdf
- Sid Meier, Interesting Decisions (GDC 2012) coverage: https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions
