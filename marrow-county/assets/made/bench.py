"""What you make things out of: handles, heads, what ties them together, and what's on a workbench. Drawn the way guns.py
draws, in millimetres, with a handle standing up (u) and whatever's on the end of it facing forward (f).

  bench.py NAME [NAME ...] | --all     writes build/props/NAME.glb, .png and .json
"""
import math, os, random, sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import guns
from guns import KINDS, PART, loft, metal, plain, prism, solid, turned, wood

FLAT = (0.88, 1.12)
KINDS.update({
    "iron": lambda: metal("iron", (0.1, 0.094, 0.09), (0.3, 0.28, 0.26), 0.9, 0.8, FLAT),
    "zinc": lambda: metal("zinc", (0.27, 0.275, 0.28), (0.5, 0.49, 0.47), 0.75, 0.9, FLAT),
    "steel": lambda: metal("steel", (0.2, 0.195, 0.19), (0.52, 0.51, 0.49), 0.75, 1.0, FLAT),
    "edge": lambda: metal("edge", (0.56, 0.555, 0.54), (0.74, 0.73, 0.71), 0.3, 0.6, FLAT),
    "ash": lambda: wood("ash", "natural_walnut_veneer.jpg", (1.5, 1.32, 1.08), 260, (0, 0, 1), 0.4, FLAT),
    "leg": lambda: wood("leg", "american_walnut_veneer.jpg", (0.98, 0.62, 0.4), 210, (0, 0, 1), 0.45, FLAT),
    "grip": lambda: wood("grip", "american_walnut_veneer.jpg", (1.1, 0.72, 0.5), 90, (0, 0, 1), 0.35, FLAT),
    "deal": lambda: wood("deal", "stained_pine.jpg", (0.72, 0.62, 0.5), 420, (1, 0, 0), 0.5, FLAT),
    "duct": lambda: plain("duct", (0.29, 0.3, 0.31), 0.3, FLAT),
    "cloth": lambda: plain("cloth", (0.46, 0.4, 0.33), 0.5, FLAT),
    "stone": lambda: plain("stone", (0.34, 0.325, 0.3), 0.35, FLAT),
    "red": lambda: metal("red", (0.3, 0.045, 0.035), (0.34, 0.31, 0.29), 0.5, 0.9, FLAT),
    "tin": lambda: metal("tin", (0.12, 0.17, 0.13), (0.4, 0.39, 0.37), 0.8, 0.9, FLAT),
})
rng = random.Random(7)


def move(o, fn):
    for v in o.data.vertices:
        v.co = fn(*v.co)
    o.data.update()
    return o


def lathe(prof, kind, sides=20, r=0.0, f=0.0, bevel=0.0):
    """Off a lathe, standing up: prof in (radius, u)"""
    o = turned(prof, 0, kind, sides, 0, bevel)
    return move(o, lambda x, y, z: (r + x, f - z, y))


def across(prof, kind, u=0.0, f=0.0, sides=20, bevel=0.0):
    """Off a lathe, lying from left to right: prof in (radius, r)"""
    o = turned(prof, 0, kind, sides, 0, bevel)
    return move(o, lambda x, y, z: (y, f + x, u + z))


def box(r0, r1, f0, f1, u0, u1, kind, bevel=1.5):
    v = [(r, f, u) for r in (r0, r1) for f in (f0, f1) for u in (u0, u1)]
    return solid(v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], kind, bevel)


def ring(points, q, kind, sides=6, closed=False):
    """A bent wire through some points"""
    P = np.array(points, float)
    n = len(P)
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    if not closed:
        T[0], T[-1] = P[1] - P[0], P[-1] - P[-2]
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    N = np.cross(T, [0.3, 0.2, 0.93])
    bad = np.linalg.norm(N, axis=1) < 0.2
    N[bad] = np.cross(T[bad], [1, 0, 0])
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    B = np.cross(T, N)
    v = [tuple(P[k] + q * (math.cos(a) * N[k] + math.sin(a) * B[k])) for k in range(n) for a in (2 * math.pi * s / sides for s in range(sides))]
    g = [[k * sides + s, k * sides + (s + 1) % sides, ((k + 1) % n) * sides + (s + 1) % sides, ((k + 1) % n) * sides + s] for k in range(n if closed else n - 1) for s in range(sides)]
    if not closed:
        g += [list(range(sides)), list(range((n - 1) * sides, n * sides))]
    return solid(v, g, kind)


# ------------------------------------------------------------------ handles, their feet on the ground

def leg():
    # off a kitchen table: square where it met the frame, turned below that, and the screw that held it still in the end
    box(-25, 25, -25, 25, 395, 545, "leg", 3)
    lathe([(17, 0), (21, 8), (21, 26), (15, 40), (17, 60), (22, 180), (25, 300), (24, 340), (17, 356), (25, 368), (25, 378), (18, 388), (24, 397)], "leg", 18)
    lathe([(4, 540), (4, 572), (1.5, 578)], "steel", 8)


