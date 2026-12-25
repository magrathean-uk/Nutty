#!/bin/bash
# taps.sh OUT [menu|run|loop|phone=menu|phone=run] ... : how long the main thread is away after each press. See
# Tests/TapChecks.swift. menu and run take about a minute each, one after the other, for timings side by side would spoil
# each other. ROUNDS=3 how often everything is pressed, LIMIT=4 fails above so many ms.
# The program stays in .build-cache/taps, and only Swift files that have changed are built again.
# BUILD_ONLY=1 stops there, RUN_ONLY=1 begins there. phone= runs in a temporary iPhone simulator, deleted afterwards.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"; out=$(cd "$1" && pwd); shift; modes=("${@:-menu}")
b=.build-cache/taps s=$(mktemp -d "${TMPDIR:-/tmp}/taps.XXXXXX") phone=
finish() { [[ -z $phone ]] || { xcrun simctl shutdown "$phone" || true; xcrun simctl delete "$phone"; } >/dev/null 2>&1; rm -rf "$s"; }
trap finish EXIT
build() { # mac|phone, where the program goes, where the rest goes
  local kind=$1 program=$2 rest=$3 o=$b/$1-objects sdk=macosx; local more=() f n
  mkdir -p "$o" "$(dirname "$program")" "$rest"; cp -c Assets/{*.ktx,*.bin,*.wav} "$rest/"
  if [[ $kind == phone ]]; then sdk=iphonesimulator more=(-target arm64-apple-ios17.0-simulator); fi
  if [[ $kind == phone ]]; then
    xcrun -sdk $sdk metal -c Sources/Forest.metal -o "$s/phone.air"; xcrun -sdk $sdk metallib "$s/phone.air" -o "$rest/default.metallib"
  else Tools/mac-shaders.sh "$s" "$rest"; fi & local shaders=$!
  { echo '{"": {"swift-dependencies": "'$o'/all.swiftdeps"}'; for f in Sources/*.swift Tests/TapChecks.swift; do n=$(basename "$f" .swift); echo ', "'$f'": {"object": "'$o/$n.o'", "swift-dependencies": "'$o/$n.swiftdeps'"}'; done; echo '}'; } >"$b/$kind.json"
  # A shell that is in a sandbox already cannot start the one Swift wants for the macros of SwiftUI.
  xcrun -sdk $sdk swiftc -disable-sandbox -O -suppress-warnings -swift-version 6 -j 4 -incremental -output-file-map "$b/$kind.json" ${more[@]+"${more[@]}"} -D PANEL_CHECK -parse-as-library -module-name Panel Sources/*.swift Tests/TapChecks.swift -o "$program"
  wait $shaders
}
plist() { echo '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Panel</string><key>CFBundleIdentifier</key><string>dev.nutty.panel-test</string><key>CFBundlePackageType</key><string>APPL</string>'"$1"'</dict></plist>'; }
mac=$b/Panel.app/Contents app=$b/phone/Panel.app
if [[ ${RUN_ONLY:-0} != 1 ]]; then
  if [[ " ${modes[*]}" == *" phone="* ]]; then
    build phone $app/Panel $app
    plist '<key>CFBundleShortVersionString</key><string>1</string><key>CFBundleVersion</key><string>1</string><key>MinimumOSVersion</key><string>17.0</string><key>UIDeviceFamily</key><array><integer>1</integer></array><key>UILaunchScreen</key><dict/><key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array><key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>' >$app/Info.plist
    codesign -s - -f $app 2>/dev/null
  fi
  if [[ " ${modes[*]} " =~ \ (menu|run|loop)\  ]]; then
    build mac $mac/MacOS/Panel $mac/Resources
    plist '<key>LSUIElement</key><true/>' >$mac/Info.plist
  fi
fi
[[ ${BUILD_ONLY:-0} == 1 ]] && exit
unset AUDIT_SECONDS
bad=0
for mode in "${modes[@]}"; do
  if [[ $mode != phone=* ]]; then NUTTY_AUDIT_MUTE=1 $mac/MacOS/Panel "$out" "$mode" || bad=1; continue; fi
  if [[ -z $phone ]]; then
    phone=$(xcrun simctl create "Nutty taps $$" "${DEVICE:-iPhone 17 Pro Max}" com.apple.CoreSimulator.SimRuntime.iOS-27-2)
    xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" >/dev/null; xcrun simctl install "$phone" $app
  fi
  one=${mode#phone=}
  SIMCTL_CHILD_NUTTY_AUDIT_MUTE=1 SIMCTL_CHILD_NUTTY_SCALE=${SCALE:-1} SIMCTL_CHILD_MODE=$one SIMCTL_CHILD_ROUNDS=${ROUNDS:-3} SIMCTL_CHILD_LIMIT=${LIMIT:-0} xcrun simctl launch "$phone" dev.nutty.panel-test >/dev/null
  docs="$(xcrun simctl get_app_container "$phone" dev.nutty.panel-test data)/Documents"; end=$((SECONDS+240))
  while [[ ! -e $docs/$one.done ]] && (( SECONDS < end )); do sleep 0.5; done
  [[ -e $docs/$one.said ]] && cp "$docs/$one.said" "$out/phone-$one.said"; [[ -e $docs/$one.json ]] && cp "$docs/$one.json" "$out/phone-$one.json"
  cat "$out/phone-$one.said"; [[ $(cat "$docs/$one.done" 2>/dev/null) == 0 ]] || bad=1
done
exit $bad
