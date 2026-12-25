#!/bin/bash
# rim-measure.sh OUT : pictures in which trunks are flat pink, for rim-measure.py, which reads out of them how far the
# outline strays from its smooth line. It uses the program of look.sh, which must be built. Give the view with AT.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty-rim.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
cp -cR .build-cache/look/Inspect.app "$p/"
cp -R Sources "$p/Sources"
# The bark of trunks is pink, all else as it is.
python3 - "$p/Sources/Forest.metal" <<'PY'
import sys
name=sys.argv[1]; s=open(name).read()
mark="    c=c*float(i.air.w)+float3(i.air.rgb);\n"
assert mark in s
s=s.replace(mark,mark+"    if(i.kind<.5f)return half4(4.h,0.h,4.h,1.h);\n")
open(name,"w").write(s)
PY
xcrun -sdk macosx metal -c "$p/Sources/Forest.metal" -o "$p/a.air" 2>/dev/null
xcrun -sdk macosx metallib "$p/a.air" -o "$p/Inspect.app/Contents/Resources/default.metallib"
"$p/Inspect.app/Contents/MacOS/Inspect" "$1"
