# LAST HOST — Technical architecture
## Actual structure (P0)
| Source | Place location |
|---|---|
| `src/shared` | ReplicatedStorage/LastHostShared (`Config`, `ConfigValidator`) |
| `src/server` | ServerScriptService/LastHostServer (`Bootstrap`) |
| `src/client` | StarterPlayerScripts/LastHostClient (`Bootstrap`) |
| `src/world/TestFixture.model.json` | Workspace/TestFixture |
| `default.project.json` | Mapping, lighting, StreamingEnabled=false (fixture only; revisit later) |

Other services named below are contracts for later phases and do not exist yet. See master §12.

## Source-controlled workflow
Git source is authoritative. Tool versions are pinned in `rokit.toml` (Rojo 7.8.1, StyLua 2.7.0, Selene 0.33.0, Lune 0.11.2). Build output is ignored and reproduced with `scripts/verify.sh`; commit plus SHA-256 identify a candidate. No publishing. Test in an isolated local copy and reconcile any Studio edits into source before accepting a baseline.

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
