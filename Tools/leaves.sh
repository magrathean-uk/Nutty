#!/bin/bash
# Pack both CC0 oak scans with their opacity planes. Keep the top six
# upright. The eight old leaves below point left in the source scan.
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${1:?provide a new leaf atlas path}
test ! -e "$dest"
stage=$(mktemp -d "${TMPDIR:-/tmp}/oak-leaf.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
export MAGICK_THREAD_LIMIT=2
for set in 016 012;do
    zip="../Assets/Leaves/LeafSet${set}_2K-PNG.zip"
    unzip -p "$zip" '*_Color.png' > "$stage/colour.png"
    unzip -p "$zip" '*_Opacity.png' > "$stage/alpha.png"
    magick "$stage/colour.png" "$stage/alpha.png" -alpha off -compose CopyOpacity -composite \
        -resize 1024x1024 -depth 8 "PNG32:$stage/$set.png"
done
magick "$stage/016.png" "$stage/012.png" -append -depth 8 -define png:exclude-chunk=date,time "PNG32:$dest"
magick identify -format '%wx%h %z-bit %r\n' "$dest"
