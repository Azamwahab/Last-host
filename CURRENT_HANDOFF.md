# Current handoff — LAST HOST
25 Dec 2026 (UTC) · v1.2 · P2-COMBAT-01 candidate, awaiting creator review.

**Candidate:** `Azamwahab/Last-host`, branch `claude/kind-darwin-ps9lxv`, source commit `0bba519`. Baseline: P1 controls at `25bc0b2`, provisionally accepted by the creator. `main` untouched.

**Contents:** server-authoritative combat with pistol, assault rifle and shotgun; per-body magazine, reserve and reload; one health pathway; controller-dependent multipliers; AI attack interfaces (no AI behavior); desktop and touch controls, crosshair, HUD and short effects; stationary infected targets in the test place; camera collision cut and bounded animation retries. See `TECHNICAL_ARCHITECTURE.md`.

**Checks passed:** StyLua, Selene, Luau type analysis, 13 config checks, 16 possession tests, 13 client tests, 20 combat tests, two Rojo builds, 160 built-file checks. The engine, rays, network, camera and UI are doubles or untested adapters.

**Not verified:** everything in Studio and on a phone. No shooting, raycast, recoil, animation, camera, touch input or HUD rendering has been run.

**Known limits:**
- **Required before public testing:** server-side movement validation. A client simulates its own body and could fake its position, which affects shot origin, range and line of sight.
- Network jitter above 60 ms can make the server refuse an automatic-fire shot; the HUD then corrects the count.
- No aim-down-sights, weapon animation, combat audio or infection gain from attacks.
- Weapons are plain blocks and infected are recolored R15 rigs.
- A rollback that fails three recovery attempts, or death, leaves the player without a host until restart.

**Next:** creator runs the `PENDING_STUDIO_TESTS.md` checklists. Proposed next task P2-AI-01, not authorized.

**Cloud gate:** no P3 before actual Studio tests, fixes and creator gameplay/visual approval. No merge or publish without authorization.
