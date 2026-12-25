#!/bin/bash
# clouds.sh FOLDER [SIZE] : Assets/Clouds.ktx from the traced half domes in FOLDER. See clouds.py.
set -euo pipefail
cd "$(dirname "$0")/.."
python=$(echo /Applications/Blender.app/Contents/Resources/*/python/bin/python3.[0-9]*)
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
"$python" -I Tools/clouds.py "$1" "$p/clouds.png" "${2:-2048}"
WRAP=Clamp Tools/texture.sh 5x5 data "$p/clouds.png" "$p/clouds.ktx"
mv "$p/clouds.ktx" Assets/Clouds.ktx
ls -l Assets/Clouds.ktx
