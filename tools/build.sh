#!/usr/bin/env bash
# bash tools/build.sh 0.7.3  ->  Rankle-0.7.3.zip and notes.md (that version's changelog)
set -euo pipefail
cd "$(dirname "$0")/.."
v="$1"
grep -q "^## Version: $v\r\?$" Rankle/Rankle.toc || { echo "Rankle.toc isn't at version $v"; exit 1; }
grep -qF "R.VERSION = \"$v\"" Rankle/Rankle.lua || { echo "Rankle.lua isn't at version $v"; exit 1; }
awk -v h="## $v" '$0 == h || index($0, h " ") == 1 { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md > notes.md
grep -q '[^[:space:]]' notes.md || { echo "CHANGELOG.md has nothing for $v"; exit 1; }
rm -f "Rankle-$v.zip"
zip -qr "Rankle-$v.zip" Rankle
echo "Rankle-$v.zip"
