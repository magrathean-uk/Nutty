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
  mkdir "$tmp/output"
  Tools/panels.sh "$tmp" "$tmp/output"
  Tools/detail.sh "$tmp/output"
  Tools/coat.sh "$tmp/output"
  Tools/moss.sh "$tmp/output"
  Tools/plates.sh "$tmp/output"
  Tools/cushion.sh "$tmp/output"
  magick "$src/Light/green_sanctuary_8k.hdr" -resize 4096x2048 -colorspace sRGB -depth 8 "PNG24:$tmp/Canopy.png"
  Tools/texture.sh 5x5 colour "$tmp/Canopy.png" "$tmp/Canopy.ktx"
  # It is only seen out of focus, so the largest level stays out.
  python3 -I Tools/less-mip.py "$tmp/Canopy.ktx" "$tmp/output/Canopy.ktx"
  Tools/leaves.sh "$tmp/output/Leaf.png"
  # The scanned leaves come from Tools/leaf-atlas.sh. The light on the bark needs their outlines.
  cp "$o"/Leaf{Colour,Relief}.ktx "$tmp/output/"
  Tools/dapple.sh "$tmp/output" "$tmp/output/Dapple.bin"
  cp "$tmp/output/"* "$o/"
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
