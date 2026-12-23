"""Pool RGB errors from the offscreen motion comparison."""
from collections import defaultdict
from pathlib import Path
import argparse
import csv
import math

def check(condition, message):
    if not condition:
        raise ValueError(message)


def report(folder):
    with (folder/"motion.csv").open() as f:
        raw = list(csv.DictReader(f))
    clips = ("first","crossing","last","graze","impact")
    thirds = ("canopy","middle","foreground")
    bins = defaultdict(list)
    for row in raw:
        key = row["sequence"], int(row["colour_samples"]), row["region"]
        bins[key].append(row)
    n = len(bins["first",1,"full"])
    check(len(raw)==n*len(clips)*12 and n>=2, "Mismatched sequence lengths")
    empty = "delta_squared_error"
    for scene in clips:
        baseline = bins[scene,1,"full"]
        for samples in (1,2,4):
            for part in (*thirds,"full"):
                items = bins[scene,samples,part]
                check(len(items)==n, "Missing sampling mode or region")
                for i,r in enumerate(items):
                    check((r["tick"],r["height_m"])==(baseline[i]["tick"],baseline[i]["height_m"]), "Pose mismatch")
                    check((r[empty]=="") == (i==0),"Invalid first difference")
                    for k in ("channels","absolute_error","squared_error",empty):
                        value = float(r[k] or 0)
                        check(math.isfinite(value) and value>=0,"Non-finite error")
                    check(int(r["channels"])>0,"Empty region")
                bins["all",samples,part].extend(items)
            for i,whole in enumerate(bins[scene,samples,"full"]):
                for key in ("channels","absolute_error","squared_error",empty):
                    total = sum(float(bins[scene,samples,p][i][key] or 0) for p in thirds)
                    check(math.isclose(total,float(whole[key] or 0),rel_tol=1e-7,abs_tol=1e-6), "Regional sums disagree")

    with (folder/"comparison.csv").open("x",newline="") as out:
        writer = csv.writer(out)
        writer.writerow(("sequence","colour_samples","region","frames","differences","mae","rms","delta_rms","delta_p95"))
        for (scene,samples,part),rows in sorted(bins.items()):
            diff = [r for r in rows if r[empty]]
            def mean(group,measure):
                return sum(float(r[measure]) for r in group)/sum(int(r["channels"]) for r in group)
            deltas = sorted(math.sqrt(float(r[empty])/int(r["channels"])) for r in diff)
            metrics = [mean(rows,"absolute_error"),math.sqrt(mean(rows,"squared_error")),
                       math.sqrt(mean(diff,empty)),deltas[math.ceil(95*len(deltas)/100)-1]]
            line = [scene,samples,part,len(rows),len(diff),*[round(v,5) for v in metrics]]
            writer.writerow(line)
            if scene=="all" and part=="full":
                print("Samples",samples,"MAE, RMS, change RMS, p95 of frame change RMS",*line[5:])


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    report(p.parse_args().folder)
