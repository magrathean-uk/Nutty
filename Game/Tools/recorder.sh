#!/bin/bash
# recorder.sh OUT : the whole game with the black box in a window of its own, with a made-up hitch, a made-up flash, a
# change in Options, a mark by hand and a sudden end, and then the reader, which has to find them all. The program
# stays in .build-cache/recorder, and only Swift files that have changed are built again. BUILD_ONLY=1 stops there,
# RUN_ONLY=1 begins there. COST=1 measures instead what the recorder takes.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"; out=$(cd "$1" && pwd)
b=.build-cache/recorder
app() { echo "$b/$1/Recorder.app/Contents"; }
if [[ ${RUN_ONLY:-0} != 1 ]]; then
  mkdir -p "$b/objects"
  files=(Sources/*.swift Tests/RecorderChecks.swift)
  { echo '{"": {"swift-dependencies": "'$b'/objects/all.swiftdeps"}'; for f in "${files[@]}"; do n=$(basename "$f" .swift); echo ', "'$f'": {"object": "'$b/objects/$n.o'", "swift-dependencies": "'$b/objects/$n.swiftdeps'"}'; done; echo '}'; } >"$b/map.json"
  for kind in on off; do
    root=$(app $kind); mkdir -p "$root/MacOS" "$root/Resources"; rm -f "$root/Resources/"*
    cp -c Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
    cat >"$root/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Recorder</string><key>CFBundleIdentifier</key><string>dev.nutty.recorder-test</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/><key>NuttyDiagnostics</key><string>$([[ $kind == on ]] && echo YES)</string></dict></plist>
PLIST
  done
  s=$(mktemp -d "${TMPDIR:-/tmp}/recorder.XXXXXX"); trap 'rm -rf "$s"' EXIT
  Tools/mac-shaders.sh "$s" "$(app on)/Resources" & shaders=$!
  # A shell that is in a sandbox already cannot start the one Swift wants for the macros of SwiftUI.
  xcrun swiftc -disable-sandbox -O -swift-version 6 -j 4 -incremental -output-file-map "$b/map.json" -D PANEL_CHECK -parse-as-library -module-name Recording "${files[@]}" -o "$(app on)/MacOS/Recorder"
  wait $shaders
  cp -c "$(app on)/Resources/"*.metallib "$(app off)/Resources/"; cp -c "$(app on)/MacOS/Recorder" "$(app off)/MacOS/Recorder"
fi
[[ ${BUILD_ONLY:-0} == 1 ]] && exit
export NUTTY_AUDIT_MUTE=1 NUTTY_DIAGNOSTICS_DIR="$out/Recorder"
unset AUDIT_SECONDS
rm -rf "$out/Recorder"
if [[ ${COST:-0} == 1 ]]; then
  # In turn, so that whatever else the Mac does falls on all of them.
  for round in 1 2 3; do for without in none pictures marks,pictures; do
    NUTTY_DIAGNOSTICS_DIR="$out/$without" NUTTY_DIAGNOSTICS_WITHOUT=$without RECORDER_CHECK=still RECORDER_SECONDS=${SECONDS_EACH:-4} "$(app on)/MacOS/Recorder" "$out"
  done; done
  python3 -B Tools/recorder-check.py "$out" --cost
  exit
fi
# The same without a recorder, for the stalls of the main thread.
if [[ ${COMPARE:-0} == 1 ]]; then RECORDER_CHECK=story "$(app off)/MacOS/Recorder" "$out" || true; [[ ! -e $out/Recorder ]] || { echo "The recorder ran without its key"; exit 1; }; fi
RECORDER_CHECK=story "$(app on)/MacOS/Recorder" "$out" || true
RECORDER_CHECK=next RECORDER_SECONDS=3 "$(app on)/MacOS/Recorder" "$out"
python3 -B Tools/phone-report.py "$out/Recorder" "$out/report" start-00001
python3 -B Tools/recorder-check.py "$out"
