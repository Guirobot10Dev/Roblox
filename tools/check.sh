#!/usr/bin/env bash
# Format, type-check, build the place, then run every automated test against the built place.
# Pass a folder to also write scene dumps for tools/cloud/render-dumps.js.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools/bin:$PATH"
stylua src tools
rojo sourcemap default.project.json -o sourcemap.json
if [ -f .tools/roblox.d.luau ]; then
	luau-lsp analyze --sourcemap=sourcemap.json --definitions=@roblox=.tools/roblox.d.luau src
	echo "Types are clean."
else
	echo "Skipped type checking: .tools/roblox.d.luau is missing."
fi
rojo build default.project.json -o BrickWorks.rbxl
if [ $# -gt 0 ]; then mkdir -p "$1"; fi
lune run tools/play BrickWorks.rbxl "$@"
