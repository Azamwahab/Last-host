#!/usr/bin/env bash
# Static checks, simulated tests and builds. Tool versions are pinned in rokit.toml.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

stylua --check src tests tools
selene src
lune run tools/world/generate --check

DEFS=.tools/globalTypes.d.luau
if command -v luau-lsp >/dev/null && [ -f "$DEFS" ]; then
	rojo sourcemap test.project.json --include-non-scripts --output build/sourcemap.json
	luau-lsp analyze --platform roblox --sourcemap build/sourcemap.json --definitions "@roblox=$DEFS" --base-luaurc .luaurc src
	echo "type analysis: passed"
else
	echo "type analysis: SKIPPED (needs luau-lsp and scripts/fetch-types.sh)"
fi

rojo build default.project.json --output build/LastHost.rbxlx
rojo build test.project.json --output build/LastHost-Test.rbxlx
rojo build urban-test.project.json --output build/LastHost-UrbanTest.rbxlx

# The specs do not depend on each other.
specs=(config mission prototype possession client combat ai survival population appearance environment server city build)
pids=()
for spec in "${specs[@]}"; do
	lune run "tests/$spec.spec" >"build/$spec.log" 2>&1 &
	pids+=($!)
done
failed=0
for index in "${!specs[@]}"; do
	wait "${pids[$index]}" || failed=1
	cat "build/${specs[$index]}.log"
done
exit $failed
