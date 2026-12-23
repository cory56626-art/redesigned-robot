"""Models drawn from sums: trees, undergrowth, the torch, planks, house fixtures, the knot.

  made.py NAME [NAME ...] | --all      writes build/props/NAME.glb, .png and .json, the same as props.py

Everything is described in the game's axes and studs (x right, y up, -z the front), then handed to props.finish().
"""
import math, os, sys
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "props"))
import props

UP = np.array([0.0, 1, 0])


class Shape:
    """Loose collections of polygons with a colour each"""

    def __init__(self, seed=1):
        self.v, self.f, self.c, self.rng = [], [], [], np.random.default_rng(seed)

    def add(self, v, f, c, jitter=0.0):
        o = len(self.v)
        self.v += [np.asarray(p, float) for p in v]
        for q in f:
            self.f.append([i + o for i in q])
            k = 1 + jitter * (self.rng.random() - 0.5) * 2
            self.c.append(tuple(np.clip(np.array(c) * k, 0, 1)))

    def two(self, v, f, top, under, jitter=0.0):
        self.add(v, f, top, jitter)
        self.add(v, [q[::-1] for q in f], under, jitter)

    def tube(self, pts, rad, sides, c, jitter=0.0, cap=True, rough=0.0, capc=None):
        pts = np.asarray(pts, float)
        n = len(pts)
        rad = np.broadcast_to(rad, n)
        t = np.gradient(pts, axis=0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        a = np.cross(t[0], [0.31, 0.17, 0.93])
        a /= np.linalg.norm(a)
        v = []
        for k in range(n):
            a = a - t[k] * (a @ t[k])
            a /= np.linalg.norm(a)
            b = np.cross(t[k], a)
            for s in range(sides):
                w = 2 * math.pi * s / sides
                r = rad[k] * (1 + rough * (self.rng.random() - 0.5) * 2)
                v.append(pts[k] + (a * math.cos(w) + b * math.sin(w)) * r)
        f = [[k * sides + s, k * sides + (s + 1) % sides, (k + 1) * sides + (s + 1) % sides, (k + 1) * sides + s] for k in range(n - 1) for s in range(sides)]
        self.add(v, f, c, jitter)
        if cap:
            self.add(v[:sides], [list(range(sides))[::-1]], capc or c)
            self.add(v[-sides:], [list(range(sides))], capc or c)

    def lathe(self, prof, sides, c, at=(0, 0, 0), axis="y", jitter=0.0, squash=(1, 1)):
        at = np.asarray(at, float)
        v = []
        for r, h in prof:
            for s in range(sides):
                w = 2 * math.pi * s / sides
                p = np.array([math.cos(w) * r * squash[0], h, math.sin(w) * r * squash[1]])
                if axis == "z":
                    p = np.array([p[0], p[2], p[1]])
                elif axis == "x":
                    p = np.array([p[1], p[0], p[2]])
                v.append(p + at)
        n = len(prof)
        f = [[k * sides + s, (k + 1) * sides + s, (k + 1) * sides + (s + 1) % sides, k * sides + (s + 1) % sides] for k in range(n - 1) for s in range(sides)]
        if axis != "y":
            f = [q[::-1] for q in f]
        self.add(v, f, c, jitter)

    def box(self, size, at, c, jitter=0.0, taper=(1, 1), turn=None):
        x, y, z = np.array(size) / 2
        tx, tz = taper
        v = np.array([[-x, -y, -z], [x, -y, -z], [x, -y, z], [-x, -y, z], [-x * tx, y, -z * tz], [x * tx, y, -z * tz], [x * tx, y, z * tz], [-x * tx, y, z * tz]])
        if turn is not None:
            v = v @ np.array(turn).T
        self.add(v + np.asarray(at, float), [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], c, jitter)


def rot(ax, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])


# ------------------------------------------------------------------ trees

BARK, BARK_LOW, DEADWOOD = (0.145, 0.115, 0.095), (0.12, 0.105, 0.085), (0.27, 0.25, 0.22)
NEEDLE, NEEDLE_DARK = (0.125, 0.175, 0.105), (0.06, 0.08, 0.055)


def bough(s, root, yaw, length, droop, width, c=NEEDLE, under=NEEDLE_DARK, teeth=4, lift=0.0, full=False):
    """One flat, drooping, ragged fan of needles. full fills the notches between the teeth"""
    d = np.array([math.cos(yaw), 0, math.sin(yaw)])
    side = np.array([-d[2], 0, d[0]])
    r = s.rng
    n = teeth + 1
    spine = [np.asarray(root) + d * length * (k / n) + UP * (lift * length * (k / n) - droop * length * (k / n) ** 2) for k in range(n + 1)]
    v, f = list(spine), []
    for sg in (-1, 1):
        last = None
        for k in range(1, n + 1):
            u = (k - 0.35) / n
            w = width * length * math.sin(min(1, u * 1.25 + 0.12) * math.pi) ** 0.7 * (0.75 + 0.5 * r.random())
            base = spine[k - 1] * 0.35 + spine[min(k, n)] * 0.65
            tip = base + side * sg * w + d * length * 0.16 * (0.5 + r.random()) - UP * w * (0.22 + 0.3 * r.random())
            i = len(v)
            v.append(tip)
            f.append([k - 1, k, i] if sg > 0 else [k, k - 1, i])
            if full and last is not None:  # web between this tooth and the one before
                j = len(v)
                v.append(spine[k - 1] * 0.35 + (v[last] + tip) * 0.325)
                f += [[last, k - 1, j], [k - 1, i, j]] if sg > 0 else [[k - 1, last, j], [i, k - 1, j]]
            last = i
    s.two(v, [q[::-1] for q in f], c, under, 0.32)


