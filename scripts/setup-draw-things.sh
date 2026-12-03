#!/bin/bash
# Install the independent GPLv3 inference engine outside the application bundle.
set -euo pipefail
version="v26.1128.0"
engine_dir="$HOME/Library/Application Support/Stud0Gen/Engines"
mkdir -p "$engine_dir"
partial="$engine_dir/draw-things-cli.download"
trap 'rm -f "$partial"' EXIT
curl --fail --location --retry 3 "https://github.com/drawthingsai/draw-things-community/releases/download/$version/draw-things-cli" --output "$partial"
# Digest is pinned to the official release asset inspected for this integration.
echo "6e29cdde08ccd07d29b429caf09d5178a5b3d4db30253a680c74ba95f76cc2b3  $partial" | shasum -a 256 --check
chmod 755 "$partial"
mv "$partial" "$engine_dir/draw-things-cli"
"$engine_dir/draw-things-cli" --version
