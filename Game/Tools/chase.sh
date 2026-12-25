#!/bin/bash
# chase.sh [first seed] [last seed] : the camera from behind in many woods, 40 without a word.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-chase.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library $(Tools/scene.sh) Sources/AuditDriver.swift Tests/ChaseChecks.swift -o "$p/chase"
"$p/chase" "$PWD/Assets" "$@"
