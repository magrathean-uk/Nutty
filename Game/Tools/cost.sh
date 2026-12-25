#!/bin/bash
# cost.sh OUT [NAME=-DFLAG,-DFLAG ...] : what a picture costs, as inspect.sh --cost has it, with a quick second go. The
# program stays in .build-cache/cost and is built again only when a Swift file has changed. Each NAME is one more run
# with the shaders built with these flags, so that several ways to draw the same thing are timed one after the other.
# SHADERS=folder takes the shaders from another place, to put an older state beside this one.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$1; shift
root=.build-cache/cost/Inspect.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Inspect</string><key>CFBundleIdentifier</key><string>dev.nutty.Inspect</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
files=($(Tools/scene.sh) Sources/SampleRun.swift Tests/CostChecks.swift)
now=$(cat "${files[@]}" Tools/cost.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Inspect || $now != "$(cat .build-cache/cost/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -D PROFILE_SCENE -parse-as-library "${files[@]}" -o "$root/MacOS/Inspect"
  echo "$now" >.build-cache/cost/built
fi
[[ $# -gt 0 ]] || set -- "now="
for one in "$@"; do
  name=${one%%=*}; flags=${one#*=}
  xcrun -sdk macosx metal -c ${flags//,/ } "${SHADERS:-Sources}/Forest.metal" -o .build-cache/cost/forest.air
  xcrun -sdk macosx metallib .build-cache/cost/forest.air -o "$root/Resources/default.metallib"
  mkdir -p "$out/$name"
  echo "== $name $flags"
  "$root/MacOS/Inspect" "$out/$name" | tee "$out/$name/cost.txt" | grep -E "p50|each on|Median|rror" || true
done
