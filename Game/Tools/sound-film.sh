#!/bin/bash
# Renders what the player hears in ten situations, with a spectrogram and the loudness of each.
#   Tools/sound-film.sh <output folder> [name of one situation]
# SOUND_SOURCES may name another Game folder, to hear an older state. Add SOUND_FLAGS=-DSOUND_BEFORE
# for a state from before the steps knew the relief of the bark.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
to=$(cd "$1" && pwd)
from=${SOUND_SOURCES:-$PWD}
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
# From a copy, so that the build is not disturbed by an edit.
mkdir -p "$p/Game/Assets"
cp -R "$from/Sources" "$from/Tests" "$p/Game/"
cp Tests/SoundFilm.swift "$p/Game/Tests/"
cp "$from"/Assets/{*.wav,Height.bin,Growth.bin} "$p/Game/Assets/"
cd "$p/Game"
xcrun swiftc -O -swift-version 6 -j 3 ${SOUND_FLAGS:-} -parse-as-library Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,WoodlandAudio}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,SoundFilm}.swift -o "$p/film"
"$p/film" Assets "$p" ${2:-} | tee "$to/levels.txt"
draw() {
    name=$(basename "$1" .wav)
    # As a phone's speaker would have it: hardly anything below 350 Hz.
    loud() { ffmpeg -hide_banner -nostats -i "$1" -af "$2loudnorm=print_format=summary" -f null - 2>&1 | awk -v n="$3" '/Input Integrated/{printf "%s LUFS  ",$3} /Input True/{printf "peak %s dBTP  ",$4} /Input LRA/{printf "range %s LU  ",$3} END{print n}'; }
    { loud "$1" "" "$name"; loud "$1" "highpass=f=350,highpass=f=350," "$name on a phone"; } > "$p/$name.txt"
    ffmpeg -y -loglevel error -i "$1" -lavfi "aformat=channel_layouts=mono,showspectrumpic=s=1000x400:legend=1:scale=log:fscale=log:gain=2:drange=80:color=viridis:start=60:stop=16000" "$to/$name.png"
    ffmpeg -y -loglevel error -i "$1" -c:a aac -b:a 160k "$to/$name.m4a"
}
for wav in "$p"/*.wav; do draw "$wav" & done
wait
cat "$p"/*.txt | tee -a "$to/levels.txt"
if [[ -n ${SOUND_KEEP:-} ]]; then mkdir -p "$SOUND_KEEP"; cp "$p"/*.wav "$SOUND_KEEP"; fi
