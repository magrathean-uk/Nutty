"""Smoke tests for the offscreen clock, independent of a Metal device."""
import contextlib
import io
import runpy
from pathlib import Path

verifier = runpy.run_path(str(Path(__file__).resolve().parents[1] / "Tools" / "verify-forest.py"))
check = verifier["check"]
header = verifier["HEADER"]


def sample(hz, slot, run, route, tick):
    # Leave a constant 0.5 ms between the five recorded times.
    times = ",".join(str(slot/hz + dt * .0005) for dt in range(1, 6))
    return f"{hz},42,{slot},{run},{route},{tick},{times},0"


def inspect(rows, rate):
    source = io.StringIO("\n".join([header] + rows))
    with contextlib.redirect_stdout(io.StringIO()):
        return check(source, rate, 42)


def rejected(rows, rate):
    try:
        inspect(rows, rate)
    except ValueError:
        return
    raise RuntimeError("Damaged trace was accepted")


for hz in (60, 120):
    rows = []
    for run, (route, ticks) in enumerate((("clean", 1500), ("graze", 1518), ("impact", 328),
                                          ("clean", 1500), ("clean", 1500)), 1):
        for tick in range(120 // hz, ticks + 1, 120 // hz):
            rows.append(sample(hz, len(rows), run, route, tick))
    rows = rows[:42*hz]
    n = len(rows)
    assert inspect(rows, hz) == (n, 0, 0)
    assert inspect(rows[:39]+rows[42:], hz) == (n-3, 0, 0)
    rejected(rows[:-1], hz)
    rejected([rows[0]]+rows, hz)
    rejected(rows, 180-hz)
    for index, value in ((3, "14"), (4, "impact"), (5, "98"), (6, "-1.0"), (8, "nan"),
                         (9, "0.0"), (10, "inf"), (11, "2")):
        row = rows[0].split(",")
        row[index] = value
        rejected([",".join(row)]+rows[1:], hz)
    late = rows[0].split(",")
    late[9], late[10] = str(1.3/hz), str(1.5/hz)
    assert inspect([",".join(late)]+rows[2:], hz) == (n-1, 1, 1)
    assert verifier["worst"](60*hz, (0, 1, 60*hz, 60*hz+2)) == 2
    print(f"Passed {hz} Hz sequence, route boundaries, missing and late draws, invalid trace rejection")
