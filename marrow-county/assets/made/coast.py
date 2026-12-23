"""What stands about at the Slip: boats, pots and nets, the crane, the cannery's line, the lighthouse."""
import math
import numpy as np

IRON, RUST, STEEL = (0.105, 0.10, 0.10), (0.22, 0.115, 0.065), (0.32, 0.33, 0.33)
TIMBER, GREY, TAR = (0.25, 0.185, 0.125), (0.29, 0.275, 0.25), (0.065, 0.058, 0.052)
ROPE, WET = (0.36, 0.30, 0.20), (0.125, 0.105, 0.085)
GLASS, WHITE, PAINTRED = (0.045, 0.055, 0.06), (0.50, 0.49, 0.455), (0.30, 0.07, 0.05)
WEED = [(0.085, 0.075, 0.035), (0.115, 0.095, 0.04), (0.06, 0.065, 0.035), (0.14, 0.10, 0.045)]


def shape(seed):
    from made import Shape
    return Shape(seed)


def turn(ax, deg):
    from made import rot
    return rot(ax, deg)


def moved(s, make, at, spin=None, k=1.0):
    """Whatever make(s) adds, somewhere else"""
    n = len(s.v)
    make(s)
    m = np.eye(3) if spin is None else np.asarray(spin)
    for i in range(n, len(s.v)):
        s.v[i] = (m @ s.v[i]) * k + np.asarray(at, float)


def smooth(u):
    u = min(1, max(0, u))
    return u * u * (3 - 2 * u)


def lines(L, B, keel, sheer, n, m, rake=2.0, square=0.8, full=0.36):
    """Half a hull: for each station from bow to stern, points from the keel up to the sheer"""
    rows = []
    for k in range(n + 1):
        u = k / n
        w = B / 2 * (1 - (1 - min(1, u / 0.42)) ** 2.1) * (1 - (1 - square) * max(0, (u - 0.62) / 0.38) ** 2)
        w = max(w, 0.05)
        lo, hi = keel(u), sheer(u)
        p = full + (1.05 - full) * (1 - smooth(u / 0.4)) + 0.12 * smooth((u - 0.7) / 0.3)
        row = []
        for j in range(m + 1):
            t = j / m
            z = -L / 2 + L * u - rake * t * max(0, 1 - u / 0.14) ** 1.5 + rake * 0.35 * t * max(0, (u - 0.93) / 0.07)
            row.append((w * t ** p, lo + (hi - lo) * t, z))
        rows.append(row)
    return rows


def skin(s, rows, tones, inside=None, jitter=0.05):
    """Both sides of it, a colour to each strake, and a transom"""
    n, m = len(rows) - 1, len(rows[0]) - 1
    for g in (-1, 1):
        for j in range(m):
            v = [(g * x, y, z) for r in rows for x, y, z in (r[j], r[j + 1])]
            f = [[2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1] for k in range(n)]
            if g < 0:
                f = [q[::-1] for q in f]
            s.add(v, f, tones[j], jitter)
            if inside is not None:
                s.add(v, [q[::-1] for q in f], inside, jitter)
    a = rows[-1]
    v = [(x, y, z) for x, y, z in a] + [(-x, y, z) for x, y, z in a]
    f = [[j, m + 1 + j, m + 2 + j, j + 1] for j in range(m)]
    for j in range(m):
        s.add([v[i] for i in f[j]], [[3, 2, 1, 0]], tones[j], jitter)
        if inside is not None:
            s.add([v[i] for i in f[j]], [[0, 1, 2, 3]], inside, jitter)


def across(rows, y):
    """How wide it is inside at a height, for every station"""
    out = []
    for r in rows:
        ys = [q[1] for q in r]
        yy = min(max(y, ys[0]), ys[-1])
        out.append((float(np.interp(yy, ys, [q[0] for q in r])), float(np.interp(yy, ys, [q[2] for q in r]))))
    return out


