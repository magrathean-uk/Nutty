#!/bin/bash
# sky.sh OUT : the sky alone, with no wood before it. HOURS=12,18.5 sets the clock, OVER=0,1 fair or grey,
# UP, ROUND and WIDE where to look. See Tests/SkyPictures.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1" .build-cache/sky
xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/sky/forest.air
xcrun -sdk macosx metallib .build-cache/sky/forest.air -o .build-cache/sky/sky.metallib
xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library Sources/Daylight.swift Tests/SkyPictures.swift -o .build-cache/sky/sky
.build-cache/sky/sky "$1" .build-cache/sky/sky.metallib
