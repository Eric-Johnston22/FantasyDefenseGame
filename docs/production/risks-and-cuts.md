# Risks and Cuts — v1 (2026-12-13)

Score = Likelihood (1–5) x Impact (1–5). **Red >= 15**, amber 8–14, green <= 7. Re-score at the weekly producer slot and at every milestone. No red risk without an owner and a check date. Base register: game-production skill `references/milestones-and-scope.md` §7, adjusted for today.

## Risk register

| ID | Risk (cause -> effect) | L | I | Score | Mitigation | Trigger / check | Owner | Status |
|---|---|---|---|---|---|---|---|---|
| R4 | Brief scope (4 realms, 5 bosses, 3 modes, meta) far exceeds ~10 h/week -> never ships | 5 | 4 | **20** | Tiered cut list below; lean-launch option at M3; burndown weekly | M3 scope math; any week >10 h behind | production-lead | open |
| R5 | Saturated genre / high CPI -> game can't find players | 4 | 4 | **16** | Pillar 1; 15 s greybox capture check; M3c marketability gate | M2 capture test; M3c | production-lead | open |
| R1 | Godot crowd sim + render can't hold 30 fps at ~300 units on mid-range Android | 2 | 5 | **10** | G03 PC spike DONE 2026-12-13: render ~free, GDScript sim is the limit (~0.35 ms @300 on PC); budget 150/side. Next: device test; SoA + MultiMesh; cap visible units, show count as number; G03b on device if possible | G03 by 2027-01-25; device by M3 | godot-engineer | open |
| R2 | Gates collapse to "pick the bigger number" (pillar 2 fails) | 3 | 5 | **15** | Trap pair per segment; counter-driven enemies; pick-rate metrics; G26 bot if needed | P2 in R1/R2 | game-designer | open |
| R10 | Solo burnout / motivation loss over a multi-year schedule | 3 | 5 | **15** | 12 h/week cap; weekly playable build; show work to friends; rest week after each milestone; scale scope down, never hours up | 2 over-cap weeks in a row; 3 zero-hour weeks | user | open |
| R12 | Agent leverage unknown -> estimates off by 2x either way | 4 | 3 | 12 | Log actual hours per task; re-baseline at M2 and M3 | G31 | production-lead | open |
| R3 | Readability breaks with hundreds of units on a small screen | 3 | 4 | 12 | Color/silhouette rules from G11; render cap; small-phone test at M3 | `LOST` tags > 1/run | game-designer + shader-artist | open |
| R13 | Playtester supply: fresh eyes are consumed, solo part-time recruiting is slow | 3 | 4 | 12 | Contact list from January; remote sessions; save fresh testers for P1/P5 | < 6 confirmed 2 weeks before a round | user | open |
| R7 | Solo art throughput (Blender not installed, low-poly skill to build) | 4 | 3 | 12 | Nothing art in M2; install + pipeline spike early in M3; modular kits; asset packs that fit style | Slice art hours vs estimate | blender-artist | open |
| R16 | Greybox drifts into polish (juice, shaders, art) before proofs pass | 3 | 3 | 9 | Concentric rule; scope OUT list; shader work limited to G11/G22 | Any non-listed task in the log | production-lead | open |
| R11 | Godot 4.8 mobile renderer/export/thermal quirks | 3 | 3 | 9 | Pin 4.8; Mobile renderer from day one; device matrix of 3 at M3 | G03b; M3 | godot-engineer | open |
| R8 | Bespoke boss mechanics (Hydra regrow, Lich raise, Kraken) expensive | 3 | 3 | 9 | Shared `BossBrain`; one new boss tech per boss; Chieftain reuses troll tech in M2 | Hydra hours in slice | gameplay-programmer | open |
| R6 | Respectful monetization doesn't cover costs | 3 | 3 | 9 | User defines "commercially OK" before M3; supporter pack + cosmetics; low burn | Soft launch | user | open |
| R14 | No version control yet -> lost work, no safe experiments | 2 | 4 | 8 | G01 is the first task; commit daily; remote backup | 2026-12-21 | godot-engineer | open |
| R15 | No mid-range Android test phone -> device risk (R1) stays unproven until late | 3 | 3 | 9 | Buy/borrow one before M3 (decision); G03b if available now | 2027-01-25 | user | open |
| R9 | Store review rejections (ads SDK, privacy, age rating) | 2 | 3 | 6 | Compliance checklist at Beta; 1–2 weeks slack | RC | production-lead | open |

## Greybox cut list (if the M2 burndown slips; cut top-down)

| Order | Cut | Saves | Cost to the proofs |
|---|---|---|---|
| 0 | G26 headless bot runner (pre-cut) | 5 h | None; P2 judged from playtests only |
| 1 | G24 shootable cursed gate -> plain flat negative gate | 3 h | Small; one gate verb lost |
| 2 | G22 telegraph shader -> unshaded red quad | 2 h | None for greybox |
| 3 | Boons 6 -> 3 (always the same 3 offered) | 2 h | P4 weaker variety |
| 4 | G16 juice -> count pop + SFX only | 2 h | Risk to P3; watch reactions |
| 5 | Boss phase 2 (keep phase 1 slam + regen only) | 3 h | P4 shorter climax |
| 6 | Knights promotion gate | 4 h | Weakens P2 (one composition verb left: Fire) |

Never cut: playtest rounds, metrics logging, determinism test, debug overlay, the Fire rune trap pairs.

## Launch cut list (tiers; move items only at a milestone review or via change note)

| Tier | Contents | Rule |
|---|---|---|
| **0 — the game** | Drag-steer; add/multiply/negative gates; crowd clash; formation (melee/ranged/magic); promotion + rune gates; 1 hero with 2 abilities; checkpoint boon; end boss; readable at ~300 units on mid-range phone; retry, results, save | Cannot be cut; a failure here means pivot |
| **1 — launch target** | 2 realms (Elven Forest, Undead Marsh) ~10–15 levels each; Hydra + Lich King; 5–6 enemy types; 2 heroes; Armory; bestiary codex; daily seeded run; supporter pack, small cosmetics set, optional rewarded ads | Cut only at Alpha review. **Lean-launch option for M3:** Realm 2 + Lich King + codex move to Tier 2 (~300–450 h saved) |
| **2 — first updates** | Dwarven Mines + Siege Giant; Dragon Peaks + Bone Dragon; endless mode (unless near-free from daily seeds); heroes 3–4; dark cultists; shield walls; Kraken bridge | Build after launch; stub nothing |
| **3 — someday / next game** | Multiplayer/social beyond leaderboards; base building (excluded by brief); narrative campaign with cutscenes | Not planned |

Heuristics: cut whole rows (a realm, a boss), not quality everywhere; cut before art investment; prefer cutting features over content variety; never cut playtests, performance work or postproduction.