def trawler():
    """The Annie Gale: 36 studs, a raised foredeck, a wheelhouse, and a long low deck to work on"""
    s = shape(61)
    blue, cream, boot, strake = (0.085, 0.14, 0.17), (0.44, 0.42, 0.35), (0.20, 0.065, 0.045), (0.36, 0.33, 0.26)
    keel = lambda u: -4.2 + 2.6 * max(0, 1 - u / 0.16) ** 2 + 0.5 * max(0, (u - 0.8) / 0.2)
    sheer = lambda u: 3.5 + 3.4 * max(0, 1 - u / 0.42) ** 1.7 + 0.5 * max(0, (u - 0.75) / 0.25) ** 2
    rows = lines(36, 11.4, keel, sheer, 18, 8, rake=2.6, square=0.84)
    skin(s, rows, [boot, boot, boot, boot, (0.05, 0.05, 0.05), blue, blue, strake])
    # the deck, and inside the bulwarks
    deck = 1.9
    fore = 5  # stations under the foredeck
    q = across(rows, deck)
    for k in range(fore, len(rows) - 1):
        (a, za), (b, zb) = q[k], q[k + 1]
        a, b = a - 0.28, b - 0.28
        s.add([(-a, deck, za), (a, deck, za), (b, deck, zb), (-b, deck, zb)], [[3, 2, 1, 0]], GREY, 0.14)
        for g in (-1, 1):
            ha, hb = rows[k][-1], rows[k + 1][-1]
            v = [(g * a, deck, za), (g * (ha[0] - 0.28), ha[1], ha[2]), (g * (hb[0] - 0.28), hb[1], hb[2]), (g * b, deck, zb)]
            s.add(v, [[0, 1, 2, 3] if g > 0 else [3, 2, 1, 0]], cream, 0.06)
    a, za = q[-1]
    hi = rows[-1][-1]
    s.add([(-a, deck, za - 0.3), (a, deck, za - 0.3), (hi[0] - 0.2, hi[1], hi[2] - 0.3), (-hi[0] + 0.2, hi[1], hi[2] - 0.3)], [[0, 1, 2, 3]], cream, 0.06)
    # the raised foredeck
    top = [(r[-1][0] - 0.1, r[-1][1] - 0.35, r[-1][2]) for r in rows[: fore + 2]]
    for k in range(len(top) - 1):
        (a, ya, za), (b, yb, zb) = top[k], top[k + 1]
        s.add([(-a, ya, za), (a, ya, za), (b, yb, zb), (-b, yb, zb)], [[3, 2, 1, 0]], GREY, 0.14)
    a, ya, za = top[-1]
    s.add([(-a, deck, za), (a, deck, za), (a, ya, za), (-a, ya, za)], [[0, 1, 2, 3], ], cream, 0.05)
    # rails along the sheer
    for g in (-1, 1):
        s.tube([(g * (r[-1][0] - 0.1), r[-1][1] + 0.05, r[-1][2]) for r in rows], 0.2, 5, TIMBER, 0.1)
        s.tube([(g * (r[6][0] + 0.06), r[6][1], r[6][2]) for r in rows[1:]], 0.13, 4, TIMBER, 0.1)
        for k in range(1, 6):  # and a wire round the foredeck
            x, y, z = rows[k][-1]
            s.tube([(g * (x - 0.15), y, z), (g * (x - 0.15), y + 1.7, z)], 0.05, 4, STEEL)
        s.tube([(g * (rows[k][-1][0] - 0.15), rows[k][-1][1] + 1.7, rows[k][-1][2]) for k in range(1, 6)], 0.04, 4, STEEL)
    hi = rows[-1][-1]
    s.tube([(-hi[0], hi[1] + 0.05, hi[2]), (hi[0], hi[1] + 0.05, hi[2])], 0.2, 5, TIMBER, 0.1)
    # the wheelhouse
    z0, z1, w = -6.4, -0.2, 3.2
    s.box((w * 2, 6.8, z1 - z0), (0, deck + 3.4, (z0 + z1) / 2), cream, 0.05, taper=(0.95, 0.97))
    s.box((w * 2 + 0.9, 0.26, z1 - z0 + 1.4), (0, deck + 6.95, (z0 + z1) / 2 - 0.1), (0.34, 0.32, 0.27), 0.06)
    for x in (-2.0, 0, 2.0):
        s.box((1.55, 1.7, 0.08), (x, deck + 5.2, z0 - 0.02), GLASS)
        s.box((1.75, 0.12, 0.14), (x, deck + 4.28, z0 - 0.04), TIMBER)
    for g in (-1, 1):
        for z in (-4.9, -2.6):
            s.box((0.08, 1.7, 1.7), (g * (w - 0.03), deck + 5.2, z), GLASS)
        s.lathe([(0.0, 0.0), (0.5, 0.0), (0.5, 0.12), (0.62, 0.12), (0.62, 0.0)] if g > 0 else [(0.62, 0.0), (0.62, -0.12), (0.5, -0.12), (0.5, 0.0), (0.0, 0.0)], 12, IRON, at=(g * 3.17, deck + 2.6, -4.6), axis="x")
    s.box((2.2, 5.2, 0.1), (-1.0, deck + 2.75, z1 + 0.02), (0.02, 0.02, 0.02))  # it stands open, and it's dark
    s.box((2.1, 5.1, 0.16), (-2.95, deck + 2.75, z1 + 0.85), (0.20, 0.155, 0.105), 0.08, turn=turn("y", 62))
    s.box((1.5, 1.5, 0.08), (1.7, deck + 5.1, z1 + 0.02), GLASS)
    # on the roof: a searchlight, a liferaft, an aerial
    s.lathe([(0.0, -0.5), (0.42, -0.42), (0.5, 0.35), (0.4, 0.42), (0.0, 0.36)], 10, STEEL, at=(1.9, deck + 7.95, -5.4), axis="z")
    s.tube([(1.9, deck + 7.0, -5.4), (1.9, deck + 7.6, -5.4)], 0.09, 5, IRON)
    s.lathe([(0.0, -1.5), (0.7, -1.4), (0.78, 0), (0.7, 1.4), (0.0, 1.5)], 10, (0.44, 0.40, 0.33), at=(-0.6, deck + 7.8, -2.0), axis="x")
    s.tube([(2.6, deck + 7, -1), (2.7, deck + 14.5, -1.1)], [0.07, 0.02], 4, STEEL)
    # mast, boom and what holds them up
    m0, m1 = (0, deck, 0.9), (0, 20.5, 1.7)
    s.tube([m0, m1], [0.36, 0.2], 7, (0.33, 0.24, 0.13), 0.08)
    s.tube([(0, 6.6, 1.35), (0, 12.6, 12.6)], [0.24, 0.17], 6, (0.33, 0.24, 0.13), 0.08)
    s.box((3.2, 0.2, 0.3), (0, 15.6, 1.45), TIMBER, 0.1)
    for a, b in (((0, 20, 1.7), (0, 6.7, -17.5)), ((0, 20, 1.7), (0, 12.7, 12.6)), ((0, 12.6, 12.6), (0, 6.4, 13.4)), ((-1.5, 15.7, 1.45), (-5.2, 3.6, 3.4)), ((1.5, 15.7, 1.45), (5.2, 3.6, 3.4)), ((-1.5, 15.7, 1.45), (-5.2, 3.5, -0.6)), ((1.5, 15.7, 1.45), (5.2, 3.5, -0.6))):
        s.tube([a, b], 0.045, 3, IRON, cap=False)
    s.box((0.5, 0.8, 0.4), (0, 6.2, 13.4), IRON)
    # the winch, and the hatch
    s.box((3.6, 0.3, 1.6), (0, deck + 0.15, 3.0), IRON)
    s.lathe([(0.62, -1.5), (0.62, -1.4), (0.34, -1.38), (0.34, 1.38), (0.62, 1.4), (0.62, 1.5)], 10, RUST, at=(0, deck + 1.0, 3.0), axis="x", jitter=0.1)
    s.lathe([(0.52, -1.1), (0.52, 1.1)], 10, ROPE, at=(0, deck + 1.0, 3.0), axis="x", jitter=0.2)
    for x in (-1.6, 1.6):
        s.box((0.18, 1.5, 0.9), (x, deck + 0.8, 3.0), IRON, taper=(1, 0.5))
    s.box((4.4, 0.8, 3.8), (0, deck + 0.4, 7.4), TIMBER, 0.1)
    s.box((4.7, 0.16, 4.1), (0, deck + 0.86, 7.4), (0.19, 0.20, 0.175), 0.06)
    # the gantry over the stern, and the net on its drum
    for g in (-1, 1):
        s.tube([(g * 4.0, 3.2, 14.6), (g * 3.4, 10.4, 15.6)], 0.24, 6, (0.33, 0.27, 0.10), 0.08)
        s.tube([(g * 4.1, 3.2, 11.4), (g * 3.5, 9.4, 15.4)], 0.16, 5, (0.33, 0.27, 0.10), 0.08)
        s.box((0.7, 1.1, 0.25), (g * 2.3, 9.6, 15.7), IRON)
    s.tube([(-3.9, 10.4, 15.6), (3.9, 10.4, 15.6)], 0.26, 6, (0.33, 0.27, 0.10), 0.08)
    r = s.rng
    s.lathe([(1.35, -2.6), (1.35, -2.45), (0.95, -2.4), (1.15, -1.2), (0.98, 0.1), (1.2, 1.1), (0.95, 2.4), (1.35, 2.45), (1.35, 2.6)], 12, (0.10, 0.17, 0.125), at=(0, deck + 1.75, 13.2), axis="x", jitter=0.3)
    for k in range(9):
        w = r.random() * 6.28
        s.lathe([(0.0, -0.22), (0.2, -0.1), (0.2, 0.1), (0.0, 0.22)], 6, (0.42, 0.20, 0.07), at=(-2 + 4 * r.random(), deck + 1.75 + 1.1 * math.cos(w), 13.2 + 1.1 * math.sin(w)), axis="x")
    for g in (-1, 1):
        s.box((0.24, 1.9, 1.3), (g * 2.75, deck + 0.95, 13.2), IRON, taper=(1, 0.4))
    # tyres over the side
    for g in (-1, 1):
        for z in (-3.5, 3.5, 9.5):
            ring = [(g * 5.95, 1.1 + 0.85 * math.cos(a), z + 0.85 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)]
            s.tube(ring, 0.3, 5, (0.04, 0.04, 0.04), cap=False)
    return s


