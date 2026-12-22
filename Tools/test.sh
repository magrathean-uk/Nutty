#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 5 -O Sources/Tilt.swift Tests/TiltChecks.swift -o "$p/tilt"
"$p/tilt"
xcrun swiftc -swift-version 5 -O -j 3 -parse-as-library Sources/{World,Climb,Paws,Oak,Renderer}.swift Tests/{SampleRun,PlantChecks}.swift -o "$p/plant"
"$p/plant" "$PWD/Assets"
cp Assets/Height.bin "$p/"
xcrun swiftc -swift-version 5 -O -D CHECK_COLLARS Sources/{World,Climb,Oak}.swift Tests/CollarChecks.swift -o "$p/collars"
"$p/collars"
xcrun swiftc -swift-version 5 -O Sources/{World,Climb}.swift Tests/{SampleRun,RunChecks}.swift -o "$p/run"
"$p/run" "$@"
