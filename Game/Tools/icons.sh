#!/bin/bash
# Rebuild every app icon from the owner's picture, which is only resized and never repainted, and
# the top shelf images of the Apple TV from the start screen as the game draws it.
# `icons.sh --icons` leaves the shelf images alone. Needs ImageMagick. The front layer of the
# Apple TV icon is the squirrel lifted out of the same picture by Apple's Vision framework.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-icons.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
picture=../Concepts/Squirrel.png
set_=Icons.xcassets/AppIcon.appiconset
for s in 16 32 64 128 256 512 1024; do
  magick "$picture" -resize "${s}x${s}" -alpha off -strip "$set_/mac-$s.png"
done
cp "$set_/mac-1024.png" "$set_/phone.png"

out=TVIcons.xcassets/AppIcon.brandassets
xcrun swiftc -O -swift-version 6 Tools/CutOut.swift -o "$p/cut"
"$p/cut" "$picture" "$p/squirrel.png"
# The television wants five by three: the full width of the picture, from the ears to the chin.
magick "$picture" -crop 1254x752+0+120 +repage "$p/back.png"
magick "$p/squirrel.png" -background none -crop 1254x752+0+120 +repage "$p/front.png"
shelf="$p/shelf/pose-0.png"
if [[ ${1:-} != --icons ]]; then
  MENU_VIEWS=1 SAMPLE_COUNT=1 FRAME_WIDTH=4640 FRAME_HEIGHT=1440 Tools/inspect.sh "$p/shelf"
fi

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
if [[ ${1:-} != --icons ]]; then
  image "$out/Shelf.imageset" "$shelf" 1920x720 '1 2' jpg
  image "$out/ShelfWide.imageset" "$shelf" 2320x720 '1 2' jpg
fi
cat >"$out/Contents.json" <<E2
{ "assets" : [
  { "filename" : "Small.imagestack", "idiom" : "tv", "role" : "primary-app-icon", "size" : "400x240" },
  { "filename" : "Store.imagestack", "idiom" : "tv", "role" : "primary-app-icon", "size" : "1280x768" },
  { "filename" : "Shelf.imageset", "idiom" : "tv", "role" : "top-shelf-image", "size" : "1920x720" },
  { "filename" : "ShelfWide.imageset", "idiom" : "tv", "role" : "top-shelf-image-wide", "size" : "2320x720" }
], $info }
E2