def skiff(seed=62, paint=(0.13, 0.19, 0.155)):
    """Twelve studs of rowing boat, clinker built, with an oar left in it"""
    s = shape(seed)
    keel = lambda u: 0.12 + 0.75 * max(0, 1 - u / 0.22) ** 2
    sheer = lambda u: 1.75 + 0.8 * max(0, 1 - u / 0.4) ** 1.6 + 0.22 * max(0, (u - 0.7) / 0.3)
    rows = lines(12, 4.7, keel, sheer, 9, 5, rake=0.8, square=0.74, full=0.42)
    skin(s, rows, [TAR, paint, paint, paint, (0.36, 0.34, 0.27)], inside=(0.22, 0.175, 0.125), jitter=0.13)
    for g in (-1, 1):
        s.tube([(g * r[-1][0], r[-1][1], r[-1][2]) for r in rows], 0.1, 5, TIMBER, 0.1)
    a = rows[-1][-1]
    s.box((a[0] * 2, 0.16, 0.2), (0, a[1], a[2]), TIMBER, 0.1)
    s.tube([(0, r[0][1] - 0.05, r[0][2]) for r in rows], 0.1, 4, TAR)
    for z, w in ((-2.7, 3.2), (0.3, 4.0), (3.2, 3.6)):
        s.box((w, 0.12, 0.8), (0, 1.25, z), GREY, 0.12)
    for x in (-0.6, 0, 0.6):
        s.box((0.5, 0.07, 7.2), (x, 0.36, 0.4), GREY, 0.14)
    s.tube([(0.9, 1.42, -4.0), (0.45, 1.5, 3.1)], 0.075, 5, TIMBER, 0.1)
    s.box((0.5, 0.06, 1.9), (0.4, 1.5, 4.0), TIMBER, 0.1, turn=turn("y", -4))
    return s


def wreck():
    """What the sand's left of something bigger: a keel, and ribs"""
    s = shape(63)
    r = s.rng
    tone = lambda: tuple(np.array(WET) * (0.75 + 0.6 * r.random()))
    s.tube([(0, 0.1, -15), (0.1, 0.35, -7), (0, 0.4, 2), (-0.1, 0.2, 13)], [0.5, 0.62, 0.6, 0.35], 5, WET, 0.2, rough=0.1)
    s.tube([(0, 0.2, -14.6), (0, 4.2, -17.2), (0.1, 7.4, -18.6)], [0.5, 0.42, 0.2], 5, WET, 0.2, rough=0.12)
    for k in range(9):
        z = -11.6 + k * 2.75
        u = (z + 15) / 30
        w = 5.2 * (1 - (1 - min(1, u / 0.45)) ** 2) * (1 - 0.35 * max(0, (u - 0.7) / 0.3))
        for g in (-1, 1):
            if (k, g) in ((3, 1), (7, -1), (8, 1)):
                continue
            top = (2.4 + 4.0 * r.random()) * (0.6 if k > 5 else 1)
            pts, rad = [], []
            for j in range(6):
                t = j / 5
                pts.append((g * w * math.sin(min(1, t * 1.25) * math.pi / 2) ** 0.8 + r.normal() * 0.06, 0.15 + top * t ** 1.7, z + 0.25 * r.normal() * t))
                rad.append(0.33 * (1 - 0.55 * t))
            s.tube(pts, np.array(rad), 5, tone(), 0.25, rough=0.12)
    for g, y, a, b in ((-1, 1.1, 1, 6), (1, 0.8, 3.4, 7), (-1, 2.4, 2, 4.4)):
        pts = [(g * (4.9 - 0.25 * abs(k - 4)), y + 0.1 * r.normal(), -11.6 + k * 2.75) for k in np.arange(a, b + 0.1, 1.0)]
        for p, q in zip(pts, pts[1:]):
            p, q = np.array(p), np.array(q)
            d = q - p
            s.box((0.16, 0.72, float(np.linalg.norm(d))), (p + q) / 2, tone(), 0.2, turn=turn("y", math.degrees(math.atan2(d[0], d[2]))))
    return s


def pot(s, tone=TIMBER, tidy=True):
    """A lobster pot: a slatted floor, three bent hoops, laths over them, a net end"""
    r = s.rng
    for k in range(4):
        s.box((2.9, 0.09, 0.3), (0, 0.06, -0.72 + k * 0.48), tone, 0.2)
    for x in (-1.35, 0, 1.35):
        s.box((0.16, 0.14, 1.9), (x, 0.12, 0), tone, 0.2)
        s.tube([(x, 0.15 + 1.45 * math.sin(a), -0.88 * math.cos(a)) for a in np.linspace(0, math.pi, 7)], 0.075, 4, tone, 0.2, cap=False)
    for a in (0.35, 0.8, 1.25, 1.9, 2.35, 2.8):
        if tidy or r.random() < 0.85:
            s.box((2.9, 0.07, 0.24), (0, 0.17 + 1.5 * math.sin(a), -0.93 * math.cos(a)), tone, 0.25, turn=turn("x", math.degrees(a) - 90))
    for x in (-1.36, 1.36):  # knotted twine
        for a in np.linspace(0.3, math.pi - 0.3, 5):
            s.tube([(x, 0.15, 0), (x, 0.15 + 1.38 * math.sin(a), -0.82 * math.cos(a))], 0.025, 3, (0.13, 0.20, 0.16), cap=False)
        s.tube([(x, 0.15 + 0.75 * math.sin(a), -0.45 * math.cos(a)) for a in np.linspace(0, math.pi, 6)], 0.025, 3, (0.13, 0.20, 0.16), cap=False)


def creel():
    s = shape(64)
    pot(s)
    r = s.rng
    s.tube([(-0.5 + 0.5 * math.cos(k * 0.9), 1.68 + 0.02 * k, 0.1 + 0.5 * math.sin(k * 0.9)) for k in range(15)], 0.055, 4, ROPE, 0.1)
    s.lathe([(0.0, -0.3), (0.24, -0.16), (0.24, 0.16), (0.0, 0.3)], 7, (0.46, 0.21, 0.06), at=(0.7, 1.85, 0.0), axis="x")
    return s


def creels():
    """Seven of them, stacked the way they'd been stacked for forty years"""
    s = shape(65)
    r = s.rng
    for x, y, a in ((-1.6, 0, 2), (1.5, 0, -3), (4.6, 0, 1), (-0.1, 1.62, -2), (3.0, 1.62, 4), (1.3, 3.24, 3)):
        c = tuple(np.array(TIMBER if r.random() < 0.6 else GREY) * (0.8 + 0.4 * r.random()))
        moved(s, lambda q: pot(q, c, False), (x - 1.5, y, 0.15 * r.normal()), turn("y", a))
    moved(s, lambda q: pot(q, GREY, False), (4.7, 0.9, 0.5), turn("z", -61) @ turn("y", 12))
    return s


