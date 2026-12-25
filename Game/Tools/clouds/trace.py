"""A sky of fair-weather clouds with true light in them, seen from below as a full half dome.
blender -b -noaudio -P clouds.py -- OUT SIZE SAMPLES THREADS THICK PARTS
PARTS is a comma list of: sky (evenly lit from all sides, with cover) and sun angles above the horizon in degrees.
The sun stands to the right (+x) in every picture. Equidistant: the middle is straight up, the rim is the horizon."""
import bpy, sys, math, random, numpy as np, openvdb as vdb, time
out, size, samples, threads, thick, parts = sys.argv[sys.argv.index('--')+1:][:6]
size, samples, thick = int(size), int(samples), float(thick)
t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); scene = bpy.context.scene
# Kilometres are metres here, so that nothing gets out of hand. shape.cpp made the field.
raw = open(out+'/shape.raw', 'rb'); nx, ny, nz, _ = np.fromfile(raw, np.int32, 4); V, HALF, _, _ = map(float, np.fromfile(raw, np.float32, 4)); BASE = float(__import__("os").environ.get("BASE","1.10"))
grid = np.fromfile(raw, np.float32).reshape(nz, ny, nx).transpose(2, 1, 0)
g = vdb.FloatGrid(); g.copyFromArray(np.ascontiguousarray(grid), tolerance=.004); g.name = 'density'; g.transform = vdb.createLinearTransform(voxelSize=V); vdb.write(out+'/clouds.vdb', grids=[g])
print('grid', grid.shape, round(time.time()-t0), 's', flush=True); del grid, g
vol = bpy.data.volumes.new('clouds'); vol.filepath = out+'/clouds.vdb'; o = bpy.data.objects.new('clouds', vol); o.location = (-HALF, -HALF, BASE); scene.collection.objects.link(o)
m = bpy.data.materials.new('cloud'); m.use_nodes = True; N, L = m.node_tree.nodes, m.node_tree.links; N.clear()
end = N.new('ShaderNodeOutputMaterial'); sc = N.new('ShaderNodeVolumeScatter'); sc.inputs['Color'].default_value = (.9995, .9997, 1, 1); sc.inputs['Anisotropy'].default_value = .62
at = N.new('ShaderNodeAttribute'); at.attribute_name = 'density'
x = N.new('ShaderNodeMath'); x.operation = 'MULTIPLY'; L.new(at.outputs['Fac'], x.inputs[0]); x.inputs[1].default_value = thick; dens = x.outputs[0]
L.new(dens, sc.inputs['Density']); L.new(sc.outputs[0], end.inputs['Volume']); vol.materials.append(m)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); scene.collection.objects.link(cam); scene.camera = cam
cam.rotation_euler = (math.pi, 0, 0); cam.data.type = 'PANO'; cam.data.clip_end = 1e4
p = cam.data if hasattr(cam.data, 'panorama_type') else cam.data.cycles
p.panorama_type = 'FISHEYE_EQUIDISTANT'; p.fisheye_fov = math.pi
w = bpy.data.worlds.new('w'); scene.world = w; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (1, 1, 1, 1)
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); sun.data.angle = math.radians(.53); scene.collection.objects.link(sun)
r = scene.render; r.engine = 'CYCLES'; r.resolution_x = r.resolution_y = size; r.film_transparent = True; r.threads_mode = 'FIXED'; r.threads = int(threads)
c = scene.cycles; c.device = 'CPU'; c.samples = samples; c.use_adaptive_sampling = True; c.adaptive_threshold = .02; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'
c.max_bounces = 48; c.volume_bounces = 48; c.transparent_max_bounces = 64; c.sample_clamp_indirect = 0; scene.view_settings.view_transform = 'Raw'
s = r.image_settings
if hasattr(s, 'media_type'): s.media_type = 'IMAGE'
s.file_format = 'OPEN_EXR'; s.color_mode = 'RGBA'; s.color_depth = '16'; s.exr_codec = 'ZIP'
for part in parts.split(','):
    t1 = time.time()
    if part == 'sky': bg.inputs[1].default_value = 1; sun.data.energy = 0
    else:
        e = math.radians(float(part)); bg.inputs[1].default_value = 0; sun.data.energy = math.pi
        # The camera looks up and is turned over, so the sun of the picture's right stands at +x.
        sun.rotation_euler = (0, math.pi/2-e, 0)
    r.filepath = f'{out}/clouds-{part}.exr'; bpy.ops.render.render(write_still=True); print('done', part, round(time.time()-t1), 's', flush=True)
