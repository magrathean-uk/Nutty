#!/usr/bin/env python3
"""ring-check.py [Assets/RingWood.bin] : does anything float? Every leaf must hold on to wood, every piece of wood must
begin on another one or in its trunk, and none may reach into the clearing where the climb is. Takes seconds.

Without numpy use the Python that comes with Blender: Blender.app/Contents/Resources/5.2/python/bin/python3.13"""
import math, struct, sys
import numpy as np

b = open(sys.argv[1] if len(sys.argv) > 1 else "Assets/RingWood.bin", "rb").read()
magic, chunks, joints, leaves = struct.unpack("<4I", b[:16])
assert magic == 0x474E4952
at = 48+chunks*48
C = np.frombuffer(b, np.dtype([("i", "<u4", 8), ("f", "<f4", 4)]), chunks, 48)
J = np.frombuffer(b, np.dtype([("p", "<f4", 3), ("r", "<f4"), ("q", "<f4", 4), ("along", "<f4"), ("light", "u1", 8), ("mark", "<u4")]), joints, at)
L = np.frombuffer(b, np.dtype([("p", "<u2", 3), ("size", "u1"), ("own", "u1"), ("q", "<i2", 4), ("light", "u1", 8)]), leaves, at+joints*48)
assert len(b) == at+joints*48+leaves*24

def ring():
    s = 0x51F0A6C3
    def draw():
        nonlocal s
        s = (s*1664525+1013904223) & 0xFFFFFFFF
        return (s >> 8)/16777216
    for i in range(19):
        near, step = i < 10, 2*math.pi/(10 if i < 10 else 9)
        a = i*step+.6*step*(draw()-.5)+(0 if near else .3)
        far = 11.4+1.8*draw() if near else 14.5+5*draw()
        draw(); draw(); draw(); offset = 8*draw(); draw()
        yield math.sin(a)*far, math.cos(a)*far, offset
trees = list(ring())

def gap(points, a, z, own=None, piece=None):
    """From each point to the nearest of the pieces a-z. Those of its own number do not count."""
    order = np.argsort(points[:, 1]); best = np.full(len(points), 9.0)
    low, high = np.minimum(a, z), np.maximum(a, z)
    for k in range(0, len(points), 128):
        who = order[k:k+128]; p = points[who]
        # Only what passes within reach of these points.
        near = np.nonzero(((low < p.max(0)+.1) & (high > p.min(0)-.1)).all(1))[0]
        if not len(near): continue
        e = a[near]; d = z[near]-e; q = p[:, None]-e
        t = np.clip((q*d).sum(-1)/np.maximum((d*d).sum(-1), 1e-12), 0, 1)
        far = ((q-d*t[..., None])**2).sum(-1)
        if own is not None: far[piece[near][None] == own[who][:, None]] = 81
        best[who] = np.sqrt(far.min(1))
    return best

worst = {"leaf": 0.0, "twig": 0.0}; loose = {"leaf": 0, "twig": 0}; nearest = 99.0; widest = 0.0; most = 0
for c in C:
    tree, part, kind, j, tubes, twigs, l, n = (int(x) for x in c["i"])
    bones = J[j:j+tubes+twigs]; first = (bones["mark"] & 1) == 1
    p = bones["p"].astype(float); k = np.nonzero(~first)[0]; a, z = p[k-1], p[k]
    leaf = L[l:l+n]["p"]/65535.0*np.array((16, 20, 16))-np.array((8, 4, 8))
    if n:
        d = gap(leaf, a, z); worst["leaf"] = max(worst["leaf"], d.max()); loose["leaf"] += int((d > .05).sum())
        tips = leaf
    # The first joint of a piece, against all the others. A limb begins at the middle of its trunk.
    begin = np.nonzero(first)[0]
    piece = np.cumsum(first)[k]-1
    held = gap(p[begin], a, z, np.arange(len(begin)), piece)
    for d, s in zip(held, begin):
        if d <= .05: worst["twig"] = max(worst["twig"], d); continue
        y = trees[tree][2]+(0 if part == 2 else part*8)+bones["light"][s][6]/255*8
        axis = (.30*math.sin(y*.392699+tree*1.7)+.11*math.sin(y*.785398+3.91*tree), .27*math.cos(y*.392699+2.72*tree)+.12*math.sin(y*.785398+1.7*tree))
        if math.hypot(p[s][0]-axis[0], p[s][2]-axis[1]) < .06: continue
        worst["twig"] = max(worst["twig"], d); loose["twig"] += 1
    out = np.concatenate([p, leaf]) if n else p
    nearest = min(nearest, np.hypot(out[:, 0]+trees[tree][0], out[:, 2]+trees[tree][1]).min())
    widest = max(widest, np.hypot(out[:, 0], out[:, 2]).max()); most = max(most, n)
print(f"{chunks} chunks, {joints} joints, {leaves} leaves and shoots, at most {most} in a chunk, {len(b)/1e6:.1f} MB")
print(f"furthest a leaf holds on from wood {worst['leaf']*1000:.0f} mm, loose {loose['leaf']}; a twig from its stem {worst['twig']*1000:.0f} mm, loose {loose['twig']}")
print(f"nearest to the trunk of the climb {nearest:.2f} m, furthest from its own {widest:.2f} m")
sys.exit(1 if loose["leaf"]+loose["twig"] > 0 or nearest < 5.9 or widest > 7 else 0)
