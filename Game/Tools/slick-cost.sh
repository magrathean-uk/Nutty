#!/bin/bash
# slick-cost.sh "PLACES" ROUNDS NAME=FOLDER ... : what moss, ice and wet leaves cost, with several folders of shaders in
# turn. See Tests/SlickCost.swift. The program is built again only when a Swift file has changed.
set -euo pipefail
cd "$(dirname "$0")/.."
places=$1 rounds=$2; shift 2
root=.build-cache/slick/Inspect.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
cp -c Assets/{*.ktx,*.bin,*.wav} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Inspect</string><key>CFBundleIdentifier</key><string>dev.nutty.Inspect</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
files=($(Tools/scene.sh) Tests/SlickCost.swift)
now=$(cat "${files[@]}" | shasum -a 256)
if [[ ! -x $root/MacOS/Inspect || $now != "$(cat .build-cache/slick/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -D PROFILE_SCENE -parse-as-library "${files[@]}" -o "$root/MacOS/Inspect"
  echo "$now" >.build-cache/slick/built
fi
sets=()
for one in "$@"; do
  name=${one%%=*}
  xcrun -sdk macosx metal -c "${one#*=}/Forest.metal" -o ".build-cache/slick/$name.air"
  xcrun -sdk macosx metallib ".build-cache/slick/$name.air" -o ".build-cache/slick/$name.metallib"
  sets+=("$name=.build-cache/slick/$name.metallib")
done
"$root/MacOS/Inspect" "$places" "$rounds" "${sets[@]}"
