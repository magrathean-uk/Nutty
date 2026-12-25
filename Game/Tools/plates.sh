#!/bin/bash
# The dense bark near the eye. $1 is the folder that receives Plates.ktx and Form.ktx.
# KEEP names a folder where the sources, once unpacked, stay for the next go.
set -euo pipefail
cd "$(dirname "$0")/.."
export MAGICK_THREAD_LIMIT=3
src="${OAK_SOURCES:-../Assets/Oak}"
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-plates.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
keep="${KEEP:-$t}"
mkdir -p "$keep"
if [[ ! -s $keep/plate-disp.gray ]]; then
  cut=(-crop 4096x4736+0+1500 +repage -depth 16 -endian LSB)
  magick "$src/jolcham_oak_bark_01_diff_4k.png" "${cut[@]}" "rgb:$keep/face-diff.rgb" &
  magick "$src/jolcham_oak_bark_01_disp_4k.png" "${cut[@]}" "gray:$keep/face-disp.gray" &
  for m in Color Displacement; do unzip -qoj "$src/Bark012_2K-PNG.zip" "Bark012_2K-PNG_$m.png" -d "$t"; done
  magick "$t/Bark012_2K-PNG_Color.png" -depth 16 -endian LSB "rgb:$keep/plate-diff.rgb"
  wait
  magick "$t/Bark012_2K-PNG_Displacement.png" -depth 16 -endian LSB "gray:$keep/plate-disp.gray"
fi
clang++ -O3 -std=c++23 Tools/Plates.cpp -o "$t/plates"
"$t/plates" "$keep" "$t"
for n in Plates Form; do
  magick -size 4096x4096 -depth 8 "rgba:$t/$n.rgba" -depth 8 "PNG32:$t/$n.png" &
done
wait
[[ -z ${PREVIEW:-} ]] || cp "$t/"{Plates,Form}.png "$PREVIEW/"
QUALITY=Highest Tools/texture.sh 6x6 cutout "$t/Plates.png" "$1/Plates.ktx" &
# Each channel here is a measure of its own. Weighed as a colour, the height would fall into squares.
QUALITY=Highest WEIGHT=Linear Tools/texture.sh 6x6 data "$t/Form.png" "$1/Form.ktx" &
wait
ls -la "$1/Plates.ktx" "$1/Form.ktx"
