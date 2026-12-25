"""The face of the moon, drawn from the places of its seas and craters. No photograph.

    Blender's python3 -I Tools/moon.py Assets/Moon.bin

Four fifths of it are lit. One byte for each point, 128 by 128, with all the smaller sizes after it.
"""
import sys, numpy as np
N = 512
y, x = np.mgrid[0:N, 0:N]
x, y = ((x+.5)/N*2-1)*1.04, (1-(y+.5)/N*2)*1.04
r = np.hypot(x, y); z = np.sqrt(np.maximum(0, 1-r*r))
rng = np.random.default_rng(1969)
def cloud(size, power=1.0):
    """A soft noise with `size` lumps across the disc."""
    g = rng.random((size+4, size+4)); u, v = (x/1.04+1)/2*size+1, (y/1.04+1)/2*size+1
    i, j = u.astype(int), v.astype(int); a, b = u-i, v-j; a, b = a*a*(3-2*a), b*b*(3-2*b)
    return (g[j, i]*(1-a)+g[j, i+1]*a)*(1-b)+(g[j+1, i]*(1-a)+g[j+1, i+1]*a)*b
rough = cloud(6)*.4+cloud(13)*.3+cloud(29)*.2+cloud(61)*.1-.5
fine = cloud(45)*.5+cloud(95)*.3+cloud(190)*.2-.5
def at(lat, lon):
    a, b = np.radians(lat), np.radians(lon)
    return np.array([np.cos(a)*np.sin(b), np.sin(a), np.cos(a)*np.cos(b)])
def away(lat, lon):
    p = at(lat, lon); return np.degrees(np.arccos(np.clip(x*p[0]+y*p[1]+z*p[2], -1, 1)))
def step(a, b, v): t = np.clip((v-a)/(b-a), 0, 1); return t*t*(3-2*t)
# Latitude, longitude east, degrees across, depth of colour.
seas = [(33, -16, 18, .95), (28, 17, 11, .9), (8, 31, 13, 1), (17, 59, 7.5, 1), (-8, 51, 11, .85), (-15, 35, 5.5, .8),
        (-21, -17, 11, .85), (-24, -39, 6.5, .95), (18, -57, 19, .85), (3, -42, 13, .8), (-10, -23, 7.5, .7), (56, -5, 6, .7), (55, -30, 6, .7),
        (57, 22, 5, .6), (13, 4, 5, .75), (2, 1, 5, .5), (-5, -45, 11, .85), (36, -36, 9, .75), (-5, 28, 6, .6), (-3, 42, 6, .7), (44, -31, 4, .7)]
dark = np.zeros((N, N))
for lat, lon, wide, deep in seas:
    d = away(lat, lon)/wide+rough*1.15+fine*.35
    dark = np.maximum(dark, deep*(1-step(.78, 1.08, d)))
c = .88+.18*fine-.50*dark*(1+.5*rough)
# Bright young craters with rays, and a few dark floors.
for lat, lon, wide, bright, rays in [(-43, -11, 2.6, .30, 34), (9.6, -20, 2.4, .22, 11), (8, -38, 1.5, .24, 8), (23.7, -47.5, 1.5, .4, 5), (-9, 61, 3, .12, 6),
                                     (16, 47, 1.2, .3, 7), (-32, 5, 2, .1, 3), (62, 50, 2.5, .15, 9), (-20, 46, 1.5, .15, 5)]:
    d = away(lat, lon); p = at(lat, lon)
    turn = np.arctan2(y-p[1], x-p[0]); k = rng.integers(0, 9, 6)
    star = np.clip(sum(np.cos(turn*(3+n)+rng.random()*6.28*q) for n, q in enumerate(k))/3.2, 0, 1)**2
    c += bright*np.exp(-(d/wide)**2)+.42*bright*star*np.exp(-d/rays)+.12*bright*np.exp(-d/(rays*.5))
for lat, lon, wide in [(51.6, -9.3, 1.9), (-5.5, -68, 3.4)]: c -= .3*(1-step(.8, 1.1, away(lat, lon)/wide))
# The low light by the edge of the night brings out the craters of the south.
high = np.zeros((N, N))
for _ in range(420):
    lat, lon = np.degrees(np.arcsin(rng.uniform(-1, .9))), rng.uniform(-85, 85); wide = .8+3.4*rng.random()**4
    d = away(lat, lon)/wide
    high += wide*.0018*(np.exp(-((d-1)/.22)**2)-.8*np.exp(-(d/.75)**4))*(1-.75*dark)
gy, gx = np.gradient(high, 2*1.04/N); gy = -gy
n = np.stack([x-gx, y-gy, z], -1); n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
sun = np.array([.80, -.22, .56]); sun /= np.linalg.norm(sun)
# The moon gives light back almost evenly right up to its rim.
lit = step(-.03, .42, n@sun)**.8
edge = np.clip((1-r)*N/2/1.04+.5, 0, 1)
face = np.clip(c, .05, 1.2)*lit*edge/1.2
levels = []
size = N
while size > 128: face = face.reshape(size//2, 2, size//2, 2).mean((1, 3)); size //= 2
while size >= 1:
    levels.append((face*255+.5).astype(np.uint8).ravel())
    if size > 1: face = face.reshape(size//2, 2, size//2, 2).mean((1, 3))
    size //= 2
np.concatenate(levels).tofile(sys.argv[1])