def nets(seed, tone, floats):
    """A heap of net with its corks still on"""
    s = shape(seed)
    r = s.rng
    n, rings = 16, 6
    ph = r.random(6) * 6.28
    high = lambda a, u: (1 - u ** 1.7) * (2.1 + 0.35 * math.sin(2 * a + ph[0]) + 0.3 * math.sin(3 * a + ph[1])) + 0.16 * math.sin(7 * a + 5 * u + ph[2])
    wide = lambda a: 3.0 + 0.45 * math.sin(2 * a + ph[3]) + 0.35 * math.sin(5 * a + ph[4])
    at = lambda a, u: np.array([wide(a) * u * math.cos(a), max(0.0, high(a, u)), wide(a) * 0.72 * u * math.sin(a)])
    v = [at(0, 0)]
    for j in range(1, rings + 1):
        for k in range(n):
            p = at(2 * math.pi * k / n, j / rings)
            v.append(p * (1 + 0.05 * r.normal(), 1 + 0.08 * r.normal() if j < rings else 0, 1 + 0.05 * r.normal()))
    f = [[0, 1 + (k + 1) % n, 1 + k] for k in range(n)]
    f += [[1 + (j - 1) * n + k, 1 + (j - 1) * n + (k + 1) % n, 1 + j * n + (k + 1) % n, 1 + j * n + k] for j in range(1, rings) for k in range(n)]
    s.add(v, f, tone, 0.45)
    for k in range(9):  # folds of it
        a, u = r.random() * 6.28, 0.15 + 0.3 * r.random()
        pts = [at(a + 0.5 * i * (0.4 if k % 2 else -0.4), u + 0.15 * i) + (0, 0.1, 0) for i in range(5)]
        s.tube(pts, [0.12, 0.2, 0.18, 0.2, 0.1], 4, tuple(np.array(tone) * (0.7 + 0.7 * r.random())), 0.3, rough=0.2)
    line = [at(0.5 + 0.55 * k, 0.4 + 0.045 * k) + (0, 0.16, 0) for k in range(11)]
    s.tube(line, 0.05, 4, ROPE, cap=False)
    for p in line[:: 1]:
        s.lathe([(0.0, -0.26), (0.2, -0.16), (0.2, 0.16), (0.0, 0.26)], 6, floats, at=tuple(p + (0, 0.05, 0)), axis="x", jitter=0.15)
    return s


def kelp(seed, wide_, high_):
    """A bank of weed the tide's left. Low, dark, wet, and about the size of a person"""
    s = shape(seed)
    r = s.rng
    n, rings = 14, 5
    ph = r.random(5) * 6.28
    up = lambda a, u: high_ * (1 - u ** 1.5) * (1 + 0.22 * math.sin(2 * a + ph[0]) + 0.14 * math.sin(5 * a + ph[1]))
    out = lambda a: wide_ * (1 + 0.2 * math.sin(2 * a + ph[2]) + 0.1 * math.sin(3 * a + ph[3]))
    at = lambda a, u: np.array([out(a) * u * math.cos(a), max(-0.05, up(a, u)), 0.62 * out(a) * u * math.sin(a)])
    v = [at(0, 0)] + [at(2 * math.pi * k / n, j / rings) + r.normal(size=3) * 0.05 for j in range(1, rings + 1) for k in range(n)]
    f = [[0, 1 + (k + 1) % n, 1 + k] for k in range(n)] + [[1 + (j - 1) * n + k, 1 + (j - 1) * n + (k + 1) % n, 1 + j * n + (k + 1) % n, 1 + j * n + k] for j in range(1, rings) for k in range(n)]
    s.add(v, f, WEED[0], 0.4)
    for k in range(34):  # straps of it lying every way
        a, u, g = r.random() * 6.28, r.random() * 0.55, r.normal() * 0.35
        w, L = 0.12 + 0.2 * r.random(), 0.28 + 0.35 * r.random()
        spine = [at(a + g * i * 0.5, min(1.35, u + L * i / 3)) + (0, 0.07 + 0.12 * math.sin(i * 1.9 + k), 0) for i in range(5)]
        spine = [p if p[1] > 0.03 else np.array([p[0], 0.03, p[2]]) for p in spine]
        side = np.array([-math.sin(a), 0.12, math.cos(a)])
        q = [p + side * w * e * (1 if 0 < i < 4 else 0.45) for i, p in enumerate(spine) for e in (-1, 1)]
        c = WEED[int(r.random() * 4)]
        s.two(q, [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(4)], c, tuple(np.array(c) * 0.6), 0.3)
    return s


def bollard():
    s = shape(70)
    s.lathe([(0.95, 0), (0.95, 0.12), (0.62, 0.2), (0.5, 0.6), (0.48, 1.3), (0.62, 1.55), (0.72, 1.75), (0.66, 1.95), (0.3, 2.06), (0, 2.08)], 12, IRON, jitter=0.1)
    s.tube([(-1.05, 1.42, 0), (1.05, 1.42, 0)], [0.13, 0.13], 6, IRON)
    s.tube([(0.62 * math.cos(a), 0.5 + 0.035 * a, 0.62 * math.sin(a)) for a in np.linspace(0, 6.28 * 2.6, 26)], 0.1, 5, ROPE, 0.12)
    return s


def coil():
    s = shape(71)
    r = s.rng
    pts = [((0.95 - 0.015 * k + 0.05 * r.normal()) * math.cos(k * 0.52), 0.12 + 0.012 * k, (0.95 - 0.015 * k + 0.05 * r.normal()) * math.sin(k * 0.52)) for k in range(46)]
    s.tube(pts, 0.11, 5, ROPE, 0.16)
    s.tube([(0.9, 0.1, -0.1), (1.5, 0.09, 0.3), (1.9, 0.09, 1.0), (1.6, 0.09, 1.6)], 0.1, 5, ROPE, 0.16)
    return s


def anchor():
    s = shape(72)
    s.tube([(0, 0.35, -2.6), (0, 0.5, 2.6)], [0.2, 0.15], 6, RUST, 0.15)
    s.tube([(-1.5, 0.5, 2.0), (1.5, 0.42, 2.1)], 0.11, 6, RUST, 0.15)
    arc = [(1.9 * math.sin(a), 0.42 - 0.1 * abs(math.sin(a)), -2.6 + 1.5 * (1 - math.cos(a))) for a in np.linspace(-1.15, 1.15, 9)]
    s.tube(arc, [0.12, 0.16, 0.2, 0.22, 0.24, 0.22, 0.2, 0.16, 0.12], 6, RUST, 0.15)
    for g in (-1, 1):
        s.box((0.75, 0.12, 0.95), (g * 1.72, 0.36, -1.72), RUST, 0.15, taper=(1, 1), turn=turn("y", g * 38))
    ring = [(0.3 * math.cos(a), 0.5, 2.85 + 0.3 * math.sin(a)) for a in np.linspace(0, 6.28, 9)]
    s.tube(ring, 0.06, 5, RUST, cap=False)
    return s


