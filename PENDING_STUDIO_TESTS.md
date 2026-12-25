# Deferred Roblox Studio verification queue
S01–S17 are **STUDIO-PENDING** (source `acd7369`; arena test place SHA-256 `0c12a5b1c9e8…`, city test place `641712e11b2c…`). S18 is **NOT IMPLEMENTED**: no approved sound exists. As relevant candidate becomes available, change to STUDIO-PENDING, then actual pass/fail/blocked with build/commit, environment, date, evidence and issue. This is a test plan, not evidence.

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
Open `build/LastHost-Test.rbxlx` in Studio on a local copy; do not publish. Keep Output open. It starts in **fixture mode** with AI frozen, which the D, C and M1–M11 checks use. Press Z to restore fixtures.

| # | Do | Expect |
|---|---|---|
| D1 | Press Play | `server ready`, `client ready`, `[DevTest] ready`, no errors. You are a police officer; notice "Preparing host" may show briefly. Three grey-green infected stand still (one near the soldier, one north, one east) |
| D2 | Walk, run, jump, rotate and zoom | Default controls; idle/walk/run/jump/fall animate; camera sits slightly over the right shoulder |
| D3 | Read the HUD | Lower left: "Police Officer", HP 100 / 100, Infection 0%. Lower right: "Pistol", 12 / 48. Bottom center: POSSESS [Q]. No default health bar |
| D4 | Face the soldier, press Q | Cyan outline on eligible visible hosts only; stronger outline and ▼ on the selection; crosshair at the pointer; top panel shows class, HP 97/150, infection 12%, "Assault Rifle  17, Shotgun  4" |
| D5 | Aim at another eligible host; press C | Selection follows the aim; C cycles and the choice stays |
| D6 | Do nothing for 3 s; also open and press X | Outlines and panel disappear |
| D7 | Select the soldier, press Q | Camera glides to the soldier in about 0.6 s with no snap; brief cyan link; HUD changes to Soldier 97/150; button counts down from 6 s |
| D8 | Press Q during cooldown | "Possession recharging", no outlines |
| D9 | Stand so a host is behind the tall wall and press Q | That host has no outline; nothing shows through the wall |
| D10 | Aim away from all hosts, press Q, then Q | "No eligible host in view"; nothing moves |
| D11 | Wait 6 s, return to the police officer | Same body, same HP and ammo; soldier stands idle where you left it |
| D12 | Keys (wait 6 s between successes): 1 soldier, 0 start, 2 far, 3 wall, 4 disabled, 5 occupied | 1 and 0 transfer; "Out of range", "No line of sight", "Host unavailable", "Host already controlled"; camera and input stay usable |
| D13 | P, then B, after any request | Server refuses (`StaleRequest`), a few replies then silence; no transfer, input stays usable |
| D14 | Reset Character | The emergency starts (see R1); no respawn |

## Mobile checklist (S07, S15)
Use Studio device emulation (640×360 and 720×400 landscape), then the Redmi Note 12 Pro 4G when a private test is possible.

| # | Do | Expect |
|---|---|---|
| M1 | Start | Joystick lower left and jump lower right remain usable; host and weapon panels upper left; POSSESS above the jump button |
| M2 | Drag the right half to look, move with the joystick | Camera and movement work as usual; HUD does not block the drag |
| M3 | Tap POSSESS | NEXT and ✕ appear beside it; button reads CONFIRM; no key hints |
| M4 | Tap NEXT, then ✕ | Selection cycles; ✕ closes targeting |
| M5 | Tap POSSESS twice on a visible host | Transfer as in D7; joystick and jump control the new body |
| M6 | Rotate or resize the screen | Layout re-flows; no overlap; nothing under notches or the top bar; only one set of buttons |
| M7 | Enable Reduce Motion in Roblox settings and transfer | Camera cuts instantly; no link effect |

## Combat checklist (S08, S09)
Damage lines print in Output as `damage B1 -> B7 base=25 x1 = 25 hp=75`. N restores the three infected. Attack keys: H infected bites you, J infected bites the nearest AI host, K an AI host shoots. A bite needs the infected within 6 studs, so stand beside the one near the soldier.

