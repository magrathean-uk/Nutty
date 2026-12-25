#!/bin/bash
# twigs.sh SHEETS OUT : Twigs.ktx and TwigForm.ktx, the fine twigs of bare crowns, from the path traced sheets of
# twigs.py (oak and birch, each bare, with buds and with three depths of snow), and SnowForm.ktx, the crust of snow,
# from Snow014 of ambientCG (CC0). OUT/table.txt goes into Crown.h.
set -euo pipefail
cd "$(dirname "$0")/.."
src=${1:?the folder of the sheets}
dest=${2:?a folder for the results}
mkdir -p "$dest"
p=$(mktemp -d "${TMPDIR:-/tmp}/twigs.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
export MAGICK_THREAD_LIMIT=3
for kind in oak birch; do
  for sheet in bare-colour buds-colour snow1-colour snow2-colour snow3-colour bare-normal snow3-normal; do
    magick "$src/$kind-$sheet.png" -crop 2048x2048 +repage -depth 8 "rgba:$p/$kind-$sheet-%d.rgba"
  done
done
clang++ -O2 -std=c++20 Tools/Twigs.cpp -o "$p/pack"
"$p/pack" "$p" 4096 "$p/look" "$p/form" "$dest/table.txt"
# Cover is not colour: nothing here is premultiplied.
magick -size 4096x4096 -depth 8 "rgba:$p/look" "PNG32:$dest/Twigs.png"
magick -size 4096x4096 -depth 8 "rgba:$p/form" -alpha off -resize 2048x2048 "PNG24:$dest/TwigForm.png"
snow="${SNOW:-/Users/bolyki/dev/source/Nutty/Assets/Snow}/Snow014_4K-PNG.zip"
mkdir "$p/snow"
unzip -qoj "$snow" '*_NormalGL.png' '*_Displacement.png' -d "$p/snow"
magick "$p"/snow/*_NormalGL.png -resize 1024x1024 -depth 8 "$p/n.png"
magick "$p"/snow/*_Displacement.png -colorspace Gray -resize 1024x1024 -normalize -depth 8 "$p/h.png"
magick "$p/n.png" -channel RG -separate "$p/h.png" -combine -depth 8 "PNG24:$dest/SnowForm.png"
WRAP=Clamp Tools/texture.sh 6x6 data "$dest/Twigs.png" "$dest/Twigs.ktx"
WRAP=Clamp Tools/texture.sh 6x6 data "$dest/TwigForm.png" "$dest/TwigForm.ktx"
Tools/texture.sh 6x6 data "$dest/SnowForm.png" "$dest/SnowForm.ktx"
ls -l "$dest"
