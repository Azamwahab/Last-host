# LAST HOST — Skill routing and installation (v1.2)

The 13 project skills are original Markdown reference instructions, not executable plugins. They are in `.claude/skills/<name>/SKILL.md`, with explicit invocation enabled and automatic invocation disabled to limit context overhead. In Claude Code use `/last-host-<name>` if available, or instruct Claude to read the corresponding SKILL.md within the authorized task. Read only the applicable references. Skills do not override creator approval, current design, phase boundaries or safety. No extra agents required.

| Authorized task | Primary skills (prefix `last-host-`) | Add only if relevant |
|---|---|---|
| P0-FOUNDATION-01 | development-manager | quality-reviewer (foundation checks only) |
| P1-HOST-01 | possession-engineer | quality-reviewer |
| P1-POSSESSION-01 | possession-engineer | quality-reviewer |
| P1-CONTROL-01 | possession-engineer, ui-designer | game-feel |
| P2-COMBAT-01 | combat-designer | game-feel, quality-reviewer |
| P2-AI-01 | npc-engineer | mobile-optimizer |
| P2-SURVIVAL-01 | possession-engineer | quality-reviewer |
| P2-VISUAL-01 | art-director, environment-builder, r15-character-designer | asset-curator, mobile-optimizer, game-feel |
| P2-PROTOTYPE-01 | game-feel, quality-reviewer | relevant changed domain only |
| P2-REVIEW-01 | quality-reviewer | possession-engineer, mobile-optimizer if needed |
| P3 (locked) | procedural-city | environment-builder, mobile-optimizer |

All tasks follow CLAUDE.md's persistent rules. Do not load the management skill on every task if the persistent rules suffice. The external guide is optional, not an installation mandate. Prefer official Roblox docs for current API details. Store vetted skills in Git so cloud sessions can find them; do not depend on personal/global installations. Reopen session if newly committed skills are not discovered. No skill establishes Studio access or validates visuals.

**Installed and file-verified 2026-12-25:** 13 folder/name pairs, descriptions, manual-invocation flag, no extra files, symlinks or executables, referenced documents present. Native slash-command discovery not yet checked.

See `prompts/INSTALL-SKILLS.md` for installation-only task, `EXTERNAL_SKILLS.md` for optional candidates. Installation is separate from implementation and may be combined with P0 only when explicitly requested by the creator.
