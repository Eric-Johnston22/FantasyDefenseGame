# Project Goals — v1 draft (2026-12-13)

Change log: 2026-12-13 — v1 drafted (production-lead + game-designer). **Status: draft, needs the user's agreement** to close Ideation. Revisit at the M2 greybox review.

## Experience goals (what players feel / do / understand)

Each must be observable in a playtest. Targets are greybox hypotheses.

| # | Goal | Pillar(s) | Playtest signal (greybox target) |
|---|---|---|---|
| E1 | Players feel the warband **swell through gates, then crash into a horde**, and react out loud when a multiplier lands. | The ad is the game | >= 3 of 5 name a gate or clash as "best moment"; `WOW` tags at x-gates |
| E2 | Players **read the threat ahead and pick the counter over the bigger number**, and feel clever doing it. | Meaningful gates | Trap-pair correct pick <= 40% run 1 and >= 60% by run 3; no gate pair picked > 85% |
| E3 | Players **steer exactly where they meant to**, even mid-clash, and always know where the army, threat and next gates are. | Readable chaos | Intended = actual gate >= 90%; <= 1 `LOST` tag per run |
| E4 | After a loss, players **can say what they would do differently** (e.g. "no fire vs trolls"). | Readable chaos, Meaningful gates | >= 70% name the real cause by run 3 |
| E5 | **Starting another run feels like the player's own choice**: no timer, wall or nag stands in the way. | Respectful monetization, The ad is the game | >= 60% tap Retry within 10 s unprompted; median >= 3 voluntary runs |

Later (vertical slice onward): E6 — each realm feels like a distinct fantasy place with its own enemies and puzzle (observe: one-sentence descriptions).

## Design goals (what we, the makers, want)

| Type | Goal | How we know it is met |
|---|---|---|
| Tech | Data-driven, deterministic sim: all tuning in `.tres` Resources, sim in `core/` with no Nodes, 30 Hz fixed tick | A tuning pass needs zero code edits; determinism test passes (same seed -> same hash) |
| Tech / platform | Greybox: 60 fps on PC at 150 allies + 80 enemies. Launch: 60 fps target / 30 fps floor at ~300 units on a mid-range Android phone | Profiler capture (PC at M2, device at M3) |
| Platform | Portrait (9:19.5), one finger only; mouse drag maps 1:1 to touch | Whole run playable with one pointer; quick device check before M3 |
| Learning | Telemetry from day one: gate picks, cause of death, army per checkpoint, run time | One CSV/JSONL per run, opens in a spreadsheet |
| Business / marketing | Every ad is real gameplay (pillar 1). Respectful monetization only (pillar 4). "Commercially OK" = **TBD by user before M3** | Raw 15 s greybox capture: 3 of 5 viewers describe the loop correctly. Definition written down |
| Scope / health | Launch = Tier 1 of the cut list (or less). <= 12 h/week sustained, no crunch as a plan | Hours log; two over-cap weeks in a row triggers a cut |
| Repertoire | Learn data-oriented crowd sim, mobile profiling, Blender -> glTF pipeline, running a soft launch | Each has a shipped artifact by its milestone |

## Pillars -> goals map

| Pillar | Experience goals | Design goals |
|---|---|---|
| The ad is the game | E1, E5 | Business / marketing |
| Meaningful gates | E2, E4 | Tech (data-driven gates) |
| Readable chaos | E3, E4 | Tech / platform, Platform |
| Respectful monetization | E5 | Business, Scope / health |
