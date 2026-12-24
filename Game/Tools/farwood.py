# Grows the oaks of the far wood and bakes their pictures. Offline only:
#   blender -b --factory-startup -P Tools/farwood.py -- STAGE OUT LEAVES BARK
# STAGE is meshes, sprays, strip or floor. LEAVES is the folder of the finished leaf atlas, BARK the
# colour scan of the oak. Tools/farwood.sh runs all of it and packs the result.
#
# The pictures hold no colour. Red is what the sun gives back, green what the sky does, blue is 1 on
# leaves and 0 on wood, and alpha is coverage. So one picture serves noon, dusk, night and autumn.
import bpy, sys, math, random, struct, os
import numpy as np
from mathutils import Vector as V, Matrix

stage, out, LEAVES, BARK = sys.argv[sys.argv.index("--")+1:][:4]
STOREY = 8.0          # metres of trunk in one mesh. FarWoodModel.swift has it too.
CARD = 1.7            # side of a leaf spray's square
QUICK = os.environ.get("QUICK") == "1"
SUN = V((-0.34, -0.19, 0.932)).normalized()   # OakSun.direction, with Z up
UP = V((0, 0, 1))

# ---- growing

def rot(v, axis, a): return Matrix.Rotation(a, 3, axis) @ v
def smooth(a, b, x):
    t = min(1, max(0, (x-a)/(b-a))); return t*t*(3-2*t)

class Tree:
    """Wood as centre lines with widths, and the places of leaf sprays. Z is up, the foot at 0."""
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.lines, self.cards, self.tips = [], [], set()

    def limb(self, start, direction, length, radius, level, at):
        r = self.r
        n = 9 if level == 0 else 6
        d, p, pts, rad = direction.normalized(), start.copy(), [start.copy()], [radius*1.25]
        side = d.cross(UP).normalized()
        wander, sweep = r.uniform(0, 6.28), r.uniform(-.22, .22)
        for i in range(1, n+1):
            t = i/n
            # Oak limbs go out in elbows: they sag under their weight, then turn up to the light.
            lift = (-.16 if t < .35 else .13)*(1 if level == 0 else .5)
            kink = r.uniform(-.24, .24)
            d = (d + UP*(lift+.10*r.uniform(-1, 1)) + side*(sweep*.6+kink+.10*math.sin(wander+t*6))).normalized()
            p = p + d*(length/n)
            pts.append(p.copy())
            rad.append(max(.005, radius*(1-.80*t**.9-.17*t**6)*(1+.10*r.uniform(-1, 1))))
        if level == 0:
            # A collar: the limb swells where it leaves the trunk, which is about 0.3 m thick there. Inside
            # the trunk it is thin, or it would come out on the other sides.
            q = pts[0].lerp(pts[1], .62); rad[0] = radius*.9; rad.insert(1, radius*1.75); pts.insert(1, q)
        self.lines.append((pts, rad, level, at))
        if level == 0: pts, rad = [pts[0]]+pts[2:], [rad[0]]+rad[2:]
        if level == 0:
            # An oak limb forks into two arms of nearly one strength, and neither runs on straight.
            k = r.choice((5, 6)); along = (pts[k]-pts[k-1]).normalized()
            away = rot(along, UP, r.choice((-1, 1))*r.uniform(.6, .95))+UP*r.uniform(0, .35)
            self.limb(pts[k], away, length*r.uniform(.42, .55), rad[k]*.72, level+1, at)
        if level < 1:
            count = r.randint(4, 5)
            hand = r.choice((-1, 1))
            for k in range(count):
                t = .28+.66*(k+r.uniform(.1, .9))/count
                f = t*n; i = min(n-1, int(f))
                q = pts[i].lerp(pts[i+1], f-i)
                along = (pts[i+1]-pts[i]).normalized()
                hand = -hand
                away = rot(along, UP, hand*r.uniform(.55, 1.15)) + UP*r.uniform(-.15, .55)
                self.limb(q, away, length*r.uniform(.34, .52)*(1.15-.4*t), max(.018, radius*(1-.75*t)*.55), level+1, at)
        # Sprays sit along the outer part and close the tip.
        first = 5 if level == 0 else 2
        for i in range(first, n+1):
            if level == 0 and i < n and r.random() < .5: continue
            along = (pts[i]-pts[i-1]).normalized()
            turn = r.uniform(-1.1, 1.1) if i < n else r.uniform(-.3, .3)
            a = (rot(along, UP, turn)+UP*r.uniform(-.25, .3)).normalized()
            self.spray(pts[i], a, at, r.uniform(.80, 1.18), i == n)

    def spray(self, p, a, at, size=1, tip=False):
        r = self.r
        # Most sprays lie flat under the light. Some hang or stand.
        n = (UP + V((r.gauss(0, .62), r.gauss(0, .62), 0))).normalized()
        b = a.cross(n).normalized()
        self.cards.append((p-a*.10, a, b, size, r.randrange(8), at))
        if tip:
            # Seen level, a spray that lies flat is only a line. The end of a limb has a standing one too.
            self.tips.add(len(self.cards)-1)
            q = r.uniform(0, 6.28); n = (V((math.cos(q), math.sin(q), .32))).normalized()
            a = (a+UP*.35); a = (a-n*a.dot(n)).normalized()
            self.cards.append((p-a*.25, a, a.cross(n).normalized(), size*.92, r.randrange(8), at))
            self.tips.add(len(self.cards)-1)

