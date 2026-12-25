#!/bin/bash
# snowform.sh OUT : SnowForm.ktx, the crust of snow, from Snow014 of ambientCG (CC0).
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${1:?a folder for the result}
mkdir -p "$dest"
p=$(mktemp -d "${TMPDIR:-/tmp}/snowform.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
export MAGICK_THREAD_LIMIT=3
unzip -qoj "${SNOW:-/Users/bolyki/dev/source/Nutty/Assets/Snow}/Snow014_4K-PNG.zip" '*_NormalGL.png' '*_Displacement.png' -d "$p"
magick "$p"/*_NormalGL.png -resize 1024x1024 -depth 8 "$p/n.png"
magick "$p"/*_Displacement.png -colorspace Gray -resize 1024x1024 -normalize -depth 8 "$p/h.png"
magick "$p/n.png" -channel RG -separate "$p/h.png" -combine -depth 8 "PNG24:$dest/SnowForm.png"
Tools/texture.sh 6x6 data "$dest/SnowForm.png" "$dest/SnowForm.ktx"
