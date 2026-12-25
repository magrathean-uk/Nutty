#!/bin/bash
# The grain of the bark in the last hand's width. The scan gives its marks, Crumbs.cpp the rest.
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:-Assets}"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export MAGICK_THREAD_LIMIT=2
clang++ -O3 -std=c++23 -I"$(brew --prefix libpng)/include" -L"$(brew --prefix libpng)/lib" Tools/Flakes.cpp -lpng -o "$tmp/flakes"
clang++ -O3 -std=c++23 Tools/Crumbs.cpp -o "$tmp/crumbs"
"$tmp/flakes" "$tmp/scan.rgba"
"$tmp/crumbs" "$tmp/scan.rgba" "$tmp/Detail.rgba"
magick -size 4096x4096 -depth 8 "rgba:$tmp/Detail.rgba" -depth 8 "PNG32:$tmp/Detail.png"
Tools/texture.sh 4x4 data "$tmp/Detail.png" "$tmp/Detail.ktx"
# The game never comes close enough for the largest level.
python3 -I Tools/less-mip.py "$tmp/Detail.ktx" "$dest/Detail.ktx"
