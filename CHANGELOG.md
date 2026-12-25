# Changelog
## 2026-12-25 — P2-AI-01 (`23bf14b`)
- Added survivor and Walker AI under a central, lease-checked director, with path following, separation, corpse cleanup and dormancy.
- The main build now runs a live arena encounter; the test place keeps frozen fixtures and new encounter keys.
- Host bodies no longer collide with each other. Walkers have a slight stoop.
- Fixed: melee could reach over the low barrier; hits on nested accessory models were not credited; repeated death signals were processed twice.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P2-COMBAT-01 (`0bba519`)
- Added server-authoritative combat: three weapons, per-body ammunition and reload, one health pathway, damage multipliers and lease-checked AI attack interfaces.
- Added fire/reload/swap controls, crosshair, weapon HUD, tracers, impacts, flash and recoil; placeholder weapons and infected targets.
- Camera transition now cuts instead of passing through walls; animation loading stops after three attempts and warns once.
- Targeting now ranks hosts by the aim point (the pointer on desktop). Studio replay key moved from R to P.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P1-CONTROL-01 (`7998a7b`)
- Added the client controller, state sync, eligibility queries, Q/touch targeting, camera transition, HUD and movement clips.
- Fixed: a failed rollback could leave the target's physics owned by the player. Recovery now fails closed and retries up to three times.
- Disabled default health regeneration and the engine Animate script on host rigs.
- Studio test keys now use the client's request sequence.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P1-HOST-POSSESSION-01 (`f26ce9f`)
- Added host registry, consciousness records, AI leases and server-authoritative possession with rollback.
- Players now start in a server-created R15 police officer. Automatic respawn and destruction of replaced characters are off in the place settings.
- Added two fixture markers, a separate Studio test place, full Roblox lint definitions and type analysis.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P0-FOUNDATION-01 (`2169aaf`)
- Imported v1.2 package into the private repository (`9b43c1a`); verified 13 project skills.
- Added minimal Rojo/Luau foundation, neutral test fixture, pinned tools and verification script.
- Static checks and build pass; all Studio checks pending. No gameplay, assets, publishing or external skills.

## 2026-12-25 — design package v1.1 (documentation only)
- Preserved exact original v1.0 Markdown in archive; integrated cloud workflow, task gates and visual/R15 decisions into current master without removing full game/economy/expansion scope.
- Added detailed art, map, character, UI/audio specs and reference sheets. Proposed values/visuals are not final assets or runtime evidence.
- Added CLAUDE.md, combined package roadmap, pre-production project index and document seeds, deferred Studio checklist and revised first prompt.
- No repo created, source/place written, assets imported, build executed, engine/device tested, publishing or purchases. Actual repository and tool access unknown. Next: P0-FOUNDATION-01 only.

## v1.2 — Skill pack (25 Dec 2026)
Added 13 project-level custom Claude skills, selective routing, installation-only prompt and optional external review guide. No gameplay changes, new permissions, implementation or tests. Preserved v1.1 art references and v1.0 archive.
