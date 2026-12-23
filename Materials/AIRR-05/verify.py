"""Check the exported oak using only Python, independently of Swift and Metal."""
from collections import Counter, defaultdict
import csv
import hashlib
import math
from pathlib import Path
import struct
import sys

if not __debug__:
    raise SystemExit("Do not disable assertions in this verifier.")
base = Path(__file__).resolve().parent
if len(sys.argv) > 1:
    base = Path(sys.argv[1]).resolve(strict=True)
sums = base / 'SHA256SUMS'
if sums.is_file():
    expected = {}
    for line in sums.read_text().splitlines():
        h, name = line.split('  ')
        assert name not in expected and Path(name).name == name and len(h) == 64
        expected[name] = h
    assert {p.name for p in base.iterdir() if p.name != sums.name} == set(expected)
    for name, digest in expected.items():
        target = base / name
        assert target.is_file() and not target.is_symlink()
        assert hashlib.sha256(target.read_bytes()).hexdigest() == digest
    print("Verified",len(expected),"checksums.")

def rows(name):
    with (base / name).open(newline='') as f:
        return list(csv.DictReader(f))

shapes = {'trunk':(167185,331776), 'boughs':(74834,126922), 'leaves':(95628,47814),
          'left':(23129,17899), 'right':(23129,17899)}