def storey(seed, top=False):
    """One storey of a tall oak. The trunk itself is added by whoever uses it."""
    t = Tree(seed); r = t.r
    if not top:
        n = 5
        for k in range(n):
            z = STOREY*(k+r.uniform(.15, .85))/n
            a = k*2.4+r.uniform(-.5, .5)+seed
            e = r.uniform(.25, .95)
            t.limb(V((0, 0, z)), V((math.cos(a), math.sin(a), e)), r.uniform(3.4, 5.4), r.uniform(.075, .15), 0, z)
    else:
        # The leader forks and forks again, and the crown closes round it.
        n = 9
        for k in range(n):
            z = STOREY*(.05+.88*k/(n-1))
            a = k*2.4+r.uniform(-.4, .4)+seed
            t.limb(V((0, 0, z)), V((math.cos(a), math.sin(a), .35+1.5*k/n)), 4.4-2.0*k/n, .13-.075*k/n, 0, z)
        # The leader itself ends in leaves.
        for k in range(3):
            a = k*2.1+seed
            t.spray(V((0, 0, 7.3+.2*k)), V((math.cos(a), math.sin(a), 1.6)).normalized(), 7.4, 1.0, True)
    return t

SEEDS = [(11, False), (23, False), (37, False), (41, True), (59, True)]

def frames(pts):
    e = None; res = []
    for j in range(len(pts)):
        t = (pts[min(j+1, len(pts)-1)]-pts[max(0, j-1)]).normalized()
        if e is None: e = t.cross(UP if abs(t.z) < .9 else V((1, 0, 0))).normalized()
        f = t.cross(e).normalized(); e = f.cross(t).normalized()
        res.append((t, e.copy(), f))
    return res

# ---- meshes for the game