def pipe():
    lathe([(16.5, 0), (16.5, 752)], "zinc", 16)
    lathe([(22, 6), (23, 9), (23, 50), (22, 53)], "iron", 16, bevel=1)
    lathe([(17.4, 712), (17.4, 752), (14, 752), (14, 742)], "iron", 16)
    for k in range(5):
        lathe([(16.6, 716 + k * 7), (18, 718 + k * 7), (16.6, 720 + k * 7)], "steel", 14)


def haft():
    # a felling axe's, with a swell at the foot of it and nothing on the other end but a split where the wedge was
    out = []
    for u, half, deep, lean in ((0, 15, 30, 10), (14, 17, 34, 8), (40, 15, 27, 4), (90, 13.5, 21, 0), (250, 14, 21, -8), (430, 14, 22, -9), (600, 14, 25, -3), (700, 14, 29, 0), (800, 13, 30, 0)):
        ring_ = []
        for k in range(18):
            a = 2 * math.pi * k / 18
            ring_.append((half * math.cos(a), lean + deep * math.sin(a) * (0.94 if math.sin(a) > 0 else 1.05), u))
        out.append(ring_)
    loft(out, "ash")
    box(-1.6, 1.6, -26, 26, 770, 801.5, "dark", 0)


def pole():
    lathe([(12, 0), (15, 6), (15.5, 400), (16, 1000), (15, 1500), (14.5, 1655), (12, 1662)], "ash", 14)
    lathe([(16.4, 0), (16.8, 60), (16, 62)], "iron", 14)


# ------------------------------------------------------------------ heads: nought is the top of the handle

def weight():
    # out of a window frame: cast iron, with an eye in one end. It's lashed across, against the side of the handle
    o = lathe([(6, -128), (17, -126), (25, -116), (25.5, 60), (25, 112), (20, 128), (13, 134), (11, 150), (7, 158), (1, 160)], "iron", 18)
    move(o, lambda x, y, z: (42 + x, z + 14, y - 34))
    o = across([(9, -30), (9, 30)], "dark", 0, 0, 10)
    move(o, lambda x, y, z: (42 + x * 0.42, y * 0.7 + 158, z * 0.7 - 34))


def saw():
    # ten inches of it, let into the end of the handle and pinned
    n, R = 30, 128
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        w = 2 * math.pi / n
        q = R * (0.9 if 11 <= k <= 13 else 1)  # (it's hit a nail or two)
        out += [(math.cos(a) * (R - 13), math.sin(a) * (R - 13)), (math.cos(a + 0.12 * w) * q, math.sin(a + 0.12 * w) * q), (math.cos(a + 0.42 * w) * (q - 3), math.sin(a + 0.42 * w) * (q - 3))]
    prism([(52 + x, 34 + y) for x, y in out], -2.4, 2.4, "steel", 0.8, 1)
    across([(46, -3.1), (47, -2.8), (47, 2.8), (46, 3.1)], "zinc", 34, 52, 24)
    across([(12, -3.6), (12, 3.6)], "dark", 34, 52, 14)
    across([(5, -24), (6.5, -22), (6.5, 22), (5, 24)], "iron", -14, 4, 8)
    across([(5, -24), (6.5, -22), (6.5, 22), (5, 24)], "iron", -40, 0, 8)


def knife():
    # the cannery's: a long thin blade, and a handle that's been washed ten thousand times
    o = loft([[(9 * math.cos(a) * s, 6 + 14 * math.sin(a) * t, u) for a in (2 * math.pi * k / 14 for k in range(14))] for u, s, t in ((-128, 0.8, 0.85), (-118, 1, 1.05), (-70, 1, 0.9), (-20, 1, 1), (2, 0.9, 1), (6, 0.8, 0.9))], "grip")
    move(o, lambda x, y, z: (24 + x, y, z))
    for u in (-96, -34):
        across([(3, 14.5), (3.6, 15), (3.6, 33), (3, 33.5)], "brass", u, 6, 8)
    back = [(-8, 4), (-9, 60), (-7, 130), (0, 190), (12, 226)]
    front = [(20, 6), (24, 40), (25, 110), (22, 170), (14, 224)]
    n = len(back)
    v = [(24 + s * 2.2, f, u) for s in (-1, 1) for f, u in back] + [(24, f, u) for f, u in front] + [(24 + s * 2.2, f * 0.45 + b * 0.55, u * 0.45 + c * 0.55) for s in (-1, 1) for (f, u), (b, c) in zip(front, back)]
    g, e = [], []
    for k in range(n - 1):
        g += [[k, k + 1, 3 * n + k + 1, 3 * n + k], [n + k, 4 * n + k, 4 * n + k + 1, n + k + 1], [k, n + k, n + k + 1, k + 1]]
        e += [[3 * n + k, 3 * n + k + 1, 2 * n + k + 1, 2 * n + k], [4 * n + k, 2 * n + k, 2 * n + k + 1, 4 * n + k + 1]]
    g += [[0, 3 * n, 2 * n, 4 * n, n]]
    solid(v, g, "steel")
    solid(v, e, "edge")


