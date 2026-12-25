# LAST HOST — Camera, interface, VFX and audio direction
v1.1 · Proposed visual and interaction spec; gameplay rules in master handoff.

## Camera and feel
Third-person over-the-shoulder tactical view, not the reference video’s first-person view. Proposed starting camera field of view 65–75 degrees; tune in engine, default movement/camera in P0. Standard R15 head/torso-relative aim, camera collision and clear weapon silhouette; keep enough view of nearby NPCs to make possession a tactical choice. Avoid tight zoom inside shop, camera clipping, delayed input, excessive shake or forced camera cuts. Transfer uses acknowledged server result, reacquires correct subject, restores controls on failure; do not set character ownership client-side. Test real mouse, touch, camera occlusion and interrupted transfers in Studio. Reduce motion option, avoid motion blur, flashes and full-screen chromatic distortion. No global time dilation requirement.

## Interface identity
Fictional research/military instrument panel: graphite translucent backgrounds, pale neutral labels, sparse cyan selection, amber objective, red critical. Compact rectangular panels with soft corners (not sci-fi chrome or dense glow), simple sans-serif, clear numerals, consistent spacing (4/8/12/16 logical units as design tokens). Use accessible contrast and shape/text cues for status. No text-only icon ambiguity. Keep world visible. `visual_references/06_hud_layout.png` is a schematic desktop/mobile hierarchy, not final screenshot.

| HUD region | Information | Timing |
|---|---|---|
| Upper left | Mission title and next objective, directional cue | Persistent compact |
| Upper center | Optional objective direction marker / compass | When useful |
| Lower left | Current host role, HP, infection | Persistent |
| Lower right | Weapon, ammo, reload, ability | Persistent; touch layout adjusts |
| Center | Small reticle, hit feedback, selected target label | Contextual |
| Possession control | Key/button, eligibility, cooldown, selected host health/ammo | Always accessible; details in targeting |
| Synchronization/energy | Mutant gate, control timer | P5 only; no empty prototype panels |
| Emergency | Clear bounded countdown, available target, cancel/fail feedback | Priority overlay, keep movement/target readable |

P1 first UI: host role, targeting mode, target validity/cooldown feedback, camera transfer. P2 adds HP, ammo, reload, combat feedback and emergency countdown. Infection value can be a fixture/state display until P5 behavior. No shop, permanent research UI, full lab or progression in prototype. P6 laboratory: deployment terminal, host chambers, armory, research/mutation, collection, compact practice and quick deployment. Proposed visual motif: graphite/cream scientific panels, subtle cyan glass, physically readable stations and menu shortcuts. Show multi-sample progress, unlock prerequisites, sync gate, current/locked states, guaranteed purchase terms only at proper phase.

## Desktop/mobile layout
Use responsive layout/safe insets and input-mode detection, not fixed desktop pixels. Desktop can use corner panels and small key labels (Q possess, R reload, Shift sprint, E interact; exact bindings master draft). Mobile landscape: joystick lower left, camera drag free center/right region, fire/aim at right thumb, prominent possession button reachable without crossing fire area, contextual interact/reload/ability arranged to avoid overlapping camera drag; compact health/host away from joystick. Proposed button target ~48–64 logical pixels after scaling; test actual safe areas, thumb reach and device simulator rather than assume fixed pixel values. No critical controls beneath notches/system UI. Support orientation/resize/input change without duplicate bindings. Avoid creating both Roblox default and custom touch controls for same action; verify current input APIs at implementation. Use input prompts appropriate to active device. Test at compact landscape 640×360, 720×400, wide desktop 1920×1080 as representative simulations; actual Redmi test required, simulation not physical proof. Do not claim responsiveness before runtime.

## Feedback and VFX
| Event | Proposed cue | Budget / constraint |
|---|---|---|
| Eligible human | Thin cyan outline/indicator + role label | Only while targeting; LOS rule respected |
| Selected host | Stronger cyan outline, tiny health/ammo panel | One primary selection; no wall-through valid indication |
| Transfer | Brief cyan link/pulse, camera settle, soft electronic cue | Bounded pooled effect; reduce motion option |
| Transfer blocked | Amber/red icon + short reason | No misleading success; camera/input recovered |
| Emergency | Clear countdown, cyan valid target, danger icon | No full-screen flashing |
| Fire/hit | Short muzzle flash, restrained impact, reticle response | Client presentation; server decides hit/ammo |
| Enemy telegraph | Distinct posture/audio, optional subtle marker | No unavoidable clutter |
| Infection | Status bar/icon, subtle color/pose when approved | No severe blur or graphic effect |
| Mutation expiry | Timer + audible cue, available human targets | Later P5; no sudden unsupported control loss |

Prefer brief emitter bursts, reuse/pool effects where sensible, avoid large transparent particles/continuous emitters on crowds. No visual tier changes game semantics or hides attack telegraphs. Animation quality and timing need actual Studio inspection.

## Audio direction
Atmospheric, not loud horror wallpaper. Low urban hum, intermittent electrical buzz, distant wind, quiet shop room tone, occasional environmental siren (fictional/approved), localized footsteps and gunfire. Use sound as a tactical signal: gunfire reveals survivor encounters, zombie groans and footsteps convey approach, Screamer call has distinct warning, reload and empty-mag sounds clarify weapon state, subtle electronic possession cue confirms selection and transfer. Preserve important audio during combat; music optional, restrained, not masking enemy/host signals. Distinct volume categories (master/music/SFX/ambience) and sensible defaults later P7. Avoid copyrighted soundtrack, original game audio, unauthorized voice clips and constant jumpscare volume. Use verified licensed/Roblox-permitted sounds only, IDs may require creator access. Propose capped concurrent sources, distance rolloff and no expensive per-NPC audio loop spam; test localization and clipping on phone speakers/headphones. Audio accessibility: visual equivalent for directional threat and critical cues. No audio assets delivered or verified in this pre-production bundle.
