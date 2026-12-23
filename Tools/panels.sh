#!/bin/bash
# $1 points at temporary intermediates. $2 is the staging directory.
set -euo pipefail
export MAGICK_THREAD_LIMIT=3
clang++ -O3 -std=c++17 -I"$(brew --prefix libpng)/include" -L"$(brew --prefix libpng)/lib" Tools/Bake.cpp -lpng -o "$1/bake"
"$1/bake" "$1"
cp "$1/height.raw" "$2/Height.bin"
cp "$1/growth.raw" "$2/Growth.bin"
magick -size 2048x9216 -depth 8 "rgb:$1/Bark.rgb" -colorspace RGB -filter Lanczos -resize 2048x8192! -colorspace sRGB -depth 8 "PNG24:$1/Colour.png"
# Compress roughness in Bark's unused fourth channel. Resample the linear
# scalar independently so it never acts as opacity for the sRGB colour.
magick -size 2048x9216 -depth 8 "gray:$1/Roughness.gray" -filter Lanczos -resize 2048x8192! -depth 8 "$1/Roughness.png"
magick "$1/Colour.png" "$1/Roughness.png" -alpha off -compose CopyOpacity -composite -depth 8 "PNG32:$1/Bark.png"
# Filter each data plane independently. Alpha contains signed growth, not opacity.
magick -size 2048x9216 -depth 8 "rgba:$1/Grain.rgba" -channel RGBA -separate +channel -filter Lanczos -resize 2048x8192! \
  -set colorspace sRGB -channel RGBA -combine +channel -depth 8 "PNG32:$1/Grain.png"
Tools/texture.sh 6x6 cutout "$1/Bark.png" "$2/Bark.ktx"
Tools/texture.sh 5x5 data "$1/Grain.png" "$2/Grain.ktx"
