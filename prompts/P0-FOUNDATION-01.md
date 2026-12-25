# TASK: P0-FOUNDATION-01 — LAST HOST cloud foundation
Recommended: available Claude Sonnet, medium effort. Copy the prompt below into the creator-approved private LAST HOST repository session. Do not run future tasks.

## OBJECTIVE
Establish a recoverable, minimal file-based Roblox foundation, reproducible Rojo build if cloud tooling permits, and neutral test fixture. Foundation only; no gameplay implementation.

## BASELINE
Read `CLAUDE.md`, `PROJECT_INDEX.md`, `CURRENT_HANDOFF.md`, and full `LAST_HOST_Master_Handoff.md` once. Review relevant architecture, art/map and testing specs. These docs are pre-production seeds; no code/place expected. Verify authorized repo and starting Git commit; preserve existing files/history. If repository authorization unclear, stop before writing.

## IMPLEMENTATION
- Set up minimal modular Luau shared/server/client source, central foundation config, Rojo project mapping, pinned compatible toolchain/build instructions and ignore generated output/secrets. Avoid empty future services and dependencies. Document actual chosen structure and versioning. Use available tooling; if installation/build blocked, preserve source and report.
- Create source-controlled small neutral arena per MAP_DESIGN §2: safe spawn, open movement, wall/corner/cover, named future host/enemy/LOS markers, basic lighting. No live NPCs, combat or possession. P2 visual slice is deferred.
- Retain existing current master and original archive. Reconcile index/handoff/architecture/guidelines/testing/asset records with actual setup; do not duplicate all specs. Record confirmed vs proposed values, R15 policy, visual direction, isolated test data and deferred Studio checks.

## CONSTRAINTS
No P1/P2 implementation, full city, assets imports, purchases, live data, publishing, multiplayer, unrelated edits, unknown plugins, force push or unauthorized merge. Use one coherent task; avoid unnecessary agents, broad repeated scans or tests. Preserve accepted baseline; no invented evidence.

## VERIFICATION
Validate source/project structure and config; run available targeted static checks and Rojo build, report actual commands/version/results and artifact path or blocker. Check recoverable Git state. Studio unavailable: mark spawn/movement/camera/visual/physics smoke checks STUDIO-PENDING, never claim passed. No physical FPS claim.

## DELIVERABLES
Save candidate on task branch/commit using actual Git state; provide actual paths/commit/build, concise changed-file summary, checks and blockers. Update PROJECT_INDEX, CURRENT_HANDOFF, CHANGELOG, PENDING_STUDIO_TESTS and directly affected docs. Report next proposed P1-HOST-01 only.

## STOP
Stop after P0-FOUNDATION-01 for provisional creator review. Do not start another task, merge or publish. P3 remains locked until P0–P2 Studio verification and creator approval.

Skill routing: apply `last-host-development-manager` and, if useful, foundation-only `last-host-quality-reviewer` using `SKILLS_GUIDE.md`. Do not install optional third-party skills during P0. This note does not authorize further work.