def trunk(s, h, r0, r1, bend, sides=7, c=BARK, n=6):
    r = s.rng
    a, b = r.random() * 6.28, r.random() * 6.28
    pts, rad = [], []
    for k in range(n + 1):
        u = k / n
        off = bend * np.array([math.sin(u * 3 + a) - math.sin(a), 0, math.sin(u * 2.4 + b) - math.sin(b)])
        pts.append(np.array([off[0], h * u, off[2]]))
        rad.append(r0 * (1.35 if k == 0 else 1) * (1 - u) + r1 * u)
    pts.insert(1, pts[0] * 0.8 + pts[1] * 0.2)
    rad.insert(1, r0 * 1.02)
    s.tube(pts, np.array(rad), sides, c, 0.16, cap=False, rough=0.07)
    P = np.array(pts)
    return lambda y: np.array([np.interp(y, P[:, 1], P[:, 0]), y, np.interp(y, P[:, 1], P[:, 2])]), lambda y: float(np.interp(y, P[:, 1], rad))


def pine(seed, h, clear):
    s = Shape(seed)
    r = s.rng
    at, rad = trunk(s, h, 0.95 + 0.012 * h, 0.12, 1.1)
    # dead snags on the bare part: what your torch catches
    for k in range(9):
        y = 4 + (clear - 5) * (k + r.random()) / 9
        w = r.random() * 6.28
        d = np.array([math.cos(w), -0.12 - 0.25 * r.random(), math.sin(w)])
        L = 1.2 + 3.2 * r.random()
        p = at(y)
        s.tube([p, p + d * L * 0.6, p + d * L + UP * (r.random() - 0.7) * 0.5], [0.13, 0.08, 0.02], 3, DEADWOOD, 0.2, cap=False)
    y, k = clear, 0
    while y < h - 2:
        u = (y - clear) / (h - clear)
        L = (1 - u) ** 0.75 * h * 0.2 + 1.4
        L *= 0.75 + 0.45 * min(1, u * 5)
        m = 5 if u < 0.75 else 4
        for j in range(m):
            bough(s, at(y + r.random() * 1.6), k * 0.9 + j * 2 * math.pi / m + r.random() * 0.5, L * (0.8 + 0.4 * r.random()), 0.32 + 0.2 * r.random(), 0.34, teeth=4 if u < 0.7 else 3, lift=0.12)
        y += (h - clear) * (0.135 - 0.05 * u)
        k += 1
    bough(s, at(h - 1.6) , 0.4, 1.4, -1.2, 0.4, teeth=2)
    bough(s, at(h - 1.6) , 2.5, 1.4, -1.2, 0.4, teeth=2)
    return s


def spruce(seed, h):
    s = Shape(seed)
    r = s.rng
    at, rad = trunk(s, h, 0.42, 0.06, 0.3, sides=5, n=3)
    y, k = 0.9, 0
    while y < h - 1:
        u = y / h
        L = (1 - u) ** 0.85 * h * 0.33 + 0.5
        m = 6 if u < 0.6 else 5
        for j in range(m):
            bough(s, at(y + r.random() * 0.7), k * 0.7 + j * 2 * math.pi / m + r.random() * 0.4, L * (0.8 + 0.4 * r.random()), 0.3 + 0.18 * r.random(), 0.42, teeth=2 if u > 0.55 else 3, lift=0.05, full=True)
        y += h * (0.12 - 0.045 * u)
        k += 1
    bough(s, at(h - 1.2), 0.4, 1.2, -1.3, 0.35, teeth=2)
    bough(s, at(h - 1.2), 2.6, 1.2, -1.3, 0.35, teeth=2)
    return s


