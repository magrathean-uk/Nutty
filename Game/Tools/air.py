"""The colours of the air, worked out once for every height of the sun.

    Blender's python3 -I Tools/air.py Assets/Air.bin

After Hillaire, "A Scalable and Production Ready Sky and Atmosphere Rendering Technique", 2020: single
scattering by air, haze and ozone round a round earth, and all further scattering as one even share.
The first table is what Sky.h draws: across, how far the look is turned from the sun; down, how high it
looks; in depth, how high the sun stands. Red, green and blue are what the air itself scatters. Alpha is
the haze about the sun, which Sky.h draws by itself, so that its bright heart stays sharp.
The second is one row for each height of the sun: the light on a cloud from the sun and from the sky,
the colour of the disc, and the light on the wood. Daylight.swift has the last one written into it, so
that wood and sky cannot part. All of it is in the measure of the game, brightness of the hour and all.
"""
import sys, math, numpy as np

GROUND, TOP = 6360.0, 6460.0
# Close to 612, 549 and 465 nm, where the three colours of a screen lie. With the usual 680, 550 and 440 the ozone
# takes more from green than from red, and every dusk turns violet.
AIR = np.array([7.7, 13.6, 29.5])*1e-3
HAZE, HAZE_LOST = 3.996e-3*.9, 4.40e-3*.9
OZONE = np.array([2.25, 1.75, .35])*1e-3
WOOD = np.array([.07, .10, .05])
TURNS, LOOKS, HEIGHTS = 24, 40, 64
MOON = 68.75

def height_of(u):
    """Degrees of the sun from its place in the table. Most of the places lie about the horizon."""
    x = u*10-3
    return np.where(x < 0, -16*(x/3)**2, 70*(np.maximum(x, 0)/7)**2)

def thick(r):
    h = np.maximum(r-GROUND, 0)
    air, haze = np.exp(-h/8), np.exp(-h/1.2)
    ozone = np.maximum(0, 1-np.abs(h-25)/15)
    return air, haze, air[..., None]*AIR+haze[..., None]*(HAZE+HAZE_LOST)+ozone[..., None]*OZONE

def reach(r, mu):
    """To the end of the air, or to the ground, and whether it is the ground."""
    b = r*mu
    down = b*b-r*r+GROUND**2
    up = -b+np.sqrt(np.maximum(b*b-r*r+TOP**2, 0))
    hits = (down > 0) & (mu < 0)
    return np.where(hits, -b-np.sqrt(np.maximum(down, 0)), up), hits

def left(r, mu, n=80):
    """What is left of the sun at a place, with a soft edge where the earth covers its disc."""
    far, _ = reach(r, np.maximum(mu, -np.sqrt(np.maximum(0, 1-(GROUND/r)**2))+1e-5))
    t = (np.arange(n)+.5)/n
    s = far[..., None]*t*t
    ds = far[..., None]*2*t/n
    q = np.sqrt(r[..., None]**2+s*s+2*r[..., None]*s*mu[..., None])
    lost = (thick(q)[2]*ds[..., None]).sum(-2)
    edge = -np.sqrt(np.maximum(0, 1-(GROUND/r)**2))
    free = np.clip((mu-edge)/.0093+.5, 0, 1)
    return np.exp(-lost)*free[..., None]

# The light left, by height in the air and height of the sun, on a grid that is looked up from here on.
RN, MN = 48, 256
grid_r = GROUND+.02+(TOP-GROUND-.04)*(np.arange(RN)/(RN-1))**2.4
grid_m = np.sign(np.linspace(-1, 1, MN))*np.abs(np.linspace(-1, 1, MN))**2
LEFT = left(*np.meshgrid(grid_r, grid_m, indexing='ij'))
def look(table, r, mu, mus):
    x = np.interp(r, grid_r, np.arange(RN)); y = np.interp(mu, mus, np.arange(len(mus)))
    i, j = np.minimum(x.astype(int), RN-2), np.minimum(y.astype(int), len(mus)-2)
    a, b = (x-i)[..., None], (y-j)[..., None]
    return (table[i, j]*(1-a)+table[i+1, j]*a)*(1-b)+(table[i, j+1]*(1-a)+table[i+1, j+1]*a)*b

