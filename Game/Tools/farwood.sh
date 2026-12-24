#!/bin/bash
# The trees, leaf sprays, middle distance and floor of the far wood. Offline only.
#   Tools/farwood.sh LEAF_ATLAS_FOLDER BARK_SCAN [STAGE...]
set -euo pipefail
cd "$(dirname "$0")/.."
leaves=$1 bark=$2; shift 2
stages=("$@"); [[ $# -gt 0 ]] || stages=(meshes sprays strip floor clouds)
work=.build-cache/farwood
mkdir -p "$work"
blender=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}
for stage in "${stages[@]}"; do
  "$blender" -b --factory-startup --python-exit-code 1 -P Tools/farwood.py -- "$stage" "$PWD/$work" "$leaves" "$bark" |
    grep -v "^Fra:\|Sample\|^Saved\|^ *$" || exit 1
  case $stage in
    meshes) cp "$work/FarOaks.bin" Assets/ ;;
    sprays) WRAP=Clamp Tools/texture.sh 4x4 data "$work/Sprays.png" Assets/FarSprays.ktx ;;
    strip)  Tools/texture.sh 5x5 data "$work/Strip.png" Assets/FarStrip.ktx ;;
    # The clouds lie in the alpha of the floor, so they come after it.
    floor)  ;;
    clouds) Tools/texture.sh 5x5 cutout "$work/Floor.png" Assets/FarFloor.ktx ;;
  esac
done
ls -la Assets/Far*
