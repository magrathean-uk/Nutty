"""Does what one sees of a slippery place cover what slides? No picture is needed: it works out Patch.cover in
Season.swift and the level at which Slick.h lets moss, ice and water begin, over many places and numbers of the bark.

    python3 -I Tools/slick-check.py

It prints, for the smallest and the largest place, how far inside or outside the line of the rules the edge of the
picture lies, in centimetres. The formulas are read from the sources, so a change there is seen here.
"""
import re, math, random
from pathlib import Path
src = (Path(__file__).parent.parent/'Sources/Slick.h').read_text()
def body(name): return re.search(r'inline float '+name+r'\([^)]*\) \{\s*return (.*?);\s*\}', src).group(1)
def python(t):
    t = re.sub(r'(\d+\.?\d*|\.\d+)f\b', r'\1', t)
    return t.replace('length(chart)', 'r')
def smoothstep(a, b, x):
    t = min(1, max(0, (x-a)/(b-a))); return t*t*(3-2*t)
slickReach = float(re.search(r'slickReach=([\d.]+)f', src).group(1))
inside = eval('lambda r: '+python(body('slickInside')), globals())
moss = eval('lambda inside,h,broad,fine: '+python(body('mossLevel')), globals())
glaze = eval('lambda inside,h,a,b: '+python(body('glazeLevel')), globals())
def cover(r): return 1-smoothstep(.72, 1, r)
random.seed(7)
def edges(level):
    out = []
    for _ in range(4000):
        # The furrows and plates of an oak, and the slow and quick numbers of the pictures as they are spread.
        h = min(1, max(0, random.gauss(.58, .20)))
        p, q = (min(1, max(0, random.gauss(.5, .13))) for _ in range(2))
        r = 0.0
        while r < slickReach and level(inside(r), h, p, q) > 0: r += .005
        out.append(r)
    return sorted(out)
for name, level in (('moss', lambda i, h, p, q: moss(i, h, p, q)), ('ice', lambda i, h, p, q: glaze(i, h, q, p))):
    e = edges(level); at = lambda s: e[int(s*(len(e)-1))]
    # Below this share of the slide nobody notices that it slides.
    felt = next(r/200 for r in range(200) if cover(r/200) < .10)
    print(name, 'edge at', *('%.2f' % at(s) for s in (.05, .25, .5, .75, .95)), 'of the size; one tenth of the slide is left at %.2f' % felt)
    for wide in (.18, .30): print('   half width %2.0f cm: middle of the edge %+.1f cm, from %+.1f to %+.1f' % (wide*100, *((at(s)-1)*wide*100 for s in (.5, .05, .95))))
