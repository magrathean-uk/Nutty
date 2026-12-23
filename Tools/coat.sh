#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
clang++ -O2 -std=c++23 Tools/Coat.cpp -o "$tmp/hair"
"$tmp/hair" "$tmp/coat.rgb"
magick -size 1024x1536 -depth 8 "rgb:$tmp/coat.rgb" "PNG24:$tmp/coat.png"
Tools/texture.sh 4x4 data "$tmp/coat.png" "${1:-Assets}/Coat.ktx"
