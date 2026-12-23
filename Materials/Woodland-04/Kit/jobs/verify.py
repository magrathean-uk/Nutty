"""Read-only checks on a single offline family. Works with Python 3.6+."""
import csv
from pathlib import Path
import struct
import sys

SPECS = {"fur": (48, 7, 2), "branch": (72, 22, 2), "leaf": (12, 5, 2)}


def require(ok, why):
    if not ok:
        raise ValueError(str(why))


def rows(path):
    with path.open("r", encoding="ascii", newline="") as stream:
        return list(csv.DictReader(stream))


def png(path, edge, bits, mode):
    with path.open("rb") as stream:
        hdr = stream.read(29)
    require(hdr[:16] == b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR", path)
    require(struct.unpack(">IIBB", hdr[16:26]) == (edge, edge, bits, mode), path)


def verify(root, family, full):
    total, first, count = SPECS[family]
    edge = 8192 if full else 512
    ids = range(total) if full else range(first, first + count)
    subset = [root / "{}-{:03}".format(family, i) for i in ids]
    require(set(root.glob(family + "-*")) == set(subset), "variant list")
    seeds = set()
    for i, base in zip(ids, subset):
        require(base.is_dir() and not base.is_symlink(), base)
        recipe, = rows(base / "recipe.csv")
        require(int(recipe["variant"]) == i and int(recipe["size"]) == edge, base)
        seeds.add(int(recipe["seed"]))
        png(base / "colour.png", edge, 8, 6)
        png(base / "traits.png", edge, 8, 2)
        png(base / ("length-um.png" if family == "fur" else "height.png"), edge, 16, 0)
        png(base / "inspect.png", min(1024, edge), 8, 6)
        stats = rows(base / "stats.csv")
        require(len(stats) == (8 if family == "leaf" else 1), base)
        for slot, r in enumerate(stats):
            n = edge * edge // len(stats)
            valid = int(r["covered"])
            require(int(r["group"]) == slot and int(r["texels"]) == n, base)
            require(n // 12 < valid < n * 3 // 4 if family == "leaf" else valid == n, base)
            require(0 <= int(r["min_scalar"]) < float(r["mean_scalar"]) < int(r["max_scalar"]) <= 65535, base)
        if family == "fur":
            require(len(rows(base / "roots.csv")) == 1024, base)
            record, = rows(base / "guide-check.csv")
            require(int(record["poses"]) == 5 and int(record["roots"]) == 1024, base)
            require(float(record["max_length_error_m"]) < 1.e-7, base)
            require(float(record["mean_compression_m"]) > 0 and float(record["mean_wind_separation_m"]) > .0001, base)
            require((base / "guides.obj").read_text().count("\nl ") == 5120, base)
        elif family == "leaf":
            data = rows(base / "leaves.csv")
            require([int(r["leaf"]) for r in data] == list(range(8*i, 8*i+8)), base)
            obj = (base / "blades.obj").read_text()
            require("mtllib blades.mtl" in obj and (base / "blades.mtl").is_file(), base)
            require(obj.count("\no ") == 8 and obj.count("\nf ") == 1360, base)
            coords = [tuple(map(float, p.split()[1:])) for p in obj.splitlines() if p.startswith("vt ")]
            require(len(coords) == 8*11*18, base)
            for j, r in enumerate(data):
                part = coords[j*198:(j+1)*198]
                require(all(int(u*4) == j % 4 and int((1-v)*2) == j // 4 for u,v in part), base)
                require(abs(part[16][0] - float(r["anchor_u"])) < 1.e-6, base)
                require(abs(1 - part[16][1] - float(r["anchor_v"])) < 1.e-6, base)
        else:
            record, = rows(base / "mesh-check.csv")
            require(int(record["variant"]) == i and int(record["components"]) == 1, base)
            require(int(record["boundary_edges"]) == 0 and .2 < float(record["volume_m3"]) < 1.35, base)
            require((base / "junction.obj").stat().st_size > 1000000, base)
            require((base / "junction.mtl").is_file() and len(rows(base / "axis.csv")) >= 5, base)
    require(len(seeds) == len(ids), "duplicate seed")
    print("PASS {} x {} at {} by {}, {} maps plus proxies and geometry".format(
        len(ids), family, edge, edge, len(ids)*3))


if __name__ == "__main__":
    require(len(sys.argv) == 4 and sys.argv[3] in ("--smoke", "--full"), "verify.py PATH FAMILY MODE")
    verify(Path(sys.argv[1]), sys.argv[2], sys.argv[3] == "--full")
