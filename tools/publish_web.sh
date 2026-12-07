#!/bin/sh
# Builds the browser version (preset "Web" in export_presets.cfg: single-threaded, installable as an
# app) into build/web/ and publishes it to GitHub Pages: https://mik3yd.github.io/stc-zombies/
# The site lives on its own branch, gh-pages, replaced whole each time (one commit, force-pushed),
# so the big .wasm/.pck files never pile up in main's history.
# Usage: sh tools/publish_web.sh [path-to-godot-console-exe]
#        NO_PUSH=1 sh tools/publish_web.sh ...   build only
# Try it locally first: python -m http.server 8765 --directory build/web, then open
# http://localhost:8765/ (a browser only allows the microphone on https or localhost).
G="${1:-godot}"
cd "$(dirname "$0")/.." || exit 1
rm -rf build/web
mkdir -p build/web
"$G" --headless --path . --export-release "Web" build/web/index.html 2>&1 | grep -E "ERROR|DONE \] export"
[ -f build/web/index.wasm ] || { echo "export failed"; exit 1; }
touch build/web/.nojekyll  # serve files as they are (no Jekyll processing)
ls -la build/web
[ -n "$NO_PUSH" ] && exit 0
REMOTE=$(git remote get-url origin)
SHA=$(git rev-parse --short HEAD)
cd build/web || exit 1
rm -rf .git
git init -q -b gh-pages
git add -A
git -c core.autocrlf=false commit -q -m "Web build of $SHA"
git push -f "$REMOTE" gh-pages
rm -rf .git
echo "Published: https://mik3yd.github.io/stc-zombies/ (GitHub takes a minute or two to update it)"
