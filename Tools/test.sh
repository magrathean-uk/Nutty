#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
xcrun swiftc -swift-version 5 -O Sources/Tilt.swift Tests/TiltChecks.swift -o "$p/tilt"
"$p/tilt"
xcrun swiftc -O -j 2 -swift-version 5 -parse-as-library Sources/{World,Climb,Tilt}.swift Tests/TiltRouteChecks.swift -o "$p/route"
"$p/route"
xcrun swiftc -O -j 2 -swift-version 5 -parse-as-library Sources/{World,Climb,RunRecord,HandSteering}.swift Tests/HandChecks.swift -o "$p/hand"
"$p/hand"
xcrun swiftc -O -j 2 -swift-version 5 -parse-as-library Sources/{World,Climb,Tilt}.swift Tests/LineChecks.swift -o "$p/lines"
"$p/lines"
xcrun swiftc -O -j 2 -swift-version 5 -parse-as-library Sources/{World,Climb,Tilt,RunRecord,SampleRun}.swift Tests/RecordChecks.swift -o "$p/record"
"$p/record"
xcrun swiftc -O -j 2 -swift-version 5 -parse-as-library Sources/FrameAudit.swift Tests/FrameAuditChecks.swift -o "$p/scoring"
"$p/scoring"
python3 -B Tests/TargetChecks.py
xcrun swiftc -O -j 2 -swift-version 5 -parse-as-library Sources/{World,Climb,SampleRun,FrameAudit,FrameCapture}.swift Tests/CaptureChecks.swift -o "$p/test"
"$p/test"
xcrun swiftc -swift-version 5 -O -j 3 -parse-as-library Sources/{World,Climb,Paws,Oak,Renderer}.swift Sources/SampleRun.swift Tests/PlantChecks.swift -o "$p/plant"
"$p/plant" "$PWD/Assets"
xcrun swiftc -swift-version 5 -O -j 2 -parse-as-library Sources/{World,Oak}.swift Tests/SurfaceChecks.swift -o "$p/surface"
"$p/surface" "$PWD/Assets"
xcrun swiftc -O -swift-version 5 -j 2 -D AUDIO_PROOF -parse-as-library Sources/{World,Climb,Paws,Oak,Renderer,WoodlandAudio}.swift Sources/{SampleRun,RunRecord}.swift Tests/{Replay,SoundChecks,GraphChecks}.swift -o "$p/sound"
"$p/sound" "$PWD/Assets"
cp Assets/{Height,Growth}.bin "$p/"
xcrun swiftc -swift-version 5 -O -D CHECK_COLLARS Sources/{World,Climb,Oak}.swift Tests/{TrunkSlice,CollarChecks}.swift -o "$p/collars"
"$p/collars"
Tools/inspect.sh "$p" --grips
xcrun swiftc -O -j 2 -swift-version 5 Sources/{World,Climb}.swift Tests/ContactChecks.swift -o "$p/contact"
"$p/contact"
xcrun swiftc -swift-version 5 -O Sources/{World,Climb}.swift Sources/SampleRun.swift Tests/RunChecks.swift -o "$p/run"
"$p/run" "$@"
