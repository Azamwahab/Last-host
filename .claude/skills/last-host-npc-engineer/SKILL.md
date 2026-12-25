---
name: last-host-npc-engineer
description: "Implement or tune human survivor and infected AI, distraction, pathfinding, ownership handover and cleanup."
disable-model-invocation: true
---

# last-host-npc-engineer

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read master §§06–07, technical architecture and current AI contracts. P2 uses Walker and basic human AI. Humans distract and supply viable hosts; they are not a passive army.
- Use small state machines with explicit entry/exit; stagger decisions, cap active agents, cache routes only when valid, replan on obstruction/target movement, bound stuck recovery. No unbounded loops or per-frame full population scans. Keep target acquisition and attack validation server-owned.
- Large hordes are a confirmed requirement. Infected are records with separate limits for rigs, full AI and reduced AI (`TECHNICAL_ARCHITECTURE.md`, Infected population); never bypass those limits outside a stress preset.
- On ownership change, cancel old paths, movement/attack actions, timers and listeners using controller/session generation checks. Player-controlled bodies never receive stale AI movement or attack. Former host returns to AI with existing state.
- Apply centralized draft AI-human→infected 0.15 and infected→AI-human 0.20 multipliers; player-controlled humans use 1.0. Resolve role at validated damage time. Limited ammo, no passive regeneration or kill research, zombies respond to active threats; avoid collision walls. Humans may retreat and die.
- Test deterministic target/role transitions, stale callbacks, damage role changes, budget/cleanup logic. Studio pending: obstructed routes, combat retarget, distraction survival, no reliable AFK completion, player takeover, repeated encounter resets. Tune against measured results, never promise NPC immortality.
- Performance work: `OPTIMIZATION_STRATEGY.md` A. Keep records, rigs, AI and rendering separate; engine model LOD does not cover Humanoid rigs.
