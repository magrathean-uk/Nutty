#!/bin/bash
# Render the high-resolution split-screen films from an extracted packet on a Mac.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
baseline=$(cd "${1:?Supply the extracted Oak-Inputs directory}" && pwd)
dest=$(cd "${2:?Supply an existing empty output directory}" && pwd)
python3 -IB "$here/../verify.py" "$baseline"
work=$(mktemp -d "${TMPDIR:-/tmp}/nutty-films.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$here/../../../Game"
root="$work/Inspect.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp Assets/{*.ktx,Leaf.png,*.bin,*.wav} "$root/Resources/"
sed -n '/^<?xml version=/,/^<plist /p' Tools/inspect.sh > "$root/Info.plist"
plutil -lint "$root/Info.plist"
xcrun -sdk macosx metal -c Sources/Forest.metal -o "$work/forest.air"
xcrun -sdk macosx metallib "$work/forest.air" -o "$root/Resources/default.metallib"
xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library \
    Sources/{World,Climb,Paws,Oak,Renderer,SampleRun}.swift "$here/Compare.swift" -o "$root/MacOS/Inspect"
NUTTY_SAMPLES=1
export NUTTY_SAMPLES
while read -r left right begin end; do
    test ! -e "$dest/$left.mp4"
    "$root/MacOS/Inspect" "$baseline" "$left" "$right" "$begin" "$end" |
        ffmpeg -v error -nostdin -f rawvideo -pixel_format bgra -video_size 1608x1748 \
            -framerate 60 -i pipe:0 -map_metadata -1 -an -vf 'scale=out_color_matrix=bt709,format=yuv420p' \
            -c:v libx264 -crf 16 -preset veryfast -threads 3 -color_primaries bt709 \
            -color_trc iec61966-2-1 -colorspace bt709 -movflags +faststart -n "$work/$left.mp4"
    actual=$(ffprobe -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames \
        -of csv=p=0 "$work/$left.mp4")
    test "$actual" = "$(((end-begin)/2+1))"
    mv "$work/$left.mp4" "$dest/"
done <<'CASES'
215-base 215-early50 900 1370
4383-base 4383-early100 900 1370
graze impact 96 376
CASES
