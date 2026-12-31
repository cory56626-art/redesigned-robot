"""What's come up down the front of the sexton: a bell, near enough. He's rung one twice a day for forty years.

  sexton.py           fits it to him; writes build/props/sexton.glb, build/people/sexton.png (preview, on the body) and
                      src/shared/Sexton.luau (where each piece sits)

Three pieces, and they all hang from his collarbones. The bell itself, ribbed like a shell; the dark in it; and the tongue.
(Stone, over a black coat. There's nothing of him to be seen in there.)
"""
import math, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crust
from crust import lump, slab

AROUND, RIBS = 54, 18
# how far down it is, and how wide it is there: round at the shoulder, near enough straight at the waist, and out at the lip
SHAPE = ((0.0, 0.22), (0.02, 0.40), (0.06, 0.53), (0.12, 0.61), (0.20, 0.645), (0.45, 0.68), (0.62, 0.725), (0.76, 0.80), (0.86, 0.90), (0.94, 1.02), (0.975, 1.07), (1.0, 1.05))
BANDS = ((0.17, 0.030), (0.215, 0.022), (0.78, 0.030), (0.945, 0.045))  # and rings run round it, as they do
TALL, DEEP = 1.92, 0.84


def wide(u):
    return float(np.interp(u, [a for a, _ in SHAPE], [b for _, b in SHAPE]))


def where(joints):
    neck = np.array(joints["neck_01"][0])
    return np.array([0.0, neck[1] + 0.36, neck[2] - 0.10])


def shell(top, inside, r):
    """It leans out from him as it goes down, and it's not as deep as it's wide"""
    v, f = [], []
    phase = r.uniform(0, 6.28, 4)
    rows = np.array(sorted({0.0, 0.02, 0.06, 0.12, 1.0} | {x for a, _ in BANDS for x in (a - 0.022, a - 0.010, a + 0.010, a + 0.022)} | set(np.linspace(0.27, 0.73, 5)) | {0.84, 0.895, 0.98}))
    if inside:
        rows = np.array([0.0, 0.12, 0.5, 0.8, 1.0])  # (you can't see much of that)
    around = 18 if inside else AROUND
    for u in rows:
        for k in range(around):
            a = 2 * math.pi * k / around
            rib = 0.5 + 0.5 * math.cos(a * RIBS)
            w = wide(u)
            band = max(h * (abs(u - at) < 0.013) for at, h in BANDS)
            between = 1.0 if 0.24 < u < 0.755 else 0.55 if 0.80 < u < 0.92 else 0.0
            w += band if band else 0.092 * between * (rib ** 0.6 - 0.45)  # ribbed between the rings, like something off a rock
            w *= 1 + 0.012 * math.sin(a * 2 + phase[0]) + 0.010 * math.sin(a * 3 + phase[1] + u * 2)
            if inside:
                w = wide(u) - (0.10 if u < 0.95 else 0.13)
            z = -TALL * u * (0.985 if inside else 1)
            if u == 1.0:
                z -= 0.022 * math.sin(a * 5 + phase[3]) + 0.014 * math.sin(a * 11)
            v.append(top + (math.sin(a) * w, 0.14 * u + math.cos(a) * w * DEEP, z))
    for i in range(len(rows) - 1):
        for k in range(around):
            a, b = i * around + k, i * around + (k + 1) % around
            q = [a, a + around, b + around, b]
            f.append(q[::-1] if inside else q)
    n = len(v)
    v.append(top + (0, 0, 0.03 if not inside else -0.06))
    for k in range(around):
        f.append([n, k, (k + 1) % around] if not inside else [n, (k + 1) % around, k])
    return np.array(v), f


def tongue(top, r):
    """What does the ringing. It stops short of the lip: there's no seeing it from anywhere but underneath, till the bell's gone"""
    n = 8
    v, f = [], []
    rows = [(0.0, 0.03), (0.02, 0.10), (0.10, 0.11), (0.14, 0.06), (0.40, 0.05), (0.90, 0.055), (1.14, 0.06), (1.19, 0.16), (1.28, 0.245), (1.42, 0.25), (1.53, 0.18), (1.56, 0.07)]
    for d, w in rows:
        for k in range(n):
            a = 2 * math.pi * k / n
            v.append(top + (math.cos(a) * w, 0.075 * d + math.sin(a) * w, -d))
    for i in range(len(rows) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            f.append([a, b, b + n, a + n][::-1])
    f.append(list(range(n)))
    f.append([(len(rows) - 1) * n + k for k in range(n)][::-1])
    return np.array(v), f


def plates(joints, pieces):
    r = np.random.default_rng(47)
    top = where(joints)
    print("COLLAR", top)
    same = np.random.default_rng(48)
    out = shell(top, False, same)
    same = np.random.default_rng(48)
    inn = shell(top, True, same)
    # the lip: thick, and turned in
    lip = out[0][-1 - AROUND:-1]
    mid = lip.mean(0)
    lv = np.concatenate([lip, lip + (mid - lip) * 0.15 + (0, 0, 0.02)])
    lf = [[k, AROUND + k, AROUND + (k + 1) % AROUND, (k + 1) % AROUND] for k in range(AROUND)]
    # and where it's come out of him: up over the collar and out along the shoulders
    rad = np.array([0.62, 0.42, 0.40])
    hold = top + (0, -0.30, -0.10)
    lots = [out, (lv, lf)]
    for az, el, w, h in ((0, 20, 0.52, 0.44), (-34, 16, 0.50, 0.50), (34, 18, 0.50, 0.50), (-66, 14, 0.46, 0.54), (66, 12, 0.46, 0.54), (-18, 48, 0.44, 0.40), (20, 46, 0.44, 0.40)):
        a, b = slab(r, hold, rad, az + r.normal(0, 4), el, w, h, 0.09, 0.22, roll=r.uniform(-14, 14))
        lots.append((a, b))
    lots += [lump(r, hold, rad * 1.05, az, el, s) for az, el, s in ((-48, 30, 0.09), (52, 32, 0.08), (4, 34, 0.10))]
    return {"bell": ("Chest", lots), "hollow": ("Chest", [inn]), "tongue": ("Chest", [tongue(top + (0, 0.03, -0.10), r)])}


if __name__ == "__main__":
    crust.main("sexton", plates, "bellwether_sexton", "Written by assets/people/sexton.py. Where the bell sits, and what's in it, from the bone they ride on.",
               [((0.4, 12.0, 3.6), (0, 0, 3.3), 52), ((8.4, 8.0, 3.8), (0, 0, 3.3), 52), ((-2.4, 6.4, 0.9), (0, 0, 3.6), 52), ((-6.0, -8.8, 4.4), (0, 0, 3.3), 52)],
               tints={"bell": ("growth", None, (0.60, 0.555, 0.455), {"cracks": 2.6, "cracked": 0.45}), "hollow": ("cloth", None, (0.020, 0.018, 0.016), {"clean": 0.8}), "tongue": ("growth", None, (0.50, 0.47, 0.39), {"cracks": 4.0, "cracked": 0.3})},
               soft=("bell", "hollow"))
