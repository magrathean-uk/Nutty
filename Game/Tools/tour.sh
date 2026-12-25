#!/bin/bash
# tour.sh OUT : pictures of every screen from a temporary iPhone simulator, which is deleted afterwards.
# DEVICE names another phone, TEXT a text size such as UICTContentSizeCategoryAccessibilityXL, FRESH=1 is a
# player's first day, and STOPS="1-ready,7-result" takes only those.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
out=$(cd "$1" && pwd)
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-tour.XXXXXXXX")
phone=
finish() { [[ -z $phone ]] || { xcrun simctl shutdown "$phone" || true; xcrun simctl delete "$phone"; } >/dev/null 2>&1; rm -rf "$p"; }
trap finish EXIT
app="$p/Tour.app" id=dev.nutty.tour
mkdir -p "$app"
cp Assets/{*.ktx,*.bin,*.wav,*.m4a} "$app/"
cat >"$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Tour</string><key>CFBundleIdentifier</key><string>$id</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1</string><key>CFBundleVersion</key><string>1</string><key>MinimumOSVersion</key><string>17.0</string><key>UIDeviceFamily</key><array><integer>1</integer></array><key>UILaunchScreen</key><dict/><key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array><key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array></dict></plist>
PLIST
# From a copy, so that nobody's work on the sources stops the build.
cp -R Sources Tests "$p/"
target=arm64-apple-ios17.0-simulator
xcrun -sdk iphonesimulator metal -c "$p/Sources/Forest.metal" -o "$p/forest.air" &
shaders=$!
# A shell that is in a sandbox already cannot start the one Swift wants for the macros of SwiftUI.
xcrun -sdk iphonesimulator swiftc -disable-sandbox -O -swift-version 6 -j 4 -D PANEL_CHECK -parse-as-library -target $target \
  "$p"/Sources/*.swift "$p/Tests/ScreenTour.swift" -o "$app/Tour"
wait $shaders
xcrun -sdk iphonesimulator metallib "$p/forest.air" -o "$app/default.metallib"
codesign -s - "$app"
phone=$(xcrun simctl create "Nutty tour $$" "${DEVICE:-iPhone 17 Pro Max}" com.apple.CoreSimulator.SimRuntime.iOS-27-2)
xcrun simctl boot "$phone"
xcrun simctl bootstatus "$phone" >/dev/null
xcrun simctl install "$phone" "$app"
SIMCTL_CHILD_NUTTY_AUDIT_MUTE=1 SIMCTL_CHILD_NUTTY_SCALE=${SCALE:-1.5} SIMCTL_CHILD_STOPS="${STOPS-}" SIMCTL_CHILD_FRESH="${FRESH-}" \
  bash -c '[[ -n $SIMCTL_CHILD_STOPS ]] || unset SIMCTL_CHILD_STOPS; [[ -n $SIMCTL_CHILD_FRESH ]] || unset SIMCTL_CHILD_FRESH; exec "$@"' _ \
  xcrun simctl launch "$phone" $id ${TEXT:+-UIPreferredContentSizeCategoryName "$TEXT"}
docs="$(xcrun simctl get_app_container "$phone" $id data)/Documents"
end=$((SECONDS+${LIMIT:-420}))
while [[ ! -e $docs/done ]]; do
  if [[ -e $docs/failed ]]; then echo "Stopped waiting for: $(cat "$docs/failed")"; xcrun simctl io "$phone" screenshot "$out/failed.png"; exit 1; fi
  (( SECONDS < end )) || { echo "Out of time"; xcrun simctl io "$phone" screenshot "$out/failed.png"; exit 1; }
  for want in "$docs"/*.want; do
    [[ -e $want ]] || continue
    name=$(basename "$want" .want)
    [[ -e $docs/$name.got ]] && continue
    xcrun simctl io "$phone" screenshot "$out/$name.png" >/dev/null 2>&1
    touch "$docs/$name.got"
    echo "$name"
  done
  sleep 0.1
done
echo "Tour finished"
