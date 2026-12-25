#!/bin/bash
# phone-read.sh [DEVICE] [OUT] : fetches what the black box of a phone has kept and makes a page of it. Without DEVICE it
# takes the one iPhone that is there. The phone has to be unlocked once since it was switched on, and nothing on it is
# changed. OUT is out/phone unless given. START=start-00007 looks at another start of the game than the last one.
set -euo pipefail
cd "$(dirname "$0")/.."
device=${1:-} out=${2:-out/phone}
mkdir -p "$out"
if [[ -z $device ]]; then
  list=$(mktemp "${TMPDIR:-/tmp}/phones.XXXXXX"); trap 'rm -f "$list"' EXIT
  xcrun devicectl list devices --json-output "$list" >/dev/null
  device=$(python3 -B - "$list" <<'PY'
import json, sys
found = [d for d in json.load(open(sys.argv[1]))["result"]["devices"]
         if d.get("hardwareProperties", {}).get("deviceType") == "iPhone" and d["hardwareProperties"].get("reality") == "physical"
         and d.get("connectionProperties", {}).get("pairingState") == "paired"]
if len(found) != 1: sys.exit(f"{len(found)} iPhones are there. Name one: Tools/phone-read.sh DEVICE")
print(found[0]["identifier"])
PY
)
fi
# A fresh folder each time, so that nothing of an older look is taken for new.
kept="$out/files-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$kept"
xcrun devicectl device copy from --device "$device" --domain-type appDataContainer --domain-identifier dev.nutty.oak \
  --source "Library/Application Support/Recorder" --destination "$kept/Recorder"
# The small accounts of single runs, if there are any.
xcrun devicectl device copy from --device "$device" --domain-type appDataContainer --domain-identifier dev.nutty.oak \
  --source "Library/Application Support/Runs" --destination "$kept/Runs" >/dev/null 2>&1 || true
python3 -B Tools/phone-report.py "$kept/Recorder" "$kept/report" ${START:-}
echo "Files: $kept"
