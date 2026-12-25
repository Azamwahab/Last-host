---
name: last-host-possession-engineer
description: "Design or implement host identity, exclusive control, possession transactions, emergency transfer or camera ownership contracts."
disable-model-invocation: true
---

# last-host-possession-engineer

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read `TECHNICAL_ARCHITECTURE.md`, `GAME_DESIGN.md`, master §05 and current task contract. Preserve stable BodyId and per-session consciousness separately. Source body retains HP/maxHP, ammo, equipment, infection, appearance and physical state. No clone or refill.
- Server derives identity from request sender and validates session, current controller, target existence/alive/unoccupied/class, distance/LOS and cooldown. Reject malformed input, stale IDs and spam. Never accept client-provided eligibility. Revalidate at commit; no yielding between exclusivity check and logical ownership mutation. Track transfer ID and controller generation; stale AI or response cannot mutate a new ownership state.
- Define failure recovery before integrating Roblox character/camera operations: preserve original valid host on rejection; if engine transition partially fails, reconcile exclusive control and report failure. Exactly one active body/controller, previous AI resumes once, target AI stops. Client uses confirmed ownership, cancels stale transitions, restores input/camera on failure, handles streaming availability without inventing success.
- Emergency window is bounded, distinct from normal cooldown, with explicit expiry/failure; implement only in assigned P2 task. Draft 100 studs/6s/3s not final balance.
- Targeted pure tests: same-target contention, invalid/stale request, rollback, state preservation, callback invalidation, reset cleanup. Runtime pending: repeated transfers, Character/camera/input/network ownership, ordinary desktop and touch, failure paths. Do not proceed past known critical ownership defects.
