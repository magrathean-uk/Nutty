#!/bin/bash
# Compile the same pair of libraries as the application for standalone Mac tests.
set -euo pipefail
scratch=${1:?provide a temporary directory}
resources=${2:?provide the bundle resource directory}
xcrun --sdk macosx metal -target air64-apple-macos14.0 -std=metal3.1 \
    -c Sources/Forest.metal -o "$scratch/forest.air"
xcrun --sdk macosx metallib "$scratch/forest.air" -o "$resources/default.metallib"
PLATFORM_NAME=macosx SCRIPT_INPUT_FILE_1=Sources/Forest.metal \
    SCRIPT_OUTPUT_FILE_0="$scratch/forest41.air" SCRIPT_OUTPUT_FILE_1="$resources/Forest41.metallib" \
    /bin/bash Tools/modern-shaders.sh
