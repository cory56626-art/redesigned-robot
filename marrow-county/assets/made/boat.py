"""The boat in the shed at the Slip, in the pieces she goes together in: what was there, the twelve planks, and all of her once
she's tarred; her rudder, her mast, her sail put away and her sail up, her lamp. And what's carried down to her.

  python assets/made/boat.py [NAME ...]

Every piece is drawn where it goes on her (x across, y up from the bottom of her keel, -z the bow). props.finish() stands each
one on the floor in the middle, so where it had been is written to build/props/boat_at.json, and goes in src/shared/Hull.luau."""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import coast
import made
from coast import lines, across, smooth

RAW, RAWIN, OLDER = (.335, .245, .150), (.285, .205, .125), (.215, .165, .115)
TAR, TARIN, OCHRE, CREAM = (.040, .035, .032), (.150, .112, .078), (.475, .300, .070), (.440, .405, .315)
IRON, ROPE, CANVAS, SEAM, DARK = (.105, .095, .088), (.335, .275, .175), (.520, .500, .440), (.330, .310, .265), (.022, .02, .018)
L, B, N, M = 18.0, 5.9, 10, 6
turn = made.rot


def keel(u):
    return .16 + 1.05 * max(0, 1 - u / .24) ** 2 + .10 * max(0, (u - .8) / .2)


def sheer(u):
    return 2.45 + 1.15 * max(0, 1 - u / .45) ** 1.7 + .35 * max(0, (u - .65) / .35) ** 1.5


FLOOR = .95
ROWS = lines(L, B, keel, sheer, N, M, rake=1.25, square=.70, full=.44)


def strake(s, j, g, k0, k1, tone, inside, jitter=.10, lap=.055, thick=.10):
    """One run of planking, from station k0 to k1: its foot laps outside the one below it"""
    out, inn = [], []
    for r in ROWS[k0:k1 + 1]:
        a, b = np.array(r[j]), np.array(r[j + 1])
        way = np.array([b[1] - a[1], -(b[0] - a[0]), 0])
        way = way / (np.linalg.norm(way) + 1e-9)
        pinch = min(1, a[0] / .5)
        foot, top = a + way * (lap if j else 0) * pinch, b + way * .01
        out += [foot, top]
        inn += [a - way * (thick - lap) * pinch, b - way * (thick - .01) * min(1, b[0] / .5)]
    n = len(out) // 2
    flip = lambda p: (g * p[0], p[1], p[2])
    put = lambda v, f, c: s.add([flip(p) for p in v], f if g > 0 else [q[::-1] for q in f], c, jitter)
    for k in range(n - 1):
        q = [2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1]
        put(out, [q], tone)
        put(inn, [q[::-1]], inside)
        put([out[2 * k + 1], out[2 * k + 3], inn[2 * k + 3], inn[2 * k + 1]], [[0, 1, 2, 3]], tone)
        put([out[2 * k], out[2 * k + 2], inn[2 * k + 2], inn[2 * k]], [[3, 2, 1, 0]], tone)
    for e, f in ((0, [0, 1, 2, 3]), (n - 1, [3, 2, 1, 0])):
        put([out[2 * e], out[2 * e + 1], inn[2 * e + 1], inn[2 * e]], [f], tone)
    # what holds it: a nail at every rib
    for k in range(max(1, k0), min(N, k1 + 1)):
        a, b = np.array(ROWS[k][j]), np.array(ROWS[k][j + 1])
        p = a * .55 + b * .45
        s.box((.05, .06, .06), (g * (p[0] + .055), p[1], p[2]), IRON, .2)


