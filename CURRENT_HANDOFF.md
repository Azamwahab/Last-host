# Current handoff — LAST HOST
25 Dec 2026 (UTC) · v1.2 · P2-VISUAL-01 candidate, awaiting creator review.

**Candidate:** `Azamwahab/Last-host`, branch `claude/kind-darwin-ps9lxv`, source commit `acd7369`. Baseline: P2 survival `b9d6a0d`, provisionally accepted by the creator. `main` untouched.

**Contents:** a fixed city slice with an enterable police station (two floors and roof), convenience store and market passage; environment descriptors; 56 infected with separate rig and AI limits; AI for floors, stairs and glass; 17 R15 looks; three weapon models; blue-hour lighting; two visual tiers; stress presets. See `MAP_DESIGN.md` §3, `TECHNICAL_ARCHITECTURE.md` (Infected population), `CHARACTER_ART.md` §6 and `ASSET_MANIFEST.md`.

**Places:** `LastHost.rbxlx` (city), `LastHost-Test.rbxlx` (technical arena, eight Walkers, all earlier test keys), `LastHost-UrbanTest.rbxlx` (city with test keys).

**Checks passed:** StyLua, Selene, Luau type analysis, generated map up to date, three Rojo builds and 12 test files, including 7 arena and 5 city server scenarios with immediate and deferred signals, and a grid check that every marker, floor and exit of the map is connected. All engine behavior is simulated.

**Not verified:** everything in Studio and on a phone. In particular, nobody has seen this map, these looks or this lighting in Roblox, and no infected has climbed these stairs.

**Provisional decisions:**
- Map 160 × 172 studs, 12 deeper than proposed. 8 survivors: the original four plus four inside or beside the landmarks.
- 40 rigs, 24 with full AI, at most 5 attackers per target.
- Waiting infected do not move until a player or gunfire is near.
- Touch-only devices start on the Low visual tier.

**Unresolved risks:**
- **Required before public testing:** server-side movement validation. A client that fakes its movement can still choose where it dies and from where it possesses.
- Never run in the engine across six tasks; defects in rig setup, ownership, movement or pathfinding would affect everything built on them.
- 40 rigs may be too many for the target phone. Limits are configuration, not measurements.
- Buildings, outfits and weapons are native parts. They need approved textures, clothing, faces, animations and sounds to reach the intended quality. Candidates with real IDs are in `ASSET_MANIFEST.md`; none is approved or imported.

**Next:** creator reviews, then runs `PENDING_STUDIO_TESTS.md` from D1, with the city checklists V, L and H. Proposed next task P2-PROTOTYPE-01 (repeatable five-minute encounter), not authorized.

**Cloud gate:** no P3 before actual Studio tests, fixes and creator gameplay/visual approval. No merge or publish without authorization.