def snag(seed, h):
    s = Shape(seed)
    r = s.rng
    at, rad = trunk(s, h, 0.95, 0.5, 1.4, c=DEADWOOD)
    top = at(h)
    for k in range(6):  # torn off at the top
        w = k * 1.05
        o = np.array([math.cos(w), 0, math.sin(w)]) * 0.42
        s.box((0.3, 1.2 + 2.4 * r.random(), 0.2), top + o + UP * 0.4, DEADWOOD, 0.3, taper=(0.1, 0.1), turn=rot("y", -math.degrees(w)))
    for k in range(8):
        y = h * (0.3 + 0.65 * r.random())
        w = r.random() * 6.28
        d = np.array([math.cos(w), 0.25 + 0.4 * r.random(), math.sin(w)])
        L = 2.5 + 5 * r.random()
        p = at(y)
        m = p + d * L * 0.5
        e = p + d * L + UP * (r.random() - 0.3) * 1.5
        s.tube([p, m, e], [0.24, 0.14, 0.03], 4, DEADWOOD, 0.2, cap=False)
        q = m + np.cross(d, UP) * (1 if r.random() < 0.5 else -1) * L * 0.4 + UP * 0.6
        s.tube([m, q], [0.1, 0.02], 3, DEADWOOD, 0.2, cap=False)
    return s


def log(seed=3):
    s = Shape(seed)
    n = 9
    pts = [np.array([-13 + 26 * k / (n - 1), 1.35 + 0.12 * math.sin(k * 1.3), 0.35 * math.sin(k * 0.8)]) for k in range(n)]
    s.tube(pts, np.linspace(1.42, 1.02, n), 11, BARK, 0.2, rough=0.06, capc=(0.42, 0.33, 0.23))
    r = s.rng
    for x, w, L in ((-7, 0.6, 3.4), (-1.5, 2.2, 1.6), (3.5, -0.5, 4.2), (8, 1.2, 2.8), (10.5, 2.6, 3.6)):
        p = np.array([x, 1.5, 0])
        d = np.array([0.45, math.sin(w), math.cos(w)])
        s.tube([p, p + d * L * 0.6, p + d * L], [0.3, 0.17, 0.05], 5, BARK, 0.2, cap=False)
    # moss along the top
    v = np.array(s.v)
    for i, f in enumerate(s.f):
        m = v[f]
        nrm = np.cross(m[1] - m[0], m[2] - m[0])
        if nrm[1] / (np.linalg.norm(nrm) + 1e-9) > 0.55 and r.random() < 0.8:
            s.c[i] = (0.13, 0.155, 0.065)
    return s


# ------------------------------------------------------------------ undergrowth

def fern(seed):
    s = Shape(seed)
    r = s.rng
    for k in range(9):
        w = k * 2 * math.pi / 9 + r.random() * 0.5
        c = (0.17, 0.165, 0.07) if r.random() < 0.55 else (0.23, 0.16, 0.08)
        bough(s, (0, 0.1, 0), w, 2.0 + 1.1 * r.random(), 0.75 + 0.35 * r.random(), 0.2, c, tuple(np.array(c) * 0.5), teeth=5, lift=0.95, full=True)
    return s


def thicket(seed):
    s = Shape(seed)
    r = s.rng
    for k in range(13):
        w = r.random() * 6.28
        d = np.array([math.cos(w) * (0.35 + 0.5 * r.random()), 1, math.sin(w) * (0.35 + 0.5 * r.random())])
        L = 2.4 + 2.2 * r.random()
        p = np.array([math.cos(w), 0, math.sin(w)]) * r.random() * 0.8
        m = p + d * L * 0.5 + (r.random(3) - 0.5) * 0.4
        e = p + d * L + (r.random(3) - 0.5) * 0.9
        s.tube([p, m, e], [0.055, 0.04, 0.012], 3, (0.19, 0.14, 0.11), 0.3, cap=False)
        for j in range(3):
            q = m + (e - m) * r.random()
            g = q + (r.random(3) - 0.5) * 1.6 + UP * 0.35
            s.tube([q, g], [0.026, 0.01], 3, (0.19, 0.14, 0.11), 0.3, cap=False)
            for z in range(2):
                a = g + (r.random(3) - 0.5) * 0.5
                t = (r.random(3) - 0.5) * 0.55
                b = np.cross(t, r.random(3) - 0.5)
                b = b / (np.linalg.norm(b) + 1e-6) * 0.16
                s.two([a - b, a + t, a + b], [[0, 1, 2]], (0.27, 0.165, 0.07), (0.17, 0.11, 0.06), 0.35)
    return s


def tuft(seed):
    s = Shape(seed)
    r = s.rng
    for k in range(20):
        w = r.random() * 6.28
        o = np.array([math.cos(w), 0, math.sin(w)])
        p = o * 0.45 * r.random()
        h = 0.9 + 1.1 * r.random()
        t = np.cross(o, UP) * (0.045 + 0.03 * r.random())
        m = p + o * 0.25 * h + UP * h * 0.65
        e = p + o * (0.6 + 0.5 * r.random()) * h + UP * h * (0.75 + 0.2 * r.random())
        s.two([p - t, p + t, m + t * 0.7, m - t * 0.7, e], [[0, 1, 2, 3], [3, 2, 4]], (0.30, 0.255, 0.13), (0.20, 0.17, 0.09), 0.3)
    return s


# ------------------------------------------------------------------ things to hold

