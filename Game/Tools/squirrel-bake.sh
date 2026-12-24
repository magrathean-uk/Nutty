#!/bin/bash
# Sculpts the squirrel into Assets/Squirrel.bin. Run after changing Tools/SquirrelBake.swift or
# Sources/SquirrelRig.swift, and commit the result.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library Sources/SquirrelRig.swift Tools/SquirrelBake.swift -o "$p/bake"
"$p/bake" Assets/Squirrel.bin
