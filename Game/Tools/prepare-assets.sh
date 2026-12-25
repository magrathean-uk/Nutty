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
  # Forty quiet seconds of the chorus. The birds share one band, and it is held level there, so that
  # no single call stands out and gives the loop away. What is left of the wind comes up. The last
  # two seconds are folded into the first.
  ffmpeg -y -loglevel error -ss 178 -t 44 -i "$src/Sound/2749.wav" -filter_complex '[0:a]highpass=f=45,equalizer=f=500:t=o:w=2.4:g=7,asplit=2[x][y];[x]lowpass=f=1300,lowpass=f=1300[lo];[y]highpass=f=1300,highpass=f=1300,lowpass=f=6000,acompressor=threshold=-60dB:ratio=20:attack=3:release=200:knee=6[hi];[lo][hi]amix=inputs=2:normalize=0,asplit=3[head][body][tail];[head]atrim=duration=2,asetpts=PTS-STARTPTS[a];[body]atrim=start=2:end=42,asetpts=PTS-STARTPTS[b];[tail]atrim=start=42,asetpts=PTS-STARTPTS[c];[c][a]acrossfade=d=2:c1=qsin:c2=qsin[d];[b][d]concat=n=2:v=0:a=1' -ac 2 -ar 48000 -c:a pcm_s16le "$o/forest.wav"
  # Close studies, from the listening test in Materials/Wind-Foley: single claws, leaves in two
  # gusts and a bough that strains.
  foley=../Materials/Wind-Foley
  # Cuts pieces out of one recording and sets them end to end: name, source, then start and length.
  function pieces {
    local name=$1 from=$2 graph='' joined='' n=0
    shift 2
    while (( $# )); do
      graph+="[0:a]atrim=start=$1:duration=$2,asetpts=PTS-STARTPTS,afade=t=in:d=0.004,afade=t=out:st=$(printf "%.3f" "$(echo "$2-0.02" | bc)"):d=0.02[p$n];"
      joined+="[p$n]"
      n=$((n+1))
      shift 2
    done
    ffmpeg -y -loglevel error -i "$from" -filter_complex "$graph${joined}concat=n=$n:v=0:a=1${extra:-}" -ac 1 -ar 48000 -c:a pcm_s16le "$name"
  }
  pieces "$tmp/claws.wav" "$foley/Claws.wav" 2.12 0.45 5.22 0.42 8.85 0.40 9.56 0.16
  pieces "$tmp/fibres.wav" "$foley/Bough.wav" 0.55 0.55 3.20 0.20 3.36 0.10 3.65 0.10 8.80 0.18
  extra=",volume=20" pieces "$o/leaves.wav" "$foley/Crown.wav" 3.40 4.10 10.45 2.30
  extra=",volume=8" pieces "$o/creak.wav" "$foley/Bough.wav" 5.42 1.15 6.84 0.62
  ffmpeg -y -loglevel error -i "$tmp/claws.wav" -i "$tmp/fibres.wav" -filter_complex '[0:a][1:a]concat=n=2:v=0:a=1,volume=8' -ac 1 -ar 48000 -c:a pcm_s16le "$o/claws.wav"
  # Birds far off, five seconds each: a pigeon that coos in the middle of the chorus, three times,
  # and two single phrases of song. Narrow bands keep the rest of the chorus out.
  coo='highpass=f=380,highpass=f=380,highpass=f=380,lowpass=f=560,lowpass=f=560,lowpass=f=560,volume=48dB,agate=threshold=0.14:ratio=3:range=0.08:attack=60:release=220:detection=rms'
  song='highpass=f=2300,highpass=f=2300,lowpass=f=6400,lowpass=f=6400,volume=6dB'
  n=0
  while read -r at long band; do
    ffmpeg -nostdin -y -loglevel error -ss "$at" -t "$long" -i "$src/Sound/2749.wav" -af "${!band},afade=t=in:d=0.25,afade=t=out:st=$(printf '%.3f' "$(echo "$long-0.5" | bc)"):d=0.5,apad=whole_dur=5" -t 5 -ac 1 -ar 48000 -c:a pcm_s16le "$tmp/bird$n.wav"
    n=$((n+1))
  done <<'BIRDS'
126.8 5.0 coo
129.8 5.0 coo
18.2 5.0 coo
16.9 2.9 song
59.5 1.9 song
BIRDS
  ffmpeg -y -loglevel error -i "$tmp/bird0.wav" -i "$tmp/bird1.wav" -i "$tmp/bird2.wav" -i "$tmp/bird3.wav" -i "$tmp/bird4.wav" -filter_complex 'concat=n=5:v=0:a=1' -ac 1 -ar 48000 -c:a pcm_s16le "$o/birds.wav"
fi
du -sh "$o"
