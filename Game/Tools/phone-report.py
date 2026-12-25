#!/usr/bin/env python3
"""phone-report.py FOLDER OUT [START]: a page of what the black box of Recorder.swift has noted, for us to read.

FOLDER holds the starts of the game as they came from the phone (start-00001 and so on). Without START the latest one with
a climb of a few seconds is taken, or else the latest with a hundred pictures. OUT gets report.html with its pictures and report.txt with the same in short.
Nothing but Python itself is needed, and ffmpeg for the stills out of the films."""
import html, json, math, os, shutil, struct, subprocess, sys
from collections import defaultdict

SPANS, STEP = 192, 2e-6
PHASES = ["ready", "climbing", "paused", "impact", "summit"]
PAGES = ["", "all", "coats", "records"]
MAIN = [("rules", 56), ("drawable", 60), ("pose", 64), ("semaphore", 68), ("build", 72), ("rest", 76), ("other", 80)]
WAITS = ("drawable", "semaphore")
FLOATS = dict(compute=88, compute_began=92, height=96, angle=100, climbed=104, metres=108, speed=112, steer=116, chase=120, menu=124,
              time=128, crossing=132, hour=136, turning=84)
BYTES = dict(kind=146, tempo=147, phase=148, page=149, rain=150, wet=151, year=152, hearts=153, samples=154, rays=155, plenty=156,
             relief=157, rate=158, heat=159, light=184, flash=185, pictured=186, span_count=187, blaze=188, room=189, modern=190, burning=191)
SHORTS = dict(tree=144, wide=160, high=162, scene_wide=164, scene_high=166, draws=176, shadow_draws=178, places=180, groups=182)
COUNTS = dict(number=48, seed=140, triangles=168, shadow_triangles=172)


class Frame:
    __slots__ = ("began", "drawn", "handed", "shown", "chip0", "chip1", "main", "passes", "gap", "idle", *FLOATS, *BYTES, *SHORTS, *COUNTS)

    def __init__(self, raw, names):
        self.began, self.drawn, self.handed, self.shown, self.chip0, self.chip1 = struct.unpack_from("<6d", raw, 0)
        for table, form in ((FLOATS, "<f"), (BYTES, "<B"), (SHORTS, "<H"), (COUNTS, "<I")):
            for name, at in table.items():
                setattr(self, name, struct.unpack_from(form, raw, at)[0])
        self.main = {name: struct.unpack_from("<f", raw, at)[0] for name, at in MAIN}
        self.gap = None
        # Marks of the same step, as the glow of the lens has many, are put together.
        self.passes = defaultdict(float)
        spans = []
        for i in range(min(32, self.span_count)):
            id, a, b = struct.unpack_from("<3H", raw, SPANS + i * 6)
            self.passes[names[id] if id < len(names) else "other"] += (b - a) * STEP * 1000
            spans.append((a, b))
        # Corners of one step and pixels of another run at the same time, so the steps together can be more than the whole.
        # What no step covers is time in which the chip waited or worked for somebody else.
        busy, end = 0, 0
        for a, b in sorted(spans):
            busy += max(0, b - max(a, end)); end = max(end, b)
        self.idle = max(0, self.chip - busy * STEP * 1000) if spans and self.chip else 0

    @property
    def chip(self):
        """Milliseconds of the graphics chip for the picture, without what went ahead of it."""
        return (self.chip1 - self.chip0) * 1000 if self.chip1 > self.chip0 > 0 else None

    @property
    def work(self):
        return sum(v for k, v in self.main.items() if k not in WAITS)

    @property
    def groups_of_passes(self):
        p = self.passes
        lens = sum(v for k, v in p.items() if k not in ("shadow vertex", "shadow pixel", "scene vertex", "scene pixel", "recorder", "fire"))
        return dict(ahead=self.compute, shadow=p["shadow vertex"] + p["shadow pixel"], corners=p["scene vertex"], pixels=p["scene pixel"],
                    fire=p["fire"], lens=lens, recorder=p["recorder"])