def spikes():
    # four inch nails, right through, at all angles. Nought is a little way down from the top
    for k in range(11):
        a, u = k * 2.4 + rng.uniform(-0.2, 0.2), -10 - k * 15
        lean = rng.uniform(-0.22, 0.22)
        o = turned([(0.3, 66), (2.6, 58), (2.6, -30), (6, -31), (6, -33), (1, -33.5)][::-1], 0, "steel", 7)
        c, s = math.cos(a), math.sin(a)
        move(o, lambda x, y, z: (c * y - s * x, s * y + c * x, u + z + y * lean))


# ------------------------------------------------------------------ what holds it on: nought is the middle of the lashing

def lash_tape():
    prof = [(21, -62)]
    for k in range(7):
        prof += [(25 + rng.uniform(-1, 2.5), -60 + k * 17), (26 + rng.uniform(-1, 2.5), -46 + k * 17), (23.5, -44 + k * 17)]
    lathe(prof + [(21, 60)], "duct", 16)
    box(-8, 9, 22, 30, 22, 58, "duct", 2)


def lash_rags():
    rings = []
    for k in range(17):
        u = -66 + k * 8.2
        q = 25 + 5 * math.sin(k * 2.1) + (2 if k % 3 == 0 else 0) - (5 if k in (0, 16) else 0)
        rings.append([((q + rng.uniform(-1.6, 1.6)) * math.cos(a), (q + rng.uniform(-1.6, 1.6)) * math.sin(a), u + 6 * math.sin(a + k * 0.4)) for a in (2 * math.pi * s / 16 for s in range(16))])
    loft(rings, "cloth")
    guns.ball(20, 24, 4, 13, "cloth", 9)
    for s in (-1, 1):
        loft([[(20 + s * (4 + 9 * t) + 7 * math.cos(a), 28 + 5 * t + 2.4 * math.sin(a), -2 - 62 * t) for a in (2 * math.pi * k / 8 for k in range(8))] for t in (0, 0.5, 1)], "cloth")


