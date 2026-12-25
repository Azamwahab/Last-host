# TASK: SETUP-SKILLS-01 — LAST HOST project skills (installation only)

## OBJECTIVE
Install/verify the supplied LAST HOST v1.2 custom skill pack in the creator-approved private repository. No gameplay work.

## BASELINE
Read CLAUDE.md, PROJECT_INDEX.md, CURRENT_HANDOFF.md and SKILLS_GUIDE.md if present. Confirm actual repo and starting commit. If v1.1 or later work already exists, preserve it; merge only missing skill files and relevant new guidance, not older snapshots or status documents. Use supplied ZIP/extracted files if accessible; if missing, report the exact missing input. Do not invent skills or paths.

## IMPLEMENTATION
Ensure all 13 supplied SKILL.md files reside in repository-root `.claude/skills/last-host-*/SKILL.md` (including dot-directory). Add SKILLS_GUIDE.md, EXTERNAL_SKILLS.md and this prompt if missing; integrate concise routing reference in CLAUDE.md. No auto-invocation, global install, executable third-party download or external plugin setup. External candidates are optional; do not install until selected and approved after review. If repository already has differing skill files, preserve them and report conflict for creator review.

## VERIFICATION
Check 13 distinct folder/name pairs, frontmatter, nonempty descriptions, referenced local docs, manual invocation flag, no unexpected scripts/hooks/symlinks and no unrelated changes. Report actual file count, git diff and blockers. Native skill discovery may require new session; distinguish file validation from discovery. Commit only scoped candidate changes on authorized task branch if needed; never force-push or merge.

## DELIVERABLES
Report installed paths, missing/conflicting files, actual checks, commit if created, optional external recommendations and next action. Update relevant project index/current handoff/changelog if installation actually changes repo, preserving implementation status.

## STOP
Do not start P0 or any gameplay task. No publication, spending, credential use or Studio testing. Stop for creator review.
