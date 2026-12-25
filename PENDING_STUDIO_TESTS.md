# Deferred Roblox Studio verification queue
S01–S07 are **STUDIO-PENDING** (source `7998a7b`, test place SHA-256 `890aa2ab9c3a…`); S15 applies partly (controls and HUD). S08–S18 are otherwise **NOT IMPLEMENTED / NOT RUN**. As relevant candidate becomes available, change to STUDIO-PENDING, then actual pass/fail/blocked with build/commit, environment, date, evidence and issue. This is a test plan, not evidence.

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

## Desktop checklist (S01–S07)
Open `build/LastHost-Test.rbxlx` in Studio on a local copy; do not publish. Keep Output open.

| # | Do | Expect |
|---|---|---|
| D1 | Press Play | `server ready`, `client ready`, `[DevTest] ready`, no errors. You are a police officer; notice "Preparing host" may show briefly |
| D2 | Walk, run, jump, rotate and zoom | Default controls; idle/walk/run/jump/fall animate; camera sits slightly over the right shoulder |
| D3 | Read the HUD | Lower left: "Police Officer", HP 100 / 100, Infection 0%. Lower right: "Pistol  12". Bottom center: POSSESS [Q]. No default health bar |
| D4 | Face the soldier, press Q | Cyan outline on eligible visible hosts only; stronger outline and ▼ on the selection; small + at screen center; top panel shows class, HP 97/150, infection 12%, Assault Rifle 17 |
| D5 | Aim at another eligible host; press C | Selection follows the aim; C cycles and the choice stays |
| D6 | Do nothing for 3 s; also open and press X | Outlines and panel disappear |
| D7 | Select the soldier, press Q | Camera glides to the soldier in about 0.6 s with no snap; brief cyan link; HUD changes to Soldier 97/150; button counts down from 6 s |
| D8 | Press Q during cooldown | "Possession recharging", no outlines |
| D9 | Stand so a host is behind the tall wall and press Q | That host has no outline; nothing shows through the wall |
| D10 | Aim away from all hosts, press Q, then Q | "No eligible host in view"; nothing moves |
| D11 | Wait 6 s, return to the police officer | Same body, same HP and ammo; soldier stands idle where you left it |
| D12 | Keys (wait 6 s between successes): 1 soldier, 0 start, 2 far, 3 wall, 4 disabled, 5 occupied | 1 and 0 transfer; "Out of range", "No line of sight", "Host unavailable", "Host already controlled"; camera and input stay usable |
| D13 | R, then B, after any request | Server refuses (`StaleRequest`), a few replies then silence; no transfer, input stays usable |
| D14 | Reset Character | "Host lost", HUD host panels hide, button shows NO LINK; no respawn |

## Mobile checklist (S07, S15)
Use Studio device emulation (640×360 and 720×400 landscape), then the Redmi Note 12 Pro 4G when a private test is possible.

| # | Do | Expect |
|---|---|---|
| M1 | Start | Joystick lower left and jump lower right remain usable; host panel and equipment upper left; POSSESS above the jump button |
| M2 | Drag the right half to look, move with the joystick | Camera and movement work as usual; HUD does not block the drag |
| M3 | Tap POSSESS | NEXT and ✕ appear beside it; button reads CONFIRM; no key hints |
| M4 | Tap NEXT, then ✕ | Selection cycles; ✕ closes targeting |
| M5 | Tap POSSESS twice on a visible host | Transfer as in D7; joystick and jump control the new body |
| M6 | Rotate or resize the screen | Layout re-flows; no overlap; nothing under notches or the top bar; only one set of buttons |
| M7 | Enable Reduce Motion in Roblox settings and transfer | Camera cuts instantly; no link effect |

## Unverified engine behavior to watch
| ID | Question | Failure sign |
|---|---|---|
| E01 | Old body stays after `Player.Character` changes | Old body vanishes |
| E02 | Controls and camera follow the new body | No movement, or camera stays behind |
| E03 | Repeated `CharacterAdded` leaves no duplicate controls or camera jumps | Double input, drift after several transfers |
| E04 | Client owns the new body's physics, server the old (Network owners view) | Lag, or old body moves with input |
| E05 | Old body stops when left while running or jumping | Keeps running, floats or keeps its run animation (check the Server view too) |
| E06 | Created rigs stand at the right height, animate once and count as R15 | Sliding, sunken feet, doubled animation, asset errors |
| E07 | No health regeneration after damage (set a host's Health in the Server view) | Health climbs back |
| E08 | Death ends control without respawn | New body appears |
| E09 | Two-player local server, both request one host (S05) | Both control it, or no reply |
| E10 | Player leaves: body stays as an idle host | Errors in Output |
| E11 | Nothing is missing because the engine never loads a character | Missing sounds or interface; touch controls absent |
| E12 | Camera transition near walls | Obvious clipping or disorientation |

After death there is no way back yet; stop and press Play again. Report each ID as pass or fail with Output text or a short recording.
