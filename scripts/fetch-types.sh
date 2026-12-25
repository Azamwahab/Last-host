#!/usr/bin/env bash
# Downloads the pinned Roblox type definitions used by luau-lsp (data only, not executed).
set -euo pipefail
cd "$(dirname "$0")/.."
COMMIT=11cd1681b59ac1638cf46bb78b0dd2764dfb8afc
SHA256=d3134643e2438b5de9302a6e1d51944d3ab7f56e8fdd3d69b7185ccf4cf36a00
FILE=.tools/globalTypes.d.luau
mkdir -p .tools
curl -fsSL -o "$FILE" "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$COMMIT/scripts/globalTypes.None.d.luau"
echo "$SHA256  $FILE" | sha256sum --check --quiet
