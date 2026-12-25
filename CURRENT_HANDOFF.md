# Current handoff — LAST HOST
25 Dec 2026 (UTC) · v1.2 · P2-AI-01 candidate, awaiting creator review.

**Candidate:** `Azamwahab/Last-host`, branch `claude/kind-darwin-ps9lxv`, source commit `23bf14b`. Baseline: P2 combat at `2469216` (source `0bba519`), provisionally accepted by the creator. `main` untouched.

**Contents:** a central AI director for civilians, police, soldiers and Walkers; walking and path following; NPC use of the existing combat and damage code; corpse cleanup; client animation, attack wind-up and NPC shot effects. The main build starts a live encounter (4 AI survivors, 8 Walkers); the test place starts with the frozen fixtures and switches with M. See `TECHNICAL_ARCHITECTURE.md`; values in `Config.ai` and `Config.encounter`.

**Checks passed:** StyLua, Selene, Luau type analysis, 13 config checks, 16 possession, 13 client, 20 combat and 29 AI tests, two Rojo builds, 290 built-file checks. Movement, sight, rays, paths, animation and rigs are doubles or untested adapters.

**Not verified:** everything in Studio and on a phone. No NPC has walked, pathfound, animated or fought in Roblox, and no performance has been measured.

**Unresolved risks:**
- **Required before public testing:** server-side movement validation.
- Never run in the engine across four tasks; defects in rig setup, ownership or movement would affect everything built on them.
- Fight balance is untested: how fast a player dies, how long survivors last, whether walkers cluster.
- Host bodies pass through each other, including the player's.
- Performance budgets (10 humans, 24 zombies) are targets, not measurements.
- After the player dies the arena keeps running; restart with Stop and Play.

**Next:** creator runs the `PENDING_STUDIO_TESTS.md` checklists. Proposed next task P2-SURVIVAL-01 (emergency possession, death and failure rules), not authorized.

**Cloud gate:** no P3 before actual Studio tests, fixes and creator gameplay/visual approval. No merge or publish without authorization.