def march(r0, dirs, suns, n, again):
    """Along looks from r0. Gives air, haze (one number each colour) and what is scattered on evenly."""
    far, hits = reach(r0, dirs[..., 1])
    t = (np.arange(n)+.5)/n
    s, ds = far[..., None]*t**2, far[..., None]*2*t/n
    p = dirs[..., None, :]*s[..., None]
    p[..., 1] += np.asarray(r0)[..., None] if np.ndim(r0) else r0
    r = np.linalg.norm(p, axis=-1)
    mu = (p*suns[..., None, :]).sum(-1)/r
    air, haze, ext = thick(r)
    lost = np.cumsum(ext*ds[..., None], -2)-ext*ds[..., None]*.5
    here = np.exp(-lost)*ds[..., None]
    sun = look(LEFT, r, mu, grid_m)
    scat = air[..., None]*AIR+haze[..., None]*HAZE
    more = look(again, r, mu, grid_m2)*scat if again is not None else 0
    return (here*sun*air[..., None]*AIR).sum(-2), (here*sun*haze[..., None]*HAZE).sum(-2), (here*more).sum(-2), (here*scat).sum(-2), \
           np.exp(-lost[..., -1, :])*hits[..., None], dirs*far[..., None]

# All scattering after the first.
grid_m2 = np.sign(np.linspace(-1, 1, 64))*np.abs(np.linspace(-1, 1, 64))**2
k = np.arange(96)+.5
polar, turn = np.arccos(1-2*k/96), math.pi*(1+5**.5)*k
ball = np.stack([np.sin(polar)*np.cos(turn), np.cos(polar), np.sin(polar)*np.sin(turn)], -1)
R, M, _ = np.meshgrid(grid_r, grid_m2, np.arange(96), indexing='ij')
S = np.stack([np.sqrt(1-M*M), M, 0*M], -1)
a, h, _, f, floor, end = march(R, np.broadcast_to(ball, S.shape), S, 24, None)
end[..., 1] += R
q = np.linalg.norm(end, axis=-1); mu = (end*S).sum(-1)/q
bounce = floor*look(LEFT, np.maximum(q, GROUND+.02), mu, grid_m)*np.maximum(mu, 0)[..., None]*WOOD/math.pi
AGAIN = ((a+h)/(4*math.pi)+bounce).mean(2)/(1-f.mean(2))

def rayleigh(c): return 3/(16*math.pi)*(1+c*c)
def sky(sun_height, looks, turns, n=48):
    """The clear sky without its haze, and the haze apart, before any look at which way it scatters."""
    e, w = np.meshgrid(looks, turns, indexing='ij')
    d = np.stack([np.cos(e)*np.cos(w), np.sin(e), np.cos(e)*np.sin(w)], -1)
    s = np.broadcast_to(np.array([math.cos(sun_height), math.sin(sun_height), 0]), d.shape)
    a, h, more, _, _, _ = march(GROUND+.08, d, s, n, AGAIN)
    return a*rayleigh((d*s).sum(-1))[..., None]+more, h

lum = np.array([.2126, .7152, .0722])
u = (np.arange(HEIGHTS)+.5)/HEIGHTS
heights = height_of(u)
looks = ((np.arange(LOOKS)+.5)/LOOKS)**2*math.pi/2
turns = np.arccos(1-2*(np.arange(TURNS)+.5)/TURNS)
air = np.zeros((HEIGHTS, LOOKS, TURNS, 3)); haze = np.zeros_like(air)
for i, h in enumerate(heights): air[i], haze[i] = sky(math.radians(h), looks, turns)
weight = np.cos(looks)*np.sin(looks)*np.sqrt(looks); weight = weight[:, None]/weight.sum()/TURNS
even = np.cos(looks)*np.sqrt(looks); even = even[:, None]/even.sum()/TURNS
# Haze scatters mostly on ahead. On the ground a tenth of it or so comes from all round.
whole = air+haze*.06
fill = (whole*weight[None, ..., None]).sum((1, 2)); mean = (whole*even[None, ..., None]).sum((1, 2))
# The sun on the wood, and on a cloud, which it reaches for longer.
ground = look(LEFT, np.full(HEIGHTS, GROUND+.08), np.sin(np.radians(heights)), grid_m)
cloud = look(LEFT, np.full(HEIGHTS, GROUND+1.8), np.sin(np.radians(np.where(heights < 3, heights*.6+1.2, heights))), grid_m)
cloud *= np.clip((heights+6)/6, 0, 1)[:, None]**1.5
# An eye, and a camera, open up as it gets dark. So much light is left on the picture at each height of the sun:
# the mean of the sky, as shown.
keys = [(-16, .0004), (-12, .0060), (-8, .030), (-5, .057), (-2.5, .098), (0, .15), (4, .205), (10, .235), (20, .25), (40, .26), (70, .265)]
# Three single colours of light mix paler than all of them do, and a camera adds a little of its own.
def rich(c, by=1.28):
    grey = (c@lum)[..., None]
    return np.maximum(grey+(c-grey)*by, .12*c)
