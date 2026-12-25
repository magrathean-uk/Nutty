#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
src=${1:-Assets}
dest=${2:?provide a new output name}
p=$(mktemp -d "${TMPDIR:-/tmp}/oak-dapple.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 6 -parse-as-library -j 2 -O Sources/{World,Oak,TrunkLine,Pine,Birch,Foliage,FarWood,Cherry}.swift Tools/Dapple.swift -o "$p/leaf"
"$p/leaf" "$src" "$dest"
