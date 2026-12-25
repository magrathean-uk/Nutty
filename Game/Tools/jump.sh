#!/bin/bash
# jump.sh [ascent|forest|flight|bend ...] : builds and runs the checks that the leaps and the camera behind them need, at a
# small size that ends within a minute each. All of them without a name. JUMP_WOODS and JUMP_TREES ask for more.
# The full sizes are those of Tools/test.sh.
set -uo pipefail
cd "$(dirname "$0")/.."
p=.build-cache/jump; mkdir -p "$p"; bad=0
want=" ${*:-ascent forest flight bend} "
build() {
  local name=$1; shift
  xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library "$@" -o "$p/$name" >"$p/$name.build" 2>&1 || { grep -m5 "error" "$p/$name.build"; echo "$name was not built"; return 1; }
}
rules=(Sources/{World,Climb,Ascent,Season,Forest}.swift)
one() {
  case $1 in
    ascent) build ascent "${rules[@]}" Sources/SampleRun.swift Tests/AscentChecks.swift && "$p/ascent" bold "${JUMP_WOODS:-16}" "${JUMP_TREES:-9}";;
    forest) build forest "${rules[@]}" Tests/ForestTreeChecks.swift && "$p/forest" "${JUMP_WOODS:-16}" 32;;
    flight) build flight $(Tools/scene.sh) Sources/AuditDriver.swift Tests/FlightChecks.swift && "$p/flight" "$PWD/Assets" ${JUMP_FLIGHT:-camera 7};;
    bend) Tools/bend.sh;;
  esac
}
# Two at once: the two of the rules, which are small, then the two that need the whole scene.
for pair in "ascent forest" "flight bend"; do
  ids=()
  for name in $pair; do [[ $want == *" $name "* ]] && { (one "$name" >"$p/$name.out" 2>&1) & ids+=("$!:$name"); }; done
  for id in ${ids[@]+"${ids[@]}"}; do wait "${id%%:*}" || bad=1; echo "== ${id##*:}"; cat "$p/${id##*:}.out"; done
done
exit $bad
