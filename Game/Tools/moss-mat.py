"""A closed tile of the moss that hangs down old bark, 0.18 m wide: thousands of flat feathered shoots of Hypnum, one
over the other like tiles on a roof, each braided from small bent leaves. Down the picture is down the trunk.

    Blender's python3 -I Tools/moss-mat.py OUT.png

Slopes, height and how young the shoot is there go out in one picture, as in Tools/Cushion.cpp. Its tips are young.
"""
import sys, math, struct, zlib
import numpy as np

N, WIDE = 2048, 180.0
MM = N/WIDE
rng = np.random.default_rng(0x51f3)
buffer = np.zeros(N*N, np.uint32)

def stamp(x, y, z, turn, long, wide, young):
    """Leaves as pointed drops, highest along the middle. All of about one size go down together."""
    r = int(math.ceil(float(long.max())))
    v, u = np.mgrid[-r:r+1, -r:r+1]
    for a in range(0, len(x), 20000):
        s = slice(a, a+20000)
        ix, iy = np.floor(x[s]).astype(int), np.floor(y[s]).astype(int)
        dx, dy = u[None]-(x[s]-ix)[:, None, None], v[None]-(y[s]-iy)[:, None, None]
        c, d = np.cos(turn[s])[:, None, None], np.sin(turn[s])[:, None, None]
        t, w = (dx*c+dy*d)/long[s][:, None, None], (dy*c-dx*d)/wide[s][:, None, None]
        # Widest a third of the way along, and drawn out to a hair.
        girth = np.clip(1-np.abs(t), 0, 1)**0.8*np.where(t > 0, 1-0.45*t, 1)
        inside = (np.abs(w) < girth) & (np.abs(t) < 1)
        high = z[s][:, None, None]+0.16*t-0.38*(w/np.maximum(girth, .05))**2
        code = (np.clip(high/6.5, 0, 1)*65535).astype(np.uint32) << 8 | (np.clip(young[s][:, None, None]+0.10*t, 0, 1)*255).astype(np.uint32)
        at = ((iy[:, None, None]+v[None]) & (N-1))*N+((ix[:, None, None]+u[None]) & (N-1))
        np.maximum.at(buffer, at[inside], code[inside])

def hills(x, y):
    k = 2*math.pi/N
    return .5+.20*np.sin(k*(2*x+y)+1.3*np.sin(k*2*y))+.17*np.sin(k*(3*y-4*x)+1.7*np.sin(k*3*x))+.13*np.sin(k*(7*x+5*y)+1+2*np.sin(k*4*y))

shoots = 1500
lots = {k: [] for k in 'xyztlwa'}
def put(x, y, z, t, l, w, a):
    for k, q in zip('xyztlwa', (x, y, z, t, l, w, a)): lots[k].append(np.broadcast_to(q, np.shape(x)).ravel())
for n in range(shoots):
    x0, y0 = rng.random(2)*N
    long, base = rng.uniform(16, 34), 2.2*float(hills(x0, y0))+1.6*rng.random()
    way, bend, own = math.pi/2+rng.normal(0, .42), rng.normal(0, .55), rng.uniform(-.12, .12)
    s = np.arange(0, long, .42)
    turn = way+bend*(s/long)**1.5
    px, py = x0+np.cumsum(np.cos(turn))*.42*MM, y0+np.cumsum(np.sin(turn))*.42*MM
    pz = base+.9+.5*np.sin(s/long*2.8)-.5*(s/long)**2
    age = .22+.55*(s/long)**1.6+own
    # The stem, a braid of leaves to both sides.
    for hand in (-1, 1):
        put(px+hand*.22*MM*np.cos(turn+1.57), py+hand*.22*MM*np.sin(turn+1.57), pz, turn+hand*.55, .80*MM, .30*MM, age)
    # Branches in two ranks, longest in the lower middle and closing up to the tip.
    at = np.arange(1.2, long-1, .95)
    for hand in (-1, 1):
        for b in at+rng.uniform(-.25, .25, len(at)):
            share = b/long
            reach = (2.2+4.6*math.sin(math.pi*min(1, .12+.88*share))**.8)*rng.uniform(.7, 1.1)
            j = min(len(s)-1, max(0, int(b/.42)))
            q = np.arange(0, reach, .36)
            a = turn[j]+hand*(1.05-.55*q/reach+rng.normal(0, .12))
            bx, by = px[j]+np.cumsum(np.cos(a))*.36*MM, py[j]+np.cumsum(np.sin(a))*.36*MM
            bz = pz[j]-.12-.30*(q/reach)**2+.18*rng.random()
            small = 1-.45*q/reach
            for side in (-1, 1):
                put(bx+side*.13*MM*np.cos(a+1.57), by+side*.13*MM*np.sin(a+1.57), bz, a+side*.5+hand*.15, .58*MM*small, .21*MM*small, age[j]+.10+.42*(q/reach)**1.4)
x, y, z, t, l, w, a = (np.concatenate(lots[k]).astype(np.float32) for k in 'xyztlwa')
order = np.argsort(l); parts = np.array_split(order, 6)
for p in parts: stamp(x[p], y[p], z[p], t[p], l[p], w[p], a[p])

h, young = (buffer >> 8).astype(np.float32).reshape(N, N)/65535*6.5, (buffer & 255).astype(np.float32).reshape(N, N)/255
top = float(h.max())
sx, sy = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*MM/2*.42, (np.roll(h, -1, 0)-np.roll(h, 1, 0))*MM/2*.42
l = 1/np.sqrt(1+sx*sx+sy*sy)
out = np.stack([.5-.5*sx*l, .5-.5*sy*l, h/top, young], -1)
data = (np.clip(out, 0, 1)*255+.5).astype(np.uint8)
def chunk(k, d): return struct.pack('>I', len(d))+k+d+struct.pack('>I', zlib.crc32(k+d))
raw = np.concatenate([np.zeros((N, 1), np.uint8), data.reshape(N, -1)], 1).tobytes()
open(sys.argv[1], 'wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR', struct.pack('>IIBBBBB', N, N, 8, 6, 0, 0, 0))+chunk(b'IDAT', zlib.compress(raw, 3))+chunk(b'IEND', b''))
print('leaves', len(x), 'tallest %.2f mm' % top, 'bare %.3f' % float((h <= 0).mean()))