def torch():
    """Barrel along +y, glass at the top"""
    s = Shape(5)
    dark, ring = (0.075, 0.075, 0.08), (0.33, 0.33, 0.33)
    s.lathe([(0.0, 0), (0.085, 0), (0.1, 0.03), (0.1, 0.09), (0.088, 0.1)], 12, ring)
    s.lathe([(0.088, 0.1), (0.088, 0.62), (0.094, 0.63)], 12, dark)
    for k in range(5):
        y = 0.14 + k * 0.085
        s.lathe([(0.088, y), (0.097, y + 0.008), (0.097, y + 0.03), (0.088, y + 0.038)], 12, (0.055, 0.055, 0.058))
    s.lathe([(0.094, 0.63), (0.11, 0.65), (0.165, 0.82), (0.17, 0.92), (0.155, 0.94), (0.14, 0.94)], 14, ring)
    s.lathe([(0.14, 0.94), (0.13, 0.915), (0.0, 0.915)], 14, (0.92, 0.89, 0.76))
    s.box((0.05, 0.11, 0.03), (0, 0.52, -0.095), (0.5, 0.08, 0.06))
    return s


def plank(seed, length=8.6, broken=0):
    """Length along x, face to -z"""
    s = Shape(seed)
    r = s.rng
    n = 9
    w, t = 0.92, 0.17
    xs = np.linspace(-length / 2, length / 2, n)
    v, f = [], []
    for k, x in enumerate(xs):
        nick = 0.05 * r.random(2)
        sag = 0.03 * math.sin(k * 0.9 + seed)
        torn = 1.0
        for y, z in ((-w / 2 + nick[0], -t / 2), (w / 2 - nick[1], -t / 2), (w / 2 - nick[1], t / 2), (-w / 2 + nick[0], t / 2)):
            end = (r.random() - 0.5) * (0.12 if k in (0, n - 1) else 0)
            if broken and k == n - 1:
                end = (r.random() - 0.65) * 1.7
                torn = 0.75
            v.append([x + end, y * torn, z * torn + sag])
    for k in range(n - 1):
        a, b = k * 4, (k + 1) * 4
        for j in range(4):
            f.append([a + j, a + (j + 1) % 4, b + (j + 1) % 4, b + j])
    grey = (0.35, 0.30, 0.245) if seed % 2 else (0.41, 0.335, 0.25)
    s.add(v, f, grey, 0.13)
    s.add(v[:4], [[3, 2, 1, 0]], (0.5, 0.4, 0.28))
    s.add(v[-4:], [[0, 1, 2, 3]], (0.62, 0.48, 0.32) if broken else (0.5, 0.4, 0.28))
    if broken:
        for k in range(6):  # splinters
            y = (r.random() - 0.5) * w * 0.8
            L = 0.5 + 1.1 * r.random()
            s.box((0.09, L, 0.05), (length / 2 + L * 0.25 - 0.3, y, 0), (0.62, 0.48, 0.32), 0.2, taper=(0.05, 0.2), turn=rot("z", -90 + (r.random() - 0.5) * 16))
    return s


def nails():
    s = Shape(8)
    s.box((0.5, 0.26, 0.34), (0, 0.13, 0), (0.42, 0.33, 0.22))
    s.box((0.44, 0.02, 0.28), (0, 0.262, 0), (0.12, 0.11, 0.1))
    r = s.rng
    for k in range(16):
        a = np.array([(r.random() - 0.5) * 0.36, 0.27 + 0.03 * r.random(), (r.random() - 0.5) * 0.2])
        d = np.array([r.random() - 0.5, 0.18 * r.random(), r.random() - 0.5])
        d /= np.linalg.norm(d)
        s.tube([a, a + d * 0.24], [0.013, 0.009], 4, (0.4, 0.37, 0.35), 0.2)
    s.box((0.505, 0.13, 0.345), (0, 0.13, 0), (0.42, 0.10, 0.08))
    return s


def rags():
    s = Shape(9)
    s.lathe([(0.0, -0.22), (0.15, -0.22), (0.19, -0.19), (0.2, 0), (0.19, 0.19), (0.15, 0.22), (0.05, 0.22), (0.045, 0.15), (0, 0.15)], 14, (0.72, 0.68, 0.58), at=(0, 0.2, 0), axis="x", jitter=0.05)
    s.box((0.42, 0.02, 0.5), (0, 0.012, -0.3), (0.72, 0.68, 0.58), 0.05)
    return s


# ------------------------------------------------------------------ the house

ENAMEL, RUST, CHROME = (0.62, 0.61, 0.55), (0.25, 0.13, 0.075), (0.42, 0.42, 0.42)


def fridge():
    s = Shape(11)
    s.box((2.7, 5.3, 2.3), (0, 2.85, 0.1), ENAMEL)
    s.box((2.62, 1.35, 0.26), (0, 4.75, -1.2), (0.66, 0.65, 0.585))
    s.box((2.62, 3.6, 0.26), (0, 2.18, -1.2), (0.66, 0.65, 0.585))
    s.box((0.12, 0.8, 0.16), (1.1, 4.7, -1.42), CHROME)
    s.box((0.12, 1.2, 0.16), (1.1, 3.1, -1.42), CHROME)
    s.box((2.4, 0.22, 1.9), (0, 0.1, 0.1), (0.07, 0.07, 0.07))
    s.bevel = 0.09
    return s


