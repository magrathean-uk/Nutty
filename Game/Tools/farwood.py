# What grows on the floor of the far wood, the wood behind the ring and the floor itself. Offline only.
# The trees of the ring come from RingWood.cpp.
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

def rot(v, axis, a): return Matrix.Rotation(a, 3, axis) @ v

def frames(pts):
    e = None; res = []
    for j in range(len(pts)):
        t = (pts[min(j+1, len(pts)-1)]-pts[max(0, j-1)]).normalized()
        if e is None: e = t.cross(UP if abs(t.z) < .9 else V((1, 0, 0))).normalized()
        f = t.cross(e).normalized(); e = f.cross(t).normalized()
        res.append((t, e.copy(), f))
    return res

# ---- meshes for the game

# What grows on the floor. Cells 16 to 19: two fern fronds, a hazel shoot, a bramble.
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
    table = []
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

# What the light of a leaf or of wood is in the wood behind: thrown back, then let through.
PLAIN = {"oakleaf": ((.12, .20, .05), (.20, .36, .05)), "birchleaf": ((.14, .23, .06), (.24, .40, .05)), "needle": ((.05, .095, .045), (.05, .085, .03)),
         "oakwood": ((.20, .17, .13), None), "pinewood": ((.34, .20, .11), None), "birchwood": ((.62, .58, .52), None)}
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
    if kind in PLAIN:
        # Too small in the picture for more than a colour. The nodes stand as in a scanned leaf, for `three`.
        colour, through = PLAIN[kind]
        d = t.nodes.new("ShaderNodeBsdfDiffuse"); d.inputs[0].default_value = (*(c*(1 if through else .9) for c in colour), 1)
        if not through:
            n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 9; n.inputs["Detail"].default_value = 6
            g = t.nodes.new("ShaderNodeTexCoord"); k = t.nodes.new("ShaderNodeVectorMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = (2, 2, .35) if kind != "birchwood" else (.4, .4, 3)
            c = t.nodes.new("ShaderNodeValToRGB"); c.color_ramp.elements[0].position = .36; c.color_ramp.elements[1].position = .60
            c.color_ramp.elements[0].color = (*(x*.35 for x in colour), 1); c.color_ramp.elements[1].color = (*colour, 1)
            t.links.new(g.outputs["Object"], k.inputs[0]); t.links.new(k.outputs[0], n.inputs["Vector"]); t.links.new(n.outputs[0], c.inputs[0])
            t.links.new(c.outputs[0], d.inputs[0]); t.links.new(d.outputs[0], o.inputs[0]); return m
        l = t.nodes.new("ShaderNodeBsdfTranslucent"); l.inputs[0].default_value = (*through, 1)
        a = t.nodes.new("ShaderNodeMixShader"); a.inputs[0].default_value = .5
        t.links.new(d.outputs[0], a.inputs[1]); t.links.new(l.outputs[0], a.inputs[2])
        c = t.nodes.new("ShaderNodeBsdfTransparent"); x = t.nodes.new("ShaderNodeMixShader"); x.inputs[0].default_value = 1
        t.links.new(c.outputs[0], x.inputs[1]); t.links.new(a.outputs[0], x.inputs[2]); t.links.new(x.outputs[0], o.inputs[0])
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
    for p in m.polygons: p.use_smooth = kind == "bark" or kind.endswith("wood")
    m.update(); return m

def wood_mesh(name, lines, sides=10, kind="bark"):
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
    return build(name, vs, fs, uvs, kind)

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
        if m.name not in ("leaf", "dry", "bark") and m.name not in PLAIN: continue
        t = m.node_tree; o = [n for n in t.nodes if n.type == "OUTPUT_MATERIAL"][0]
        old[m.name] = o.inputs[0].links[0].from_socket
        e = t.nodes.new("ShaderNodeEmission"); wood = m.name == "bark" or m.name.endswith("wood")
        e.inputs[0].default_value = (0, 0, 0, 1) if wood else (1, 1, 1, 1)
        if wood: t.links.new(e.outputs[0], o.inputs[0])
        else:
            mix = old[m.name].node; t.links.new(e.outputs[0], mix.inputs[2])
    keep = s.cycles.samples; s.cycles.samples = 32
    lights(s, None, 0); L = shoot(s, name+"-leaf")
    s.cycles.samples = keep
    for m in bpy.data.materials:
        if m.name not in old: continue
        t = m.node_tree; o = [n for n in t.nodes if n.type == "OUTPUT_MATERIAL"][0]
        if m.name == "bark" or m.name.endswith("wood"): t.links.new(old[m.name], o.inputs[0])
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
    """Two fern fronds, a hazel shoot and a bramble, side by side."""
    cell = 256 if QUICK else 512
    sheet = np.zeros((cell, 4*cell, 4), np.float32)
    for k in range(4):
        s = fresh(cell, cell, 96)
        lines, acc = growth(16+k)
        link(s, wood_mesh("twig", lines, 6)); link(s, build("leaves", *acc, "leaf"))
        cam = s.camera; cam.data.ortho_scale = CARD
        cam.location = (0, CARD/2, 5); cam.rotation_euler = (0, 0, 0)
        sheet[:, k*cell:(k+1)*cell] = spread(three(s, "spray", V((.25, -.2, .95)).normalized()))
        print("herb", k, "leaves", len(acc[1])//4)
    save(sheet, os.path.join(out, "Sprays.png"))

RING = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Assets", "RingWood.bin")

def ring_trees():
    """The trees of the ring as RingWood.cpp grew them: for each its kind and two storeys as arrays."""
    b = open(os.environ.get("RING", RING), "rb").read()
    _, chunks, joints, leaves = struct.unpack("<4I", b[:16])
    C = np.frombuffer(b, dtype=np.dtype([("i", "<u4", 8), ("f", "<f4", 4)]), count=chunks, offset=48)
    at = 48+chunks*48
    J = np.frombuffer(b, dtype=np.dtype([("p", "<f4", 3), ("r", "<f4"), ("q", "<f4", 4), ("along", "<f4"), ("light", "u1", 8), ("mark", "<u4")]), count=joints, offset=at)
    L = np.frombuffer(b, dtype=np.dtype([("p", "<u2", 3), ("size", "u1"), ("own", "u1"), ("q", "<i2", 4), ("light", "u1", 8)]), count=leaves, offset=at+joints*48)
    trees = {}
    for c in C:
        tree, part, kind, j, tubes, twigs, l, n = (int(x) for x in c["i"])
        if part == 2: continue
        t = trees.setdefault(tree, {"kind": kind, 0: [], 1: []})
        t[part].append((J[j:j+tubes+twigs], L[l:l+n]))
    return trees

def spun(q, v):
    """Many turns of many places at once. The game has Y up, Blender Z."""
    t = 2*np.cross(q[:, None, :3], v)
    return v+q[:, None, 3:]*t+np.cross(np.broadcast_to(q[:, None, :3], t.shape), t)
def upright(p): return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)

def many(name, corners, faces, kind):
    """A mesh of many pieces of one shape: corners[n, k, 3] and the faces of one."""
    n, k = corners.shape[:2]
    m = bpy.data.meshes.new(name)
    f = (faces[None]+np.arange(n)[:, None, None]*k).reshape(-1, faces.shape[1])
    m.vertices.add(n*k); m.vertices.foreach_set("co", corners.reshape(-1).astype(np.float32))
    m.loops.add(f.size); m.loops.foreach_set("vertex_index", f.reshape(-1).astype(np.int32))
    m.polygons.add(len(f)); m.polygons.foreach_set("loop_start", np.arange(0, f.size, f.shape[1], dtype=np.int32))
    m.materials.append(material(kind)); m.update(); return m

ROWS = {0: ((0, .018), (.34, .215), (.46, .145), (.67, .320), (.82, .185), (1, .075)), 2: ((0, .02), (.13, .26), (.33, .40), (.55, .29), (.80, .105), (1, .005))}
def leaf_mesh(name, kind, L):
    q = L["q"]/32767.0; q = q/np.linalg.norm(q, axis=1, keepdims=True)
    foot = L["p"]/65535.0*np.array((16, 20, 16))-np.array((8, 4, 8)); size = L["size"]/255.0*.24; own = L["own"]/255.0
    if kind == 1:
        parts = 17; k = np.arange(parts)
        even = np.array([int("{:05b}".format(i)[::-1], 2)/32 for i in k]); along = 1-even*.85
        a = 2.39996*k[None]+6.2831853*own[:, None]
        lean = 1.15+(.30-1.15)*along**2+.35*(((.5698403*(k+1))[None]+own[:, None]*3.1) % 1-.5)
        way = np.stack([np.cos(a)*np.sin(lean), np.cos(lean), np.sin(a)*np.sin(lean)], -1)
        root = np.stack([np.zeros_like(a), np.broadcast_to(along, a.shape)*size[:, None], np.zeros_like(a)], -1)
        side = np.cross(way, np.array((.31, .2, .93))); side /= np.linalg.norm(side, axis=-1, keepdims=True)
        tri = np.stack([root-side*.0075, root+side*.0075, root+way*.07], 2)
        v = spun(q, tri.reshape(len(L), -1, 3))+foot[:, None]
        return many(name, upright(v.reshape(-1, 3, 3)), np.array([[0, 1, 2]]), "needle")
    fold = .18+.45*((own*3.3) % 1); droop = .05+.30*((own*9.1) % 1); wide = .85+.3*((own*5.7) % 1)
    c = []
    for t, w in ROWS[kind]:
        for h in (-1, 1): c.append(np.stack([h*w*wide, np.full(len(L), t), w*wide*fold-droop*t*t], -1))
    v = spun(q, np.stack(c, 1)*size[:, None, None])+foot[:, None]
    return many(name, upright(v), np.array([[2*i, 2*i+1, 2*i+3, 2*i+2] for i in range(5)]), "oakleaf" if kind == 0 else "birchleaf")

def limb_mesh(name, kind, J):
    q = J["q"].astype(float); a = np.arange(5)*2*math.pi/5; j = np.nonzero((J["mark"] & 1) == 0)[0]
    ring = np.stack([np.cos(a), 0*a, np.sin(a)], -1)[None]*np.maximum(J["r"], .0016)[:, None, None]
    v = upright(spun(q, ring)+J["p"][:, None])
    return many(name, np.concatenate([v[j-1], v[j]], 1), np.array([[k, (k+1) % 5, 5+(k+1) % 5, 5+k] for k in range(5)]), ("oakwood", "pinewood", "birchwood")[kind])

def seed_offsets():
    """How high the joints of each tree lie. FarOaks.ring draws its numbers in this order."""
    s, res = 0x51f0a6c3, []
    def nxt():
        nonlocal s; s = (s*1664525+1013904223) & 0xffffffff; return (s >> 8)/16777216
    for i in range(19):
        d = [nxt() for _ in range(7)]; res.append(STOREY*d[5])
    return res

def trunk_bend(y, n):
    a, k = y*.392699, n*1.7
    return V((.30*math.sin(a+k)+.11*math.sin(2*a+2.3*k), -(.27*math.cos(a+1.6*k)+.12*math.sin(2*a+k)), 0))

def strip():
    """A piece of the wood behind, 32 m wide and 16 m high, that goes on in all four directions. It is made of
    the trees of the ring, each turned another way, and seen from below, as the climb sees it."""
    WIDE, TALL, TILT = 32.0, 16.0, .62
    w = 1024 if QUICK else 4096
    s = fresh(w, w//2, 160)
    r = random.Random(5)
    trees = ring_trees(); offsets = seed_offsets(); parts = []
    row = (4, 1, 8, 0, 6, 3, 11, 13, 17)
    for i, n in enumerate(row):
        t = trees[n]; kind = t["kind"]
        x, y, a = WIDE*(i+r.uniform(.15, .85))/len(row), r.uniform(-4.5, 4.5), r.uniform(0, 6.28)
        turn_ = Matrix.Rotation(a, 4, "Z"); rad = r.uniform(.17, .36)
        pts = [trunk_bend(TALL*j/48, n)+UP*(TALL*j/48) for j in range(49)]
        rs = [rad*(1+.05*math.sin(j*2.1+i)*(0 < j < 48)) for j in range(49)]
        trunk = wood_mesh("trunk%d" % i, [(pts, rs)], 20, ("oakwood", "pinewood", "birchwood")[kind])
        parts.append((V((x, y, 0)), trunk, turn_))
        for half in (0, 1):
            J = [c[0] for c in t[half]]; L = [c[1] for c in t[half] if len(c[1])]
            base = V((x, y, (offsets[n]+half*8) % TALL))
            # The bones of each quarter begin anew, so they can lie one after the other.
            parts.append((base, limb_mesh("limbs%d-%d" % (i, half), kind, np.concatenate(J)), turn_))
            if L: parts.append((base, leaf_mesh("leaves%d-%d" % (i, half), kind, np.concatenate(L)), turn_))
    n = 0
    for ox in (-1, 0, 1):
        for oz in (-2, -1, 0, 1):
            for base, mesh, m in parts:
                q = base+V((ox*WIDE, 0, oz*TALL))
                if q.x < -7 or q.x > WIDE+7 or q.z < -26 or q.z > TALL+13: continue
                link(s, mesh, Matrix.Translation(q) @ m); n += 1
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
    # Only to see whether the scene can be built.
    if os.environ.get("DRY") == "1": return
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
