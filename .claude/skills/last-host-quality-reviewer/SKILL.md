---
name: last-host-quality-reviewer
description: "Perform targeted architecture, security, correctness, asset and verification review before candidate acceptance."
disable-model-invocation: true
---

# last-host-quality-reviewer

Apply only within the current creator-authorized task. `CLAUDE.md` and current approved project decisions take precedence. Paths are relative to repository root. No skill grants new permissions.

Read changed diff, task acceptance, `TESTING_GUIDELINES.md` and `PENDING_STUDIO_TESTS.md`; consult only affected contracts. Prioritize blockers: duplicate body/controller, stale async callbacks, client-trust remotes, state resets, data loss (when implemented), invalid asset rights, broken build, blocked navigation or unusable mobile input.
- Review concrete failure paths and direct regressions; avoid broad unrelated audits, new features or style-only rewrites. Check valid/malformed/stale/repeated requests, cleanup and phase isolation as applicable. Fix straightforward issues within authorized scope, rerun affected checks; report unresolved high-risk issues rather than declaring approval.
- Record exact available commands, tool versions, pass/fail and coverage. Separate static/pure logic, build, Studio and physical device checks. No mocks as engine proof, fabricated screenshots, fake hashes or unrun success. If no Studio access, consolidate pending tests without trying repeatedly.
- Confirm actual changed files, candidate commit/build, preserved baseline, relevant doc/index updates. Explicitly state known limitations and next proposed task. Creator decides acceptance; no automatic merge/publish or phase advancement. P3 locked until actual P0–P2 gameplay and visual review.
- For optimization changes, check the acceptance rules in `OPTIMIZATION_STRATEGY.md`: measured bottleneck, comparable before and after, no ownership, combat, navigation or persistence defect.
