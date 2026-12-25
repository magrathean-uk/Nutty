#!/bin/bash
# The joints of the limbs keep to the rules on every kind of tree. See Tests/JointChecks.swift. The kinds run side by side.
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 6 -O -j 3 -D CHECK_COLLARS -parse-as-library $(Tools/scene.sh) Tests/JointChecks.swift -o "$p/joints"
jobs=()
for kind in oak pine birch cherry beech; do "$p/joints" "$PWD/Assets" $kind & jobs+=($!); done
bad=0; for one in "${jobs[@]}"; do wait $one || bad=1; done; exit $bad