def counter():
    s = Shape(12)
    wood = (0.40, 0.42, 0.36)
    s.box((6.6, 2.7, 1.9), (0, 1.55, 0.05), wood)
    s.box((6.5, 0.3, 1.6), (0, 0.15, 0.15), (0.09, 0.08, 0.07))
    for k in range(4):
        x = -2.46 + k * 1.64
        s.box((1.5, 1.75, 0.08), (x, 1.25, -0.93), (0.45, 0.47, 0.40), 0.06)
        s.box((1.5, 0.5, 0.08), (x, 2.55, -0.93), (0.45, 0.47, 0.40), 0.06)
        s.box((0.3, 0.07, 0.09), (x, 2.55, -1.0), CHROME)
        s.box((0.07, 0.3, 0.09), (x + (0.6 if k % 2 == 0 else -0.6), 1.85, -1.0), CHROME)
    # the top goes round the sink
    top = (0.36, 0.30, 0.24)
    s.box((2.05, 0.16, 2.05), (-2.275, 2.98, 0), top)
    s.box((2.05, 0.16, 2.05), (2.275, 2.98, 0), top)
    s.box((2.5, 0.16, 0.34), (0, 2.98, -0.855), top)
    s.box((2.5, 0.16, 0.34), (0, 2.98, 0.855), top)
    ena = (0.60, 0.59, 0.53)
    s.box((2.5, 0.05, 1.37), (0, 2.42, 0), ena)
    s.box((0.06, 0.6, 1.37), (-1.22, 2.72, 0), ena)
    s.box((0.06, 0.6, 1.37), (1.22, 2.72, 0), ena)
    s.box((2.5, 0.6, 0.06), (0, 2.72, -0.68), ena)
    s.box((2.5, 0.6, 0.06), (0, 2.72, 0.68), ena)
    s.tube([(0, 3.05, 0.85), (0, 3.7, 0.85), (0, 3.92, 0.6), (0, 3.92, 0.25), (0, 3.78, 0.12)], 0.06, 7, CHROME)
    for x in (-0.45, 0.45):
        s.lathe([(0.0, 0.26), (0.13, 0.24), (0.13, 0.14), (0.05, 0.1), (0.05, 0)], 8, CHROME, at=(x, 3.05, 0.85))
    return s


def bath():
    s = Shape(13)
    n = 20

    def ring(rx, rz, y, slope=0.0):
        out = []
        for k in range(n):
            w = 2 * math.pi * k / n
            c, q = math.cos(w), math.sin(w)
            x = rx * math.copysign(abs(c) ** 0.55, c)
            z = rz * math.copysign(abs(q) ** 0.75, q)
            out.append((x, y + slope * max(0, x / rx) ** 2, z))
        return out
    rings = [ring(1.7, 0.75, 0.55), ring(2.2, 1.0, 0.8), ring(2.55, 1.2, 1.6), ring(2.7, 1.3, 2.25, 0.25), ring(2.85, 1.45, 2.32, 0.25), ring(2.8, 1.4, 2.42, 0.25), ring(2.55, 1.15, 2.36, 0.25), ring(2.35, 1.0, 1.5), ring(1.8, 0.75, 0.85), ring(0.9, 0.35, 0.78)]
    v = [p for r in rings for p in r]
    f = [[k * n + j, (k + 1) * n + j, (k + 1) * n + (j + 1) % n, k * n + (j + 1) % n] for k in range(len(rings) - 1) for j in range(n)]
    s.add(v, f, ENAMEL, 0.03)
    s.add(rings[0], [list(range(n))], ENAMEL)
    s.add(rings[-1], [list(range(n))[::-1]], RUST)
    for x in (-1.7, 1.7):
        for z in (-0.75, 0.75):
            s.tube([(x, 0.85, z), (x * 1.12, 0.45, z * 1.15), (x * 1.18, 0.0, z * 1.25)], [0.2, 0.12, 0.15], 6, RUST)
    s.tube([(-2.6, 2.5, 0), (-2.6, 3.2, 0), (-2.2, 3.3, 0), (-2.0, 3.1, 0)], 0.07, 6, CHROME)
    return s


def toilet():
    s = Shape(14)
    s.box((1.55, 1.35, 0.6), (0, 2.35, 0.95), ENAMEL)
    s.box((1.65, 0.14, 0.7), (0, 3.08, 0.95), ENAMEL)
    s.lathe([(0.42, 0), (0.45, 0.1), (0.34, 0.5), (0.5, 0.95), (0.72, 1.3), (0.76, 1.42), (0.5, 1.42), (0.38, 1.0), (0.0, 0.9)], 16, ENAMEL, at=(0, 0, -0.15), squash=(1, 1.28))
    s.box((0.8, 1.35, 0.7), (0, 0.9, 0.6), ENAMEL, taper=(1.3, 1))
    s.lathe([(0.8, 0), (0.8, 0.09), (0.0, 0.09)], 16, (0.52, 0.50, 0.44), at=(0, 1.44, -0.15), squash=(1, 1.28))
    s.box((0.3, 0.07, 0.1), (-0.5, 2.75, 0.6), CHROME)
    s.bevel = 0.04
    return s


