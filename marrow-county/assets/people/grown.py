"""What the county grows once it's learnt how it dies: each lot comes off by itself, and rides stiffly on one bone.

  grown.py [LOOK]     fits them to that body (resident_logger unless told otherwise); writes build/props/grown.glb,
                      build/people/grown.png (preview, on the body) and src/shared/Grown.luau (where each one sits)

A breastplate; casts round the shins; clubs where the hands were; and scabs. (The skullcaps are a Crusted's.)
"""
import math, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crust
from crust import lump, slab, unit


def girth(pieces, c, axes, lo, hi, most=0.9):
    """How far it is round a part of the body, sideways and front to back: whatever they're wearing"""
    v = np.concatenate([np.asarray(p.v) for p in pieces]) - c
    q = v @ np.array(axes).T
    q = q[(q[:, 2] > lo) & (q[:, 2] < hi) & (np.abs(q[:, 0]) < most) & (np.abs(q[:, 1]) < most)]
    return np.percentile(np.abs(q[:, 0]), 96), np.percentile(np.abs(q[:, 1]), 96), float(np.median(q[:, 1]))


def limb(a, b):
    """Stood on end: up it is toward the body, and the front of it is still the front"""
    z = unit(a - b)
    y = unit(np.array([0, 1.0, 0]) - z * z[1])
    return np.array([np.cross(y, z), y, z])


