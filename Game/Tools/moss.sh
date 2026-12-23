#!/bin/bash
# The publisher supplies alpha separately. Keep visible tip colour at the
# cutout boundary and preserve the full 2048 atlas for the nearest grips.
set -euo pipefail
src=../Assets/Moss/textures/moss_01
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-moss.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
export MAGICK_THREAD_LIMIT=2
magick "${src}_diff_2k.jpg" "${src}_alpha_2k.png" -alpha off \
    -compose CopyOpacity -composite -depth 8 "PNG32:$t/Sprigs.png"
WRAP=Clamp Tools/texture.sh 4x4 cutout "$t/Sprigs.png" "$1/Sprigs.ktx"
