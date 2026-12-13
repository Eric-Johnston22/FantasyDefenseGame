# Mobile UX: One Finger, Portrait, Small Screens

Target player: one hand, possibly on a commute, sound possibly off, 3–5 minute sessions, mid-range phone.

---

## 1. One-finger controls

**Steering model.** Recommended default: **relative drag** — the warband moves by the finger's horizontal delta (times a sensitivity), wherever the finger touches. Benefits: finger can sit anywhere in the lower screen, no need to cover the army. Offer a sensitivity slider and an optional "absolute" mode (army follows finger x) for players who prefer it.

**Rules.**
- Steering never requires precision tighter than ~1/6 of lane width at greybox speed. Gates are wide; the fun is choosing, not threading needles.
- Release finger = army holds its lane position (no drift).
- Ability buttons are taps (not gestures). No swipes, no multi-touch requirements, no long-press during combat.
- Input-to-motion latency: target < 50 ms visual response; ease the army's lateral motion (lerp/spring) so it feels weighty but never laggy (see `game-feel.md`).
- **Boon picks pause** the game. Never require a decision while steering.

## 2. Portrait layout and thumb zones

Hoober's field observations (2013) found people switch among three grips (one hand, cradled, two hands) and that thumbs perform most touches. Bottom-center and lower-middle are the most comfortable reach for one-handed use; top corners are hardest. Treat the classic green/yellow/red "thumb zone" heat map as a rough guide, not law; grips vary by device size.

**Layout (portrait, top to bottom).**

| Zone | Content | Why |
|---|---|---|
| Top ~10% (safe area) | Pause, level progress bar, segment preview banner (upcoming enemy icons) | Glanceable info, rarely touched |
| Upper 50% | The lane ahead: gates, enemies, boss telegraphs | Long forward view; the finger never covers it |
| Middle ~20% | The warband, count above leader, role counts (melee/ranged/magic) | Where the eye rests |
| Bottom ~20% | Steering area (whole width) + 2 hero ability buttons in lower corners | Thumb reach; no occlusion of threats |

- Hero ability buttons: **>= 64 pt** in combat (above Apple's 44 pt / Material's 48 dp minimum, because the player is under time pressure), with cooldown sweeps and a ready pulse. Place in lower-left and lower-right; a left-handed mode mirrors them.
- Respect device safe areas (notches, home indicator, rounded corners). In Godot, query `DisplayServer.get_display_safe_area()` and anchor HUD to it.
- Steering touches that start on an ability button do not steer; touches elsewhere never trigger abilities.

## 3. Readability on small screens

- **Most important info in the upper two-thirds**, never under the thumb.
- **Gate text:** one short token (`x2`, `+12`, icon + arrow for promotions). Minimum rendered height ~7% of screen width for gate numbers; test on a 6-inch phone at arm's length.
- **Never rely on color alone.** Pair color with shape/icon: positive gates = blue with rounded arch and up-chevron; negative = red with jagged arch and down-chevron. Follow the Game Accessibility Guidelines and Xbox Accessibility Guidelines on color.
- **Contrast budget:** the lane and environment are desaturated/mid-value; units, gates, and telegraphs own the saturated colors (see `fantasy-theming-readability.md`).
- **VFX restraint:** with hundreds of units, particles must not obscure telegraphs. Telegraph layer renders above unit VFX.
- **Numbers:** HUD counts use tabular figures and update with a short pop, not a constant ticker.
- **Sound-off play:** every audio cue has a visual equivalent; haptics as a third channel.

## 4. Session design