def bones(s, tone, top):
    """Keel, stem, transom and ribs"""
    s.tube([(0, r[0][1] - .06, r[0][2]) for r in ROWS], .13, 4, tone, .1)
    s.tube([(0, y - .05, z - .06) for _, y, z in ROWS[0]] + [(0, ROWS[0][-1][1] + .34, ROWS[0][-1][2] - .16)], [.13] * (M + 1) + [.11], 5, tone, .1)
    a = ROWS[-1]
    v = [(x, y, z) for x, y, z in a] + [(-x, y, z) for x, y, z in a]
    for d, flip in ((.0, False), (-.12, True)):
        for j in range(M):
            q = [j, M + 1 + j, M + 2 + j, j + 1]
            s.add([(v[i][0] * .99, v[i][1], v[i][2] + d) for i in q], [[0, 1, 2, 3]] if flip else [[3, 2, 1, 0]], tone, .1)
    s.box((a[-1][0] * 2 + .1, .14, .24), (0, a[-1][1] + .03, a[-1][2] - .05), tone, .1)
    for k in range(1, N):
        for g in (-1, 1):
            pts = [(g * max(0, x - .14), y + (.10 if j == 0 else .0), z) for j, (x, y, z) in enumerate(ROWS[k])]
            pts[-1] = (pts[-1][0], pts[-1][1] + top, pts[-1][2])
            s.tube(pts, .075, 4, tone, .15)


def inside(s, tone, seats=True):
    # a floor, and it's whole: the sea in the game doesn't know there's a boat on it, and comes up inside her as far as this
    deck = [(w - .06, z) for (w, z), r in zip(across(ROWS, FLOOR), ROWS) if r[0][1] < FLOOR]
    for k in range(len(deck) - 1):
        (a, za), (b, zb) = deck[k], deck[k + 1]
        for i in range(8):
            l, h = i / 4 - 1, (i + 1) / 4 - 1
            g = .018
            c = tuple(np.array(tone) * (.84 + .3 * ((i * 37 % 11) / 11)))
            s.add([(a * l + g, FLOOR, za), (b * l + g, FLOOR, zb), (b * h - g, FLOOR, zb), (a * h - g, FLOOR, za)], [[0, 1, 2, 3]], c, .05)
        s.add([(-a, FLOOR - .03, za), (-b, FLOOR - .03, zb), (b, FLOOR - .03, zb), (a, FLOOR - .03, za)], [[0, 1, 2, 3]], DARK)
    if not seats:
        return
    wide = {y: across(ROWS, y) for y in (1.72,)}
    w = lambda z, y: float(np.interp(z, [q[1] for q in wide[y]], [q[0] for q in wide[y]]))
    for z, d in ((-5.3, 1.0), (-1.5, .95), (1.7, .95), (6.7, 1.5)):  # bow, two amidships, and the stern sheets
        for e in (-.24, .24) if d < 1.2 else (-.48, 0, .48):
            s.box((w(z, 1.72) * 2 - .2, .09, d * (.47 if d < 1.2 else .31)), (0, 1.72, z + e * (1 if d > 1.2 else 1)), tone, .14)
        for g in (-1, 1):
            s.box((.09, .75, .1), (g * (w(z, 1.72) * .42), 1.33, z), tone, .1)


def rails(s, tone):
    for g in (-1, 1):
        s.tube([(g * (r[-1][0] + .03), r[-1][1] + .02, r[-1][2]) for r in ROWS], .105, 5, tone, .1)


def boat_frame():
    """As he left her: the bones, and as far up as the turn of the bilge"""
    s = made.Shape(701)
    bones(s, OLDER, 0)
    for j in range(3):
        for g in (-1, 1):
            strake(s, j, g, 0, N, RAW if j == 2 else OLDER, OLDER)
    inside(s, OLDER, False)
    return s


def plank(i):
    """The i'th of the twelve, 0 to 11: up from the bilge, one side and then the other, the after half and then the fore"""
    def make():
        s = made.Shape(710 + i)
        j, side, half = 3 + i // 4, i % 2, i % 4 // 2
        strake(s, j, 1 if side else -1, *((5, N) if half == 0 else (0, 5)), RAW, RAWIN, .12)
        return s
    return make


