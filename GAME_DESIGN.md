# LAST HOST — Current gameplay decision register
Authoritative complete specification: `LAST_HOST_Master_Handoff.md` v1.2, §§02–11. This register does not replace its detailed tables.

## Confirmed requirements
- Outbreak is single-player third-person zombie possession roguelite at launch; Last Stand co-op is a conditional later expansion, not launch scope.
- Control consciousness, transfer into existing human bodies; keep body identity/state, return former host to AI, no cloning/refilling. AI survivors primarily distract and provide hosts; reduced damage in both directions, no passive army or idle research.
- Generate modular city once per session; same geography through all objectives/waves/bosses/relocation/streaming. Actual connectivity required; repair or reject obstructed routes. Persistent deaths, damage, loot and destroyed sites as applicable.
- Mutation research needs multiple samples. Long-term research with per-run synchronization reset is the recommended design retained from master, not a newly finalized tuning decision. No starting mutant power or paid bypass.
- Future Last Stand: relocate after bosses within same city, simultaneous defense sites, meaningful persistent consequences when shelter destroyed (unrescued inhabitants infected), solo secondary optional/less pressure. No early co-op/matchmaking implementation.
- Polished non-photorealistic urban visual direction inspired by supplied video; standard R15 regular infected with varied skin/clothing, no custom zombie meshes; maintain compatible human rigs. Visual quality reviewed alongside gameplay.
- **Hordes:** the game must contain substantial zombie populations and convincing swarming hordes (P2-VISUAL-01).
- **Landmarks:** important gameplay buildings must be enterable, with several floors and a usable roof where suitable. Upper floors are not permanently safe.
- **Characters:** human NPCs and regular infected are standard R15 rigs with customized appearances, not new character models.
- **Visual quality** is a core requirement throughout development, not a final polish step.
- Cloud implementation allowed through P2, task approval still required; no P3 until Studio test/fix/approval. No publishing/spending/live changes without authorization.

- **Game loop:** the mission-based Outbreak (exploration, possession, combat, research samples, objectives, extraction) is the game. The current five-minute Survive the Outbreak encounter is only a P2 prototype test scenario; P5 implements the real loop.
- **Performance:** stable on mobile without unnecessarily giving up visual quality; fewer zombies or poorer visuals are not the default fix (`OPTIMIZATION_STRATEGY.md`).

Environmental mission mechanics (power failures, shutters, alarms, sirens, breaches, alternative routes) are **proposed** for P5, see `OPTIMIZATION_STRATEGY.md` I.

## Implemented provisionally (P1, untested in Studio)
100-stud range, 6 s cooldown and required line of sight, all in `src/shared/Config.luau`. Choices made in P1, open to creator change:
- Range is measured between body centers. Line of sight is clear if the source head sees the target's head or upper torso, so low cover does not block it.
- Other host bodies never block line of sight.
- Cooldown starts on a successful transfer. Rejected or failed transfers cost nothing.
- The starting body is a Police Officer rig, not the player's own avatar.

Controls added in P1-CONTROL-01, open to creator change:
- Q opens targeting and confirms; C cycles; X cancels. Touch uses POSSESS, NEXT and ✕ buttons.
- Targeting closes 3 s after it opens or after the last cycle.
- The host closest to the aim is preselected until the player cycles.
- No targeting during cooldown. The camera moves to the new host in 0.6 s, instantly with Reduce Motion.

Choices made in P2-COMBAT-01, open to creator change (values in `src/shared/Config.luau`):
- Magazine / reserve / damage: pistol 12 / 48 / 25, rifle 30 / 90 / 18, shotgun 6 / 24 / 12 × 8 pellets. Infected target: 100 HP, 10 damage per bite.
- Full-magazine reload for all three. Switching, losing control or death cancels it; a rejected transfer does not.
- No friendly fire: humans cannot damage humans.
- Soldiers keep the assault rifle only; the test place gives one soldier a shotgun as well.
- Desktop aims with the pointer (centre under Shift Lock), LMB fires, R reloads, V swaps.

Choices made in P2-AI-01, open to creator change (values in `Config.ai` and `Config.encounter`):
- Walkers move at 9.5 studs/s (player hosts 16), see 70, hear gunfire 100, wind up 0.6 s and bite every 1.2 s.
- Survivors see 50 studs, engage within 40 in short bursts, and retreat below 35% health or with three infected within 14.
- Civilians only flee. Armed survivors never gain health or ammunition.
- Hosts pass through each other. Walls and the low barrier block bites.
- Corpses are removed after 20 s or beyond 10; a player's own body stays.

Choices made in P2-VISUAL-01, open to creator change (values in `Config.urban`, `Config.population` and the map's markers):
- The main build plays in a fixed city slice of 160 × 172 studs. 56 infected are there from the start, none within 40 studs of the player; cleared places stay cleared.
- 8 survivors: the four of the arena encounter, plus one officer and one soldier on the station's upper levels and two civilians.
- At most 40 infected have a rig and 24 of them think at the full rate. The others wait, unseen, until a player or gunfire is near.
- At most 5 infected attack one target at the same moment; the rest crowd round it.
- Survivors who cannot simply run away use known routes, including stairs.
- Infected start hunting once the player's client has loaded, or 12 s after they take control.
- Glass stops bodies and claws, but not shots, sight or possession.

## Proposed and pending
See master for all values: 100 stud range, 6 s cooldown, 3 s emergency window (no limit per run yet), 15% AI outgoing/20% AI incoming damage, six human classes, four infected + boss, Runner/Brute compatibility, permanent research and session reset sync/energy, sample thresholds/RP, mission templates, difficulty/economy/failure values, eight draft SKUs, wave cadence/extraction/shelter penalty. Treat all as provisional; do not silently finalize or discard. See art specs for proposed palette, map dimensions, fictional urban setting, R15 variant colors and optional animations. Future city populations of about 150–250 infected with major hordes of 40–80 are design targets, not measured capacity. Do not implement full infection/mutation/progression before scheduled phases. Preserve neutral fixture for diagnosis.

## Prototype success
Player can recognize opportunity, switch into another existing body, shoot, use distraction, survive or fail and restart without state/camera/ownership errors. NPCs do not clear the encounter for passive player. Visuals are coherent and readable, no generic gray-box-only presentation at final P2 review. Engine and mobile limitations explicitly reported. Studio approval needed before full city investment.
