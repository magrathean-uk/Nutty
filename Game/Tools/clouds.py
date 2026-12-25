"""One picture of both skies of clouds, for Tools/clouds.sh.

    Blender's python3 -I Tools/clouds.py FOLDER OUT.png SIZE

FOLDER holds the traced half domes: KIND-sky.exr, lit evenly from all sides, and KIND-ANGLE.exr, lit by the
sun alone. Above is fair weather, below the broken grey of a shower. On the left are the even light, the
sun at 68 and at 45 degrees and the cover, on the right the sun at 25, 12, 4 and -3 degrees. Every light is
kept as a square root. Sky.h has the same measures.
"""
import sys, os, numpy as np, OpenImageIO as oiio

folder, out, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
EVEN, SUN = 1.2, 2.5
def read(kind, angle):
    """Falls back on the nearest angle there is."""
    order = [68, 50, 45, 25, 12, 4, -3]
    for a in [angle] if angle == 'sky' else sorted(order, key=lambda x: abs(x-angle)):
        path = f'{folder}/{kind}-{a}.exr'
        if not os.path.exists(path): continue
        if a != angle: print(kind, angle, 'taken from', a)
        buf = oiio.ImageBuf(path)
        if buf.spec().width != size: buf = oiio.ImageBufAlgo.resize(buf, roi=oiio.ROI(0, size, 0, size, 0, 1, 0, 4))
        return buf.get_pixels('float')
    raise SystemExit(f'{kind}-{angle}.exr is missing')
y, x = np.mgrid[0:size, 0:size]
far = np.hypot((x+.5)/size*2-1, (y+.5)/size*2-1)
def spread(a):
    """Carries the rim on outwards, or it would darken where the picture is looked up at the horizon."""
    inner = np.minimum(1, .992/np.maximum(far, 1e-6))
    u, v = (((x+.5)/size*2-1)*inner+1)/2*size, (((y+.5)/size*2-1)*inner+1)/2*size
    return np.where((far > .992)[..., None], a[np.clip(v.astype(int), 0, size-1), np.clip(u.astype(int), 0, size-1)], a)
def light(a, most):
    v = np.maximum(a[..., :3]@np.array([.2126, .7152, .0722], np.float32), 0)
    print('  most', v[far < .99].max(), 'over', (v[far < .99] > most).mean())
    return np.sqrt(np.clip(v/most, 0, 1))
rows = []
for kind in ['fair', 'grey']:
    even = spread(read(kind, 'sky'))
    lit = {a: light(spread(read(kind, a)), SUN) for a in [68, 45, 25, 12, 4, -3]}
    left = np.stack([light(even, EVEN), lit[68], lit[45], np.clip(even[..., 3], 0, 1)], -1)
    rows.append(np.concatenate([left, np.stack([lit[25], lit[12], lit[4], lit[-3]], -1)], 1))
image = np.concatenate(rows, 0).astype(np.float32)
spec = oiio.ImageSpec(size*2, size*2, 4, 'uint16')
spec.attribute('oiio:UnassociatedAlpha', 1)
spec.attribute('png:compressionLevel', 1)
spec.channelnames = ('R', 'G', 'B', 'A')
file = oiio.ImageOutput.create(out)
file.open(out, spec)
file.write_image(image.copy(order='C'))
file.close()
