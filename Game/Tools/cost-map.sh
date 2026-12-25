#!/bin/bash
# cost-map.sh OUT [parts PLACES | chart A.csv B.csv] : what every place of whole runs costs the graphics chip, see
# Tests/CostMap.swift. The program stays in .build-cache/cost-map and is built again only when a Swift file has changed.
# It draws what the phone does: 1.55 million points before the lens, four samples. SHADERS=folder takes the shaders from
# another place and MAP_APP=folder another program, to put an older state beside this one. BUILD=only stops after building.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$1; shift
cache=${MAP_APP:-.build-cache/cost-map}
root=$cache/CostMap.app/Contents
export NUTTY_LENS_SET=${NUTTY_LENS_SET:-points=1.55}
if [[ ${1:-} == chart ]]; then shift; exec "$root/MacOS/CostMap" chart "$out/map.png" "$@"; fi
mkdir -p "$root/MacOS" "$root/Resources"
if [[ -z ${MAP_APP:-} ]]; then
  rm -f "$root/Resources/"*
  cp -c Assets/{*.ktx,*.bin,*.wav} "$root/Resources/"
  cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>CostMap</string><key>CFBundleIdentifier</key><string>dev.nutty.CostMap</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
  files=($(Tools/scene.sh) Sources/{SampleRun,AuditDriver}.swift Tests/CostMap.swift)
  now=$(cat "${files[@]}" | shasum -a 256)
  if [[ ! -x $root/MacOS/CostMap || $now != "$(cat "$cache/built" 2>/dev/null)" ]]; then
    xcrun swiftc -O -swift-version 6 -j 3 -D PROFILE_SCENE -parse-as-library "${files[@]}" -o "$root/MacOS/CostMap"
    echo "$now" >"$cache/built"
  fi
fi
xcrun -sdk macosx metal -c "${SHADERS:-Sources}/Forest.metal" -o "$cache/forest.air"
xcrun -sdk macosx metallib "$cache/forest.air" -o "$root/Resources/default.metallib"
[[ ${BUILD:-} == only ]] && exit
if [[ ${1:-} == parts ]]; then "$root/MacOS/CostMap" parts "$out" "$2" | tee "$out/parts.txt"
else "$root/MacOS/CostMap" map "$out" | tee "$out/map.txt"; fi
