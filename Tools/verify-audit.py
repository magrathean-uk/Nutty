"""Independently replay the slot decisions in a saved Nutty frame audit."""
import argparse
import bisect
import csv
import gzip
import math
import re
from collections import Counter, defaultdict
from itertools import accumulate
from pathlib import Path

def require(test, message):
    if not test:
        raise ValueError(message)


def distribution(samples):
    if not samples:
        return [0, "", "", "", ""]
    ordered = sorted(samples)
    n = len(ordered)
    return [n] + [round(ordered[math.ceil(n * quantile / 100)-1], 5)
                  for quantile in (50, 95, 99, 100)]


def analyse(folder, output):
    report = (folder / "summary.txt").read_text()
    require(report.startswith("COMPLETE\n"), "Not a complete capture")
    seconds, hz = map(int, re.search(r"requested (\d+) s at (\d+) Hz", report).groups())
    due = float(re.search(r"first_due_s ([0-9.]+),", report)[1])
    labels = re.search(r"branch_heights_m ([0-9.,]+)",report)
    heights = [float(x) for x in labels[1].split(",")] if labels else [3.6,7.6,12,15]
    require(len(heights)==4 and heights==sorted(set(heights)), "Unexpected course")
    scenario = re.search(r"scenario (\w+), completed clean (\d+), recovered (\d+), impacts (\d+)", report)
    mode = scenario[1] if scenario else "clean"
    require(mode in {"clean","mixed"}, "Invalid audit scenario")
    def end_tick(run):
        return (1500,1518,328,1500)[(run-1)%4] if mode=="mixed" else 1500
    if scenario:
        started = int(re.search(r"climbs started (\d+)",report)[1])
        completed = [int(n) for n in scenario.groups()[1:]]
        require(0 <= started-sum(completed) <= 1,"Missing climb results")
        expected = Counter(end_tick(n) for n in range(1, 1+sum(completed)))
        require(completed == [expected[n] for n in (1500,1518,328)], "Wrong climb sequence")
    slots = seconds * hz
    edges = [due + (s - 0.5)/hz for s in range(slots+1)]
    per_slot = bytearray(slots)
    stamps, gap_groups = [], defaultdict(list)
    records = folder / "frames.csv"
    if records.is_file():
        stream = records.open()
    else:
        stream = gzip.open(folder / "frames.csv.gz", "rt")
    with stream:
        frames = list(csv.DictReader(stream))
    require(len(frames)==int(re.search(r"submissions (\d+),",report)[1]), "Missing submissions")
    dimensions = {(int(x["width"]), int(x["height"])) for x in frames}
    require(len(dimensions)==1 and min(*next(iter(dimensions)))>0, "Invalid or changing dimensions")
    outcomes = Counter()
    nearest = defaultdict(list)
    metrics = defaultdict(lambda: defaultdict(list))
    passes = defaultdict(int)
    last_near = None
    start_time = -1
    no_evidence = 0
    for index, row in enumerate(frames):
        require(int(row["serial"])==index, "Missing or reordered submission")
        start = float(row.get("draw_start_s") or row["submitted_s"])
        submitted = float(row["submitted_s"])
        require(submitted >= start > start_time, "Clock reversal in draw")
        start_time = start
        scene = int(row["run"]), float(row["tick"])
        require(scene[0] > 0 and math.isfinite(scene[1]) and 0 <= scene[1] <= end_tick(scene[0]), "Impossible tick")
        if index and scene[0]!=previous_run:
            require(previous_tick == end_tick(previous_run) and scene == (previous_run+1,0), "Wrong retry")
        previous_run, previous_tick = scene
        near = row["near_branch"]=="1"
        group = None
        if row.get("metres"):
            height = float(row["metres"])
            require(math.isfinite(height) and 0 <= height <= 18, "Invalid height")
            delta = [abs(height-b) for b in heights]
            distance = min(delta)
            require(abs(distance-0.6)<.00001 or near == (distance<=.6), "A near pass was mislabelled")
            if near:
                group = "run_%03d_pass_%02d" % (scene[0],delta.index(distance)+1)
        elif near:
            if last_near != scene[0]:
                passes[scene[0]] += 1
            group = "run_%03d_pass_%02d" % (scene[0], passes[scene[0]])
        last_near = scene[0] if near else None
        shown = float(row["presented_s"]) if row["presented_s"] else None
        if shown:
            require(shown >= submitted and math.isfinite(shown), "Impossible presentation")
            require(float(row["callback_s"]) >= shown-0.001, "Callback predates presentation")
            stamps.append((shown, index, scene, group))
        t = shown or submitted
        n = bisect.bisect_right(edges, t)-1
        if not 0 <= n < slots:
            continue
        if not shown:
            outcomes["no_callback" if shown is None else "dropped"] += 1
        buckets = ["all"]
        if slots >= 300*hz and n >= slots-300*hz:
            buckets.append("last_5_min")
        if near:
            buckets.extend(["near", group])
            nearest[group].append(n)
        for bucket in buckets:
            dest = metrics[bucket]
            for key in ("draw_cpu_ms", "drawable_wait_ms", "gpu_ms"):
                if row[key]:
                    value = float(row[key])
                    require(math.isfinite(value) and value>=0, "Impossible "+key)
                    if value>0 or key=="drawable_wait_ms":
                        dest[key].append(value)
                elif key == "gpu_ms" and bucket=="all":
                    no_evidence += 1
            if shown:
                dest["draw_to_screen_ms"].append((shown-start)*1000)
                if row.get("draw_start_s"):
                    dest["commit_to_screen_ms"].append((shown-submitted)*1000)
            dest["footprint_MiB"].append(float(row["footprint_bytes"])/1048576)
    newest, last_time, prev, prev_group = (-1, -1), None, None, None
    for t, _, scene, group in sorted(stamps):
        n = bisect.bisect_right(edges,t)-1
        valid = 0 <= n < slots
        if t==last_time or scene<=newest:
            if valid:
                outcomes["repeated_time" if t==last_time else "repeated_pose"] += 1
        else:
            if valid:
                outcomes["extra" if per_slot[n] else "counted"] += 1
                per_slot[n] = 1
                if prev is not None and edges[0] <= prev:
                    gap = 1000*(t-prev)
                    gap_groups["all"].append(gap)
                    if seconds>=300 and n>=slots-hz*300:
                        gap_groups["last_5_min"].append(gap)
                    if group or prev_group:
                        gap_groups["near"].append(gap)
                        gap_groups[group or prev_group].append(gap)
            prev, prev_group = t, group
        newest = max(scene,newest)
        last_time = t

    missed = slots - sum(per_slot)
    adjacent = sum(not a and not b for a,b in zip(per_slot,per_slot[1:]))
    summary = re.search(r"ALL slots (\d+) missed (\d+) .*? adjacent (\d+)",report)
    require((slots,missed,adjacent)==tuple(map(int,summary.groups())), "Slot totals disagree")
    expected = re.search(r"counted (\d+) extra (\d+) repeated pose (\d+) repeated time (\d+) dropped (\d+) no callback (\d+)",report)
    require([outcomes[k] for k in ("counted","extra","repeated_pose","repeated_time","dropped","no_callback")]
            == list(map(int,expected.groups())), "Presentation classifications disagree")
    for key in ("gap_ms","draw_cpu_ms","gpu_ms"):
        values = gap_groups["all"] if key=="gap_ms" else metrics["all"][key]
        printed = re.search(fr"  {key} n (\d+) p50 (\S+) p95 (\S+) p99 (\S+) max (\S+)",report)
        require(printed and all(abs(a-float(b)) < .00052 for a,b in zip(distribution(values),printed.groups())),
                "Distribution disagrees for "+key)
    worst = None
    if seconds>=60:
        total = [0]+list(accumulate(1-s for s in per_slot))
        worst = max(b-a for a,b in zip(total,total[60*hz:]))
        require(worst==int(re.search(r"worst minute from slot \d+ missed (\d+)",report)[1]),"Worst minute disagrees")
    print(f"Verified {slots} slots, {missed} misses, {adjacent} adjacent, worst minute {worst}, missing GPU {no_evidence}")
    print("Draw to screen ms, n / p50 / p95 / p99 / max",distribution(metrics["all"]["draw_to_screen_ms"]))
    if output:
        with output.open("x",newline="") as handle:
            writer = csv.writer(handle)
            writer.writerow(["phase","measure","samples","p50","p95","p99","max"])
            for bucket, data in metrics.items():
                for key, values in [*data.items(),("gap_ms",gap_groups[bucket])]:
                    writer.writerow([bucket,key,*distribution(values)])
                if bucket in nearest:
                    cells = nearest[bucket]
                    writer.writerow([bucket,"missed_slots_between_first_and_last_sample",max(cells)-min(cells)+1,
                                     "","","",sum(1-per_slot[n] for n in range(min(cells),max(cells)+1))])


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture",type=Path)
    parser.add_argument("--csv",type=Path,help="Write per-pass timing distributions to a new file")
    args = parser.parse_args()
    analyse(args.capture,args.csv)
