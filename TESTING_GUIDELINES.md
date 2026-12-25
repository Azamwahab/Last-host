# Testing guidelines — cloud and Studio
Cloud checks: `scripts/verify.sh` (StyLua check, Selene, `tests/config.spec`, Rojo build, `tests/build.spec` on the built file). Selene uses the minimal `lasthost.yml` std, so it does not validate Roblox API members. No Luau type analysis is run yet. Keep static/build checks separate from engine and physical verification. Use `PENDING_STUDIO_TESTS.md` for consolidated deferred cases.

| Status | Meaning |
|---|---|
| NOT STARTED | No implementation |
| IMPLEMENTED | Source exists, not necessarily tested |
| STATIC-VERIFIED | Named available checks passed; scope recorded |
| BUILD-VERIFIED | Actual reproducible Rojo build succeeded; not gameplay |
| STUDIO-PENDING | Engine checks not run |
| STUDIO-VERIFIED | Named ordinary engine checks actually passed |
| PROVISIONALLY ACCEPTED | Creator accepts cloud candidate as next source baseline, unresolved runtime risk |
| CREATOR-APPROVED | Required review gate passed with explicit approval |

These labels can coexist (e.g. build-verified and Studio-pending). Never mark unrun tests passed. Record actual command, versions, result and coverage; blocked checks separately. Test changed behavior and direct dependencies only; avoid redundant full test suites. Use available lint/type/format checks, pure logic tests, schema/build validation; no claim of engine behavior from mock/static checks. If Rojo unavailable, log error, do not produce fake place. No live services or production data; private published tests require explicit authorized destination. No spend.

Studio review after P2 in dependency order: P0 ordinary Play spawn/movement/camera → P1 repeated transfer/invalid requests/rollback/control → P2 combat/emergency/AI and scene → visual/mobile/cleanup. Fix ownership/camera failures before further combat tuning. Keep approved baseline, save separate candidate and reconcile any local Studio edits into source. Capture actual screenshots or short gameplay evidence only when available. Leave Studio Edit mode after review when possible. Creator performs actual phone tests. Proposed target: Redmi Note 12 Pro 4G stable 30 FPS; suitable desktop 60 FPS. Active zombies 20–30, humans 8–12 proposed cap; start smaller. Compare representative scenes with identical seed/fixture/camera where possible; capture frame time, CPU/memory/instance counts, pathfinding, animation and cleanup. Do not extrapolate actual FPS from cloud. See master §13 and ART_DIRECTION rubric.
