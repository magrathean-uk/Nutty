#!/bin/bash
# Compare the actual packaged data with the renderer inputs. Run on the build
# Mac for a phone, simulator, TV or Mac bundle. Does not launch or sign it.
set -euo pipefail
if (( $# == 0 )); then
  echo 'Supply the path to one or more built Nutty.app bundles.' >&2
  exit 2
fi
base="$(cd "$(dirname "$0")/.." && pwd)/Assets"
for app in "$@"; do
  if [[ -d "$app/Contents/Resources" ]]; then
    root="$app/Contents"
    resources="$root/Resources"
    binary="$root/MacOS/Nutty"
  else
    root="$app"
    resources="$root"
    binary="$root/Nutty"
  fi
  if [[ ! -x "$binary" || ! -s "$resources/default.metallib" || ! -s "$resources/Forest41.metallib" ]]; then
    echo "Missing executable or Metal library in $app" >&2
    exit 1
  fi
  platform=$(plutil -extract DTPlatformName raw "$root/Info.plist")
  # Xcode drops an INFOPLIST_KEY_ setting it does not know without a warning,
  # so read the hand-written keys back from the built app. Without the first one
  # an iPhone stays at 60 Hz.
  case $platform in
    iphone*) keys='CADisableMinimumFrameDurationOnPhone LSSupportsGameMode';;
    macosx) keys=LSSupportsGameMode;;
    *) keys=;;
  esac
  for key in $keys; do
    if [[ $(plutil -extract "$key" raw "$root/Info.plist" 2>/dev/null) != true ]]; then
      echo "$platform Info.plist has no $key" >&2
      exit 1
    fi
  done
  # The black box of Recorder.swift belongs on our own phones and nowhere else. A build for the store must not have it.
  box=$(plutil -extract NuttyDiagnostics raw "$root/Info.plist" 2>/dev/null || true)
  if [[ -n $box && $box != "${NUTTY_DIAGNOSTICS:-}" ]]; then
    echo "$platform has the black box on ($box). Say NUTTY_DIAGNOSTICS=$box in front if that is meant." >&2
    exit 1
  fi
  count=0
  for path in "$base"/*; do
    file="${path##*/}"
    if ! cmp -s "$path" "$resources/$file"; then
      echo "$platform missing or altered resource $file" >&2
      exit 1
    fi
    count=$((count+1))
  done
  printf '%s %s · %d matching resources\n' "$platform" "$(lipo -archs "$binary")" "$count"
done
