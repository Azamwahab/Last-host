# LAST HOST — Environment and map construction guide
v1.1 · Proposed technical art specification. Gameplay invariants from master are binding; dimensions and module examples are starting proposals, adjust after Studio review.

## 1. Scale and construction grammar
All dimensions in Roblox studs. Standard R15 is scale reference; measure actual rig in Studio before locking doors, cover and camera clearances. Use integer/grid-aligned dimensions, consistent pivots and no unexplained scaling. Suggested planning grid 4 studs; principal modules 16/32/64 studs, details can use smaller increments. World Y is up; choose one forward axis convention (recommended module forward -Z) and document it before modeling. Suggested ground top Y=0. Each reusable road/structure/prop is a model with stable ID, version, local bounds/pivot, connectors and collision/clearance metadata. Avoid collision gaps at module seams. No building is an inaccessible solid block that visually advertises an enterable door without a clear closed cue.

| Feature | Proposed starting dimensions | Notes |
|---|---|---|
| Main road carriageway | 20–24 wide | Two directions visually, not a driving simulator |
| Sidewalk | 4–6 each side | Keep clear width independent of street furniture |
| Secondary road | 16–20 | Connect at matching elevation, curb transitions |
| Alley | 8–12 | Camera + R15 navigation; validate Brute later |
| Door clear width/height | 5–6 / 8–9 | Actual agent/camera clearance check mandatory |
| Interior corridor | 7–10 | Avoid tight corners and shelf bottlenecks |
| Building story | 12–14 | Ground floors can be taller; landmark roofs usable where suitable. Built: 14 |
| Cover | 3–4 low, 6–8 tall | Test avatar/weapon/camera LOS rather than assuming |
| Main storefront bay | 12–16 | Repeat modular frame, variations in sign/window/door |
| Small shop | 24×28 to 32×32 | Entry + safe alternate exit when gameplay-critical |
| Police station | ~40×32 | Landmark, fully enterable with several floors (creator requirement); built 46 × 42 |
| Prototype slice | ~160×160 | Fixed authored map, not P3 generator; built 160 × 172 |
| Launch city | 512–768 side | Historical proposed budget; tune at P3/P4 |

## 2. P0 neutral fixture
A separate lightweight fixture approx. 112×112 (proposal). Flat floor, safe spawn, unobstructed movement lane, one tall wall, one corner wall, one low cover obstacle, markers for near/far/occluded targets and future enemy spawns. Do not implement live NPCs, possession or combat in P0. Use anchored geometry and no third-party imports. Clearly name marker folders, use non-colliding/non-queryable marker parts when appropriate. Confirm future 100-stud range and LOS tests can be laid out in or around the fixture (far marker may require a diagonal or extension; do not hardcode arena size as gameplay range). Preserve as reusable test fixture after P2. Avoid art work on fixture beyond neutral colors and basic lighting. P0 build should spawn a player in safe accessible space with default camera/movement until Studio validates.

## 3. P2 fixed urban slice — proposed layout
See `visual_references/04_slice_plan.png` (schematic not final geometry). The fixed slice is a small representative encounter, not the procedural city. Use two connected roads, a police frontage and an enterable convenience store with an alley/service exit; create readable circular traversal so a single parked vehicle cannot block every route. Suggested coordinate grid for authored plan: X/Z span -80…80, north is -Z. Main road N–S centered X=0 (24 width plus sidewalks); cross street E–W centered Z≈14 (20 width plus sidewalks); service alley along east edge with cross connection. Landmarks within north-west and north-east blocks, southern blocks smaller facade/utility and staging. Dimensions may change when actual clearances are tested. Provide visible closed doors for decorative-only shells. Keep bounds visibly contained (fences/closed roads/opaque buildings), not unexplained invisible walls in traversable areas.

### Encounter beats
1. Spawn at south-west police-side safe staging area or other clearly marked safe edge; initial view includes police signage and main street. Guide toward first host target within provisional onboarding window; no long menu.
2. Encounter a nearby armed survivor at a predictable marker with room for camera/LOS tests. Another survivor visible across road and a target behind a solid obstacle for invalid request tests.
3. Walkers approach from distinct street ends/alleys, no unfair spawn in camera or inside walls. AI-human distraction creates time to switch body. Use three representative weapons by P2, not full armory.
4. Convenience store with shelves, counter, service exit and warm light; interior encounter and pathfinding route. A car/barricade introduces alternative routing rather than unavoidably blocking progression. Do not require possession to reach mandatory point.
5. Repeatable ~5-minute encounter with simple test completion/failure/reset, isolated from permanent progress. Preserve body state and cleanup. No mission suite, extraction economy, city regeneration or full progression before approved later phases.