def share(list_, q):
    if not list_: return 0.0
    s = sorted(list_)
    return s[max(0, min(len(s) - 1, math.ceil(q * len(s)) - 1))]


def middle(list_): return share(list_, 0.5)
def mean(list_): return sum(list_) / len(list_) if list_ else 0.0


def read(folder):
    about = json.load(open(os.path.join(folder, "about.json")))
    size, frames, events = about["frame_bytes"], [], []
    for name in sorted(n for n in os.listdir(folder) if n.startswith("frames-") and n.endswith(".bin")):
        raw = open(os.path.join(folder, name), "rb").read()
        for at in range(0, len(raw) - size + 1, size):
            if raw[at:at + 8] == b"\0" * 8: break
            frames.append(Frame(raw[at:at + size], about["steps"]))
    cut = 0
    for line in open(os.path.join(folder, "events.jsonl"), encoding="utf-8", errors="replace"):
        if not line.strip(): continue
        try: events.append(json.loads(line))
        # The game may have died in the middle of a line.
        except ValueError: cut += 1
    events.sort(key=lambda e: e["t"])
    away = [e["t"] for e in events if e["what"] in ("off the screen", "back on the screen")]
    last = None
    for f in frames:
        if f.shown > 0:
            if last and not any(last.shown <= t <= f.shown for t in away): f.gap = (f.shown - last.shown) * 1000
            last = f
    return about, frames, events, cut


def command(f, about, out="out/slow"):
    """The very words that draw this place on the Mac."""
    tempo = about["paces"][f.tempo] if f.tempo < len(about["paces"]) else "standard"
    blaze = f" BLAZE={f.burning / 16:.1f}" if f.burning or f.blaze else ""
    view = "menu" if f.menu >= 0.5 else f"{f.tree},{f.height:.2f},{f.angle:.3f},{f.climbed:.2f},{f.chase:.0f}"
    return f'{blaze.strip() + " " if blaze else ""}Tools/phone-draw.sh {out} "{view}" {f.seed} {tempo} {f.scene_wide or f.wide} {f.scene_high or f.high} {max(1, f.samples)}'


def where(f, about):
    kind = about["kinds"][f.kind] if f.kind < len(about["kinds"]) else "?"
    if f.menu >= 0.5: place = "start screen"
    else: place = f"tree {f.tree} ({kind}), {f.height:.1f} m up it, {f.metres:.0f} m in all, {f.speed:.1f} m/s, {'from behind' if f.chase > 0.5 else 'through its eyes'}"
    if f.crossing >= 0: place += f", {f.crossing * 100:.0f}% through a leap"
    if f.page: place += f", Options open ({PAGES[f.page]})"
    return place + f", {PHASES[f.phase] if f.phase < 5 else '?'}, {f.hour:.0f} h, rain {f.rain / 255:.1f}, year {f.year / 63:.1f}"


def numbers(frames):
    """What a stretch of pictures was like, in medians, and the slowest of twenty for the whole."""
    shown = [f.gap for f in frames if f.gap]
    chip = [f.chip for f in frames if f.chip]
    parts = defaultdict(list)
    for f in frames:
        if f.chip:
            for k, v in f.groups_of_passes.items(): parts[k].append(v)
    span = (frames[-1].shown - frames[0].shown) if frames and frames[-1].shown > 0 and frames[0].shown > 0 else sum(shown) / 1000
    return dict(count=len(frames), fps=len(shown) / span if span > 0 else 0, gap=middle(shown), gap95=share(shown, .95), gap_most=max(shown, default=0),
                chip=middle(chip), chip95=share(chip, .95), ahead=middle([f.compute for f in frames]), work=middle([f.work for f in frames]),
                work95=share([f.work for f in frames], .95), left_out=sum(1 for f in frames if f.handed == 0),
                waits={k: middle([f.main[k] for f in frames]) for k in WAITS}, main={k: middle([f.main[k] for f in frames]) for k, _ in MAIN},
                parts={k: middle(v) for k, v in parts.items()}, parts95={k: share(v, .95) for k, v in parts.items()},
                late=sum(1 for f in frames if f.gap and f.rate and f.gap * f.rate > 1400), never=sum(1 for f in frames if f.shown < 0),
                triangles=middle([f.triangles + f.shadow_triangles for f in frames]), draws=middle([f.draws + f.shadow_draws for f in frames]),
                places=middle([f.places for f in frames]), groups=middle([f.groups for f in frames]))