def crane():
    """The quay's hand crane: a post, a cage of gears, a jib that hasn't swung in years"""
    s = shape(73)
    green = (0.10, 0.145, 0.115)
    s.lathe([(1.9, 0), (1.9, 0.5), (1.3, 0.7), (1.0, 1.5), (0.9, 3.0), (0, 3.0)], 12, (0.27, 0.265, 0.25), jitter=0.06)
    s.lathe([(0.0, 3.0), (1.15, 3.0), (1.15, 3.3), (0.35, 3.35), (0.3, 9.6), (0.0, 9.6)], 10, green, jitter=0.08)
    for g in (-1, 1):
        s.box((0.18, 5.4, 1.9), (g * 0.75, 6.0, 0.35), green, 0.08, taper=(1, 0.3))
        s.tube([(g * 0.7, 4.0, -0.5), (g * 0.24, 13.2, -10.6)], [0.2, 0.13], 5, green, 0.08)
    for k in range(1, 6):
        u = k / 6
        s.tube([(-0.7 + 0.46 * u, 4 + 9.2 * u, -0.5 - 10.1 * u), (0.7 - 0.46 * u, 4 + 9.2 * u, -0.5 - 10.1 * u)], 0.07, 4, green)
    s.tube([(0, 9.5, 0), (0, 13.2, -10.5)], 0.07, 4, IRON, cap=False)
    s.lathe([(0.0, -0.16), (0.55, -0.16), (0.42, 0), (0.55, 0.16), (0.0, 0.16)], 10, IRON, at=(0, 13.3, -10.7), axis="x")
    s.tube([(0, 13.3, -11.2), (0, 7.2, -11.2)], 0.05, 4, IRON, cap=False)
    s.box((0.5, 0.75, 0.35), (0, 6.9, -11.2), RUST)
    s.tube([(0, 6.6, -11.2), (0, 6.1, -11.2), (0.25, 5.75, -11.2), (0.1, 5.45, -11.2), (-0.2, 5.6, -11.2)], 0.1, 5, RUST)
    s.lathe([(0.62, -0.62), (0.62, -0.5), (0.4, -0.5), (0.4, 0.5), (0.62, 0.5), (0.62, 0.62)], 10, ROPE, at=(0, 5.2, 0.9), axis="x", jitter=0.15)
    s.lathe([(0.0, 0.92), (1.15, 0.92), (1.15, 1.06), (0.0, 1.06)], 16, RUST, at=(0, 5.2, 0.9), axis="x", jitter=0.1)
    s.lathe([(0.0, 0.92), (0.45, 0.92), (0.45, 1.06), (0.0, 1.06)], 10, RUST, at=(0, 6.65, 0.55), axis="x", jitter=0.1)
    s.tube([(-1.1, 6.65, 0.55), (1.5, 6.65, 0.55), (1.5, 5.6, 0.9), (2.1, 5.6, 0.9)], 0.09, 5, IRON)
    s.box((1.5, 1.3, 1.1), (0, 4.0, 1.75), (0.14, 0.13, 0.125), 0.08)
    return s


def winch():
    """What drags the boats up the slip"""
    s = shape(74)
    s.box((4.6, 0.35, 0.5), (0, 0.18, -1.2), TIMBER, 0.12)
    s.box((4.6, 0.35, 0.5), (0, 0.18, 1.2), TIMBER, 0.12)
    for x in (-1.75, 1.75):
        s.box((0.24, 2.6, 2.4), (x, 1.6, 0), IRON, 0.08, taper=(1, 0.35))
    s.lathe([(1.05, -1.6), (1.05, -1.48), (0.5, -1.46), (0.5, 1.46), (1.05, 1.48), (1.05, 1.6)], 12, RUST, at=(0, 2.0, 0), axis="x", jitter=0.12)
    s.lathe([(0.78, -1.4), (0.84, -0.5), (0.76, 0.3), (0.82, 1.4)], 12, IRON, at=(0, 2.0, 0), axis="x", jitter=0.35)
    s.lathe([(0.0, 1.9), (1.5, 1.9), (1.5, 2.06), (0.0, 2.06)], 18, RUST, at=(0, 2.0, 0), axis="x", jitter=0.12)
    s.lathe([(0.0, 1.9), (0.5, 1.9), (0.5, 2.06), (0.0, 2.06)], 10, IRON, at=(0, 2.9, -1.45), axis="x")
    s.tube([(-1.9, 2.9, -1.45), (2.4, 2.9, -1.45), (2.4, 4.1, -1.45), (3.0, 4.1, -1.45)], 0.1, 6, IRON)
    s.tube([(-0.6, 1.3, -0.3), (-0.6, 0.6, -2.2), (-0.5, 0.12, -5.0)], 0.09, 5, IRON)
    return s


def lighthouse():
    """Gannet Point. White, a red band, and the lamp out"""
    s = shape(75)
    n = 20
    r = lambda y: 5.0 - 1.75 * (y / 27) ** 0.75
    band = lambda a, b, c, k=4: s.lathe([(r(a + (b - a) * i / k), a + (b - a) * i / k) for i in range(k + 1)], n, c, jitter=0.035)
    s.lathe([(6.2, 0), (6.2, 0.9), (5.5, 1.1), (5.05, 1.1)], n, (0.27, 0.27, 0.26), jitter=0.08)
    band(1.1, 11, WHITE, 5)
    band(11, 18.5, PAINTRED, 4)
    band(18.5, 26.2, WHITE, 4)
    s.lathe([(r(26.2), 26.2), (4.3, 27.2), (4.9, 27.3), (4.9, 27.7), (0, 27.7)], n, (0.24, 0.24, 0.235), jitter=0.05)
    for k in range(10):
        a = 2 * math.pi * k / 10
        s.tube([(4.7 * math.cos(a), 27.7, 4.7 * math.sin(a)), (4.7 * math.cos(a), 30.0, 4.7 * math.sin(a))], 0.07, 4, IRON)
    for y in (28.8, 30.0):
        s.tube([(4.7 * math.cos(a), y, 4.7 * math.sin(a)) for a in np.linspace(0, 6.2832, 21)], 0.06, 4, IRON, cap=False)
    s.lathe([(2.5, 27.7), (2.5, 28.9), (2.3, 28.9), (2.3, 32.4)], 10, (0.25, 0.25, 0.24))
    s.lathe([(2.36, 28.95), (2.36, 32.3)], 10, GLASS)
    for k in range(10):
        a = 2 * math.pi * k / 10
        s.tube([(2.42 * math.cos(a), 28.9, 2.42 * math.sin(a)), (2.42 * math.cos(a), 32.4, 2.42 * math.sin(a))], 0.09, 4, (0.25, 0.25, 0.24))
    s.lathe([(2.95, 32.3), (2.95, 32.5), (1.4, 34.0), (0.45, 34.5), (0.5, 35.1), (0.2, 35.5), (0, 35.5)], 10, PAINTRED, jitter=0.06)
    s.tube([(0, 35.4, 0), (0, 38.4, 0)], [0.07, 0.02], 4, IRON)
    # a door, and a window every half turn of the stairs
    s.box((3.4, 6.6, 1.2), (0, 4.4, -4.95), (0.27, 0.27, 0.26), 0.05)
    s.box((2.4, 5.5, 0.2), (0, 3.85, -5.6), (0.085, 0.12, 0.10), 0.05)
    s.box((0.1, 5.4, 0.06), (0, 3.85, -5.72), (0.05, 0.05, 0.05))
    s.box((3.8, 0.4, 2.2), (0, 0.95, -6.4), (0.27, 0.27, 0.26), 0.05)
    for y, a in ((10.0, 20), (15.5, 200), (21.0, 330)):
        w = math.radians(a)
        q = r(y) + 0.02
        d = np.array([math.sin(w), 0, -math.cos(w)])
        s.box((1.3, 2.0, 0.5), d * (q - 0.1) + (0, y, 0), (0.27, 0.27, 0.26), 0.05, turn=turn("y", -a))
        s.box((0.8, 1.5, 0.2), d * (q + 0.1) + (0, y, 0), GLASS, turn=turn("y", -a))
    return s


