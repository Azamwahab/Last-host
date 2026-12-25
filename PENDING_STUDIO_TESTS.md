# Deferred Roblox Studio verification queue
S01–S06 are **STUDIO-PENDING** (source `f26ce9f`, test place SHA-256 `719162242cd4…`). S07–S18 are **NOT IMPLEMENTED / NOT RUN**. As relevant candidate becomes available, change to STUDIO-PENDING, then actual pass/fail/blocked with build/commit, environment, date, evidence and issue. This is a test plan, not evidence.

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

## Steps for S01–S06
Open `build/LastHost-Test.rbxlx` in Studio on a local copy; do not publish. Keep the Output window open.

**Start (S01, S02)**
1. Press Play. Expect `server ready`, `client ready`, `[DevTest] ready`, then `ControlGranted`. No errors.
2. You are a blue-clothed police officer on the green pad. Walk, jump and turn the camera around the walls and cover. No gaps, snags or falls.
3. Five hosts stand at the markers.

**Transfers (S03, S04, S06).** Wait 6 s between successful transfers.

| Key | From the spawn pad | Expect |
|---|---|---|
| 1 | Soldier in front | `TransferCommitted`; you now move the soldier |
| 0 | Starting body | Back in the police officer |
| 2 | Far corner | `OutOfRange` |
| 3 | Behind the tall wall | `Obstructed` |
| 4 | Disabled host | `TargetUnavailable` |
| 5 | Occupied host | `TargetOccupied` |
| R | Repeat the last request | `StaleRequest` |
| B | Ten requests at once | A few replies, then silence |

After each transfer compare the printed table: the soldier keeps hp=97, infection=12 and AssaultRifle=17; exactly one body besides the occupied host shows `Player`.

**Unverified engine behavior to watch**

| ID | Question | Failure sign |
|---|---|---|
| E01 | Does the old body stay in the world after `Player.Character` changes? | Old body vanishes or `Removed` appears |
| E02 | Do default controls and camera follow the new body? | No movement, or camera stays behind |
| E03 | Do repeated `CharacterAdded` events leave duplicate controls or camera jumps? | Double input, drift after several transfers |
| E04 | Does the client own the new body's physics and the server the old one? Turn on Network owners in visualization options | Laggy movement, or old body still moves with input |
| E05 | Does the old body stop when left while running or jumping? | It keeps running or floats |
| E06 | Do created rigs animate, stand at the right height and count as R15? | Sliding, sunken feet, rig warnings |
| E07 | Does the health bar follow the new body, with no healing? | Wrong or rising health |
| E08 | Does death end control without respawn? Use Reset Character | New body appears, or no `ControlLost` |
| E09 | Two-player local server: both request the same host (S05) | Both control it, or neither gets a reply |
| E10 | Player leaves: does the body stay as an idle host? | Errors in Output |
| E11 | Is anything missing because the engine never loads a character itself (StarterGui, default sounds)? | Missing interface or sound |

Note: after death there is no way back yet; stop and press Play again. Report each ID as pass or fail with Output text or a short recording.
