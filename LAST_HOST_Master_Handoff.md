# LAST HOST

**Master game design & development handoff · v1.2 · 25 December 2026**

> Your body is disposable. Your consciousness isn't.

**Status:** P0–P2 prototype source exists through P2-VISUAL-01 (see `CURRENT_HANDOFF.md`); it has never run in Roblox Studio. This is the current authoritative gameplay handoff; the exact v1.0 is preserved in `archive/`. Do not confuse this project with CLIMB CRIMES or WASH OR DIE.

**Latest decisions (25 December):** Claude Code Cloud on a phone is the primary initial development workflow; GitHub + Rojo is the proposed file-based toolchain. Cloud implementation may proceed through P0–P2 with explicit per-task approvals and deferred Studio testing; P3 is locked until engine testing, fixes and creator approval of the prototype. Combine coherent tasks, do not spend prompts merely to meet estimates. Visual quality is a core requirement, inspired by the supplied Seoul Outbreak city video, not photorealism. Use standard R15 rigs and differentiated skin/clothing textures for regular infected, no new custom zombie meshes/skeletons. Preserve R15-compatible humans and identifiable infection conversion. Develop a compact representative urban slice by P2 (proposed scope, not a full procedural city). See `ART_DIRECTION.md`, `MAP_DESIGN.md`, `CHARACTER_ART.md`, `UI_AUDIO_DIRECTION.md` and `CLAUDE.md`. Detailed art specifications are proposed implementation targets unless marked confirmed.

| Planning baseline | Target |
|---|---|
| Initial release | Outbreak — single-player third-person zombie possession roguelite |
| Conditional expansion | Last Stand — 1–4 player cooperative mobile defense |
| Platforms | Roblox desktop and mobile |
| Initial phases | P0–P10 (11 phases) |
| Future multiplayer phases | M1–M7 (7 phases) |
| Initial release budget | Historical v1.0 estimate: 164–252 Codex prompts; 82–126 h execution; 104–165 h total; not a current Claude forecast |
| Multiplayer budget | Historical v1.0 estimate: 116–190 prompts; 58–95 h execution; 87–143 h total; conditional |
| Next action | P0-FOUNDATION-01 only in the confirmed private repository; see `prompts/P0-FOUNDATION-01.md` |

**Confirmed creator requirements added with P2-VISUAL-01 (25 December 2026):**
1. LAST HOST must contain substantial zombie populations and convincing swarming hordes.
2. Important gameplay landmark buildings must be enterable, with multiple floors and rooftop access where suitable.
3. Human NPCs and regular infected use standard R15 rigs with customized appearances rather than new custom character models.
4. Visual quality is a core requirement throughout development.

These replace earlier prototype limits on population and building access. Numbers, map dimensions, looks and device budgets stay provisional until tested.

**v1.2 workflow addition:** thirteen project-level manual-invocation skills are bundled; use `SKILLS_GUIDE.md` for task routing and `EXTERNAL_SKILLS.md` for optional reviewed third-party candidates. Skills do not change gameplay, phase gates or permissions. No external installation or runtime verification has occurred.

## 01 · How to use this handoff

Read this entire current handoff once at foundation. Thereafter read `CLAUDE.md`, `PROJECT_INDEX.md`, `CURRENT_HANDOFF.md` and task-relevant sections/files only. Preserve confirmed decisions and distinguish them from proposed implementation details. The latest creator decisions supersede older suggestions. Stop at each task gate; never silently increase scope, advance phases or publish. Cloud approval is provisional implementation acceptance only, not Studio verification.

**Confirmed direction:** single-player initial release; possession inspired by The 3rd Birthday; modular city generated once at the start of each session; future multiplayer wave defense only if the launch has sufficient demand; relocate after boss fights; keep the same city throughout each multiplayer session; AI-controlled human NPCs primarily distract zombies and provide hosts, with reduced damage dealt and received; collect multiple samples for mutation research; include simultaneous defense locations and consequences when a populated shelter is destroyed.

**Recommended design selected for planning, still subject to creator approval:** permanent multi-sample research with session-reset synchronization; boss cadence every five waves (major every ten); all numerical values, named host abilities, economy, exact content quantities, extraction rules, difficulty, optional evacuation window and penalty tuning. These are not test results or immutable specifications.