def horn(s, k):
    s.lathe([(2.2 * k, -4.2 * k), (2.05 * k, -4.0 * k), (1.15 * k, -2.6 * k), (0.62 * k, -0.9 * k), (0.42 * k, 1.2 * k), (0.42 * k, 2.6 * k), (0.0, 2.6 * k)], 16, PAINTRED, axis="z", jitter=0.08)
    s.lathe([(0.0, -0.9 * k), (0.55 * k, -0.95 * k), (1.05 * k, -2.6 * k), (1.95 * k, -4.0 * k), (2.2 * k, -4.2 * k)], 16, (0.03, 0.03, 0.03), axis="z")


def foghorn():
    """Two trumpets on a stand, one for each note"""
    s = shape(76)
    moved(s, lambda q: horn(q, 1.0), (-1.7, 3.6, 0))
    moved(s, lambda q: horn(q, 0.72), (1.9, 3.5, 0.4))
    s.box((6.4, 0.4, 3.0), (0, 0.2, 0.6), IRON, 0.05)
    for x in (-1.7, 1.9):
        s.box((0.4, 3.0, 2.4), (x, 1.8, 0.8), IRON, 0.05, taper=(1, 0.5))
        s.tube([(x, 3.55, 2.2), (x, 3.55, 3.2), (x, 0.4, 3.4)], 0.26, 7, RUST, 0.1)
    s.tube([(-1.7, 0.7, 3.4), (1.9, 0.7, 3.4)], 0.26, 7, RUST, 0.1)
    return s


def line():
    """A length of the packing line: a belt at the height of your hands, a gutter, a rail for the knives"""
    s = shape(77)
    r = s.rng
    steel = (0.36, 0.37, 0.36)
    for x in (-5.6, 0, 5.6):
        for z in (-1.15, 1.15):
            s.box((0.26, 3.0, 0.26), (x, 1.5, z), steel, 0.1)
        s.box((0.2, 0.2, 2.3), (x, 0.8, 0), steel, 0.1)
    for z in (-1.4, 1.4):
        s.box((12.4, 0.5, 0.12), (0, 3.1, z), steel, 0.06)
    s.box((12.2, 0.12, 2.0), (0, 3.18, 0), (0.05, 0.05, 0.05), 0.15)
    s.box((12.2, 0.1, 1.9), (0, 2.5, 0), (0.05, 0.05, 0.05), 0.15)
    for x in (-6.1, 6.1):
        s.lathe([(0.0, -1.0), (0.37, -1.0), (0.37, 1.0), (0.0, 1.0)], 10, STEEL, at=(x, 2.85, 0), axis="z")
    for g in (-1, 1):  # boards to stand at, and to cut on
        s.box((12.2, 0.14, 1.1), (0, 3.36, g * 1.95), GREY, 0.12)
        for x in (-4.6, 0, 4.6):
            s.box((0.14, 0.5, 0.9), (x, 3.05, g * 1.8), steel)
    x = -5.4
    while x < 5.5:
        x += 0.42 + 0.7 * r.random()
        z = 1.3 * (r.random() - 0.5)
        if r.random() < 0.8:
            s.lathe([(0.24, 0), (0.24, 0.42), (0.2, 0.42), (0.2, 0.3), (0, 0.3)], 8, (0.36, 0.35, 0.32), at=(x, 3.24, z), jitter=0.1)
        else:
            s.lathe([(0.24, -0.24), (0.24, 0.2), (0, 0.2)], 8, (0.36, 0.35, 0.32), at=(x, 3.48, z), axis="x", jitter=0.1)
    s.box((0.6, 1.2, 0.6), (5.9, 2.2, -1.75), (0.10, 0.17, 0.25), 0.06)
    s.box((0.2, 0.2, 0.1), (5.9, 2.5, -2.08), PAINTRED)
    return s


def tins():
    """A pallet of them that never went out"""
    s = shape(78)
    r = s.rng
    for z in (-1.4, 0, 1.4):
        s.box((3.7, 0.3, 0.3), (0, 0.16, z), GREY, 0.15)
    for k in range(6):
        s.box((0.5, 0.1, 3.6), (-1.6 + k * 0.64, 0.36, 0), GREY, 0.2)
    n = 5
    for i in range(n):
        for k in range(n):
            tall = 5 if (i + k) % 7 else 4
            if i == 4 and k in (0, 1):
                tall = 2 - k
            for t in range(tall - 1 if 0 < i < n - 1 and 0 < k < n - 1 else 0, tall):  # (nobody sees the ones in the middle)
                c = (0.40, 0.385, 0.33) if (i * 3 + k * 5 + t) % 4 else (0.30, 0.09, 0.06)
                j = r.normal(size=2) * 0.015
                y = 0.41 + t * 0.62
                last = t == tall - 1
                s.lathe([(0.33, y), (0.33, y + 0.6)] + ([(0.28, y + 0.57), (0, y + 0.57)] if last else []), 6, c, at=(-1.4 + i * 0.7 + j[0], 0, -1.4 + k * 0.7 + j[1]), jitter=0.06)
    return s


def timeclock():
    """The clock they all punched, and the cards: IN on the left, OUT on the right. Nobody's OUT"""
    s = shape(79)
    r = s.rng
    s.box((1.6, 2.9, 0.9), (0, 0, 0), (0.14, 0.17, 0.155), 0.05)
    s.box((1.3, 1.3, 0.1), (0, 0.65, -0.48), (0.05, 0.05, 0.05))
    s.lathe([(0.0, -0.09), (0.55, -0.06), (0.6, 0.0)], 16, (0.52, 0.50, 0.42), at=(0, 0.65, -0.52), axis="z")
    s.box((0.05, 0.46, 0.02), (0.02, 0.83, -0.63), (0.02, 0.02, 0.02), turn=turn("z", -8))
    s.box((0.06, 0.32, 0.02), (-0.13, 0.6, -0.63), (0.02, 0.02, 0.02), turn=turn("z", 112))
    bright = (0.36, 0.35, 0.33)
    s.box((0.8, 0.16, 0.3), (0, -0.42, -0.5), bright)
    s.box((0.6, 0.05, 0.32), (0, -0.42, -0.52), (0.01, 0.01, 0.01))
    s.tube([(0.8, -0.7, -0.2), (1.15, -0.6, -0.5), (1.15, -0.1, -0.7)], 0.07, 5, bright)
    for side in (-1, 1):
        x0 = side * 2.75
        s.box((3.1, 4.4, 0.16), (x0, 0, 0.36), TIMBER, 0.06)
        for row in range(4):
            y = 1.55 - row * 1.06
            s.box((3.0, 0.5, 0.1), (x0, y - 0.35, 0.1), (0.19, 0.14, 0.095), 0.08)
            for k in range(6):
                x = x0 - 1.25 + k * 0.5
                if side < 0 or (row, k) == (3, 4):
                    if side < 0 and (row, k) == (2, 1):
                        continue
                    s.box((0.4, 0.95, 0.03), (x + 0.02 * r.normal(), y + 0.02 + 0.05 * r.normal(), 0.2), (0.50, 0.46, 0.35), 0.12, turn=turn("z", 2.5 * r.normal()))
    return s


