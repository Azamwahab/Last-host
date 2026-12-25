---
name: last-host-combat-designer
description: "Implement or review three prototype weapons, server-authoritative firing, reload, damage and combat tuning."
disable-model-invocation: true
---

# last-host-combat-designer

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read master §§06–07 and `UI_AUDIO_DIRECTION.md`. Select only authorized representative weapons; data-driven config, draft values clearly marked. Do not introduce full arsenal, crafting or live rewards.
- Server validates sender/session, controlled body and weapon, alive state, ammunition, cadence, reload state, finite input, plausible shot origin/direction and server hit resolution. Rate limit; never accept client damage, ammo counts or hit awards. Keep ammunition and equipment with the body after transfer.
- Explicit firing/reload transitions, cancel or settle stale actions when ownership/session changes. Apply centralized role-based damage and armor once; no duplicate kill contribution, no passive NPC reward. Reconcile client feedback on rejection.
- Client owns responsive presentation: reticle, recoil, muzzle effect, reload cues, sound and hit confirmation; server confirms actual outcomes. Keep effects bounded and gameplay visibility unchanged by quality tier. No expensive persistent effects or gratuitous gore.
- Test invalid shots, cadence, ammo depletion, reload interruption, body handoff, damage multipliers and duplicate events where pure tests fit. Studio pending: hit registration, aim feel, animation/audio alignment, mobile fire/aim, latency and five-minute combat experience.
