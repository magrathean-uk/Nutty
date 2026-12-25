#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT

# Steering, rules of the climb, recordings and audits.
motion() {
    xcrun swiftc -swift-version 6 -O Sources/Tilt.swift Tests/TiltChecks.swift -o "$p/tilt"
    "$p/tilt"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt}.swift Tests/TiltRouteChecks.swift -o "$p/route"
    "$p/route"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,RunRecord,HandSteering}.swift Tests/HandChecks.swift -o "$p/hand"
    "$p/hand"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/PoseTiming.swift Tests/PoseTimingChecks.swift -o "$p/pose"
    "$p/pose"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/RunLog.swift Tests/RunLogChecks.swift -o "$p/runlog"
    "$p/runlog"
    xcrun swiftc -O -whole-module-optimization -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,SampleRun}.swift Tests/DeliveryChecks.swift -o "$p/delivery"
    "$p/delivery"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt}.swift Tests/LineChecks.swift -o "$p/lines"
    "$p/lines"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Season,Forest,RunRecord,SampleRun,AuditDriver}.swift Tests/RecordChecks.swift -o "$p/record"
    "$p/record"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Season,Forest,RunRecord,AuditDriver,Rehearsal,Records,Goals}.swift Tests/PlayChecks.swift -o "$p/play"
    "$p/play"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/FrameAudit.swift Tests/FrameAuditChecks.swift -o "$p/scoring"
    "$p/scoring"
    python3 -B Tests/TargetChecks.py
    python3 -B Tests/ForestTimingChecks.py
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Season,Forest,RunRecord}.swift Tests/OrbitChecks.swift -o "$p/orbit"
    "$p/orbit"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,SampleRun,AuditDriver,FrameAudit,FrameCapture}.swift Tests/CaptureChecks.swift -o "$p/test"
    "$p/test"
    xcrun swiftc -O -j 2 -swift-version 6 Sources/{World,Climb}.swift Tests/ContactChecks.swift -o "$p/contact"
    "$p/contact"
    xcrun swiftc -swift-version 6 -O Sources/{World,Climb}.swift Sources/SampleRun.swift Tests/RunChecks.swift -o "$p/run"
    "$p/run" "$@"
}

# How the endless wood grows, how fast it is climbed, and whether every stretch is fair. The longest.
growth() {
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,SampleRun}.swift Tests/AscentChecks.swift -o "$p/ascent"
    "$p/ascent"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest}.swift Tests/ForestTreeChecks.swift -o "$p/forest"
    # Every pace is proved. A hosted Mac takes fewer woods, or it would need an hour.
    "$p/forest" "${WOODS:-250}" 40
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest}.swift Tests/WeatherChecks.swift -o "$p/weather"
    "$p/weather"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Forest,Season}.swift Tests/SpeedChecks.swift -o "$p/speed"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Forest,Season}.swift Tests/PlayerChecks.swift -o "$p/players"
    "$p/players" 60 900
    # The two do not need each other.
    "$p/speed" > "$p/firm.log" & firm=$!
    "$p/speed" 200 weather > "$p/weathered.log" & weathered=$!
    good=0; wait $firm || good=1; wait $weathered || good=1
    cat "$p/firm.log" "$p/weathered.log"
    test $good = 0
    xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library $(Tools/scene.sh) Tests/GaitChecks.swift -o "$p/gait"
    "$p/gait"
}

# Trees, the leap and the paws on the bark.
trees() {
    xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library $(Tools/scene.sh) Sources/SampleRun.swift Tests/PlantChecks.swift -o "$p/plant"
    "$p/plant" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library $(Tools/scene.sh) Sources/AuditDriver.swift Tests/FlightChecks.swift -o "$p/flight"
    "$p/flight" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,Oak,TrunkLine,Pine,Birch,Foliage,FarWood,Cherry,Daylight}.swift Tests/SurfaceChecks.swift -o "$p/surface"
    "$p/surface" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,Oak,TrunkLine,Pine,Birch,Foliage,FarWood,Cherry,Daylight}.swift Tests/PineChecks.swift -o "$p/pine"
    "$p/pine" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Season,Forest,Oak,TrunkLine,Pine,Birch,Foliage,FarWood,Life,Cherry,Daylight}.swift Tests/LifeChecks.swift -o "$p/life"
    "$p/life" "$PWD/Assets"
    cp Assets/{Height,Growth}.bin "$p/"
    xcrun swiftc -swift-version 6 -O -D CHECK_COLLARS Sources/{World,Climb,Ascent,Season,Forest,Oak,TrunkLine,Pine,Birch,Foliage,FarWood,Cherry,Daylight}.swift Tests/{TrunkSlice,CollarChecks,LeafChecks}.swift -o "$p/collars"
    "$p/collars"
    Tools/inspect.sh "$p" --grips
}

# Runs by itself, because the engine check is paced against the wall clock.
sound() {
    xcrun swiftc -O -swift-version 6 -j 2 -D AUDIO_PROOF -parse-as-library $(Tools/scene.sh) Sources/{WoodlandAudio,YearSounds,Embers}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,SoundChecks,NearChecks,GraphChecks,YearChecks}.swift -o "$p/sound"
    "$p/sound" "$PWD/Assets"
}

# All of it, or only the part named in PART: motion, growth, trees or sound.
if [[ -n ${PART:-} ]]; then
  [[ $PART == motion || $PART == growth || $PART == trees || $PART == sound ]] || { echo "No part called $PART" >&2; exit 2; }
  "$PART" "$@"
  exit
fi
# The first three run side by side. Each keeps its own log, so that the output stays readable.
( set -e; motion "$@" ) > "$p/motion.log" 2>&1 & first=$!
( set -e; growth ) > "$p/growth.log" 2>&1 & second=$!
( set -e; trees ) > "$p/trees.log" 2>&1 & third=$!
failed=0
wait $first || failed=1
cat "$p/motion.log"
wait $second || failed=1
cat "$p/growth.log"
wait $third || failed=1
cat "$p/trees.log"
test $failed = 0 || exit 1
sound