### Proposed spawn/marker roles
`PlayerStart`, `Human_Open_A`, `Human_Open_B`, `Human_Occluded`, `Human_Interior`, `Zombie_StreetNorth`, `Zombie_StreetSouth`, `Zombie_Alley`, `TestObjective`, `Exit_Debug`, `NavProbe_*`. H4 in the schematic assumes a genuinely accessible police foyer; if the frontage is decorative-only, relocate H4 behind an exterior wall in reachable space. Never spawn an NPC inside a sealed shell. Marker placement is designer guidance only; server chooses safe spawn positions and rejects invalid geometry. Avoid naming marker as gameplay implementation when merely reserved. NPC count starts low and ramps only if tested; target human 4–6, walkers 6–12 concurrently for early slice, under original proposed active caps. Do not add extra variants merely for appearance.

### As built in P2-VISUAL-01
`tools/world` describes the map in code and writes two generated files: `src/world/UrbanMap.model.json` (the slice) and `src/world/UrbanKit.model.json` (every reusable model once). Change the code and run `lune run tools/world/generate`; never edit the JSON. This is an authoring tool, not a city generator: the output is always the same.

- **Extent:** X −80…80, Z −86…86, north is −Z. It is 12 studs deeper than proposed so that alleys run behind both rows of buildings.
- **Streets:** main road along Z, cross street along X, sidewalks with curbs, crossings, and alleys on the north, east, west and south sides. Roadblocks, fences and closed buildings form the edge; a backdrop of simple blocks stands beyond it.
- **Police station (Central District 12):** ground floor with lobby, reception, interview room, holding cells and storage; second floor with offices, briefing room and street windows; roof with parapets, air units and cover. Ground exits on all four sides. One inside staircase and one outside fire stair each reach both upper levels.
- **DAYBREAK MART:** glass front, shelves, fridges, checkout, storage; main, rear and service doors.
- **HOLLIS MARKET:** a covered passage through the south-east block, open at both ends.
- **Shells:** Hollis Exchange, Mercer Court, Corner Cafe, and the market blocks, all with closed doors or shutters.

**Descriptor contract.** Gameplay reads only `UrbanMap/Descriptor` through `src/server/Environment.luau`; its parts are invisible and cannot collide or be hit. Markers stand 3 studs above their floor, where a root part would be.

| Folder or part | Attributes | Use |
|---|---|---|
| `UrbanMap` itself | `minX`, `maxX`, `minZ`, `maxZ` | Playable bounds |
| `PlayerSpawn` | `Facing` | Starting body |
| `Survivors` | `ClassId`, `Baseline`, `Zone` | Survivor starts; `Baseline` marks the four of the arena encounter |
| `Infected` | `Group` | Infected records, 56 in 16 groups |
| `Zones` | `Kind` | Named regions, kept for later phases |
| `Entrances` | `Building`, `Kind`, `Width`, `Ground` | Every way in, out and up |
| `Floors` | `Building`, `Level`, `Rooftop` | Accessible levels |
| `NavPoints` | none | Known open spots; survivors flee to them |
| `Routes` | `Links`: names of neighbours, listed at one end | 86 ends of straight street segments on the ground, the only ways an infected without a rig may move |

**Collision rules.** Walls, floors and large props collide and block rays. Glass and rails collide but let rays pass. Small details do neither. Stairs are drawn as steps over one smooth hidden ramp. Tops of vehicles and shelves carry a `KeepOff` navigation modifier. Kit models have a `Kind` attribute, a base pivot and −Z as their front.

`tests/environment.spec.luau` measures the slice (add `--report` for the numbers in `ASSET_MANIFEST.md`) and shows on a grid that every marker, floor and exit is connected, that a body fits along every route segment, and that every entrance and route end has a working lamp in reach. That is not Roblox pathfinding.

