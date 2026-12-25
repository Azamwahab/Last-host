# Asset manifest and intake rules
Status: five Roblox default animation IDs referenced, provisionally retained by the creator (25 Dec 2026), with final approval and Studio permission check pending; no imported models, textures or sounds. P2-COMBAT-01 weapons and effects are built from engine primitives in code. P2-AI-01 adds no assets: NPCs reuse the five movement clips (played slower for Walkers); the stoop, arm raise and attack outline are code. No approved attack, hit, death or reload clips or sounds yet. Animate script source: `MaximumADHD/Roblox-Client-Tracker` at `b044d34`, `avatar/scripts/humanoidAnimateR15.lua`. Reference images are not game assets.

Prefer high-quality permitted existing assets to hundreds of custom Parts, with consistent geometry/style and R15 compatibility. For each candidate record source URL/creator, license or explicit permission and date, asset ID/local path (actual only), allowed use/modification, required import/ownership, category, rig/UV/scale/pivot, collision/clearance, texture/mesh complexity, script/security review, dependencies, changes, review status and performance notes. Verify rights for Roblox use; availability in Toolbox alone is not proof. Do not copy assets from source video. Inspect imported models for scripts, obfuscated loaders, unexpected remotes, unsafe dependencies and unwanted geometry; remove unnecessary scripts and test in isolation. Do not execute unknown scripts. Preserve source/permission evidence. No asset spending or imports without authorization.

| Key | Category | Source / creator / ID | Permission | Review | Rig/scale/collision | Status |
|---|---|---|---|---|---|---|
| ANIM_IDLE | Animation | Roblox, `507766388` | Roblox default avatar animation | ID read from the engine Animate script | R15 | STUDIO-PENDING |
| ANIM_WALK | Animation | Roblox, `507777826` | same | ID also in creator-docs | R15 | STUDIO-PENDING |
| ANIM_RUN | Animation | Roblox, `507767714` | same | engine Animate script | R15 | STUDIO-PENDING |
| ANIM_JUMP | Animation | Roblox, `507765000` | same | engine Animate script | R15 | STUDIO-PENDING |
| ANIM_FALL | Animation | Roblox, `507767968` | same | engine Animate script | R15 | STUDIO-PENDING |

## P2-VISUAL-01 (25 December 2026)
No external asset was imported and no asset ID was added. Creator Store pages and asset files (`create.roblox.com`, `apis.roblox.com`, `assetdelivery.roblox.com`) and the free model sites `poly.pizza` and `kenney.nl` were blocked by this cloud environment's network settings, so no candidate could be reviewed.

| Item | Source | Class |
|---|---|---|
| Buildings, streets, stairs, doors, windows, signs with fictional names | Original native parts, `tools/world` | Reusable candidate, pending Studio review |
| 43 kit models: 5 vehicles, 3 lights, 13 street, 7 barriers, 4 props, 7 interior, 4 rooftop (`UrbanKit.model.json`) | Original native parts, `tools/world/Kit.luau` | Reusable candidate; vehicles are the first to replace with meshes |
| Pistol, assault rifle, shotgun | Original native parts, `WeaponModels.luau` | Placeholder |
| 17 outfits, infected faces | Original native parts, `Appearance.luau` | Placeholder |
| Five movement clips | Roblox defaults, table above | Provisional; permission and playback pending |

None of these contain scripts. **Missing, needs approved assets:**
- **Audio:** gunfire for three weapons, reloading, zombie groans, zombie attacks, footsteps, urban ambience, possession, emergency transfer.
- **Animation:** infected walk and attack, weapon hold, reload, hit, death.
- **Looks:** shirts, trousers, faces and hair for humans and infected; weapon meshes; wall, road and dirt textures; decals.

### Measured static complexity
From `lune run tests/environment.spec --report` and the source; not a performance result.

| Measure | Value |
|---|---|
| Map instances / base parts | 3,806 / 3,387 |
| Colliding parts / invisible parts | 450 / 192 |
| Parts that cast shadows | 370 |
| Partly transparent parts | 45 |
| Models / kit models placed | 245 / 194 |
| Lamps / casting shadows | 55 / 2 |
| Sign surfaces | 46 |
| Parts hidden on the Low tier | 499 |
| Outfit parts per rig, on top of the R15 body | infected 7–10, civilian 5–7, soldier 9–10, officer 14–17 |
| Weapon parts | pistol 8, shotgun 10, rifle 12 |
| Highest configured load in the city | 40 infected rigs, 24 with full AI, 10 humans, 10 corpses, 3 path requests at once |

P0 (done): native Part geometry only in `src/world/TestFixture.model.json`, no imports. `visual_references/` are design references, not game assets. P1: R15-compatible base rig and minimal placeholders. P2 candidate needs: compatible clothing/face/skin, human/Walker animation, 3 representative weapons, vehicle/facade/prop or lightweight original placeholders, localized approved sound. Cloud may not access/import restricted assets or create texture asset IDs; create an actionable manual import queue with source evidence, do not invent IDs. Maintain visual consistency and fallbacks. P3/P4: approved modular library only after prototype gate.
