#!/bin/bash
# robin.sh OUT : pictures and checks of the robin. ROBIN=close|film|fly|play|cost|check, see Tests/RobinChecks.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
mkdir -p .build-cache/robin
# One at a time: a second one would build into the same place.
exec 9>.build-cache/robin/turn
/usr/bin/lockf -s 9
root=.build-cache/robin/Robin.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Robin</string><key>CFBundleIdentifier</key><string>dev.nutty.Robin</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/robin/forest.air
xcrun -sdk macosx metallib .build-cache/robin/forest.air -o "$root/Resources/default.metallib"
files=(Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel}.swift
  Tests/RobinChecks.swift)
now=$(cat "${files[@]}" Tools/robin.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Robin || $now != "$(cat .build-cache/robin/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library "${files[@]}" -o "$root/MacOS/Robin"
  echo "$now" >.build-cache/robin/built
fi
# Turns in the line of this Mac are rare, so without a wish it draws the main sets and checks the rest.
[[ ${ROBIN:-} == check ]] || "$root/MacOS/Robin" "$1"
[[ -z ${ROBIN:-} || ${ROBIN:-} == *check ]] || exit 0
# The parts of the check do not need each other.
jobs=()
for part in places residents flight watch; do
  ROBIN=check CHECK=$part "$root/MacOS/Robin" "$1" >"$1/check-$part.txt" 2>&1 &
  jobs+=($!)
done
failed=0
for job in "${jobs[@]}"; do wait "$job" || failed=1; done
cat "$1"/check-*.txt
exit $failed
