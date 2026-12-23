#!/bin/bash
# Recreate the seven motion sequences and compare them with the extracted packet.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
baseline=$(cd "${1:?Supply the extracted Oak-Inputs directory}" && pwd)
python3 -IB "$here/../verify.py" "$baseline"
work=$(mktemp -d "${TMPDIR:-/tmp}/nutty-inputs.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$here/../../../Game"
root="$work/Inspect.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources" "$work/output"
cp Assets/{*.ktx,Leaf.png,*.bin,*.wav} "$root/Resources/"
sed -n '/^<?xml version=/,/^<plist /p' Tools/inspect.sh > "$root/Info.plist"
plutil -lint "$root/Info.plist"
sed '/^@main$/d' Tests/TiltRouteChecks.swift > "$work/TiltRouteChecks.swift"
# Use exactly the same 44 sample points as the existing GPU grip checks.
{
    echo 'func probeLine() -> [OakVertex] {'
    sed -n '/var line = \[OakVertex\]()/,/let points = device.makeBuffer(bytes:line/ { /let points = device.makeBuffer(bytes:line/!p; }' Tests/GripChecks.swift
    echo '    precondition(line.count == 44)'
    echo '    return line'
    echo '}'
} > "$work/Probe.swift"
xcrun -sdk macosx metal -c -DCHECK_CULLING -DCHECK_GRIPS Sources/Forest.metal -o "$work/probe.air"
xcrun -sdk macosx metallib "$work/probe.air" -o "$root/Resources/default.metallib"
xcrun swiftc -D CHECK_CULLING -D CHECK_COLLARS -swift-version 6 -O -j 2 -parse-as-library \
    Sources/{World,Climb,Paws,Oak,Renderer,SampleRun,Tilt}.swift Tests/TrunkSlice.swift \
    "$work/"*.swift "$here/MotionCase.swift" "$here/ReferenceData.swift" -o "$root/MacOS/Inspect"
"$root/MacOS/Inspect" "$work/output"
for file in "$work/output/"*; do
    cmp "$file" "$baseline/$(basename "$file")"
done
echo 'The camera parameters, geometry, movement, collision and event exports match.'
