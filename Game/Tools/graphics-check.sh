#!/bin/bash
# Run from a disposable build slot. Prints GPU timings separately from encode
# cost and writes three matched views for inspection. No display required.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:?supply a new absolute output folder}
[[ "$out" == /* && ! -e "$out" ]] || { echo 'Use a new absolute folder' >&2; exit 2; }
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-graphics.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
root="$p/Graphics.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp Assets/{*.ktx,*.bin} "$root/Resources/"
cat > "$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Graphics</string><key>CFBundleIdentifier</key><string>dev.nutty.graphics-check</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
Tools/mac-shaders.sh "$p" "$root/Resources"
xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library \
    Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,Presentation,Metal4Drawing,SampleRun}.swift \
    Tests/GraphicsChecks.swift -o "$root/MacOS/Graphics"
mkdir "$out"
unset NUTTY_METAL NUTTY_METALFX NUTTY_SAMPLES
"$root/MacOS/Graphics" "$out"
