# LAST HOST — Technical architecture seed
No source exists in this bundle. Names/layout are proposals; Claude establishes actual minimal structure in P0 and records it. See master §12 for service list and safety contracts.

## Source-controlled workflow
Private creator-approved GitHub repository. Suggested Rojo mapping: `src/shared` → ReplicatedStorage/LastHostShared; `src/server` → ServerScriptService/LastHostServer; `src/client` → StarterPlayer/StarterPlayerScripts/LastHostClient; `src/world` or source-controlled model definitions → Workspace/test fixture. Server-only reusable templates in ServerStorage when needed, not prematurely. `default.project.json` and pinned build tool config, README build commands, ignored generated build output/secrets. Use source model representation Rojo supports; do not invent serialization properties. P0 minimal bootstrap/config and geometry only, no empty service forest. Pin actual compatible versions after verifying availability; if network/tool install blocked, record commands/errors, keep build pending. Build candidate `.rbxlx` when available, store as controlled artifact or reproducible local output rather than committing every binary/large file. Git commit and build identifier distinguish source candidates; preserve prior accepted commits. Record exact SHA only from tools. No publishing. During Studio testing use an isolated local copy; if Studio edits occur, reconcile back into source before accepted baseline; never let a sync overwrite approved work silently.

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
