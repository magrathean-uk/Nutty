#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-window.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
root="$p/Window.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp Assets/{*.ktx,*.bin,*.wav} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Window</string><key>CFBundleIdentifier</key><string>dev.nutty.presentation-test</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
PLIST
Tools/mac-shaders.sh "$p" "$root/Resources"
flags=(-D PRESENTATION_TEST)
if [[ ${KEYBOARD_TEST:-0} == 1 ]]; then flags+=(-D KEYBOARD_TEST); fi
xcrun swiftc -O -swift-version 6 -j 3 "${flags[@]}" -parse-as-library \
  Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,Presentation,Metal4Drawing,Session,HandSteering,PoseTiming,Tilt,WoodlandAudio}.swift Sources/{SampleRun,RunRecord,RunLog}.swift Tests/Window.swift -o "$root/MacOS/Window"
"$root/MacOS/Window"
