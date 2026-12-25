# Roblox Studio test plan
Source `38fe5fe`. **Everything here is STUDIO-PENDING**; nothing has been run in Roblox. Replaces the earlier S, D, M, C, A, R, V, L, H and E lists, which remain in Git at `c8713d8`.

Work from A to I. **Stop at the first failed STOP check and report it**: later checks depend on it. One pass through A–F takes one sitting; G–I can wait for another day.

| Build | Use |
|---|---|
| `LastHost-Test.rbxlx` | Arena with frozen fixtures, sections A–E. Z restores fixtures, M starts the encounter |
| `LastHost-UrbanTest.rbxlx` | City with test keys, sections E–H |
| `LastHost.rbxlx` | The real prototype, no test keys. Sections D9, E1 and I |

Before starting: local copies, no publishing, Output open with timestamps, Creator Dashboard not needed. Do not save test runs into the source.

**For every failure send:** check number, build name, the red or orange Output lines, what you saw, and a short recording if it moves. Press F in a test place first; it prints the state of every agent and the population.

## A. Loading and R15 setup
Arena test place.

| # | Do | Expect | If not |
|---|---|---|---|
| A1 **STOP** | Press Play | Output: `server ready`, `client ready`, `[DevTest] ready`; no red lines | Copy all Output |
| A2 **STOP** | Look at your body and the others | One police officer is you, standing on the floor, with head, hair or cap, clothes and a pistol; others complete too | T-pose, sunk feet, missing or loose limbs: screenshot, and select the rig in Explorer |
| A3 | Walk, run, jump, fall | One matching animation each, no sliding | `animation … unavailable` lines name the clip |
| A4 | Look at heads and faces of several bodies | Hair, caps and infected faces sit on the head | All too large, small or floating: the assumed 1.2 stud head is wrong; note by how much |
| A5 | In the Server view, lower a host's Health | It does not climb back | – |
| A6 | Open the city test place and press Play | You stand on the station forecourt in under about 10 s. Clock shows 5:00 and "Stand by" only briefly | Note the load time |

## B. Movement, possession, camera
Arena, fixtures (Z).

| # | Do | Expect |
|---|---|---|
| B1 **STOP** | Face the soldier, Q, then Q | Outline on hosts in view, panel with class, HP 97 and ammo; camera glides over; you control the soldier at once |
| B2 **STOP** | Look back at the officer | The same body still stands there; it was not deleted, cloned or reset, and does not move with your keys |
| B3 | After 6 s return to the officer | Same HP, ammo and look; no double input or camera drift after five more transfers |
| B4 | Q during the cooldown, with a host behind the tall wall, and with nobody in view | Refused with a reason; no outline through the wall; controls stay usable |
| B5 | Keys 2 far, 3 wall, 4 disabled, 5 occupied; P then B after a request | All refused, nothing moves |
| B6 | Transfer while running, while jumping, and near a wall | The old body stops; the camera does not pass through walls |
| B7 | Walk, sprint into corners and jump for a minute, then possess | Never "Position not confirmed". If it appears in normal play, the movement limits in `Config.movement` are too tight |
| B8 | Test, Clients and Servers, 2 players: both possess one host | One gets it, the other a refusal |
| B9 | Phone emulation 640×360: joystick, drag, POSSESS, NEXT, ✕, rotate the screen | Nothing overlaps, camera drag works beside the buttons |

## C. Combat, ammunition, reload
Arena, fixtures. Damage prints as `damage A -> B base=25 x1 = 25 hp=75`.

