# LAST HOST — Claude Code Cloud pre-production pack
**v1.2 · 25 December 2026**

This is a complete planning/reference package, not a Roblox place or playable game. It preserves original gameplay and future roadmap while updating workflow and art direction from the latest creator discussion.

## Start from phone
1. Create/choose a private GitHub repository for LAST HOST. Confirm it is the dedicated project; never use another game's repo.
2. Extract this ZIP and add the contents of the `LAST_HOST` folder to repository root (not the ZIP itself). Preserve any existing files; do not overwrite accepted work. Keep supplied reference frames private, for design reference only, not in the built game.
3. Confirm `.claude/skills/` was uploaded too (hidden folder). Use `prompts/INSTALL-SKILLS.md` for installation-only verification; see `SKILLS_GUIDE.md`. External skills are optional and not installed.
4. Open Claude Code Cloud, select the repository, choose available Sonnet with medium effort if selectable. If the cloud interface differs use its supported model selector; no exact version assumption.
5. Paste `prompts/P0-FOUNDATION-01.md` from TASK through STOP (or ask Claude to execute that exact file). Claude reads `CLAUDE.md` and current master once; subsequent prompts use task-relevant docs.
6. Review actual implementation/build/commit report; send it to the project discussion for next task approval. Do not merge/publish or automatically proceed. If cloud tooling is unavailable, record blocker and keep code recoverable.

## Reading order
`PROJECT_INDEX.md` → `CURRENT_HANDOFF.md` → full `LAST_HOST_Master_Handoff.md` once → relevant art/technical/testing files. For visuals use `ART_DIRECTION.md`, `MAP_DESIGN.md`, `CHARACTER_ART.md`, `UI_AUDIO_DIRECTION.md` and `visual_references/README.md`. Reference sheets are schematic, not finished game art, textures, or screenshots of LAST HOST. Actual Studio review required.

The exact original master Markdown is in `archive/`. Original PDF and large source videos are not duplicated in this ZIP (the current master supersedes PDF; selected frames included for compact reference). All numerical visual and balance targets are proposals unless explicitly marked confirmed. No implementation or game tests have started.
