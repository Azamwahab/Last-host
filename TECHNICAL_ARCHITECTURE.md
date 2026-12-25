# LAST HOST — Technical architecture
## Actual structure
| Source | Role |
|---|---|
| `src/shared` | `Config`, `ConfigValidator`, `PossessionProtocol`, `CombatProtocol` (network contracts) |
| `src/server/Core` | Pure logic without Roblox APIs: `HostRegistry`, `Consciousness`, `AIHandoff`, `PossessionService`, `CombatService`, `DamageRules`, `Vitals`, `RigLookup` |
| `src/server/Core/AI` | Pure NPC logic: `Director`, `HumanBrain`, `WalkerBrain`, `Navigator`, `Vec`, `Types` |
| `src/server/Engine` | `RobloxBodies`, `RobloxCombat`, `RobloxAI` (engine adapters), `HostFactory` (R15 rigs) |
| `src/server/GameSession`, `Encounter`, `Bootstrap` | One session per server, its live arena encounter and player joins |
| `src/client/Core` | Pure client logic: `PossessionClient`, `CombatClient`, `Targeting`, `CameraTransition`, `HudModel`, `Layout`, `Locomotion`, `Recoil`, `AssetBudget`, `NpcPresentation` |
| `src/client/View` | Roblox adapters: `CameraController`, `Highlights`, `Hud`, `Input`, `Movement`, `CombatEffects`, `NpcView` |
| `src/client/Bootstrap`, `ControllerHandle` | One controller per client; default Roblox movement and camera outside transfers |
| `src/character/Health` | Empty script that replaces default health regeneration |
| `src/world/TestFixture.model.json` | Workspace/TestFixture |
| `src/devtest` | Studio-only test bench, mapped only by `test.project.json` |

Two Rojo projects share the source: `default.project.json` (main) and `test.project.json` (main plus test bench). Keep their common settings identical. Services listed below but not above do not exist yet.

## Ownership model
- **Identity:** body `<session>:B<n>`, consciousness `<session>:C<n>`, transfer `<session>:T<n>`. Never reused within a session.
- **Body state:** health, max health, infection, equipment, equipped weapon, magazine, reserve, reload and fire cadence live on the body. Infected are bodies too, with `possessable = false`. Session resources, progression and cooldown live on the consciousness. A transfer copies neither.
- **Controllers:** `AI → Player | Unavailable`, `Player → AI | Unavailable`, `Unavailable → AI` only when the reason is `Disabled`. Every change raises the body's generation.
- **AI leases:** AI may act only while its lease is current. A lease is valid for one generation, so delayed callbacks cannot move a possessed body.

## Transfer sequence
1. `begin`: rate limit → payload shape → request ID → session → no pending transfer → eligibility. Creates a pending transfer that expires after 3 s.
2. `commit`: consumes the pending transfer once, repeats all eligibility checks and compares generations.
3. Without yielding: stop target AI → swap ownership → engine attach/detach. An engine step that yields counts as a failure.
4. Success starts the cooldown and gives the old body to AI. Failure restores the original body. If that also fails, the consciousness becomes `Faulted` and cannot transfer.

`request` runs both steps back to back today. P1-CONTROL-01 can place a transition or streaming wait between them.

## Client contract and controller
Defined in `src/shared/PossessionProtocol.luau`. Three remotes: `RequestPossession`, `QueryPossession` (`Sync`, `Targets`; separate rate limit) and `PossessionEvent`.
- Control events raise `revision`; `Snapshot` and `Targets` do not. Each event carries phase, controlled body summary and cooldown, so the newest one is sufficient.
- The client syncs on start, while it has no body, after a timeout, a revision gap or a stale-sequence rejection, and when its character differs from the confirmed body for 1.5 s.
- `Targets` is a server dry run of the same checks; the client only filters it by camera visibility and orders it by aim. The request is validated again.
- One request in flight; a 3 s timeout releases input. `ControllerHandle` shares the single request sequence with the Studio test keys.
- Camera: hold on request, blend on confirmation, restore on rejection, timeout or missing rig. No body is moved for it.

## Combat
- **Request:** `RequestCombat` carries `requestId`, session, body, controller generation, action (`Fire`, `Reload`, `Equip`), weapon and, for fire, an aim point. No damage or hit is accepted from a client. Separate sequence and rate limit from possession.
- **Checks:** sender's consciousness is `Active` with no pending transfer; body and generation match; alive; weapon equipped; no reload; cadence; ammunition; finite aim.
- **Shot:** origin is 1.5 studs above the server-observed root; spread is rolled on the server; hit results are validated against the registry; pellet damage is summed per body.
- **Health:** `Vitals` is the only pathway. The registry is authoritative and the Humanoid mirrors it; losses reported by the engine (reset, fall) enter the same pathway and gains are overwritten.
- **Multipliers:** `DamageRules` reads each controller at the moment of damage.
- **Reload:** stored on the body with the controller generation; a reload from an earlier generation is discarded without loading.
- **AI:** `fireAsAI`, `reloadAsAI` and `meleeAsAI` require a current `AIHandoff` lease. P2-AI-01 will call them.
- **State updates:** every reply carries the body's combat state; changes made by others are sent at most once per 0.1 s. Clients keep the highest `version` for the current body and generation.
- **Client:** one combat controller, suppressed while targeting, transferring or without a confirmed character. It predicts only the magazine count.

