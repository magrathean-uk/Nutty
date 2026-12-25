#!/bin/bash
# Which trees stand where, what bark they wear, and that the rules do not notice. Ends within a minute.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/rind.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,Oak,TrunkLine,Pine,Cherry,Birch,Foliage,FarWood,Daylight}.swift Tests/RindChecks.swift -o "$p/rind"
"$p/rind" Assets
