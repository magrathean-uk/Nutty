#!/bin/bash
# What the sound costs now and, with the path of an older Sources folder, what it cost then.
#   Tools/sound-cost.sh [older Sources folder]
# OLD_FLAGS="-D SOUND_BEFORE" is for a state from before the placed sounds.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
# Every folder is built from the files that it names itself, so that an older one still builds.
build() {
    local audio=(WoodlandAudio) scene; [[ -f $1/YearSounds.swift ]] && audio+=(YearSounds); [[ -f $1/Embers.swift ]] && audio+=(Embers)
    scene=$(cd "$1/.." && Tools/scene.sh)
    (cd "$1/.." && xcrun swiftc -O -swift-version 6 -j 3 -D AUDIO_PROOF $3 -parse-as-library $scene $(printf 'Sources/%s.swift ' "${audio[@]}") "$p/SoundCost.swift" -o "$2")
}
cp Tests/SoundCost.swift "$p/"
mkdir -p "$p/now/Tools"; cp -R Sources "$p/now/"; cp Tools/scene.sh "$p/now/Tools/"
build "$p/now/Sources" "$p/new" "-D YEAR -D FIRE" & a=$!
if [[ -n ${1:-} ]]; then build "$1" "$p/old" "${OLD_FLAGS:-}"; fi
wait $a
# One after the other, twice (MORE_ROUNDS="3 4" for more), so that neither has the machine to itself.
for round in 1 2 ${MORE_ROUNDS:-}; do
  if [[ -n ${1:-} ]]; then echo "before, round $round"; "$p/old" Assets; fi
  echo "now, round $round"; "$p/new" Assets
done
