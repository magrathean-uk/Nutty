#!/bin/bash
# leaf-atlas.sh SOURCE OUT : the leaf textures LeafColour.ktx and LeafRelief.ktx, and shapes.txt, the
# table of outlines that Foliage.swift holds, with outlines.txt, their exact edges for the shadow. SOURCE has leaf-colour.png, leaf-normal.png and leaves.csv.
set -euo pipefail
cd "$(dirname "$0")/.."
src=${1:?the folder of the scanned atlas}
dest=${2:?a folder for the results}
mkdir -p "$dest"
p=$(mktemp -d "${TMPDIR:-/tmp}/leaf-atlas.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
magick "$src/leaf-colour.png" -depth 8 "rgba:$p/colour" &
magick "$src/leaf-normal.png" -depth 8 "rgb:$p/normal" &
clang++ -O2 -std=c++20 Tools/LeafAtlas.cpp -o "$p/atlas" &
wait
"$p/atlas" "$p/colour" "$p/normal" 4096 "$src/leaves.csv" "$p/c" "$p/r" "$dest/outlines.txt" >"$dest/shapes.txt"
# Straight alpha must stay straight, so colour and cover are made smaller apart.
small() {
    magick -size 4096x4096 -depth 8 "rgba:$1" -alpha off -resize "$2x$2" "$p/$3-rgb.png" &
    magick -size 4096x4096 -depth 8 "rgba:$1" -alpha extract -resize "$2x$2" "$p/$3-a.png" &
    wait
    magick "$p/$3-rgb.png" "$p/$3-a.png" -alpha off -compose CopyOpacity -composite "PNG32:$dest/$3.png"
}
small "$p/c" 3072 LeafColour &
small "$p/r" 2048 LeafRelief &
wait
WRAP=Clamp Tools/texture.sh 5x5 cutout "$dest/LeafColour.png" "$dest/LeafColour.ktx" &
WRAP=Clamp Tools/texture.sh 5x5 data "$dest/LeafRelief.png" "$dest/LeafRelief.ktx" &
wait
