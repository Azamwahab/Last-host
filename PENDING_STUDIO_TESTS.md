# Deferred Roblox Studio verification queue
S01–S02 are **STUDIO-PENDING** (build from `2169aaf`, SHA-256 `50af50cd32de…`). S03–S18 are **NOT IMPLEMENTED / NOT RUN**. As relevant candidate becomes available, change to STUDIO-PENDING, then actual pass/fail/blocked with build/commit, environment, date, evidence and issue. This is a test plan, not evidence.

| ID | Phase | Ordinary Studio / device check | Required observation |
|---|---|---|---|
| S01 | P0 | Open build, Play/stop, spawn/move/camera | Correct fixture, no relevant errors, safe spawn, accessible geometry |
| S02 | P0 | Inspect source mapping/lighting/markers | Actual scene matches declared setup; save/reopen local copy |
| S03 | P1 | Repeated valid transfers across R15 humans | Exactly one controller/body; preserved HP/ammo/infection/equipment/appearance |
| S04 | P1 | Out of range, wall LOS, dead/occupied target | Server rejects; camera/input recover; no duplicate ownership |
| S05 | P1 | Simultaneous/stale requests, target invalidates during transfer | Atomic result, rollback/recovery, no stale AI callback |
| S06 | P1 | Old host returns AI, camera and control reacquisition | No clone, no reset, no lost input, expected subject |
| S07 | P1 | Mouse and touch target select/cancel, camera near wall | Readable selection, no valid highlight through wall, no clipped UI |
| S08 | P2 | Three weapons, fire/reload/hits/ammo, invalid requests | Server authority, accurate state, no unvalidated grants |
| S09 | P2 | NPC vs zombie damage, transfer changes multipliers | Draft 15% outgoing/20% incoming; player returns to normal multiplier; state unchanged |
| S10 | P2 | Active play vs passive behind squad | Humans distract but remain vulnerable, no idle clearing/research |
| S11 | P2 | Emergency transfer with/without eligible host, cooldown interactions | Bounded rescue, proper failure, no free reset, no duplicated host |
| S12 | P2 | Walker/human actual navigation through road/door/shop/alley | No persistent stuck/path block; alternate route; valid spawn |
| S13 | P2 | R15 variation and animation/weapon grip | Recognizable role/outfit, no mesh requirement, readable attacks, no misaligned joints |
| S14 | P2 | Visual review shots in ART_DIRECTION | Coherent street, materials, lighting, signage, readable threats and possession |
| S15 | P2 | Desktop/mobile layout and input mode change | No overlap, reachable buttons, camera drag not blocked |
| S16 | P2 | Five-minute encounter complete/fail/restart repeatedly | No leaked entities/listeners, transient reset, no state duplication |
| S17 | P2 | Representative desktop + physical Redmi performance | FPS/frame time/memory/instance counts; draft targets, honest device limits |
| S18 | P2 | Audio directional cues and effects | Readable/clear, not excessive, approved assets only |

Before P3: resolve critical P0–P2 engine defects, obtain creator gameplay and visual acceptance. Document any approved prototype-only exception (physical device unavailable etc.); never mislabel. Later phase checks (seed batches/physical navigation, infection/sync, persistence, purchases, full profiling, multiplayer) added when authorized; master gates retained. No production service testing in local prototype.

## P0 steps (S01, S02)
1. Open `build/LastHost.rbxlx` in Studio. Work on a local copy; do not publish.
2. Set Game Settings → Avatar → R15 if the option is available for the local file. The rig type is not stored in source.
3. Press Play. Expect `server ready` and `client ready` in Output, no errors and no non-R15 warning.
4. Spawn on the green pad. Walk, jump and rotate the camera around both walls and the low cover; no gaps, snags or falls.
5. Stop. In Workspace/TestFixture check the floor, walls, cover and five markers; marker parts are translucent and you pass through them.
6. Report pass/fail with a screenshot and any Output errors.
