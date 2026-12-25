# LAST HOST — Optimization strategy
P2-OPT-PLAN-01 · 25 December 2026 · Planning only. **Nothing here is implemented or measured by this document.**

The authoritative place for optimization approach. It takes nine techniques from the creator's nine reference videos. Those videos show other games and engines: their timings, counts and savings are **not** LAST HOST results and are not quoted here. Video frames are never used as assets.

Gameplay scope does not change: `GAME_DESIGN.md`. Measurement procedure: `TESTING_GUIDELINES.md`. Engine checks: `PENDING_STUDIO_TESTS.md`.

## Rules
1. Fix engine defects found in Studio before optimizing anything.
2. Measure first. No optimization without a measured bottleneck.
3. **Do not answer a performance problem by cutting the zombie population or visual quality.** Try tiers, presentation and engine features first; a cut needs the creator's approval.
4. Rendering choices never change authoritative state, collision, hits, sight rules, navigation or persistence.
5. Targets, not results: stable 30 FPS (33.33 ms a frame) on the Redmi Note 12 Pro 4G; 60 FPS (16.67 ms) on a suitable desktop.

## Acceptance rules for every optimization task
1. Name the measured bottleneck and attach the measurement.
2. Keep a recoverable baseline: commit and build hash.
3. Make one focused change.
4. Compare before and after on the same device, build type, scene, population preset, camera path and quality tier.
5. Verify the gameplay it touches.
6. Report the actual performance change and any visual loss.
7. Reject it if it introduces an ownership, combat, navigation or persistence defect.

## Summary
| | Technique | Status | Earliest phase |
|---|---|---|---|
| A | Large populations | Partly built; distant-crowd rendering to investigate | Verification, then P3 |
| B | Object pooling | Adopted where a measurement justifies it | Verification |
| C | Occlusion culling | Rely on the engine | P3 |
| D | PBR materials | Adopted as an art convention | P4 |
| E | LOD and profiling | Profiling adopted; model LOD to investigate | Verification onward |
| F | Materials and draw calls | Adopted as an asset convention | P4 |
| G | Shadows | Partly built | Verification, then P4 |
| H | Camera | Investigate after Studio review | Verification, P7 |
| I | Environment as gameplay | **Proposed mechanics**, not approved detail | P5 |

Engine statements below come from Roblox `creator-docs` (`main`, read 2026-12-25). None has been tried in LAST HOST.

## A. Large enemy populations
**Apply.** Treat four workloads separately: authoritative records, physical rigs, AI simulation and on-screen rendering. A record keeps identity, health, look, place and death whatever the other three do. Give full attention to infected near combat or interacting with survivors.

**Today** (`TECHNICAL_ARCHITECTURE.md`, Infected population). 56 records, 40 rigs, 24 full AI, Reduced and Dormant tiers, rig activation with hysteresis, staggered decisions, bounded path requests, shared street routes for infected *without* a rig, client-side animation for the nearest 24 (14 on Low).

**Candidates, in the order to try.**
- Disable unused Humanoid states on infected. No state is disabled today.
- Play the attack wind-up through `Motor6D.Transform`; `NpcView` changes `C0`, which Roblox advises against for procedural animation.
- Animate distant rigs less often or more simply.
- Lengthen or smooth movement updates for distant rigs, keeping the activation hysteresis.
- Extend shared routes to rigged infected heading for the same disturbance.

**Phase.** Measure and tune during verification; population sectors, shared routes and distant representation in P3; stress testing in P9.

**Roblox limits.** Standard R15 stays the physical rig. The engine's model LOD (SLIM) is for static geometry and does not apply to models containing a `Humanoid`; avatar SLIM concerns player avatars, not NPCs. Custom vertex-animation shaders from other engines cannot be reproduced. **To investigate:** whether any supported cheaper representation for distant NPCs exists (for example a simplified client-only stand-in with no Humanoid), and what `Workspace.ClientAnimatorThrottling` already does.

**Measure.** Records, rigs and full AI separately; client frame time split into animation and rendering; server heartbeat, physics and path time; presets 8–100.

**Risks.** Popping between representations; hits or sight disagreeing with what is shown; a stand-in losing health or look; infected stuck on shared routes; AI that answers late.

## B. Object pooling
**Apply.** Profile combat effects, then pool only what shows up: muzzle flashes, tracers, impacts and, once sounds exist, repeated emitters.

**Today.** `View/CombatEffects.luau` creates a Part for each flash and impact and two Attachments and a Beam for each tracer (one per pellet), then removes them with `Debris`. NPC shot events are capped at 20 a second. Attack wind-ups and highlights also create instances. Each look is built once and then cloned.

**Contract for any pool.** Fixed maximum; `acquire` returns a fully reset object or nothing; `release` is safe to call twice; every delayed callback carries the acquisition's generation and does nothing if it changed; the pool is destroyed with its session or client. Exhaustion drops the effect, it never grows the pool.

**Phase.** Verification, only if measured. Human and infected bodies are **not** pooled unless resetting every piece of ownership, health, appearance and controller state is shown to be safe.

**Roblox limits.** Roblox recommends pooling for frequently respawned NPCs; here bodies persist, so that case is rare.

**Measure.** Instances created per second in peak fire; frame-time spikes; memory over repeated runs.

**Risks.** A stale timer hiding a reused effect; leftover properties; leaked pool across restarts; effects missing under load.

## C. Occlusion culling
**Apply.** Use what the engine already does: it skips draw calls outside the view and behind other geometry. Help it with sensible model grouping, streaming and simpler distant geometry. **No per-object visibility raycasts of our own for rendering.**

