#!/bin/bash
# Three minutes to listen to: a climb by day, dusk, winter and a pine, once as the phone's own speaker
# gets it and once for headphones, with a spectrogram and the loudness of each part.
#   Tools/listening-film.sh <output folder>
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
to=$(cd "$1" && pwd)
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
# From a copy, so that the build is not disturbed by an edit.
cp -R Sources Tests "$p/"
(cd "$p" && xcrun swiftc -O -swift-version 6 -j 3 -D AUDIO_PROOF -parse-as-library Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,WoodlandAudio}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/ListeningFilm.swift -o "$p/film")
one() {
    "$p/film" Assets "$to/listening-$1.wav" "$1"
    ffmpeg -nostdin -y -loglevel error -i "$to/listening-$1.wav" -lavfi "aformat=channel_layouts=mono,showspectrumpic=s=1800x400:legend=1:scale=log:fscale=log:gain=2:drange=80:color=viridis:start=60:stop=16000" "$to/listening-$1.png"
    while read -r name from long; do
        ffmpeg -nostdin -hide_banner -nostats -ss "$from" -t "$long" -i "$to/listening-$1.wav" -af loudnorm=print_format=summary -f null - 2>&1 \
          | awk -v n="$1 $name" '/Input Integrated/{l=$3} /Input True/{p=$4} END{print n, l, "LUFS, true peak", p}'
    done <<'PARTS'
dawn 2 14
day 20 32
dusk 60 34
powder 97 11
crust 110 9
ice 124 7
thaw 133 6
pine 143 34
PARTS
}
one speaker > "$p/speaker.txt" & a=$!
one headphones > "$p/headphones.txt" & b=$!
wait $a; wait $b
cat "$p"/{speaker,headphones}.txt | tee "$to/listening.txt"
