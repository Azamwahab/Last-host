# Asset manifest and intake rules
Status: five Roblox default animation IDs referenced, provisionally retained by the creator (25 Dec 2026), with final approval and Studio permission check pending; no imported models, textures or sounds. P2-COMBAT-01 weapons and effects are built from engine primitives in code. Animate script source: `MaximumADHD/Roblox-Client-Tracker` at `b044d34`, `avatar/scripts/humanoidAnimateR15.lua`. Reference images are not game assets.

Prefer high-quality permitted existing assets to hundreds of custom Parts, with consistent geometry/style and R15 compatibility. For each candidate record source URL/creator, license or explicit permission and date, asset ID/local path (actual only), allowed use/modification, required import/ownership, category, rig/UV/scale/pivot, collision/clearance, texture/mesh complexity, script/security review, dependencies, changes, review status and performance notes. Verify rights for Roblox use; availability in Toolbox alone is not proof. Do not copy assets from source video. Inspect imported models for scripts, obfuscated loaders, unexpected remotes, unsafe dependencies and unwanted geometry; remove unnecessary scripts and test in isolation. Do not execute unknown scripts. Preserve source/permission evidence. No asset spending or imports without authorization.

| Key | Category | Source / creator / ID | Permission | Review | Rig/scale/collision | Status |
|---|---|---|---|---|---|---|
| ANIM_IDLE | Animation | Roblox, `507766388` | Roblox default avatar animation | ID read from the engine Animate script | R15 | STUDIO-PENDING |
| ANIM_WALK | Animation | Roblox, `507777826` | same | ID also in creator-docs | R15 | STUDIO-PENDING |
| ANIM_RUN | Animation | Roblox, `507767714` | same | engine Animate script | R15 | STUDIO-PENDING |
| ANIM_JUMP | Animation | Roblox, `507765000` | same | engine Animate script | R15 | STUDIO-PENDING |
| ANIM_FALL | Animation | Roblox, `507767968` | same | engine Animate script | R15 | STUDIO-PENDING |

P0 (done): native Part geometry only in `src/world/TestFixture.model.json`, no imports. `visual_references/` are design references, not game assets. P1: R15-compatible base rig and minimal placeholders. P2 candidate needs: compatible clothing/face/skin, human/Walker animation, 3 representative weapons, vehicle/facade/prop or lightweight original placeholders, localized approved sound. Cloud may not access/import restricted assets or create texture asset IDs; create an actionable manual import queue with source evidence, do not invent IDs. Maintain visual consistency and fallbacks. P3/P4: approved modular library only after prototype gate.
