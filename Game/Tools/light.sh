#!/bin/bash
# light.sh : reads back the light that rays leave on a few trees and checks that none of it is black,
# then how the rays under the animal give way to load.
set -euo pipefail
cd "$(dirname "$0")/.."
root=.build-cache/light/Light.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Light</string><key>CFBundleIdentifier</key><string>dev.nutty.Light</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/light/forest.air
xcrun -sdk macosx metallib .build-cache/light/forest.air -o "$root/Resources/default.metallib"
xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library $(Tools/scene.sh) Sources/{Presentation,Thrift,Metal4Drawing}.swift Tests/LightChecks.swift -o "$root/MacOS/Light"
"$root/MacOS/Light"
