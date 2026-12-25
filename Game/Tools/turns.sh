#!/bin/bash
# Two reproducible synthetic tilt recordings. Render both via the normal
# CSV verification and film path, including the contact and air tracks.
set -euo pipefail
dir="${1:?supply a fresh folder}"
mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
cd "$(dirname "$0")/.."
for name in Left Right; do
    test ! -e "$dir/$name.csv" && test ! -e "$dir/$name.mp4" || {
        echo "Choose a new folder for the two traces" >&2
        exit 2
    }
done
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-turn.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Season,Forest,RunRecord}.swift \
    Tests/OrbitChecks.swift -o "$p/check"
"$p/check" "$dir"
unset REPLAY_BREEZE REPLAY_GRAZE REPLAY_IMPACT
for name in Left Right; do
    REPLAY_CSV="$dir/$name.csv" Tools/film.sh "$p/film"
    mv "$p/film/Recorded-climb.mp4" "$dir/$name.mp4"
done
