# Current handoff — LAST HOST
25 Dec 2026 (UTC) · v1.2 · P1-HOST-POSSESSION-01 candidate, awaiting creator review.

**Candidate:** `Azamwahab/Last-host`, branch `claude/kind-darwin-ps9lxv`, source commit `f26ce9f`. Baseline: P0 at `9ad21f5`, provisionally accepted by the creator. `main` untouched.

**Contents:** host registry, consciousness records, AI lease contract, two-step possession with rollback, Roblox adapter, client event contract, Studio-only test place. Structure and contracts: `TECHNICAL_ARCHITECTURE.md`.

**Checks passed:** StyLua, Selene with full Roblox definitions, Luau type analysis, 11 config checks, 12 simulated possession tests, two Rojo builds, 129 built-file checks. The tests use an engine double.

**Not verified:** all in-engine behavior, S01–S06. No in-engine possession has been run.

**Known limits:**
- Range uses server-seen positions, but a client simulates its own body and could falsify its position. Movement checks are not implemented.
- When the controlled body dies, control ends and nothing respawns. Emergency transfer is P2-SURVIVAL-01.
- Released bodies stand still until P2-AI-01. Camera and input handling are P1-CONTROL-01.
- Equipment and ammo are stored values only; ammo counts are placeholders.

**Next:** creator runs S01–S06 with the test place and reviews. Proposed next task P1-CONTROL-01, not authorized.

**Cloud gate:** no P3 before actual Studio tests, fixes and creator gameplay/visual approval. No merge or publish without authorization.
