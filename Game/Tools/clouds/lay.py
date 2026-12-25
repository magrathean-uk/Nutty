"""blender -b -P lay.py -- LOW HIGH OUT : the clouds of LOW before those of HIGH, for every light."""
import sys, os, glob, numpy as np, OpenImageIO as oiio
low, high, out = sys.argv[sys.argv.index('--')+1:][:3]; os.makedirs(out, exist_ok=True)
def read(p):
    i = oiio.ImageInput.open(p); s = i.spec(); a = i.read_image(0, 0, 0, 4, 'float'); i.close(); return a
for f in sorted(glob.glob(low+'/clouds-*.exr')):
    n = os.path.basename(f); a, b = read(f), read(high+'/'+n); r = a+b*(1-a[..., 3:4])
    o = oiio.ImageOutput.create(out+'/'+n); s = oiio.ImageSpec(r.shape[1], r.shape[0], 4, 'half'); s.attribute('compression', 'zip'); o.open(out+'/'+n, s); o.write_image(r.astype('float32').copy(order='C')); o.close(); print('laid', n, float(b[..., 3].mean()))
