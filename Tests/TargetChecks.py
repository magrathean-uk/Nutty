"""Limits concern distinct slots and every observed close pass."""
from pathlib import Path
import runpy

score = runpy.run_path(str(Path(__file__).resolve().parents[1]/"Tools"/"verify-audit.py"))["target_report"]
passes = ["run_001_pass_01","run_002_pass_02"]
for hz, cpu, gpu, misses, minute in [(60,5,11,72,3),(120,3,6,144,7)]:
    # One large observation out of 20 must leave p95 on the limit.
    metrics = {name:{"draw_cpu_ms":[cpu]*19+[cpu+1],"gpu_ms":[gpu]*19+[gpu+1],
                     "footprint_MiB":[340]*20} for name in ["all","near","last_5_min",*passes]}
    slots = bytearray([1])*(1200*hz)
    for i in range(misses):
        slots[i*1000] = 0

    def report(**changes):
        args = dict(metrics=metrics,nearest=passes,slots=slots,hz=hz,worst=minute,adjacent=0,mode="mixed")
        return score(**{**args,**changes})

    assert report().startswith("WITHIN NUMERIC")
    assert report(slots=slots[:10*hz]).startswith("DIAGNOSTIC")
    assert report(mode="clean").startswith("DIAGNOSTIC")
    assert report(worst=minute+1).startswith("OUTSIDE")
    assert report(adjacent=1).startswith("OUTSIDE")
    assert report(nearest=[]).startswith("INCOMPLETE")
    slots[200] = 0
    assert report().startswith("OUTSIDE")
    slots[200] = 1
    metrics[passes[0]]["draw_cpu_ms"][0] = cpu+0.01
    result = report()
    assert result.startswith("OUTSIDE") and "passes_over_draw_cpu_ms_p95 1 <= 0 over" in result
    metrics[passes[0]]["draw_cpu_ms"][0] = cpu
    metrics[passes[1]]["gpu_ms"].pop()
    assert "passes_missing_gpu_ms 1 <= 0 over" in report()
    metrics[passes[1]]["gpu_ms"].append(gpu)
    metrics["last_5_min"]["gpu_ms"][:2] = [gpu+0.001]*2
    assert report().startswith("OUTSIDE")
print("60 and 120 Hz limits, per-pass p95, missing samples and partial captures passed")
