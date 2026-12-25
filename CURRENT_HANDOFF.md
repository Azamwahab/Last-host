# Current handoff — LAST HOST
25 Dec 2026 (UTC) · v1.2 · P2-SURVIVAL-01 candidate, awaiting creator review.

**Candidate:** `Azamwahab/Last-host`, branch `claude/kind-darwin-ps9lxv`, source commit `b9d6a0d`. Baseline: P2 AI at `b15d518` (source `23bf14b`), provisionally accepted by the creator. `main` untouched.

**Contents:** emergency possession after a host dies, mission failure with statistics, and a restart that replaces the whole session; emergency and failure interface; fixed camera without a host; test-place keys for each case. See `TECHNICAL_ARCHITECTURE.md`; values in `Config.possession`, `Config.run` and `Config.control`.

**Checks passed:** StyLua, Selene, Luau type analysis, 15 config checks, 16 possession, 13 client, 20 combat, 29 AI and 23 survival tests, 6 simulated server scenarios (each with immediate and deferred signals, including 13 restarts in a row), two Rojo builds, 290 built-file checks. All engine behavior is simulated.

**Baseline note:** at `b15d518` the pinned StyLua rejected 29 files, although the previous handoff recorded it as passing. `8caf99d` fixes formatting only; the code tokens are unchanged.

**Not verified:** everything in Studio and on a phone, including real deaths, the emergency camera, character reassignment, restart cleanup and touch use.

**Provisional decisions:**
- 3 s window, 100 studs, line of sight from the place of death; no limit on rescues per run.
- Infected count for a killing blow or at least 25% of their health, dealt in direct control.
- Survival time runs from first control to mission failure, including the final window.
- A host removed without dying (for example out of the world) gives no rescue.
- With several players, only the first can restart, and only when all have failed.
- AI waits until a new run has loaded. Return also restarts.

**Unresolved risks:**
- **Required before public testing:** server-side movement validation. The place of death is read by the server, but a client that fakes its movement can still choose it.
- Never run in the engine across five tasks; defects in rig setup, ownership or movement would affect everything built on them.
- Whether 3 s is enough on a phone, and how long a restart takes while rigs load, are unknown.
- Fight balance is untested. Host bodies pass through each other. Performance budgets are targets, not measurements.

**Next:** creator runs the `PENDING_STUDIO_TESTS.md` checklists. Proposed next task P2-VISUAL-01 (fixed urban slice), not authorized.

**Cloud gate:** no P3 before actual Studio tests, fixes and creator gameplay/visual approval. No merge or publish without authorization.
