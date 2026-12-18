# Production Plan — Fantasy Warband Runner

Living docs. Short on purpose. Process source: `.claude/skills/game-production/` (Lemarchand's *Playful Production Process*). Pillars: `docs/game-brief.md`.

> **CAPACITY ASSUMPTION: 12 h/week of the user's own time**, solo, part-time, with Claude agents doing most implementation.
> Planning uses **~10 focus h/week** (12 h minus 15% overhead for admin, reviews and setup).
> All estimates count *user* hours (briefing agents, reviewing, playing, fixing, playtesting). Agent leverage is the biggest unknown; the greybox measures it.
> **If the hours number is wrong, change it here first**, then rescale `milestones.md`.

## Status (as of 2026-12-13)

| | |
|---|---|
| Phase | Ideation -> early Preproduction |
| Ideation still missing | Written project goals (draft v1 now exists, needs agreement); crowd tech spike evidence (T4) |
| Next milestone | **M2 Greybox "find the fun"** (PC, placeholder shapes) |
| Greybox timebox | 16 work weeks (~160 h), review target **2027-04-19** (range 2027-03-29 to 2027-05-17) |
| Engine | Godot 4.8 stable, Mobile renderer. Blender not installed (not needed until the vertical slice) |
| Version control | None yet. First greybox task (G01) |

## Decisions

**All decisions, open and made, live in [../decisions.md](../decisions.md)** (D1 onward, with why
and what each replaced). The dev-cycle breadcrumbs are in [../devlog.md](../devlog.md). The table
below is the old copy, kept until it is pruned; add new decisions only to decisions.md.

### Open decisions (user), old copy

| # | Decision | Needed by | Default if no answer |
|---|---|---|---|
| D1 | Confirm 12 h/week | 2026-12-20 | 12 h |
| D2 | Agree project goals v1 | 2026-12-20 | Draft stands |
| D3 | Mid-range Android test phone: own one? model? buy/borrow? | 2027-01-25 | Device spike deferred to M3 (R1 stays red) |
| D4 | Boon after seg 2 (design rec.) or after seg 3 before boss (brief/skill wording) | G18 start | After seg 2 |
| D5 | Troll Chieftain: greybox-only, or a realm-1 mini-boss later | M2 review | Greybox-only |
| D6 | Lanes: 2-wide gate pairs (plan) or 3 | G10 start | **Decided 2026-12-13: 3 lanes** (left gates, horde middle, right gates) |
| D7 | Loss condition: army reaches 0 (hero death alone is not a loss) | G23 start | **Decided 2026-12-13: army = 0** (the keep has no HP) |
| D8 | Playtester thank-you budget | 2027-02 | Thanks + credit only |
| D9 | Remote git host for backups (GitHub private, etc.) | G01 | Local repo only |
| D10 | "Commercially OK" definition; launch scope (Tier 1 vs lean) | M3 | — |
| D12 | What does the player do besides steering? | — | **Decided 2026-12-14: the hero is the gun** (auto-fire down its lane, aim = lane), **gates grow when the hero shoots them** (hero only), **melee Brace (hold) / Charge (tap)** buttons |
| D13 | Gates or a siege? What is the core loop? | — | **Decided 2026-12-16 (trial): siege roguelite** — waves come at a keep with three wall rings (fall back when one breaks; lose = the keep falls), a draft of 1 of 3 cards between waves builds towers on build spots, adds soldiers, runes, masons, barracks. Gates are parked (runner run stays in the repo). Siege engines next. See `docs/siege-design.md` |
| D14 | How hands-on is the siege fight? | — | **Decided 2026-12-17 (trial): autochess** — squads deployed per lane between waves (no steering), the fight runs itself, the player taps Brace / Volley / Charge on cooldowns. The hero holds fire until the horde breaks through to the keep. See `docs/siege-design.md` |
| D15 | Lanes in the siege? | — | **Decided 2026-12-17: one wide road**, no lanes or squads. The army's line widens with its size until it fills the road, then deepens. Replaces D14's squads per lane (abilities and the hero rule stay) |
| D16 | Towers and the army in the siege? | — | **Decided 2026-12-17:** towers stand on the walls (3 slots per wall, fall with it); the army outside is the **vanguard**: 3 reinforcement orders per run, Glory for waves held (bonus thresholds), Sound the Retreat garrisons the wall |
| D11 | Runner or defense? | — | **Decided 2026-12-13 (first self-playtest): defense.** The army holds a line in front of its keep and only shifts sideways; gates slide in down the side lanes, waves march down the middle and swing out to the army. No clash brake, nothing to outrun |

## Docs

| File | What it is | Update when |
|---|---|---|
| [project-goals.md](project-goals.md) | Experience + design goals, pillar map | Only at a milestone review, in writing |
| [milestones.md](milestones.md) | Phase/milestone map, exit criteria, rough calendar | End of each milestone; when hours/week change |
| [greybox-plan.md](greybox-plan.md) | M2 in detail: scope, five proofs, tasks, tuning targets, DoD | Weekly (task status + actual hours) |
| [playtest-plan.md](playtest-plan.md) | Greybox playtest script, sheet, survey, decision rules | Before each round |
| [risks-and-cuts.md](risks-and-cuts.md) | Risk register + tiered cut list | Weekly producer slot; any slip |

Created later, when first needed (not before): `playtests/YYYY-MM-DD-<build>.md`, `milestones/<name>-review.md`, `postmortems/<name>.md`, `macro-chart.csv` (vertical slice), `schedule.md` (once tasks outgrow greybox-plan.md).

## How to update

1. **Weekly producer slot (30 min, fixed day, suggest Sunday):** update task status + actual hours in `greybox-plan.md`; re-score risks; check the burndown rule below.
2. **Burndown rule:** if remaining estimate exceeds remaining timebox by more than one week of capacity (~10 h), cut from the greybox cut list *that week* and note which item.
3. **Goals and scope change only on purpose:** edit `project-goals.md` or move a cut-list tier only at a milestone review or through a change note (template in the skill's `references/templates.md`). Add a change-log line with the date.
4. **Every playtest produces a report** within 48 h, linked from the milestone review.
5. Keep each doc under ~2 pages. If it grows, split or delete, don't append.
