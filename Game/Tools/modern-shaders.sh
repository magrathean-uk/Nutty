#!/bin/bash
# The ordinary Compile Sources phase builds default.metallib for the deployment
# minimum. This additional library is loaded only on Metal 4 hardware on OS 27+.
set -euo pipefail
case "$PLATFORM_NAME" in
    iphoneos)         target=ios27.0 ;;
    iphonesimulator)  target=ios27.0-simulator ;;
    appletvos)        target=tvos27.0 ;;
    appletvsimulator) target=tvos27.0-simulator ;;
    macosx)           target=macos27.0 ;;
    *) echo "Unsupported shader platform $PLATFORM_NAME" >&2; exit 1 ;;
esac
xcrun --sdk "$PLATFORM_NAME" metal -target "air64-apple-$target" -std=metal4.1 \
    -c "$SCRIPT_INPUT_FILE_1" -o "$SCRIPT_OUTPUT_FILE_0"
xcrun --sdk "$PLATFORM_NAME" metallib "$SCRIPT_OUTPUT_FILE_0" -o "$SCRIPT_OUTPUT_FILE_1"
