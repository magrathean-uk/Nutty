#!/bin/bash
# The other kinds of oak bark. $1 is the folder that receives them. KEEP names a folder where the sources,
# once unpacked, stay for the next go. PREVIEW=folder keeps the pictures as well. Any more names are the
# only ones to make. MADE names a folder with finished pictures, which are then only compressed. The names: Ropes Flakes Blocks Net Young Growths.
set -euo pipefail
cd "$(dirname "$0")/.."
export MAGICK_THREAD_LIMIT=3
to="$1"; shift
all="${OAK_SOURCES:-/Users/bolyki/dev/source/Nutty/Assets}"
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-rinds.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
keep="${KEEP:-$t}"
mkdir -p "$keep" "$to"
need=(ropes flakes blocks net young)
cut() { magick "$1" -crop "$2" +repage -depth "$3" -endian LSB "$4:$keep/$5"; }
fetch() {
  local pine="$all/Pine" oak="$all/Oak"
  case $1 in
    ropes) cut "$oak/jolcham_oak_bark_01_diff_4k.png" 1900x8192+1400+0 16 rgb ropes-diff.rgb16 & a=$!
           cut "$oak/jolcham_oak_bark_01_disp_4k.png" 1900x8192+1400+0 16 gray ropes-disp.gray16 & b=$! ;;
    flakes) cut "$pine/pine_bark/textures/pine_bark_diff_8k.jpg" 2800x5700+4400+2300 8 rgb flakes-diff.rgb & a=$!
           cut "$pine/pine_bark/textures/pine_bark_nor_gl_8k.jpg" 2800x5700+4400+2300 8 rgb flakes-nor.rgb & b=$! ;;
    blocks) for m in Color Displacement; do unzip -qoj "$oak/Bark012_2K-PNG.zip" "Bark012_2K-PNG_$m.png" -d "$t"; done
           cut "$t/Bark012_2K-PNG_Color.png" 2048x2048+0+0 16 rgb blocks-diff.rgb16 & a=$!
           cut "$t/Bark012_2K-PNG_Displacement.png" 2048x2048+0+0 16 gray blocks-disp.gray16 & b=$! ;;
    net)   cut "$pine/knotted_pine_bark/textures/knotted_pine_bark_diff_8k.jpg" 3300x6900+100+1200 8 rgb net-diff.rgb & a=$!
           cut "$pine/knotted_pine_bark/textures/knotted_pine_bark_nor_gl_8k.jpg" 3300x6900+100+1200 8 rgb net-nor.rgb & b=$! ;;
    young) cut "$pine/knotted_pine_bark/textures/knotted_pine_bark_diff_8k.jpg" 3600x7300+4400+800 8 rgb young-diff.rgb & a=$!
           cut "$pine/knotted_pine_bark/textures/knotted_pine_bark_nor_gl_8k.jpg" 3600x7300+4400+800 8 rgb young-nor.rgb & b=$! ;;
  esac
  wait $a; wait $b
}
if [[ -z ${MADE:-} ]]; then
for n in "${need[@]}"; do [[ -s $keep/$n-diff.rgb || -s $keep/$n-diff.rgb16 ]] || fetch "$n"; done
clang++ -O3 -std=c++23 Tools/Rinds.cpp -o "$t/rinds"
"$t/rinds" "$keep" "$t" "${THREADS:-4}" "$@"
fi
names=("$@"); [[ ${#names[@]} -gt 0 ]] || names=(Ropes Flakes Blocks Net Young Growths)
pictures="${MADE:-${PREVIEW:-$t}}"
mkdir -p "$pictures"
png() { [[ -n ${MADE:-} ]] || magick -size "$2x$2" -depth 8 "rgba:$t/$1.rgba" -define png:compression-level=1 "PNG32:$pictures/$1.png"; }
for n in "${names[@]}"; do
  png "$n" 2048
  [[ $n == Growths ]] || png "${n}Form" 2560
  q="${QUALITY:-Highest}"
  if [[ $n == Growths ]]; then
    QUALITY=$q WEIGHT=Linear Tools/texture.sh 6x6 data "$pictures/$n.png" "$to/$n.ktx"
  else
    QUALITY=$q Tools/texture.sh 8x8 cutout "$pictures/$n.png" "$to/$n.ktx" & a=$!
    # Each channel is a measure of its own. Weighed as a colour, the height would fall into squares.
    QUALITY=$q WEIGHT=Linear Tools/texture.sh 8x8 data "$pictures/${n}Form.png" "$to/${n}Form.ktx" & b=$!
    wait $a; wait $b
  fi
done
