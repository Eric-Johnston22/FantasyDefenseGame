# Balance and Math: Gates, Combat, Curves, Economy

All numbers are greybox starting values. The point is the *method*: write the formula, put it in a spreadsheet, simulate, playtest, and adjust the formula rather than hand-tweaking individual levels.

---

## 1. Gate math

### 1.1 Additive vs. multiplicative: the crossover point
For a crowd of `N`, an additive gate `+a` and a multiplier `xk` are equal when:

```
N + a = k * N   ->   N* = a / (k - 1)
```

- Below `N*` the additive gate is better; above it the multiplier wins.
- **Design rule:** for a gate pair to be a real decision, place it where the expected crowd `N` is within about ±30% of `N*`, *and* where previous choices push players to either side of it.

Worked examples:

| Pair | N* | Crowd 10 | Crowd 15 | Crowd 25 |
|---|---|---|---|---|
| `+12` vs `x2` | 12 | 22 vs 20 (add wins) | 27 vs 30 (mult wins) | 37 vs 50 (mult wins clearly) |
| `+30` vs `x3` | 15 | 40 vs 30 | 45 vs 45 (tie) | 55 vs 75 |
| `+20 Militia` vs `x2 Archers` (8 archers) | — | +20 bodies vs +8 archers | situational: depends on next enemy | — |

The last row is the important one: **composition gates make the decision about the upcoming threat, not arithmetic.** Arithmetic-only pairs should be the minority after the first realm.

### 1.2 Order of operations
Start 10, gates `+10` then `x2` = 40. Gates `x2` then `+10` = 30. Multipliers placed *after* additives reward setting up. Use this deliberately: in rows where you want to reward skillful pathing, put an additive in row 1 and the multiplier in row 2 on the *opposite* side, so taking both requires a lane change (a steering skill test).

### 1.3 Composition and role-specific gates
- `x2 Archers` multiplies only archers: `N_archer -> 2 * N_archer`.
- Promotion `Militia -> Knights` with conversion ratio `c` (e.g. 3 militia -> 1 knight): count drops by `(1 - 1/c)` of militia, power per unit rises. Set the knight's power at 1.2–1.5x the power of the `c` militia it replaces so it is a gain, but not a free one (knights are fewer bodies to absorb hits and cultist conversion).
- Rune gates (`+Fire to arrows`) add a tag, not a count. Their value is entirely situational (trolls, skeletons, Hydra). Always offer them with a visible upcoming reason.

### 1.4 Negative and cursed gates
- `-a` gates: size `a` at 20–40% of the expected crowd so they hurt but rarely end runs.
- Cursed shootable gates: start at `-a`, flip to `+a` after taking `H` damage. Choose `H` so a ranged-heavy army flips it in ~1.5 s of approach and a melee-only army cannot: rewards composition and gives the ranged role a utility job.
- Division gates (`÷2`): use rarely; they scale brutally with large crowds and feel unfair. Prefer `-a`.

### 1.5 Keeping numbers sane
Multiplicative chains explode: three `x2` gates turn 20 into 160; five turn it into 640.

Rules:
1. **At most one multiplier per gate row; multipliers are x2 or x3 in campaign; role-specific multipliers x1.5–x2.**
2. **Target spread per segment:** best path / worst path ≈ 1.5–2.5. Over a full run, best/worst should stay ≤ 4x; compress later via promotions (count becomes quality) rather than enemy rubber-banding.
3. **Render cap vs. true count.** Simulate and display the true count, but render at most `R` agents per side (start at R = 150 for mid-range phones; profile). Above `R`, render "banner stacks": one model with a small banner that stands for 5 or 10 units, with summed HP/DPS. The HUD number stays honest.
4. **Promotion pressure:** when militia exceed ~2x the render cap, the next gate rows should offer promotions, converting count to power and bringing render load down.
5. **Endless mode:** switch from count growth to power growth (promotions, runes, boons) after wave ~10 so the counter stays below 999.

### 1.6 Segment growth budget (worked example)
Target crowd at checkpoints (median path): Seg 1 end ≈ 45, Seg 2 end ≈ 95, Seg 3 end (pre-boss) ≈ 160 *equivalent militia power*.

Segment 1 from a start of 10 militia:

| Row | Left | Right | Notes |
|---|---|---|---|
| 1 | `+10 Militia` | `+5 Archers` | Taste choice: bodies vs. ranged |
| 2 | `x2` (all) | `+15 Militia` | Crossover N* = 15; players arrive at 15–20 |
| Horde | 15 goblins (low HP) | | Expected loss ≈ 6–10 units |
| 3 | `-6` cursed (flips to `+6` if shot) | `+8 Archers` | Ranged armies can flip left |

