#!/usr/bin/env bash
# Exports the HTML5 build and packages it for itch.io (index.html at zip root).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf build/web && mkdir -p build/web
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Web" build/web/index.html
cp assets/fonts/Outfit.ttf build/web/outfit.ttf
cp assets/fonts/OFL.txt build/web/OFL-Outfit.txt
(cd build/web && rm -f ../brink-web.zip && zip -q -r ../brink-web.zip .)
ls -la build/web
echo "zip: build/brink-web.zip ($(du -h build/brink-web.zip | cut -f1))"
