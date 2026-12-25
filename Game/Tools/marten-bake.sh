#!/bin/bash
# Sculpts the pine marten into Assets/Marten.bin. Run after changing Tools/MartenBake.swift,
# Tools/SquirrelBake.swift or Sources/MartenRig.swift, and commit the result.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -O -swift-version 6 -j 2 -D MARTEN -parse-as-library Sources/{SquirrelRig,MartenRig}.swift Tools/{SquirrelBake,MartenBake}.swift -o "$p/bake"
"$p/bake" "${1:-Assets/Marten.bin}"