def boat_hull():
    """All of her: tarred to the water, and what paint there was on the top strake"""
    s = made.Shape(702)
    bones(s, TARIN, 0)
    for j in range(M):
        for g in (-1, 1):
            strake(s, j, g, 0, N, TAR if j < 4 else CREAM if j == 4 else OCHRE, TARIN, .14 if j < 4 else .08)
    inside(s, RAWIN)
    rails(s, OLDER)
    # where the oars go, and what she's tied up by
    for g in (-1, 1):
        x = np.interp(.35, [r[-1][2] for r in ROWS], [r[-1][0] for r in ROWS])
        y = np.interp(.35, [r[-1][2] for r in ROWS], [r[-1][1] for r in ROWS])
        for z in (.2, .55):
            s.tube([(g * x, y, z), (g * x, y + .42, z)], .05, 5, IRON, .1)
    s.lathe([(.07, 0), (.07, .3), (.12, .32), (.12, .4), (0, .41)], 7, IRON, at=(0, ROWS[0][-1][1] - .05, -8.0))
    # the step for the mast, and its partner
    s.box((.8, .22, .9), (0, 1.02, -3.3), TARIN, .1)
    # the hold: a box between the seats, with a lid to it
    s.box((2.7, .9, 1.9), (0, 1.4, 4.25), TARIN, .08)
    for e in (-.63, 0, .63):
        s.box((2.86, .09, .60), (0, 1.88, 4.25 + e), RAWIN, .12)
    s.tube([(-.34, 1.93, 4.25), (-.2, 2.07, 4.25), (.2, 2.07, 4.25), (.34, 1.93, 4.25)], .04, 5, ROPE, .1)
    return s


def boat_tiller():
    """Her rudder, and the arm of it. Its pin's at x 0, z 0: it's hung by that"""
    s = made.Shape(703)
    z = 0
    s.box((.11, 3.0, .28), (0, 1.55, z + .17), OLDER, .1)
    s.box((.10, 1.5, .95), (0, .70, z + .72), TAR, .1, taper=(1, .75))
    s.tube([(0, 2.98, z + .22), (0, 3.02, z - .5), (0, 2.90, z - 1.6), (0, 2.80, z - 2.35)], [.085, .075, .06, .07], 6, RAW, .1)
    for y in (.9, 2.3):
        s.box((.18, .12, .3), (0, y, z + .08), IRON, .1)
    return s


def boat_mast():
    s = made.Shape(704)
    s.tube([(0, 0, 0), (.03, 4, 0), (-.02, 8, .02), (0, 12.2, .05), (0, 13.6, .05)], [.20, .19, .165, .125, .085], 8, RAW, .1, rough=.05)
    for y in (.5, 12.3):
        s.tube([(0, y, .02), (0, y + .16, .02)], .22 if y < 1 else .15, 8, IRON, .1)
    # what holds it up: to the bow, and to each side
    for p in ((0, 2.9, -5.2), (-2.55, 2.0, 2.4), (2.55, 2.0, 2.4)):
        s.tube([(0, 12.2, .05), (p[0] * .5, (12.2 + p[1]) / 2 - .12, p[2] * .5), p], .028, 4, ROPE, .1, cap=False)
    return s


def boat_furl():
    """The yard, and the sail rolled up on it"""
    s = made.Shape(705)
    s.tube([(-4.3, .36, 0), (0, .42, 0), (4.3, .36, 0)], [.06, .10, .06], 6, RAW, .1)
    xs = np.linspace(-3.9, 3.9, 14)
    s.tube([(x, .20 + .03 * math.sin(x * 3.1), .05 * math.sin(x * 2.2)) for x in xs], [.07] + [.20 + .03 * math.sin(k * 2.3) for k in range(12)] + [.07], 8, CANVAS, .07, rough=.14)
    for x in (-3.2, -1.9, -.6, .7, 2.0, 3.3):
        s.tube([(x + .03 * math.cos(a), .24 + .27 * math.sin(a), .25 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 9)], .03, 4, ROPE, .1, cap=False)
    return s


