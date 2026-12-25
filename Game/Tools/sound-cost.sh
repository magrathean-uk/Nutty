#!/bin/bash
# What the sound costs now and, with the path of an older Sources folder, what it cost then.
#   Tools/sound-cost.sh [older Sources folder]
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
build() {
    (cd "$1" && xcrun swiftc -O -swift-version 6 -j 2 -D AUDIO_PROOF $3 -parse-as-library {World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,WoodlandAudio}.swift "$p/SoundCost.swift" -o "$2")
}
cp Tests/SoundCost.swift "$p/"
cp -R Sources "$p/now"
build "$p/now" "$p/new" "" & a=$!
if [[ -n ${1:-} ]]; then build "$1" "$p/old" "-D SOUND_BEFORE"; fi
wait $a
# One after the other, four times, so that neither has the machine to itself.
for round in 1 2 3 4; do
  if [[ -n ${1:-} ]]; then echo "before, round $round"; "$p/old" Assets; fi
  echo "now, round $round"; "$p/new" Assets
done
