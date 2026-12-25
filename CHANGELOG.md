# Changelog
## 2026-12-25 — P2-OPT-PLAN-01 (documentation only)
- Added `OPTIMIZATION_STRATEGY.md`: nine techniques, Roblox limits, measurements, risks and acceptance rules.
- Allocated optimization work to verification, P3, P4, P5, P7 and P9. Phase gates unchanged.
- Added the performance measurement standard and profiled Studio scenes (H6).
- Stated that the five-minute encounter is a P2 test scenario, not the final loop.
- Pointed eight skills at the strategy. No gameplay source, map, asset or build changed.

## 2026-12-25 — P2-PROTOTYPE-REVIEW-01 (`38fe5fe`)
- The city now has an objective: survive the outbreak for five minutes, or defeat every infected. A result panel follows, with a clean restart after winning or losing.
- Nothing is awarded while a rescue is open. A rescue at 0:00 has to succeed first.
- Clock and infected start only when the player's client reports that it sees and controls its host, in each run anew.
- Infected waiting far away walk along streets toward gunfire. They appear only where neither the player's head nor a third-person camera could see them, and never on top of somebody.
- Infected that find all five attack places taken circle their target instead of standing in line.
- The server no longer judges possession or a rescue from a position the host could not have walked to. Full movement validation is still open.
- Rescues are counted apart from possessions, and time before the start no longer counts as survived.
- Eight more lamps at dark streets, the station yard and the fire stair; slightly brighter ambient light.
- Studio test plan rewritten as one ordered list, A to I.
- Fixed: infected could start before the player's rig had arrived, and at once after a restart.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P2-VISUAL-01 (`acd7369`)
- The main build now plays in a fixed city slice: enterable police station with two floors and roof, convenience store, market passage, streets, alleys and blue-hour lighting.
- 56 infected inhabit it from the start, with separate limits for rigs, full AI and waiting records. Cleared places stay cleared.
- AI handles floors, stairs, glass and roof edges, and limits how many infected attack one target. Survivors flee along known routes.
- Added 17 R15 looks, three multi-part weapons, a reusable kit of 43 models and two visual quality tiers.
- The arena is unchanged in its own test place. A second test place adds stress presets of 8 to 100 infected to the city.
- Infected no longer start hunting before the player's client has loaded.
- Fixed: waiting for a route was treated as being stuck.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P2-SURVIVAL-01 (`b9d6a0d`)
- A host's death now opens one 3 s rescue window, judged by the server from where the host died and free of the possession cooldown.
- Without a rescue the mission fails once, with survival time, possessions and infected defeated by the player.
- Added a restart that replaces the whole session. Added the emergency card, failure panel and a fixed camera without a host.
- A host that cannot be recovered after three attempts now fails the run instead of leaving the player stuck.
- Added survival tests, a simulated run of the real server scripts, and test-place keys for each survival case.
- Formatted 29 existing files with the pinned StyLua, whitespace and trailing commas only (`8caf99d`).
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P2-AI-01 (`23bf14b`)
- Added survivor and Walker AI under a central, lease-checked director, with path following, separation, corpse cleanup and dormancy.
- The main build now runs a live arena encounter; the test place keeps frozen fixtures and new encounter keys.
- Host bodies no longer collide with each other. Walkers have a slight stoop.
- Fixed: melee could reach over the low barrier; hits on nested accessory models were not credited; repeated death signals were processed twice.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P2-COMBAT-01 (`0bba519`)
- Added server-authoritative combat: three weapons, per-body ammunition and reload, one health pathway, damage multipliers and lease-checked AI attack interfaces.
- Added fire/reload/swap controls, crosshair, weapon HUD, tracers, impacts, flash and recoil; placeholder weapons and infected targets.
- Camera transition now cuts instead of passing through walls; animation loading stops after three attempts and warns once.
- Targeting now ranks hosts by the aim point (the pointer on desktop). Studio replay key moved from R to P.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P1-CONTROL-01 (`7998a7b`)
- Added the client controller, state sync, eligibility queries, Q/touch targeting, camera transition, HUD and movement clips.
- Fixed: a failed rollback could leave the target's physics owned by the player. Recovery now fails closed and retries up to three times.
- Disabled default health regeneration and the engine Animate script on host rigs.
- Studio test keys now use the client's request sequence.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P1-HOST-POSSESSION-01 (`f26ce9f`)
- Added host registry, consciousness records, AI leases and server-authoritative possession with rollback.
- Players now start in a server-created R15 police officer. Automatic respawn and destruction of replaced characters are off in the place settings.
- Added two fixture markers, a separate Studio test place, full Roblox lint definitions and type analysis.
- Simulated tests and builds pass; Studio checks pending.

## 2026-12-25 — P0-FOUNDATION-01 (`2169aaf`)
- Imported v1.2 package into the private repository (`9b43c1a`); verified 13 project skills.
- Added minimal Rojo/Luau foundation, neutral test fixture, pinned tools and verification script.
- Static checks and build pass; all Studio checks pending. No gameplay, assets, publishing or external skills.

## 2026-12-25 — design package v1.1 (documentation only)
- Preserved exact original v1.0 Markdown in archive; integrated cloud workflow, task gates and visual/R15 decisions into current master without removing full game/economy/expansion scope.
- Added detailed art, map, character, UI/audio specs and reference sheets. Proposed values/visuals are not final assets or runtime evidence.
- Added CLAUDE.md, combined package roadmap, pre-production project index and document seeds, deferred Studio checklist and revised first prompt.
- No repo created, source/place written, assets imported, build executed, engine/device tested, publishing or purchases. Actual repository and tool access unknown. Next: P0-FOUNDATION-01 only.

## v1.2 — Skill pack (25 Dec 2026)
Added 13 project-level custom Claude skills, selective routing, installation-only prompt and optional external review guide. No gameplay changes, new permissions, implementation or tests. Preserved v1.1 art references and v1.0 archive.