def outline(cell):
    """Nine places on a spray's square, drawn in to its leaves. What is empty costs as much to draw as
    what is not."""
    lines, acc = spray_parts(cell)
    pts = [(p.x/CARD, p.y/CARD) for p in acc[0]]
    x0, x1 = max(-.5, min(p[0] for p in pts)), min(.5, max(p[0] for p in pts))
    y0, y1 = max(0, sorted(p[1] for p in pts)[len(pts)//200]-.02), min(1, max(p[1] for p in pts))
    xm, ym = (x0+x1)/2, (y0+y1)/2
    grid = [[(x, y) for x in (x0, xm, x1)] for y in (y0, ym, y1)]
    for j, k in ((0, 0), (0, 2), (2, 0), (2, 2)):
        a, b, c = grid[j][k], grid[1][k], grid[j][1]
        for step in range(9, 0, -1):
            t = step*.05
            q = (a[0]+(xm-a[0])*t, a[1]+(ym-a[1])*t)
            def beyond(p):
                # Outside either of the two edges that meet at the corner drawn in.
                if (p[0]-xm)*(a[0]-xm) < 0 or (p[1]-ym)*(a[1]-ym) < 0: return False
                def side(u, v, w): return (v[0]-u[0])*(w[1]-u[1])-(v[1]-u[1])*(w[0]-u[0])
                m = (xm, ym)
                return side(b, q, p)*side(b, q, m) < 0 or side(q, c, p)*side(q, c, m) < 0
            if sum(map(beyond, pts)) <= len(pts)*.004: grid[j][k] = q; break
    return grid

# What grows on the floor. Cells 16 to 19 of the sprays: two fern fronds, a hazel shoot, a bramble.
WIDTHS = {16: (-.24, .24), 17: (-.24, .24), 18: (-.40, .40), 19: (-.34, .34)}

def fern():
    r = random.Random(301); cards = []
    for k in range(11):
        a = k*2.4+r.uniform(-.3, .3); e = r.uniform(.7, 1.5)
        d = V((math.cos(a), math.sin(a), e)).normalized(); b = V((-math.sin(a), math.cos(a), r.uniform(-.2, .2))).normalized()
        cards.append((V((math.cos(a), math.sin(a), 0))*.05, d, b, r.uniform(.48, .76), 16+k % 2, r.uniform(.35, .7)))
    return [], cards

def thicket():
    r = random.Random(302); cards = []
    for k in range(13):
        a = k*2.4+r.uniform(-.4, .4); out_ = .75*math.sqrt((k+.3)/13)
        d = V((math.cos(a)*.6, math.sin(a)*.6, r.uniform(.5, 1.5))).normalized()
        b = V((-math.sin(a), math.cos(a), r.uniform(-.4, .4))).normalized()
        cards.append((V((math.cos(a)*out_, math.sin(a)*out_, -.05)), d, b, r.uniform(.5, .95)*(1.1-.4*out_), 18 if k % 3 else 19, r.uniform(.15, .5)))
    return [], cards

def fallen():
    """An old limb that came down, sunk a little into the litter, with ferns by it."""
    r = random.Random(303); pts, rad = [], []
    for j in range(9):
        t = j/8; pts.append(V((5.2*t-2.6, .35*math.sin(3*t), .10+.05*math.sin(5*t)))); rad.append(.19*(1-.55*t)*(1+.12*r.uniform(-1, 1)))
    rad[0] *= .72; rad[8] *= .5
    side = [pts[5]+V((.55*k, .42*k, .30*k-.05*k*k)) for k in range(4)]
    return [(pts, rad), (side, [.07, .055, .04, .012])], [c[:0]+(c[0]+V((-1.1, .45, 0)),)+c[1:] for c in fern()[1][:6]]

def growth(cell):
    """The leaves of one of those cells, drawn like a spray: base at the origin, growing along +Y."""
    r = random.Random(500+cell); lines, acc = [], ([], [], [])
    green, _ = leaf_cells()
    def blade(p, a, length, wide, points, lobes=0.0):
        """A plain leaf cut out of the middle of a scanned one, so that it keeps the veins."""
        vs, fs, uvs = acc; n = V((r.gauss(0, .28), r.gauss(0, .28), 1)).normalized()
        b = a.cross(n).normalized(); n = b.cross(a).normalized(); base = len(vs); c = r.choice(green)[0]; col, row = c % 8, c//8
        ring = []
        for k in range(points):
            t = 2*math.pi*k/points; y = .5-.5*math.cos(t); x = .5*math.sin(t)*(1-.35*y)*(1+lobes*math.cos(points*.5*t))
            ring.append((x, y))
        for x, y in ring:
            vs.append(p+a*(length*y)+b*(wide*x)+n*(abs(x)*wide*.35-length*.18*y*y))
            uvs.append(((col+.5+.26*x)/8, 1-(row+.68-.36*y)/6))
        fs.append(tuple(range(base, base+points)))
    if cell < 18:
        L = CARD*.96; bend = .10*(1 if cell == 16 else -1)
        def spine(t): return V((bend*math.sin(2.2*t), L*t, 0))
        lines.append(([spine(j/12) for j in range(13)], [.009*(1-.8*j/12) for j in range(13)]))
        for k in range(19):
            t = .16+.83*k/19; w = .42*(math.sin(math.pi*min(1, (t+.04)**.62))**.8)*r.uniform(.8, 1.08)+.012
            for h in (-1, 1):
                d = V((h, .42+.35*t, r.uniform(-.25, .12))).normalized(); q = spine(t)
                m = max(4, int(w/.021))
                for i in range(m):
                    u = (i+.5)/m; l = .050*(1-.72*u)*(.55+.9*w)
                    for g in (-1, 1):
                        blade(q+d*(w*u), (d*.45+V((-d.y, d.x, 0))*g).normalized(), l*1.25, l*.62, 6)
                blade(q+d*w*.9, d, .03, .012, 5)
    else:
        stems = 3 if cell == 18 else 2
        for s_ in range(stems):
            p = V((0, 0, 0)); d = V(((s_-(stems-1)/2)*.62+r.uniform(-.1, .1), 1, 0)).normalized(); pts = [p.copy()]
            for i in range(11):
                d = (d+V((r.uniform(-.17, .17)-p.x*.25, .02, r.uniform(-.1, .1)))).normalized(); p = p+d*(CARD*.082); pts.append(p.copy())
                if i > 1:
                    for h in (-1, 1):
                        if r.random() < .28: continue
                        out_ = V((h*d.y+.35*d.x, r.uniform(.05, .95)*d.y-h*d.x, r.uniform(-.4, .4))).normalized()
                        if cell == 18: blade(p, out_, r.uniform(.11, .25), r.uniform(.10, .19), 14, .05)
                        else:
                            stalk = p+out_*r.uniform(.04, .13)
                            for turn in (-.95, 0, .95): blade(stalk, rot(out_, V((0, 0, 1)), turn), r.uniform(.08, .17), r.uniform(.06, .10), 12, .07)
            lines.append((pts, [.008*(1-.8*j/11) for j in range(12)]))
    return lines, acc

def packed(n):
    """The way a whole card faces, in one number. It always looks up, so two shares are enough."""
    return float(round((n.x*.5+.5)*1023)+1024*round((-n.y*.5+.5)*1023))

def meshes():
    table = []; cuts = [outline(k) for k in range(8)]
    verts, idx = [], []
    def put(p, n, uv, attach, kind, ao):
        # Y up in the game. w of the place is the kind, w of the normal is how a card faces, the last
        # two are the height at which the limb leaves the trunk and a spare.
        verts.append((p.x, p.z, -p.y, kind, n.x, n.z, -n.y, ao, uv[0], uv[1], attach, 0.0))
        return len(verts)-1
    def tube(pts, rad, sides, attach):
        dist = 0; base = len(verts); u0 = (attach*3.7) % 1
        for j, (t, e, f) in enumerate(frames(pts)):
            if j: dist += (pts[j]-pts[j-1]).length
            for k in range(sides+1):
                a = 2*math.pi*(k % sides)/sides
                n = e*math.cos(a)+f*math.sin(a)
                put(pts[j]+n*rad[j], n, (u0+k/sides*max(.12, rad[0]*3.3), dist/9), attach, 1.0, 1.0)
        for j in range(len(pts)-1):
            for k in range(sides):
                m = base+j*(sides+1)+k; b = m+sides+1
                idx.extend((m, b, m+1, b, b+1, m+1))
    for seed, top in SEEDS:
        t = storey(seed, top)
        starts = [len(idx)]
        # The same limbs with a third of the corners, for trees further off.
        for pts, rad, lv, at in t.lines:
            if lv == 0: tube(pts[:2]+pts[2::2]+([] if len(pts) % 2 else pts[-1:]), rad[:2]+rad[2::2]+([] if len(pts) % 2 else rad[-1:]), 4, at)
        starts.append(len(idx))
        for level in (0, 1):
            for pts, rad, lv, at in t.lines:
                if lv == level: tube(pts, rad, 7 if lv == 0 else 4, at)
            starts.append(len(idx))
        # Only the first part is drawn. It begins with the ends of the limbs, so that none ends bare.
        order = list(range(len(t.cards))); random.Random(seed).shuffle(order)
        order.sort(key=lambda i: i not in t.tips)
        for i in order:
            p, a, b, size, cell, at = t.cards[i]
            n = b.cross(a).normalized()
            # The front of every card is the side towards the sky.
            if n.z < 0: n = -n; b = -b
            s = CARD*size; base = len(verts)
            for j in range(3):
                # A spray droops towards its tip and folds a little along the twig.
                for k in range(3):
                    u, v = cuts[cell][j][k]
                    q = p+a*(s*v)+b*(s*u)-UP*(s*.10*v*v)-n*(s*.16*abs(u))
                    m = (n+b*(u*.55)+a*(.22*v)).normalized()
                    put(q, m, (cell+.0, 0), at, 2.0, packed(n))
                    verts[-1] = verts[-1][:8]+(u+.5, 1-v, at, float(cell))
            for j in range(2):
                for k in range(2):
                    m = base+j*3+k
                    idx.extend((m, m+3, m+1, m+3, m+4, m+1))
        starts.append(len(idx))
        # The same cards in the same order as plain squares round all of their leaves, for trees further
        # off. The corners above are drawn in, and would cut the leaves along a straight line.
        for i in order:
            p, a, b, size, cell, at = t.cards[i]
            n = b.cross(a).normalized()
            if n.z < 0: n = -n; b = -b
            s = CARD*size; base = len(verts); grid = cuts[cell]
            x0, x1, y0, y1 = grid[1][0][0], grid[1][2][0], grid[0][1][1], grid[2][1][1]
            for v in (y0, y1):
                for u in (x0, x1):
                    put(p+a*(s*v)+b*(s*u)-UP*(s*.10*v*v), (n+b*(u*.55)+a*(.22*v)).normalized(), (u+.5, 1-v), at, 2.0, packed(n))
                    verts[-1] = verts[-1][:11]+(float(cell),)
            idx.extend((base, base+2, base+1, base+2, base+3, base+1))
        starts.append(len(idx))
        table.append(starts)
        print("storey", seed, "far", (starts[1]-starts[0])//3, "wood", (starts[2]-starts[1])//3, "+", (starts[3]-starts[2])//3, "cards", len(t.cards))
    for grow in (fern, thicket, fallen):
        lines, cards = grow()
        starts = [len(idx), len(idx)]
        for pts, rad in lines: tube(pts, rad, 9, 0)
        starts += [len(idx), len(idx)]
        for p, a, b, size, cell, droop in cards:
            x0, x1 = WIDTHS[cell]; s = CARD*size; base = len(verts)
            n = b.cross(a).normalized()
            if n.z < 0: n = -n; b = -b
            for j in range(4):
                for u in (x0, 0, x1):
                    v = j/3
                    q = p+a*(s*v*(1-.25*droop*v))+b*(s*u)-UP*(s*droop*v*v)+n*(s*.18*abs(u))
                    m = (n+a*(droop*v)).normalized()
                    put(q, m, (0, 0), 0, 2.0, packed(n))
                    verts[-1] = verts[-1][:8]+(u+.5, 1-v, 0.0, float(cell))
            for j in range(3):
                for k in range(2):
                    m = base+j*3+k
                    idx.extend((m, m+3, m+1, m+3, m+4, m+1))
        starts += [len(idx), len(idx)]
        table.append(starts)
        print(grow.__name__, "triangles", (starts[4]-starts[0])//3)
    with open(os.path.join(out, "FarOaks.bin"), "wb") as f:
        f.write(struct.pack("<4I", len(table), len(verts), len(idx), 0))
        for s in table: f.write(struct.pack("<6I", *s))
        f.write(np.asarray(verts, dtype="<f4").tobytes())
        f.write(np.asarray(idx, dtype="<u4").tobytes())
    print("vertices", len(verts), "triangles", len(idx)//3)

# ---- the stage

def fresh(w, h, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "METAL"; prefs.get_devices()
        for d in prefs.devices: d.use = True
        s.cycles.device = "GPU"
    except Exception as e: print("CPU", e)
    s.cycles.samples = 12 if QUICK else samples
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6; s.cycles.transparent_max_bounces = 64
    s.cycles.diffuse_bounces = 4; s.cycles.transmission_bounces = 4
    s.cycles.seed = 7
    s.render.resolution_x, s.render.resolution_y = w, h
    s.render.resolution_percentage = 100
    s.render.film_transparent = True
    s.render.image_settings.file_format = "OPEN_EXR"
    s.render.image_settings.color_mode = "RGBA"
    s.render.image_settings.color_depth = "32"
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    l = bpy.data.lights.new("sun", "SUN"); l.angle = .012; l.energy = math.pi
    o = bpy.data.objects.new("sun", l); s.collection.objects.link(o)
    c = bpy.data.cameras.new("cam"); c.type = "ORTHO"; c.clip_end = 400
    k = bpy.data.objects.new("cam", c); s.collection.objects.link(k); s.camera = k
    return s

def image(path, data=False):
    i = bpy.data.images.load(path, check_existing=True)
    if data: i.colorspace_settings.name = "Non-Color"
    return i

def material(kind):
    m = bpy.data.materials.get(kind)
    if m: return m
    m = bpy.data.materials.new(kind); m.use_nodes = True
    t = m.node_tree; t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial")
    if kind == "mask":
        # Leaves white, wood black, for the third channel. Swapped in for the last pass.
        e = t.nodes.new("ShaderNodeEmission"); t.links.new(e.outputs[0], o.inputs[0]); return m
    if kind == "soil":
        n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 60; n.inputs["Detail"].default_value = 8
        g = t.nodes.new("ShaderNodeTexCoord"); t.links.new(g.outputs["Object"], n.inputs["Vector"])
        c = t.nodes.new("ShaderNodeValToRGB"); d = t.nodes.new("ShaderNodeBsdfDiffuse")
        c.color_ramp.elements[0].position = .3; c.color_ramp.elements[0].color = (.012, .008, .005, 1)
        c.color_ramp.elements[1].position = .75; c.color_ramp.elements[1].color = (.075, .048, .028, 1)
        t.links.new(n.outputs[0], c.inputs[0]); t.links.new(c.outputs[0], d.inputs[0]); t.links.new(d.outputs[0], o.inputs[0])
        return m
    if kind in ("leaf", "dry"):
        tex = t.nodes.new("ShaderNodeTexImage"); tex.image = image(LEAVES+"/leaf-colour.png")
        d = t.nodes.new("ShaderNodeBsdfDiffuse"); l = t.nodes.new("ShaderNodeBsdfTranslucent")
        a = t.nodes.new("ShaderNodeMixShader"); a.inputs[0].default_value = .5 if kind == "leaf" else .25
        gain = t.nodes.new("ShaderNodeVectorMath"); gain.operation = "SCALE"
        gain.inputs[3].default_value = .62
        t.links.new(tex.outputs[0], gain.inputs[0])
        t.links.new(gain.outputs[0], d.inputs[0]); t.links.new(tex.outputs[0], l.inputs[0])
        t.links.new(d.outputs[0], a.inputs[1]); t.links.new(l.outputs[0], a.inputs[2])
        c = t.nodes.new("ShaderNodeBsdfTransparent"); x = t.nodes.new("ShaderNodeMixShader")
        t.links.new(tex.outputs[1], x.inputs[0]); t.links.new(c.outputs[0], x.inputs[1]); t.links.new(a.outputs[0], x.inputs[2])
        t.links.new(x.outputs[0], o.inputs[0])
    else:
        tex = t.nodes.new("ShaderNodeTexImage"); tex.image = image(BARK)
        d = t.nodes.new("ShaderNodeBsdfDiffuse")
        b = t.nodes.new("ShaderNodeBump"); b.inputs["Distance"].default_value = .05; b.inputs["Strength"].default_value = 1
        t.links.new(tex.outputs[0], d.inputs[0]); t.links.new(tex.outputs[0], b.inputs["Height"])
        t.links.new(b.outputs[0], d.inputs["Normal"]); t.links.new(d.outputs[0], o.inputs[0])
    return m

def build(name, verts, faces, uvs, kind):
    m = bpy.data.meshes.new(name); m.from_pydata(verts, [], faces)
    l = m.uv_layers.new(name="uv"); l.data.foreach_set("uv", [c for uv in uvs for c in uv])
    m.materials.append(material(kind))
    for p in m.polygons: p.use_smooth = kind == "bark"
    m.update(); return m

def wood_mesh(name, lines, sides=10):
    vs, fs, uvs = [], [], []
    for pts, rad in lines:
        base = len(vs); dist = 0; ds = []
        for j, (t, e, f) in enumerate(frames(pts)):
            if j: dist += (pts[j]-pts[j-1]).length
            ds.append(dist)
            for k in range(sides):
                a = 2*math.pi*k/sides
                vs.append(pts[j]+(e*math.cos(a)+f*math.sin(a))*rad[j])
        w = max(.05, rad[0]*math.pi*2/1.0)
        for j in range(len(pts)-1):
            for k in range(sides):
                k2 = (k+1) % sides
                fs.append((base+j*sides+k, base+j*sides+k2, base+(j+1)*sides+k2, base+(j+1)*sides+k))
                uvs += [(k/sides*w, ds[j]/2), ((k+1)/sides*w, ds[j]/2), ((k+1)/sides*w, ds[j+1]/2), (k/sides*w, ds[j+1]/2)]
    return build(name, vs, fs, uvs, "bark")

def leaf_cells():
    import csv
    return [(int(r["cell"]), float(r["length_m"])) for r in csv.DictReader(open(LEAVES+"/leaves.csv")) if r["kind"] == "green"], \
           [(int(r["cell"]), float(r["length_m"])) for r in csv.DictReader(open(LEAVES+"/leaves.csv")) if r["kind"] != "green"]

def add_leaf(acc, p, a, n, cell, length, r):
    """One blade folded along its rib, its stalk at p."""
    vs, fs, uvs = acc
    b = a.cross(n).normalized(); n = b.cross(a).normalized()
    c, row = cell % 8, cell//8
    w = length*512/682
    fold = r.uniform(.05, .28); curl = r.uniform(-.15, .30)
    base = len(vs)
    for j in range(3):
        v = j/2
        for k in range(3):
            u = k/2-.5
            vs.append(p+a*(length*v)+b*(w*u)+n*(abs(u)*w*fold*2-curl*length*v*v))
    for j in range(2):
        for k in range(2):
            m = base+j*3+k
            fs.append((m, m+1, m+4, m+3))
            for (jj, kk) in ((j, k), (j, k+1), (j+1, k+1), (j+1, k)):
                uvs.append(((c+.01+.98*kk/2)/8, 1-(row+1-.01-.98*jj/2)/6))

def spray_parts(seed):
    """A twig system in a square: base at the origin, growing along +Y, light from +Z."""
    r = random.Random(1000+seed)
    lines, acc = [], ([], [], [])
    green, _ = leaf_cells()
    half = CARD*.5
    def rosette(p, d, count):
        for k in range(count):
            a = k*2.4+r.uniform(-.4, .4)
            tilt = r.uniform(.5, 1.25)
            out_ = (rot(d, V((0, 0, 1)), math.sin(a)*tilt*1.25)+V((0, 0, 1))*(math.cos(a)*.35)).normalized()
            n = (V((0, 0, 1))+V((r.gauss(0, .33), r.gauss(0, .33), 0))).normalized()
            cell, length = r.choice(green)
            # Somewhat larger than life. At true size a spray ten metres off is only a grey-green blur
            # beside the crown of the climb.
            length *= r.uniform(.72, 1.05)*1.42
            tip = p+out_*length
            if abs(tip.x) > half*.97 or tip.y > CARD*.985 or tip.y < .02: continue
            add_leaf(acc, p+V((0, 0, r.uniform(-.02, .02))), out_, n, cell, length, r)
    def twig(p, d, length, rad, level):
        n = 6; pts = [p.copy()]; rs = [rad]
        for i in range(1, n+1):
            d = (d+V((r.uniform(-.24, .24), r.uniform(-.12, .16), r.uniform(-.16, .14)))).normalized()
            p = p+d*(length/n)
            # Twigs near the edge of the square turn back in, as an outline and not as a wall.
            q = max(0, abs(p.x)-half*.55)/half; d.x -= math.copysign(q*1.7, p.x)
            d.y -= max(0, p.y-CARD*.72)*1.6; d.normalize(); p.z *= .92
            if abs(p.x) > half*.93 or p.y > CARD*.95 or p.y < 0: break
            pts.append(p.copy()); rs.append(max(.0016, rad*(1-.75*i/n)))
        if len(pts) < 3: return
        lines.append((pts, rs)); n = len(pts)-1
        if level < 2:
            hand = r.choice((-1, 1))
            for i in range(1, n):
                for _ in range(1 if level else 2):
                    hand = -hand
                    q = pts[i].lerp(pts[i+1], r.random())
                    dd = rot((pts[i+1]-pts[i]).normalized(), V((0, 0, 1)), hand*r.uniform(.5, 1.1))
                    twig(q, dd, length*(r.uniform(.34, .60) if level == 0 else r.uniform(.3, .5)), rs[i]*.6, level+1)
        else:
            rosette(pts[len(pts)//2], d, 2)
        rosette(pts[-1], d, r.randint(4, 6))
        if level == 1: rosette(pts[-2], d, 2); rosette(pts[len(pts)//2], d, 3)
    twig(V((0, 0, 0)), V((r.uniform(-.2, .2), 1, 0)), CARD*.80, .013, 0)
    return lines, acc

def lights(s, sun=None, sky=0.0):
    bg = s.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (1, 1, 1, 1); bg.inputs[1].default_value = sky
    o = bpy.data.objects["sun"]
    o.hide_render = sun is None
    if sun is not None: o.rotation_euler = sun.to_track_quat("Z", "Y").to_euler()

def shoot(s, name):
    p = os.path.join(out, name+".exr"); s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    i = bpy.data.images.load(p); w, h = i.size
    a = np.empty(w*h*4, dtype=np.float32); i.pixels.foreach_get(a)
    bpy.data.images.remove(i); os.remove(p)
    return a.reshape(h, w, 4)      # bottom row first, alpha premultiplied

def three(s, name, sun, sky_under=1.0):
    lights(s, sun, 0); S = shoot(s, name+"-sun")
    lights(s, None, 1); A = shoot(s, name+"-sky")
    # Leaves white and wood black, unlit.
    old = {}
    for m in bpy.data.materials:
        if m.name not in ("leaf", "dry", "bark"): continue
        t = m.node_tree; o = [n for n in t.nodes if n.type == "OUTPUT_MATERIAL"][0]
        old[m.name] = o.inputs[0].links[0].from_socket
        e = t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (1, 1, 1, 1) if m.name != "bark" else (0, 0, 0, 1)
        if m.name == "bark": t.links.new(e.outputs[0], o.inputs[0])
        else:
            mix = old[m.name].node; t.links.new(e.outputs[0], mix.inputs[2])
    keep = s.cycles.samples; s.cycles.samples = 32
    lights(s, None, 0); L = shoot(s, name+"-leaf")
    s.cycles.samples = keep
    for m in bpy.data.materials:
        if m.name not in old: continue
        t = m.node_tree; o = [n for n in t.nodes if n.type == "OUTPUT_MATERIAL"][0]
        if m.name == "bark": t.links.new(old[m.name], o.inputs[0])
        else:
            mix = [n for n in t.nodes if n.type == "MIX_SHADER" and n is not old[m.name].node][0]
            t.links.new(mix.outputs[0], old[m.name].node.inputs[2])
    alpha = np.clip(L[..., 3], 0, 1); safe = np.maximum(alpha, 1e-3)
    def plain(x): return x/safe
    # The green band carries the brightness. Colour is given back when it is drawn.
    r = np.sqrt(np.clip(plain(S[..., 1])/.6, 0, 1)); g = np.sqrt(np.clip(plain(A[..., 1])/.6, 0, 1))
    b = np.clip(plain(L[..., 1]), 0, 1)
    return np.stack([r, g, b, alpha], -1)

def spread(a, rounds=9):
    """Carry the values outwards past the edges, so that no fringe shows when it is filtered."""
    levels = [(a[..., :3]*a[..., 3:], a[..., 3:].copy())]
    while min(levels[-1][1].shape[:2]) > 1 and len(levels) < 10:
        c, w = levels[-1]; h2, w2 = c.shape[0]//2, c.shape[1]//2
        levels.append((c[:h2*2, :w2*2].reshape(h2, 2, w2, 2, 3).mean((1, 3)), w[:h2*2, :w2*2].reshape(h2, 2, w2, 2, 1).mean((1, 3))))
    fill = levels[-1][0]/np.maximum(levels[-1][1], 1e-4)
    for c, w in reversed(levels[:-1]):
        up = np.repeat(np.repeat(fill, 2, 0), 2, 1)[:c.shape[0], :c.shape[1]]
        k = np.clip(w*4, 0, 1)
        fill = c/np.maximum(w, 1e-4)*k+up*(1-k)
    return np.concatenate([fill, a[..., 3:]], -1)

def save(a, path):
    h, w, _ = a.shape
    i = bpy.data.images.new("o", w, h, alpha=True, float_buffer=False)
    i.colorspace_settings.name = "Non-Color"; i.alpha_mode = "CHANNEL_PACKED"
    i.pixels.foreach_set(np.clip(a, 0, 1).astype(np.float32).ravel())
    i.filepath_raw = path; i.file_format = "PNG"; i.save(); bpy.data.images.remove(i)
    print("saved", path, w, h, "coverage", float(a[..., 3].mean()))

def link(s, mesh, m=None, name="o"):
    o = bpy.data.objects.new(name, mesh); s.collection.objects.link(o)
    if m is not None: o.matrix_world = m
    return o

def sprays():
    cell = 256 if QUICK else 512
    sheet = np.zeros((5*cell, 4*cell, 4), np.float32)
    for k in range(12):
        s = fresh(cell, cell, 96)
        lines, acc = spray_parts(k) if k < 8 else growth(8+k)
        link(s, wood_mesh("twig", lines, 6)); link(s, build("leaves", *acc, "leaf"))
        # The leaves of the same crown just above take some of the light away.
        cam = s.camera; cam.data.ortho_scale = CARD
        sun = V((.25, -.2, .95)).normalized()
        for side in (0, 1) if k < 8 else (0,):
            z = 1 if side == 0 else -1
            cam.location = (0, CARD/2, z*5)
            cam.rotation_euler = (0, 0, 0) if side == 0 else (0, math.pi, 0)
            a = three(s, "spray", sun)
            if side: a = a[:, ::-1]        # the same outline seen from below
            col, row = k % 4, (k//4)+2*side if k < 8 else 4
            y = (4-row)*cell
            sheet[y:y+cell, col*cell:(col+1)*cell] = spread(a)
        print("spray", k, "leaves", len(acc[1])//4)
    save(sheet, os.path.join(out, "Sprays.png"))

def strip():
    """A piece of the wood behind, 32 m wide and 16 m high, that goes on in all four directions.
    It is seen from below, as the climb sees it."""
    WIDE, TALL, TILT = 32.0, 16.0, .62
    w = 1024 if QUICK else 4096
    s = fresh(w, w//2, 128)
    leaves = []
    for k in range(8):
        lines, acc = spray_parts(k)
        leaves.append((wood_mesh("twig%d" % k, lines, 4), build("leaves%d" % k, *acc, "leaf")))
    r = random.Random(5)
    trunks = []
    for i in range(7):
        trunks.append((WIDE*(i+r.uniform(.12, .88))/7, r.uniform(-4.5, 4.5), r.uniform(.17, .40), r.uniform(0, 6.28), i))
    parts = []
    for x, y, rad, turn_, i in trunks:
        bend = V((math.cos(turn_*3), math.sin(turn_*3), 0))*r.uniform(.25, .75)
        def centre(z): return bend*math.sin(math.pi*z/TALL)**2+V((-bend.y, bend.x, 0))*(.35*math.sin(2*math.pi*z/TALL))
        pts = [centre(TALL*j/32)+UP*(TALL*j/32) for j in range(33)]
        rs = [rad*(1+.05*math.sin(j*2.1+i)*(0 < j < 32)) for j in range(33)]
        parts.append((V((x, y, 0)), wood_mesh("trunk%d" % i, [(pts, rs)], 20), Matrix.Identity(4)))
        for half in (0, 1):
            t = storey(100+i*2+half)
            a = Matrix.Rotation(turn_+half*2.1, 4, "Z"); size = .85+.3*r.random()
            base = V((x, y, half*8))
            m = a @ Matrix.Diagonal((size, size, 1, 1))
            back = m.inverted().to_3x3()
            # Each limb keeps its foot on the bent trunk.
            limbs = wood_mesh("limbs%d-%d" % (i, half), [([q+back @ centre(half*8+at) for q in p], rr) for p, rr, _, at in t.lines], 8)
            parts.append((base, limbs, m))
            for p, d, b, sz, cell, at in t.cards:
                if r.random() < .45: continue
                n = b.cross(d).normalized()
                if n.z < 0: n = -n; b = -b
                f = Matrix((b, d, n)).transposed().to_4x4()
                f.translation = p+back @ centre(half*8+at)
                for mesh in leaves[cell]: parts.append((base, mesh, m @ f @ Matrix.Scale(sz, 4)))
    n = 0
    for ox in (-1, 0, 1):
        for oz in (-1, 0, 1):
            for base, mesh, m in parts:
                q = base+V((ox*WIDE, 0, oz*TALL))+m.translation
                if q.x < -7 or q.x > WIDE+7 or q.z < -21 or q.z > TALL+13: continue
                link(s, mesh, Matrix.Translation(base+V((ox*WIDE, 0, oz*TALL))) @ m); n += 1
    print("pieces", n)
    cam = s.camera
    # Looking up at the wood without parallax: a slanted parallel view, stretched back to upright.
    d = V((0, math.cos(TILT), math.sin(TILT)))
    cam.data.ortho_scale = WIDE
    cam.data.sensor_fit = "HORIZONTAL"
    s.render.pixel_aspect_x, s.render.pixel_aspect_y = 1, 1
    # Shear the scene instead of tilting the camera, so that the picture still tiles.
    shear = Matrix.Identity(4); shear[2][1] = -math.tan(TILT)
    # What lies further back shows lower down. Light is sheared with it.
    # An object's own matrix cannot hold a slant. The one that ties it to a parent can.
    bpy.context.view_layer.update()
    root = bpy.data.objects.new("root", None); s.collection.objects.link(root)
    for o in list(s.collection.objects):
        if o.type != "MESH": continue
        m = shear @ o.matrix_world
        o.parent = root; o.matrix_basis = Matrix.Identity(4); o.matrix_parent_inverse = m
    cam.location = (WIDE/2, -60, TALL/2); cam.rotation_euler = (math.pi/2, 0, 0)
    # Light half from the side, so that trunks have a lit edge and a dark one.
    sun = V((-.45, -.10, .86)).normalized()
    sheared = (shear.to_3x3() @ sun).normalized()
    a = three(s, "strip", sheared)
    save(spread(a), os.path.join(out, "Strip.png"))

def floor():
    """Four metres of forest floor from above, tiling: old leaves, twigs, moss and bare soil."""
    SIDE = 4.0
    w = 512 if QUICK else 2048
    s = fresh(w, w, 96)
    r = random.Random(77)
    green, dry = leaf_cells()
    # Gentle ground that repeats.
    N = 128
    waves = [(r.randint(-5, 5), r.randint(-5, 5), r.uniform(0, 6.28)) for _ in range(26)]
    def z(x, y):
        h = 0
        for a, b, p in waves:
            k = math.hypot(a, b)
            if k: h += .040/k*math.sin(2*math.pi*(a*x+b*y)/SIDE+p)
        return h
    vs, fs, uvs = [], [], []
    for j in range(N*3+1):
        for i in range(N*3+1):
            x, y = SIDE*(i/N-1), SIDE*(j/N-1); vs.append(V((x, y, z(x, y))))
    row = N*3+1
    for j in range(N*3):
        for i in range(N*3):
            m = j*row+i; fs.append((m, m+1, m+row+1, m+row)); uvs += [(i/N*2, j/N*2)]*4
    link(s, build("ground", vs, fs, uvs, "soil"))
    acc = ([], [], []); lines = []
    def wrapped(f):
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1): f(V((ox*SIDE, oy*SIDE, 0)))
    for i in range(700 if QUICK else 5200):
        x, y = r.uniform(0, SIDE), r.uniform(0, SIDE)
        cell, length = r.choice(dry)
        a = r.uniform(0, 6.28); tilt = r.gauss(0, .22); n = V((r.gauss(0, .3), r.gauss(0, .3), 1)).normalized()
        d = V((math.cos(a), math.sin(a), tilt)).normalized(); up_ = r.uniform(.004, .05)
        seed = r.random()
        def f(o):
            p = V((x, y, 0))+o
            if -.2 < p.x < SIDE+.2 and -.2 < p.y < SIDE+.2:
                add_leaf(acc, V((p.x, p.y, z(x, y)+up_)), d, n, cell, length, random.Random(seed))
        wrapped(f)
    # Low green growth in loose clumps: ivy, bilberry, seedlings.
    low = ([], [], [])
    clumps = [(r.uniform(0, SIDE), r.uniform(0, SIDE), r.uniform(.12, .42)) for _ in range(17)]
    for cx, cy, size in clumps:
        for i in range(int((40 if QUICK else 260)*size/.27)):
            x, y = cx+r.gauss(0, size*.5), cy+r.gauss(0, size*.5)
            cell, length = r.choice(green); a = r.uniform(0, 6.28); seed = r.random()
            n = V((r.gauss(0, .3), r.gauss(0, .3), 1)).normalized(); d = V((math.cos(a), math.sin(a), r.uniform(-.3, .3))).normalized()
            up_ = r.uniform(.05, .17)
            def f(o):
                p = V((x, y, 0))+o
                if -.2 < p.x < SIDE+.2 and -.2 < p.y < SIDE+.2:
                    add_leaf(low, V((p.x, p.y, z(p.x, p.y)+up_)), d, n, cell, length*.5, random.Random(seed))
            wrapped(f)
    link(s, build("low", *low, "leaf"))
    for i in range(150):
        x, y, a = r.uniform(0, SIDE), r.uniform(0, SIDE), r.uniform(0, 6.28)
        l, rad = r.uniform(.12, .75), r.uniform(.002, .009)
        bendy = [r.uniform(-.3, .3) for _ in range(5)]
        def f(o):
            p = V((x, y, z(x, y)+.03))+o; b = a; pts = [p.copy()]
            for k in bendy:
                b += k; p = p+V((math.cos(b), math.sin(b), 0))*(l/5); p.z = z(p.x, p.y)+.035; pts.append(p.copy())
            lines.append((pts, [rad*(1-.12*j) for j in range(6)]))
        wrapped(f)
    link(s, build("litter", *acc, "dry")); link(s, wood_mesh("sticks", lines, 6))
    cam = s.camera; cam.data.ortho_scale = SIDE
    cam.location = (SIDE/2, SIDE/2, 5)
    lights(s, SUN, .28); a = shoot(s, "floor")
    a[..., :3] = np.where(a[..., :3] < .0031308, a[..., :3]*12.92, 1.055*np.maximum(a[..., :3], 1e-6)**(1/2.4)-.055)
    a[..., 3] = 1
    save(a, os.path.join(out, "Floor.png"))

def clouds():
    """Fair weather cloud, tiling, for the alpha of the floor picture: how much stands overhead."""
    i = bpy.data.images.load(os.path.join(out, "Floor.png")); n = i.size[0]
    i.colorspace_settings.name = "Non-Color"; i.alpha_mode = "CHANNEL_PACKED"
    a = np.empty(n*n*4, np.float32); i.pixels.foreach_get(a); a = a.reshape(n, n, 4)
    rng = np.random.default_rng(12)
    f = np.fft.fftfreq(n)*n; k = np.hypot(*np.meshgrid(f, f)); k[0, 0] = 1e9
    def field(low, high, slope):
        w = np.fft.fft2(rng.standard_normal((n, n)))*k**-slope*(k >= low)*np.exp(-(k/high)**2)
        x = np.fft.ifft2(w).real; return x/x.std()
    # Broad fields of cloud with round heads: heaps come from noise folded at its middle.
    base = field(3, 60, 1.6)
    heads = sum(w*(1-np.abs(field(b, b*2.2, .6))) for b, w in ((9, .50), (19, .34), (41, .22), (90, .13), (190, .07)))
    d = base*.62+heads*.62
    x, y = np.meshgrid(np.arange(n), np.arange(n))
    wx, wy = (field(4, 40, 1.8)*n*.006).astype(int), (field(4, 40, 1.8)*n*.006).astype(int)
    d = d[(y+wy) % n, (x+wx) % n]
    d = np.fft.ifft2(np.fft.fft2(d)*np.exp(-(k/420)**2)).real
    lo, hi = np.percentile(d, 50), np.percentile(d, 99.3)
    a[..., 3] = np.clip((d-lo)/(hi-lo), 0, 1)
    save(a, os.path.join(out, "Floor.png"))

{"clouds": clouds, "meshes": meshes, "sprays": sprays, "strip": strip, "floor": floor}[stage]()
