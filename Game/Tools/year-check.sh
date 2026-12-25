#!/bin/bash
# The quick half of the sound checks: the year, its voices, the ground under the claws and the placed sounds.
#   Tools/year-check.sh
# All of it is `PART=sound Tools/test.sh`, which takes minutes.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
cp -R Sources Tests Tools "$p/"
(cd "$p" && xcrun swiftc -O -swift-version 6 -j 4 -D AUDIO_PROOF -parse-as-library $(Tools/scene.sh) Sources/{WoodlandAudio,YearSounds}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,SoundChecks,NearChecks,GraphChecks,YearChecks}.swift -o "$p/check")
# Side by side: the year, and everything loud at the same time in three parts.
jobs=() bad=0
for part in peaks-wind peaks-weather peaks-year year; do
    SOUND_ONLY=$part "$p/check" "$PWD/Assets" > "$p/$part.txt" 2>&1 & jobs+=($!)
done
for job in "${jobs[@]}"; do wait "$job" || bad=1; done
cat "$p"/peaks-*.txt "$p/year.txt"
exit $bad
