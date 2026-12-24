#!/usr/bin/env python3
"""Aggregate Window.swift recordings without counting the waits between climbs."""
import argparse
import csv
import math
import re
import statistics
from pathlib import Path


def p(values, percent):
    """Nearest rank, the rule FrameAudit.swift uses."""
    ordered = sorted(values)
    return ordered[(len(ordered) * percent + 99) // 100 - 1]


def inspect(rows, hz):
    stamps = [float(r["presented_seconds"]) for r in rows if r["presented_seconds"]]
    gpu = [float(r["gpu_ms"]) for r in rows if r["gpu_ms"]]
    if len(stamps) < 3 or not gpu or not all(map(math.isfinite, stamps + gpu)):
        raise ValueError("Incomplete or non-finite frame timings")
    gaps = [(y - x) * 1000 for x, y in zip(stamps, stamps[1:])]
    if min(gaps) <= 0:
        raise ValueError("Repeated or reversed timestamps need individual review")
    return gaps, gpu, {
        "submitted": len(rows),
        "presented": len(stamps),
        "missing_stamp": len(rows) - len(stamps),
        "missing_gpu": len(rows) - len(gpu),
        "mean_fps": round(len(gaps) * 1000 / sum(gaps), 3),
        "long_gaps": sum(g > 1200 / hz for g in gaps),
        "gap_p95_ms": round(p(gaps, 95), 3),
        "gap_max_ms": round(max(gaps), 3),
        "gpu_p95_ms": round(p(gpu, 95), 3),
    }


def describe(title, gaps, gpu, hz):
    def stats(data):
        return " / ".join(f"{n:.2f}" for n in (p(data, 50), p(data, 95), p(data, 99), max(data)))

    print(title, f"{len(gaps)} gaps, {len(gaps)*1000/sum(gaps):.3f} fps, "
          f"{sum(g > 1200 / hz for g in gaps)} long gaps")
    print("  p50 / p95 / p99 / max gap ms", stats(gaps))
    print("  p50 / p95 / p99 / max GPU ms", stats(gpu))


def report(log, prefix, count, out):
    text = log.read_text()
    match = re.search(r"Visible Metal view ([^\n]+) request (60|120)", text)
    if not match:
        raise ValueError("No supported display cadence in log")
    hz = int(match[2])
    laps = re.findall(r"^Lap (\d+) thermal (\d+) RSS (-?\d+) Metal (\d+)$", text, re.M)
    if len(laps) != count or text.count("Metres 18.0 submitted ") != count:
        raise ValueError(f"Expected {count} finished climbs, found {len(laps)} lap records")
    all_gaps, all_gpu, results, samples = [], [], [], []
    zero = None
    for index, (lap, thermal, resident, metal) in enumerate(laps, 1):
        if int(lap) != index:
            raise ValueError("Missing lap or out-of-order report")
        path = prefix if count == 1 else Path(f"{prefix}.{index:03d}.csv")
        with path.open(newline="") as f:
            rows = list(csv.DictReader(f))
        if any(int(r["submission"]) != i for i, r in enumerate(rows, len(samples))):
            raise ValueError("Submissions must be consecutive across climbs")
        gaps, gpu, result = inspect(rows, hz)
        all_gaps.append(gaps)
        all_gpu.append(gpu)
        results.append(dict(lap=index, heat=int(thermal), resident_bytes=int(resident),
                            metal_bytes=int(metal), **result))
        for row in rows:
            stamp = row["presented_seconds"]
            if stamp and zero is None:
                zero = float(stamp)
            samples.append([index, row["submission"], f"{float(stamp)-zero:.9f}" if stamp else "",
                            row["gpu_ms"]])

    out.mkdir(parents=True, exist_ok=True)
    with (out / "climbs.csv").open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=results[0].keys())
        writer.writeheader()
        writer.writerows(results)
    with (out / "frames.csv").open("w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["lap", "submission", "presented_elapsed_seconds", "gpu_ms"])
        writer.writerows(samples)
    print(match[1], hz, "Hz", count, "climbs")
    print(len(samples), "submitted", sum(r["presented"] for r in results), "timestamps",
          sum(r["missing_gpu"] for r in results), "GPU times missing")
    describe("Overall", sum(all_gaps, []), sum(all_gpu, []), hz)
    if count >= 24:
        describe("Last 24 climbs", sum(all_gaps[-24:], []), sum(all_gpu[-24:], []), hz)
    worst = max(results, key=lambda r: r["long_gaps"])
    print("Most long gaps in one climb", worst["long_gaps"], "on", worst["lap"])
    print("Thermal state codes", sorted(set(r["heat"] for r in results)))
    for field in ["resident_bytes", "metal_bytes"]:
        values = [r[field] / (1024 * 1024) for r in results]
        print(field, "MiB first / last / min / max / median",
              " ".join(f"{x:.2f}" for x in [values[0], values[-1], min(values), max(values),
                                           statistics.median(values)]))
    print("Report covers within-climb intervals. Does not test fixed slots, repeated poses or retry gaps.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("prefix", type=Path, help="same path supplied in FRAME_CSV")
    parser.add_argument("count", type=int, choices=range(1, 257), metavar="CLIMBS")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    report(args.log, args.prefix, args.count, args.output)
