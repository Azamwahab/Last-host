# Current handoff — LAST HOST
25 Dec 2026 (UTC) · v1.2 · P2-PROTOTYPE-REVIEW-01 candidate; P2-OPT-PLAN-01 documentation added. **P0–P2: CLOUD IMPLEMENTATION COMPLETE / STUDIO-PENDING.**

**Candidate:** `Azamwahab/Last-host`, branch `claude/kind-darwin-ps9lxv`, source commit `38fe5fe`. Baseline: P2 visual `acd7369`, provisionally accepted for continued development. `main` untouched.

**Contents:** everything of the P2 visual slice, plus a five-minute mission with results and restart, a start gate that waits for the client, infected that walk toward gunfire along streets, circling attackers, camera-aware spawning, a first check on player positions, and more light in dark places. See `TECHNICAL_ARCHITECTURE.md` (Mission, Infected population, Required before public testing) and `MAP_DESIGN.md` §3.

**Places:** `LastHost.rbxlx` (city), `LastHost-Test.rbxlx` (technical arena, eight Walkers, test keys), `LastHost-UrbanTest.rbxlx` (city with test keys and stress presets). Hashes are in `PROJECT_INDEX.md`.

**Checks passed:** StyLua, Selene, Luau type analysis, generated map up to date, three reproducible Rojo builds and 14 test files. All engine behaviour in them is simulated.

**Not verified:** everything in Studio and on a phone. Largest unknowns: infected on stairs (F2), rig setup (A2), transfer in the engine (B1, B2), frame rate with 40 rigs (H4).

**Provisional decisions:**
- Rescues are counted apart from possessions. Survivors left includes the player's own host.
- A client that has started but does not report within 30 s starts anyway; one that has sent nothing is waited for.
- Infected without a rig that are indoors or upstairs do not migrate.
- Hosts whose position is doubted cannot possess; nobody is moved back.

**Blockers:**
- **Before P3:** a Studio run of `PENDING_STUDIO_TESTS.md` A–F, fixes, and creator approval of gameplay and visuals.
- **Before public testing:** complete server-side movement validation. The current guard does not see walking through walls, slow cheating or shots from a faked position.
- Clothing, faces, infected animations and footsteps have no candidate; sounds and models await approval in `ASSET_MANIFEST.md`.

**Planning:** `OPTIMIZATION_STRATEGY.md`. No source, map or build changed; nothing optimized or measured.

**Next:** creator-directed Roblox Studio testing, starting at A1, and the corrections it calls for. No optimization without a measurement and the creator's approval. No P3, merge or publishing without authorization.