def boat_sail():
    """Up, and with a breath of wind in it. It was the screen at the Orpheum, and it's been let in where it was short.
    Its yard is at the top of it; it hangs to y 0"""
    s = made.Shape(706)
    s.tube([(-4.3, 6.55, 0), (0, 6.62, 0), (4.3, 6.55, 0)], [.06, .10, .06], 6, RAW, .1)
    nx, ny = 10, 7
    def at(i, k):
        u, v = i / nx * 2 - 1, k / ny
        w = 3.35 + .75 * v
        fat = (1 - u * u) * math.sin(min(1, .12 + v * .95) * math.pi) ** .8
        return (u * w, v * 6.45 + .22 * u * u * (1 - v), -1.05 * fat)
    for i in range(nx):
        for k in range(ny):
            q = [at(i, k), at(i + 1, k), at(i + 1, k + 1), at(i, k + 1)]
            tone = (.395, .380, .330) if (i in (0, 9)) else (.300, .215, .150) if (i, k) in ((6, 2), (7, 2)) else CANVAS
            s.two(q, [[0, 1, 2, 3]], tone, tuple(np.array(tone) * .86), .03)
    for i in (1, 5, 9):
        pts = [np.array(at(i, k)) for k in range(ny + 1)]
        for d in (-.022, .022):
            s.tube([p + (0, 0, d) for p in pts], .022, 3, SEAM, .1, cap=False)
    edge = [at(i, 0) for i in range(nx + 1)]
    s.tube(edge, .045, 4, ROPE, .1)
    for g in (0, nx):
        s.tube([at(g, k) for k in range(ny + 1)], .04, 4, ROPE, .1)
    for i in range(0, nx + 1):
        x, y, z = at(i, ny)
        s.tube([(x, y, z), (x, y + .24, z + .1), (x, y + .10, z + .16)], .022, 3, ROPE, .1, cap=False)
    # and the two that hold the bottom of it back
    for g in (0, nx):
        x, y, z = at(g, 0)
        s.tube([(x, y, z), (x * .82, y - 1.9, 3.1), (x * .70, y - 4.0, 5.6)], .026, 4, ROPE, .1, cap=False)
    return s


def boat_lamp():
    """Made of a bottle and a bit of car, and hung off an iron over the bow"""
    s = made.Shape(707)
    s.tube([(0, 0, 0), (0, 1.1, 0), (0, 1.42, -.12), (0, 1.52, -.42), (0, 1.42, -.62)], .045, 5, IRON, .1)
    y, z = .78, -.62
    s.lathe([(.0, y - .16), (.20, y - .16), (.21, y - .05), (.17, y), (.0, y)], 9, IRON, at=(0, 0, z), jitter=.1)
    s.lathe([(.13, y), (.155, y + .12), (.15, y + .30), (.09, y + .40)], 9, (.80, .62, .30), at=(0, 0, z), jitter=.04)
    for a in range(4):
        w = a * math.pi / 2 + .4
        s.tube([(.19 * math.cos(w), y - .02, z + .19 * math.sin(w)), (.19 * math.cos(w), y + .42, z + .19 * math.sin(w))], .016, 4, IRON)
    s.lathe([(.23, y + .41), (.12, y + .52), (.05, y + .56), (0, y + .57)], 9, IRON, at=(0, 0, z), jitter=.1)
    s.tube([(0, y + .56, z), (0, 1.42, z)], .018, 4, IRON)
    return s


def oar(s=None, seed=708):
    """Seven foot of ash, and cut out of two planks, so it isn't ash. Stood on its blade"""
    s = s or made.Shape(seed)
    s.tube([(0, 2.3, 0), (.01, 4.4, 0), (0, 6.2, 0)], [.072, .078, .070], 7, RAW, .08, rough=.05)
    s.tube([(0, 6.2, 0), (0, 6.26, 0), (0, 6.9, 0), (0, 6.96, 0)], [.06, .052, .056, .04], 7, OLDER, .1)
    prof = [(0, .20, .016), (.05, .27, .02), (1.1, .29, .026), (1.9, .18, .045), (2.35, .078, .070)]
    v = [(x * w, y, z * d) for y, w, d in prof for x, z in ((-1, 0), (0, 1), (1, 0), (0, -1))]
    s.add(v, [[4 * k + j, 4 * k + (j + 1) % 4, 4 * k + 4 + (j + 1) % 4, 4 * k + 4 + j] for k in range(len(prof) - 1) for j in range(4)], RAWIN, .08)
    s.add(v[:4], [[3, 2, 1, 0]], RAWIN)
    s.tube([(0, 4.15, 0), (0, 4.75, 0)], .098, 8, (.16, .105, .06), .15, rough=.08)
    return s


