#!/usr/bin/env python3
"""Validate the Metal command-buffer clock. This is not a display test."""
import argparse
import csv
import gzip
import math
from collections import Counter, deque
from pathlib import Path

HEADER = "hz,seconds,slot,run,route,tick,wake_s,encoded_s,gpu_start_s,gpu_end_s,complete_s,thermal"
CYCLE = [("clean", 1500), ("graze", 1518), ("impact", 328), ("clean", 1500)]


def route_at(slot, rate):
    """Recover the expected route from the deadline, independent of the log."""
    step = 120 // rate
    cycle, position = divmod(slot * step, sum(n for _, n in CYCLE))
    for i, (path, length) in enumerate(CYCLE):
        if position < length:
            return 4 * cycle + i + 1, path, position + step
        position -= length
    raise ValueError("bad route length")


def worst(span, deadlines):
    q = deque()
    largest = 0
    for t in sorted(deadlines):
        while q and t - q[0] >= span:
            q.popleft()
        q.append(t)
        largest = max(largest, len(q))
    return largest


def stats(values):
    v = sorted(t * 1000 for t in values)
    return [v[(p * len(v) - 1) // 100] for p in (50, 95, 99, 100)]


def check(source, rate, seconds):
    if source.readline().rstrip() != HEADER:
        raise ValueError("Unexpected columns")
    seen = set()
    end_late = set()
    host_late = set()
    thermal = Counter()
    routes = Counter()
    draws = []
    previous = -1
    last_time = 0
    total = seconds * rate
    for line, row in enumerate(csv.reader(source), 2):
        if len(row) != 12:
            raise ValueError(f"Row {line} has {len(row)} columns")
        hz, duration, slot, run = map(int, row[:4])
        phase, tick = row[4], int(row[5])
        wake, encode, start, end, ret = map(float, row[6:11])
        state = int(row[-1])
        if (hz, duration) != (rate, seconds) or not previous < slot < total:
            raise ValueError(f"Bad schedule at row {line}")
        if (run, phase, tick) != route_at(slot, hz):
            raise ValueError(f"Route does not match the scheduled slot at row {line}")
        due, deadline = slot / rate, (slot + 1) / rate
        if not (math.isfinite(ret) and last_time <= wake <= encode <= start < end <= ret):
            raise ValueError(f"Clock order at row {line}")
        if not due - 1e-7 <= wake < deadline or state not in (0, 1):
            raise ValueError(f"Invalid wake or thermal sample at row {line}")
        if end > deadline:
            end_late.add(slot)
        if ret > deadline:
            host_late.add(slot)
        thermal[state] += 1
        routes[phase] += 1
        seen.add(slot)
        draws.append((slot, wake - due, encode - wake, start - encode, end - start, end - due, ret - due))
        previous, last_time = slot, ret
    # A truncated capture cannot silently pass. A long final command can
    # account for skipped deadlines if it returned after the test interval.
    if not seen or (previous != total - 1 and last_time < seconds):
        raise ValueError("Trace ended before the final scheduled slot")
    skipped = set(range(total)) - seen
    late = skipped | end_late
    print(f"{rate} Hz, {seconds} s, scheduled {total}, rendered {len(draws)}, skipped {len(skipped)}")
    print(f"GPU end late {len(end_late)}, CPU return late {len(host_late)}, late or skipped on GPU {len(late)}")
    print(f"Late or skipped in worst {min(60, seconds)} s {worst(rate*60, late)}, "
          f"adjacent pairs {sum(1 for d in late if d-1 in late)}")
    print(f"Thermal samples by draw, nominal {thermal[0]}, fair {thermal[1]}")
    print(f"Routes by draw, clean {routes['clean']}, grazed {routes['graze']}, impact {routes['impact']}")
    print(f"Last scheduled draw {previous}, last return {last_time:.6f} s")
    names = ("Wake", "Simulate and encode", "Submission to GPU", "GPU", "Due to GPU end", "Due to CPU return")
    print(f"{'Milliseconds':<22}{'p50':>10}{'p95':>10}{'p99':>10}{'Max':>10}")
    for i, name in enumerate(names, 1):
        print(f"{name:<22}" + "".join(f"{v:10.4f}" for v in stats(row[i] for row in draws)))
    print("Start_s Stop_s Draws GPU_p95_ms GPU_late Skipped")
    groups = [[] for _ in range((seconds + 59) // 60)]
    for row in draws:
        groups[row[0] // (60 * rate)].append(row)
    for i, group in enumerate(groups):
        lo, hi = i * 60, min((i + 1) * 60, seconds)
        p95 = stats(row[4] for row in group)[1] if group else float("nan")
        print(f"{lo} {hi} {len(group)} {p95:.4f} {sum(r[0] in end_late for r in group)} "
              f"{(hi-lo)*rate-len(group)}")
    return len(draws), len(end_late), len(host_late)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("file", type=Path)
    cli.add_argument("--hz", type=int, choices=(60, 120), required=True)
    cli.add_argument("--seconds", type=int, required=True)
    args = cli.parse_args()
    if not 1 <= args.seconds <= 7200:
        cli.error("Expected a duration of 1 to 7200 seconds")
    opener = gzip.open if args.file.suffix == ".gz" else open
    try:
        with opener(args.file, "rt", encoding="ascii", newline="") as stream:
            check(stream, args.hz, args.seconds)
    except (OSError, EOFError, ValueError, csv.Error) as error:
        cli.error(str(error))
