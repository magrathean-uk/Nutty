#!/bin/bash
# Rebuild the full synthetic input study on an Apple development machine.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/nutty-sweep.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$here/../../../Game"
sed '/^@main$/d' Tests/TiltRouteChecks.swift > "$work/TiltRouteChecks.swift"
for test in TiltSweep Retime ReleaseGrid; do
    xcrun swiftc -O -whole-module-optimization -j 2 -swift-version 6 -parse-as-library \
        Sources/{World,Climb,Tilt}.swift "$work/TiltRouteChecks.swift" \
        "$here/MotionCase.swift" "$here/$test.swift" -o "$work/$test"
done
# Partition by stable case number. Concatenate with one header, irrespective of completion order.
"$work/TiltSweep" 0 16384 > "$work/first" & a=$!
"$work/TiltSweep" 16384 32768 > "$work/second" & b=$!
failed=0
wait "$a" || failed=1
wait "$b" || failed=1
test "$failed" -eq 0
{ cat "$work/first"; tail -n +2 "$work/second"; } > "$work/tilt.csv"
"$work/Retime" < "$work/tilt.csv" > "$work/retime.csv"
"$work/ReleaseGrid" < "$work/tilt.csv" > "$work/release-grid.csv"
for stem in tilt retime release-grid; do
    gzip -dc "$here/../Results/$stem.csv.gz" | cmp - "$work/$stem.csv"
    printf 'Matched %s.csv.\n' "$stem"
done
