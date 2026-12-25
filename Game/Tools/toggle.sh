#!/bin/bash
# toggle.sh OUT [home|ready|climb|panel ...] : whether anything twitches when one taps. See Tests/ToggleChecks.swift.
# home compares the start screen at every pace, ready and climb look at every picture for 25 seconds (QUIET) without
# taps and then for 45 (SECONDS_EACH) while all controls are tapped at random, panel weighs what the system draws. Without a name it does the first three.
# The program stays in .build-cache/toggle and is built again only when a Swift file has changed.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$(cd "$1" && pwd)
shift
app=.build-cache/toggle/Panel.app
root=$app/Contents
mkdir -p "$root/MacOS" "$root/Resources"
rm -f "$root/Resources/"*
cp -c Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Panel</string><key>CFBundleIdentifier</key><string>dev.nutty.panel-test</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
PLIST
xcrun -sdk macosx metal -c Sources/Forest.metal -o .build-cache/toggle/forest.air
xcrun -sdk macosx metallib .build-cache/toggle/forest.air -o "$root/Resources/default.metallib"
now=$(cat Sources/*.swift Tests/ToggleChecks.swift Tools/toggle.sh | shasum -a 256)
if [[ ! -x $root/MacOS/Panel || $now != "$(cat .build-cache/toggle/built 2>/dev/null)" ]]; then
  # A shell that is in a sandbox already cannot start the one Swift wants for the macros of SwiftUI.
  xcrun swiftc -disable-sandbox -O -swift-version 6 -j 3 -D PANEL_CHECK -parse-as-library Sources/*.swift Tests/ToggleChecks.swift -o "$root/MacOS/Panel"
  echo "$now" >.build-cache/toggle/built
fi
[[ ${BUILD_ONLY:-0} == 0 ]] || exit 0
unset AUDIT_SECONDS
bad=0
for mode in "${@:-home ready climb}"; do for one in $mode; do
  mkdir -p "$out/$one"
  # Every frame is read back on the queue that draws it, which only the first of the two command paths has.
  env SECONDS="${SECONDS_EACH:-45}" NUTTY_METAL=$([[ $one == panel ]] && echo auto || echo legacy) NUTTY_WITHOUT=$([[ $one == home ]] && echo grain || echo none) \
    NUTTY_AUDIT_MUTE=1 "$root/MacOS/Panel" "$out/$one" "$one" | tee "$out/$one.txt" || bad=1
done; done
exit $bad
