# LAST HOST — Art direction bible
Version 1.1 · 25 December 2026 · Pre-production

## 1. Visual target and authority
**Confirmed:** visual quality is a core requirement, not a last-minute polish phase. The target is the supplied Seoul Outbreak urban zombie video’s level of coherent, atmospheric environment design, not photorealism. Regular infected use standard Roblox R15 rigs with differentiated skin and clothing; no custom zombie 3D meshes or skeletons. Human rigs must remain possession-compatible. Third-person gameplay is retained even though the reference video uses a first-person view. Do not reproduce its protected assets, city, signage, code, UI or branding.

**Proposed:** a stylized semi-realistic fictional East Asian-inspired contemporary city at blue hour/night, with muted concrete, asphalt, warm storefront illumination and cool ambient fill. Geographic identity, exact time of day, palette, proportions, visual slice dimensions and asset choices are not final. The creator has not approved a specific fictional city or named location. Do not turn the reference into an exact Seoul replica. No requirement for expensive PBR photorealism. All color/geometry/lighting numbers below are initial art targets, not measured Roblox results.

See `visual_references/README.md` for the actual sampled footage and original schematic sheets. `MAP_DESIGN.md`, `CHARACTER_ART.md`, and `UI_AUDIO_DIRECTION.md` are the build-level companions. Never treat a reference image as a licensed game asset.

## 2. The visual experience
At street level, the player should feel that this was a functioning city minutes or hours before the outbreak. The streets have a sensible scale and purpose: concrete shops below apartments, crosswalks linking sidewalks, service doors and alleys, parked vehicles, vending/counter equipment, delivery crates and power/utility details. Not every surface is broken. The outbreak is readable through abandoned belongings, a tipped chair, parked vehicles in unusual positions, a shutter left half closed, warning tape at a police barricade, a quiet shop with lights still on. Use stylized non-graphic damage. Never use blood or clutter as a substitute for design.

The camera should always be able to read an NPC silhouette, a safe route, and an immediate threat. Strong contrast is concentrated on gameplay objects rather than every wall. Cyan means possession/selected eligible host; red means danger/invalid/critical only, with shape/text as well. Neutral white means ordinary interactable; amber means objective/caution; green is safe/confirmed status only. Avoid random neon signs in these exact interaction accent colors near targets.

A good screenshot shows a believable urban street, a survivor in identifiable attire, an approaching infected, and a visually distinct opportunity to switch bodies. A good five-second video shows a tactical decision and a responsive transition rather than a particle spectacle. The aesthetic should be recognizable even with mobile effects reduced.

## 3. Style pillars and non-goals
| Pillar | Required visible result | Reject |
|---|---|---|
| Cohesive urban fabric | Repeated module proportions, shared materials, functional street furniture | Unrelated Toolbox models with conflicting scales/styles |
| Readable danger | Clear animated silhouettes, controlled contrast, unobstructed third-person camera | Black-on-black enemies, dark fog walls, giant visual effects |
| Grounded stylization | Simplified geometry with carefully placed detail, believable signage and structure | Realistic scanned assets next to bright default bricks; photorealistic requirement |
| Original identity | Fictional brands, cyan possession vocabulary, research-oriented HUD | Source game names, logos, textures or exact map |
| Reusable construction | A small set of polished modules recombined with controlled variation | Hundreds of tiny decorative Parts, individually scripted props |
| Mobile parity | Same navigation, targets, threats and core presentation on all quality tiers | Effects/lighting that hide enemies or alter gameplay on one device |

## 4. Palette and materials
Use HEX as authoring swatches, then adjust in Studio under final lighting (not screenshots alone). See `visual_references/03_palette.png`.

| Role | Base swatch | Usage / finish |
|---|---|---|
| Asphalt | #292F35 | Dark rough road; subtle patching, avoid shiny wet mirror |
| Concrete | #737B7C | Facades, sidewalk, utility walls; mid value |
| Interior plaster | #A89D8B | Shops, halls; slightly warm |
| Brick/industrial | #66554E | Select facades, alley; muted red-brown |
| Metal/shutter | #555F65 | Doors, railings, fixtures; subdued highlights |
| Military/utility | #827C62 | Police barriers, military gear, crates |
| Decay/vegetation | #464E3E | Small moss/weeds/grime, not full green tint |
| Ambient night | #171C24 | Sky/horizon, never blanket gameplay with this value |
| Warm local light | #C8A469 | Streetlights, windows, lamps |
| Cool shop light | #C2D9DB | Select fluorescent interiors; keep cyan possession distinct |
| Possession | #43D9E6 | Target outline, HUD ring, brief link accent |
| Danger | #B84B40 | Attack warning, critical health; use contrast-safe lighter text |
| Objective | #E6B763 | Waypoints, mission emphasis |
| UI neutral | #DADDD8 | Primary HUD labels |

