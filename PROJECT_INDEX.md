# LAST HOST — Project index
Current design baseline: v1.2 (25 Dec 2026; skill-pack addition). Status: P1 possession, P2 combat, P2 NPC AI and P2 survival BUILD-VERIFIED with simulated tests; everything in-engine STUDIO-PENDING.

| Item | Current state |
|---|---|
| Active task | P2-SURVIVAL-01 complete in cloud; stopped for creator review. No later task authorized |
| Cloud scope | P0–P2 only, one approved package at a time |
| Source repository/branch/commit | `Azamwahab/Last-host` (private), branch `claude/kind-darwin-ps9lxv`, source candidate `b9d6a0d` |
| Place/build artifacts | `build/LastHost.rbxlx` (SHA-256 `83be092054af366429eb9516ddb42fb50d1f825ce4f0d8082dd57034eb2eeac2`) and Studio test place `build/LastHost-Test.rbxlx` (`70674666418bf9572e36e5a71652131075af7f2c105c58afd6f2d8d80abf4511`); ignored by Git, reproducible with `scripts/verify.sh` |
| Accepted implementation baseline | P0 `9ad21f5`, P1 `60c54d2` and `25bc0b2`, P2 combat `0bba519`, P2 AI `23bf14b`, provisionally accepted for cloud work (Studio pending). P2-SURVIVAL not yet accepted |
| Studio | Not available in cloud; engine checks pending |
| Physical device | Redmi Note 12 Pro 4G, no measurements |
| Asset intake | No imported models, textures or sounds. Five Roblox default animation IDs, provisionally retained |
| Next gate | Creator review and Studio run of the P0–P2 checklists. Full P0–P2 engine/visual gate before P3 |

## Authoritative files
| File | Responsibility |
|---|---|
| `LAST_HOST_Master_Handoff.md` | Complete current gameplay, monetization, phase and expansion design |
| `GAME_DESIGN.md` | Confirmed vs proposed decisions and current design boundaries |
| `ART_DIRECTION.md` | Art bible and visual standards |
| `MAP_DESIGN.md` | Test arena, fixed slice, module contract, future city |
| `CHARACTER_ART.md` | R15 humans, infected, skin/animation design |
| `UI_AUDIO_DIRECTION.md` | Camera, interface, controls, VFX, audio |
| `visual_references/README.md` | Reference provenance and images |
| `TECHNICAL_ARCHITECTURE.md` | Contracts and source/build approach |
| `DEVELOPMENT_ROADMAP.md` | Task packages, dependencies, gates |
| `CLAUDE.md`, `CODEX_GUIDELINES.md` | Persistent instructions and prompt workflow |
| `ASSET_MANIFEST.md` | Asset intake and permissions records |
| `ECONOMY.md` | Economy boundaries and master section references |
| `TESTING_GUIDELINES.md`, `PENDING_STUDIO_TESTS.md` | Verification procedure and deferred engine tests |
| `CHANGELOG.md`, `CURRENT_HANDOFF.md` | Current state and meaningful changes |
| `prompts/P0-FOUNDATION-01.md` | Only active implementation prompt |
| `default.project.json`, `src/`, `rokit.toml`, `roblox.yml` | Rojo mapping, Luau source, pinned tools, Selene Roblox definitions |
| `test.project.json`, `src/devtest/` | Studio-only possession test place; not in the main build |
| `tests/`, `scripts/` | Simulated tests, built-file checks, `verify.sh`, `fetch-types.sh` |
| `archive/LAST_HOST_Master_Handoff_v1.0.md` | Unchanged historical baseline; not current operating instructions |

Update actual paths, candidate IDs, status and gate after each task. Do not invent missing details.

## Skills
`SKILLS_GUIDE.md` routes 13 bundled custom skills; `EXTERNAL_SKILLS.md` documents optional uninstalled third-party candidates. `prompts/INSTALL-SKILLS.md` is installation-only. 13 skills installed in the repository and file-verified in P0. No engine test performed.