| # | Do | Expect |
|---|---|---|
| C1 | Move the mouse; open and close the Roblox menu; toggle Shift Lock | Crosshair follows the pointer and replaces the cursor; cursor returns in the menu; centred under Shift Lock |
| C2 | Click once on an infected | 12 → 11, one tracer, brief flash, small kick that settles back, ✕ marker, damage `x1 = 25` |
| C3 | Hold the button | Pistol fires once per click |
| C4 | Hit one infected four times | "✕ DOWN", damage line reaches hp=0; its body no longer blocks shots or takes damage |
| C5 | Empty the magazine, click again | Red 0 and "RELOAD"; click starts a 1.4 s bar; then 12 with 12 less reserve |
| C6 | R with a partial magazine; click during the reload | Reload runs; no shots; reserve drops only by the rounds loaded |
| C7 | Possess the soldier; hold fire | HP 97/150, 17 / 90; continuous fire at about 8 rounds a second; stops on release |
| C8 | V | Shotgun 4 / 24, held block changes; one shot per click, eight tracers, damage up to 96 |
| C9 | Start a reload, then V, or leave with Q; return | Reload cancelled; magazine and reserve unchanged |
| C10 | Return to the officer | Same magazine, reserve and HP as when left |
| C11 | Beside the near infected, H | Your HP −10 (`x1`), outline on your host panel, HUD updates without possessing |
| C12 | As officer beside the soldier, J | Soldier takes `x0.2 = 2` |
| C13 | K | `x0.15`: 2.7 from the soldier's rifle, 3.75 from a pistol |
| C14 | Possess the soldier, then H, then J | You take `x1 = 10` at once; the officer now takes `x0.2 = 2` |
| C15 | Press Q to target, then click; click during the camera glide | No shot and no ammunition used |
| C16 | Shoot toward an infected behind a wall; shoot another human | Shot stops at the wall; humans take no damage |
| C17 | H until you die | The emergency starts (R1); weapon panel hides, clicking fires nothing |

## Combat on touch (M8–M11)
| # | Do | Expect |
|---|---|---|
| M8 | Look right of screen | FIRE above jump, RELOAD beside it, SWAP only with two weapons; none overlap POSSESS or the centre |
| M9 | Drag to aim, tap FIRE | Shot goes to the centre crosshair |
| M10 | Move with one thumb while holding FIRE; slide off the button, then lift | Both work together; automatic fire stops on lift |
| M11 | Reduce Motion on, fire | No flash or camera kick; tracers and hit marker remain |

## AI encounter checklist (S09, S10, S12, S16)
Press M for the live encounter (4 AI survivors, 8 Walkers); M again restarts it. T freezes or resumes AI, G places or removes a barricade, L kills the nearest AI host, Y empties the nearest armed AI's magazine, U removes all its ammunition, F prints every agent's state.

| # | Do | Expect |
|---|---|---|
| A1 | Press M, stand back and watch | Walkers wander then close in; soldier and officer shoot in short bursts; civilians run; no errors |
| A2 | Watch a Walker attack | Arms rise with an amber outline, about 0.6 s later the bite lands, short recovery; damage lines show `x0.2 = 2` on AI, `x1 = 10` on you |
| A3 | Watch NPC movement and animation | Feet match movement, Walkers slower and stooped, one animation per body, nobody slides or jitters |
| A4 | Q to possess a fighting soldier | It stops shooting and moving at once; your controls work; HP and ammo are what it had; walk speed is normal |
| A5 | Wait 6 s, possess another host | The former one resumes fighting or fleeing with the same HP and ammo |
| A6 | Shoot from behind the tall wall | Nearby Walkers come around the wall to investigate |
| A7 | Stand beside an AI civilian near Walkers | Walkers take whoever is closer or hurt them; they do not all turn to you or flicker between targets |
| A8 | G while Walkers approach, then G again | They route around the barricade; no permanent pile-up or wall-walking |
| A9 | Y, then U, with the soldier fighting | Reloads and resumes; with nothing left it stops shooting and keeps its distance; ammo never returns |
| A10 | L, and let fights produce corpses | Body stops acting and blocking; removed after about 20 s, never more than about 10 |
| A11 | Crowd a doorway-sized gap or corner | Bodies pass through one another, none enter walls or the floor |
| A12 | Let a Walker attack across the low barrier and a wall | No damage through either |
| A13 | Die and let the countdown run out | Mission failed; the arena keeps running behind the panel; your last body is removed after about 20 s; no errors |
| A14 | M five times over five minutes, then F | No leftover rigs or agents, counts match, no growing lag |
| A15 | Run `LastHost.rbxlx` (main build) | The city encounter starts by itself; no test keys |
| A16 | Phone or device emulation, during a fight | Controls stay usable; note frame rate and any stutter (measurement, not a pass mark) |

## Emergency and restart checklist (S11, S16)
Test place, fixture mode (press Z first) unless stated. The kill keys end your host the way damage does. Wait 6 s after a rescue before an ordinary possession.

