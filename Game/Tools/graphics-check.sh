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
    $(Tools/scene.sh) Sources/{Presentation,Thrift,Metal4Drawing,SampleRun}.swift \
    Tests/GraphicsChecks.swift -o "$root/MacOS/Graphics"
mkdir "$out"
unset NUTTY_METAL NUTTY_METALFX NUTTY_SAMPLES
# The camera remembers how bright and where the picture before was. Here each has to be the same whatever came before it.
export NUTTY_WITHOUT=exposure,motion,grain
"$root/MacOS/Graphics" "$out"
