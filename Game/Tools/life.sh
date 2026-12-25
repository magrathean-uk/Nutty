#!/bin/bash
# life.sh OUT : draws the leaves of ivy and polypody and packs them as LifeColour.ktx and LifeRelief.ktx.
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${1:?a folder for the results}
mkdir -p "$dest"
p=$(mktemp -d "${TMPDIR:-/tmp}/life.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
clang++ -O2 -std=c++20 Tools/LifeAtlas.cpp -o "$p/atlas"
"$p/atlas" "$p/c" "$p/r"
magick -size 2048x2048 -depth 8 "rgba:$p/c" "PNG32:$dest/LifeColour.png" &
magick -size 2048x2048 -depth 8 "rgba:$p/r" "PNG32:$dest/LifeRelief.png" &
wait
[[ ${PACK:-1} == 1 ]] || exit 0
WRAP=Clamp Tools/texture.sh 5x5 cutout "$dest/LifeColour.png" "$dest/LifeColour.ktx"
WRAP=Clamp Tools/texture.sh 6x6 data "$dest/LifeRelief.png" "$dest/LifeRelief.ktx"
