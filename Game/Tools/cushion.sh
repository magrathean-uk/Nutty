#!/bin/bash
# The moss tile. $1 is the folder that receives Cushion.ktx.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-cushion.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
clang++ -O3 -std=c++23 Tools/Cushion.cpp -o "$t/cushion"
"$t/cushion" "$t/Cushion.rgba"
magick -size 2048x2048 -depth 8 "rgba:$t/Cushion.rgba" -depth 8 "PNG32:$t/Cushion.png"
[[ -z ${PREVIEW:-} ]] || cp "$t/Cushion.png" "$PREVIEW/"
# Four separate measures, not a colour. Any coarser and its squares show in the edge of the moss.
QUALITY=Highest WEIGHT=Linear Tools/texture.sh 4x4 data "$t/Cushion.png" "$1/Cushion.ktx"
