#!/bin/bash
# The squirrel's body on its own: its skin, its bound and its paws on the bark. Ends within a minute once built.
set -euo pipefail
cd "$(dirname "$0")/.."
p=.build-cache/body; mkdir -p "$p"
xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library $(Tools/scene.sh) Tests/BodyChecks.swift -o "$p/body"
"$p/body" "${1:-$PWD/Assets}"
