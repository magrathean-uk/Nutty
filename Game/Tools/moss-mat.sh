#!/bin/bash
# The hanging moss. $1 is the folder that receives MossMat.ktx. PREVIEW=folder keeps the picture as well.
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d "${TMPDIR:-/tmp}/nutty-mossmat.XXXXXXXX")
trap 'rm -rf "$t"' EXIT
"${PYTHON:-/Applications/Blender.app/Contents/Resources/5.2/python/bin/python3.13}" -I Tools/moss-mat.py "$t/MossMat.png"
[[ -z ${PREVIEW:-} ]] || cp "$t/MossMat.png" "$PREVIEW/"
WEIGHT=Linear Tools/texture.sh 4x4 data "$t/MossMat.png" "$1/MossMat.ktx"