Material library: Asphalt, sidewalk concrete, painted wall, plaster, brick, dull steel, glass, tile, plastic, wood, rubber, cloth. Prefer native materials and small repeatable texture atlases for deliberate detail. Texture density should be consistent on a door, vehicle and nearby facade. Avoid excessive micro-noise, glossy all-over specular, harsh repeated tiling, fully transparent large surfaces and overlapping decals. Road markings and signs may be simple original geometry or approved textures; use standardized scale. Use surface materials/texture maps only when available and appropriate to the target mesh. Do not fabricate uploaded asset IDs. Texture fallback: matching material and flat color with simple authored details.

**Surface detail (P4, proposed):** brick, cracks and fixings come from shared texture maps, not geometry; `MaterialVariant` for repeating surfaces, `SurfaceAppearance` for meshes; small shared library, no one-off materials. Keep grounding shadows on characters and large objects. See `OPTIMIZATION_STRATEGY.md` D, F, G.

## 5. Shape language and composition
- City buildings have strong rectangular masses, setbacks, vertical columns, horizontal facade bands and roof parapets. Add readable window/shutter bays, distinct entrances, awnings or sign strips. Most windows can be opaque/tinted; reserve visible interiors for actual accessible spaces.
- Street objects cluster near curbs/doors, leaving the center travel lane and sidewalk clear. Props tell a story through grouping, not random scatter. Place larger assets first, small accents last. Use repeated windows/doors with variant panels and colors, not random rotation of each piece.
- Layer depth: foreground curb/parked car, midground survivor or shop, background lit intersection and roofline. Establish at least one recognizable landmark from each major approach. Do not fill the horizon with unrelated models. The map boundary must look intentional.
- Police identity: original muted blue-gray/cream facade, rectangular signage, blue stripe, functional barriers; no real police marks. Convenience store: warm interior, shop sign, glass frontage, shelf rows and checkout. Hospital: pale desaturated facade, readable medical symbol of our own design, wide entry and accessible reception. Military checkpoint: olive-gray utilities, barriers and floodlights. Research facility: graphite/cream surfaces, controlled cyan-white accents separate from possession targeting.
- Streets can be irregular in the eventual seeded city, but building modules follow consistent footprints and road connectors. Do not randomize architectural style per block.

## 6. Lighting direction and implementation
The reference shows concentrated illumination at signs, ceiling strips, and road areas, contrasted with darker surroundings. Reproduce this general contrast without copying its layouts. Proposed initial night/blue-hour test: ambient cool gray-blue, warm pools at street lamps, neutral/cool fluorescent shop strips, warm window cards, readable faces and street surfaces. Keep gameplay corridors bright enough to track an R15 Walker at medium distance. Prefer soft shadow shapes and a few well-placed lights over a light per prop. Use non-emissive sign colors and restrained emissive accents; a bright surface does not need an individual shadow-casting light. Avoid global low brightness that forces players to raise device brightness.

Configure lighting through an explicit project setting or source-controlled Lighting model; do not rely on undocumented Studio defaults. Start with time-of-day, exposure, ambient, sky/atmosphere and local light colors configured conservatively; verify current property/API availability in Studio. Do not hard-code an advanced lighting technology assumption or attempt to override Roblox device settings. If cloud build cannot represent a property, document the manual Studio adjustment. Add only supported low-cost post-processing where useful: subtle color grading, optional modest bloom desktop, no motion blur or depth-of-field during aiming. Fog/atmosphere should separate distance without masking enemies. No permanent heavy screen effects, no flashes/strobes.

### Lighting review shots (pending)
1. From police spawn toward intersection: street lines, frontages and the next landmark visible.
2. From street into convenience store: readable entrance, interior shelves and enemy silhouette; no blown-out doorway.
3. From alley back to main road: a safe route readable; no pure black corner.
4. Possession targeting: cyan on one selected host, enemies distinct, no highlight through solid wall if eligibility requires LOS.
5. Same shots in desktop/mobile profiles and on actual Redmi device; identify contrast, frame-time, memory and missing content problems. Never claim these shots exist until captured in Studio.

## 7. Character and weapons presentation
Use shared R15 architecture. Skin discoloration, distressed non-graphic fabric, facial variations, accessories and animations define infected. Do not build new zombie mesh bodies. Human roles remain legible even after infection: police blue, soldier olive, medic off-white, civilian muted everyday wear, sniper gray-green and heavy soldier dark armor accents. See `CHARACTER_ART.md` for appearance IDs, compatible rig rules, animation directions and conversion. Weapons should be stylized functional silhouettes, correctly scaled to the same rig, with coherent grip and reload animations. Prototype proposed: pistol, assault rifle and shotgun (P2 chooses exact representative set within master handoff). Use permitted weapon assets or simple compact placeholders until available; no real-world brand logos. Effects are a brief muzzle flash, small directional impact, readable hit feedback; no huge persistent tracers or excessive ragdolls. Keep weapon and accessory collisions from interfering with movement, LOS or camera.

