"""Estimate held-out tip motion on the Woodland 04 forearm studies."""

import argparse
import csv
import hashlib
import io
import math
import sys
from pathlib import Path


def ease(v):
    x = max(0.0, min(1.0, v))
    return x*x*(3-2*x)


def pressure(u, v):
    lateral = abs((u-.03+.5) % 1 - .5)
    return ease((.13-lateral)/.055) * ease((.34-abs(v-.56))/.13)


def describe(errors):
    ordered = sorted(errors)
    ranks = [math.ceil(len(ordered)*p/100)-1 for p in (50, 95, 99, 100)]
    return [len(errors)] + [round(ordered[k], 6) for k in ranks]


def load(read):
    roots = list(csv.DictReader(io.StringIO(read('roots.csv'))))
    poses = {}
    for line in read('guides.obj').splitlines():
        if line.startswith('g '):
            group = line.split()[1]
            poses[group] = []
        elif line.startswith('v '):
            poses[group].append(tuple(map(float, line.split()[1:])))
    assert set(poses) == {'rest', 'gust_left', 'gust_right', 'brush', 'release'}
    assert all(len(r) == 6144 for r in poses.values()) and len(roots) == 1024
    info = next(csv.DictReader(io.StringIO(read('guide-check.csv'))))
    samples = []
    for i, root in enumerate(roots):
        assert int(root['guide']) == i
        u, v, length = map(float, [root['u'], root['v'], root['length_m']])
        sn, cs = math.sin(u*math.tau), math.cos(u*math.tau)
        assert all(pose[i*6] == poses['rest'][i*6] for pose in poses.values())
        x, y, z = (b-a for a,b in zip(poses['rest'][i*6+5], poses['brush'][i*6+5]))
        tip = ((x*cs-z*sn)/length, y/length, (x*sn+z*cs)/length)
        samples.append((u, v, length, pressure(u,v), tip))
    assert int(info['pressed_guides']) == sum(p>.9 for _,_,_,p,_ in samples)
    return samples


def predict(samples, nx, ny, weight):
    groups, targets = {}, []
    for u,v,length,p,tip in samples:
        field = {'uniform':1., 'local':p, 'offset':pressure(u-1/64,v)}[weight]
        cell = (int(u*nx), int(v*ny))
        state = groups.setdefault(cell, [0.,0.,0.,0.])
        state[0] += field**2
        for j in range(3):
            state[j+1] += field*tip[j]
        if p > .001:
            targets.append((cell, field, tip, length))
    assert len(groups) == nx*ny
    errors = []
    for cell, field, tip, length in targets:
        # Remove the target from both sides of the least-squares fit.
        state = groups[cell]
        denominator = state[0] - field*field
        guess = [(state[j+1]-field*tip[j])*field/denominator if denominator>1e-10 else 0.
                 for j in range(3)]
        errors.append(math.dist(tip,guess)*length*1000.)
    return errors


def main():
    if not __debug__:
        raise SystemExit('Keep Python checks enabled.')
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('masters', type=Path, help='The directory containing fur-000 through fur-047.')
    args = parser.parse_args()
    index = Path(__file__).resolve().parents[2] / 'Inventory' / 'SHA256SUMS'
    hashes = {path:sha for sha,path in (s.split('  ',1) for s in index.read_text().splitlines())}
    totals = {}
    writer = csv.writer(sys.stdout, lineterminator='\n')
    writer.writerow(['set','around','along','input','affected_guides','median_mm','p95_mm','p99_mm','max_mm'])
    for number in range(48):
        def read(name):
            rel = f'fur-{number:03}/{name}'
            blob = (args.masters / rel).read_bytes()
            assert hashlib.sha256(blob).hexdigest() == hashes['Materials/Woodland-04/Masters/'+rel]
            return blob.decode()
        samples = load(read)
        for nx,ny in [(6,4),(8,6),(8,3),(12,4)]:
            for model in ('uniform','local','offset'):
                key = (nx,ny,model)
                errors = predict(samples, *key)
                totals.setdefault(key, []).extend(errors)
                writer.writerow([number, *key, *describe(errors)])
    for key,errors in totals.items():
        writer.writerow(['all', *key, *describe(errors)])


if __name__ == '__main__':
    main()
