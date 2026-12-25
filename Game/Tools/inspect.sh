#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
root="$p/Inspect.app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp Assets/{*.ktx,*.bin,*.wav} "$root/Resources/"
if [[ ${DETAIL_2K:-0} == 1 ]]; then
  clang++ -O2 -std=c++23 Tools/first-mip.cpp -o "$p/strip"
  "$p/strip" Assets/Detail.ktx "$p/Detail.ktx"
  mv "$p/Detail.ktx" "$root/Resources/Detail.ktx"
fi
cat >"$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Inspect</string><key>CFBundleIdentifier</key><string>dev.nutty.Inspect</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
if [[ ${2:-} == --forest ]]; then
  Tools/mac-shaders.sh "$p" "$root/Resources"
elif [[ ${2:-} == --visibility ]]; then
  xcrun -sdk macosx metal -c -DCHECK_CULLING Sources/Forest.metal -o "$p/forest.air"
elif [[ ${2:-} == --grips ]]; then
  xcrun -sdk macosx metal -c -DCHECK_GRIPS Sources/Forest.metal -o "$p/forest.air"
else
  xcrun -sdk macosx metal -c Sources/Forest.metal -o "$p/forest.air"
fi
if [[ ${2:-} == --motion ]]; then
  xcrun -sdk macosx metal -c Tests/MotionImages.metal -o "$p/motion.air"
fi
if [[ ${2:-} != --forest ]]; then
  xcrun -sdk macosx metallib "$p/"*.air -o "$root/Resources/default.metallib"
fi
if [[ ${2:-} == --visibility ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -D CHECK_CULLING -D CHECK_COLLARS -parse-as-library \
    Sources/{World,Climb,Tilt,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,SampleRun}.swift Tests/{LineChecks,VisibilityChecks,RouteChecks}.swift -o "$root/MacOS/Inspect"
elif [[ ${2:-} == --motion ]]; then
  if [[ -n ${REFERENCE_FOREST:-} ]]; then
    # Use an unchanged shader on the fine grid across all candidates.
    # Both use the same mesh, frame layout, textures and motion.
    xcrun -sdk macosx metal -c "$REFERENCE_FOREST" -o "$p/gold.air"
    xcrun -sdk macosx metallib "$p/gold.air" -o "$root/Resources/Gold.metallib"
    shasum -a 256 "$REFERENCE_FOREST" | cut -d ' ' -f1
  fi
  xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library \
    Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,SampleRun}.swift Tests/MotionImages.swift -o "$root/MacOS/Inspect"
elif [[ ${2:-} == --forest ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library \
    Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,Presentation,Metal4Drawing,SampleRun}.swift Tests/ForestChecks.swift -o "$root/MacOS/Inspect"
elif [[ ${2:-} == --cost ]]; then
  xcrun swiftc -O -swift-version 6 -j 3 -D PROFILE_SCENE -parse-as-library \
    Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,SampleRun}.swift Tests/CostChecks.swift -o "$root/MacOS/Inspect"
elif [[ ${2:-} == --grips ]]; then
  xcrun swiftc -O -swift-version 6 -j 2 -parse-as-library Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel}.swift \
    Sources/SampleRun.swift Tests/{TrunkSlice,ArmSweep,GripChecks}.swift -o "$root/MacOS/Inspect"
else
  xcrun swiftc -O -swift-version 6 -j 3 -parse-as-library Sources/{World,Climb,Paws,Oak,Foliage,FarWood,FindModels,Flight,Daylight,SquirrelRig,Squirrel,SquirrelWaiting,ChaseView,MenuView,Weather,Ascent,Forest,Renderer,ArmsModel,BodyShade,WoodModel,FoliageModel,FarWoodModel,Life,LifeModel,Robin,RobinBody,RobinModel,Bee,BeeModel,WoodlandAudio}.swift \
    Sources/{SampleRun,RunRecord,AuditDriver}.swift Tests/{Replay,Inspect}.swift -o "$root/MacOS/Inspect"
fi
if [[ ${2:-} == --study ]]; then
  Tools/study.sh "$root" "$1"
else
  "$root/MacOS/Inspect" "$1"
  if [[ ${2:-} == --motion ]]; then
    python3 -B Tools/motion-report.py "$1"
  fi
fi
