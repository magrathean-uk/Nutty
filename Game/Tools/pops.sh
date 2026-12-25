#!/bin/bash
# pops.sh OUT : does anything appear that was not there? Renders a stretch of climb and one whole leap, from
# behind and through the eyes, and carries every picture back to an earlier one (Tests/Pops.swift). It prints
# the worst moments, saves them as pairs of pictures, writes pops.csv and fails above the limits.
# POPS_REPORT=1 only reports. POPS_ONLY=leap-behind looks at one part. POPS_FROM and POPS_TO choose the climb.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
root=.build-cache/pops/Pops.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Pops</string><key>CFBundleIdentifier</key><string>dev.nutty.Pops</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/pops/forest.air
xcrun -sdk macosx metallib .build-cache/pops/forest.air -o "$root/Resources/default.metallib"
files=(Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel}.swift
  Sources/{SampleRun,AuditDriver}.swift Tests/Pops.swift)
now=$(cat "${files[@]}" Tools/pops.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Pops || $now != "$(cat .build-cache/pops/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -D PROFILE_SCENE -parse-as-library "${files[@]}" -o "$root/MacOS/Pops"
  echo "$now" >.build-cache/pops/built
fi
NUTTY_METAL=legacy "$root/MacOS/Pops" "$1"
