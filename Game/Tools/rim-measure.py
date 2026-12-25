"""How far an outline strays from its smooth line, in millimetres RMS, for windows of 1, 3, 10 and 30 cm.
  rim-measure.py scan HEIGHT.png METRES_TALL DEPTH      the outline a real scan of bark would have on a trunk of 30 cm
  rim-measure.py mask PICTURE.png FIRST LAST [LENS]      an outline out of rim-measure.sh, between two rows"""
import math, subprocess, sys

def grey(path, *more):
    raw = subprocess.run(["magick", path, *more, "-colorspace", "Gray", "-depth", "8", "-format", "%w %h\n", "-write", "info:-", "gray:-"],
                         capture_output=True, check=True).stdout
    head, data = raw.split(b"\n", 1)
    w, h = map(int, head.split())
    return w, h, data

def strays(line, step):
    out = []
    for window in (.01, .03, .1, .3):
        n = max(1, round(window/step/2))
        if 2*n >= len(line)-8:
            out.append(float("nan"))
            continue
        weight = [math.cos(math.pi*k/(2*(n+1)))**2 for k in range(-n, n+1)]
        total, off = sum(weight), []
        for i in range(n, len(line)-n):
            off.append(line[i]-sum(w*line[i+k-n] for k, w in enumerate(weight))/total)
        out.append(1000*math.sqrt(sum(x*x for x in off)/len(off)))
    return out

def show(name, rows):
    mean = [sum(r[k] for r in rows)/len(rows) for k in range(4)]
    print(name, "1, 3, 10, 30 cm:", "  ".join(f"{x:.2f}" for x in mean), "mm")

if sys.argv[1] == "scan":
    tall, depth = float(sys.argv[3]), float(sys.argv[4])
    w, h, d = grey(sys.argv[2], "-resize", "x1024!", "-auto-level")
    step, rows = tall/h, []
    reach = int(.10/step)
    for c in range(0, w, max(1, w//8)):
        fall = [(k, .3*(1-math.cos(k*step/.3))) for k in range(-reach, reach+1, 2)]
        rows.append(strays([max(d[y*w+(c+k) % w]/255*depth-f for k, f in fall) for y in range(h)], step))
    show("scan", rows)
else:
    # A trunk seen up its length. Its width in the picture says how far off each row is, for it is 2 x .3 m thick, and
    # a straight line through the widths gives how far the look is raised: 1/z = (cos t - v/f sin t)/far.
    first, last, lens = int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5]) if len(sys.argv) > 5 else .913
    raw = subprocess.run(["magick", sys.argv[2], "-depth", "8", "-format", "%w %h\n", "-write", "info:-", "rgb:-"], capture_output=True, check=True).stdout
    head, d = raw.split(b"\n", 1)
    w, h = map(int, head.split())
    # rim-measure.sh paints bark pink.
    def bark(y, x):
        r, g, b = d[3*(y*w+x):3*(y*w+x)+3]
        return r > 150 and min(r, b)-g > 14
    f, edges = h/2/lens, []
    for y in range(first, last):
        a = next((x for x in range(w) if bark(y, x)), 0)
        b = next((x for x in range(w-1, -1, -1) if bark(y, x)), w)
        if 1 < a < b < w-2: edges.append((h/2-y, a, b))
    n = len(edges); mv = sum(e[0] for e in edges)/n; mw = sum(e[2]-e[1] for e in edges)/n
    slope = sum((e[0]-mv)*(e[2]-e[1]-mw) for e in edges)/sum((e[0]-mv)**2 for e in edges)
    start = mw-slope*mv                      # width at the middle of the picture
    t = math.atan(-slope*f/start); far = .6*f*math.cos(t)/start
    print(f"{n} rows, eye {far:.2f} m from the axis, look raised by {math.degrees(t):.0f} degrees")
    rows = []
    for side in (1, 2):
        line = []
        for v, *x in edges:
            z = far/(math.cos(t)-v/f*math.sin(t))
            up = (v*z/f+far*math.sin(t))/math.cos(t)
            line.append((up, (x[side-1]-w/2)*z/f))
        # At even steps of 1 mm up the trunk, without its lean and slow curve.
        line.sort(); even, k, u = [], 0, line[0][0]
        while u < line[-1][0]:
            while line[k+1][0] < u: k += 1
            a, b = line[k], line[k+1]; even.append(a[1]+(b[1]-a[1])*(u-a[0])/max(1e-9, b[0]-a[0])); u += .001
        rows.append(strays(even, .001))
    print(f"{line[-1][0]-line[0][0]:.2f} m of trunk"); show("left ", rows[:1]); show("right", rows[1:]); show("both ", rows)