NAMES = dict(ahead="kernels ahead of the picture (crown shade, rays)", shadow="map of the sun's shadow", corners="corners of the scene (geometry)",
             pixels="pixels of the scene (shading and overdraw)", fire="the fire", lens="the lens", recorder="the recorder itself")


WORKS = dict(rules="controls and rules", pose="laying out the picture", build="putting the picture together", rest="after it was handed over", other="outside the drawing: panels, a tree taken in")


def verdict(frames):
    play = [f for f in frames if f.phase == 1 and f.handed > 0]
    what = "In the climb"
    if len(play) < 60: play, what = [f for f in frames if f.handed > 0], "On the screens (hardly any climb was played)"
    if len(play) < 10: return ["Too few pictures to say anything."]
    n = numbers(play)
    chip, work = n["ahead"] + n["chip"], n["work"]
    asked = middle([f.rate for f in play]) or 60
    say = [f"{what} the display showed {n['fps']:.0f} pictures a second, a new one every {n['gap']:.1f} ms, and one in twenty stood longer than {n['gap95']:.1f} ms. It was asked for {asked:.0f}."]
    parts = {k: v for k, v in n["parts"].items() if k != "ahead"}
    parts["ahead"] = n["ahead"]
    timed = sum(v for k, v in parts.items() if k != "ahead") > 0.05
    order = sorted(parts.items(), key=lambda p: -p[1])
    if chip < 0.85 * 1000 / asked and work < 0.85 * 1000 / asked:
        say.append(f"Neither chip nor main thread is the limit: the graphics chip needs {chip:.1f} ms and the main thread {work:.1f} ms of the {1000 / asked:.1f} ms there are.")
    elif chip >= work:
        first = f" Most of it goes to the {NAMES[order[0][0]]}: {order[0][1]:.1f} ms. Then the {NAMES[order[1][0]]}: {order[1][1]:.1f} ms." if timed else " Its steps were not timed."
        say.append(f"The graphics chip is the limit: {chip:.1f} ms for a picture ({n['chip95'] + n['ahead']:.1f} at p95).{first}")
    else:
        busiest = max(((k, v) for k, v in n["main"].items() if k not in WAITS), key=lambda p: p[1])
        say.append(f"The main thread is the limit: {work:.1f} ms of work for a picture, most of it {WORKS[busiest[0]]} ({busiest[1]:.1f} ms). The graphics chip needs {chip:.1f} ms.")
    say.append(f"The main thread works {work:.1f} ms and waits {n['waits']['drawable']:.1f} ms for a picture of the screen and {n['waits']['semaphore']:.1f} ms for the chip to finish older ones."
               + (" What looks like a slow main thread is waiting." if sum(n["waits"].values()) > work else ""))
    worst = n["ahead"] + n["chip95"]
    for hertz in (60, 120):
        room = 1000 / hertz * 0.9
        say.append(f"For a steady {hertz} the chip may take {room:.1f} ms at p95 and takes {worst:.1f}: " + (f"{worst - room:.1f} ms too much ({worst / room:.2f} times)." if worst > room else f"{room - worst:.1f} ms to spare."))
    idle = middle([f.idle for f in play])
    if idle > 0.1 * max(.1, n["chip"]): say.append(f"For {idle:.1f} ms of each picture none of its steps ran: the chip waited, or worked for somebody else.")
    if n["parts"].get("recorder", 0) > 0: say.append(f"The recorder's own pictures take {n['parts']['recorder']:.2f} ms of that.")
    return say


