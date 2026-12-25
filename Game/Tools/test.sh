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
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Forest,RunRecord,HandSteering}.swift Tests/HandChecks.swift -o "$p/hand"
    "$p/hand"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/PoseTiming.swift Tests/PoseTimingChecks.swift -o "$p/pose"
    "$p/pose"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/RunLog.swift Tests/RunLogChecks.swift -o "$p/runlog"
    "$p/runlog"
    xcrun swiftc -O -whole-module-optimization -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,SampleRun}.swift Tests/DeliveryChecks.swift -o "$p/delivery"
    "$p/delivery"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt}.swift Tests/LineChecks.swift -o "$p/lines"
    "$p/lines"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Forest,RunRecord,SampleRun,AuditDriver}.swift Tests/RecordChecks.swift -o "$p/record"
    "$p/record"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/FrameAudit.swift Tests/FrameAuditChecks.swift -o "$p/scoring"
    "$p/scoring"
    python3 -B Tests/TargetChecks.py
    python3 -B Tests/ForestTimingChecks.py
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Forest,RunRecord}.swift Tests/OrbitChecks.swift -o "$p/orbit"
    "$p/orbit"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Ascent,Forest,SampleRun,AuditDriver,FrameAudit,FrameCapture}.swift Tests/CaptureChecks.swift -o "$p/test"
    "$p/test"
    xcrun swiftc -O -j 2 -swift-version 6 Sources/{World,Climb}.swift Tests/ContactChecks.swift -o "$p/contact"
    "$p/contact"
    xcrun swiftc -swift-version 6 -O Sources/{World,Climb}.swift Sources/SampleRun.swift Tests/RunChecks.swift -o "$p/run"
    "$p/run" "$@"
}

# How the endless wood grows, how fast it is climbed, and whether every stretch is fair. The longest.
growth() {
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Forest,SampleRun}.swift Tests/AscentChecks.swift -o "$p/ascent"
    "$p/ascent"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Forest}.swift Tests/ForestTreeChecks.swift -o "$p/forest"
    "$p/forest"
    xcrun swiftc -O -j 2 -swift-version 6 -parse-as-library Sources/{World,Climb,Tilt,Ascent,Forest}.swift Tests/SpeedChecks.swift -o "$p/speed"
    "$p/speed"
    xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library Sources/{World,Climb,Ascent,Forest,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Renderer,BodyShade,ArmsModel,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel}.swift Tests/GaitChecks.swift -o "$p/gait"
    "$p/gait"
}

# Trees, the leap and the paws on the bark.
trees() {
    xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel}.swift Sources/SampleRun.swift Tests/PlantChecks.swift -o "$p/plant"
    "$p/plant" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 3 -parse-as-library Sources/{World,Climb,Ascent,Forest,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,AuditDriver}.swift Tests/FlightChecks.swift -o "$p/flight"
    "$p/flight" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Oak,Foliage,FarWood}.swift Tests/SurfaceChecks.swift -o "$p/surface"
    "$p/surface" "$PWD/Assets"
    xcrun swiftc -swift-version 6 -O -j 2 -parse-as-library Sources/{World,Climb,Ascent,Forest,Oak,Foliage,FarWood,Life}.swift Tests/LifeChecks.swift -o "$p/life"
    "$p/life" "$PWD/Assets"
    cp Assets/{Height,Growth}.bin "$p/"
    xcrun swiftc -swift-version 6 -O -D CHECK_COLLARS Sources/{World,Climb,Oak,Foliage,FarWood}.swift Tests/{TrunkSlice,CollarChecks,LeafChecks}.swift -o "$p/collars"
    "$p/collars"
    Tools/inspect.sh "$p" --grips
}

# Runs by itself, because the engine check is paced against the wall clock.
sound() {
    xcrun swiftc -O -swift-version 6 -j 2 -D AUDIO_PROOF -parse-as-library Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,WoodlandAudio}.swift Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,SoundChecks,NearChecks,GraphChecks}.swift -o "$p/sound"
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