**Today.** No rendering cull of our own. `SceneDetail` hides small non-colliding parts on the Low tier. The server's sight tests for spawning are gameplay rules, not rendering culling, and stay.

**Phase.** P3, with streaming.

**Roblox limits.** No script control of the engine's culling was found in the documentation read. Indoor scenes may still need manual hiding of decoration; that is a measured exception.

**Measure.** Draw calls and triangles in the render stats, facing a wall against facing down a street.

**Risks.** A hidden or streamed-out NPC losing state (it must not); targeting or highlights failing on a model the client does not have.

## D. PBR materials and normal maps
**Apply.** Get brick courses, cracks and screws from texture, not geometry. `MaterialVariant` for repeating surfaces on parts; `SurfaceAppearance` for meshes. Colour, normal, roughness and, where it is metal, metalness. Order: asphalt, concrete, brick, plaster, metal, fabric, interior surfaces. One consistent stylized look (`ART_DIRECTION.md` §4).

**Today.** Native materials and flat colours only. No texture is imported or approved.

**Phase.** P4, after asset approval (`ASSET_MANIFEST.md`).

**Roblox limits.** `SurfaceAppearance` applies to `MeshPart` only. Do not assume parallax or other custom shaders.

**Measure.** `GraphicsTexture` memory and load time before and after; a look at the result on the phone.

**Risks.** Memory crashes on low-end phones; textures this experience is not permitted to use; inconsistent texel density; normal maps that read as noise at phone size.

## E. LOD and profiling
**Apply.** Before changing anything, record CPU, GPU, physics, animation, script and render time, texture memory and instance counts. Tools: debug stats (Shift+F5, Shift+F2), MicroProfiler (also on the phone, from a computer on the same network), Developer Console, Scene Analysis. Then use engine-supported model LOD, simpler meshes and streaming for distant scenery, keeping collision, hit detection and navigation as they were.

**Today.** Two decoration tiers (`Config.visualQuality`). `StreamingEnabled` is off. No model LOD. **No measurement of any kind exists.**

**Phase.** Baselines during verification; streaming in P3; environment LOD in P4; full device profiling in P9.

**Roblox limits.** SLIM needs streaming, a place **published** to Roblox and Team Create, so it cannot be tried until publishing is authorized. Imposter meshes have no textures, physics, collision or raycasts. Studio measures server and client together, and its device emulator does not measure phone memory or speed.

**Measure.** The standard set in `TESTING_GUIDELINES.md`.

**Risks.** Streaming removes things scripts or targeting expect; LOD changes a silhouette that gameplay relies on; optimizing a number that is not the bottleneck.

## F. Materials and draw calls
**Apply.** Identical meshes with identical textures or surface appearance are drawn together by the engine. So reuse meshes and textures, build a small shared material library and texture atlases or trim sheets, merge decoration where it helps, and give nothing a unique material or texture without a reason. Do not merge a whole building into one giant mesh: it defeats culling and streaming.

**Today.** Repeated native parts from 43 kit models; 3,923 instances and 3,488 base parts in the city (static count, not a cost).

**Phase.** P4.

**Roblox limits.** Decals, textures and particles add draw calls. Material slots as used by other engines do not map directly.

**Measure.** Draw calls, triangles and frame time on fixed camera shots. Fewer objects does not by itself mean fewer draw calls.

**Risks.** Coarse collision from merged meshes; visible repetition; atlas bleeding.

## G. Shadows
**Apply.** Keep the shadows that ground characters and large objects. Drop them on accessories, small details and effects. Keep few shadow-casting lights. Keep silhouettes and interiors readable. Changes go through the quality tiers.

**Today.** 370 map parts and 2 of 63 lamps cast shadows; outfit parts, weapons and effects cast none; Low turns lamp shadows off.

**Phase.** Check during verification; selective environment shadows in P4.

**Roblox limits.** The engine already lowers shadow quality with graphics level and drops shadows at low levels. The documentation read shows no per-object shadow distance and **no shadow proxy feature**; treat an invisible stand-in caster as unsupported until shown otherwise.

**Measure.** Render time with tiers High and Low at the same spot, night lighting on.

**Risks.** Floating-looking characters; infected hard to see; light leaking indoors.

## H. Camera
**Apply.** Keep the possession camera design. Candidates: distance that adapts indoors, on stairs and roofs; slight look-ahead; a steady over-the-shoulder aim. No strong automatic rotation or shake.

**Today.** The default Roblox camera with a 1.75 shoulder offset and 6–16 zoom, a transition on transfer, recoil kick, Reduce Motion respected.

**Phase.** Only after the creator has used the current camera in Studio. Defects in verification; quality work in P7.

**Roblox limits.** Replacing the default camera means re-doing its touch controls and wall handling.

**Measure.** Comfort and aim by ordinary play on desktop and phone, not a frame counter.

**Risks.** Motion sickness; camera through walls; aim that disagrees with the server; broken transfer.

## I. Environment as gameplay — proposed, not implemented
**Apply.** Missions may use: electrical failures and emergency generators; security shutters and blocked roads; vehicle alarms that draw infected; emergency sirens that raise horde pressure; damaged or breached entrances; alternative routes; persistent changes to the environment; in the conditional defense mode, destroyed shelters whose survivors turn.

**Today.** Gunfire already draws infected. A test barricade can be dropped in the arena.

**Phase.** P5, with the original mission-based game; defense items only if M1–M7 is approved.

**Roblox limits.** Changing geometry invalidates routes: shared routes and paths must update.

**Measure.** Cost of re-routing; every variant checked for a way to finish.

**Risks.** A blocked road or dead generator that makes a mission unsolvable. Every change needs a validated alternative or a way to reverse it, and persists for the session.
