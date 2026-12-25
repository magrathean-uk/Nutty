#!/usr/bin/env python3
"""recorder-check.py OUT [--cost]: whether the page has found what Tests/RecorderChecks.swift made up, or what the recorder costs."""
import importlib.util, json, os, sys
here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("report", os.path.join(here, "phone-report.py"))
report = importlib.util.module_from_spec(spec); spec.loader.exec_module(report)
out = sys.argv[1]

if "--cost" in sys.argv:
    # Pictures of the start screen only, without its first second, when much is new. The quickest quarter counts: the rest is what else the Mac did.
    for name, words in (("marks,pictures", "numbers alone"), ("pictures", "with the marks of the chip"), ("none", "with marks and pictures")):
        root = os.path.join(out, name); chip, main, own, count = [], [], [], 0
        for start in sorted(os.listdir(root)):
            _, frames, _, _ = report.read(os.path.join(root, start))
            good = [f for f in frames if f.began > frames[0].began + 1.5 and f.chip and f.wide == 1320]
            chip += [f.chip for f in good]; main += [f.main["build"] + f.main["pose"] for f in good]; count += len(good)
            own += [f.passes["recorder"] for f in good if f.pictured]
        print(f"{words:28} {count:5} pictures, chip p25 {report.share(chip, .25):.3f} p50 {report.middle(chip):.3f} ms, main thread p25 {report.share(main, .25):.3f} p50 {report.middle(main):.3f} ms"
              + (f", its own pass {report.middle(own):.3f}" if own else ""))
    sys.exit()

truth = json.load(open(os.path.join(out, "truth-story.json")))
root = os.path.join(out, "Recorder")
about, frames, events, cut = report.read(os.path.join(root, "start-00001"))
bad = []
def want(name, good, words=""):
    print("ok  " if good else "BAD ", name, words)
    if not good: bad.append(name)
def near(what, t, room, **more): return [e for e in events if e["what"] == what and abs(e.get("at", e["t"]) - t) < room and all(e.get(k) == v for k, v in more.items())]
def film(why, t):
    return next((e for e in events if e["what"] == "film" and why in e["why"] and e.get("file") and e["from"] <= t <= e["to"] + .1 and os.path.getsize(os.path.join(root, "start-00001", e["file"])) > 1000), None)
want("pictures were counted", len(frames) > 300, f"{len(frames)}, shown {sum(f.shown > 0 for f in frames)}")
want("the steps of the chip are timed", sum(f.passes["scene pixel"] > 0 and f.passes["scene vertex"] > 0 for f in frames) > len(frames) * .8)
climb = [f for f in frames if f.phase == 1 and f.chip]
sums = [sum(f.passes.values()) / f.chip for f in climb]
print("     steps together against the whole command, median", round(report.middle(sums), 2))
want("page opened", near("page", truth["options"], .1))
want("change of view, with old and new", near("option", truth["behind"], .1, option="from behind", old="false", new="true"))
want("film of it from a second before to two after", (f := film("option", truth["behind"])) and f["from"] <= truth["behind"] - .9 and f["to"] >= truth["behind"] + 1.8, str(f and (round(f["from"] - truth["behind"], 2), round(f["to"] - truth["behind"], 2), f["pictures"])))
want("change of pace", near("option", truth["pace"], .1, option="pace", old="standard", new="hard"))
gaps = near("gap", truth["hitch"] + .15, .25)
want("the hitch", gaps, str([round(e["ms"]) for e in gaps]))
worst = max((f for f in frames if abs(f.began - truth["hitch"]) < .4), key=lambda f: f.main["other"], default=None)
want("the hitch lay on the main thread, outside the picture", worst and worst.main["other"] > 140, str(worst and round(worst.main["other"])))
want("film of the hitch", film("gap", truth["hitch"]))
flash = near("flash", truth["flash"], .2)
want("the flash", len(flash) == 1, str([(e["pictures"], round(e["share"], 2)) for e in flash]))
want("no other flash", len([e for e in events if e["what"] == "flash"]) == len(flash), str([round(e["at"] - truth["loaded"], 2) for e in events if e["what"] == "flash"]))
want("film of the flash", film("flash", truth["flash"]))
want("the mark by hand, with a film", near("mark", truth["mark"], .1) and film("mark", truth["mark"] - 2.5))
last = [e for e in events if e["what"] == "film" and "ended without a word" in e["why"] and e.get("file")]
want("the film before the end", last and truth["killed"] - last[0]["to"] < .4, str(last and round(truth["killed"] - last[0]["to"], 3)))
want("numbers up to the last moment", truth["killed"] - frames[-1].began < .2, f"{truth['killed'] - frames[-1].began:.3f} s before the end")
text = open(os.path.join(out, "report", "report.txt")).read()
want("the page names them", all(word in text for word in ("from behind: false to true", "pace: standard to hard", "Flashes and holes", "Tools/phone-draw.sh")))
_, again, events2, _ = report.read(os.path.join(root, "start-00002"))
want("an ordinary end leaves no such film", not any(e["what"] == "film" and "ended without a word" in e["why"] for e in events2) and any(e["what"] == "off the screen" for e in events2))
sys.exit("Failed: " + ", ".join(bad) if bad else print("Passed the black box: hitch, flash, options, mark and a sudden end"))
