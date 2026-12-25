#!/bin/bash
# The birch keeps what the rules and the leaves of the oak promise. See Tests/BirchChecks.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 6 -O -j 3 -D CHECK_COLLARS -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,Oak,TrunkLine,Pine,Birch,Foliage,FarWood,Cherry,Daylight}.swift Tests/BirchChecks.swift -o "$p/birch"
"$p/birch" "$PWD/Assets"