def bed():
    s = Shape(15)
    iron = (0.12, 0.11, 0.105)
    for z, h in ((3.4, 4.3), (-3.4, 2.9)):
        for x in (-1.95, 1.95):
            s.tube([(x, 0, z), (x, h - 0.4, z), (x * 0.9, h - 0.08, z)], 0.09, 6, iron)
        s.tube([(-1.76, h - 0.08, z), (0, h + 0.12, z), (1.76, h - 0.08, z)], 0.08, 6, iron)
        s.tube([(-1.95, 1.5, z), (1.95, 1.5, z)], 0.06, 5, iron)
        for k in range(5):
            x = -1.3 + k * 0.65
            s.tube([(x, 1.5, z), (x, h - 0.02, z)], 0.04, 5, iron)
    for x in (-1.9, 1.9):
        s.box((0.1, 0.22, 6.7), (x, 1.32, 0), iron)
    r = s.rng
    nx, nz = 7, 11
    top = [[(-1.88 + 3.76 * i / (nx - 1), 2.05 + 0.1 * r.random() - 0.16 * math.exp(-((i - 3.2) ** 2 / 3 + (j - 5) ** 2 / 8)), -3.25 + 6.5 * j / (nz - 1)) for i in range(nx)] for j in range(nz)]
    v = [p for row in top for p in row]
    f = [[j * nx + i, (j + 1) * nx + i, (j + 1) * nx + i + 1, j * nx + i + 1] for j in range(nz - 1) for i in range(nx - 1)]
    tick = (0.47, 0.42, 0.34)
    s.add(v, f, tick, 0.1)
    s.box((3.8, 0.62, 6.55), (0, 1.72, 0), tick, 0.05)
    # a blanket dragged half off, and a pillow
    b = [[(-2.05 + 4.1 * i / 6, (2.22 if 0 < i < 6 else 1.0) + 0.1 * r.random() - (0.2 if j == 6 else 0), -3.35 + 3.6 * j / 6 + 0.25 * math.sin(i * 1.7)) for i in range(7)] for j in range(7)]
    v = [p for row in b for p in row]
    f = [[j * 7 + i, (j + 1) * 7 + i, (j + 1) * 7 + i + 1, j * 7 + i + 1] for j in range(6) for i in range(6)]
    s.two(v, f, (0.23, 0.12, 0.10), (0.15, 0.08, 0.07), 0.16)
    s.lathe([(0.0, -1.1), (0.28, -1.05), (0.4, -0.6), (0.43, 0), (0.4, 0.6), (0.28, 1.05), (0, 1.1)], 10, (0.52, 0.48, 0.40), at=(-0.3, 2.38, 2.5), axis="x", squash=(0.62, 1.5))
    return s


def mailbox():
    s = Shape(16)
    s.box((0.34, 3.5, 0.34), (0, 1.75, 0), (0.30, 0.25, 0.20), 0.1)
    s.box((0.8, 0.12, 1.5), (0, 3.52, 0), (0.30, 0.25, 0.20), 0.1)
    n = 10
    prof = [(-0.38, 0)] + [(-0.38 * math.cos(math.pi * k / n), 0.42 + 0.38 * math.sin(math.pi * k / n)) for k in range(n + 1)] + [(0.38, 0)]
    m = len(prof)
    v = [(x, 3.58 + y, z) for z in (-0.95, 0.75) for x, y in prof]
    s.add(v, [[k, (k + 1) % m, m + (k + 1) % m, m + k] for k in range(m)], (0.26, 0.28, 0.29), 0.05)
    s.add([v[k] for k in range(m, 2 * m)], [list(range(m))[::-1]], (0.24, 0.26, 0.27))
    s.add([v[k] for k in range(m)], [list(range(m))], (0.05, 0.05, 0.05))
    d = rot("x", -112)  # the door hangs open
    door = [np.array([x, 3.6, -0.97]) + d @ np.array([0, y, 0]) for x, y in prof]
    s.two(door, [list(range(m))], (0.26, 0.28, 0.29), (0.2, 0.21, 0.22))
    s.box((0.05, 0.62, 0.05), (0.42, 4.1, 0.2), (0.45, 0.07, 0.05), turn=rot("x", 74))
    return s