def slowest(frames, many=10, long=1.0):
    """Stretches of a second, the slowest first, none touching another."""
    good = [f for f in frames if f.handed > 0 and f.began]
    if not good: return []
    groups = defaultdict(list)
    for f in good: groups[int((f.began - good[0].began) / long)].append(f)
    def cost(list_):
        # What the player sees counts first, and then what it took.
        gaps = [f.gap for f in list_ if f.gap]
        late = mean([max(0, g - 1000 / max(30, f.rate)) for f in list_ for g in [f.gap] if g]) if gaps else 0
        return late * 10 + middle([(f.chip or 0) + f.compute for f in list_])
    return sorted((g for g in groups.values() if len(g) > 2), key=cost, reverse=True)[:many]


# ---- drawing

def chart(frames, events, seconds, t0, wide=1180, high=300):
    good = [f for f in frames if f.gap]
    if not good: return "<p>No picture was shown twice in a row.</p>"
    end = max(f.shown for f in good)
    span, top = max(1, end - t0), max(40, min(120, share([f.gap for f in good], .995) * 1.2))
    def x(t): return 46 + (wide - 60) * (t - t0) / span
    def y(ms): return high - 24 - (high - 60) * min(ms, top) / top
    out = [f'<svg viewBox="0 0 {wide} {high}" xmlns="http://www.w3.org/2000/svg" style="width:100%;font:10px sans-serif">']
    for ms in (8.33, 16.67, 33.3, 50, 100):
        if ms < top: out.append(f'<line x1="46" x2="{wide - 14}" y1="{y(ms):.1f}" y2="{y(ms):.1f}" stroke="#ccc"/><text x="4" y="{y(ms) + 3:.1f}">{ms:.0f} ms</text>')
    heat = {"nominal": "#fff", "fair": "#fff3cd", "serious": "#ffd8b5", "critical": "#ffb3b3"}
    for a, b in zip(seconds, seconds[1:]): 
        if a["heat"] != "nominal": out.append(f'<rect x="{x(a["t"]):.1f}" width="{max(.5, x(b["t"]) - x(a["t"])):.1f}" y="{high - 22}" height="8" fill="{heat.get(a["heat"], "#ddd")}"/>')
    # At most one dot for each step to the right: the worst there.
    for value, colour in ((lambda f: f.gap, "#333"), (lambda f: (f.chip or 0) + f.compute, "#d9480f"), (lambda f: f.work, "#1c7ed6")):
        most = {}
        for f in good: most[int(x(f.shown))] = max(most.get(int(x(f.shown)), 0), value(f))
        out.append(f'<polyline fill="none" stroke="{colour}" stroke-width="{1 if colour != "#333" else .7}" points="' + " ".join(f"{a},{y(b):.1f}" for a, b in sorted(most.items())) + '"/>')
    colours = dict(option="#ae3ec9", gap="#e03131", flash="#f08c00", mark="#2b8a3e", leap="#74b816", page="#be4bdb")
    row = 0
    for e in events:
        if e["what"] in colours and t0 <= e["t"] <= end:
            words = e.get("option") or e["what"]
            row = (row + 1) % 3
            out.append(f'<line x1="{x(e["t"]):.1f}" x2="{x(e["t"]):.1f}" y1="{12 + row * 10}" y2="{high - 24}" stroke="{colours[e["what"]]}" stroke-dasharray="3 3"/><text x="{x(e["t"]) + 2:.1f}" y="{12 + row * 10}" fill="{colours[e["what"]]}">{html.escape(words)}</text>')
    for k in range(0, 11): out.append(f'<text x="{x(t0 + span * k / 10):.0f}" y="{high - 3}">{span * k / 10:.0f} s</text>')
    return "".join(out) + '</svg><p class=k><b>black</b> how long each picture stood, <b style="color:#d9480f">orange</b> graphics chip, <b style="color:#1c7ed6">blue</b> work of the main thread; the band below turns yellow and red with the heat</p>'


