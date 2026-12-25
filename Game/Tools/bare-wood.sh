#!/bin/bash
# The bare wood of a lightning scar. $1 is the folder that receives BareWood.ktx.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-bare.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
clang++ -O3 -std=c++23 Tools/BareWood.cpp -o "$t/bare"
"$t/bare" "$t/BareWood.rgba"
magick -size 2048x4096 -depth 8 "rgba:$t/BareWood.rgba" -depth 8 "PNG32:$t/BareWood.png"
[[ -z ${PREVIEW:-} ]] || cp "$t/BareWood.png" "$PREVIEW/"
# Four separate measures, not a colour.
QUALITY="${QUALITY:-Highest}" WEIGHT=Linear Tools/texture.sh 6x6 data "$t/BareWood.png" "$1/BareWood.ktx"
