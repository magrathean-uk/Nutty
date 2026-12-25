#!/bin/bash
# sun-truth.sh OUT : the shade of the crown as the game draws it beside the same worked out with 256 rays a point.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-truth.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
root="$p/Truth.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp -c Assets/{*.ktx,*.bin} "$root/Resources/"
sed 's/Inspect/Truth/g' >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Inspect</string><key>CFBundleIdentifier</key><string>dev.nutty.Inspect</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
xcrun -sdk macosx metal -c Tests/SunTruth.metal -o "$p/truth.air"
xcrun -sdk macosx metallib "$p/truth.air" -o "$root/Resources/default.metallib"
xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library $(Tools/scene.sh) Tests/SunTruth.swift -o "$root/MacOS/Truth"
"$root/MacOS/Truth" "$1"
