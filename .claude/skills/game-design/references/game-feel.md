# Game Feel and Juice

Swink describes game feel as real-time control of virtual objects in a simulated space, with interactions emphasized by polish. Three parts, mapped to us:
- **Real-time control:** the lateral steering of the warband (the only continuous input).
- **Simulated space:** the lane, gates, crowds colliding; the crowd's physical presence (jostling, spreading, compressing).
- **Polish:** animation, VFX, sound, camera, haptics that sell weight and impact.

Jonasson and Purho's "Juice It or Lose It" (GDC Europe 2012) showed a plain block-breaker becoming delightful through layered small effects: tweens, squash/stretch, particles, screenshake, sound, and tiny personality touches. The lesson for us: our core actions (gate, clash, ability) are few, so each deserves heavy polish. Counterpoint worth remembering: juice that obscures information or feels unearned hurts (there is a GDC talk literally titled "Don't Juice It or Lose It"). **Pillar 3 (Readable chaos) outranks juice.**

---

## 1. Steering feel

- Army leader follows the target x with a critically damped spring (or exponential smoothing, ~0.08–0.12 s time constant). Followers follow the leader with slightly more lag and some per-unit noise so the crowd ripples.
- Slight lean of units into the turn; dust trail particles at the crowd's feet scale with lateral speed.
- Clamp lateral speed so the army cannot teleport across the lane; skill = anticipation, not twitch.
- Tune these by feel in the greybox **first**: if steering an army of capsules is not pleasant, no amount of art will save it.

## 2. Juice catalog by event

| Event | Visual | Audio | Haptic | Notes |
|---|---|---|---|---|
| Positive gate | Gate shatters into rune shards; number flies to the HUD count; new units burst outward from the gate | Rising chime, pitch scales with gain size | Light tick | Spawn new units *visibly* (pop-in with scale overshoot) |
| Multiplier gate | As above + brief camera pull-back, golden flash ring through the army | Bigger chord; second layer for x3 | Medium | The signature moment; should look great in a 5-second clip |
| Negative gate | Units dissolve into smoke from the back; count ticks down in red | Low thud, minor key | Double tick | Fast; do not dwell on loss |
| Cursed gate flips | Crack -> color flips red to blue with a burst | Glass break + chime | Medium | Rewards shooting |
| Promotion | Units glow, merge in pairs/triples into larger models | Forge/anvil hit | Medium | Count down, size up: make the trade feel like an upgrade |
| Rune gate | Weapons ignite/glow with the rune color; persistent trail | Element whoosh | Light | Persistent so the player remembers they have fire |
| Clash with horde | Front line compresses; hit sparks; enemy pieces fly | Layered battle bed with intensity by contact count | Continuous subtle rumble (capped) | Don't let per-hit sounds stack; use a crowd-mix bus |
| Hero ability | Wind-up pose, screen-space effect (meteor streak, time-slow tint) | Distinct per ability | Strong | Ability should be the loudest moment you control |
| Boss hit on weak point | Hit-stop 40–60 ms, flash, damage number | Heavy impact | Strong | Hit-stop on boss weak-point hits only, not every hit |
| Boss phase change | Roar, camera shake, arena change, HP bar segment shatters | Stinger | Strong | Brief pause in attacks to let the player breathe |
| Victory | Slow-mo last hit, banner raise, gold coins fly to counter | Fanfare | Celebration pattern | Skippable after 1 s |

## 3. Camera

- **Auto zoom-out with army size:** framing should always contain the whole warband plus ~3 s of lane ahead. Interpolate zoom smoothly (never per-frame snap).
- **Screenshake:** use a "trauma" model (shake amount = trauma squared, decays over time, smooth noise rather than random jitter), as popularized in Squirrel Eiserloh's GDC math-for-cameras talk. On phones keep amplitudes small; small screens amplify perceived shake. Global slider, default 70%.
- Never shake during boss telegraphs (it hides them).

## 4. Numbers that feel good

- Counts animate: tween from old to new over 0.2–0.4 s with an overshoot pop on the label.
- Big gains use bigger type briefly; keep tabular figures so digits don't jitter.
- Floating damage numbers only for boss and hero ability hits; hundreds of units emitting numbers is noise.

## 5. Audio

- Pitch-vary repeated sounds (±5–10%) to avoid machine-gun repetition.
- Gate chimes ascend through a scale as consecutive positive gates are hit in a segment (a "combo" feel at zero cost).
- Duck the battle bed under ability and boss telegraph sounds.
- Sound off is common on mobile: every audio cue must have a visual cue.

## 6. Haptics

- Godot: `Input.vibrate_handheld(duration_ms, amplitude)` (amplitude support varies by platform/version; check current docs). Keep pulses short (10–40 ms) for ticks; longer only for big moments.
- Rate-limit: no more than ~8 haptic events per second; merge bursts.
- Toggle in settings; respect OS settings.

## 7. Performance budget for juice

- Every effect has a cost line in the VFX budget: max particles on screen, max overdraw. Units are instanced (MultiMesh); per-unit effects should be shader-driven (glow, rune tint, dissolve) rather than per-unit nodes.
- Prefer `GPUParticles3D` with pooled emitters; cap concurrent emitters.
- Test juice at the worst case (max rendered units + boss + ability) on the target mid-range phone. If the floor of 30 fps breaks, cut juice before cutting readability.

## 8. Juice review checklist

- [ ] Every player-caused change has visual + audio (+ optional haptic) feedback within 100 ms.
- [ ] Feedback magnitude is proportional to the event's importance.
- [ ] No effect hides a telegraph, gate number, or enemy silhouette.
- [ ] The 5-second "ad clip" test: record a multiplier gate + clash; does it read and excite with sound off?
- [ ] Intensity sliders and reduce-motion work.
- [ ] Worst-case frame time measured on target hardware.

---

## Sources
- Steve Swink, "Game Feel: The Secret Ingredient" (Gamasutra/Game Developer): https://GamaSutra.com/design/game-feel-the-secret-ingredient
- Game feel overview (Wikipedia): https://www.wikipedia.org/wiki/Game_feel
- Jonasson & Purho, "Juice It or Lose It" (GDC Vault): https://gdcvault.com/play/1016487/
- Game Developer, video coverage of the juice talk: https://gamedeveloper.com/design/video-is-your-game-juicy-enough-
- Academic survey of game feel and juiciness literature (arXiv 2011.09201): https://arxiv.org/pdf/2011.09201
- Squirrel Eiserloh, "Math for Game Programmers: Juicing Your Cameras With Math" (GDC Vault): https://www.gdcvault.com/play/1023557/Math-for-Game-Programmers-Juicing
- Godot Input.vibrate_handheld: https://docs.godotengine.org/en/stable/classes/class_input.html
- Godot GPUParticles3D: https://docs.godotengine.org/en/stable/classes/class_gpuparticles3d.html
- Godot MultiMeshInstance3D: https://docs.godotengine.org/en/stable/classes/class_multimeshinstance3d.html
