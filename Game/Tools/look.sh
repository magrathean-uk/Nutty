#!/bin/bash
# look.sh OUT : the pictures of inspect.sh with a quick second go. The program stays in .build-cache/look
# and is built again only when a Swift file has changed. Shaders and assets are always taken afresh.
# All settings of Tests/Inspect.swift hold, for example WOOD_VIEWS=1, FRAME_WIDTH=603 FRAME_HEIGHT=1311 and
# AT="tree,height,angle,metres climbed,behind;...".
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
root=.build-cache/look/Inspect.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin,*.wav} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Inspect</string><key>CFBundleIdentifier</key><string>dev.nutty.Inspect</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/look/forest.air
xcrun -sdk macosx metallib .build-cache/look/forest.air -o "$root/Resources/default.metallib"
files=(Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,WoodlandAudio}.swift
  Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,Inspect}.swift)
now=$(cat "${files[@]}" Tools/look.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Inspect || $now != "$(cat .build-cache/look/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library "${files[@]}" -o "$root/MacOS/Inspect"
  echo "$now" >.build-cache/look/built
fi
"$root/MacOS/Inspect" "$1"
