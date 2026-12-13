# Combat, Army, Enemies, Bosses, Heroes, Boons

Design guidance for the action layer. Numbers here are starting points for the greybox; tune with `balance-and-math.md`.

---

## 1. Army roles (formation: melee front, ranged mid, magic back)

| Role | Job | Strength | Weakness | Example units (promotion chain) |
|---|---|---|---|---|
| **Melee (front)** | Absorb and block; cheap mass | High HP, cheap, best gate scaling | Short range; dies to AoE; cannot hit flyers | Militia -> Footmen -> Knights -> Paladins |
| **Ranged (mid)** | Single-target sustained DPS; anti-air | Hits flyers; focus fire | Fragile; blocked by shield walls (frontal projectiles) | Archers -> Longbows -> Rangers |
| **Magic (back)** | AoE, support, utility | Splash vs. swarms; arcs over shields; buffs | Low count, slow, expensive gates | Acolytes -> Mages -> Archmages; Priests (holy, heal) |
| **Hero (lead)** | 1–2 cooldown abilities; leadership aura | Big impact moments | Cannot win alone; finite cooldowns | Battlemage, Paladin, Ranger-Lord, ... |

**Role rules.**
- Each role must be *necessary somewhere* and *sufficient nowhere*. If a mono-role army beats a realm, the realm lacks a check.
- Formation is automatic (sorted by role); players change it only through gates. Don't add manual formation control: it breaks one-finger play.
- Counts by role are always visible (three small icons + numbers in the HUD, see `mobile-ux.md`).

## 2. Counter system (soft rock-paper-scissors)

Use **soft counters** (a 1.5–3x efficiency swing), not hard immunity, unless the run guarantees access to the counter before the check. Players do not fully control composition (gates are offered, not bought), so a hard counter without guaranteed access feels like a coin flip.

| Enemy | Counters it | Countered by it | Mechanic | Counter math target |
|---|---|---|---|---|
| Goblin swarm | Magic AoE, hero AoE | Pure melee walls (overwhelm by count) | Many 1-HP-ish units | AoE clears 3x faster than single-target |
| Skeletons | Holy, Fire | Ranged (arrows reassemble them) | Reassemble after 2s unless killed by holy/fire | Without counter: ~2.5x effective HP; not infinite |
| Orc brutes | Massed ranged, Knights | Militia (outclassed 1v1) | High HP, high damage, slow | TTK vs. militia blob 2x longer than vs. archers |
| Harpies | Ranged only (and magic targeting air) | Melee (cannot hit) | Flying; dive at back line | Hard counter -> must guarantee ranged gate earlier in segment |
| Trolls | Fire | Everything else (regen) | Regen 5%/s HP unless burning | Fire suppresses regen for 4s |
| Dark cultists | Ranged/magic burst (kill before channel) | Slow armies | Channel 3s, convert N units to enemy | Telegraphed channel circle; interruptible by damage threshold |
| Shield walls | Magic (arcing), melee push | Ranged frontal projectiles | Blocks frontal projectiles; destroyable | Melee break wall in ~3s; arrows deal 10% |

**Counter design rules.**
1. **Preview the check before the choice.** The segment banner shows upcoming enemy icons; gate pairs before a check offer the counter on at least one side.
2. **Hard counters require guaranteed access.** If harpies are immune to melee, the segment before them must contain a ranged gate on both lanes or a shootable runestone that grants archers.
3. **Two answers per problem.** Skeletons: holy *or* fire. Shield walls: magic *or* melee push. This preserves Autonomy and enables different builds.
4. **Failure teaches.** Defeat screen names the check that beat you and the counters.
5. **Counters must be readable in combat:** fire units have orange tint and ember particles; holy units glow gold; when skeletons fail to reassemble, show a distinct dust-burst so players learn cause and effect.

## 3. Enemy design that forces decisions

Each enemy archetype should change **what the player wants from the next gate** or **where the player steers**. If an enemy only changes a number, it is a stat block, not a design.

