# LAST HOST — Claude Code Cloud development roadmap
v1.2. P0–P2 implementation on cloud; no automatic approval. Ten combined packages are a planning structure, not a guaranteed number of prompts, elapsed hours or tokens. Combine adjacent tasks only if explicitly approved together and coherent, with checkpoints. Original v1.0 Codex estimates remain historical in master §§14–16.

| Task | Scope | Suggested model / effort | Dependency / acceptance |
|---|---|---|---|
| P0-FOUNDATION-01 | Git/Rojo, minimal config/structure, neutral fixture, docs, build checks | Sonnet / medium | Provisionally accepted `9ad21f5`; Studio pending |
| P1-HOST-01 | Identity, per-body state, registration and ownership contracts | Opus / high | Implemented with P1-POSSESSION-01 in `f26ce9f`; awaiting review, Studio pending |
| P1-POSSESSION-01 | Eligibility, range/LOS, atomic transfer, cooldown, stale callbacks/rollback | Opus / high | Implemented in `f26ce9f`; awaiting review, Studio pending |
| P1-CONTROL-01 | Camera/input/target highlight, mobile selection, R15 controller switching | Sonnet / high | Implemented in `7998a7b`; awaiting review, Studio pending |
| P2-COMBAT-01 | Three representative weapons, server ammo/hit/damage, minimal feedback | Sonnet / medium/high | Implemented in `0bba519`; awaiting review, Studio pending |
| P2-AI-01 | Walker/human AI, distract/retarget, reduced damage, no passive RP | Sonnet / high | Implemented in `23bf14b`; provisionally accepted, Studio pending |
| P2-SURVIVAL-01 | Health/ammo, emergency possession, death/failure and reset rules | Opus / high | Implemented in `b9d6a0d`; provisionally accepted for cloud work, Studio pending |
| P2-VISUAL-01 | Fixed urban slice with enterable landmarks, reusable modules, R15 looks, weapon models, lighting, large infected population | Opus / high | Implemented in `acd7369`; provisionally accepted for continued development, Studio pending. Audio, textures and new animations wait for approved assets |
| P2-PROTOTYPE-01 | Five-minute repeatable encounter, integration and cleanup | Sonnet / high | Implemented with P2-REVIEW-01 in `38fe5fe`; cloud verified, Studio pending |
| P2-REVIEW-01 | Focused ownership/security/integration review, build, test checklist | Opus / high | Done with P2-PROTOTYPE-01 in `38fe5fe` as P2-PROTOTYPE-REVIEW-01; candidate ready for Studio |

Potential combination: HOST+POSSESSION if approved as one package and clear checkpoints; VISUAL+PROTOTYPE if asset availability and geometry scope permit. Do not combine unrelated risky work merely to reduce prompt count. Use Sonnet default where adequate; Opus for hard architecture and critical fixes. Current available model/effort names depend on account; no fixed version or quota assumption. Additional fixes are normal. No elapsed-time estimate until actual usage measured.

## Status / gates
**P0–P2: CLOUD IMPLEMENTATION COMPLETE / STUDIO-PENDING.** Not gameplay-verified and not creator-approved. Next is creator-directed Roblox Studio testing with `PENDING_STUDIO_TESTS.md` and the corrections it calls for; P3 stays locked. Server-side movement validation is required before any public testing (P9 at the latest). Each package: implemented → static/build checked where possible → STUDIO-PENDING → provisional creator source acceptance. If critical known source issue, fix before dependents. After P2, run deferred Studio checks in dependency order P0 smoke → P1 ownership/camera → P2 combat/AI/visuals → mobile/cleanup; fix blockers, verify changed behavior, creator approves gameplay AND visuals. Actual device performance can remain explicit pending only if creator approves a prototype-specific exception; P9 release gate still requires device evidence. Do not unlock P3 with a build alone.

**The five-minute Survive the Outbreak encounter is a P2 prototype test scenario, not the game.** P5 builds the original mission-based Outbreak with exploration, possession, combat, research samples, objectives and extraction.

## Optimization by stage
Approach, limits and acceptance rules: `OPTIMIZATION_STRATEGY.md` (letters are its sections). It adds no gameplay scope and opens no phase; every gate above still applies.

| Stage | Optimization work |
|---|---|
| Prototype verification (now) | Runtime baselines (E); fix engine defects first; profile effects, animation, AI, physics; bounded pooling (B) and targeted camera fixes (H) only where justified; check shadows (G) |
| P3 | Streaming architecture, population sectors, shared navigation routes, persistent city state, distant population and rendering (A, C, E) |
| P4 | Reusable optimized environment meshes, PBR material library, shared textures and atlases, selective shadows, environment LOD (D, E, F, G) |
| P5 | Original mission-based gameplay and extraction, environmental challenges (I) |
| P7 | Camera quality, animation, visual feedback, accessibility (H) |
| P9 | Device profiling, large-horde stress tests, final optimization |

## Later phases (locked)
Provisional population targets for P3 and P4, not measured capacity: about 150–250 infected in the generated city, and major hordes of 40–80.

| Phase | Scope |
|---|---|
| P3 | Seeded generator, graph/physical navigation, fallback, diagnostics |
| P4 | Reusable city module library, licensed assets, detailed environments |
| P5 | Original mission-based Outbreak and extraction, environmental challenges, infection, mutant sync/energy, boss and expanded content |
| P6 | Lab, permanent research, samples, profile saving |
| P7 | UI/game feel, tutorial, accessibility, mobile refinement |
| P8 | Economy and eight draft guaranteed SKUs; policy/receipt verification |
| P9 | Optimization, representative seeds, private testing, physical device |
| P10 | Release preparation, soft launch, analytics, explicit publication approval |
| M1–M7 | Conditional Last Stand only after launch demand/stability/budget approval; full details master §16 |

Skill routing: see `SKILLS_GUIDE.md`; optional setup is documentation-only and does not count as a gameplay phase.