| # | Do | Expect |
|---|---|---|
| R1 | 6 near the soldier | Red "! HOST LOST" card at the top with a 3.0 s countdown and bar; the soldier is already selected with a strong cyan outline and its class and HP are shown; the button reads LINK. No slow motion, no screen tint |
| R2 | Q (or tap LINK) within 3 s | Camera glides from the dead host to the soldier; soldier keeps HP 97, infection 12% and ammo; the 6 s cooldown starts; the old host stays dead on the ground |
| R3 | 7, then Q | Same rescue although possession was recharging |
| R4 | 8 | "No host in reach", button NO HOST; after 3 s the mission fails |
| R5 | 9 from the spawn | Same as R4: the far host and the walled-off host are never offered |
| R6 | `-`, wait until the offered host falls | Its outline disappears, countdown continues, no error |
| R7 | `=` | Countdown runs once and is never extended by the repeated deaths |
| R8 | `[`, then Q twice | First attempt "Transfer failed" with the countdown still running; the second works. You never control the dead host |
| R9 | Die with several hosts in reach; C, then X | C cycles, X returns to the best host; targeting cannot be closed |
| R10 | Die facing away from the only host | Camera turns to it once, quickly; with Reduce Motion it cuts |
| R11 | During an emergency, move, click, R, V, zoom, rotate | Only rotating and zooming do anything; the camera stays at the place of death and cannot travel |
| R12 | Let the countdown end; press Q, C, X, click | "MISSION FAILED" with cause, time survived, possessions and infected defeated; none of those keys do anything; camera still orbits |
| R13 | `]` after the window closed | Output shows `TransferRejected` with `RunFailed` (or `NoEmergency` after a rescue or restart); no body is given |
| R14 | RESTART (or Return); press it again at once | One new run: full HP and ammo, no cooldown, zero statistics, camera behind the new host, mouse and movement normal; Output shows a new session once |
| R15 | `;` | Five lines `restart N: accepted, repeat RateLimited … folders=1 rigs=9 bodies=9` with identical counts, no errors |
| R16 | Main build: play, die, restart five times | Each run starts a fresh encounter; no old rigs, sounds, outlines or tracers remain; memory does not climb steadily |
| R17 | In the encounter, kill 2 infected yourself and let AI kill others, then fail | "Infected defeated" counts yours (killing blow or at least 25% of its health), not the AI's |
| R18 | Walk or fall out of the world | Either a rescue or "The host left the area"; note which |
| R19 | Two-player local server: one player fails while the other lives, then both fail | Restart refused with a reason; afterwards only the first player can restart |
| R20 | Phone or emulation: R1, R2, R9, R12, R14 | LINK, NEXT and BEST reachable by thumb within 3 s; nothing overlaps; RESTART easy to tap; dragging still rotates the view |

## City checklist (S12–S14)
Open `build/LastHost-UrbanTest.rbxlx`. It has the test keys, but Z and N need the arena. Start with V1–V8 before judging performance.

| # | Do | Expect |
|---|---|---|
| V1 | Press Play | You stand on the station forecourt facing the crossing; Output has no errors and names `UrbanMap`; no infected in view for the first seconds |
| V2 | Walk the main road, cross street and every alley | No gaps, snags or invisible walls; the edges are visibly blocked; road signs and shop signs are readable |
| V3 | Enter the station by each of its four ground doors | The camera stays usable indoors; you never get stuck in a door |
| V4 | Take the inside stairs to the second floor and roof, then the fire stair down | You walk up and down without jumping, sliding or falling through; you fit under every landing |
| V5 | Enter the store by the front, rear and service doors; walk every aisle; cross the market passage | Same |
| V6 | On the second floor, press Q facing the street windows; then stand above a survivor on the ground floor | Hosts are offered through the glass, never through a floor or wall |
| V7 | Possess the soldier on the roof from the street, and back | Works only with a clear view and within 100 studs |
| V8 | Shoot through a window, at a wall and at a floor | Glass lets shots pass; walls and floors stop them |
| V9 | Stand behind glass or directly above an infected | It cannot hit you; it looks for a way round or up |
| V10 | Stand on the second floor, then on the roof, for a minute each | Infected come up the stairs. **This is the largest unknown: note where any get stuck** |
| V11 | Let survivors flee near the station and the store | They choose open routes and stairs, not corners |
| V12 | Pile up corpses in a doorway | Bodies never block it |

## Appearance and weapon checklist (S13, S14)
| # | Do | Expect |
|---|---|---|
| L1 | Look at each survivor and at least six infected, close and from 60 studs | Police, soldier, civilian and infected are told apart at once; neighbours differ |
| L2 | Check heads, caps, helmets, hair and faces | Pieces sit on the head. If all are too large, small or floating, the assumed head size of 1.2 studs is wrong |
| L3 | Watch outfits while bodies walk, shoot and die | Pieces follow their limbs; nothing floats, flickers or falls off |
| L4 | Infected posture | Tilted head and stoop, also while walking |
| L5 | Hold each weapon; fire; possess another armed host and return | Barrel points forward, flash at its end, same weapon and look on every body |
| L6 | Take the review shots in `ART_DIRECTION.md` §6 | Faces and stairs readable, no black corner, warm store and streets, cool station; send the shots |
| L7 | Compare with `visual_references/` | Rate it with the rubric in `ART_DIRECTION.md` §11 |

