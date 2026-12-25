#!/bin/bash
# pairs.sh OUT NAME=FOLDER[,-DFLAG...] ... : times several builds of the shaders against each other in one program. FOLDER
# holds the shaders. See Tests/PairChecks.swift. The program stays in .build-cache/pairs until a Swift file changes.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$1; shift
root=.build-cache/pairs/Pairs.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Pairs</string><key>CFBundleIdentifier</key><string>dev.nutty.Pairs</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
files=($(Tools/scene.sh) Sources/SampleRun.swift Tests/PairChecks.swift)
now=$(cat "${files[@]}" Tools/pairs.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Pairs || $now != "$(cat .build-cache/pairs/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library "${files[@]}" -o "$root/MacOS/Pairs"
  echo "$now" >.build-cache/pairs/built
fi
libs=()
for one in "$@"; do
  name=${one%%=*}; rest=${one#*=}; folder=${rest%%,*}; flags=${rest#"$folder"}
  # Four at a time.
  (xcrun -sdk macosx metal -c ${flags//,/ } "$folder/Forest.metal" -o "$out/$name.air" && xcrun -sdk macosx metallib "$out/$name.air" -o "$out/$name.metallib" && rm "$out/$name.air") &
  libs+=("$out/$name.metallib")
  [[ $((${#libs[@]}%4)) != 0 ]] || wait
done
wait
"$root/MacOS/Pairs" "$out" "${libs[@]}"
