#!/bin/bash
# hitch.sh : what taking in a new tree and letting go of an old one cost the thread that draws. No window.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-hitch.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
root="$p/Hitch.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp -c Assets/{*.ktx,*.bin} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Hitch</string><key>CFBundleIdentifier</key><string>dev.nutty.Hitch</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
Tools/mac-shaders.sh "$p" "$root/Resources"
xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library \
  Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,Presentation,Metal4Drawing,PoseTiming,SampleRun,AuditDriver}.swift Tests/HitchChecks.swift -o "$root/MacOS/Hitch"
"$root/MacOS/Hitch"