def lash_wire():
    pts, turns = [], 9
    for k in range(turns * 14):
        a = 2 * math.pi * k / 14
        q = 21.5 + rng.uniform(-0.5, 1.4)
        pts.append((q * math.cos(a), q * math.sin(a), -48 + 96 * k / (turns * 14) + 5 * math.sin(a) * (1 if (k // 14) % 2 else -1)))
    ring(pts, 2.5, "zinc", 5)
    ring([(20, 6, 0), (30, 12, 3), (36, 18, 2), (41, 21, -2)], 2.6, "zinc", 5)
    ring([(20, 9, 5), (30, 14, 0), (36, 17, 5), (43, 17, 6)], 2.6, "zinc", 5)


# ------------------------------------------------------------------ and what's lying about

def wire():
    # fence wire, a coil of it, on its side
    for c in range(7):
        q, h, off = 92 + rng.uniform(-9, 9), rng.uniform(6, 30), rng.uniform(0, 6)
        ring([(q * math.cos(a) + off, q * math.sin(a) - off, h + 4 * math.sin(3 * a + c)) for a in (2 * math.pi * k / 26 for k in range(26))], 2.7, "zinc", 5, True)
    for a in (0.6, 2.7, 4.8):
        o = turned([(17, -9), (18.5, 0), (17, 9)], 0, "zinc", 10)
        move(o, lambda x, y, z: (math.cos(a) * (92 + x) - math.sin(a) * y, math.sin(a) * (92 + x) + math.cos(a) * y, 18 + z))


def benchkit():
    """Along the back of a bench: a board with a few things still hung on it, a grindstone bolted down at the front, and tins.
    Everything's drawn where it stands on a bench top 900 wide, whose front is forward"""
    for k in range(3):
        box(-470, 470, -232, -214, 6 + k * 118, 118 + k * 118, "deal", 3)
    for r in (-440, 430):
        box(r, r + 36, -214, -196, 0, 372, "deal", 3)
    # a saw with half its teeth, a brace, a pair of pincers, and two nails with nothing on them
    v = [(-300, 304), (-296, 246), (60, 214), (62, 226), (60, 290)]
    o = prism([(a, b) for a, b in v], -2, 2, "steel", 0.5, 1)
    move(o, lambda x, y, z: (y + 60, -206 + x, z + 28))
    o = prism([(-372, 330), (-372, 238), (-352, 226), (-292, 244), (-292, 318), (-318, 336)], -9, 9, "grip", 5)
    move(o, lambda x, y, z: (y + 60, -200 + x, z + 22))
    ring([(230, -196, 330), (230, -190, 290), (262, -182, 282), (262, -182, 196), (230, -190, 188), (230, -192, 120)], 6, "steel", 8)
    lathe([(4, 196), (15, 204), (17, 236), (14, 270), (5, 278)], "grip", 12, 262, -182)
    lathe([(4, 326), (22, 332), (24, 344), (16, 356), (3, 360)], "grip", 14, 230, -196)
    for s in (-1, 1):
        ring([(350 + s * 22, -196, 170), (350 + s * 20, -194, 240), (350 - s * 5, -194, 290), (350 - s * 15, -194, 312), (350 - s * 2, -194, 330)], 6, "iron", 7)
    for r in (-20, 150):
        ring([(r, -214, 322), (r, -190, 326)], 2.6, "iron", 6)
    # the stone: a hand-cranked grinder
    box(-376, -314, 112, 198, 0, 14, "iron", 3)
    box(-368, -322, 124, 186, 10, 56, "red", 6)
    box(-364, -326, 108, 202, 40, 92, "red", 10)
    across([(8, -426), (8, -308)], "steel", 118, 156, 10)
    across([(30, -372), (34, -368), (34, -326), (30, -322)], "red", 104, 156, 18)
    across([(60, -412), (63, -409), (63, -388), (60, -385)], "stone", 118, 156, 26)
    across([(16, -416), (16, -382)], "iron", 118, 156, 12)
    ring([(-312, 156, 118), (-300, 156, 118), (-296, 188, 60), (-296, 194, 44)], 6, "steel", 8)
    across([(8, -292), (13, -286), (13, -240), (7, -234)], "grip", 44, 194, 12)
    # tins of things, and an oil can
    for r, f, q, h, kind in ((60, -140, 38, 96, "tin"), (150, -152, 38, 96, "tin"), (330, -130, 44, 60, "red")):
        lathe([(q, 0), (q, h), (q - 3, h), (q - 3, h - 14), (1, h - 14)], kind, 18, r, f)
        for z in (3, h * 0.33, h * 0.66, h - 1):
            lathe([(q, z - 1.6), (q + 1.8, z), (q, z + 1.6)], kind, 18, r, f)
    for k in range(9):
        a, b = rng.uniform(0, 6.28), rng.uniform(4, 24)
        x, y = 60 + b * math.cos(a), -140 + b * math.sin(a)
        ring([(x, y, 70), (x + 7 * math.cos(a), y + 7 * math.sin(a), 118 + rng.uniform(-8, 14))], 2.4, "steel", 5)
    lathe([(46, 0), (46, 6), (40, 42), (10, 60), (8, 70)], "zinc", 18, -120, -130)
    ring([(-120, -130, 66), (-104, -122, 104), (-70, -104, 140)], 3.6, "zinc", 7)
    # and what the last one was working on: a bit of a handle, sawn half through, in its own dust
    o = lathe([(15, 0), (16, 150), (15, 236)], "ash", 14)
    move(o, lambda x, y, z: (20 + z, 40 + x + z * 0.25, 16 + y))


guns.GUNS = {
    "leg": (leg, dict(px=512, ao=0.45, tris=1500)),
    "pipe": (pipe, dict(px=512, ao=0.4, tris=1200)),
    "haft": (haft, dict(px=512, ao=0.4, tris=900)),
    "pole": (pole, dict(px=512, ao=0.35, tris=600)),
    "weight": (weight, dict(px=256, ao=0.45, tris=900)),
    "saw": (saw, dict(px=512, ao=0.4, tris=1800)),
    "knife": (knife, dict(px=256, ao=0.4, tris=900)),
    "spikes": (spikes, dict(px=256, ao=0.3, tris=1600)),
    "lash_tape": (lash_tape, dict(px=256, ao=0.45, tris=800)),
    "lash_rags": (lash_rags, dict(px=256, ao=0.5, tris=900)),
    "lash_wire": (lash_wire, dict(px=256, ao=0.5, tris=1300)),
    "wire": (wire, dict(px=256, ao=0.5, tris=2200)),
    "benchkit": (benchkit, dict(px=1024, ao=0.5, tris=7000)),
}

if __name__ == "__main__":
    os.makedirs(guns.props.OUT, exist_ok=True)
    args = sys.argv[1:]
    for n in (list(guns.GUNS) if "--all" in args else args):
        try:
            guns.one(n)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("FAILED", n, repr(e)[:300], flush=True)
