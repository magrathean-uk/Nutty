#!/bin/bash
# A KTX1 file with native ASTC blocks and a complete mip chain. Never flip on load.
set -euo pipefail
options=(--file_format=KTX --compression_format="ASTC$1" --compression_quality="${QUALITY:-Production}"
         --wrap_mode="${WRAP:-Repeat}" --mipmap_filter=Kaiser --disable_annotation)
case "$2" in
  colour) options+=(--srgb_format --gamma_in=sRGB --gamma_out=sRGB) ;;
  cutout) options+=(--srgb_format --gamma_in=sRGB --gamma_out=sRGB --alpha_mode=Preserve) ;;
  data)   options+=(--alpha_mode=Preserve ${WEIGHT:+--channel_weighting=$WEIGHT}) ;;
  *) echo "choose colour, cutout, or data" >&2; exit 1 ;;
esac
xcrun TextureConverter "${options[@]}" --time --output="$4" "$3"