## NPC AI
- **Driver:** `Director` is the `AIHandoff` driver. An agent exists only while its body holds a current lease; `stop` halts movement and clears its attack and route at once. `GameSession.spawnHost` grants the lease last, after rig, attributes, collision group, weapon, physics owner and signals.
- **Scheduling:** one loop every 0.1 s. Decisions every 0.4 s, at most 6 per update, longest-waiting first. Agents farther than 150 studs from every player think every 2 s and do not move unless recently hurt. A failing agent is logged and skipped.
- **Navigation:** `Navigator` walks straight when a swept box is clear, otherwise requests a path (3 running, 2 new per update). Every new or cancelled route has a new token; a result also needs a current lease. Replans on a goal moved 8 studs or no progress; gives up after 3 failures and ignores that target for 6 s.
- **Walkers:** score visible humans, attackers and gunfire by distance, recent damage and noise; switch only for a 25% better score. Player and AI humans are scored alike. Bites go through `meleeAsAI`, which rechecks target, range, sight, reach and cadence.
- **Survivors:** use `fireAsAI`, `reloadAsAI` and `equipAsAI` with the body's own ammunition; fire only when the first thing hit would be the target.
- **Crowds:** collision group `LastHostHosts` does not collide with itself; steering pushes agents apart.
- **Cleanup:** dead bodies leave after 20 s or beyond 10, except a player's character.
- **Client:** the server sets `AIControlled` and `AIPhase` attributes. `NpcView` animates up to 20 nearby AI rigs, never the player's character, and shows the wind-up. `NpcShot` events carry presentation only, at most 20 a second.

## Failure handling
Each engine call in a rollback runs independently. If the source cannot be restored, nobody controls anything (`Faulted`, character cleared) and `reconcile()` retries up to three times. A body whose physics cannot be returned to the server is disabled until a retry succeeds.

## Required before public testing
Server-side movement validation (speed, teleport, noclip) for client-owned bodies, so range and line of sight cannot be beaten with a faked position. Not implemented.

## Engine facts used
Source: Roblox `creator-docs` at `83b1fed`, read 2026-12-25. Behavior in a running game is unverified.
- `Player.Character` can be assigned and `CharacterAdded` fires soon after.
- `Workspace.PlayerCharacterDestroyBehavior` can destroy a replaced character and scripts cannot change it, so both projects set `Disabled`. **Without this, possession could delete the old body.**
- `Players.CharacterAutoLoads` is off, because an automatic respawn would create a new body.
- A default script regenerates health unless a `Script` named `Health` is in `StarterCharacterScripts`.
- Server-assigned rigs are not expected to get the default `Animate` script, so the client plays the movement clips (unverified).
- `CreateHumanoidModelFromDescriptionAsync` takes an explicit R15 rig type, so rigs do not depend on avatar settings.
- `SetNetworkOwner` covers the connected assembly and fails on anchored parts. AI bodies are set to the server explicitly, because the engine otherwise assigns nearby parts to clients.

## Source-controlled workflow
Git source is authoritative. Tool versions are pinned in `rokit.toml` (Rojo 7.8.1, StyLua 2.7.0, Selene 0.33.0, Lune 0.11.2, luau-lsp 1.71.0). Build output is ignored and reproduced with `scripts/verify.sh`; commit plus SHA-256 identify a candidate. No publishing. Test in an isolated local copy and reconcile any Studio edits into source before accepting a baseline.

## Key contracts (implement at assigned phase)
| Domain | Invariant |
|---|---|
| Consciousness/Host | Stable player/session identity separate from physical `BodyId`, rig, HP, ammo, equipment, infection, appearance; controller exclusive |
| Possession | Server checks source/target/session, alive/unoccupied/class/range/LOS; revalidate at commit, unique transaction ID, no yielding race between ownership checks and commit; rollback or recover on failure |
| Controller | Exactly one active controlled body, prior host AI resumes once, stale callbacks invalidated by generation/session token; never clone to transfer |
| Client | Input and presentation only; camera follows confirmed ownership, handles blocked/timeout response and streaming; never trusts client damage/target eligibility |
| Combat | Server validates weapon, ammo, fire cadence, plausible hit, ownership; damage multipliers from shared server config based on current controller |
| NPC AI | Lightweight state machines, budgeted/staggered decisions, target/replan only when appropriate, old controller callbacks invalidated; no passive kill research |
| Infection/mutations | P5: once-only conversion, preserved identity, gates for researched + sync + energy + target state; no paid bypass |
| City/session | P3/P5: deterministic seed/version, generate once, graph+physical checks, bounded retry/fallback, state not tied to streamed instances, session cleanup |
| Data/economy | P6/P8: versioned safe profiles, durable idempotent settlements/receipts, failed load not replaced with default, local test separation |
| Multiplayer | Future only, preserve per-session/per-player identity now without matchmaking or premature replication framework |

Use typed/structured modules where practical, centralized data-driven draft values, no global single-player singleton assumptions, bounded server remote rates and inputs, explicit lifecycle states, cleanup listeners/tasks. Pure logic tests should be independent from Roblox objects where possible; do not fake engine service behavior as proof. Engine-specific APIs and supported properties must be verified against current Roblox docs when implementing; no API calls or live service checks in docs seed.