## 4. Environment recipes
| Module | Required silhouette / details | Collision / navigation |
|---|---|---|
| Straight road | asphalt, center lines, curb, sidewalk, drain or utility edge | continuous floor, curb manageable, marks non-colliding |
| T/cross junction | consistent curb cuts, crossings, stop lines, optional signal | clear agent turning, no prop in reserved zone |
| Alley | service wall, pipe, back door, bins, restrained lighting | clear center; no tight snagging |
| Police facade | entrance, sign, blue accent band, barrier, window bays | real clear doorway only if enterable, simple collision proxy |
| Convenience store | warm sign, glass front, shelf rows, checkout, service exit | wide main path, shelf collision simple, doors readable |
| Apartment/commercial shell | 2–4 stories visually, repeated window bays, shutters, roof edge | one simple shell, interiors not simulated unless enterable |
| Hospital | broad reception, sign, bright neutral light, medical props | clear bed/door routes, not prototype requirement |
| Military checkpoint | olive-gray barrier blocks, shelter, crates, localized lights | alternate foot route, not prototype requirement |
| Research facility | geometric panels, equipment bays, controlled accent | readable access, not prototype requirement |
| Vehicle | stylized sedan/van/bus, muted colors, recognizable shape | stable simplified hull, no unintended tiny colliders |
| Small prop | bin, cone, bench, sign, bollard, utility cabinet, crate | use non-colliding decoration where safe; avoid false cover |

Facade layering: base block → structural bands → window/door bays → sign strip → limited ground-level detail. Reuse geometry/colors with authored variants rather than procedural random decoration noise. Suggested initial slice: 2 facade types, 1 usable shop interior, 2 vehicle silhouettes, 6–10 prop types, 2 streetlight styles, one sign vocabulary. Exact quantities depend on verified assets and mobile performance. The full module budget remains the master handoff proposal.

## 5. Modular asset contract (P3+; document now, implement later)
Each module needs a stable `ModuleId`, revision, category, dimensions/footprint, pivot and orientation, connectors (position, forward, width, elevation, type), traversable entrance and route markers, reserved clearances, collision proxy description, objective/loot/NPC markers, optional decorative attachment sockets, source/license ref and performance notes. Use a deterministic representation and ordered iteration in generator; do not generate geometry during wave or streaming events. Module metadata can be source config or attributes, choose one authoritative schema at P3. Keep logical graph and physical routes separate. Use existing approved assets only; do not treat Creator Store listing alone as proof of a valid license or compatibility.

Suggested connector types: `RoadMain`, `RoadSecondary`, `Alley`, `Pedestrian`, `Door`, `Interior`; define matching widths/elevations, compatible orientations and tolerances before generation. Reserve intersection and door clearance areas before decorating. Never place buses or barriers across all validated traversable connectors. Place props after topology, then perform graph + physical validation; do not simply validate road centerline if agents move on sidewalk.

## 6. P3 procedural city and persistent state
Confirmed: generate exactly once at start of each session. New session → new seed; replay recorded seed with generator/config version → same layout. Waves, bosses, relocation, revisit and streaming never regenerate the city. P3 design proposal: seed/version → partition road/block graph → connect roads and reserve mandatory landmarks → snap structures/interiors → place props/obstacles → topology + physical navigation checks → assign reachable objective/extraction → spawn. Bounded repair/retry, known-valid fallback, diagnostics. Use a route graph to verify mandatory sites and egress; actual navigation must verify doors, obstructions, sidewalks and different approved agent sizes in Studio. A bus that cuts off an entire area is a reject/repair case, not a visual decoration success. Log rejected seeds, reason and generator version. Do not count static graph test as physical path proof.

Keep authoritative session state separate from streamed instances: fixed geometry, damage, depleted loot, dead NPCs, infections, destroyed shelter, installed defenses; cleanup listeners, spawned models and transient state on reset. Future Last Stand uses the exact same city, relocates after bosses, supports dual-defense sites with optional secondary pressure for solo, retains persistent losses. No wave/defense work before expansion gate. Avoid topology relying on remote possession/teleportation for mandatory travel.

## 7. Environment optimization and verification
Prefer anchored static models, simplified collision proxies, reusable textures/meshes, opaque facades for inaccessible interiors, small active zone, bounded physics and lighting. Use streaming at appropriate stage; validate gameplay availability and safe camera transfer rather than equating streaming with state deletion. Avoid excessive individually scripted props, lights per window, transparent overlapping panes and high-poly unreviewed assets. Decorative objects must not accidentally block raycasts or pathfinding; only mark non-queryable if never intended to block sight or shots. Test ordinary movement, camera clearance, no gaps, safe spawns, LOS, actual NPC route and lighting in Studio. Test the slice before using assets as procedural modules. Occlusion, LOD, draw-call and streaming approach: `OPTIMIZATION_STRATEGY.md` C, E, F. Proposed environmental mission mechanics (I) must never make a mission unsolvable. Current status: the P2 slice is built and checked as data only; map images are schematic instructions.