def oilskins():
    """A rail of them, still wet-looking"""
    s = shape(80)
    r = s.rng
    s.box((7.4, 0.5, 0.16), (0, 0, 0.1), TIMBER, 0.08)
    for k in range(5):
        x = -2.9 + k * 1.45
        s.tube([(x, 0.02, 0), (x, -0.02, -0.4), (x, 0.12, -0.5)], 0.06, 4, IRON)
        if k == 3:
            continue
        c = [(0.44, 0.33, 0.06), (0.40, 0.29, 0.05), (0.12, 0.16, 0.13), (0, 0, 0), (0.45, 0.35, 0.08)][k]
        n = 7
        top = [(x + 0.62 * math.cos(a) * (1 if abs(math.cos(a)) > 0.3 else 0.9), -0.25 - 0.2 * abs(math.cos(a)), -0.28 - 0.2 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
        low = [(x + (0.72 + 0.1 * r.normal()) * math.cos(a), -3.5 - 0.3 * r.random(), -0.28 - (0.32 + 0.12 * r.random()) * math.sin(a)) for a in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
        s.two(top + low, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], c, tuple(np.array(c) * 0.45), 0.12)
        s.add(top, [list(range(n))], c)
        for g in (-1, 1):
            s.tube([(x + g * 0.55, -0.45, -0.28), (x + g * 0.78, -1.5, -0.32), (x + g * 0.72, -2.6, -0.42)], [0.26, 0.22, 0.24], 6, c, 0.1)
    return s


def retort():
    """The pressure cooker they did the tins in: a boiler on its side with a door you could walk through"""
    s = shape(81)
    grey = (0.20, 0.215, 0.21)
    s.lathe([(0.0, -3.6), (2.3, -3.6), (2.45, -3.4), (2.45, -3.1), (2.3, -3.1), (2.3, 3.4), (1.9, 3.9), (0.9, 4.2), (0, 4.25)], 18, grey, at=(0, 3.0, 0), axis="z", jitter=0.06)
    s.lathe([(0.0, -4.0), (1.5, -3.9), (2.35, -3.6)], 18, RUST, at=(0, 3.0, 0), axis="z", jitter=0.1)
    for k in range(10):
        a = 2 * math.pi * k / 10
        s.box((0.3, 0.5, 0.5), (2.4 * math.cos(a), 3 + 2.4 * math.sin(a), -3.5), IRON, turn=turn("z", math.degrees(a)))
    s.tube([(0, 3, -4.0), (0, 3, -4.6)], 0.14, 6, IRON)
    s.tube([(0.75 * math.cos(a), 3 + 0.75 * math.sin(a), -4.55) for a in np.linspace(0, 6.2832, 13)], 0.09, 5, PAINTRED, cap=False)
    for a in (0.4, 1.97, 3.54, 5.11):
        s.tube([(0, 3, -4.55), (0.75 * math.cos(a), 3 + 0.75 * math.sin(a), -4.55)], 0.06, 4, PAINTRED)
    for z in (-2.2, 2.2):
        s.box((3.4, 1.3, 0.6), (0, 0.65, z), (0.27, 0.265, 0.25), 0.06, taper=(0.75, 1))
    s.tube([(0.6, 5.2, 0.6), (0.6, 6.9, 0.6), (0.6, 7.3, 1.0), (0.6, 7.3, 4.2)], 0.22, 7, RUST, 0.1)
    s.tube([(-0.7, 5.2, -1.2), (-0.7, 6.3, -1.2)], 0.12, 6, IRON)
    s.lathe([(0.0, -0.1), (0.42, -0.1), (0.42, 0.08), (0, 0.08)], 12, (0.45, 0.44, 0.38), at=(-0.7, 6.6, -1.25), axis="z")
    return s


def bunks():
    s = shape(82)
    r = s.rng
    for x in (-1.75, 1.75):
        for z in (-3.6, 3.6):
            s.box((0.3, 6.4, 0.3), (x, 3.2, z), TIMBER, 0.12)
    for y in (1.5, 4.4):
        for x in (-1.75, 1.75):
            s.box((0.16, 0.6, 7.2), (x, y, 0), TIMBER, 0.12)
        for z in (-3.6, 3.6):
            s.box((3.5, 0.6, 0.16), (0, y, z), TIMBER, 0.12)
        s.box((3.2, 0.5, 6.9), (0, y + 0.25, 0), (0.33, 0.31, 0.265), 0.08)
        s.box((2.3, 0.4, 1.2), (0.1, y + 0.62, 2.7), (0.42, 0.40, 0.345), 0.08)
    n = 6  # one blanket's been thrown back, the other's dragging on the floor
    for y, off, c in ((1.5, 0.0, (0.16, 0.155, 0.14)), (4.4, 0.9, (0.19, 0.085, 0.065))):
        v = []
        for i in range(n):
            u = i / (n - 1)
            for q in (-3.3, 0.9 + 0.3 * math.sin(i * 1.7)):
                x = -1.5 + 3.4 * u + off
                over = max(0, x - 1.6)
                v.append((min(x, 1.75 + 0.12 * over), y + 0.6 + 0.1 * r.random() - over * 1.4, q))
        s.two(v, [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(n - 1)], c, tuple(np.array(c) * 0.6), 0.1)
    for y in (0.8, 2.2, 3.6):
        s.box((1.2, 0.14, 0.14), (1.2, y, -3.78), TIMBER, 0.1)
    return s


def gull(s, folded=True):
    white, back, tip, bill = (0.56, 0.56, 0.545), (0.27, 0.285, 0.30), (0.04, 0.04, 0.045), (0.50, 0.36, 0.07)
    s.tube([(0, 0.62, 0.95), (0, 0.62, 0.5), (0, 0.64, 0), (0, 0.76, -0.42), (0, 1.0, -0.6), (0, 1.12, -0.72), (0, 1.1, -0.92)], [0.05, 0.2, 0.31, 0.25, 0.155, 0.165, 0.06], 7, white, 0.03)
    s.tube([(0, 1.09, -0.88), (0, 1.07, -1.08), (0, 1.0, -1.18)], [0.055, 0.045, 0.015], 5, bill)
    for g in (-1, 1):
        s.box((0.03, 0.05, 0.05), (g * 0.15, 1.16, -0.78), (0.02, 0.02, 0.02))
        if folded:
            s.tube([(g * 0.24, 0.8, -0.3), (g * 0.3, 0.74, 0.25), (g * 0.16, 0.68, 0.8)], [0.11, 0.17, 0.09], 5, back, 0.04)
            s.tube([(g * 0.15, 0.68, 0.75), (g * 0.05, 0.66, 1.3)], [0.08, 0.02], 4, tip)
            s.tube([(g * 0.12, 0.42, 0.05), (g * 0.12, 0.02, 0.0)], 0.028, 4, bill)
            s.box((0.22, 0.03, 0.26), (g * 0.12, 0.015, -0.08), bill, taper=(0.9, 0.9))


def gull_sat():
    s = shape(83)
    gull(s)
    return s


def gull_up():
    """Wings out, for the ones overhead. Its middle's at the middle"""
    s = shape(84)
    moved(s, lambda q: gull(q, False), (0, -0.7, 0))
    back, tip = (0.27, 0.285, 0.30), (0.04, 0.04, 0.045)
    for g in (-1, 1):
        a = [(g * 0.15, 0.06, -0.35), (g * 0.15, 0.02, 0.25), (g * 1.35, 0.5, -0.5), (g * 1.35, 0.42, 0.1), (g * 2.5, 0.42, 0.05), (g * 2.45, 0.36, 0.35), (g * 3.3, 0.24, 0.55)]
        f = [[0, 1, 3, 2], [2, 3, 5, 4]]
        s.two(a, f if g > 0 else [q[::-1] for q in f], back, (0.52, 0.52, 0.50))
        s.two(a, [[4, 5, 6] if g > 0 else [6, 5, 4]], tip, tip)
    return s


def ice():
    """What's left of the block ice, under sacking"""
    s = shape(85)
    r = s.rng
    for x, y, z, k in ((-1.7, 0, 0, 1), (0.1, 0, 0.1, 1), (1.9, 0, -0.1, 0.9), (-0.8, 1.15, 0, 0.95), (1.0, 1.15, 0.05, 0.85), (0, 2.2, 0, 0.7)):
        s.box((1.7 * k, 1.1, 3.4 * k), (x, y + 0.55, z), (0.42, 0.47, 0.49), 0.1, taper=(0.93, 0.95), turn=turn("y", 4 * r.normal()))
    return s


def floats():
    """Net floats on a rope, hung up in a bunch"""
    s = shape(86)
    r = s.rng
    s.tube([(0, 0, 0), (0.05, -1.3, -0.1), (0, -2.6, 0)], 0.05, 4, ROPE)
    for k in range(9):
        a, y = k * 2.4, -0.5 - 0.27 * k
        q = 0.34 + 0.12 * r.random()
        c = [(0.46, 0.20, 0.06), (0.46, 0.45, 0.40), (0.10, 0.20, 0.17)][k % 3]
        s.lathe([(0, -q), (q * 0.7, -q * 0.7), (q, 0), (q * 0.7, q * 0.7), (0, q)], 8, c, at=(0.42 * math.cos(a), y, 0.42 * math.sin(a) - 0.1), jitter=0.05)
    return s


def boathook():
    """Six foot of ash with an iron on the end of it: a point to push off with, and a crook to pull in with. Ringed every
    foot, for finding out how much water there is"""
    s = shape(91)
    ash, worn, iron = (0.33, 0.235, 0.13), (0.24, 0.17, 0.10), (0.135, 0.105, 0.085)
    ys = [0, 0.10, 0.9, 0.96, 1.9, 1.96, 2.9, 2.96, 3.9, 3.96, 4.55, 4.95, 5.36]
    for a, b in zip(ys, ys[1:]):
        ring = b - a < 0.08
        tone = (0.045, 0.04, 0.035) if ring else worn if a < 1.0 or 1.9 < a < 2.9 else (0.30, 0.055, 0.035) if a > 4.5 and b < 5 else ash
        r = 0.066 if ring else 0.064
        s.tube([(0.012 * math.sin(a), a, 0), (0.012 * math.sin(b), b, 0)], r, 8, tone, 0.06, cap=a == 0)
    s.lathe([(0.082, 5.2), (0.088, 5.24), (0.078, 5.55), (0.062, 5.74), (0.05, 5.78)], 8, iron, jitter=0.1)
    s.tube([(0, 5.72, 0), (0, 6.0, 0.01), (0, 6.27, 0.0)], [0.052, 0.042, 0.012], 6, iron, 0.1)
    s.tube([(0, 5.66, -0.02), (0, 5.85, -0.10), (0, 5.95, -0.23), (0, 5.90, -0.36), (0, 5.74, -0.43), (0, 5.60, -0.42)], [0.05, 0.046, 0.042, 0.038, 0.03, 0.012], 6, iron, 0.1)
    return s


def flare():
    """A red hand flare, with the cap still on it"""
    s = shape(92)
    red, card, cap = (0.40, 0.035, 0.022), (0.46, 0.41, 0.30), (0.05, 0.045, 0.04)
    for a, b, tone in ((0, 0.05, card), (0.05, 0.34, red), (0.34, 0.37, card), (0.37, 0.50, (0.09, 0.08, 0.07)), (0.50, 0.53, card), (0.53, 0.84, red)):
        s.tube([(0, a, 0), (0, b, 0)], 0.072, 9, tone, 0.05, cap=a == 0)
    s.lathe([(0.072, 0.84), (0.086, 0.845), (0.086, 0.99), (0.076, 1.0), (0, 1.0)], 9, cap, jitter=0.05)
    return s


COAST = {
    "boathook": (boathook, dict(px=256, grime=0.8, weld=False)), "flare": (flare, dict(px=64, grime=0.4, weld=False)),
    "trawler": (trawler, dict(px=1024, weld=False)), "skiff": (skiff, dict(px=512, weld=False)), "skiff2": (lambda: skiff(67, (0.24, 0.085, 0.06)), dict(px=512, weld=False)), "wreck": (wreck, dict(px=512, grime=1.2)),
    "creel": (creel, dict(px=256)), "creels": (creels, dict(px=512)), "net1": (lambda: nets(66, (0.10, 0.17, 0.125), (0.42, 0.20, 0.07)), dict(px=256, grime=1.3)), "net2": (lambda: nets(68, (0.24, 0.12, 0.05), (0.46, 0.45, 0.40)), dict(px=256, grime=1.3)),
    "kelp1": (lambda: kelp(87, 2.7, 0.95), dict(px=256, grime=1.2, weld=False, sharp=180)), "kelp2": (lambda: kelp(88, 1.9, 0.6), dict(px=256, grime=1.2, weld=False, sharp=180)), "bollard": (bollard, dict(px=256)), "coil": (coil, dict(px=128)), "anchor": (anchor, dict(px=256)),
    "crane": (crane, dict(px=512)), "winch": (winch, dict(px=256)), "lighthouse": (lighthouse, dict(px=1024, grime=0.7)), "foghorn": (foghorn, dict(px=512)),
    "line": (line, dict(px=512)), "tins": (tins, dict(px=256, grime=0.6)), "timeclock": (timeclock, dict(px=512, grime=0.4)), "oilskins": (oilskins, dict(px=256, grime=0.7, weld=False)), "retort": (retort, dict(px=512)), "bunks": (bunks, dict(px=512, grime=0.6, weld=False)),
    "gull": (gull_sat, dict(px=128, grime=0.3)), "gullup": (gull_up, dict(px=128, grime=0.3, weld=False)), "ice": (ice, dict(px=256, grime=0.5)), "floats": (floats, dict(px=128, grime=0.6)),
}
