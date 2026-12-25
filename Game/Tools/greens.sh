#!/bin/bash
# greens.sh PNG... : the greens of a picture in linear light, as the photographs were measured.
for f in "$@"; do magick "$f" -resize 25% -colorspace RGB -depth 16 rgb:- | python3 -c '
import sys,array
a=array.array("H",sys.stdin.buffer.read());g=[]
for i in range(0,len(a),3):
    r,G,b=a[i:i+3]
    if G>r*1.02 and G>b*1.15 and G>300:g.append((r/G,1-b/G))
q=lambda k:[round(sorted(x[k] for x in g)[int(len(g)*s)],2) for s in(.1,.5,.9)]
print(sys.argv[1],"red/green",q(0),"1-blue/green",q(1))' "$f"; done
