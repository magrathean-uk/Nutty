#!/bin/bash
# A minute of the year, or twenty seconds with a fire, to listen to: the game's own sound, and its spectrogram running along as the picture.
#   Tools/year-film.sh <output folder> [names, all or fire] [speaker, headphones or both]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
to=$(cd "$1" && pwd) names=${2:-summer-morning autumn-gale winter-night} ears=${3:-speaker}
[[ $names == all ]] && names="spring-dawn summer-morning autumn-gale winter-night thaw"
[[ $names == fire ]] && names="fire-summer fire-snow fire-rain"
[[ $ears == both ]] && ears="speaker headphones"
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
# With YEAR_PICTURE=1 the picture is the game itself, seen from behind on the same run.
# From a copy, so that the build is not disturbed by an edit.
cp -R Sources Tests Tools "$p/"
ln -s "$PWD/Assets" "$p/Assets"
(cd "$p" && xcrun swiftc -O -swift-version 6 -j 4 -D AUDIO_PROOF -parse-as-library $(Tools/scene.sh) Sources/{WoodlandAudio,YearSounds,Embers}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/YearFilm.swift -o "$p/film")
one() {
    local wav="$p/$1-$2.wav"
    "$p/film" Assets "$p" "$1" "$2" > "$to/$1-$2.txt"
    ffmpeg -nostdin -y -loglevel error -i "$wav" -lavfi "aformat=channel_layouts=mono,showspectrumpic=s=1800x500:legend=1:scale=log:fscale=log:gain=2:drange=80:color=viridis:start=60:stop=16000" "$to/$1-$2.png"
    ffmpeg -nostdin -hide_banner -nostats -i "$wav" -af loudnorm=print_format=summary -f null - 2>&1 | awk '/Input Integrated/{l=$3} /Input True/{q=$4} /Input LRA/{r=$3} END{print l, "LUFS, true peak", q, "dBTP, range", r, "LU"}' >> "$to/$1-$2.txt"
    ffmpeg -nostdin -y -loglevel error -i "$wav" -filter_complex "[0:a]showspectrum=s=1080x640:mode=combined:color=viridis:scale=log:fscale=log:slide=scroll:orientation=vertical:drange=80:start=60:stop=16000:fps=30,transpose=0[v]" -map "[v]" -map 0:a -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p -c:a aac -b:a 192k -shortest "$to/$1-$2.mp4"
    [[ -z ${SOUND_KEEP:-} ]] || cp "$wav" "$to/"
}
scene() {
    local seed from second long wav="$p/$1-speaker.wav"
    read -r _ seed from second long < <(grep '^place' "$to/$1-speaker.txt")
    [[ $1 != fire-* ]] || export REPLAY_SPAN="$second,$long"
    REPLAY_ENDLESS=$seed REPLAY_YEAR="$from,0.16667" REPLAY_TREES=99 FRAME_WIDTH=${FRAME_WIDTH:-604} FRAME_HEIGHT=${FRAME_HEIGHT:-1312} NUTTY_FFMPEG=$(command -v ffmpeg) "$p/Tools/inspect.sh" "$p/$1"
    ffmpeg -nostdin -y -loglevel error -i "$p/$1/Endless-$seed.mp4" -i "$wav" -map 0:v -map 1:a -c:v hevc_videotoolbox -b:v 4M -tag:v hvc1 -pix_fmt yuv420p -c:a aac -b:a 192k -shortest "$to/$1.mp4"
    rm -f "$to/$1-speaker.mp4"
    # The same picture with the sound for headphones, where that was asked for.
    [[ ! -f "$p/$1-headphones.wav" ]] || ffmpeg -nostdin -y -loglevel error -i "$to/$1.mp4" -i "$p/$1-headphones.wav" -map 0:v -map 1:a -c:v copy -c:a aac -b:a 192k -shortest "$to/$1-headphones.mp4"
}
# Three at a time, each a program of its own.
for ear in $ears; do for name in $names; do echo "$name $ear"; done; done | {
    n=0; while read -r name ear; do one "$name" "$ear" & n=$((n+1)); ((n % 3)) || wait; done; wait; }
if [[ -n ${YEAR_PICTURE:-} ]]; then for name in $names; do scene "$name"; done; fi
for name in $names; do grep -hE "peak|LUFS|loaded" "$to/$name"-*.txt; done
