"""Select an order for visual comparison, using shapes saved by proof.cc."""
import csv
from pathlib import Path
from statistics import mean
import sys


def rows(p):
    with p.open(encoding="ascii", newline="") as f:
        return list(csv.DictReader(f))


def order(output, name, ids, kinds, scores):
    # Test each possible starting shape. Delay a source until all other sources
    # have appeared. Break ties using the maximum overlap in the last 3 slots.
    n = len({kinds[j] for j in ids})
    if any(sum(kinds[k] == kinds[i] for k in ids) != len(ids)//n for i in ids):
        raise ValueError("Unbalanced groups")

    def statistics(seq):
        d = [scores[a,b] for a,b in zip(seq, seq[1:]+seq[:1])]
        return max(d), mean(d)

    def trial(first):
        remaining = set(ids)
        seen = [first]
        remaining.remove(first)
        while remaining:
            available = [j for j in remaining if kinds[j] not in [kinds[i] for i in seen[1-n:]]]
            if not available:
                return None

            def rank(j):
                compare = seen[-3:]
                if len(remaining) <= 3:
                    compare = compare + seen[:4-len(remaining)]
                overlaps = [scores[j,i] for i in compare]
                return max(overlaps), scores[j,seen[-1]], sum(overlaps), j

            chosen = min(available, key=rank)
            seen.append(chosen)
            remaining.remove(chosen)
        return seen

    candidates = [t for t in map(trial, ids) if t is not None]
    # Reassign whole source columns or two specimens of the same type.
    # Preserve donor spacing even where the sequence wraps.
    def improve(s):
        def quality(q):
            adjacent = [scores[a,b] for a,b in zip(q,q[1:]+q[:1])]
            return max(adjacent), sum(adjacent)
        for _ in range(12):
            winner, value = s, quality(s)
            for a in range(len(s)):
                for b in range(a+n,len(s),n):
                    t = s.copy()
                    t[a], t[b] = t[b], t[a]
                    cost = quality(t)
                    if cost < value:
                        winner, value = t, cost
            for a in range(n):
                for b in range(a+1,n):
                    t = s.copy()
                    t[a::n],t[b::n] = t[b::n],t[a::n]
                    cost = quality(t)
                    if cost < value:
                        winner, value = t, cost
            if winner == s:
                break
            s = winner
        return s

    fixed = [sorted(j for j in ids if kinds[j] == g) for g in sorted({kinds[k] for k in ids})]
    candidates.append([k for group in zip(*fixed) for k in group])
    seq = min(map(improve, candidates), key=statistics)
    if sorted(seq) != ids:
        raise ValueError("Lost an item")
    for i in range(len(seq)):
        if len({kinds[k] for k in (seq+seq)[i:i+n]}) != n:
            raise ValueError("Repeat at the seam")
    with (output / (name+"-order.csv")).open("w", encoding="ascii", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["position", "id", "donor_or_form", "iou_with_previous"])
        for i,j in enumerate(seq):
            writer.writerow([i,j,kinds[j],f"{scores[j,seq[i-1]]:.6f}"])
    print(name, "maximum and mean adjacent overlap, including the wrap")
    print("ID order", *statistics(ids))
    print("comparison order", *statistics(seq))


def read_pairs(p):
    f = {}
    for row in rows(p):
        a,b = int(row["first"]),int(row["second"])
        f[a,b] = f[b,a] = float(row["intersection_over_union"])
    return f


def main():
    if len(sys.argv) != 4 or sys.argv[3] not in ("leaf","branch"):
        raise ValueError("order.py MASTERS PREVIEWS leaf|branch")
    base, output = map(Path, sys.argv[1:3])
    if sys.argv[3] == "leaf":
        scores = read_pairs(output / "leaf-outlines-pairs.csv")
        kinds = {}
        for i in range(12):
            for r in rows(base / f"leaf-{i:03}" / "leaves.csv"):
                kinds[int(r["leaf"])] = int(r["donor"])
        for name, first in (("green", 0), ("dry", 48)):
            order(output, name, list(range(first, first+48)), kinds, scores)
    else:
        scores = read_pairs(output / "branch-outlines-pairs.csv")
        kinds = {}
        for i in range(72):
            r, = rows(base / f"branch-{i:03}" / "mesh-check.csv")
            kinds[i] = int(r["form"])
        order(output, "branch", list(range(72)), kinds, scores)


if __name__ == "__main__":
    main()
