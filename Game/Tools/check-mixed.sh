#!/bin/bash
# Validate the slot accounting and independently replay the pose clock.
# An endless capture has every run replayed instead, frame by frame.
# Accept a live capture or a losslessly packed copy. Never edit the source.
set -euo pipefail
if (( $# == 0 )); then
    echo "Usage: $0 mixed-or-endless-capture-folder [...]" >&2
    exit 2
fi
game=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/nutty-mixed.XXXXXXXX")
trap 'rm -rf "$work"' EXIT

xcrun swiftc -O -whole-module-optimization -j 2 -swift-version 6 -parse-as-library \
    "$game/Sources/PoseTiming.swift" "$game/Tests/PoseTimingChecks.swift" -o "$work/pose"
xcrun swiftc -O -whole-module-optimization -j 2 -swift-version 6 -parse-as-library "$game"/Sources/{World,Climb,SampleRun}.swift "$game"/Tests/DeliveryChecks.swift -o "$work/delivery"
index=0
for capture in "$@"; do
    printf '\nChecking %s\n' "$(basename "$capture")"
    scenario=$(sed -n 's/^scenario \([a-z]*\),.*/\1/p' "$capture/summary.txt" 2>/dev/null || true)
    if [[ "$scenario" != mixed && "$scenario" != endless ]]; then
        echo 'Expected a mixed audit with clean, recovered and failed attempts, or an endless one.' >&2
        exit 2
    fi
    raw="$capture/frames.csv"
    if [[ -f "$raw" && -f "$raw.gz" ]]; then
        gzip -dc "$raw.gz" | cmp - "$raw"
    fi
    index=$((index+1))
    out="$work/$index"
    mkdir "$out"
    python3 -B "$game/Tools/verify-audit.py" "$capture" --csv "$out/passes.csv" \
        --targets "$out/targets.txt" --pacing "$out/pacing.csv"
    if [[ "$scenario" == endless ]]; then
        if [[ ! -x "$work/endless" ]]; then
            xcrun swiftc -O -whole-module-optimization -j 2 -swift-version 6 -parse-as-library \
                "$game"/Sources/{World,Climb,Ascent,Season,Forest,SampleRun,AuditDriver,FrameAudit,FrameCapture}.swift \
                "$game/Tests/CaptureChecks.swift" -o "$work/endless"
        fi
        if [[ -f "$raw" ]]; then
            "$work/endless" "$capture/summary.txt" < "$raw"
        else
            gzip -dc "$raw.gz" | "$work/endless" "$capture/summary.txt"
        fi
        for report in passes.csv pacing.csv targets.txt; do
            if [[ -f "$capture/$report" ]]; then
                cmp "$capture/$report" "$out/$report"
                echo "Matched $report"
            fi
        done
        continue
    fi
    if [[ -f "$raw" ]]; then
        "$work/pose" "$capture/summary.txt" < "$raw" > "$out/pose-time.txt"
        "$work/delivery" "$capture/summary.txt" < "$raw" > "$out/delivery.txt"
    else
        gzip -dc "$raw.gz" | "$work/pose" "$capture/summary.txt" > "$out/pose-time.txt"
        gzip -dc "$raw.gz" | "$work/delivery" "$capture/summary.txt" > "$out/delivery.txt"
    fi
    cat "$out/pose-time.txt" "$out/delivery.txt"
    for report in passes.csv pacing.csv targets.txt pose-time.txt delivery.txt; do
        if [[ -f "$capture/$report" ]]; then
            cmp "$capture/$report" "$out/$report"
            echo "Matched $report"
        fi
    done
done