def pole():
    s = Shape(17)
    pts = [np.array([0.15 * math.sin(k), 46 * k / 6, 0.12 * math.cos(k * 1.4)]) for k in range(7)]
    s.tube(pts, np.linspace(0.62, 0.4, 7), 8, (0.17, 0.135, 0.11), 0.1, rough=0.03)
    s.box((9.5, 0.45, 0.4), (0, 42.5, -0.45), (0.19, 0.155, 0.125), 0.1)
    s.box((0.12, 3.6, 0.12), (1.5, 41, -0.5), (0.15, 0.14, 0.13), turn=rot("z", 52))
    s.box((0.12, 3.6, 0.12), (-1.5, 41, -0.5), (0.15, 0.14, 0.13), turn=rot("z", -52))
    for x in (-4.3, -1.6, 1.6, 4.3):
        s.lathe([(0.1, 0), (0.1, 0.25), (0.26, 0.3), (0.26, 0.45), (0.17, 0.5), (0.22, 0.62), (0.1, 0.72), (0, 0.72)], 8, (0.13, 0.18, 0.16), at=(x, 42.72, -0.45))
    for k in range(7):
        s.box((0.09, 0.09, 0.75), (0.45 if k % 2 else -0.45, 9 + k * 1.4, -0.35), (0.2, 0.15, 0.12))
    return s


def curtain(seed):
    """Hangs from y = 0 down; soft folds, rotten hem"""
    s = Shape(seed)
    r = s.rng
    n, m = 17, 6
    v = []
    for j in range(m):
        y = -5.2 * j / (m - 1)
        for i in range(n):
            u = i / (n - 1)
            z = 0.16 * math.sin(i * 1.55 + 0.4 * j) * (0.35 + 0.65 * j / (m - 1))
            hem = (r.random() * 0.9 if j == m - 1 else 0)
            v.append(((u - 0.5) * (1.75 - 0.25 * math.sin(j / (m - 1) * math.pi)), y + hem, z))
    f = [[j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1] for j in range(m - 1) for i in range(n - 1)]
    s.two(v, f, (0.33, 0.29, 0.23), (0.28, 0.245, 0.2), 0.08)
    return s


def knot(seed=21):
    """The Set, grown through a corner of a building: plates over plates, roots into the boards"""
    s = Shape(seed)
    r = s.rng
    bone, dark = (0.50, 0.465, 0.385), (0.16, 0.13, 0.11)
    # the heart: a lump of overlapping shells
    for k in range(46):
        u, w = r.random(), r.random() * 6.28
        lift = 0.15 + 0.85 * u
        d = np.array([math.cos(w) * math.sqrt(1 - (lift - 0.15) ** 2 * 0.9), lift, math.sin(w) * math.sqrt(1 - (lift - 0.15) ** 2 * 0.9)])
        d /= np.linalg.norm(d)
        at = d * np.array([2.05, 2.7, 1.75]) * (0.82 + 0.22 * r.random())
        a = np.cross(d, [0.2, 1, 0.1])
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        q = 5 + int(r.random() * 3)
        size = 0.55 + 0.55 * r.random()
        spin = r.random() * 6.28
        rim = [at + (a * math.cos(spin + 6.283 * j / q) + b * math.sin(spin + 6.283 * j / q)) * size * (0.75 + 0.5 * r.random()) for j in range(q)]
        peak = at + d * (0.28 + 0.35 * r.random()) - UP * 0.05
        base = [p - d * 0.45 for p in rim]
        tone = tuple(np.array(bone) * (0.72 + 0.5 * r.random()))
        s.add(rim + [peak], [[j, (j + 1) % q, q] for j in range(q)], tone, 0.12)
        s.add(rim + base, [[j, q + j, q + (j + 1) % q, (j + 1) % q] for j in range(q)], dark, 0.2)
    n = 12
    core = [(1.9 * math.sin(math.pi * k / 7), 2.45 * (1 - math.cos(math.pi * k / 7)) * 0.52) for k in range(8)]
    s.lathe(core, n, dark, jitter=0.25)
    # roots, thick to thin, clinging to floor and wall
    for k in range(15):
        w = k * 6.283 / 15 + r.random() * 0.3
        L = 3 + 3.2 * r.random()
        pts, p, d = [], np.array([math.cos(w) * 1.3, 0.55, math.sin(w) * 1.2]), np.array([math.cos(w), 0, math.sin(w)])
        for j in range(6):
            pts.append(p.copy())
            d = d + (r.random(3) - 0.5) * np.array([0.8, 0, 0.8])
            d /= np.linalg.norm(d)
            p = p + d * L / 5
            p[1] = max(0.06, p[1] * 0.45)
        s.tube(pts, np.linspace(0.36 + 0.14 * r.random(), 0.05, 6), 5, tuple(np.array(bone) * (0.6 + 0.4 * r.random())), 0.2, cap=False, rough=0.16)
    for k in range(9):  # and up
        w = r.random() * 6.28
        p = np.array([math.cos(w) * 1.0, 3.2 + r.random(), math.sin(w) * 0.9])
        pts = [p]
        for j in range(4):
            p = p + np.array([(r.random() - 0.5) * 1.3, 0.75 + 0.6 * r.random(), (r.random() - 0.5) * 1.1])
            pts.append(p)
        s.tube(pts, np.linspace(0.28, 0.04, 5), 5, tuple(np.array(bone) * (0.6 + 0.4 * r.random())), 0.2, cap=False, rough=0.16)
    return s


