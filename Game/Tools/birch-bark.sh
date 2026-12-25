#!/bin/bash
# The bark of the birch. $1 is the folder that receives BirchPaper.ktx, BirchForm.ktx and BirchMarks.ktx.
# KEEP names a folder where the piece of the scan, once unpacked, stays for the next go. PREVIEW=1 stops at the PNGs.
# CHERRY=1 makes only CherrySkin.ktx, the bark of the wild cherry on the form of the birch.
set -euo pipefail
cd "$(dirname "$0")/.."
export MAGICK_THREAD_LIMIT=4
src="${BIRCH_SOURCES:-../Assets/Birch/sakura_bark/textures}"
mkdir -p "$1"
t=$(mktemp -d "${TMPDIR:-/tmp}/birch-bark.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
keep="${KEEP:-$t}"
mkdir -p "$keep"
if [[ ! -s $keep/slopes.rgb ]]; then
  cut=(-crop 4736x4736+2700+1200 +repage -depth 8)
  magick "$src/sakura_bark_diff_8k.jpg" "${cut[@]}" "rgb:$keep/scan.rgb" &
  magick "$src/sakura_bark_nor_gl_8k.jpg" "${cut[@]}" "rgb:$keep/slopes.rgb" &
  wait
fi
clang++ -O3 -std=c++23 Tools/BirchBark.cpp -o "$t/bark"
"$t/bark" "$keep/scan.rgb" "$keep/slopes.rgb" "$t"
if [[ -n ${CHERRY:-} ]]; then
  magick -size 4096x4096 -depth 8 "rgba:$t/CherrySkin.rgba" -filter Box -resize 50% -define png:compression-level=1 "PNG32:$t/CherrySkin.png"
  [[ -z ${KEEP:-} ]] || cp "$t/CherrySkin.png" "$keep/"
  QUALITY="${QUALITY:-Highest}" Tools/texture.sh 6x6 cutout "$t/CherrySkin.png" "$1/CherrySkin.ktx"
  exit
fi
magick -size 4096x4096 -depth 8 "rgba:$t/BirchPaper.rgba" -define png:compression-level=1 "PNG32:$t/BirchPaper.png" &
magick -size 4096x4096 -depth 8 "rgba:$t/BirchForm.rgba" -define png:compression-level=1 "PNG32:$t/BirchForm.png" &
magick -size 1024x6144 -depth 8 "rgba:$t/BirchMarks.rgba" -define png:compression-level=1 "PNG32:$t/BirchMarks.png" &
wait
if [[ -n ${PREVIEW:-} ]]; then cp "$t/"Birch*.png "$1/"; exit; fi
q="${QUALITY:-Highest}"
QUALITY=$q Tools/texture.sh 6x6 cutout "$t/BirchPaper.png" "$1/BirchPaper.ktx" &
# Each channel is a measure of its own. The paper is all but flat, so its form needs fewer blocks.
QUALITY=$q WEIGHT=Linear Tools/texture.sh 8x8 data "$t/BirchForm.png" "$1/BirchForm.ktx" &
QUALITY=$q WEIGHT=Linear Tools/texture.sh 6x6 data "$t/BirchMarks.png" "$1/BirchMarks.ktx" &
wait
ls -la "$1/"Birch{Paper,Form,Marks}.ktx
