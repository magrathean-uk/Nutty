#!/bin/bash
# lens.sh OUT : the checks of the camera, Tests/LensChecks.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
root="$1/Lens.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
trap 'rm -rf "$1/Lens.app"' EXIT
cp -c Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
printf '%s' '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Lens</string><key>CFBundleIdentifier</key><string>dev.nutty.LensChecks</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>' >"$root/Info.plist"
xcrun -sdk macosx metal -c Sources/Forest.metal -o "$1/Lens.app/forest.air"
xcrun -sdk macosx metallib "$1/Lens.app/forest.air" -o "$root/Resources/default.metallib"
xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library $(Tools/scene.sh) Sources/{Presentation,Thrift,Metal4Drawing}.swift Tests/LensChecks.swift -o "$root/MacOS/Lens"
"$root/MacOS/Lens"