MADE = {
    "pine1": (lambda: pine(1, 58, 21), dict(px=256)), "pine2": (lambda: pine(2, 66, 27), dict(px=256)), "pine3": (lambda: pine(7, 50, 15), dict(px=256)),
    "spruce1": (lambda: spruce(4, 19), dict(px=256)), "spruce2": (lambda: spruce(5, 12), dict(px=256)), "snag1": (lambda: snag(6, 31), dict(px=256)), "snag2": (lambda: snag(9, 21), dict(px=256)),
    "log": (lambda: log(), dict(px=512)), "fern": (lambda: fern(1), dict(px=128)), "thicket": (lambda: thicket(2), dict(px=128)), "tuft": (lambda: tuft(3), dict(px=128)),
    "torch": (torch, dict(px=256)), "plank1": (lambda: plank(1), dict(px=256, grain=1)), "plank2": (lambda: plank(2), dict(px=256, grain=1)), "half1": (lambda: plank(3, 4.2, 1), dict(px=256, grain=1)), "half2": (lambda: plank(4, 3.1, 1), dict(px=256, grain=1)),
    "nails": (nails, dict(px=256)), "rags": (rags, dict(grime=0.5, px=128)), "fridge": (fridge, dict(grime=0.45, px=512)), "counter": (counter, dict(grime=0.45, px=512)), "bath": (bath, dict(grime=0.45, px=512)), "toilet": (toilet, dict(grime=0.45, px=256)), "bed": (bed, dict(px=512)),
    "mailbox": (mailbox, dict(px=256)), "pole": (pole, dict(px=256)), "curtain1": (lambda: curtain(1), dict(px=256)), "curtain2": (lambda: curtain(6), dict(px=256)), "knot": (knot, dict(px=512, ao=0.75)),
}
sys.modules.setdefault("made", sys.modules[__name__])
from town import TOWN
MADE.update(TOWN)
from coast import COAST
MADE.update(COAST)
from home import HOME
MADE.update(HOME)
from worn import WORN
MADE.update(WORN)
SOFT = {"fern", "thicket", "tuft", "curtain1", "curtain2", "pine1", "pine2", "pine3", "spruce1", "spruce2"}


def paint(o, spec, seed):
    """Vertex colour, broken up with grime, so the bake has something to hold on to"""
    m = bpy.data.materials.new("made")
    m.use_nodes = True
    nt = m.node_tree
    L = nt.links.new
    b = nt.nodes["Principled BSDF"]
    a = nt.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "col"
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Location"].default_value = (seed, seed * 1.7, -seed)
    if spec.get("grain"):
        mp.inputs["Scale"].default_value = (0.35, 9, 9)
    elif spec.get("fine"):  # something small, seen close to
        mp.inputs["Scale"].default_value = (spec["fine"],) * 3
    L(geo.outputs["Position"], mp.inputs[0])
    col = a.outputs[0]
    g = spec.get("grime", 1)
    for scale, lo, hi, amount in ((1.1, 0.35, 0.7, 0.42 * g), (6.0, 0.35, 0.7, 0.32 * g)):
        n = nt.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = 8
        L(mp.outputs[0], n.inputs["Vector"])
        r = nt.nodes.new("ShaderNodeMapRange")
        r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = lo, hi, 1 - amount, 1 + amount * 0.35
        L(n.outputs[0], r.inputs[0])
        mix = nt.nodes.new("ShaderNodeVectorMath")
        mix.operation = "SCALE"
        L(col, mix.inputs[0])
        L(r.outputs[0], mix.inputs["Scale"])
        col = mix.outputs[0]
    L(col, b.inputs["Base Color"])
    o.data.materials.append(m)


def one(name):
    make, spec = MADE[name]
    props.clear()
    s = make()
    v = np.array(s.v)
    me = bpy.data.meshes.new(name)
    me.from_pydata([(p[0], -p[2], p[1]) for p in v], [], s.f)
    ca = me.color_attributes.new(name="col", type="FLOAT_COLOR", domain="CORNER")
    for p, c in zip(me.polygons, s.c):
        for i in p.loop_indices:
            ca.data[i].color = (*c, 1)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    if getattr(s, "bevel", 0):
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = s.bevel, getattr(s, "segments", 2), "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
    paint(o, spec, sum(map(ord, name)) % 17)
    props.finish(o, name, dict(dict(tris=99999, sat=1.0, weld=name not in SOFT, sharp=180 if name in SOFT else 38), **spec), ["made"])


if __name__ == "__main__":
    os.makedirs(props.OUT, exist_ok=True)
    args = sys.argv[1:]
    for n in (list(MADE) if "--all" in args else args):
        try:
            one(n)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("FAILED", n, repr(e)[:300], flush=True)