**Enemy design checklist.**
- [ ] What decision does this enemy force? (gate preference, lane position, ability timing, shooting priority)
- [ ] Silhouette distinct at 40 px tall on a phone? (see `fantasy-theming-readability.md`)
- [ ] Telegraph: does it announce its dangerous action (wind-up >= 0.6 s, area marker)?
- [ ] Counter(s) listed; soft or hard? If hard, is access guaranteed?
- [ ] Death/defeat feedback distinct (especially for counter-dependent enemies)?
- [ ] Combines with at least 2 other archetypes into an interesting pair? (e.g. shield wall + cultists behind it: must break the wall fast or lose units to conversion)
- [ ] Budget: costs how many "threat points" (see balance) and its render cost per unit.

**Lane geometry as a decision source.** Enemies can occupy one side of the lane (steer away = skip fight, lose gate access) or block a chest (fight for loot). Use lane position to create risk/reward choices with no new rules.

**Enemy pairing ideas (combine phase).**
- Goblin swarm screening harpies: AoE clears the screen but anti-air needed behind.
- Troll with skeleton escort in marsh: fire solves both; holy solves only one.
- Orc brutes pushing shield wall: melee needed to break wall but brutes kill melee.
- Cultists behind orcs: burst through or lose units.

## 4. Boss design

**Principles.**
- **Telegraph -> response -> punish/reward.** Every dangerous attack has a readable wind-up (shape on the lane, animation pose, sound) and a response available to a one-finger player: steer, use hero ability, or simply have the right composition.
- **Phases (2–3 per boss).** Each phase adds or twists one pattern learned in the previous phase. Early bosses: 2 phases; realm finales: 3.
- **Weak points** open *as a consequence of boss attacks* (after a slam, the head is low), so learning the pattern and exploiting the weak point are one skill.
- **Composition matters but is not binary.** The boss rewards the realm's counter (e.g. fire vs. Hydra) by 1.5–2x speed; without it the fight is longer and riskier, not impossible.
- **Duration target:** 45–75 s. Longer feels like a slog with auto-attack.
- **Readable HP:** segmented boss HP bar; phase thresholds marked.
- **Steering still matters:** the boss arena keeps lateral movement relevant (dodging sweeps, picking up mid-fight gates).

**Boss briefs (from game brief).**

| Boss | Core pattern | Phases | Telegraph | Weak point / counter | Player decision |
|---|---|---|---|---|---|
| Bone Dragon | Breath sweep across lane | P1 sweep L->R; P2 alternating sweeps + skeleton drops; P3 takes off (only ranged hit) then dive | Red cone grows on lane 1.0 s before | Head exposed after breath; holy deals bonus | Steer through the safe gap; save hero ability for flight phase |
| Hydra | Per-head HP, heads regrow unless burned | P1 3 heads; P2 cut head regrows as 2 unless burned within 4 s; P3 body exposed when all heads down | Head rears back before bite | Fire stops regrowth | Focus one head at a time? Spread? Fire timing |
| Siege Giant | Boulders leave craters (lane hazards) | P1 single boulders; P2 boulder volleys; P3 stomps shrink lane | Shadow circle grows where boulder lands | Knee weak point after stomp | Steering through crater maze; preserving melee |
| Lich King | Raises your dead as enemies | P1 summons; P2 raises fallen units (losses become enemies); P3 phylactery shield must be broken | Green soul-wisps rise from your corpses | Holy cancels raising; phylactery = shootable object | Protecting count matters more than DPS; shoot phylactery |
| Kraken | Bridge fight; tentacles slam lanes | P1 tentacles slam alternate lanes; P2 bridge sections break (lane shrinks); P3 head surfaces | Water bulge + shadow | Tentacles weak after slam; head on surface | Steering for survival; burst during surface windows |

**Boss spec template:** `design-doc-templates.md`.

## 5. Hero ability design