## 8. Possession visual grammar
- Eligible hosts: subtle cyan thin outline/indicator when targeting mode is active, selected host stronger outline and a compact class/health/ammo label. Occluded targets are not marked as valid if line of sight is blocked. Use distinct icon plus color, not only glow. Avoid permanently outlining every NPC.
- Transfer: a brief constrained cyan link/pulse and camera interpolation, preserve player orientation as appropriate and do not show duplicate bodies. Use the minimum effect needed to explain the mechanic. Authoritative commit determines visual completion; failure gracefully returns to source camera and controls. Transition time 0.5–1 s is provisional, accessibility reduction allowed; do not make effect delay state ownership incorrectly.
- Old host returns to AI with the same physical state and appearance. Do not flash them into a different model or heal them.
- Emergency: readable countdown and target availability, red/amber cue with cyan valid target, no panic flashes. Mutant possession: cyan + restrained violet secondary accent if approved, with a clear control timer and return-to-human warning (later P5). Avoid a whole-screen distortion that prevents targeting.
- Infection: staged palette/facial/clothing variation with readable status UI, not graphic gore or sudden replacement of an identifiable human. No complex procedural mesh deformation.

## 9. Quality tiers (proposed; client presentation only)
| Feature | Mobile baseline | Desktop enhanced |
|---|---|---|
| Layout, colliders, targets | Identical | Identical |
| Core materials, signs, outfit identity | Same | Same |
| Non-colliding distant decoration | Reduced where safe | Fuller density |
| Lighting | Fewer decorative light/shadow contributions, compatible engine settings | Select additional decorative lights and shadows |
| Effects | Short, pooled, reduced particles; no decorative heavy post | More bounded emitters and subtle bloom |
| Texture authoring | Shared compact maps; reuse | Same base textures unless verified supported alternate asset path |
| NPC simulation | Server budget, not device choice | Same server budget |
| HUD/controls | Touch-friendly responsive | Mouse/keyboard responsive |

No client visual tier may change hitboxes, mandatory objects, visibility of threats/targets, routes, timing or rewards. Avoid maintaining two complete maps. If separate client-only cosmetic decoration is introduced, it must be non-colliding, non-queryable when appropriate, absent from server gameplay assumptions, and clean up on session end. Prefer a small shared set first; add differences only if profiling justifies. Physical device target stable 30 FPS Redmi Note 12 Pro 4G and suitable desktop 60 FPS; targets only. Initial active zombies 20–30 and humans 8–12 proposed caps from master, not required to be maxed in prototype. Keep shadows, textures, lights and instances measurable. Track instance count, active lights, emitters, textures/meshes and frame time on representative scenes. Never estimate mobile FPS from cloud code.

### Implemented in P2-VISUAL-01 (unverified in Studio)
`Config.visualQuality` has two tiers. **High:** all details, shadows, 48 nearest lamps, 24 animated NPCs. **Low:** no details under 0.5 cubic studs, no lamp shadows, 16 lamps, 14 animated NPCs. Touch-only devices start on Low; any other client drops to it after 6 s below about 28 FPS and stays there. Gameplay, collision and hits are identical.

Lighting is in `default.project.json`: 18:42, cool ambient, light atmosphere, small bloom and color correction. Lamps are warm on streets and in the store, cool in the station. Two lamps cast shadows. Cyan appears nowhere in the map.

**Level reached:** a coherent native-part scene, comparable with the reference in layout, density and light, not in surface detail. Textures, decals, wear and mesh-quality props still need approved assets.

## 10. Development stages and visual gates
P0: establish neutral geometry fixture, shared palette/material naming and art documents, not a full scene. P1: compatible R15 and minimal targeting presentation; no detailed city. P2: fixed compact urban vertical slice with two or three recognizable R15 variants, representative weapon presentation and basic sound/animation when available; keep neutral fixture intact. No procedural city yet. P3: generation/connectivity contracts; reuse validated slice modules or placeholders. P4: expand approved coherent city assets, detailed lighting and interiors. P5–P7: mutant variants, laboratory, mission/UI and final feedback. P9: actual mobile/desktop profiling and tuning. Visual quality is a gate, not optional polish.

## 11. Acceptance rubric (Studio/creator, not cloud)
Rate each 0 absent / 1 needs work / 2 acceptable / 3 strong: coherent building scale; believable streets/interiors; original style and licensed assets; environmental readability; R15 identity and infected variety; animation and grip; possession clarity; HUD/mobile layout; audio cues; performance. Proposed gate: no 0, no 1 in possession readability/navigation/rights, creator explicitly approves visuals and gameplay; score is advisory, not automatic release approval. Capture matched screenshots, short gameplay clip and performance evidence on available devices. Log lighting/material/asset adjustments as review items, not invented results. Cloud may validate authored parameters, build and file presence only. Current status: no candidate, no Studio tests, no assets verified.
