#!/bin/bash
# phone-draw.sh OUT "PLACE" SEED TEMPO WIDTH HEIGHT SAMPLES : draws on this Mac what the phone drew at a slow moment, with
# the same size and samples, and says what it takes here. The page of phone-read.sh has the whole line ready. PLACE is
# "tree,height,angle,metres climbed,behind", or menu for the start screen. NEXT=1 has the next tree beside it, as before a
# leap, and COST=1 also times every stage, which builds another program first. The phone needs about three times as long.
set -euo pipefail
cd "$(dirname "$0")/.."
(( $# == 7 )) || { sed -n '2,5p' "$0" | cut -c3-; exit 2; }
out=$1 place=$2
export SEED=$3 TEMPO=$4 FRAME_WIDTH=$5 FRAME_HEIGHT=$6 NUTTY_SAMPLES=$7
if [[ $place == menu ]]; then export MENU_VIEWS=1; else export AT="$place"; fi
quick=/Users/bolyki/dev/work/Nutty/graphics-20261224/material/look-now.sh
if [[ -x $quick ]]; then "$quick" "$out"; else Tools/look.sh "$out"; fi
[[ ${COST:-0} == 1 ]] || exit 0
[[ $place == menu ]] && view=menu || view=eyes
[[ $place == *,1 ]] && view=behind
COST_VIEW=$view LOOPS=1 Tools/cost.sh "$out/cost"
