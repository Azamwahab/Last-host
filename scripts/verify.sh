#!/usr/bin/env bash
# Static checks and build. Tool versions are pinned in rokit.toml.
set -euo pipefail
cd "$(dirname "$0")/.."
stylua --check src tests
selene src
lune run tests/config.spec
mkdir -p build
rojo build default.project.json --output build/LastHost.rbxlx
lune run tests/build.spec build/LastHost.rbxlx