def line_chart(seconds, key, title, t0, wide=380, high=120):
    pairs = [(s["t"] - t0, float(s[key])) for s in seconds if key in s]
    if len(pairs) < 2: return ""
    lo, hi, end = min(v for _, v in pairs), max(v for _, v in pairs), pairs[-1][0] or 1
    room = (hi - lo) or 1
    return (f'<svg viewBox="0 0 {wide} {high}" style="width:32%;font:11px sans-serif"><text x="4" y="12">{title}: {lo:.4g} to {hi:.4g}</text><polyline fill="none" stroke="#1c7ed6" points="'
            + " ".join(f"{4 + (wide - 8) * t / end:.1f},{high - 6 - (high - 28) * (v - lo) / room:.1f}" for t, v in pairs) + '"/></svg>')


def bar(parts):
    colours = dict(ahead="#845ef7", shadow="#868e96", corners="#f59f00", pixels="#d9480f", fire="#e03131", lens="#1c7ed6", recorder="#2b8a3e")
    return '<div class=bar>' + "".join(f'<i style="width:{v * 22:.0f}px;background:{colours[k]}" title="{NAMES[k]} {v:.2f} ms"></i>' for k, v in parts.items() if v > 0) + "</div>"


def sheet(film, to, at, count=12):
    """Neighbouring pictures round a moment of a film, side by side, or nothing without ffmpeg."""
    tool = shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg"
    if not os.path.exists(tool): return False
    done = subprocess.run([tool, "-v", "error", "-y", "-i", film, "-vf", f"select='gte(t,{max(0, at - 0.001):.4f})',scale=165:-2,tile={count}x1:padding=2", "-fps_mode", "passthrough",
                           "-frames:v", "1", to], capture_output=True)
    return done.returncode == 0 and os.path.exists(to)


