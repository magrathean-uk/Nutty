#!/bin/bash
# The checks of the visitors, the other squirrel and the marten.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library $(Tools/scene.sh) Tests/VisitorChecks.swift -o "$p/visitor"
"$p/visitor" "$PWD/Assets"
