#!/bin/bash
# The bark of the Scots pine. $1 is the folder that receives the four textures.
# KEEP names a folder where the cut scan stays for the next go. PREVIEW=folder writes pictures and no textures.
set -euo pipefail
cd "$(dirname "$0")/.."
export MAGICK_THREAD_LIMIT=3
src="${PINE_SOURCES:-/Users/bolyki/dev/source/Nutty/Assets/Pine}/pine_bark/textures"
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-pine.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
keep="${KEEP:-$t}"
mkdir -p "$keep"
if [[ ! -s $keep/arm.rgb ]]; then
  for m in diff:diff nor:nor_gl arm:arm; do
    magick "$src/pine_bark_${m#*:}_8k.jpg" -crop 4608x4608+0+2048 +repage -depth 8 "rgb:$keep/${m%:*}.rgb" &
  done
  wait
fi
clang++ -O3 -std=c++23 Tools/PineBark.cpp -o "$t/pine"
"$t/pine" "$keep" "$t"
to="${PREVIEW:-$t}"
mkdir -p "$to"
for n in PinePlates:4096 PineForm:4096 PinePaper:2048 PinePaperForm:2048; do
  magick -size "${n#*:}x${n#*:}" -depth 8 "rgba:$t/${n%:*}.rgba" -depth 8 "PNG32:$to/${n%:*}.png" &
done
wait
[[ -z ${PREVIEW:-} ]] || exit 0
QUALITY=${QUALITY:-Highest} Tools/texture.sh 6x6 cutout "$t/PinePlates.png" "$1/PinePlates.ktx" &
QUALITY=${QUALITY:-Highest} WEIGHT=Linear Tools/texture.sh 8x8 data "$t/PineForm.png" "$1/PineForm.ktx" &
QUALITY=${QUALITY:-Highest} Tools/texture.sh 6x6 cutout "$t/PinePaper.png" "$1/PinePaper.ktx" &
QUALITY=${QUALITY:-Highest} WEIGHT=Linear Tools/texture.sh 6x6 data "$t/PinePaperForm.png" "$1/PinePaperForm.ktx" &
wait
ls -la "$1"/Pine*.ktx