def main():
    root, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    starts = sorted(n for n in os.listdir(root) if n.startswith("start-"))
    if not starts: sys.exit("No start of the game in " + root)
    wanted = sys.argv[3] if len(sys.argv) > 3 else None
    chosen, held, second = None, None, None
    for name in [wanted] if wanted else reversed(starts):
        try: held = read(os.path.join(root, name))
        except (OSError, ValueError, KeyError) as problem: print("Skipped", name, repr(problem)); continue
        chosen = name
        if wanted or sum(f.phase == 1 for f in held[1]) >= 200: second = None; break
        if second is None and len(held[1]) >= 100: second = (name, held)
    if second: chosen, held = second
    if not chosen: sys.exit("No start could be read")
    about, frames, events, cut = held
    folder, text, page = os.path.join(root, chosen), [], []
    if not frames: sys.exit(chosen + " has no pictures")
    t0 = frames[0].began
    seconds = [e for e in events if e["what"] == "second"]
    films = [e for e in events if e["what"] == "film" and e.get("file")]
    def film_of(t, why):
        # The film that was asked for just then, and after that any that shows the moment.
        inside = [f for f in films if f["from"] <= t <= f["to"] + .05]
        return next((f for f in inside if why in f["why"]), inside[0] if inside else None)
    def say(line="", head=None):
        text.append(("\n== " + line if head else line))
        page.append(f"<h2>{html.escape(line)}</h2>" if head else f"<p>{html.escape(line)}</p>" if line else "")
    def show(film, t, before=0.05):
        if not film: page.append("<p class=k>No film.</p>"); return
        name = film["file"]
        shutil.copyfile(os.path.join(folder, name), os.path.join(out, name))
        still = f"{name[:-4]}-{int(t * 1000) % 1000000}.jpg"
        at = max(0, t - film["from"] - before)
        page.append(f'<video src="{name}" controls muted loop height=360></video>')
        if sheet(os.path.join(out, name), os.path.join(out, still), at):
            page.append(f'<img src="{still}" style="width:100%"><p class=k>Neighbouring pictures from {before:.2f} s before the moment on.</p>')
            text.append(f"   film {name} at {t - film['from']:.2f} s, stills {still}")
        else: text.append(f"   film {name} at {t - film['from']:.2f} s")

    say("Verdict", True)
    for line in verdict(frames): say(line)
    ended = [e for e in events if e["what"] == "film" and "ended without a word" in e.get("why", [])]
    if ended: say("The game ended without a word (a crash, or the system stopped it). The film below has the last seconds.")
    say("What it ran on", True)
    sizes = sorted({(f.wide, f.high, f.scene_wide, f.scene_high, f.samples) for f in frames if f.wide})
    say(f"{chosen}, {about['began']}: {about['machine']}, {about['chip']}, {about['system']}, version {about['version']} ({about['build']}), display {about['display_hz']} Hz. "
        f"{len(frames)} pictures in {frames[-1].began - t0:.0f} s. All starts here: {', '.join(starts)}." + (f" {cut} line was cut off by a crash." if cut else ""))
    say("Screen, scene and samples: " + "; ".join(f"{a} x {b}, scene {c or '?'} x {d or '?'}, {s} samples" for a, b, c, d, s in sizes))
    say("Over time", True)
    page.append(chart(frames, events, seconds, t0))
    for key, title in (("memory_mb", "Memory, MB"), ("metal_mb", "Metal, MB"), ("battery", "Battery"), ("shown", "Pictures in a second"), ("brightness", "Brightness"), ("room", "Room above white")):
        page.append(line_chart(seconds, key, title, t0))
    heats = []
    for s in seconds:
        if not heats or heats[-1][1] != s["heat"]: heats.append((s["t"] - t0, s["heat"]))
    say("Heat: " + ", ".join(f"{h} from {t:.0f} s" for t, h in heats) + ". Memory up to %.0f MB, of that Metal %.0f." % (max((s["memory_mb"] for s in seconds), default=0), max((s["metal_mb"] for s in seconds), default=0)))
    levels = [s for s in seconds if s.get("battery", -1) >= 0]
    if len(levels) > 1: say(f"Battery from {levels[0]['battery'] * 100:.0f}% to {levels[-1]['battery'] * 100:.0f}% in {(levels[-1]['t'] - levels[0]['t']) / 60:.1f} minutes" + (", plugged in." if levels[-1].get("charging") else "."))

    say("By screen", True)
    page.append("<table><tr><th>where<th>pictures<th>a second<th>stood p50/p95/most<th>chip p50/p95<th>ahead<th>shadow<th>corners<th>pixels<th>fire<th>lens<th>recorder<th>main works p50/p95<th>waits screen/chip<th>late<th>never shown<th>left out<th>triangles<th>calls</tr>")
    def row(name, list_):
        n = numbers(list_); p = defaultdict(float, n["parts"])
        text.append(f"{name:22} {n['count']:6} pictures, {n['fps']:5.1f}/s, stood {n['gap']:.1f}/{n['gap95']:.1f}/{n['gap_most']:.0f} ms, chip {n['chip']:.2f}/{n['chip95']:.2f}, ahead {n['ahead']:.2f}, shadow {p['shadow']:.2f}, corners {p['corners']:.2f}, "
                    f"pixels {p['pixels']:.2f}, fire {p['fire']:.2f}, lens {p['lens']:.2f}, recorder {p['recorder']:.2f}, main {n['work']:.2f}/{n['work95']:.2f}, waits {n['waits']['drawable']:.1f}+{n['waits']['semaphore']:.1f}, late {n['late']}, never shown {n['never']}, left out {n['left_out']}, {n['triangles'] / 1000:.0f}k triangles, {n['draws']:.0f} calls")
        page.append(f"<tr><td>{name}<td>{n['count']}<td>{n['fps']:.1f}<td>{n['gap']:.1f} / {n['gap95']:.1f} / {n['gap_most']:.0f}<td>{n['chip']:.2f} / {n['chip95']:.2f}<td>{n['ahead']:.2f}<td>{p['shadow']:.2f}<td>{p['corners']:.2f}<td>{p['pixels']:.2f}<td>{p['fire']:.2f}<td>{p['lens']:.2f}<td>{p['recorder']:.2f}<td>{n['work']:.2f} / {n['work95']:.2f}<td>{n['waits']['drawable']:.1f} / {n['waits']['semaphore']:.1f}<td>{n['late']}<td>{n['never']}<td>{n['left_out']}<td>{n['triangles'] / 1000:.0f}k<td>{n['draws']:.0f}</tr>")
    for name, test in (("start screen", lambda f: f.phase == 0 and not f.page), ("Options", lambda f: f.page > 0), ("climb, its eyes", lambda f: f.phase == 1 and f.chase < .5 and f.crossing < 0),
                       ("climb, behind", lambda f: f.phase == 1 and f.chase >= .5 and f.crossing < 0), ("leaps", lambda f: f.phase == 1 and f.crossing >= 0),
                       ("fireball", lambda f: f.blaze > 0), ("paused, result", lambda f: f.phase > 1)):
        some = [f for f in frames if test(f)]
        if len(some) > 5: row(name, some)
    page.append("</table>")
    lens = defaultdict(list)
    for f in frames:
        if f.phase == 1:
            for k, v in f.passes.items(): lens[k].append(v)
    if lens: say("Every step in the climb, ms p50/p95: " + ", ".join(f"{k} {middle(v):.2f}/{share(v, .95):.2f}" for k, v in sorted(lens.items(), key=lambda p: -middle(p[1]))))

    say("The ten slowest seconds", True)
    for i, some in enumerate(slowest(frames)):
        n, f = numbers(some), max(some, key=lambda f: (f.gap or 0) + (f.chip or 0))
        near = [e.get("option") or e["what"] for e in events if some[0].began - .3 <= e["t"] <= some[-1].began and e["what"] not in ("second", "film", "touch")]
        say(f"{i + 1}. At {some[0].began - t0:.1f} s: {n['fps']:.0f} a second, longest {n['gap_most']:.0f} ms, chip {n['chip']:.1f}, main works {n['work']:.1f} (most in one picture {max(q.work for q in some):.0f}). {where(f, about)}." + (f" Just then: {', '.join(near)}." if near else ""))
        parts = dict(n["parts"], ahead=n["ahead"])
        page.append(bar(parts))
        text.append("   " + ", ".join(f"{k} {v:.2f}" for k, v in parts.items()))
        line = command(f, about, f"out/slow-{i + 1}")
        text.append("   " + line); page.append(f"<code>{html.escape(line)}</code>")

    changes = [e for e in events if e["what"] == "option"]
    say("Changes in Options", True)
    if not changes: say("None.")
    for e in changes:
        t = e["t"]
        before = [f for f in frames if t - 1 <= f.began < t]
        after = [f for f in frames if t <= f.began < t + 2]
        if not before or not after: continue
        a, b = numbers(before), numbers(after)
        say(f"{e['option']}: {e['old']} to {e['new']} at {t - t0:.1f} s. Longest picture {a['gap_most']:.0f} ms before, {b['gap_most']:.0f} after. Chip {a['chip']:.1f} and {b['chip']:.1f} ms. Main thread at most {max(f.work for f in before):.0f} and {max(f.work for f in after):.0f} ms in one picture. "
            f"Left out {a['left_out']} and {b['left_out']}, never shown {a['never']} and {b['never']}.")
        old, new = before[-1], after[-1]
        for title, key in (("screen format", lambda f: (f.wide, f.high, f.light)), ("scene", lambda f: (f.scene_wide, f.scene_high, f.samples)), ("rate asked", lambda f: f.rate)):
            if key(old) != key(new): say(f"   {title} went from {key(old)} to {key(new)}")
        show(film_of(t, "option"), t)

    for what, title in (("flash", "Flashes and holes"), ("gap", "Gaps of more than 80 ms"), ("mark", "Marked by hand")):
        list_ = [e for e in events if e["what"] == what]
        say(title, True)
        if not list_: say("None.")
        for k, e in enumerate(list_):
            t = e.get("at", e["t"])
            f = min(frames, key=lambda f: abs(f.began - t))
            if what == "gap":
                # Whatever held it up lies in one of the pictures that were begun meanwhile.
                f = max([f for f in frames if t - e["ms"] / 1000 - .05 < f.began <= t] or [f], key=lambda f: f.work + (f.chip or 0))
            if what == "flash": say(f"At {t - t0:.2f} s: {e['pictures']} odd picture(s), {e['share'] * 100:.0f}% of it {'brighter' if e['brighter'] > 0 else 'darker'} by {abs(e['brighter']) * 100:.0f}%. {where(f, about)}.")
            elif what == "gap": say(f"At {t - t0:.2f} s: {e['ms']:.0f} ms. Main thread {f.work:.0f} ms of work, most of it {WORKS[max(((k, v) for k, v in f.main.items() if k not in WAITS), key=lambda p: p[1])[0]]}, chip {(f.chip or 0):.0f} ms. {where(f, about)}.")
            else: say(f"At {t - t0:.2f} s. {where(f, about)}.")
            page.append(f"<code>{html.escape(command(f, about))}</code>"); text.append("   " + command(f, about))
            if k < 12: show(film_of(t - (e.get("ms", 0) / 1000 if what == "gap" else 0), what), t - (e.get("ms", 0) / 1000 if what == "gap" else 0), 1 if what == "mark" else .05)
    if ended:
        say("The last seconds before it ended", True)
        show(ended[-1], ended[-1]["to"], .3)

    say("Trees", True)
    for e in events:
        if e["what"] == "tree grown": say(f"{e['t'] - t0:.1f} s: tree {e['number']} ({e['kind']}, {e['length']:.0f} m): laid out in {e['layout_ms']:.0f} ms, built in {e['model_ms']:.0f} ms, thread {e['thread']}")
    reports = [n for n in sorted(os.listdir(folder)) if n.startswith(("diagnostics-", "metrics-"))]
    if reports:
        say("Reports of the system (MetricKit)", True)
        for name in reports:
            shutil.copyfile(os.path.join(folder, name), os.path.join(out, name))
            try: kinds = {k: len(v) for k, v in json.load(open(os.path.join(folder, name))).items() if isinstance(v, list)}
            except ValueError: kinds = {}
            say(f"{name}: {kinds}")
    say("Everything that happened", True)
    page.append("<details><summary>The whole list</summary><pre>")
    for e in events:
        if e["what"] in ("second",): continue
        line = f"{e['t'] - t0:9.3f}  {e['what']:12} " + " ".join(f"{k}={v}" for k, v in e.items() if k not in ("t", "what"))
        text.append(line); page.append(html.escape(line))
    page.append("</pre></details>")
    style = "body{font:14px/1.45 -apple-system,sans-serif;max-width:1200px;margin:24px auto;padding:0 16px}h2{margin-top:34px}table{border-collapse:collapse;font-size:12px}td,th{border:1px solid #ddd;padding:3px 6px;text-align:right}td:first-child{text-align:left}code{display:block;background:#f4f4f4;padding:6px;overflow-x:auto}.k{color:#777;font-size:12px}.bar{display:flex;height:14px}.bar i{display:block}"
    with open(os.path.join(out, "report.html"), "w") as file: file.write(f"<!doctype html><meta charset=utf-8><title>Nutty, {chosen}</title><style>{style}</style><h1>Nutty on the phone</h1>" + "\n".join(page))
    with open(os.path.join(out, "report.txt"), "w") as file: file.write("\n".join(text) + "\n")
    print("\n".join(text[:14]))
    print("\nPage:", os.path.join(out, "report.html"))


if __name__ == "__main__": main()
