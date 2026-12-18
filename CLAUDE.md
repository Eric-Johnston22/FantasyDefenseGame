# Fantasy Warband Runner

High-fantasy math-gate crowd-runner for mobile (Godot 4, Blender art). The game is ONLY the action run, with small side systems and respectful monetization. Read `docs/game-brief.md` first; every decision is checked against its pillars.
**Tone (D26):** classic high/low fantasy tropes, a little grimdark (brief, "Tone and setting"): every unit, enemy, element and card does what a fantasy fan expects; grim through stakes and mood, not gore.

## Stage
Ideation -> early preproduction. Next milestone: PC greybox prototype ("find the fun"). See the game-production skill for phase exit criteria.

## Skills (`.claude/skills/`)
| Skill | Use for |
|---|---|
| `game-design` | mechanics, gates, units, enemies, bosses, boons, balance math, UX, monetization review |
| `game-production` | phases, milestones, scope/cut lists, playtests, reviews (Lemarchand's *A Playful Production Process*) |
| `godot-engine` | Godot 4 APIs, **canonical folder layout**, renderer, MultiMesh crowds, input/UI, export, IAP/ads, tests |
| `game-programming` | sim architecture, determinism, data-oriented crowds, spatial hash, combat, AI/bosses, procgen, testing |
| `game-shaders` | stylized/toon, **canonical crowd & VAT data contract**, gameplay VFX, mobile GPU cost |
| `blender-3d` | low-poly budgets, rigging/animation, VAT bake, glTF export, bpy scripts |

## Agents (`.claude/agents/`)
`game-designer`, `production-lead`, `godot-engineer`, `gameplay-programmer`, `shader-artist`, `blender-artist`. Each preloads its skill(s) and may spawn subtask agents.

## Single sources of truth
- Folder layout: godot-engine `SKILL.md` ("Folder layout"). Blender sources live in `art-src/` outside `res://`.
- MultiMesh `INSTANCE_CUSTOM` / VAT layout: game-shaders `SKILL.md` ("crowd data contract") and `shaders/vat_crowd.gdshader` header.
- If a skill conflicts with one of these, the source of truth wins; fix the other skill.

## Repo layout
- `game/` — the Godot project (`res://`), canonical folders from the godot-engine skill. `game/spikes/` holds throwaway experiments.
- `docs/` — brief and production plan (`docs/production/`; task status lives in `greybox-plan.md`, update it as tasks finish).
- `docs/decisions.md` — **every decision** (D-numbers: question, decision, why with the user's words, what it replaced). Add or supersede an entry whenever the user decides something; never delete one.
- `docs/devlog.md` — **development breadcrumbs**: one short dated entry per working step (what, why, results, commit). Add one with every commit that changes the game or the plan.
- `art-src/` (later) — Blender sources, outside `res://`.
- Commit at every working step; keep `greybox-plan.md` status current so any session can resume.
- **Balance:** `tools/bot_runner.gd` plays bot policies over seeds and writes metrics + a report to `metrics/<tag>/` (git-ignored); `--tweak` tests a lever without editing data. Keep each pass's report in `docs/balance/` and its decision in `decisions.md`.
- **Run all checks:** `powershell -ExecutionPolicy Bypass -File scripts\run-tests.ps1` (core/ purity check + GUT 9.7.1 tests headless; config in `game/.gutconfig.json`). Tests live in `game/tests/{unit,sim,golden}/`, files named `test_*.gd`.

## Environment
- **Project engine: Godot 4.8 stable** (standard build) at `C:\Users\ericm\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe` (use the `_console.exe` for headless/CLI). Skill shaders and GDScript verified on 4.8. Godot 4.6 .NET is also installed but not used.
- Python 3.14 is installed (`python` / `py`, real install at `C:\Users\ericm\AppData\Local\Python\pythoncore-3.14-64`): use it for tooling (metrics/CSV analysis, image checks, batch file edits).
- No Blender on this machine yet; Blender scripts in the blender-3d skill are untested.
