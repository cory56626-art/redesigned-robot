"""What makes a house somewhere you'd stay: the barrel under the eaves. Drawn the way made.py draws things."""
import math

import numpy as np


def shape(seed):
    from made import Shape
    return Shape(seed)


def rainbarrel():
    """An oak cask with the head knocked out of it. What's in it is drawn by the game"""
    s = shape(94)
    oak, wet, iron = (0.205, 0.145, 0.092), (0.045, 0.038, 0.03), (0.105, 0.08, 0.062)
    out = [(0.93, 0.0), (1.02, 0.5), (1.075, 1.15), (1.075, 1.8), (1.02, 2.45), (0.94, 3.0)]
    n = 15
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n + 0.008, 2 * math.pi * (k + 1) / n - 0.008
        am, top = (a0 + a1) / 2, 0.07 * (s.rng.random() - 0.5)
        tone = tuple(np.array(oak) * (0.78 + 0.44 * s.rng.random()))
        prof = out[:-1] + [(out[-1][0], out[-1][1] + top)]
        v, f = [], []
        for r, h in prof:
            for a in (a0, am, a1):
                v.append((math.cos(a) * r, h, math.sin(a) * r))
        for i in range(len(prof) - 1):
            for j in range(2):
                f.append([i * 3 + j, (i + 1) * 3 + j, (i + 1) * 3 + j + 1, i * 3 + j + 1])
        s.add(v, f, tone, 0.08)
        # the thickness of the wood along the top
        r, h = prof[-1]
        v = [(math.cos(a) * q, h, math.sin(a) * q) for q in (r, r - 0.1) for a in (a0, am, a1)]
        s.add(v, [[0, 3, 4, 1], [1, 4, 5, 2]], tuple(np.array(tone) * 1.25), 0.05)
    # the inside of it, all of a piece, so there's no seeing daylight between the staves
    s.lathe([(r - 0.1, h - (0.02 if h > 2.9 else 0)) for r, h in reversed(out)] + [(0, 0.02)], n * 2, wet, jitter=0.1)
    s.lathe([(r - 0.09, h) for r, h in out[:-1]] + [(out[-1][0] - 0.09, 2.95)], n * 2, wet, jitter=0.1)
    for y, r in ((0.1, 0.955), (0.78, 1.05), (2.12, 1.055), (2.72, 0.985)):
        s.lathe([(r - 0.01, y), (r + 0.03, y), (r + 0.03, y + 0.17), (r - 0.01, y + 0.17)], n * 2, iron, jitter=0.12)
    return s


def dipper():
    """A tin cup on a long tin handle, to drink out of a barrel with. The handle goes back from it, and up a bit"""
    s = shape(95)
    tin, worn, dark = (0.37, 0.38, 0.375), (0.29, 0.28, 0.26), (0.13, 0.13, 0.125)
    s.lathe([(0.0, 0.0), (0.15, 0.0), (0.172, 0.03), (0.2, 0.25), (0.206, 0.262)], 14, tin, jitter=0.06)
    s.lathe([(0.206, 0.262), (0.19, 0.255), (0.16, 0.035), (0.0, 0.025)], 14, dark, jitter=0.06)
    at = [np.array([0, 0.12, 0.185]), np.array([0, 0.235, 0.215]), np.array([0, 0.27, 0.31])]
    at += [np.array([0, 0.27 + 0.31 * d, 0.31 + 0.95 * d]) for d in (0.3, 0.6, 0.82)]
    at += [np.array([0, 0.555, 1.16]), np.array([0, 0.535, 1.215]), np.array([0, 0.47, 1.2])]
    s.tube(at, [0.024, 0.026, 0.026, 0.03, 0.03, 0.026, 0.024, 0.022, 0.02], 6, worn, 0.06)
    return s


