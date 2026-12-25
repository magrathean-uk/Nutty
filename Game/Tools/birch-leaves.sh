#!/bin/bash
# birch-leaves.sh OUT : BirchColour.ktx and BirchRelief.ktx, the leaves of the birch in the layout of LeafColour.ktx,
# with shapes.txt and outlines.txt for the table in Birch.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${1:?a folder for the results}
mkdir -p "$dest"
src="${LEAF_SOURCES:-../Assets/Leaves}/LeafSet014_2K-PNG.zip"
p=$(mktemp -d "${TMPDIR:-/tmp}/birch-leaves.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
export MAGICK_THREAD_LIMIT=3
unzip -qoj "$src" '*_Color.png' '*_Opacity.png' -d "$p"
magick "$p"/*_Color.png \( "$p"/*_Opacity.png -colorspace Gray -alpha off \) -alpha off -compose CopyOpacity -composite -depth 8 "rgba:$p/scan" &
clang++ -O2 -std=c++20 Tools/BirchLeaves.cpp -o "$p/draw" &
clang++ -O2 -std=c++20 Tools/LeafAtlas.cpp -o "$p/atlas" &
wait
"$p/draw" "$p/scan" 2048 "$p/colour" "$p/normal" "$p/leaves.csv"
"$p/atlas" "$p/colour" "$p/normal" 4096 "$p/leaves.csv" "$p/c" "$p/r" "$dest/outlines.txt" >"$dest/shapes.txt"
# Straight alpha must stay straight, so colour and cover are made smaller apart.
small() {
    magick -size 4096x4096 -depth 8 "rgba:$1" -alpha off -resize "$2x$2" "$p/$3-rgb.png" &
    magick -size 4096x4096 -depth 8 "rgba:$1" -alpha extract -resize "$2x$2" "$p/$3-a.png" &
    wait
    magick "$p/$3-rgb.png" "$p/$3-a.png" -alpha off -compose CopyOpacity -composite "PNG32:$dest/$3.png"
}
# Half as long as an oak leaf, so half the points show it as finely.
small "$p/c" 2048 BirchColour &
small "$p/r" 1536 BirchRelief &
wait
WRAP=Clamp Tools/texture.sh 5x5 cutout "$dest/BirchColour.png" "$dest/BirchColour.ktx" &
WRAP=Clamp Tools/texture.sh 5x5 data "$dest/BirchRelief.png" "$dest/BirchRelief.ktx" &
wait
