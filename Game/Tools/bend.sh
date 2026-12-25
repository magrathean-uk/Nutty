#!/bin/bash
# bend.sh [--proof] : checks how trunks bend. Tests/BendChecks.swift looks at the lines, the pace of the view, the
# sight of every row and the boxes that decide what is drawn. With --proof Tests/BendProof.swift draws places of a run
# with and without leaving anything out, and compares. Each takes about a minute once it is built.
set -euo pipefail
cd "$(dirname "$0")/.."
part=checks files=($(Tools/scene.sh) Tests/BendChecks.swift) flags=(-D BEND_SWEEP)
if [[ ${1:-} == --proof ]]; then
  part=proof files=($(Tools/scene.sh) Sources/{SampleRun,AuditDriver}.swift Tests/BendProof.swift) flags=(-D CHECK_CULLING -D CHECK_COLLARS)
fi
root=.build-cache/bend-$part/Bend.app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Bend</string><key>CFBundleIdentifier</key><string>dev.nutty.Bend</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
if [[ $part == proof ]]; then
  rm -f "$root/Resources/"*
  cp -c Assets/{*.ktx,*.bin} "$root/Resources/"
  xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/bend-$part/forest.air
  xcrun -sdk macosx metallib .build-cache/bend-$part/forest.air -o "$root/Resources/default.metallib"
fi
now=$(cat "${files[@]}" Tools/bend.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Bend || $now != "$(cat .build-cache/bend-$part/built 2>/dev/null)" ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 ${flags[@]+"${flags[@]}"} -parse-as-library "${files[@]}" -o "$root/MacOS/Bend"
  echo "$now" >.build-cache/bend-$part/built
fi
# The same places with straight trunks first: what differs there has nothing to do with the bend.
if [[ $part == proof ]]; then echo "Straight:"; NUTTY_BEND=0 NUTTY_METAL=legacy "$root/MacOS/Bend" || true; echo "Bent:"; fi
if [[ $part == checks ]]; then for bold in 1.2 3; do echo "== What if: $bold (3 is absurd and has to fail)"; BOLD=$bold NUTTY_METAL=legacy "$root/MacOS/Bend" || true; done; echo "== As in the game"; fi
NUTTY_METAL=legacy "$root/MacOS/Bend"