- Best path: 10 -> +10 = 20 -> x2 = 40 -> horde (-8) = 32 -> flip cursed +6 = 38, plus chest/prisoner pickups ≈ 45-50.
- Worst sensible path: 10 -> +5 Archers = 15 -> +15 = 30 -> horde (-10) = 20 -> -6 = 14 ... then +pickups ≈ 20.
- Ratio ≈ 2.3 — inside the 1.5–2.5 target.

## 2. Combat modeling: DPS, EHP, TTK

### 2.1 Effective HP
```
EHP = HP / (1 - DR)                          (flat % damage reduction)
EHP = HP * (1 + Armor / 100)                 (if damage = raw * 100 / (100 + Armor))
TTK = EHP / DPS_incoming
```

### 2.2 Regeneration (trolls)
```
TTK = HP / (DPS - regen)     if DPS > regen, else never
```
Troll: HP 400, regen 5%/s = 20 HP/s. Army DPS on it = 60. TTK = 400 / 40 = 10 s. With fire suppressing regen: 400 / 60 = 6.7 s. Counter ratio 1.5x (soft).
**Rule:** keep `regen <= 0.5 * expected DPS` on that target so the counter stays soft; if a segment's expected DPS can fall below regen, guarantee a fire source earlier.

### 2.3 Reassembly (skeletons)
If a skeleton reassembles `R` times on average unless killed by holy/fire:
```
EHP_effective = HP * (1 + R)
```
With R = 1.5: 2.5x EHP without the counter. Avoid infinite reassembly unless holy/fire is guaranteed in that segment.

### 2.4 Army vs. horde: Lanchester's laws (estimation tool)
Lanchester's equations model attrition between two forces.
- **Square law (aimed fire; every unit can shoot any enemy — our ranged/magic):** with per-unit kill rates `α = dps_A / hp_B`, `β = dps_B / hp_A`, A wins if `α * A0^2 > β * B0^2`, and survivors are
  `A_final = sqrt(A0^2 - (β/α) * B0^2)`.
- **Linear law (one-on-one melee at a contact front — our melee clash):** strength scales with `N` rather than `N^2`, and survivors ≈ `A0 - (β/α) * B0`.

Worked example (square law): 40 archers (dps 10, hp 30) vs. 50 goblins (dps 5, hp 20).
α = 10/20 = 0.5, β = 5/30 = 0.167.
α·A0² = 0.5 × 1600 = 800; β·B0² = 0.167 × 2500 = 417 -> archers win.
Survivors = sqrt(1600 − (0.167/0.5) × 2500) = sqrt(1600 − 833) ≈ 28.

**Implication:** under the square law, doubling ranged count roughly quadruples fighting strength. That is why role multipliers for archers/mages should be x1.5–x2 and rarer than melee multipliers. Validate in the real simulation; Lanchester is for back-of-envelope only (it ignores range, AoE, formation, and focus-fire overkill).

### 2.5 Pre-contact window
Enemies approach over distance `d` at closing speed `v`, so ranged units get `t = d / v` seconds of free fire:
```
damage_before_contact = DPS_ranged * t
```
Tune `d` so a balanced army thins a horde by ~30–50% before melee contact. This makes ranged feel valuable and gives melee a winnable clash.

### 2.6 Boss HP sizing
```
HP_boss = DPS_expected_at_boss * T_target * uptime
```
Example: expected army at Bone Dragon = 60 melee (dps 4) + 40 archers (dps 6) + 10 mages (dps 12) = 240 + 240 + 120 = 600 DPS. T_target = 60 s, uptime 0.7 (flight phase, dodging) -> HP ≈ 25,200.
Check with army percentiles from simulation: P25 army should finish in ~75–85 s with real risk; P75 in ~45 s. Counter composition (holy) should cut ~25–35%.

## 3. Difficulty curves

### 3.1 Within a run
Relative threat per beat (1.0 = segment 3): Seg 1 = 0.5–0.6, Seg 2 = 0.75–0.85, Seg 3 = 1.0, Boss = 1.1–1.25 of segment-3 threat, scaled to the median army expected at that point.

### 3.2 Across levels (sawtooth)
Enemy power budget per level within a realm:
```
B(L) = B0 * g^(L - 1),   g ≈ 1.06–1.10
```
With B0 = 100, g = 1.08: L1 100, L2 108, L3 117, L4 126, L5 136, L6 147, L7 159, L8 171, L9 185, L10 200.

- **Sawtooth:** each realm starts at ~0.8x the previous realm's final budget, but introduces a new archetype; the novelty supplies the challenge while the numbers dip.
- **Breather levels** after each boss (~0.85x budget).
- **Target threat ratio** `B / P_expected` (P = median player power from sim, including expected Armory): tutorial 0.5, early 0.7, mid 0.85, boss 0.95, skill-check levels 1.0–1.05.

