---
name: last-host-game-feel
description: "Refine possession feedback, animation, camera, shooting, audio and restrained VFX in the authorized prototype."
disable-model-invocation: true
---

# last-host-game-feel

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read `UI_AUDIO_DIRECTION.md` and `ART_DIRECTION.md` §§7–11. Improve a concrete player interaction rather than adding effects indiscriminately.
- Define event→anticipation→action→confirmation→recovery. For possession: clear eligible highlight, short readable transfer, smooth camera follow, immediate confirmed host/HUD update and rejection recovery. Never use VFX to hide a broken ownership transition.
- For combat: responsive input, weapon-specific recoil, reload timing, audible shot, readable hit confirmation and telegraphed infected attacks. Keep camera shake small/optional; no aggressive flashes or forced blur. Use R15-compatible animation assets and record permissions; load/reuse tracks appropriately and prevent stale tracks after transfer.
- Use bounded, short client effects and pooled/reused presentation where appropriate. Directional audio should reveal threats/hosts without clutter; limit simultaneous voices. Quality tier changes aesthetics, not combat information.
- Add only enough feedback for current phase; full polish P7. Validate event bindings, cancellation, resource cleanup and missing asset fallbacks in cloud. Studio pending: animation timing, perceived responsiveness, camera comfort, sound balance, mobile readability. Creator approves feel after ordinary play.
- Camera and effect pooling: `OPTIMIZATION_STRATEGY.md` B and H. Camera changes follow Studio review of the current camera.
