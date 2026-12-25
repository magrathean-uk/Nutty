#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:?supply a fresh absolute directory}"
[[ $out = /* && ! -e $out ]] || { echo 'Use a new absolute output path';exit 2; }
mkdir -p "$out"
checks=PanelChecks
if [[ ${2:-} == --keys ]]; then checks=FocusChecks; fi
if [[ ${2:-} == --endless ]]; then checks=EndlessChecks; fi
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-panel.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
app="$p/Panel.app"
root="$app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp Assets/{*.ktx,*.bin,*.wav,*.m4a} "$root/Resources/"
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Panel</string><key>CFBundleIdentifier</key><string>dev.nutty.panel-test</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
PLIST
Tools/mac-shaders.sh "$p" "$root/Resources"
# A shell that is in a sandbox already cannot start the one Swift wants for the macros of SwiftUI.
xcrun swiftc -disable-sandbox -O -swift-version 6 -j 3 -D PANEL_CHECK -parse-as-library \
    Sources/*.swift "Tests/$checks.swift" -o "$root/MacOS/Panel"
unset AUDIT_SECONDS
if [[ $checks != PanelChecks ]]; then
  NUTTY_AUDIT_MUTE=1 "$root/MacOS/Panel" "$out"
  exit
fi
NUTTY_RECORD=1 NUTTY_RECORD_DIR="$out" NUTTY_AUDIT_MUTE=1 "$root/MacOS/Panel" "$out"
