"""What is shut up in ice, as a tile of 50 cm by 50 cm that meets itself on all sides: white cracks in red, bubbles in
green. Slick.h reads it once for each pixel instead of working the cells out there.

    python3 -I Tools/ice-form.py OUT.ppm [SIZE]
"""
import sys
import numpy as np
out, size = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 2048
wide = .50
rng = np.random.default_rng(29)
at = (np.arange(size)+.5)/size
x, y = np.meshgrid(at, at)

def smooth(a, b, v):
    t = np.clip((v-a)/(b-a), 0, 1)
    return t*t*(3-2*t)
def waves(least, most, count):
    """A slow number that repeats with the tile, between about -1 and 1."""
    v = np.zeros_like(x)
    for _ in range(count):
        u, w = rng.integers(-most, most+1, 2)
        if abs(u)+abs(w) < least: u = least
        v += np.sin(2*np.pi*(u*x+w*y)+rng.uniform(0, 6.28))/np.sqrt(count/2)
    return v
def cells(across, up, bend):
    """How far a place is from the seam between two cells in metres, and a number that belongs to that seam alone."""
    p, q = rng.uniform(.04, .96, (2, up, across))
    u = ((x+bend*waves(2, 9, 7)+bend*.35*waves(12, 34, 7))%1)*across
    v = ((y+bend*waves(2, 9, 7)+bend*.35*waves(12, 34, 7))%1)*up
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    near, next_ = np.full(x.shape, 9.), np.full(x.shape, 9.)
    one, two = np.zeros(x.shape, int), np.zeros(x.shape, int)
    for m in range(-2, 3):
        for n in range(-2, 3):
            k, l = (i+m)%across, (j+n)%up
            # Ice cracks more along the way it hangs than across it.
            d = np.hypot((i+m+p[l, k]-u)/across, (j+n+q[l, k]-v)/up*.72)
            here, first = l*across+k, d < near
            second = ~first & (d < next_)
            two = np.where(first, one, np.where(second, here, two))
            next_ = np.where(first, near, np.where(second, d, next_))
            one, near = np.where(first, here, one), np.where(first, d, near)
    own = rng.uniform(size=(up*across, up*across))
    return (next_-near)*.5*wide, own[np.minimum(one, two), np.maximum(one, two)]

far, own = cells(8, 7, .0035)
# Each crack has a breadth of its own, runs out here and there, and is dull to one side.
breadth = (.00042+.00080*own**3)*np.clip(1+.30*waves(6, 26, 9), .5, 1.5)
crack = (1-smooth(.2, 1, far/np.maximum(breadth, .00012)))*(own > .28)*smooth(-1.3, -.3, waves(2, 7, 8))
crack += .13*(1-smooth(0, .010, far))**2*(own > .60)
far, own = cells(25, 21, .0025)
fine = (1-smooth(.15, 1, far/.00036))*(own > .50)*smooth(-.4, .5, waves(2, 8, 8))
lines = np.clip(crack+.55*fine, 0, 1)

bubbles = np.zeros_like(x)
for _ in range(2600):
    # Most are as fine as a needle's point, few as large as a lentil, and all are drawn out a little upwards.
    r = (.00030+.00150*rng.uniform()**5)/wide
    cx, cy, long = *rng.uniform(size=2), rng.uniform(1, 1.8)
    n = int(r*long*size)+3
    i, j = int(cx*size)+np.arange(-n, n+1), int(cy*size)+np.arange(-n, n+1)
    dx, dy = np.meshgrid((i+.5)/size-cx, (j+.5)/size-cy)
    t = np.hypot(dx/r, dy/(r*long))
    one = (1-smooth(.80, 1.10, t))*(.35+.65*smooth(.3, .9, t))
    grid = np.ix_(j%size, i%size)
    bubbles[grid] = np.maximum(bubbles[grid], one)

with open(out, 'wb') as file:
    file.write(b'P6 %d %d 255\n' % (size, size))
    file.write((np.stack([lines, bubbles, np.zeros_like(x)], 2)*255+.5).astype(np.uint8).tobytes())