**References supplied by the creator:** the project videos titled “I gave my zombie game a new city every run. Then one badly parked bus cut off an entire neighbor…”, “How to Make Your First VIRAL Roblox Game (No Bullsh_t)” and “I Studied the Top 10 Roblox Games (Here's Why They Blew Up)”. The prior discussion drew on the city video's visible layout and connectivity concept; no original generator code is available. This handoff consolidates conversation decisions, not a new transcript analysis of the videos. Use the references for general mechanics, composition, lighting, readability and urban visual quality only; do not copy protected characters, music, textures, signage, models, names or code. The sampled city video frames are described in `visual_references/README.md`; they do not establish the source game’s character mesh or animation workflow.

## 02 · Product vision and scope

**Player fantasy:** control a consciousness rather than a single body. Escape a doomed host, switch into a better-equipped survivor, temporarily control studied mutants and preserve a finite population of replacement bodies. The outbreak happens around the player, rather than every enemy simply waiting to attack.

**Pillars:** tactical possession; tense but readable shooting; meaningful unpredictable encounters; persistent city state within a run; research and collection across runs; strong mobile game feel. The first minute must communicate the possession hook. The target is for a new player to perform a first guided possession within 60–90 seconds, not after a lengthy menu or tutorial.

| Launch target (proposed) | Quantity or rule |
|---|---|
| Mode | Outbreak only; one player per active run |
| City | One stylized urban theme; 512–768 studs per side initially |
| Human hosts | 6 classes |
| Enemies | 4 standard types + 1 boss |
| Possessable mutants | Runner and Brute |
| Weapons | 8 |
| Missions | 4 templates; optional encounters |
| Research upgrades | 20–30 |
| Difficulty | Normal, Hard, Nightmare |
| Run length | 15–25 min target |
| Shop | 8 launch SKUs; other products deferred |

Exclude PvP, trading, paid gacha, hunger/thirst, complex crafting, open-ended base construction, extensive cinematic cutscenes and multiplayer at launch. If the budget expands, cut secondary content before compromising possession, combat, navigation or saving. A full commercial scope is conditional on the early prototype being fun.

## 03 · Outbreak: complete single-player experience

The permanent research laboratory is the hub: deployment terminal, host chambers, armory, research and mutation terminals, collection archive, store and a compact practice area. Provide quick menu shortcuts so repeat deployment takes roughly 10–20 seconds. Start with a police officer; unlock other starting host options through gameplay. A premium sidegrade must not skip session mutation requirements.

**Run flow:** select starting host, equipment and difficulty → generate and validate one city → spawn → explore, shoot, possess, discover samples and rescue survivors → complete required objective → extract or risk optional exploration → settle rewards exactly once → return to laboratory → begin a fresh city.

Example run: a police officer runs low on ammunition; gunfire leads to a soldier fighting infected. Transfer into the soldier, leaving the officer alive under AI control. At a hospital, collect samples and encounter a Brute. An injury forces a switch into a medic. If the Brute is researched and session synchronization is complete, weaken it and temporarily possess it. Return to a human before control expires, complete the mission and extract.

The world should communicate opportunities through gunfire, clear survivor highlights, directional audio, objective indicators and readable landmarks. Avoid making the player rely on a minimap alone. Optional encounters include trapped soldiers, injured civilians, supply caches, crashed vehicles and mutation specimens. NPCs are not a substitute for active combat.

| Mission | Core objective |
|---|---|
| Rescue Operation | Locate and escort trapped survivors to a valid safe point |
| Outbreak Investigation | Collect specified research specimens and extract |
| Military Recovery | Retrieve equipment or classified data from a landmark |
| Target Elimination | Locate and defeat a designated dangerous infected |

Future mission templates: emergency evacuation, facility restoration and containment. Optional solo dual-rescue encounter: choose which of two groups to assist when both cannot be reached in time; do not make simultaneous mandatory defense impossible for a single player.

## 04 · Procedural city and session persistence

Generate the city **exactly once per session**. This applies to both Outbreak and Last Stand. New waves, bosses, relocation, streaming, revisits and difficulty increases must never regenerate city geometry. A new session uses a new seed; a recorded seed must reproduce the same layout for debugging (within the same generator/config version).

Suggested pipeline: seed and version → spatial partitioning (e.g. BSP) or constrained modular road graph → connect roads and blocks → reserve required landmarks → snap building/interior modules → place obstacles and props → validate topology and actual navigation → assign objective and extraction markers → populate encounters → stream/spawn player. Do not mistake visual randomization for valid procedural design.

| Module budget | Proposed quantity |
|---|---:|
| Roads / junctions / alley pieces | 6 |
| Buildings | 12 |
| Accessible interior variants | 5 |
| Special landmarks | 4 |
| Vehicles / obstacles | 10 |
| Props | 15 |

Police station, hospital, military checkpoint and research facility are useful initial landmarks. Future multiplayer can add shelter, power station, mall and evacuation modules. Each module should have dimensions, pivot, connectors, clearance bounds, walkable entrances, NPC/loot/mission markers and collision metadata. Use reusable assets with consistent scale and material style. Only a subset of buildings needs to be accessible in each run.

**Validation:** use graph traversal to ensure all mandatory landmarks and extraction connect; apply physical path checks for doors, sidewalks, obstacles and agent sizes; do not require possession for mandatory traversal; reserve space for player and NPC navigation. Reject or repair blocked placements (e.g. the reference video's parked bus). Bound generation retries and provide a known-valid fallback seed/layout. Record seed, generator version and reason for failure. Batch test representative seeds, including obstacle-heavy cases; perform normal Studio playthroughs in selected seeds.

**State:** roads, buildings, landmarks and static obstacles stay fixed. Loot depletion, injuries, NPC deaths, infection, destroyed shelters and installed defenses persist as applicable. New enemy spawns may adapt to the current objective. Distant areas may sleep or use simplified state; streaming out an object must not reset authoritative state. Avoid permanently simulating the entire city. Cleanup on end must remove run entities, listeners and transient data before a fresh session.

## 05 · Possession, hosts and emergency transfer

Possession is the central game mechanic. Press the possession control, highlight eligible nearby targets, select one, transfer into that existing body, switch camera and input, and restore the former body's AI. Health, max health, ammunition, equipment, infection and existing physical state remain with their original body. Player consciousness carries progression and session resources. Do not clone bodies or reset stats to implement a transfer.

| Transfer rule | Proposed starting value |
|---|---|
| Human possession | Unlocked from the first mission |
| Range | 100 studs |
| Cooldown | 6 s |
| Transition duration | 0.5–1 s |
| Assisted targeting | Up to 3 s; avoid precision tapping on mobile |
| Line of sight | Required initially; no transfer through solid walls |
| Eligible target | Alive, unoccupied, permitted class, in range, valid state |
| Emergency transfer | 3 s selection window after fatal host damage |

Use server-authoritative eligibility, atomic ownership transfer, cooldowns and a per-transfer ID. Revalidate both source and target immediately before commit. On failure, restore camera/input and preserve the original valid host; on success, ensure exactly one controller and one active character per player. Old AI callbacks must not interfere with the newly possessed body. Consider a very short transition safety window only if necessary; no repeated invulnerability or state-reset exploit. Emergency transfer has an independent bounded rule so normal cooldown cannot make an otherwise intended rescue impossible; exact charges and cooldown interactions are to be balanced.

Single-player assisted selection may selectively slow game-controlled simulation, or simply use quick targeting. Roblox has no universal time dilation switch for all systems; do not introduce complicated time scaling if it is not needed. No global slow motion in multiplayer. Make the target and its health/weapon visible before commitment. For streaming, ensure target surroundings are available before camera/control transition or handle safe failure.

If no eligible host exists at emergency expiry, the mission fails. Free emergency transfer is a core mechanic; the optional paid recovery is a separate guaranteed entitlement with an earnable alternative. Death must not silently reset or refill the host. A controlled mutant also requires a fair warning and an escape opportunity before control expiry.

| Host | HP (draft) | Role and trade-off |
|---|---:|---|
| Civilian | 80 | Fast movement; weak melee, limited gear |
| Police officer | 100 | Balanced default; pistol, quick reload |
| Soldier | 150 | Assault rifle, improved handling; medium mobility |
| Medic | 90 | Heal survivors; limited offensive capacity |
| Sniper | 100 | Long range; weaker close combat |
| Heavy soldier | 250 | Armor and sustained fire; slow movement |

Future candidates: engineer, stealth operative and experimental subjects. No class should dominate all situations. Starting loadouts and host placement should not eliminate the need to switch bodies.

## 06 · Human NPCs: distraction-first balancing

**Latest creator change:** preserve NPCs long enough to be useful as hosts, but prevent them from playing the game for the player. AI-controlled survivors primarily distract zombies and provide tactical possession opportunities. They do not function as an automated army or a passive research farm.

| Attacker | Target | Draft damage multiplier |
|---|---|---:|
| Player-controlled human | Zombie | 100% |
| Zombie | Player-controlled human | 100% |
| AI-controlled human | Zombie | 15% |
| Zombie | AI-controlled human | 20% |
| Player-controlled mutant | Hostile infected | 100% (applicable attack) |
| Hostile infected | Player-controlled mutant | 100% (applicable attack) |

Example: a base 25 HP attack deals 3.75 HP from AI human to zombie, or 5 HP from zombie to AI human. Final damage also considers armor and weapon/enemy properties. The multipliers change immediately when control changes; existing HP, ammo and infection do not. AI infection gain may also be reduced; calibrate separately. Avoid hardcoding numbers in NPC scripts; use shared server-side configuration.

**Anti-passivity:** AI gunfire attracts threats, but zombies can retarget to active player threats; ammo is limited; no passive AI kill research; do not let human bodies become an impenetrable collision wall. No passive HP regeneration; player healing or limited medical behavior may restore health. AI can retreat, guard, reload, flee or follow using a lightweight state machine. They remain vulnerable and can die if unsupported. Prefer fewer meaningful AI events to sophisticated learning algorithms.

**P2 acceptance:** compare survival time with and without the AI multipliers; verify player damage normalizes after transfer; observe NPC distraction while the player is active; verify idle play behind a squad does not reliably complete objectives or earn passive rewards; test the old host returning to AI with its exact prior state. If 15% output still permits AFK clearing, reduce it further or change targeting/attack frequency. If NPCs die too fast, tune incoming damage, infection and retreat together rather than granting immortality.

## 07 · Combat, infected and infection

Common data-driven weapons: pistol, revolver, SMG, assault rifle, shotgun, sniper rifle, light machine gun and baseball bat. Start P2 with only three representative weapons, then expand once the framework works. Support aiming, firing, recoil, reloading, sprinting, dodging, hit confirmation, responsive audio and readable enemy attacks. Gunfire can attract infected. The server controls hits/damage, ammo and weapon ownership; clients handle presentation and input. Avoid unrealistic high VFX or excessive ragdoll physics.

| Infected | Behavior |
|---|---|
| Walker | Basic pursuit and crowd pressure |
| Runner | Fast pursuit; dangerous to isolated hosts |
| Brute | Durable close-range threat; knockback attacks |
| Screamer | Attracts or calls additional infected, within spawn budget |
| Patient Zero | Initial boss; telegraphed attacks and phases, not just inflated HP |

Each human body has its own infection meter: 0–24% normal; 25–49% early symptoms; 50–74% reduced stamina; 75–99% critical deterioration; 100% human control lost. Zombie attacks increase infection; treatment may suppress it. Abandoned infected hosts can transform into recognizable infected using compatible rigs. Avoid heavy blur, flashing or persistent camera shake. Infection conversion should happen once per body and respect the active NPC budget.

**PC controls (draft):** WASD movement, mouse aim/fire, Q possess, R reload, Shift sprint, Ctrl dodge, E interact, F host ability. Mobile: joystick, camera drag, fire/aim, prominent possession control, contextual interact/reload/ability and simplified target cycling. Test thumb reach, small landscape screens, touch input and aim assistance. The HUD shows current host, HP, infection, ammo, possession cooldown, synchronization, energy and mission direction without clutter.

## 08 · Multi-sample mutation research and session gating

**Recommended decision:** retain permanent research; reset session synchronization and active mutation resources on every new run. Resetting research would remove the long-term collection incentive; permanent immediate access would erase early-session challenge. Permanent knowledge unlocks the possibility of possessing that type, not a free starting superpower.

| Mutation | Samples (draft) | RP cost (draft) | Possession at launch |
|---|---:|---:|---|
| Walker | 5 | 500 | No; informational research only |
| Runner | 8 | 1,000 | Yes |
| Brute | 12 | 2,000 | Yes |
| Screamer | 15 | 3,000 | Deferred |
| Advanced mutation | 20 | 5,000 | Deferred |
| Patient Zero | 25 | 8,000 | Deferred; boss possession not promised |

Samples must accumulate across gameplay and successful extractions; one sample cannot complete research. Acquisition may include defeated mutations, specimen objectives, optional labs and bosses. Provide predictable guaranteed sample opportunities, not exclusively random drops. If captured specimens are introduced, keep them lightweight and scope-approved; a full capture system is not required for launch. Samples are gameplay-earned and cannot be purchased or bypassed with Robux.

Progressive milestones reveal identity, behavior, weaknesses and advanced information before compatibility unlocks. Example Brute: 1/12 identification, 4/12 behavior, 8/12 biological analysis, 12/12 completion eligibility. Full sample count plus RP and prerequisites unlock compatibility at the lab. Secure extracted samples permanently; a failed run may lose unsecured specimens but not prior research. Decide whether samples are consumed or counted as lifetime discoveries in P6; recommend lifetime research counts to avoid ambiguity and double spending.

**Activation gates in a session:** permanent compatibility → session synchronization reaches threshold through active encounters → enough consciousness energy → eligible weakened infected → temporary control → return to human. All players begin at 0% synchronization and without active mutant powers. No paid pass, premium host or booster bypasses the gate. Avoid synchronization farming via repeated transfers into the same host; grant capped, meaningful encounter/objective contributions rather than idle time.

| Activation rule | Runner | Brute |
|---|---:|---:|
| Permanent research | Required | Required |
| Session synchronization | 100% | 100% |
| Energy cost | 40 | 70 |
| Remaining target HP | ≤30% | ≤20% |
| Control duration | 45 s | 30 s |
| Reuse cooldown | 60 s | 90 s |

Runner: mobility and rapid melee, fragile. Brute: heavy strikes and knockback, slow. Mutant cannot use ordinary firearms or human-only equipment; survivors may treat it as a threat. Provide expiry warning and valid return-to-human targeting. Proposed energy capacity 100, with bounded replenishment from active gameplay; exact sources, sync rate and cooldown start are pending P5 balance. Prefer one shared session synchronization meter for MVP unless playtests demonstrate a need for per-type tracking. Research should reveal weaknesses rather than silently multiplying all damage.

## 09 · Permanent progression, economy and failure

Permanent data: RP, secured sample counts, research milestones and compatibility, weapon/host unlocks, achievements, cosmetics, purchased consumable inventory and verified pass entitlements. Transient run data: seed, mission, body state, ammo, loot, unbanked samples/RP, synchronization, energy, active mutant control, recruited NPCs, damage to locations, defense credits and waves. New run resets transient state; a completed transaction must not be applied twice.

Research branches: transfer range/cooldown/emergency link; survival resistance/recovery; mutant compatibility and control duration; discovery/detection and rewards. Cap upgrade tiers. New options should be more important than endless raw power. Collection journals track humans discovered/possessed, mutation knowledge, equipment and achievements. Unlock harder difficulties through meaningful play; avoid artificial grind or requiring purchases.

| RP source | Draft reward |
|---|---:|
| Ordinary infected (active player contribution) | 2–5 |
| Advanced mutation | 10–20 |
| First host discovery | 25–50 |
| Rescue survivor | 50 |
| Research sample | 75–150 |
| Complete primary objective | 200–350 |
| Boss | 200–400 |
| Successful extraction | 100–200 |

Early upgrades 150–400 RP; intermediate 500–1,200; advanced 1,500–3,000; major unlocks 2,000–5,000 plus discoveries. All provisional. Prevent repeated host discovery, sample pickup, NPC kills or reconnects from duplicating rewards. Decide whether sample reward and objective reward intentionally stack. Failure retains confirmed permanent discoveries and a portion of earned RP (percentage TBD); unbanked samples are lost. Successful extraction settles full eligible RP and samples exactly once. Keep paid consumables durable across disconnects until successfully consumed; document recovery behavior.

Normal, Hard and Nightmare vary enemy mixes, aggression, supplies, survivors and infection pressure; draft research multipliers 1×, 1.5× and 2×. Avoid scaling only HP. First session should teach possession and grant meaningful early progress; first hour new host options; first week new mutations and harder objectives. Later add city modules, challenges and mastery rather than arbitrary login obligations.

## 10 · Monetization and commercial plan

Free-to-play. Sell guaranteed benefits and alternative play styles rather than compulsory survival. Establish free-player progression first. Players must be able to complete missions without Robux. No paid random rewards; no purchased mutation samples or bypass of session synchronization. Do not intentionally engineer failure or low supplies to pressure purchases. Avoid interrupting emergency gameplay with purchase prompts.

| Launch SKU | Type | Base price | Guaranteed benefit |
|---|---|---:|---|
| Emergency Overdive | Product | 19 R$ | One recovery entitlement; earnable equivalent |
| Reinforcement Beacon | Product | 39 R$ | Two friendly AI soldiers, subject to safe spawn rules |
| Enhanced Consciousness | Pass | 149 R$ | Draft 25% faster normal transfer cooldown and greater range; capped |
| Double Research | Pass | 249 R$ | 2× eligible RP, not samples or synchronization |
| Experimental Host Pack | Pass | 299 R$ | Three balanced starting-host sidegrades; no starting mutant power |
| Small Research | Product | 49 R$ | 500 RP |
| Standard Research | Product | 99 R$ | 1,200 RP |
| Advanced Research | Product | 249 R$ | 3,500 RP |

The three experimental hosts are not finalized. Candidates: Ghost Operative (stealth, low HP), Juggernaut (armor, slow) and Combat Medic (support, modest offense). Patient Zero as an experimental infected host is deferred, not a launch purchase that bypasses mutation gating. Avoid overlapping paid benefits without a clear value proposition.

| Deferred SKU / category | Proposed base price |
|---|---:|
| Expanded Arsenal pass | 199 R$ |
| VIP (cosmetics, laboratory customization, saved loadouts) | 399 R$ |
| Founder cosmetic pack | 199 R$ |
| Supply Drop | 29 R$ |
| Infection Suppressant | 15 R$ |
| 60-minute research booster | 49 R$ |
| Premium RP (8,000) | 499 R$ |
| Ultimate RP (18,000) | 999 R$ |
| Possession effects | 49–149 R$ |
| Weapon skins | 39–99 R$ |
| Host outfits | 79–199 R$ |
| Laboratory themes | 99–249 R$ |
| HUD themes | 29–79 R$ |

Define boost stacking and eligible reward sources before shipping. Recommend no multiplicative stacking of multiple paid RP bonuses unless explicitly approved. Paid expansions (e.g. subway or laboratory campaign) are optional future work, not a launch dependency. All listed prices are draft global base prices, not actual regional prices or verified product IDs.

**Purchase architecture:** server verifies pass ownership with current MarketplaceService APIs; one authoritative developer-product receipt processing path. Persist the purchase ID and durable grant atomically in the same profile transaction (or a proven equivalent ledger), acknowledging only after durable success. Retry safely on unavailable profiles, disconnects or DataStore errors; never grant from client purchase-finished notifications. Duplicate receipts must not duplicate grants. Store durable consumable entitlement separately from in-run usage; validate safe spawn and only consume after successful use. Display actual platform-returned prices, not hard-coded base prices, and test regional/managed pricing. Recheck official policies at publication.

No paid randomness at launch, including indirect purchases using Robux-buyable RP. Keep randomized free mission rewards independent of paid boosts that could affect randomized item rates. Complete the Roblox content maturity questionnaire using the actual final violence and purchase content. Use stylized, non-graphic violence and licensed assets.

Commercial validation: instrument tutorial completion, first possession, mission starts/results, exit points, sample progress, repeat runs, D1/D7 retention, session length, product conversion and device performance. Track revenue and advertising separately; do not predict sales without live data. Example only: 1,000 daily players × 1.5% daily buyer rate × 120 R$ per buyer = 1,800 R$ gross daily spend. Actual earnings, fees, eligibility and conversion depend on platform terms and user behavior. No guaranteed revenue.

## 11 · Last Stand — conditional multiplayer expansion

Only begin M1 after creator approval informed by initial launch retention, stability, player demand, concurrency and budget. Do not implement matchmaking, wave systems or multiplayer content before this gate. Prepare reusable server-authoritative services in the single-player architecture without prematurely building the expansion.

**Core loop:** form a 1–4 player team → generate one city and all eligible landmarks → establish defenses → survive five increasingly difficult waves → defeat boss → recover and choose reachable next defense → physically relocate through the same city with survivors → repeat. Major boss every tenth wave, miniboss on other fifth waves. Standard victory at wave 30; optional endless continuation is a proposal. Wave 30 extraction replaces relocation if the match ends. Solo scaling keeps the mode accessible when concurrency is low.

| Waves | Example defense | Encounter |
|---|---|---|
| 1–5 | Police station; single | The Breaker miniboss |
| 6–10 | Hospital; single | Major boss |
| 11–15 | Two reachable landmarks | Miniboss |
| 16–20 | Military checkpoint; single | Major boss |
| 21–25 | Two reachable landmarks | Elite miniboss |
| 26–30 | Evacuation zone + secondary shelter | Patient Zero |
| 31+ | Rotating viable landmarks / split objectives | Boss rotation |

This is an illustrative progression, not a fixed geographical sequence. All landmarks already exist in the generated city. Select candidates based on connectivity, prior destruction, travel time and active player count. Vote on the next destination (draft 20 s, majority/tie fallback) and relocate physically (draft 60–120 s). Preparation phase roughly 20–30 s with ready-up. Avoid long downtime or artificially forcing repeated travel. Scale zombie mixes, spawn direction, armor, aggression and damage/HP within limits rather than turning enemies into bullet sponges. Cap concurrent enemies and queue additional spawns; do not simulate two full cities.

Boss concepts: The Breaker destroys barricades, The Caller summons within budget, The Stalker pressures isolated survivors, Patient Zero uses phased attacks. Reuse rigs where possible. Defensive structures and portable equipment should be limited to designed placements, not an elaborate construction system.

### Simultaneous dual-defense stages

Two populated locations can be attacked at the same time, encouraging the team to split, rotate through nearby hosts or deliberately sacrifice one site. The game must clearly show each location's integrity, survivors, attack pressure and travel distance. Do not force a solo player to be in two places; with one player the secondary site is optional and less pressured. Two players can take one each; three can allocate two to the more dangerous site; four can split 2+2 or choose another strategy. Scale per-site pressure to player count and validated route length.

| Landmark | Operational benefit | Persistent loss if destroyed |
|---|---|---|
| Hospital | Medical supplies and medics | Medical services |
| Police station | Ammo and armed survivors | Ammo access |
| Military checkpoint | Heavy weapons and reinforcements | Reinforcement access |
| Research facility | RP / research information | Research bonus |
| Power station | Supported lighting / defenses | Dependent equipment |
| Civilian shelter | Recruitable hosts | Potential replacement bodies |

**Shelter failure:** integrity reaches zero → breach → optional short emergency evacuation opportunity → unrescued people become infected → converted survivors enter the hostile population and future spawn budget. Lost location services, survivor count and damage persist for the rest of the session. Rescued survivors remain available; never convert a rescued or player-controlled body silently. If a player is inside, use ordinary damage/infection and explicit emergency mechanics. Conversion is a once-only server transaction per NPC and must not exceed active simulation caps. Represent overflow as queued or dormant infected. No graphic transformation required.

Draft conversion mapping: civilians to Walkers; police and soldiers to armored infected; medic to Walker/Runner; sniper to Runner; heavy soldier to a rare armored Brute if balancing permits. For initial multiplayer release, reuse existing zombie types where possible instead of requiring all new models. Penalty proposal: subtract 15% of the affected stage bonus only (not historical rewards), on top of lost services and hosts. Do not stack unavoidable penalties into an unwinnable snowball. No automatic full-session failure for losing a secondary shelter; primary critical objective destruction or loss of all player consciousnesses ends the run. Clearly designate critical vs sacrifice-able locations before the wave. Evacuation timing and conversion difficulty are still to be tested.

### Relocation and persistent state

Retain current hosts, surviving recruited NPCs, wounds, infection, ammunition, portable supplies, credits and research. Leave installed barricades and fixed turrets at their original locations. Depleted supplies, dead NPCs, destroyed sites and city geography remain unchanged. Revisited locations may have worsened conditions using bounded state simulation; destroyed sites cannot be offered as intact defense targets. NPC escort requires regrouping, stuck recovery and validated paths. Avoid cheap teleporting through unsafe areas or unexplained loss of followers.

### Multiplayer economy and extraction

Defense credits are personal, temporary and earned through active combat, support, objectives and survival. Draft costs: ammo crate 100; barricade repair 150; medical station 200; recruit civilian 250; soldier 500; heavy soldier 800; turret 1,000. Place purchases at the relevant location; protect against simultaneous spending, duplicate recruits and ownership griefing. Credits reset every match. Permanent RP, samples and unlocks share the single-player profile with separate mode telemetry and records.

At waves 10, 20 and 30 offer extraction or continuation; every ten waves thereafter if endless is enabled. Proposed research bonus multipliers: 1× at wave 10, 1.5× at 20, 2× at 30, 2.5× at 40, 3× at 50 (cap and formula TBD). Players may individually extract at safe checkpoints; remaining player count recalibrates subsequent waves at a safe transition. If wave 30 is standard victory, end unless remaining players explicitly opt into endless. Session length target 30–60+ min subject to actual pacing; measure and adjust wave lengths so relocation and preparation do not make sessions exhausting.

NPC ownership is exclusive and server-validated. Two requests for one host resolve atomically; cannot steal a player's controlled character. Eliminated players spectate and may rejoin a host at a permitted recruitment/preparation checkpoint if approved. No global slow motion. Prevent idle credit or research farms. Paid revives/supply drops/reinforcements should disable ranked eligibility or be normalized in a separate mode; cosmetics and shared passes must not grant unfair leaderboard advantage. Monetization candidates: team supplies 29 R$, reinforcements 39 R$, recovery 19 R$, shared passes, possession effects 99–199 R$, defense skins 49–149 R$, victory animations 79–149 R$. Actual products and balance require a new review.

## 12 · Technical architecture and safety

Suggested modules (names are design proposals, not existing code):

| Domain | Responsibility |
|---|---|
| ConsciousnessService / HostService | Permanent identity; per-body state and controller ownership |
| PossessionService | Target validation, atomic transfer, rollback and emergency flow |
| CombatService / weapon configs | Hits, ammo, damage multipliers, attack validation |
| HumanAIService / ZombieAIService | Lightweight state machines, threat selection, sleep budgets |
| InfectionService / MutationService | Infection and once-only conversion; sync/energy gates |
| CityGenerator / NavigationService | Seeded layout, module contracts, validation and cleanup |
| EncounterService / MissionService | Spawns, objectives, samples, extraction eligibility |
| ResearchService / InventoryService | Unlocks, collections, rewards, durable consumables |
| DataService / PurchaseService | Profile versioning, transactions, receipts and entitlement checks |
| SessionService / AnalyticsService | Run lifecycle, settlement, telemetry |
| WaveService / DefenseService (future) | Wave state, split objectives, failure, relocation |

Server authoritative for combat, target eligibility, body state, economy and rewards. Clients handle camera, input, aim presentation and UI. Define explicit state transitions (loading, active, emergency, settlement, completed, failed); asynchronous callbacks must carry session IDs and be ignored if stale. Use server-side rate limits, sanity validation and no client-provided damage/reward values. Centralize configuration and avoid global mutable state that assumes a single player; single-player mode can still be designed with per-session identity. No premature large-scale framework if small modular Luau services suffice.

Persist via versioned DataStore profiles, UpdateAsync or equivalent safe update patterns, bounded retries and session concurrency protection. Never overwrite a valid profile with default data after a failed load. Separate disposable local/test data from production. Settlement IDs, receipt IDs and one-time discovery/sample IDs must be idempotent. Test migration and reconnect behavior. Use structured logs and concise evidence, not broad repeated test suites for every tiny change.

## 13 · Visual assets, mobile performance and testing

Stylized semi-realistic tactical urban apocalypse with compact believable streets, illuminated shopfronts, readable signage, selective accessible interiors, muted atmosphere, damaged vehicles, readable silhouettes, cyan possession highlights, directional gunfire and military research UI. Standard R15 rigs for humans and regular infected; differentiate infected using permitted skin appearance, clothing, accessories and compatible animations rather than custom zombie meshes. See detailed art direction and map/character guides. Mobile and desktop quality profiles should preserve identical gameplay visibility and collision; exact implementation awaits testing. Prefer quality reusable licensed models, animations and sounds over constructing everything from basic parts. Maintain source/creator, license or permissions, asset ID, modifications, rig and performance notes. Inspect Toolbox assets for suspicious scripts, remote loaders, obfuscation and unwanted dependencies; remove unnecessary scripts and collision geometry. No unauthorized copyrighted content or source copying. Codex can integrate permitted assets when its Studio/tool access supports it; creator may need to import restricted assets, supply licenses, approve animation quality or perform manual tests.

| Initial performance target | Budget |
|---|---|
| Redmi Note 12 Pro 4G | Stable 30 FPS minimum target in representative combat |
| Desktop | 60 FPS target on suitable hardware |
| Infected in the P2 slice | 40–60 in total; 40 with rigs, 24 fully simulated (provisional) |
| Infected in the P3/P4 city | about 150–250 in total, major hordes of 40–80 (design targets, not measured capacity) |
| Active human NPCs | 8–12 initially; 8 survivors in the P2 slice |
| Distant AI | Dormant or reduced-frequency simulation |
| City | Instance streaming; simplified collisions; shared assets |
| Pathfinding | Staggered/cached where appropriate; replan on obstruction |
| VFX | Bounded emitters, scalable effects, no persistent heavy post-processing |

These are hypotheses, not benchmarks. The optimization approach and its acceptance rules are in `OPTIMIZATION_STRATEGY.md`. Profile on representative seeds, fights, possession transfers and repeated sessions; inspect CPU, frame time, memory, instance count, pathfinding and cleanup. Streaming must not reset persistent state. For future dual defense, distribute the active NPC budget across both sites and test distant player clients separately. Actual caps may change based on physical device results.

**Manual review checklist:** verify input and targeting on mouse and touch; camera stability; normal and emergency transfer; former-host AI restoration; ammo/HP/infection persistence; no stuck or duplicated hosts; NPC distraction without idle clearing; objective and extraction accessibility; multi-sample progress across runs; zero starting sync even for researched/paying players; control expiry; death/failure rewards; saving/reload; purchase cancellation/retry/duplicate receipt; long-session cleanup; small-screen UI; audio clarity; readable enemy telegraphs. Test ordinary Studio Play, not only scripted harnesses. Published service tests need an approved private destination. Physical mobile testing is the creator's responsibility.

## 14 · Initial release roadmap — 11 phases

The following table preserves the original v1.0 Codex budgeting assumption (30 minutes per prompt) for historical comparison only. It is not the revised Claude Code forecast. Current plan: ten major P0–P2 packages (possibly combined when coherent), plus fixes and Studio checks; actual effort and usage unknown. See `DEVELOPMENT_ROADMAP.md`. P0–P2 cloud implementation scope is allowed but only P0-FOUNDATION-01 is the active task; each later task requires approval. Engine checks accumulate in `PENDING_STUDIO_TESTS.md`; P3 requires a passed and creator-approved Studio prototype.

| Phase | Scope | Prompts | Codex hours |
|---|---|---:|---:|
| P0 | Foundation | 4–6 | 2–3 |
| P1 | Human possession | 10–16 | 5–8 |
| P2 | Combat, AI and distraction balance | 18–28 | 9–14 |
| P3 | Procedural city generator | 20–30 | 10–15 |
| P4 | City modules and visual assets | 20–30 | 10–15 |
| P5 | Complete run, infection, mutant synchronization | 19–29 | 9.5–14.5 |
| P6 | Laboratory, multi-sample research, persistence | 17–25 | 8.5–12.5 |
| P7 | Game feel, responsive UI, tutorial | 16–24 | 8–12 |
| P8 | Monetization and economy | 14–22 | 7–11 |
| P9 | Optimization, private testing | 16–26 | 8–13 |
| P10 | Release preparation and soft launch | 10–16 | 5–8 |
| **Total** | **Single-player public release** | **164–252** | **82–126** |

### P0 — Foundation (first task P0-FOUNDATION-01)

Create or identify the authorized private repository; establish Git versioning and recoverable source, pinned reproducible Rojo build if supported, minimal modular structure, configuration, document index and small neutral test arena. Review supplied art direction and establish asset intake. Inspect only relevant existing files; no previous place assumed. Run available static/build checks and log baseline Studio smoke test as pending. No possession, city generator, purchases or multiplayer work yet. Gate: creator provisionally accepts the recoverable cloud foundation; actual Studio check remains mandatory before P3.

### P1 — Human possession

Implement host identity/state registration, target eligibility, input, highlights, camera transfer, atomic control switch, previous-body AI restoration, cooldown and rollback. Start with standard R15 humanoids and minimal readable possession presentation. Cloud tests cover pure logic where feasible; actual repeated transfers, health/ammo/infection preservation, no cloning or camera loss, invalid requests and normal input are pending until Studio. Provisional source acceptance can allow P2 only if no known critical source blocker; do not represent possession as engine-verified. Fix known critical defects before adding dependents.

### P2 — Combat, human NPCs and zombies

Implement three representative weapons, reusable combat service, Walker and basic survivor AI, emergency possession, health and ammo. Implement latest 15% AI outgoing / 20% AI incoming damage configuration, reduced AI infection candidate, targeting and no passive kill rewards. Build a five-minute repeatable encounter (a prototype test scenario, not the final loop, which is the mission-based Outbreak of §03, built in P5) and a compact, representative styled urban slice using reusable road, facade and prop modules; proposed ~160 × 160 studs, police frontage, accessible convenience store and alley. Include R15 skin/clothing variants, restrained lighting and basic animation/audio when permitted. Keep the neutral test fixture for diagnosis. Gate: Studio verifies possession and state integrity, NPC distraction not idle clearing, navigation and basic mobile layout; creator reviews gameplay and visuals. No P3 or full city until engine tests, fixes and creator approval.

### P3 — Procedural map generation

Implement seed, road/block partitioning, connectors, landmark reservation, obstacle placement, route graph, physical navigation validation, bounded regeneration/fallback, diagnostics and cleanup. Use placeholder modules initially. Gate: batches of varied seeds pass connectivity and overlap checks, selected seeds pass actual gameplay navigation; known bad seeds are reproducible. No expensive environmental art until layout contracts are stable.

### P4 — Environment and asset integration

Acquire approved asset candidates, inspect scripts and permissions, normalize pivots/scale/rigs/collision, add road/building/interior modules and environmental props. Establish consistent lighting, sound and navigation/spawn markers. Gate: multiple cities look coherent, accessible doors and landmarks are readable, collision and baseline performance acceptable.

### P5 — Complete single-player run

Build mission controller, four mission templates, encounters, extraction/failure, infection and once-only conversion, sample pickup, boss, two mutant controls, session synchronization and energy. Expand to six host classes, eight weapons and four regular infected if quality permits. Gate: full run from deployment through settlement and fresh generation; session sync resets, mutant gates work and expiry is recoverable. Use temporary test unlocks only in isolated test fixtures until P6.

### P6 — Permanent progression

Build compact laboratory, selection, research tree, multi-sample journals, staged knowledge, permanent compatibility, achievements, difficulty and DataStore profile. Establish sample accumulation across extracted runs; no paid or single-sample bypass. Gate: progression survives rejoin, failure does not reset research, new session cannot start with active mutant power, reward settlement is idempotent and profile load failures are safe.

### P7 — Polish and accessibility

Improve possession transition, recoil, animations, hit reactions, audio, HUD, mobile controls, aim assistance, tutorial, loading and settings. Keep first possession within the target onboarding window. Gate: creator reviews normal desktop gameplay and supported mobile layouts, effects are readable and controls do not conflict. Do not expand features merely to fill menus.

### P8 — Monetization

Balance earning and upgrade costs before assigning real product IDs. Implement initial eight SKUs, verified pass ownership, dynamic prices, durable receipts, consumable usage and free alternatives. Gate: duplicate/canceled/retried purchases, disconnects, grants, and regional price display pass; no purchase bypasses mutant activation. Creator approves final prices and product creation. No live spending or publication without authorization.

### P9 — Optimization and private testing

Profile representative sessions and seeds, optimize AI, rendering, streaming and memory, fix blockers, run targeted regressions and private staged service tests. Creator performs actual Redmi device testing. Gate: no known critical save, ownership, purchase, pathfinding or gameplay failures; representative sessions meet agreed device targets or approved revised budgets. Record untested cases explicitly.

### P10 — Release preparation

Prepare icon, thumbnails, trailer, description, analytics and creator dashboard requirements; review assets and content maturity, private/limited soft launch, inspect actionable player data and fix release blockers. Gate: creator approves tested candidate, backups, live configuration and explicit publication. Time awaiting external review or meaningful live player data is not included in active development hours.

## 15 · Historical v1.0 milestones and time model (Codex; not current Claude estimates)

| Milestone | Cumulative prompts | Codex hours |
|---|---:|---:|
| P0–P1 possession prototype | 14–22 | 7–11 |
| P0–P2 playable combat prototype | 32–50 | 16–25 |
| P0–P3 city prototype | 52–80 | 26–40 |
| P0–P4 visual city | 72–110 | 36–55 |
| P0–P5 complete run | 91–139 | 45.5–69.5 |
| P0–P6 permanent progression | 108–164 | 54–82 |
| P0–P8 feature-complete candidate | 138–210 | 69–105 |
| P0–P9 private testing | 154–236 | 77–118 |
| P0–P10 public release | 164–252 | 82–126 |

Initial release manual work allowance: 22–39 h (reviews, feedback, asset approval, physical testing); total 104–165 h. Planning midpoint: about 208 prompts, 104 h Codex + 30.5 h manual = 134.5 h. Actual workload may exceed estimates due to difficult AI, asset restrictions, generator failures, device performance, platform changes, prompt runtime variability or rework. Counts are budgeting assumptions, not a measured productivity model. Formula: prompts × average minutes ÷ 60 + manual hours. Do not confuse execution time with calendar duration.

| Available hours/day | Initial release working days (rounded up) |
|---:|---:|
| 2 | 52–83 |
| 3 | 35–55 |
| 4 | 26–42 |
| 5 | 21–33 |
| 6 | 18–28 |
| 8 | 13–21 |

Assumes sequential work and no usage-limit interruptions, weekends off or review/approval waits. At 4 h/day the P2 prototype alone needs 4–7 execution days plus manual review. The historical P0–P2 estimate was 32–50 prompts. The current Claude plan uses ten major packages as planning units, plus fixes; no reliable conversion to hours or token savings yet. Combine small coherent tasks and re-estimate from measured work.

## 16 · Multiplayer roadmap — 7 conditional phases

| Phase | Scope | Prompts | Codex hours |
|---|---|---:|---:|
| M1 | Multiplayer architecture and synchronization | 10–16 | 5–8 |
| M2 | Shared possession, combat and NPC ownership | 18–28 | 9–14 |
| M3 | Waves, defense and simultaneous sites | 18–30 | 9–15 |
| M4 | Bosses, scaling and split-defense pacing | 19–31 | 9.5–15.5 |
| M5 | Relocation, escort, voting, shelter conversion | 19–33 | 9.5–16.5 |
| M6 | Defense economy, extraction and matchmaking | 12–20 | 6–10 |
| M7 | Optimization, multiplayer testing and release | 20–32 | 10–16 |
| **Total** | **Conditional Last Stand release** | **116–190** | **58–95** |

M1 gate: isolated co-op test session and per-player identities without breaking Outbreak. M2 gate: contested ownership resolves once; previous host AI restores; combat state is consistent across clients. M3 gate: single and simultaneous defense objectives function, with optional secondary objective for solo. M4 gate: boss cadence and active enemy limits work; difficulty scales without unavoidable failure. M5 gate: all relocation stays in the original seeded city; two sites, abandonment, evacuation and conversion persist and are idempotent. M6 gate: credits, recruitment, individual extraction, team scaling and shared profile settlement work; ranked rules approved. M7 gate: native multi-client and physical mobile tests, data integrity, performance and creator-approved release.

Manual allowance 29–48 h; total multiplayer 87–143 h. Combined base game and conditional expansion: 280–442 prompts, 140–221 h Codex, 191–308 h total (excluding optional content, ongoing live maintenance, usage limits and calendar waits). These totals replace older estimates. Post-launch stabilization and any mutation content update have separate scope and are not counted in M1–M7.

## 17 · Claude Code Cloud operating rules and handoff format

Read `CLAUDE.md` and `CODEX_GUIDELINES.md` (legacy filename retained for shared operating rules). Use focused task IDs, approved/provisionally accepted source baseline, combined coherent work, and concise evidence. Git source is authoritative for the cloud candidate; pin tools, avoid committing secrets, preserve history, record actual commit/build identifiers and do not merge or publish without authorization. No broad repeated code scans, unrelated tests, excessive agents or repeated full handoff reads. Use available cloud checks; mark unavailable checks honestly. Do not claim Roblox Studio rendering, input, pathfinding, animation or physical device tests from static/build checks. No live IDs, production DataStores, purchases, unknown plugins or unapproved asset imports.

Prompt format: TASK / OBJECTIVE / BASELINE / IMPLEMENTATION / CONSTRAINTS / VERIFICATION / DELIVERABLES / STOP. See `prompts/P0-FOUNDATION-01.md`. Store persistent rules in `CLAUDE.md`. Prefer Sonnet at moderate effort for ordinary coherent implementation; use Opus at higher effort for high-risk ownership/transfer architecture or hard debugging, subject to actual account/model availability. No exact token or timing guarantee. Do not use maximum effort for routine docs.

Maintain `PROJECT_INDEX.md`, `GAME_DESIGN.md`, `DEVELOPMENT_ROADMAP.md`, `CODEX_GUIDELINES.md`, `TECHNICAL_ARCHITECTURE.md`, `ASSET_MANIFEST.md`, `ECONOMY.md`, `TESTING_GUIDELINES.md`, `CHANGELOG.md`, `CURRENT_HANDOFF.md`, `CLAUDE.md`, `PENDING_STUDIO_TESTS.md` and relevant art specifications. These files are pre-production seeds, not evidence of implemented code. Each task updates the current index/handoff, relevant specs, pending checks and changelog only. Keep source reference archive intact. Report candidate, actual checks, untested cases, risks and next proposed task. Stop for approval after each package.

## 18 · First actionable task — P0-FOUNDATION-01

Use the copy-ready `prompts/P0-FOUNDATION-01.md` in the creator-authorized private repository. Set up source/build/verification workflow, small neutral fixture, and reconcile supplied documentation with actual repository state. Do not implement possession, combat, custom assets, the visual slice, procedural generation, monetization or multiplayer. If tool access blocks build, preserve source and state exactly what failed. Save a new candidate, report actual paths and Git identifiers, log Studio smoke test pending, and stop for provisional creator review. Do not start P1 automatically.

## 19 · Open decisions and release blockers

The following must be resolved through creator review or tests, not treated as already approved facts: exact NPC damage/infection multipliers and threat behavior; whether emergency recovery charges are limited per run; synchronization earning curve and energy refill; sample acquisition rate and lifetime count semantics; actual research costs, difficulty unlocks and failure RP retention; starting host sidegrades and product prices; exact map dimensions and art/asset rights; mobile active population and performance budgets; split-defense distances, evacuation timing, conversion mapping and penalty magnitude; wave length, solo scaling and endless rules; multiplayer go/no-go criteria. The actual private repository identity, tool availability and Studio access have not been supplied here. Exact art dimensions, palette, lighting, clothing variants, animation choices and quality settings are proposed in the visual specifications, not approved runtime results.

Highest risks: possession continuity and state integrity, NPC distraction balance, procedural navigation, physical mobile performance, asset consistency, scope creep and multiplayer escort/ownership synchronization. Mitigate with P0–P2 approval first, seed diagnostics, bounded content, measured tests, secure server logic and no early public launch. Commercial performance is uncertain; no amount of technical completion guarantees retention or revenue.

## 20 · References and verification notes

This document is based on the creator's LAST HOST discussion and project video references, plus the following official Roblox documentation checked on 23 December 2026 for purchase and rating guidance. Recheck policies and API details when implementing. No hands-on game testing, asset acquisition, source inspection or original video-code reproduction has been performed for this handoff.

- [Developer products](https://create.roblox.com/docs/production/monetization/developer-products) — repeatable products and receipt grants.
- [Passes](https://create.roblox.com/docs/production/monetization/passes) — ownership and pass privileges.
- [MarketplaceService](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService) — purchase APIs and receipt processing.
- [Regional pricing](https://create.roblox.com/docs/production/monetization/regional-pricing) — runtime price display.
- [Paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items) — chance-based purchase restrictions.
- [Content ratings](https://create.roblox.com/docs/production/promotion/content-ratings) — experience content questionnaire.
- [Monetization analytics](https://create.roblox.com/docs/production/analytics/monetization) — live product performance review.

**End of current master handoff. Next action: run P0-FOUNDATION-01 only in the creator-confirmed private repository.**