def tar():
    """A gallon tin with the lid off and back on, and what ran down it"""
    s = made.Shape(709)
    r = s.rng
    tin, label = (.235, .225, .205), (.40, .315, .13)
    for a, b, c, w in ((0, .10, tin, .36), (.10, .58, label, .352), (.58, .74, tin, .36)):
        s.lathe([(w, a), (w, b)], 14, c, jitter=.06)
    s.lathe([(0, .0), (.36, 0)][::-1], 14, tin)
    s.lathe([(.36, .74), (.385, .745), (.385, .80), (.33, .81), (.31, .775), (0, .775)], 14, (.06, .052, .046), jitter=.1)
    for a, h in ((.3, .52), (.55, .30), (.75, .44), (3.6, .22), (4.0, .38)):
        # (it's in the side of the tin, as much as on it)
        p = [(.345 * math.cos(a), y, .345 * math.sin(a)) for y in (.78, .78 - h * .5, .78 - h)]
        s.tube(p, [.055, .034, .046], 6, DARK, .1)
    s.lathe([(.3525, .24), (.3525, .46)], 14, (.085, .07, .055))  # what it says, from across a shed
    s.tube([(.40 * math.cos(a), .68 + .04 * math.sin(a), -.40 * math.sin(a)) for a in np.linspace(.0, math.pi, 11)], .016, 4, IRON)
    return s


def sailcloth():
    """Folded, and it's still the size of a pillow"""
    s = made.Shape(711)
    r = s.rng
    # one length of it, backwards and forwards, and round at each end
    y, h, w = .0, .13, 1.3
    for k in range(5):
        d = .44 + .02 * r.normal()
        tone = tuple(np.array(CANVAS) * (.82 + .2 * r.random()))
        x0, x1 = -w / 2 + .03 * r.normal(), w / 2 + .03 * r.normal()
        prof = [(-d, .0), (-d - .05, h * .5), (-d, h)] if k % 2 else [(-d, .0), (-d - .01, h * .5), (-d, h)]
        back = [(d, h), (d + .01, h * .5), (d, .0)] if k % 2 else [(d, h), (d + .05, h * .5), (d, .0)]
        ring = prof + [(0, h * 1.08)] + back
        v = [(x, y + b, a) for x in (x0, x1) for a, b in ring]
        n = len(ring)
        s.add(v, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], tone, .03)
        s.add(v[:n], [list(range(n))[::-1]], tuple(np.array(tone) * .75))
        s.add(v[n:], [list(range(n))], tuple(np.array(tone) * .75))
        y += h * .97
    for x in (-.34, .36):
        s.tube([(x, -.01, -.47), (x, y * .5, -.515), (x, y + .03, -.44), (x, y + .045, 0), (x, y + .03, .44), (x, y * .5, .515), (x, -.01, .47)], .03, 5, ROPE, .1, cap=False)
    s.tube([(.28, y + .05, .03), (.36, y + .10, .0), (.46, y + .06, -.05), (.52, y + .03, -.16)], .03, 5, ROPE, .1)
    return s


BOAT = {
    "boat_frame": (boat_frame, dict(px=1024, grime=.9)), "boat_hull": (boat_hull, dict(px=1024, grime=.8)),
    "boat_tiller": (boat_tiller, dict(px=256)), "boat_mast": (boat_mast, dict(px=256)), "boat_furl": (boat_furl, dict(px=256, grime=.7)),
    "boat_sail": (boat_sail, dict(px=512, grime=.9, ao=0)), "boat_lamp": (boat_lamp, dict(px=128, grime=.5)),
    "oar": (oar, dict(px=256, grime=.7)), "tar": (tar, dict(px=256, grime=.6)), "sailcloth": (sailcloth, dict(px=256, grime=.7)),
}
for i in range(12):
    BOAT["boat_plank%d" % (i + 1)] = (plank(i), dict(px=128, grime=.7))

if __name__ == "__main__":
    os.makedirs(made.props.OUT, exist_ok=True)
    at_file = os.path.join(made.props.OUT, "boat_at.json")
    where = json.load(open(at_file)) if os.path.exists(at_file) else {}
    for name, (fn, spec) in BOAT.items():
        v = np.array(fn().v)
        lo, hi = v.min(0), v.max(0)
        where[name] = [round(float(q), 3) for q in ((lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2)]
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        made.MADE[name] = (fn, dict(dict(weld=False, sharp=40), **spec))
        made.one(name)
    json.dump(where, open(at_file, "w"), indent=1)
