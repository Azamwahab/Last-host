# LAST HOST — Project index
Current design baseline: v1.2 (25 Dec 2026; skill-pack addition). Status: **P0–P2 CLOUD IMPLEMENTATION COMPLETE / STUDIO-PENDING.** Simulated tests and builds pass; nothing has been run in Roblox.

| Item | Current state |
|---|---|
| Active task | P2-OPT-PLAN-01 (documentation only) complete; stopped. Next: creator-directed Studio testing and corrections. No P3 task authorized |
| Cloud scope | P0–P2 only, one approved package at a time |
| Source repository/branch/commit | `Azamwahab/Last-host` (private), branch `claude/kind-darwin-ps9lxv`, source candidate `38fe5fe` |
| Place/build artifacts | `build/LastHost.rbxlx` (SHA-256 `1c583bdf547e04f0d0c123ae81dab097dc1165b8795d73cfddbd718bb44cf7a6`), arena test place `build/LastHost-Test.rbxlx` (`98410694adef6d8ce8b71934b04d2046cb28dbd14eae90495af3b88b067d3176`) and city test place `build/LastHost-UrbanTest.rbxlx` (`c0a6bd2e86268683c73bc40a6418e920aca9179e020c17e737cf8946ebde66a9`); ignored by Git, reproducible with `scripts/verify.sh` |
| Accepted implementation baseline | P0 `9ad21f5`, P1 `60c54d2` and `25bc0b2`, P2 combat `0bba519`, P2 AI `23bf14b`, P2 survival `b9d6a0d`, P2 visual `acd7369`, provisionally accepted for cloud work (Studio pending). The current candidate is not yet accepted |
| Studio | Not available in cloud; engine checks pending |
| Physical device | Redmi Note 12 Pro 4G, no measurements |
| Asset intake | No imported models, textures or sounds; shortlist awaits approval in `ASSET_MANIFEST.md`. Five Roblox default animation IDs, provisionally retained |
| Next gate | Studio run of `PENDING_STUDIO_TESTS.md`, A to I. Full P0–P2 engine/visual gate before P3 |

## Authoritative files
| File | Responsibility |
|---|---|
| `LAST_HOST_Master_Handoff.md` | Complete current gameplay, monetization, phase and expansion design |
| `GAME_DESIGN.md` | Confirmed vs proposed decisions and current design boundaries |
| `ART_DIRECTION.md` | Art bible and visual standards |
| `MAP_DESIGN.md` | Test arena, the built city slice and its descriptor, module contract, future city |
| `CHARACTER_ART.md` | R15 humans, infected, skin/animation design |
| `UI_AUDIO_DIRECTION.md` | Camera, interface, controls, VFX, audio |
| `visual_references/README.md` | Reference provenance and images |
| `TECHNICAL_ARCHITECTURE.md` | Contracts and source/build approach |
| `OPTIMIZATION_STRATEGY.md` | Optimization techniques, limits, phases and acceptance rules |
| `DEVELOPMENT_ROADMAP.md` | Task packages, dependencies, gates |
| `CLAUDE.md`, `CODEX_GUIDELINES.md` | Persistent instructions and prompt workflow |
| `ASSET_MANIFEST.md` | Asset intake and permissions records |
| `ECONOMY.md` | Economy boundaries and master section references |
| `TESTING_GUIDELINES.md`, `PENDING_STUDIO_TESTS.md` | Verification procedure and deferred engine tests |
| `CHANGELOG.md`, `CURRENT_HANDOFF.md` | Current state and meaningful changes |
| `prompts/P0-FOUNDATION-01.md` | Only active implementation prompt |
| `default.project.json`, `src/`, `rokit.toml`, `roblox.yml` | Rojo mapping, Luau source, pinned tools, Selene Roblox definitions |
| `test.project.json`, `urban-test.project.json`, `src/devtest/` | Studio-only test places (arena, city); not in the main build |
| `tools/world/`, `kit.project.json` | Map and kit authoring code; the kit on its own |
| `tests/`, `scripts/` | Simulated tests, built-file checks, `verify.sh`, `fetch-types.sh` |
| `archive/LAST_HOST_Master_Handoff_v1.0.md` | Unchanged historical baseline; not current operating instructions |

Update actual paths, candidate IDs, status and gate after each task. Do not invent missing details.

## Skills
`SKILLS_GUIDE.md` routes 13 bundled custom skills; `EXTERNAL_SKILLS.md` documents optional uninstalled third-party candidates. `prompts/INSTALL-SKILLS.md` is installation-only. 13 skills installed in the repository and file-verified in P0. No engine test performed.
