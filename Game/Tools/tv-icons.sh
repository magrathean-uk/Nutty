#!/bin/bash
# Rebuild the Apple TV icon and top shelf images from the app icon and the game's own renderer.
# Needs ImageMagick. The cut-out uses Apple's Vision framework.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-tv.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
out=TVIcons.xcassets/AppIcon.brandassets
xcrun swiftc -O -swift-version 6 Tools/CutOut.swift -o "$p/cut"
"$p/cut" ../Concepts/Acorn.png "$p/acorn.png"
magick -size 2560x1536 xc:none \( "$p/acorn.png" -trim -resize x1290 \) -gravity center -composite "$p/front.png"
FRAME_WIDTH=4640 FRAME_HEIGHT=1440 SAMPLE_COUNT=6 Tools/inspect.sh "$p/shelf"
shelf="$p/shelf/pose-${POSE:-2}.png"
# Behind the acorn: the crown from the same picture, out of focus and darker.
magick "$shelf" -gravity north -crop 2400x1440+1100+0 +repage -resize 2560x1536! -blur 0x40 -modulate 55 "$p/back.png"

info='"info" : { "author" : "xcode", "version" : 1 }'
image() { # folder source size [scales] [type]
  mkdir -p "$1"
  local list='' s w h type=${5:-png}
  for s in ${4:-1 2}; do
    w=$((${3%x*}*s)); h=$((${3#*x}*s))
    magick "$2" -resize "${w}x${h}^" -gravity center -extent "${w}x${h}" -strip -quality 90 "$1/image-$s.$type"
    list+="${list:+, }{ \"filename\" : \"image-$s.$type\", \"idiom\" : \"tv\", \"scale\" : \"${s}x\" }"
  done
  printf '{ "images" : [ %s ], %s }\n' "$list" "$info" >"$1/Contents.json"
}
stack() { # name size scales
  local d="$out/$1.imagestack" layer
  for layer in Front Back; do
    mkdir -p "$d/$layer.imagestacklayer"
    printf '{ %s }\n' "$info" >"$d/$layer.imagestacklayer/Contents.json"
  done
  # A clear canvas keeps the front layer's transparency.
  magick() { command magick "$1" -background none "${@:2}"; }
  image "$d/Front.imagestacklayer/Content.imageset" "$p/front.png" "$2" "$3"
  image "$d/Back.imagestacklayer/Content.imageset" "$p/back.png" "$2" "$3"
  unset -f magick
  printf '{ "layers" : [ { "filename" : "Front.imagestacklayer" }, { "filename" : "Back.imagestacklayer" } ], %s }\n' "$info" >"$d/Contents.json"
}
mkdir -p "$out"
printf '{ %s }\n' "$info" >TVIcons.xcassets/Contents.json
stack Small 400x240 '1 2'
stack Store 1280x768 1
image "$out/Shelf.imageset" "$shelf" 1920x720 '1 2' jpg
image "$out/ShelfWide.imageset" "$shelf" 2320x720 '1 2' jpg
cat >"$out/Contents.json" <<E2
{ "assets" : [
  { "filename" : "Small.imagestack", "idiom" : "tv", "role" : "primary-app-icon", "size" : "400x240" },
  { "filename" : "Store.imagestack", "idiom" : "tv", "role" : "primary-app-icon", "size" : "1280x768" },
  { "filename" : "Shelf.imageset", "idiom" : "tv", "role" : "top-shelf-image", "size" : "1920x720" },
  { "filename" : "ShelfWide.imageset", "idiom" : "tv", "role" : "top-shelf-image-wide", "size" : "2320x720" }
], $info }
E2
