#!/usr/bin/env bash
# Static checks, simulated tests and builds. Tool versions are pinned in rokit.toml.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

stylua --check src tests
selene src

DEFS=.tools/globalTypes.d.luau
if command -v luau-lsp >/dev/null && [ -f "$DEFS" ]; then
	rojo sourcemap test.project.json --include-non-scripts --output build/sourcemap.json
	luau-lsp analyze --platform roblox --sourcemap build/sourcemap.json --definitions "@roblox=$DEFS" --base-luaurc .luaurc src
	echo "type analysis: passed"
else
	echo "type analysis: SKIPPED (needs luau-lsp and scripts/fetch-types.sh)"
fi

lune run tests/config.spec
lune run tests/possession.spec
lune run tests/client.spec
lune run tests/combat.spec
lune run tests/ai.spec
lune run tests/survival.spec
lune run tests/server.spec
rojo build default.project.json --output build/LastHost.rbxlx
rojo build test.project.json --output build/LastHost-Test.rbxlx
lune run tests/build.spec build/LastHost.rbxlx build/LastHost-Test.rbxlx
