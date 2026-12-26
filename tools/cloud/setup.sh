#!/usr/bin/env bash
# Installs the command-line toolchain into .tools/ on x86_64 Linux, without using GitHub releases.
# On your own computer use Rokit instead: `rokit install`.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p .tools/bin .tools/tmp
python3 -m venv .tools/venv
.tools/venv/bin/pip -q install zstandard
.tools/venv/bin/python -I tools/cloud/nixget.py .tools/tmp \
	3ghkwv7xrj65f46ib3m96nhdfvc9xx2i-lune-0.11.0 \
	ir39w294m3ldr7sch9gwrns4jl9fqkji-rojo-7.7.1 \
	dc7qmkpgj6j1pyxbgy0m1s3r9zyf5d99-luau-lsp-1.69.0 \
	g8acb6cb0h5h448adpqwiapmhgb54qgf-stylua-2.7.0
ln -sf /nix/store/3ghkwv7xrj65f46ib3m96nhdfvc9xx2i-lune-0.11.0/bin/lune .tools/bin/
ln -sf /nix/store/ir39w294m3ldr7sch9gwrns4jl9fqkji-rojo-7.7.1/bin/rojo .tools/bin/
ln -sf /nix/store/dc7qmkpgj6j1pyxbgy0m1s3r9zyf5d99-luau-lsp-1.69.0/bin/luau-lsp .tools/bin/
ln -sf /nix/store/g8acb6cb0h5h448adpqwiapmhgb54qgf-stylua-2.7.0/bin/stylua .tools/bin/
npm install --silent --no-save --prefix .tools typescript@5 three@0.170 @rbxts/types@1.0.966
NODE_PATH=.tools/node_modules node tools/cloud/gen-definitions.js .tools/node_modules/@rbxts/types/include/ .tools
echo "Tools ready. Run tools/check.sh"