| # | Do | Expect |
|---|---|---|
| C1 **STOP** | Click once on an infected | It loses 25; 12 → 11; tracer ends where the crosshair points; hit marker |
| C2 | Four hits | Dead once; stops blocking shots |
| C3 | Empty the magazine; reload; reload with a half-full one | 1.4 s bar; only the loaded rounds leave the reserve |
| C4 | Soldier: hold fire, V, one shotgun shot, start a reload, then Q away and back | Automatic fire stops on release; the reload is cancelled; ammunition is what it was |
| C5 | H beside an infected, J beside the soldier, K | You take 10; AI hosts take 2; AI shots do about 15% |
| C6 | Shoot at a wall, low barrier, another human | Walls stop shots, humans take no damage, no bites through either barrier or wall |
| C7 | Turn quickly while firing, on desktop and touch | The host faces the aim and turns normally afterwards; recoil returns |

## D. NPC AI and survivor balance
Arena, then the city. M starts the encounter, T freezes AI, G drops a barricade.

| # | Do | Expect |
|---|---|---|
| D1 **STOP** | M, stand back | Walkers come, soldier and officer shoot in bursts, civilians run. No `AI step failed` |
| D2 **STOP** | G in their way, then remove it | They walk round it; no `path computation failed` |
| D3 | Possess a fighting soldier, wait, leave again | It stops at once for you and resumes afterwards |
| D4 | Watch one bite | Arms rise with an amber outline, the bite lands 0.6 s later |
| D5 | Let ten or more reach you | At most five wind up together. **The others keep circling and pressing; nobody waits in a line.** Too harmless or too deadly? Note time to die at 100 HP |
| D6 | Stand beside a civilian, then fire | They take whoever is nearer, louder or hurt them; no flicker between targets |
| D7 | Balance: play three minutes using only survivors as distraction, then three minutes fighting | Hiding behind survivors helps for a while but clears nothing. Note how long each survivor lives |
| D8 | Crowd a door, a corner and a corpse pile | Bodies pass one another, corpses never block |
| D9 | Main build: walk about for a minute before shooting | Nobody attacks before you can see and move |

