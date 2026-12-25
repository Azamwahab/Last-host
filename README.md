# LAST HOST

Roblox zombie possession roguelite. *Your body is disposable. Your consciousness isn't.*

**Status:** P0 foundation only (no gameplay). Current state: `CURRENT_HANDOFF.md`; document map: `PROJECT_INDEX.md`.

## Build and check
Install the versions in `rokit.toml` with [Rokit](https://github.com/rojo-rbx/rokit) (`rokit install`), or with Cargo:

```
cargo install rojo@7.8.1 stylua@2.7.0 selene@0.33.0 lune@0.11.2 --locked
```

Then run `./scripts/verify.sh`. It writes `build/LastHost.rbxlx`. To build only:

```
rojo build default.project.json -o build/LastHost.rbxlx
```

Studio test steps are in `PENDING_STUDIO_TESTS.md`. Do not publish from the test build.

## Rules
Work follows `CLAUDE.md`: one approved task at a time, P3 locked until Studio verification and creator approval. Keep this repository private; the reference frames are for design only.
