---
name: last-host-ui-designer
description: "Design or implement tactical HUD, desktop and mobile input, target selection and responsive layouts."
disable-model-invocation: true
---

# last-host-ui-designer

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read `UI_AUDIO_DIRECTION.md`, `ART_DIRECTION.md` UI requirements and `06_hud_layout.png`. Keep HUD focused on current host, health/ammo/infection and possession availability; show future sync/energy only when implemented.
- Use a concise component hierarchy, shared tokens, scalable sizing with constraints, safe areas and adaptive layout. Test design at small landscape aspect ratios and desktop; do not merely scale a desktop canvas. Reserve thumb zones for Roblox movement/camera and primary fire/possess controls; avoid overlapping core input or covering the reticle.
- Possession targeting must be usable with touch cycling/selection rather than precision taps alone. Clear candidate availability, reason for rejection, cooldown and selection cancel. Convey status by icon/text/shape as well as color; reserve cyan for possession. Handle device/input switching and lifecycle cleanup.
- Bind UI to confirmed state; never award items or decide eligibility client-side. Restore controls on transition failure and reset. Avoid per-frame rebuilding or duplicate bindings.
- Verify source layout hierarchy and state transitions; Studio pending: actual safe area, controller binding, touch camera drag, multi-touch fire/aim, UI overlap, readability at low graphics. No invented screenshots.