### 3.3 Win-rate targets (playtest/telemetry)
- First-attempt win rate: normal levels 60–80%, boss levels 40–60%, realm finale 30–50%.
- Average attempts to clear any level ≤ 3. Anything above signals a wall; check whether the cause is readability (fix UX) or numbers (fix curve).
- Gate pick rate: if one side of a pair is picked > 85%, the pair is not a decision.

### 3.4 Endless mode
Per wave: enemy HP x1.07, enemy count +4%, new archetype every 5 waves, boon every 3 waves. Expect median run end around wave 20–30. Check that late waves fail by *composition* (wrong counters) more than by raw stat checks.

## 4. Armory economy (sources and sinks)

**Currencies:** one soft currency (Gold). No premium currency (see `monetization-ethics.md`).

**Sources (faucets):** run rewards (scaled by level and distance reached), chests on road, bosses, daily seeded run reward, optional rewarded ad doubling (capped per day), codex milestones.

**Sinks:** Armory upgrades (primary), hero unlocks (earnable path), cosmetics purchasable with gold (some), realm unlocks (earnable path).

**Formulas.**
```
Gold per run   G(L) = (50 + 10 * L) * outcome      outcome: win 1.5, loss 0.4–1.0 by distance
Upgrade cost   C(n) = 100 * 1.25^n                  n = current level of that track
Upgrade effect +3–4% to one stat per level; cap 20 levels per track
```
C(n) for n = 0..10: 100, 125, 156, 195, 244, 305, 381, 477, 596, 745, 931.

**Pacing check.** At level 5, a win pays (50 + 50) × 1.5 = 150, so a level-3 upgrade (195) takes ~1.3 runs. At level 20, a win pays 375; a level-10 upgrade (931) takes ~2.5 runs. Target: **1–3 runs per upgrade** across the campaign. If it exceeds ~4, players feel grind; if below 1, upgrades lose meaning.

**Bounded meta power.** Capping tracks bounds total Armory power (e.g. +60–80% on a stat at max). Late content is tuned assuming partial Armory, so skill stays the main lever. **Daily seeded run uses a fixed, normalized loadout** so the leaderboard measures skill; endless can show both "normalized" and "open" boards.

**Health metrics:** gold on hand vs. cheapest available upgrade (if players sit on > 3 upgrades' worth, sinks are unattractive); share of gold from rewarded ads (keep < 20% so non-watchers don't fall behind meaningfully).

## 5. Spreadsheet-driven tuning workflow

1. **Single source of truth spreadsheet** (or CSV in repo) with tabs: `Units`, `Enemies`, `Gates`, `Levels`, `Boons`, `Heroes`, `Economy`. Each row has an id and tags (`role`, `flying`, `holy`, `fire`, ...).
2. **Export to CSV/JSON** and import into Godot as `Resource` (`.tres`) files via an editor script, so designers never hand-edit numbers in scenes.
3. **Headless simulation:** run the combat sim in Godot headless mode (or a Python mirror) over gate paths: random, greedy (largest number), and composition-aware. Record army distribution (P10/P50/P90) at each checkpoint and boss.
4. **Tune formulas, not cells:** change `g`, `B0`, cost ratios; regenerate levels.
5. **Validate in playtests;** log per-level wins, attempts, gate picks, boon picks, cause of death.
6. **Version the sheet** with the build; note every balance change with its reason (a changelog row).

---

## Sources
- Lanchester's laws (overview and equations): https://en.wikipedia.org/wiki/Lanchester%27s_laws
- Unity, game economy design guide: https://unity.com/resources/game-economy-design-guide
- Unity, designing a balanced in-game economy (part 3): https://unity.com/how-to/design-balanced-in-game-economy-guide-part-3
- Android Developers Blog, virtual currency sources and sinks: https://android-developers.googleblog.com/2015/10/virtual-currency-sources-and-sinks.html
- Game economy balancing (tuning rewards, costs, progression): https://dev.to/hiroshi_takamura_c851fe71/game-economy-balancing-how-to-tune-rewards-costs-and-progression-2ale
- Bugnet, difficulty curves (sawtooth): https://bugnet.io/blog/difficulty-curves-how-to-get-them-right
- Mike Stout, Trinity Part 6: Intensity Ramps: https://www.gamedeveloper.com/design/trinity-part-6-intensity-ramps
- Brotato endless-mode scaling (community wiki): https://brotato.wiki.spellsandguns.com/ArosRising%27s_Guide_to_Endless_Mode
- Godot command line (headless) tutorial: https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html