- A run is 3–5 minutes; a level select-to-result loop must also include fast restarts (tap "Retry" -> playing in < 3 s).
- **Interruption-safe:** auto-pause on focus loss (`NOTIFICATION_APPLICATION_FOCUS_OUT` / `NOTIFICATION_APPLICATION_PAUSED` in Godot); on resume show a 3-2-1 countdown.
- **Mid-run save** for checkpoints so a phone call does not cost a run (campaign only; daily seeded run keeps the attempt but allows resume).
- Natural stopping points after each run (respecting the player's time is part of Pillar 4). No "come back in 4 hours" prompts.

## 5. Onboarding / FTUE

Platform guidance (Apple, Unity, Meta, Roblox) converges: get to the core mechanic immediately, teach one thing at a time by doing, let players show competence before adding more, defer non-essentials, measure every step.

**FTUE script (first 10 minutes).**
1. **0:00** No menus. App opens into a lane with 5 militia. A hand icon shows "drag". First gate pair `+5` vs `+20` (no-brainer: learns that gates exist).
2. **0:20** First real pair `+10` vs `x2` with crowd 10 (tie; either is fine — no punishment while learning).
3. **0:40** Small goblin group; units auto-attack. Learn the clash.
4. **1:00** Cursed gate in the only lane with a hint "shoot it" (archers flip it). Learn shootable objects.
5. **1:30** Short boss (single phase), hero ability button pulses at the moment it matters. Learn abilities.
6. **2:30** Victory, gold, first Armory upgrade is free and preselected. Learn meta.
7. **Level 2:** first boon checkpoint. **Level 3:** first composition gate (`x2 Archers`) before harpies, with preview banner.
8. Monetization surfaces (shop, supporter pack) do not appear in the first session.

**Metrics:** step-by-step funnel completion; time-to-first-gate (< 10 s from launch); level 1 completion > 95%; D1 retention tracked against FTUE completion.

## 6. Accessibility checklist

- [ ] Colorblind-safe gate and enemy coding (shape + color); test with a simulator (e.g. Color Oracle).
- [ ] Left-handed HUD mirror.
- [ ] Steering sensitivity; absolute/relative toggle.
- [ ] Hero ability auto-cast option.
- [ ] Screenshake and flash intensity sliders (and a reduce-motion toggle).
- [ ] Haptics toggle.
- [ ] Text scale option for menus/codex.
- [ ] Subtitles for any voice lines.

## 7. Performance is UX

60 fps target, 30 fps floor (game brief). Frame drops during the biggest moments (x3 gate, boss death) undermine the very sensation we sell. Every juice/VFX addition declares a cost; the render cap and banner stacks (see `balance-and-math.md`) exist for this.

---

## Sources
- Steven Hoober, "How Do Users Really Hold Mobile Devices?" (UXmatters, 2013): https://uxmatters.com/mt/archives/2013/02/how-do-users-really-hold-mobile-devices.php
- Smashing Magazine, "The Thumb Zone: Designing for Mobile Users": https://smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users
- Smashing Magazine, "How To Design Mobile Apps For One-Hand Usage": https://smashingmagazine.com/2020/02/design-mobile-apps-one-hand-usage/
- Apple design tips (44 pt minimum control size): https://developer.apple.com/design/tips
- Touch target sizing comparison (Apple, Material, WCAG): https://govtnz.github.io/web-a11y-guidance/ka/accessible-ux-best-practices/mobile-apps/mobile-app-a11y-by-feature-type/touch-and-pointer-target-sizing.html
- Game Accessibility Guidelines, no essential information by colour alone: https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/
- Xbox Accessibility Guideline 103: https://devdocs.xbox.com/gaming/accessibility/xbox-accessibility-guidelines/103
- Apple, Onboarding for Games: https://developer.apple.com/app-store/onboarding-for-games/
- Unity, 10 first-time user experience tips: https://unity.com/how-to/10-first-time-user-experience-tips-games
- Meta, Growth Insights: onboarding: https://developers.meta.com/horizon/blog/growth-insights-series-best-practices-user-onboarding-recall-progression/
- Roblox onboarding docs: https://create.roblox.com/docs/production/game-design/onboarding
- Godot DisplayServer (safe area): https://docs.godotengine.org/en/stable/classes/class_displayserver.html
