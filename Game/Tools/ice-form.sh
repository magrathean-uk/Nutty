#!/bin/bash
# ice-form.sh OUT : IceForm.ktx, the cracks and bubbles in ice, worked out by ice-form.py.
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${1:?a folder for the result}
mkdir -p "$dest"
"${PYTHON:-/Applications/Blender.app/Contents/Resources/5.2/python/bin/python3.13}" -I Tools/ice-form.py "$dest/IceForm.ppm"
magick "$dest/IceForm.ppm" "PNG24:$dest/IceForm.png"
rm "$dest/IceForm.ppm"
Tools/texture.sh 6x6 data "$dest/IceForm.png" "$dest/IceForm.ktx"