**Rules.**
- 1–2 abilities, big tap buttons in thumb zone. One is a **panic/defensive** tool, one is an **offensive** spike (Paladin: Shield Wall / Holy Nova; Battlemage: Time Slow / Meteor).
- **Cooldowns of 15–30 s** so a run (3–5 min) has 8–15 uses: frequent enough to learn, scarce enough to time.
- **Impact must be visible at a glance:** Meteor deletes a screen region; Time Slow tints and slows everything; Shield Wall puts a visible barrier in front.
- **Situational value** (Meier): each ability should be clearly better in some segments than others. Meteor shines against goblin swarms and shield walls; Time Slow against cultist channels and boss sweeps.
- **Optional auto-cast setting** for accessibility (fires on cooldown when enemies present); manual play should be modestly better (10–25%), not mandatory.
- **No ability that steers for the player** or removes the core decision.
- Hero passives (leadership aura) are where gate synergies can live: "Paladin: promotions also grant +1 HP to all melee."

## 6. Roguelite boon design (checkpoint: 1 of 3)

**Structure.** Two checkpoints per run (after segments 1 and 2) + optional boon from bosses in endless. The run pauses. Offer 3 boons; one free reroll per run (Armory can add more).

**Boon categories.**
- **Stat** (+X% archer damage). Simple; fill-in commons.
- **Rule-changers** (arrows pierce one enemy; knights explode into 2 militia on death). Memorable; make runs different.
- **Gate modifiers** (multiplier gates also give +3; cursed gates heal when flipped). Tie boons to our signature mechanic.
- **Rune synergies** (fire units ignite the ground; holy + fire = "Sunfire" that bypasses shields).
- **Hero modifiers** (Meteor leaves a burning crater; Shield Wall reflects projectiles).

**Rarity.** Common (60%), Rare (30%), Epic (10%), Legendary (offered only when synergy prerequisites are met, like Hades-style two-source duo boons). Rarity = power tier; power within a tier comes from boon stacks.

**Offer algorithm (starting point).**
1. Slot A: weighted toward the army's dominant role (supports commitment).
2. Slot B: weighted toward a counter for the next segment's previewed check (supports competence).
3. Slot C: random from the full pool, rarity-rolled (supports discovery).
4. Never offer duplicates or boons whose prerequisites are unmet; flag synergy boons with an icon.
5. Daily seeded run: offers derive from the seed + checkpoint index so all players see the same offers.

**Boon quality rules.**
- Every boon description fits in **12 words** with an icon; numbers shown as "+25%" not formulas.
- No "trap" boons (strictly worse in all contexts).
- Each boon should be the best pick in *some* run state; log pick and win rates per boon in playtests; investigate any boon with pick rate under 10% or win-rate delta above 15 points.
- Avoid boons that only increase count (count is the gates' job); boons change *how* the army plays.

Boon spec template: `design-doc-templates.md`.

---

## Sources
- Game Developer, "Enemy Attacks and Telegraphing": https://gamedeveloper.com/design/enemy-attacks-and-telegraphing
- Game Developer, "Opinion: Boss design - tips from a combat designer": https://gamedeveloper.com/design/opinion-boss-design---tips-from-a-combat-designer
- Game Developer, "Boss Battle Design and Structure": https://www.gamedeveloper.com/design/boss-battle-design-and-structure
- "Boss phases: readable, learnable, beatable": https://molbv.github.io/blog/2025-07-08-boss-phases.html
- Game Design Skills, boss design: https://gamedesignskills.com/game-design/game-boss-design/
- Vampire Survivors banish mechanic (managing random offers): https://gmdq.substack.com/p/vampire-survivors-banish-mechanic
- Hades boon rarity guide: https://www.dbltap.com/posts/hades-boon-rarity-guide-to-standard-and-special-boons-01ek30qqebzt
- Hades duo boons explanation: https://primagames.com/tips/hades-what-are-duo-boons-how-get-duo-boons
- Sid Meier, "Interesting Decisions" (GDC 2012) coverage: https://gamedeveloper.com/design/gdc-2012-sid-meier-on-how-to-see-games-as-sets-of-interesting-decisions
- Brotato community guide (known checks such as sustain): https://choostgames.com/blog/brotato-build-guide/
