"""Limits concern distinct slots and every observed close pass."""
from pathlib import Path
import runpy

audit = runpy.run_path(str(Path(__file__).resolve().parents[1]/"Tools"/"verify-audit.py"))
score = audit["target_report"]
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


def timing(draw, target, gpu, shown):
    t = 0 if target is None else target
    return dict(draw_start_s=str(draw),link_target_s=str(t-0.005) if t else "",
                link_presentation_s=str(t) if t else "",gpu_start_s=str(gpu-0.003),
                gpu_end_s=str(gpu),gpu_ms="3",presented_s=str(shown))


prior = timing(1,1.032,1.009,1.033)
def counts(current, index=1, prev=prior):
    values = audit["clocks"]([prev,None,current] if index==2 else [prev,current],
                             [(1,index,25,False,1,0)],[0],60)
    return values[:5]

assert counts(timing(1.016,1.049,1.021,1.058))==[0,0,0,0,1]
assert counts(timing(1.025,1.057,1.040,1.058))==[0,1,1,0,0]
assert counts(timing(1.016,1.049,1.052,1.058))==[0,0,0,1,0]
assert counts(timing(1.025,1.057,1.040,1.058),2)==[1,0,0,0,0]
assert counts(timing(1.025,None,1.040,1.058),prev=timing(1,None,1.009,1.033))==[0,1,"","",""]
audit["verify_clocks"](prior)
for fault in [dict(link_target_s=""),dict(gpu_ms="2.75"),dict(gpu_start_s="nan"),dict(gpu_end_s="")]:
    try:
        audit["verify_clocks"]({**prior,**fault})
    except ValueError:
        continue
    raise AssertionError("Accepted inconsistent clocks")
print("Late draw, target, GPU, dropped and regular long frames distinguished")

# A link may adjust the displayed pose only between the last two complete
# steps. Older complete captures have no pose comparison fields.
pose = audit["verify_pose"]
row = {"tick":"8.25","simulation_step":"9","unadjusted_tick":"8.125","link_presentation_s":"123.45"}
pose({},1500)
pose(row,1500)
pose(dict(row,tick="1500",simulation_step="1500",unadjusted_tick="1500"),1500)
for broken in [dict(unadjusted_tick=""),dict(simulation_step=""),dict(simulation_step="10"),
               dict(tick="7.9999"),dict(tick="8.36"),dict(link_presentation_s=""),
               dict(tick="nan"),dict(unadjusted_tick="nan"),
               dict(tick="1499.5",simulation_step="1500",unadjusted_tick="1499.5")]:
    try:
        pose({**row,**broken},1500)
    except ValueError:
        continue
    raise AssertionError("Accepted an invalid interpolation")
print("Pose bounds, unmodified fallback and terminal steps passed")