def plates(joints, pieces):
    r = np.random.default_rng(11)
    j = lambda x, k=4: x + r.normal(0, k)
    J = lambda n: np.array(joints[n][0])
    out = {}
    # the breast. It goes from the collarbones to the bottom of the ribs, and half way round each side
    top, low = J("neck_01"), J("spine_01")
    mid = np.array([0, (top[1] + low[1]) / 2, low[2] + (top[2] - low[2]) * 0.56])
    gx, gy, _ = girth(pieces, mid, np.eye(3), -0.5, 0.45, 0.75)
    print("GIRTH chest", gx, gy, mid)
    rad = np.array([min(gx, 0.66) * 1.02, gy * 1.04, 0.98])
    g = []
    for el, n, w, h, k in ((-44, 3, 0.56, 0.50, 1.0), (-16, 4, 0.54, 0.56, 1.03), (14, 4, 0.58, 0.58, 1.07), (40, 3, 0.62, 0.52, 1.12)):
        for i in range(n):
            az = (i - (n - 1) / 2) * (40 if n == 4 else 46)
            g.append(slab(r, mid, rad * k, j(az), j(el), w * r.uniform(0.95, 1.15), h * r.uniform(0.95, 1.15), 0.085, 0.24, roll=r.uniform(-16, 16)))
    g += [lump(r, mid, rad * 1.06, az, el, s) for az, el, s in ((-30, -26, 0.09), (22, 24, 0.10), (52, -2, 0.08))]
    out["breast"] = ("Chest", g)
    for side, l, s in ((1, "r", "R"), (-1, "l", "L")):
        # the shin, from under the knee to over the boot, all the way round
        a, b = J("calf_" + l), J("foot_" + l)
        ax = limb(a, b)
        long = np.linalg.norm(a - b)
        c = (a + b) / 2
        gx, gy, oy = girth(pieces, c, ax, -long * 0.3, long * 0.3, 0.42)
        print("GIRTH shin", l, gx, gy, oy, long)
        rad = np.array([gx * 1.02, gy * 1.02, long * 0.62])
        at = np.array([0, oy * 0.6, -long * 0.03])
        g = []
        for el, n, w, h, k in ((-46, 4, 0.40, 0.46, 1.10), (-12, 5, 0.38, 0.52, 1.06), (26, 4, 0.44, 0.56, 1.14)):
            for i in range(n):
                g.append(slab(r, at, rad * k, j(i * 360 / n + el), j(el), w * r.uniform(0.95, 1.2), h * r.uniform(0.95, 1.2), 0.08, 0.22, roll=r.uniform(-14, 14)))
        g += [lump(r, at, rad * 1.1, az, el, z) for az, el, z in ((20, -8, 0.08), (160, 20, 0.08))]
        out["shin" + s] = ("Calf" + s, [(v @ ax + c, f) for v, f in g])
        # and the forearm, thicker the nearer it gets to where the hand was
        a, b = J("lowerarm_" + l), J("hand_" + l)
        ax = limb(a, b)
        long = np.linalg.norm(a - b)
        c = a + (b - a) * 0.5
        gx, gy, oy = girth(pieces, c, ax, -long * 0.3, long * 0.3, 0.34)
        print("GIRTH arm", l, gx, gy, oy, long)
        g = []
        thin, fat = np.array([gx * 1.05, gy * 1.05, long * 0.55]), np.array([0.36, 0.36, 0.50])
        fist = np.array([0, 0, -long * 0.5 - 0.24])
        for i in range(4):
            g.append(slab(r, np.array([0, 0, 0.05]), thin * 1.08, j(i * 90 + 20), j(10), 0.36, 0.56, 0.08, 0.26, roll=r.uniform(-14, 14)))
        for el, n, w, h, k in ((-52, 4, 0.42, 0.44, 1.0), (-8, 5, 0.44, 0.52, 1.04), (38, 5, 0.42, 0.50, 1.06)):
            for i in range(n):
                g.append(slab(r, fist, fat * k, j(i * 360 / n + el), j(el), w * r.uniform(0.95, 1.2), h * r.uniform(0.95, 1.2), 0.10, 0.20, roll=r.uniform(-18, 18)))
        g += [lump(r, fist, fat * 1.08, az, el, z) for az, el, z in ((0, -40, 0.13), (120, -30, 0.12), (230, -20, 0.14), (300, 20, 0.10))]
        out["club" + s] = ("LoArm" + s, [(v @ ax + c, f) for v, f in g])

    # scabs: small and thin and a great many of them, wherever there was anything to cut
    def scabs(c, rad, ax, spots, size):
        got = []
        for az, el in spots:
            z = size * r.uniform(0.7, 1.35)
            v, f = slab(r, np.zeros(3), rad * 1.01, j(az, 8), j(el, 6), z, z * r.uniform(0.7, 1.2), 0.045, r.uniform(0.02, 0.28), roll=r.uniform(-60, 60))
            got.append((v @ ax + c, f))
        return got
    gx, gy, _ = girth(pieces, mid, np.eye(3), -0.5, 0.45, 0.75)
    rad = np.array([min(gx, 0.66), gy, 0.98])
    spots = [(az + r.uniform(-14, 14), el) for el in (-38, -10, 16, 42) for az in range(-160, 181, 52)]
    out["scabA"] = ("Chest", scabs(mid, rad, np.eye(3), spots, 0.34))
    for name, bone, p, q in (("scabB", "ThighR", "thigh_r", "calf_r"), ("scabC", "UpArmL", "upperarm_l", "lowerarm_l"), ("scabD", "ThighL", "thigh_l", "calf_l"), ("scabE", "UpArmR", "upperarm_r", "lowerarm_r")):
        a, b = J(p), J(q)
        ax = limb(a, b)
        long = np.linalg.norm(a - b)
        c = (a + b) / 2
        gx, gy, oy = girth(pieces, c, ax, -long * 0.4, long * 0.05, 0.42 if "h" in bone[:2] else 0.30)
        if "h" in bone[:2]:
            gx, gy = min(gx, 0.29), min(gy, 0.32)  # (not the hem of a jacket)
        print("GIRTH", bone, gx, gy, oy)
        spots = [(az + r.uniform(-20, 20), el) for el in (-34, 0, 34) for az in range(0, 360, 90 if "Arm" in bone else 80)]
        out[name] = (bone, scabs(c + np.array([0, oy * 0.6, 0]) @ np.eye(3), np.array([gx, gy, long * 0.75]), ax, spots, 0.26 if "Arm" in bone else 0.32))
    return out


if __name__ == "__main__":
    crust.main("grown", plates, "resident_logger", "Written by assets/people/grown.py. Where what they've grown sits, from the bone it rides on.",
               [((0.6, 12.5, 3.6), (0, 0, 3.0), 62), ((9.4, 7.5, 4.2), (0, 0, 3.0), 62), ((-9.4, -7.5, 4.2), (0, 0, 3.0), 62), ((-2.6, 6.4, 4.6), (0, 0, 3.9), 58)])
