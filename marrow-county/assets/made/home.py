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


HOME = {
    "rainbarrel": (rainbarrel, dict(px=512, grime=1.1, weld=False)),
    "dipper": (dipper, dict(px=128, grime=0.8, weld=False)),
}
