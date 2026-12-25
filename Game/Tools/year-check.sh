#!/bin/bash
# The quick half of the sound checks: the year, its voices, the ground under the claws and the placed sounds.
#   Tools/year-check.sh
# All of it is `PART=sound Tools/test.sh`, which takes minutes.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
cp -R Sources Tests Tools "$p/"
(cd "$p" && xcrun swiftc -O -swift-version 6 -j 4 -D AUDIO_PROOF -parse-as-library $(Tools/scene.sh) Sources/{WoodlandAudio,YearSounds,Embers}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,SoundChecks,NearChecks,GraphChecks,YearChecks}.swift -o "$p/check")
# Side by side: the year, and everything loud at the same time in four parts, and the cues.
jobs=() bad=0
# FALLBACK=1 has the peaks of the sounds that stand in for missing files instead.
parts="peaks-wind peaks-weather peaks-year peaks-fire cues" bank=assets
if [[ -n ${FALLBACK:-} ]]; then bank=fallback; else parts+=" year"; fi
for part in $parts; do
    SOUND_BANK=$bank SOUND_ONLY=$part "$p/check" "$PWD/Assets" > "$p/$part.txt" 2>&1 & jobs+=($!)
done
for job in "${jobs[@]}"; do wait "$job" || bad=1; done
cat "$p"/peaks-*.txt "$p/cues.txt"; [[ -n ${FALLBACK:-} ]] || cat "$p/year.txt"
exit $bad