## E. Rescue, mission, restart
Arena for E2–E6, city test place for E7–E12. Keys: 6 die near a host, 8 die alone, 9 unreachable, 7 on cooldown, `[` fail the next transfer, `;` five restarts, **`\` last 10 seconds, E defeat every infected**.

| # | Do | Expect |
|---|---|---|
| E1 **STOP** | Main build, play the whole five minutes | Clock at the top runs from 5:00, amber for the last 30 s; `MISSION COMPLETE` with time survived, infected defeated, possessions, rescues, survivors left |
| E2 **STOP** | 6, then Q within 3 s | Red card with countdown instead of the clock; the soldier is preselected; control moves; the dead host stays dead |
| E3 | 7 then Q; 8; 9 | Works on cooldown; no host offered; no host offered through walls or far away |
| E4 | `[`, 6, Q, Q | First attempt fails with the countdown running, the second works |
| E5 | Reset Character; walk off the map | One countdown each, or a clean failure |
| E6 | Let the countdown end | `MISSION FAILED` once; mouse free; camera still orbits; other keys do nothing |
| E7 | `\`, then 6 with about 2 s left, rescue after 0:00 | **Nothing is won at 0:00.** After the rescue: complete, with one rescue |
| E8 | The same without a rescue | Failed, never complete |
| E9 | E | `MISSION COMPLETE`, "Every infected has been defeated" |
| E10 | RESTART after E7, E8 and E9, once with two quick presses | One new run: full clock, zero statistics, 56 infected, full ammunition, mouse and movement normal |
| E11 | `;` | Five lines with identical counts and one folder |
| E12 | Two-player server: one fails, the other lives, then finishes | Each sees their own result; restart is refused while the other plays |

## F. Station, interiors, stairs, roof
City test place.

| # | Do | Expect |
|---|---|---|
| F1 **STOP** | Station: inside stairs to the roof, fire stair down | No jump needed, no sliding or falling through |
| F2 **STOP** | Stand on the second floor, then the roof, one minute each | **Largest unknown.** Infected climb the stairs. Note every place where one gets stuck |
| F3 | Every station and store door, all aisles, the market passage | No snagging; the camera stays usable |
| F4 | Stand behind glass, and directly above or below infected | Never hit; they look for a way |
| F5 | Shoot through glass, a wall and a floor; possess through each | Glass lets both pass; walls and floors stop both |
| F6 | Several infected at one door and on one stair | They get through; note any permanent jam |
| F7 | Watch survivors flee near the buildings | They pick open routes and stairs, not corners |
| F8 | Walk every street and alley, and look for ways out of the map | No gaps, no invisible walls; nobody walks over cars or shelves |

## G. Visual quality, animation, lighting
| # | Do | Expect |
|---|---|---|
| G1 | Walk the avenue ends, the yard behind the station, the store dock, the fire-stair landing | Lamps there now; you can tell a human from an infected at 40 studs. Too bright anywhere? |
| G2 | Go from the street into the station and store and back | No black rooms, no harsh jump in brightness |
| G3 | Several infected and survivors, close and at 60 studs | Roles are told apart; clothes follow the limbs, no flicker, no floating parts |
| G4 | Hold, fire and swap each weapon | In the hand, barrel forward, flash at the end |
| G5 | Screenshots listed in `ART_DIRECTION.md` §6 | Compare with `visual_references/` and rate by §11 |
| G6 | Reduce Motion on: transfer, die, fire | Cuts instead of glides, no flash or kick |

## H. Horde and stress
City test place. M encounter; `.` chooses 8–100 infected, `,` the mode, `'` starts it.

| # | Do | Expect |
|---|---|---|
| H1 **STOP** | M, F, walk through the whole map, turning the camera round often | 56 records, at most 40 rigs and 24 full; nobody appears or vanishes in view |
| H2 | Shoot for 20 s in the crossing, wait a minute, F | `waiting` falls or they turn up from several streets; nobody comes out of a wall or stands in a car |
| H3 | Clear a street; wound one and leave; come back | Cleared stays empty; the wounded one is still wounded and looks the same |
| H4 | Presets 24, 40 and 60 in **Budgeted**, standing still, then fighting | FPS, frame time, memory, server heartbeat (Shift+F5, Ctrl+F6) |
| H5 | Only if H4 stays above 30 FPS: 80 and 100, then **Rigs** and **Active** | Same figures; stop below 30 FPS |

**H6. Profiled scenes** (after A–F pass; measurement standard in `TESTING_GUIDELINES.md`). Record a baseline for each, on the desktop client, before any optimization.

| Scene | Where | Also note |
|---|---|---|
| Urban exploration | Main build, walk every street | Draw calls, triangles (Shift+F2), instance counts |
| Armed combat | Beside several firing survivors | Script time; instances created by effects |
| Approaching crowd | Presets 8 → 24 → 40 → 60 → 80 → 100, stop when unstable | Records, rigs, full AI |
| Indoor combat | Station lobby and mart | Shadow and light cost, High against Low |
| Stairs and roof | Police station | Pathfinding time, camera |
| Possession, emergency | Ten transfers; five rescues | Spikes at the switch |
| Restarts | Five in a row | Memory after each |
| Peak effects | Shotgun and automatic fire together | Spikes, effect instances |

## I. Performance on real devices
| # | Do | Expect |
|---|---|---|
| I1 | Main build on the desktop for five minutes with a restart | Average and lowest FPS, memory at the start and end |
| I2 | Redmi Note 12 Pro 4G, private test, only when authorized | Same, plus heat, load time, and whether all buttons can be reached |
| I3 | Phone: rescue within 3 s using LINK; RESTART; fire while moving | Reachable with thumbs; joystick returns after the restart |
| I4 | Phone detail | Small details are hidden; nothing solid is missing |

Optimization follows `OPTIMIZATION_STRATEGY.md`; no phone claim comes from emulation. Results decide the limits in `Config.urban.ai`; the current numbers are not measurements. Sound has no test, because no sound is approved.

**Gate:** P3 needs A–F passed, critical defects fixed, and the creator's approval of gameplay and visuals. Movement validation is still required before any public test, see `TECHNICAL_ARCHITECTURE.md`.