def step(a, b, v): t = np.clip((v-a)/(b-a), 0, 1); return t*t*(3-2*t)
def true(c, h):
    """Three colours cannot follow the narrow red and green edge of the ozone. Blue dusk would come out lilac, and
    the last light over the horizon lemon where every photograph has it orange."""
    c = c.copy(); r, g, b = c[..., 0], c[..., 1], c[..., 2]
    late = 1-step(1, 14, h)
    cool, warm = late*step(1.0, 1.55, b/np.maximum(g, 1e-9)), late*(1-step(.30, .85, b/np.maximum(g, 1e-9)))
    c[..., 0] = r+(np.minimum(r, .66*g)-r)*cool
    c[..., 1] = g*(1-.24*warm)+.045*cool*b
    c[..., 2] = b+.07*warm*r
    return c
tall = heights[:, None, None]
air, mean, fill = true(rich(air), tall), true(rich(mean), heights), true(rich(fill), heights)
shown = np.exp(np.interp(heights, [k[0] for k in keys], np.log([k[1] for k in keys])))
gain = shown/np.maximum(mean@lum, 1e-9)
# The moon lights the sky as the sun does, only so much less. The eye sees it bluer than it is.
# None of it before six degrees, where Sky.h turns from the one to the other.
moon = np.clip((-heights-6)/6, 0, 1); moon = moon*moon*(3-2*moon)
ma, mh = sky(math.radians(MOON), looks, turns)
ma = rich(ma, 1.12); ma[..., 1] += .035*ma[..., 2]
blue = np.array([.80, .95, 1.12])
mg = .030/((ma*even[..., None]).sum((0, 1))@lum)
table = np.zeros((HEIGHTS, LOOKS, TURNS, 4), np.float32)
table[..., :3] = air*gain[:, None, None, None]+(ma*blue*mg)[None]*moon[:, None, None, None]
table[..., 3] = (haze@lum)*gain[:, None, None]+(mh@lum)[None]*mg*moon[:, None, None]
night = np.array([.62, .80, 1.10])*mg/math.pi
rows = np.zeros((4, HEIGHTS, 4), np.float32)
rows[0, :, :3] = cloud*gain[:, None]/math.pi+night*moon[:, None]*.45
rows[1, :, :3] = mean*gain[:, None]+(ma*blue*mg*even[..., None]).sum((0, 1))*moon[:, None]
# The haze about the sun, by the look that meets it.
near = haze[np.arange(HEIGHTS), np.clip((np.sqrt(np.maximum(heights, 2)/90)*LOOKS).astype(int), 0, LOOKS-1), 0]
near = true(near/(near@lum)[:, None], heights)
rows[2, :, :3] = near/(near@lum)[:, None]
rows[2, :, 3] = np.clip((heights+1.2)/2.4, 0, 1)
rows[3, :, :3] = fill/(fill@lum)[:, None]
rows[3, :, 3] = np.minimum(gain, 6e4)
table = np.minimum(table, 200)
direct = ground/np.maximum(ground@lum, 1e-7)[:, None]
if __name__ == '__main__':
    out = sys.argv[1]
    # The rows lie under the looks of every height, the same all the way across.
    under = np.broadcast_to(rows.transpose(1, 0, 2)[:, :, None], (HEIGHTS, 4, TURNS, 4))
    np.concatenate([table, under], 1).astype(np.float16).tofile(out)
    if '--swift' in sys.argv:
        for h in [-9, -6, -4, -2, 0, 1, 2, 3.5, 5, 8, 12, 18, 26, 38, 52, 68.75]:
            def at(c): return [np.interp(h, heights, c[:, k]) for k in range(3)]
            s = look(LEFT, np.array([GROUND+.08]), np.array([math.sin(math.radians(max(h, .6)))]), grid_m)[0]; s = s/(s@lum)
            z = at(table[:, -6:, :, :3].mean((1, 2))); z = np.array(z)/(np.array(z)@lum)
            print('        (%g, [%.3f,%.3f,%.3f], [%.3f,%.3f,%.3f]),' % (h, *s, *z))
        raise SystemExit
    np.set_printoptions(precision=3, suppress=True, linewidth=160)
    ze = table[:, -1].mean(1)
    print('height  sun-colour  sky-colour | zenith | towards low | away low | cloud | even | gain')
    for i in range(0, HEIGHTS, 3):
        print('%6.1f' % heights[i], rows[2, i, :3], direct[i], rows[3, i, :3], ze[i, :3], table[i, 6, 0], table[i, 6, -1, :3], rows[0, i, :3], rows[1, i, :3], '%.1f' % gain[i])
