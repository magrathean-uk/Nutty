"""Make one self-contained comparison page. All images are original diagnostic sheets."""
import argparse
import base64
import csv
import json
from pathlib import Path

here = Path(__file__).parent.resolve()
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("masters", type=Path)
parser.add_argument("previews", type=Path)
parser.add_argument("page", type=Path)
args = parser.parse_args()


def rows(p):
    with p.open(encoding="ascii", newline="") as stream:
        return list(csv.DictReader(stream))


def sheet(key):
    data = (args.previews / (key + ".jpg")).read_bytes()
    return "data:image/jpeg;base64," + base64.b64encode(data).decode()


def outline(name, n, first=0):
    scores = {k:{} for k in range(first, first+n)}
    group = "branch" if name == "branch" else "leaf"
    for pair in rows(args.previews / f"{group}-outlines-pairs.csv"):
        i, j = int(pair["first"]), int(pair["second"])
        if i in scores and j in scores:
            scores[i][j] = scores[j][i] = float(pair["intersection_over_union"])
    order = [int(s["id"]) for s in rows(args.previews / f"{name}-order.csv")]
    if sorted(order) != list(scores):
        raise ValueError(name)
    return {str(j):[order[(i+1)%n], max(scores[j], key=scores[j].get), round(max(scores[j].values())*100, 1)]
            for i,j in enumerate(order)}


sets = {"branch":{}, "fur":{}, "green":{}, "dry":{}}
growth = rows(args.previews / "growth.csv")
if len(growth) != 72:
    raise ValueError("Missing growth maps")
for k in range(72):
    r, = rows(args.masters / f"branch-{k:03}/mesh-check.csv")
    sets["branch"][str(k)] = [int(r["form"]), int(r["habit"]), int(r["vintage"]), int(r["faces"]),
                              float(growth[k]["moss_mean_percent"]),float(growth[k]["lichen_mean_percent"])]
for k,r in enumerate(rows(args.previews / "poses.csv")):
    vals, = rows(args.masters / f"fur-{k:03}/guide-check.csv")
    sets["fur"][str(k)] = [round(float(r["mean_opposite_tip_distance_mm"]), 3),
                           round(float(vals["mean_compression_m"])*1000, 3)]
for k in range(12):
    for r in rows(args.masters / f"leaf-{k:03}/leaves.csv"):
        sets["green" if k < 6 else "dry"][r["leaf"]] = [k, int(r["donor"]), round(float(r["flex"]), 2)]
if list(map(len, sets.values())) != [72, 48, 48, 48]:
    raise ValueError("Incomplete library")
images = ["green","dry","poses","growth","fur-colour","branch-colour"]
for j in [1,2,3]:
    images.extend([f"shape-{j}", f"wood-{j}"])
data = dict(images={name:sheet(name) for name in images}, sets=sets,
            choices=dict(branch=outline("branch",72),green=outline("green",48),dry=outline("dry",48,48)))
template = (here / "compare.html.in").read_text(encoding="utf-8")
if template.count("@@DATA@@") != 1:
    raise ValueError("Missing template placeholder")
blob = json.dumps(data, separators=(",",":"), ensure_ascii=True).replace("<", "\\u003c")
args.page.write_text(template.replace("@@DATA@@", blob), encoding="utf-8")
print("Wrote 12 sheets and 216 entries to", args.page.name, args.page.stat().st_size, "bytes")
