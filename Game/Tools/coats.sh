#!/bin/bash
# coats.sh OUT : the squirrel in each coat of Sources/Coats.swift, on the start screen, from behind and as its
# own arms. ONLY=menu, behind or eyes takes one of them. All settings of look.sh hold.
set -euo pipefail
cd "$(dirname "$0")/.."
COATS=$(python3 - <<'P'
import re
lines=[]
for line in re.findall(r'case \.\w+: (CoatPaint\(.*\)|\.chestnut)\n',open('Sources/Coats.swift').read()):
    at={'body':[1,1,1,0],'tail':[1,1,1,0],'flank':[1,1,1,0]}
    for name,numbers in re.findall(r'(\w+):\[([^\]]*)\]',line): at[name]=[float(x) for x in numbers.split(',')]
    lines.append(','.join(map(str,at['body'][:3]+at['tail'][:3]+at['flank'])))
print(';'.join(lines))
P
)
export COATS FRAME_WIDTH=${FRAME_WIDTH:-603} FRAME_HEIGHT=${FRAME_HEIGHT:-1311}
place=${PLACE:-1,24.3,0.4,9}
for view in ${ONLY:-menu behind eyes}; do
  mkdir -p "$1/$view"
  case $view in
    menu) MENU_VIEWS=1 Tools/look.sh "$1/$view" ;;
    behind) AT="$place,1" Tools/look.sh "$1/$view" ;;
    eyes) AT="$place,0" Tools/look.sh "$1/$view" ;;
  esac
  magick montage "$1/$view/pose-"[0-7].png -tile 4x2 -geometry +4+4 "$1/$view.png"
done