## Horde and stress checklist (S16, S17)
City test place. Full stop chooses 8, 24, 40, 60, 80 or 100 infected; comma chooses the mode; apostrophe starts it; F prints `records`, `rigs`, `waiting`, `dead`, `full`, `reduced`, `paths`; M returns to the normal encounter. **Budgeted** keeps the game's limits, **Rigs** gives every infected a rig, **Active** also gives every one full AI.

| # | Do | Expect |
|---|---|---|
| H1 | Press M, then F, and walk through the whole map pressing F now and then | 56 records, never more than 40 rigs or 24 full; nobody appears or vanishes in view |
| H2 | Fire several shots in the main street and wait | Groups converge from several directions, spread out, and do not march in step |
| H3 | Let a crowd reach you | At most five wind up together; the rest press round without overlapping badly |
| H4 | Wound an infected, walk far away, return | Same look, same place, still wounded |
| H5 | Clear a street, leave and return | It stays empty |
| H6 | Watch infected 60 to 130 studs away | They still move and attack believably at the reduced rate |
| H7 | Die and restart five times | Same number of rigs and records each time; the map does not reload; memory does not climb |
| H8 | Start with a slow connection or a paused client | Nobody attacks before you can see and move |
| H9 | Each preset in **Budgeted**, then **Rigs**, then **Active**; stand still, then fight | Record FPS, frame time, memory and server heartbeat for each. Stop when it drops below 30 FPS |
| H10 | H9 on the Redmi Note 12 Pro 4G through a private test, when authorized | Same measurements. These decide the real limits |
| H11 | Emulate a phone; then slow a desktop client | Phones start with small details hidden and fewer lamps; a desktop drops to the same after about 6 s and stays there; nothing solid or hittable changes |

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
| E12 | Transfer to a host around a corner or behind a wall from your view | Camera glides through geometry instead of cutting |
| E13 | Shots land where the crosshair points | Offset hits, hits on your own rig |
| E14 | Host turns toward the aim while firing, then turns normally again | Jitter, sliding, stuck facing |
| E15 | Humanoid health matches the damage lines; reset and falls still end the host | Double damage, health drifting |
| E16 | Held block follows the right hand and does not push or weigh down the host | Floating, clipping badly, physics jolts |
| E17 | Recoil returns to the starting pitch | Camera creeps upward |
| E18 | No `animation ... unavailable` warning, or exactly one per clip | Repeated warnings, asset permission errors |
| E19 | Pathfinding returns usable routes between the walls | `path computation failed`, Walkers stuck or jumping on the spot |
| E20 | A possessed NPC stops at once and keeps no old walk goal | New host drifts or walks by itself |
| E21 | Client animations play on server-owned rigs | NPCs slide in a T-pose or idle while moving |
| E22 | `LastHostHosts` collision group applies to rigs and accessories | Bodies shove each other or fall through the floor |
| E23 | Walker stoop and arm raise work with this rig's joints | No posture change (outline still shows), or twisted limbs |
| E24 | No `AI step failed` in Output | Any such line: report it with the text |
| E25 | `Humanoid.Died` and health changes give one emergency for every cause of death | None, or two countdowns |
| E26 | The default camera orbits the local anchor part, with zoom limits and wall handling | Camera at the origin, frozen, jittering, or following the corpse |
| E27 | `Player.Character = nil` after failure keeps the interface and camera working | HUD vanishes, camera resets, errors from default scripts |
| E28 | Controls come back after a rescue and after a restart, on keyboard and touch | No movement, joystick missing |
| E29 | The mouse is released on the failure panel and locked again as before | Cannot click RESTART, or cursor stays free |
| E30 | The server's record of the place of death matches what the player sees | Hosts in plain reach refused, or odd ones offered |
| E31 | Replacing the whole `Hosts` folder replicates cleanly | Old rigs linger, `Preparing host` stays, long hitch |
| E32 | `KeepOff` navigation modifiers with infinite cost | Routes over cars, shelves or roof edges |
| E33 | Pathfinding uses the smooth stair ramps and 5 to 8 stud doors with an agent radius of 2 | Infected stay on one floor, or stop at doors |
| E34 | Cloning a rig keeps joints, `Animator`, collision group and R15 type | Clones stand in a T-pose or lose limbs |
| E35 | The lighting style, atmosphere and lamp limits look as intended | Pitch-black rooms, glare, lamps popping on and off nearby |
| E36 | Hiding small parts per client works on the map and on rigs | Details remain, or your own body flickers |
| E37 | Load time with about 3,800 map instances and 49 rigs | Long freeze at the start or at each restart |

Report each ID as pass or fail with Output text or a short recording.
