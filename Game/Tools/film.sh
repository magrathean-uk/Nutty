#!/bin/bash
set -euo pipefail
export NUTTY_FFMPEG="$(command -v ffmpeg)"
test -x "$NUTTY_FFMPEG" || { echo "Install FFmpeg with libx264 for offline export." >&2; exit 1; }
export FRAME_WIDTH="${FRAME_WIDTH:-1080}" FRAME_HEIGHT="${FRAME_HEIGHT:-1920}"
exec "$(dirname "$0")/inspect.sh" "${1:?output directory required}"
