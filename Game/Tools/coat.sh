#!/bin/bash
# The hair of the arms: Coat.ktx lies on the skin, Locks.ktx stands out of it. See Tools/Coat.cpp.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
clang++ -O2 -std=c++23 Tools/Coat.cpp -o "$tmp/hair"
"$tmp/hair" "$tmp/coat.rgba" "$tmp/locks.rgba"
magick -size 1024x1536 -depth 8 "rgba:$tmp/coat.rgba" "PNG32:$tmp/coat.png"
magick -size 1024x512 -depth 8 "rgba:$tmp/locks.rgba" "PNG32:$tmp/locks.png"
Tools/texture.sh 4x4 data "$tmp/coat.png" "${1:-Assets}/Coat.ktx"
Tools/texture.sh 4x4 data "$tmp/locks.png" "${1:-Assets}/Locks.ktx"
if [[ -n ${KEEP:-} ]]; then cp "$tmp"/*.png "$KEEP/"; fi
