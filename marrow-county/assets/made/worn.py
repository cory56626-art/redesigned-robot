"""What you wear. Drawn the way made.py draws things."""
import math

import numpy as np

AT = {}  # where the middle of the wrist is from the middle of each thing's box, for the game to put it on by


def shape(seed):
    from made import Shape
    return Shape(seed)


def cut(w, h, c):
    """A rectangle with its corners off, anticlockwise from the front (which looks along -z, so x runs the other way)"""
    w, h = w / 2, h / 2
    return [(w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, -h + c), (-w + c, -h)]


def watch():
    """A crew watch, black resin, a long-service present: the size things were when batteries were. Its front looks along -z
    with twelve o'clock up y; the arm runs through the middle of it along x, the hand at the -x end"""
    s = shape(118)
    resin, edge, strap = (0.05, 0.05, 0.054), (0.115, 0.113, 0.112), (0.043, 0.042, 0.044)
    steel, dull = (0.42, 0.42, 0.41), (0.2, 0.2, 0.195)
    plate, glass = (0.062, 0.078, 0.066), (0.3, 0.325, 0.25)

    def out(v, f, c, middle, jitter=0.05):
        """Each face turned to look away from the middle"""
        v = [np.asarray(p, float) for p in v]
        g = []
        for q in f:
            n = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]])
            g.append(q if n @ (sum(v[i] for i in q) / len(q) - np.asarray(middle, float)) > 0 else q[::-1])
        s.add(v, g, c, jitter)

    def ring(a, za, b, zb, c, middle, jitter=0.05):
        n = len(a)
        v = [(*p, za) for p in a] + [(*p, zb) for p in b]
        out(v, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], c, middle, jitter)

    # the case: a back that sits on the cuff, sides, a worn edge, the rim, and a step down to the face
    W, H = 0.292, 0.25
    mid = (0, 0, -0.175)
    ring(cut(W - 0.05, H - 0.05, 0.025), -0.136, cut(W, H, 0.034), -0.148, resin, mid)
    ring(cut(W, H, 0.034), -0.148, cut(W, H, 0.034), -0.194, resin, mid)
    ring(cut(W, H, 0.034), -0.194, cut(W - 0.012, H - 0.012, 0.031), -0.203, edge, mid, 0.25)
    ring(cut(W - 0.012, H - 0.012, 0.031), -0.203, cut(W - 0.02, H - 0.02, 0.029), -0.209, resin, mid)
    win = cut(0.252, 0.207, 0.034)
    ring(cut(W - 0.02, H - 0.02, 0.029), -0.209, win, -0.209, resin, mid)
    n = 8
    inner = [(*p, -0.209) for p in win] + [(*p, -0.2) for p in win]
    out(inner, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], edge, (0, 0, -0.2), 0.1)
    s.f[-n:] = [q[::-1] for q in s.f[-n:]]  # (seen from inside)
    out([(*p, -0.2) for p in win], [list(range(n))], plate, (0, 0, 0))
    out([(*p, -0.2012) for p in cut(0.228, 0.168, 0.012)], [list(range(n))], glass, (0, 0, 0))
    out([(*p, -0.136) for p in cut(W - 0.05, H - 0.05, 0.025)], [list(range(n))], resin, mid)
    # a screw in each corner of the rim, and two buttons a side, with a shoulder of resin over and under them
    for x in (-1, 1):
        for y in (-1, 1):
            c, r = np.array([x * (W / 2 - 0.0275), y * (H / 2 - 0.0275)]), 0.0065
            hexa = [(c[0] + r * math.cos(a), c[1] + r * math.sin(a)) for a in np.arange(6) * math.pi / 3 + 0.4 * x + 0.2 * y]
            v = [(*p, -0.208) for p in hexa] + [(*p, -0.2115) for p in hexa]
            out(v, [[i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i] for i in range(6)] + [list(range(6, 12))], dull, (*c, -0.2))
            by, bz = y * 0.058, -0.172
            v = [(x * (W / 2 + d), by + r * math.cos(a), bz + r * math.sin(a)) for r, d in ((0.013, -0.004), (0.013, 0.011), (0.0105, 0.015)) for a in np.arange(8) * math.pi / 4]
            out(v, [[8 * j + i, 8 * j + (i + 1) % 8, 8 * j + 8 + (i + 1) % 8, 8 * j + 8 + i] for j in range(2) for i in range(8)] + [list(range(16, 24))], steel, (x * W / 2, by, bz), 0.1)
            for k in (-1, 1):
                a = np.array([x * (W / 2 - 0.004), by + k * 0.0235, bz])
                b = np.array([0.012, 0.0075, 0.02])
                box = [a + b * np.array(q) for q in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
                out(box, [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], resin, a)

    # the strap: out from under both ends of the case and round, ribbed near it, holes and a buckle on the far side
    def off(t):
        """How far out it is, t degrees round from the case"""
        u = min(1, (min(t, 360 - t) - 33) / 55)
        return 0.158 + 0.05 * (1 - u * u * (3 - 2 * u))

    near_ = [33, 38, 43, 45, 50, 52, 57, 59, 64, 66, 71, 73, 80]
    ts = near_ + list(np.linspace(90, 270, 19)) + [360 - t for t in near_[::-1]]
    P = np.array([(off(t) * math.sin(math.radians(t)), -off(t) * math.cos(math.radians(t))) for t in ts])
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    N = np.stack([-T[:, 1], T[:, 0]], 1)
    N *= np.sign((N * P).sum(1))[:, None]  # away from the arm
    m = len(P)
    far = np.abs(np.array(ts) - 180) / 147  # 1 at the case, 0 underneath
    wide = 0.056 + 0.022 * far ** 1.5
    ribs = {38, 43, 52, 57, 66, 71}
    thick = np.array([0.0205 if min(t, 360 - t) in ribs else 0.0135 for t in ts])
    v = []
    for k in range(m):
        for x, t in ((-1, 0), (1, 0), (1, 0.72), (0.86, 1), (-0.86, 1), (-1, 0.72)):
            p = P[k] + N[k] * thick[k] * t
            v.append((x * wide[k], *p))
    f, tone = [], []
    for k in range(m - 1):
        for j in range(6):
            f.append([k * 6 + j, k * 6 + (j + 1) % 6, (k + 1) * 6 + (j + 1) % 6, (k + 1) * 6 + j])
    for k, q in enumerate(f):
        i = k // 6
        c = (P[i] + P[i + 1]) / 2 + (N[i] + N[i + 1]) / 2 * 0.007
        a = np.array(v)[q]
        nrm = np.cross(a[1] - a[0], a[2] - a[0])
        good = nrm @ (a.mean(0) - np.array([0, *c])) > 0
        s.add([v[j] for j in (q if good else q[::-1])], [[0, 1, 2, 3]], edge if k % 6 in (2, 4) else strap, 0.12)
    # underneath: the loop that keeps the end down, and a steel buckle
    def under(t, w, h, d, c, dx=0.0):
        """A block lying on the strap, t round from the case: w along the arm, h round it, d proud"""
        y, z = off(math.degrees(t)) * math.sin(t), -off(math.degrees(t)) * math.cos(t)
        nn, tt = np.array([0, y, z]) / math.hypot(y, z), None
        tt = np.cross([1.0, 0, 0], nn)
        a = np.array([dx, y, z]) + nn * (0.0135 + d / 2)
        box = [a + np.array([1.0, 0, 0]) * i * w / 2 + tt * j * h / 2 + nn * k * d / 2 for k in (-1, 1) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        out(box, [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], c, a)
    under(math.radians(206), 0.13, 0.026, 0.013, resin)
    for d in (-11, 11):
        under(math.radians(172 + d), 0.142, 0.011, 0.012, steel)
    for x in (-1, 1):
        under(math.radians(172), 0.011, 0.062, 0.012, steel, x * 0.0655)
    under(math.radians(176), 0.011, 0.056, 0.015, dull)
    for d in (150, 142, 134):
        under(math.radians(d), 0.012, 0.012, 0.0012, (0.012, 0.012, 0.012))
    v = np.array(s.v)
    AT["watch"] = tuple(round(float(x), 4) for x in -(v.min(0) + v.max(0)) / 2)
    print("the wrist is at", AT["watch"], "from the middle of the watch, which is", (v.max(0) - v.min(0)).round(4))
    return s


WORN = {
    "watch": (watch, dict(px=512, grime=0.45, fine=7, weld=True, sharp=30, sat=1.0, ao=0.5)),
}
