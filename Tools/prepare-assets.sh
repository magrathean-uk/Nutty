#!/bin/bash
# Offline only. Run from Game with a disposable TMPDIR.
set -euo pipefail
cd "$(dirname "$0")/.."
o=Assets
src=../Assets
tmp=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$o"
export MAGICK_THREAD_LIMIT=3
if [[ ${1:-all} != audio ]]; then
  clang++ -O3 -std=c++17 -I"$(brew --prefix libpng)/include" -L"$(brew --prefix libpng)/lib" Tools/Bake.cpp -lpng -o "$tmp/bake"
  "$tmp/bake" "$tmp"
  for name in Bark Grain; do
    magick -size 1024x9216 -depth 8 "rgb:$tmp/$name.rgb" -filter Lanczos -resize 1024x8192! -sampling-factor 4:4:4 -quality 96 "$o/$name.jpg"
  done
  cp "$tmp/height.raw" "$o/Height.bin"
  Tools/detail.sh
  magick "$src/Light/green_sanctuary_8k.hdr" -resize 4096x2048 -colorspace sRGB -sampling-factor 4:4:4 -quality 94 "$o/Canopy.jpg"
  unzip -p "$src/Leaves/LeafSet016_2K-PNG.zip" '*_Color.png' > "$tmp/leaf.png"
  unzip -p "$src/Leaves/LeafSet016_2K-PNG.zip" '*_Opacity.png' > "$tmp/alpha.png"
  magick "$tmp/leaf.png" "$tmp/alpha.png" -alpha off -compose CopyOpacity -composite -resize 1024x1024 -depth 8 "$o/Leaf.png"
fi
if [[ ${1:-all} != textures ]]; then
  media=("$src"/Sound/100*zip)
  function convert_wood_clip {
    unzip -p "${media[0]}" "$1.ogg" | ffmpeg -y -loglevel error -i pipe:0 -af "$2" -ac 1 -ar 48000 -c:a pcm_s16le "$o/$3.wav"
  }
  for i in 1 2 3 4; do
    convert_wood_clip "wood_hit_0$i" "silenceremove=start_periods=1:start_threshold=-55dB,highpass=f=300,asetrate=56000,aresample=48000,atrim=duration=0.095,afade=t=out:st=0.035:d=0.06" "grip$i"
  done
  convert_wood_clip wood_cracking_03 "silenceremove=start_periods=1:start_threshold=-55dB,atrim=duration=0.48,afade=t=out:st=0.32:d=0.16" crack
  ffmpeg -y -loglevel error -ss 1.5 -i "$src/Sound/1106.wav" -af 'atrim=duration=0.24,afade=t=in:d=0.006,afade=t=out:st=0.12:d=0.12' -ac 1 -ar 48000 -c:a pcm_s16le "$o/friction.wav"
  ffmpeg -y -loglevel error -ss 48 -t 21 -i "$src/Sound/2749.wav" -filter_complex '[0:a]asplit=3[head][body][tail];[head]atrim=duration=2,asetpts=PTS-STARTPTS[a];[body]atrim=start=2:end=19,asetpts=PTS-STARTPTS[b];[tail]atrim=start=19,asetpts=PTS-STARTPTS[c];[c][a]acrossfade=d=2:c1=qsin:c2=qsin[d];[b][d]concat=n=2:v=0:a=1' -ac 2 -ar 48000 -c:a pcm_s16le "$o/forest.wav"
fi
du -sh "$o"
