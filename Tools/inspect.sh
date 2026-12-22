#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
root="$p/Inspect.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp Assets/{*.jpg,Leaf.png,Height.bin,*.wav} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Inspect</string><key>CFBundleIdentifier</key><string>dev.nutty.Inspect</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
xcrun -sdk macosx metal -c Sources/Forest.metal -o "$p/forest.air"
xcrun -sdk macosx metallib "$p/forest.air" -o "$root/Resources/default.metallib"
xcrun swiftc -O -swift-version 5 -j 3 -parse-as-library Sources/{World,Climb,Paws,Oak,Renderer,WoodlandAudio}.swift Tests/{SampleRun,Replay,Inspect}.swift -o "$root/MacOS/Inspect"
"$root/MacOS/Inspect" "$1"
