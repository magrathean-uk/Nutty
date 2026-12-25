#!/bin/bash
# The bones of a few poses for Tools/squirrel-bake.sh. Run after a change to a pose or to SquirrelRig.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
p=.build-cache/body; mkdir -p "$p"
xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library $(Tools/scene.sh) Tools/SquirrelPoses.swift -o "$p/poses"
"$p/poses" "$PWD/Assets" "${1:-Tools/squirrel-poses.f32}"