for mesh,(verts,tris) in shapes.items():
    vb = (base / (mesh+'.v12f')).read_bytes()
    ib = (base / (mesh+'.tri')).read_bytes()
    assert len(vb)==48*verts and len(ib)==12*tris
    assert all(math.isfinite(v) for v, in struct.iter_unpack('<f',vb))
    for i,tri in enumerate(struct.iter_unpack('<3I',ib)):
        assert len(set(tri)) == 3 and max(tri) < verts
        if mesh=='trunk':
            y,x=divmod(i//2,144)
            t=y*145+x
            assert tri==((t,t+1,t+145) if i%2==0 else (t+145,t+1,t+146))
    if mesh=='trunk':
        trunk=vb
        for row in range(1153):
            left=145*row*48
            assert trunk[left:left+12]==trunk[left+144*48:left+144*48+12]
    if mesh in {'leaves','boughs'}:
        w=(base / (mesh+'.wind4f')).read_bytes()
        assert len(w)==verts*16 and all(math.isfinite(v) for v, in struct.iter_unpack('<f',w))
print("Verified",sum(v for v,t in shapes.values()),"vertices and",sum(t for v,t in shapes.values()),"triangles.")
limbs=rows("collisions.csv")
assert len(limbs)==12 and Counter(l['primary'] for l in limbs)=={'1':4,'0':8}
assert Counter(float(l['height_m']) for l in limbs)=={3.6:3,7.6:3,12.0:3,16.0:3}

# Intersect a radial ray with each face in the height slice of a candidate trunk cell.
def point(i):
    return struct.unpack_from('<fff',trunk,i*48)
def radial(px,py,pz):
    u=(math.atan2(px,pz)/math.tau+0.5)*144.
    col=int(u)%144
    row=int((py+.5)*1152/25)
    i=145*row+col
    radius=math.hypot(px,pz)
    def polar(id):
        x,_,z=point(id)
        return ((x*px+z*pz)/radius,(x*pz-z*px)/radius)
    f=(py-point(i)[1])/(point(i+145)[1]-point(i)[1])
    def line(start,end):
        return tuple(a+(b-a)*f for a,b in zip(polar(start),polar(end)))
    middle=line(i+1,i+145)
    for outer in (line(i,i+145),line(i+1,i+146)):
        if outer[1]*middle[1]<=0:
            t=outer[1]/(outer[1]-middle[1])
            return outer[0]+(middle[0]-outer[0])*t
    raise AssertionError(('Missed cell',px,py,pz,u,row))

series = {
    'clean':(1500,'summit'), 'graze':(1518,'summit'), 'impact':(328,'impact'),
    '215-base':(1323,'impact'), '215-early50':(1518,'summit'),
    '4383-base':(1518,'summit'), '4383-early100':(1324,'impact'),
}
samples=rows('samples.csv')
events=rows('events.csv')
assert len(samples)==sum(n+49 for n,_ in series.values())==9372
assert len(events)==541
events_by_sample=defaultdict(list)
for ev in events:
    k=int(ev['sample'])
    assert samples[k]['path']==ev['path'] and samples[k]['tick']==ev['tick']
    assert int(ev['audio_sample_48k'])==int(ev['tick'])*400
    assert samples[k]['settle_ticks']=='0'
    events_by_sample[k].append(ev['event'])
assert Counter(e['event'] for e in events)==dict(left=256,right=253,finish=4,collision=3,scrape=3,clear=22)
def raw(name,count):
    data=(base / name).read_bytes()
    assert len(data)==16*len(samples)*count
    assert all(math.isfinite(v) for v, in struct.iter_unpack('<f',data))
    return data
params=raw('uniforms.f32',15)
nails=raw('claws.f32',8)
arms=raw('arms.f32',44)
cursor=0
errors=[]
for path,(end,phase) in series.items():
    cleared=0
    prev=0.
    for i in range(end+49):
        sample=samples[cursor]
        assert int(sample['sample'])==cursor and sample['path']==path
        tick=min(i,end)
        assert int(sample['tick'])==tick and int(sample['settle_ticks'])==i-tick
        assert sample['phase']==('climbing' if i<end else phase)
        assert all(math.isfinite(float(v)) for key,v in sample.items() if key not in ('path','phase'))
        height=float(sample['height_m'])
        assert prev<=height<=18 and abs(float(sample['steer']))<=1
        prev=height
        actions=events_by_sample[cursor]
        cleared+=actions.count('clear')
        assert int(sample['passed'])==cleared
        if i==end: assert actions[-1]==('collision' if phase=='impact' else 'finish')
        q=struct.unpack_from('<60f',params,cursor*240)
        assert abs(q[3]-i/120)<2e-5
        axes=[q[j:j+3] for j in (4,8,12)]
        for a in axes: assert abs(math.hypot(*a)-1)<2e-6
        for a,b in [(0,1),(1,2),(0,2)]:
            assert abs(sum(s*t for s,t in zip(axes[a],axes[b])))<2e-6
        assert abs(q[7]/q[11]-1206/2622)<2e-6
        for k in range(8):
            x,y,z,lift=struct.unpack_from('<4f',nails,(cursor*8+k)*16)
            assert lift==q[23+(k//4)*4]
            if not lift: errors.append(abs(math.hypot(x,z)-radial(x,y,z)+.00025))
        for k in range(44):
            x,y,z,flag=struct.unpack_from('<4f',arms,(cursor*44+k)*16)
            assert flag==1 and abs(y-height)<.5 and .25<math.hypot(x,z)<.65
        cursor+=1
assert len(errors)==15032 and max(errors)<1.e-5
print(f"Verified {cursor} poses, {len(events)} event anchors and {len(errors)} loaded tips.")
print(f"Maximum radial error against the exported triangle mesh was {max(errors)*1000:.7f} mm.")

sources=rows('sources.csv')
assert len(sources)==63 and sum(int(s['bytes']) for s in sources)==4426575387
assert len({s['archive_key'] for s in sources})==63
assert sum(s['archive_key'].endswith('.png') for s in sources)==30
included=[s for s in sources if s['included_as']]
assert len(included)==8
for s in included:
    item=base/s['included_as']
    assert item.name==s['included_as'] and item.is_file() and not item.is_symlink()
    assert item.stat().st_size==int(s['bytes'])
    assert hashlib.sha256(item.read_bytes()).hexdigest()==s['sha256']
for colour in ['005','029']:
    prefix='fur-'+colour+'-'
    roots=rows(prefix+'roots.csv')
    assert len(roots)==1024
    groups={}
    for l in (base/(prefix+'guides.obj')).read_text().splitlines():
        if l.startswith('g '):
            current=l.split()[1]
            assert current not in groups
            groups[current]=[]
        elif l.startswith('v '):
            pos=tuple(map(float,l.split()[1:]))
            assert len(pos)==3 and all(math.isfinite(x) for x in pos)
            groups[current].append(pos)
    assert set(groups)=={'rest','gust_left','gust_right','brush','release'}
    for guide in groups.values():
        assert len(guide)==6144
        for n,root in enumerate(roots):
            assert n==int(root['guide'])
            assert guide[6*n]==tuple(float(root['root_'+c+'_m']) for c in 'xyz')
print("Verified both guide sets, their 10,240 individual curves and the optional asset catalogue.")
