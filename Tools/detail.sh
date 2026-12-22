#!/bin/bash
# Pack tangent XY and high frequency reflectance. Discard the broad colour of this donor patch.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export MAGICK_THREAD_LIMIT=3
prefix=../Assets/Oak/jolcham_oak_bark_01
magick "${prefix}_diff_8k.png" -crop 2048x4096+1950+7096 +repage -colorspace gray \
  \( +clone -resize 12.5% -blur 0x8 -resize 2048x4096! \) -compose Mathematics -define compose:args='0,-1.28,1.28,0.5' -composite "$tmp/b.png"
magick "${prefix}_nor_gl_8k.png" -crop 2048x4096+1950+7096 +repage \
  -channel RG -separate +channel "$tmp/b.png" -set colorspace sRGB -combine \
  -sampling-factor 4:4:4 -quality 95 Assets/Detail.jpg