def blanket():
    """A grey wool blanket with somebody under it, on their back with their feet up. -z is their feet, and the top end's
    turned down under their chin. It lies on y = 0"""
    s = shape(96)
    r = s.rng
    wool, band, thread, back = (0.225, 0.212, 0.185), (0.095, 0.09, 0.09), (0.27, 0.115, 0.085), (0.33, 0.315, 0.28)
    half, long = 1.28, 2.3
    xs = np.linspace(-1, 1, 19)
    xs = np.sign(xs) * (0.72 * np.abs(xs) + 0.28 * np.abs(xs) ** 2.2) * half
    zs = np.array([-2.3, -2.27, -2.2, -2.1, -1.98, -1.84, -1.66, -1.42, -1.16, -0.9, -0.64, -0.38, -0.12, 0.14, 0.4, 0.66, 0.92, 1.18, 1.42, 1.62, 1.8, 1.98, 2.14, 2.26])

    def bump(d, w, p=2.6):
        return math.exp(-abs(d / w) ** p)

    def rise(x, z):
        # shoulders, chest, belly, hips
        trunk = np.interp(z, [-0.5, 0.05, 0.5, 1.0, 1.6, 2.3], [0.0, 0.6, 0.58, 0.66, 0.74, 0.56])
        h = trunk * bump(x, np.interp(z, [0, 0.6, 1.6, 2.3], [0.66, 0.6, 0.82, 0.8]), 3.0)
        for side in (-1, 1):
            leg = np.interp(z, [-2.3, -1.9, -1.2, -0.75, 0.1, 0.5], [0.0, 0.3, 0.4, 0.5, 0.56, 0.0])
            h = max(h, leg * bump(x - side * np.interp(z, [-2, 0], [0.4, 0.3]), 0.34))
            toe = 0.93 if side > 0 else 0.86
            h = max(h, toe * bump(x - side * 0.42, 0.33, 2.6) * np.interp(z, [-2.28, -2.2, -2.1, -1.98, -1.84, -1.5], [0.0, 0.8, 0.98, 1.0, 0.72, 0.3]))
        # it's a sheet: it hangs between what's under it, and doesn't go down into every hollow
        sag = bump(x, 0.62, 3) * np.interp(z, [-2.28, -2.15, -1.95, -1.5, -1, 0], [0, 0.5, 0.54, 0.34, 0.25, 0.25])
        return max(h, sag)

    n, m = len(xs), len(zs)
    v = []
    for j, z in enumerate(zs):
        for i, x in enumerate(xs):
            y = rise(x, z)
            out = abs(x) / half
            # folds, running out from the body to the edges of it
            f = 0.045 * math.sin(z * 7.5 + 2.2 * math.sin(x * 2.1) + (1.3 if x > 0 else 0)) * out ** 1.4
            f += 0.02 * math.sin(x * 9 + z * 3) * (1 - out)
            y = max(0.0, y + f + 0.012 * (r.random() - 0.5) + 0.035 * (0 if out > 0.97 else 1))
            v.append((x + 0.02 * (r.random() - 0.5) * (out < 0.95), y, z))
    f = [[j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1] for j in range(m - 1) for i in range(n - 1)]
    tone = []
    for j in range(m - 1):
        z = (zs[j] + zs[j + 1]) / 2
        tone += [band if -1.45 < z < -0.95 else thread if -0.9 < z < -0.66 else wool] * (n - 1)
    for q, c in zip(f, tone):
        s.add([v[i] for i in q], [[0, 1, 2, 3]], c, 0.09)
    # turned back at the top, the inside of it showing, and hanging a bit
    turn = []
    for z, up in ((1.52, 0.03), (1.6, 0.075), (1.86, 0.085), (2.12, 0.085), (2.27, 0.07), (2.3, 0.0), (2.24, -0.12), (2.1, -0.9)):
        for i, x in enumerate(xs):
            y = rise(x, min(z, 2.26)) + 0.03
            wave = 0.02 * math.sin(x * 6 + 1)
            turn.append((x * 1.0, max(0.0, y + up + wave * (up > 0)), min(2.3, z + (0.03 * math.sin(x * 4) if z < 1.7 else 0))))
    k = len(turn) // n
    for j in range(k - 1):
        for i in range(n - 1):
            q = [j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1]
            s.add([turn[a] for a in q], [[0, 1, 2, 3]], back if j < 5 else (0.05, 0.047, 0.042), 0.07)
    return s


HOME = {
    "blanket": (blanket, dict(px=512, grime=1.0, weld=True, sharp=180)),
    "rainbarrel": (rainbarrel, dict(px=512, grime=1.1, weld=False)),
    "dipper": (dipper, dict(px=128, grime=0.8, weld=False)),
}
