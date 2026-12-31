"""The bell from the church in Tallow. It's got up and walked out, and this is most of it.

  sexton.py           hangs it on him (wether.py first); writes build/props/sexton.glb, build/people/sexton.png (preview, on
                      the body) and src/shared/Sexton.luau (where each piece sits)

Three pieces, and his back carries all of them. The one half of the bell and the other, along the crack that's already in it;
and the beam it hung from, with the wheel the rope went round, stood up behind. Bronze, with forty years of rain down it, and
stone up over the edge of it at every corner, where there's a leg. It's made hanging straight up and down in the middle of
nowhere, the size it was, and then hung on him, the size it is.
"""
import math, os, sys, types
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crust
import wether
from crust import slab
from mathutils import Matrix, Vector

AROUND = 44
# how far down it is, and how wide it is there: round at the shoulder, near enough straight at the waist, and out at the lip
SHAPE = ((0.0, 0.30), (0.02, 0.56), (0.055, 0.80), (0.11, 0.97), (0.19, 1.055), (0.45, 1.13), (0.62, 1.21), (0.76, 1.34), (0.87, 1.52), (0.95, 1.71), (0.98, 1.78), (1.0, 1.755))
BANDS = ((0.150, 0.030), (0.185, 0.020), (0.70, 0.022), (0.735, 0.034), (0.77, 0.022), (0.935, 0.045))  # and rings run round it, as they do
SAYS = "I CALL THE LIVING"  # (the usual thing to put on one)
TALL = 3.38
TOP = np.array([0.0, 0.03, 7.36])
WHEEL, ROUND = np.array([0.10, -1.34, 7.02]), 2.02
BIG = 1.30
HANG = Matrix.Translation((0, 0, 7.30)) @ Matrix.Rotation(math.radians(-4), 4, "X") @ Matrix.Rotation(math.radians(2.5), 4, "Y") @ Matrix.Scale(BIG, 4) @ Matrix.Translation(-Vector(TOP))
# where each of his legs goes in under it: which way round, and how far up it the stone's got, there
LEGS = ((0.80, 0.50), (-0.80, 0.30), (2.42, 0.42), (-2.36, 0.24))
rot = lambda a: np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])


def wide(u):
    return float(np.interp(u, [a for a, _ in SHAPE], [b for _, b in SHAPE]))


def split(u):
    """Which way round the crack goes, so far down: once at the front, a bit to one side, and once behind"""
    z = u * 9
    jag = 0.16 * (abs((z % 2) - 1) - 0.5) + 0.07 * (abs((z * 2.3 % 2) - 1) - 0.5)
    return 0.42 + jag * 1.6, math.pi + 0.30 - jag * 1.5


def on(a, u, lift=0.0):
    w = wide(u) + lift
    return TOP + (math.sin(a) * w, math.cos(a) * w, -TALL * u)


def half(which, inside, r):
    """One side of it, from the crack at the front round to the crack at the back. Nothing about it's quite round any more"""
    rows = sorted({0.0, 0.02, 0.055, 0.11, 0.98, 1.0} | {x for a, _ in BANDS for x in (a - 0.014, a - 0.007, a + 0.007, a + 0.014)} | {0.28, 0.38, 0.48, 0.58, 0.65, 0.84, 0.89, 0.965})
    n = AROUND // 2 + 1
    if inside:
        rows, n = [0.0, 0.11, 0.35, 0.6, 0.8, 0.92, 1.0], 12
    v, f = [], []
    for u in rows:
        a, b = split(u)
        lo, hi = (a, b) if which else (b, a + 2 * math.pi)
        for k in range(n):
            t = lo + (hi - lo) * k / (n - 1)
            band = max(h * (abs(u - at) < 0.009) for at, h in BANDS)
            lift = band + 0.012 * math.sin(t * 2 + 1) + 0.010 * math.sin(t * 3 + u * 5) - (0.13 if inside else 0)
            if k in (0, n - 1):
                lift -= 0.012
            p = on(t, u, lift)
            if u > 0.97 and not inside:
                p[2] += 0.05 * max(0, math.sin(t * 5 + 0.7)) ** 6  # (it's been dropped, once)
            if inside:
                p[2] -= 0.10 * (1 - u)
            v.append(p)
    for i in range(len(rows) - 1):
        for k in range(n - 1):
            q = [i * n + k, (i + 1) * n + k, (i + 1) * n + k + 1, i * n + k + 1]
            f.append(q[::-1] if inside else q)
    return np.array(v), f


def rim(which):
    """What's between the inside of it and the outside: the lip, and the broken edge all the way up"""
    out, inn = half(which, False, None), half(which, True, None)
    v, f = [], []

    def strip(a, b):
        n = len(v)
        m = min(len(a), len(b))
        a = [a[round(i * (len(a) - 1) / (m - 1))] for i in range(m)]
        b = [b[round(i * (len(b) - 1) / (m - 1))] for i in range(m)]
        v.extend(a)
        v.extend(b)
        for i in range(m - 1):
            f.append([n + i, n + m + i, n + m + i + 1, n + i + 1])
            f.append([n + i + 1, n + m + i + 1, n + m + i, n + i][::1] if False else [n + i + 1, n + m + i + 1, n + m + i, n + i])
    no, ni = AROUND // 2 + 1, 12
    ov, iv = out[0], inn[0]
    ro, ri = len(ov) // no, len(iv) // ni
    strip([ov[(ro - 1) * no + k] for k in range(no)], [iv[(ri - 1) * ni + k] for k in range(ni)])
    for e_o, e_i in ((0, 0), (no - 1, ni - 1)):
        strip([ov[i * no + e_o] for i in range(ro)], [iv[i * ni + e_i] for i in range(ri)])
    return np.array(v), f


def bar(a, b, w, h, up=(0, 0, 1.0), taper=1.0, rough=0.0, r=None):
    """A length of something square"""
    a, b, up = np.array(a, float), np.array(b, float), np.array(up, float)
    way = (b - a) / np.linalg.norm(b - a)
    side = np.cross(way, up)
    side /= np.linalg.norm(side)
    up = np.cross(side, way)
    v = []
    for p, k in ((a, 1.0), (b, taper)):
        for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            j = r.normal(0, rough, 3) if r is not None and rough else 0
            v.append(p + side * s * w / 2 * k + up * t * h / 2 * k + j)
    return np.array(v), [[0, 1, 2, 3][::-1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]


def tube(path, rad, n=8):
    v, f = [], []
    path = [np.array(p, float) for p in path]
    for i, p in enumerate(path):
        way = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        way /= np.linalg.norm(way)
        x = np.cross(way, (0.3, 0.9, 0.2))
        x /= np.linalg.norm(x)
        y = np.cross(way, x)
        for k in range(n):
            a = 2 * math.pi * k / n
            v.append(p + (x * math.cos(a) + y * math.sin(a)) * rad)
    for i in range(len(path) - 1):
        for k in range(n):
            f.append([i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k])
    f.append(list(range(n))[::-1])
    f.append([(len(path) - 1) * n + k for k in range(n)])
    return np.array(v), f


def letters():
    """Cast into it, round the shoulder"""
    c = bpy.data.curves.new("says", "FONT")
    c.body, c.size, c.extrude, c.resolution_u, c.space_character = SAYS, 0.345, 0.034, 1, 1.12
    c.align_x = "CENTER"
    o = bpy.data.objects.new("says", c)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    v = np.array([x.co[:] for x in me.vertices])
    f = [list(p.vertices) for p in me.polygons]
    out = []
    for x, y, z in v:
        u = 0.315 - y / TALL
        w = wide(u)
        # (reading left to right from in front of him: his right is on your left)
        out.append(on(-x / 1.09 * -1 * -1 + 0.0, u, z + 0.008))
    return np.array(out), f


def parts(lots, pick):
    """Whichever of them has its middle on that side of the crack"""
    out = []
    for v, f in lots:
        c = v.mean(0) - TOP
        a, u = math.atan2(c[0], c[1]) % (2 * math.pi), min(1, max(0, -c[2] / TALL))
        lo, hi = split(u)
        if (lo <= a < hi) == bool(pick):
            out.append((v, f))
    return out


def shells(v, f):
    """Each letter by itself"""
    n = len(v)
    of = list(range(n))

    def root(i):
        while of[i] != i:
            of[i] = of[of[i]]
            i = of[i]
        return i
    for q in f:
        for i in q[1:]:
            of[root(i)] = root(q[0])
    lots = {}
    for q in f:
        lots.setdefault(root(q[0]), []).append(q)
    out = []
    for qs in lots.values():
        used = sorted({i for q in qs for i in q})
        m = {a: k for k, a in enumerate(used)}
        out.append((v[used], [[m[i] for i in q] for q in qs]))
    return out


def thick(a, u):
    """How much of it has gone under, there: up from every leg, and not much in between; and down off the crown"""
    away = lambda at: np.angle(np.exp(1j * (a - at)))
    out = np.clip((u - 0.90) / 0.10, 0, 1) * (0.45 + 0.45 * np.sin(a * 3 + 1.2) * np.sin(a * 1.7))
    for at, up in LEGS:
        wide_ = 0.24 + 0.34 * np.clip((u - up) / (1 - up), 0, 1)  # (wider the further down it is)
        out = np.maximum(out, 1.25 * np.exp(-(away(at) / wide_) ** 2) * np.clip((u - up) / 0.16, 0, 1))
    return np.maximum(out, np.exp(-(away(0.95) / 0.55) ** 2) * np.clip((0.20 - u) / 0.12, 0, 1) * 0.9)


def climb(which):
    """And the rocks that have gone up it with that, biggest at the bottom, let into the side of it"""
    r = np.random.default_rng(31)
    out = []
    for at, up in LEGS:
        u = 0.97
        while u > up + 0.04:
            k = (u - up) / (1 - up)
            n = 3 if k > 0.7 else 2 if k > 0.3 else 1
            for i in range(n):
                size = (0.16 + 0.34 * k) * r.uniform(0.75, 1.15)
                a = at + (i - (n - 1) / 2) * (0.30 + 0.06 * k) + r.normal(0, 0.05)
                turn = np.linalg.qr(r.normal(size=(3, 3)))[0]
                v, f = wether.rock(r, on(a, min(0.99, u + r.normal(0, 0.02)), size * 0.10), np.array([1.0, 0.85, 0.92]) * size, turn, 11)
                out.append((v, [list(q) for q in f]))
            u -= 0.10 + 0.07 * k
    return parts(out, which)


def grown(which):
    """What's come up over it: plates of it, one against the next, that ride up where they meet"""
    from scipy.spatial import cKDTree
    import trimesh
    r = np.random.default_rng(61 + which)
    nu, na = 84, 96
    A, U, idx = [], [], {}
    for i in range(nu):
        u = i / (nu - 1)
        a, b = split(u)
        lo, hi = (a, b) if which else (b, a + 2 * math.pi)
        for k in range(na):
            A.append(lo + (hi - lo) * k / (na - 1))
            U.append(u)
    A, U = np.array(A), np.array(U)
    base = np.array([on(a, u) for a, u in zip(A, U)])
    out = np.stack([np.sin(A), np.cos(A), np.where(U < 0.12, 1.2, 0.0)], 1)
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    wob = sum(np.sin(base @ r.normal(size=3) * s + r.uniform(0, 6)) * w for s, w in ((3, 0.10), (6, 0.09), (11, 0.05)))
    m = thick(A, U) + wob
    size = 0.40
    pts = []
    for i in r.permutation(len(base)):
        if all(np.linalg.norm(base[i] - q) > size * r.uniform(0.55, 1.15) for q in pts):
            pts.append(base[i])
        if len(pts) > 260:
            break
    C = np.array(pts)
    warp = np.stack([np.sin(base @ r.normal(size=3) * 5 + s) for s in range(3)], 1) * 0.045
    dd, ci = cKDTree(C).query(base + warp, k=2)
    edge = np.clip((dd[:, 1] - dd[:, 0]) / (size * 0.20), 0, 1)
    high = r.uniform(0.35, 1.15, len(C))[ci[:, 0]]
    tilt = r.normal(0, 0.32, (len(C), 3))[ci[:, 0]]
    lift = np.clip((m - 0.30) * 2.2, 0, 1) * (0.06 + 0.15 * high) * (0.35 + 0.65 * edge) + ((base - C[ci[:, 0]]) * tilt).sum(1) * 0.5 * edge
    pos = base + out * np.maximum(lift, 0.0)[:, None] + out * 0.004
    keep = m > 0.30
    f = []
    for i in range(nu - 1):
        for k in range(na - 1):
            q = [i * na + k, (i + 1) * na + k, (i + 1) * na + k + 1, i * na + k + 1]
            n = sum(keep[j] for j in q)
            if n == 4:
                f.append(q)
    used = sorted({i for q in f for i in q})
    ix = {a: k for k, a in enumerate(used)}
    v = pos[used]
    f = [[ix[i] for i in q] for q in f]
    # (its edge goes down into the bell, all the way round)
    count = {}
    for q in f:
        for a, b in zip(q, q[1:] + q[:1]):
            count[(a, b)] = 1
    rimmed = {a for a, b in count if (b, a) not in count} | {b for a, b in count if (b, a) not in count}
    for k in rimmed:
        i = used[k]
        v[k] = base[i] - out[i] * 0.03
    return v, f


def fringe(which, r):
    """And it hangs down off the edge, like something off a gutter"""
    lots = []
    n = 30
    for k in range(n):
        a = 2 * math.pi * (k + r.uniform(-0.3, 0.3)) / n
        p = on(a, 0.985, -0.05)
        long = r.uniform(0.18, 0.44) * (0.75 + 0.5 * (0.5 + 0.5 * math.cos(a))) * (1.6 if r.random() < 0.25 else 1)
        if min(a % (2 * math.pi), -a % (2 * math.pi)) < 0.4:
            long = min(long, 0.16)  # (or you'd never see his face)
        w = r.uniform(0.06, 0.12)
        out = np.array([math.sin(a), math.cos(a), 0])
        side = np.array([math.cos(a), -math.sin(a), 0])
        tip = p + (0, 0, -long) - out * r.uniform(0, 0.10) + side * r.normal(0, 0.03)
        v = [p + side * w * c + out * w * 0.8 * s + (0, 0, 0.07) for c, s in ((1, 0), (0.3, 0.95), (-0.8, 0.6), (-0.8, -0.6), (0.3, -0.95))] + [tip]
        lots.append((np.array(v), [[i, (i + 1) % 5, 5][::-1] for i in range(5)] + [[0, 1, 2, 3, 4]]))
    return parts(lots, which)


def wheel(r):
    """What the rope went round. It's stood up behind, and there's a piece gone out of it"""
    lean = rot(0.15)
    at = lambda a, d, y=0.0: WHEEL + lean @ np.array([math.sin(a) * d, y - 0.10 * math.cos(a) * d / ROUND, math.cos(a) * d])
    wood, iron = [], []
    n = 22
    gone = {3, 4, 5}
    for k in range(n):
        if k in gone:
            continue
        a, b = 2 * math.pi * (k - 0.02) / n, 2 * math.pi * (k + 1.02) / n
        out = at((a + b) / 2, 1) - WHEEL
        for y in (-0.085, 0.085):  # two cheeks, and the rope lies in between
            wood.append(bar(at(a, ROUND, y), at(b, ROUND, y), 0.075, 0.25, up=out, rough=0.006, r=r))
        wood.append(bar(at(a, ROUND - 0.10), at(b, ROUND - 0.10), 0.10, 0.09, up=out))
    for k in range(8):
        a = 2 * math.pi * (k + 0.25) / 8
        i = int((a / (2 * math.pi) * n)) % n
        end = ROUND - 0.10 if i not in gone and i + 1 not in gone else r.uniform(0.95, 1.45)
        wood.append(bar(at(a, 0.10), at(a, end), 0.15, 0.10, up=(0, 1, 0), taper=0.8 if end > 1.6 else 0.45, rough=0.008, r=r))
    # the beam it all hung from, across the top of him, and one end of that's gone as well
    beam = TOP + (0, -0.05, 0.36)
    wood.append(bar(beam + (-1.62, 0, 0.10), beam + (1.10, 0, -0.07), 0.40, 0.42, rough=0.02, r=r))
    for dy, dz, l in ((0.05, 0.08, 0.40), (-0.10, -0.06, 0.26), (0.08, -0.11, 0.18)):
        wood.append(bar(beam + (1.05, dy, dz - 0.07), beam + (1.10 + l, dy * 1.3, dz - 0.10), 0.13, 0.12, taper=0.25, rough=0.01, r=r))
    for x in (-0.52, 0.0, 0.52):
        z = 0.01 - x * 0.06
        iron.append(bar(beam + (x, 0.215, z - 0.44), beam + (x, 0.215, z + 0.25), 0.13, 0.035, up=(0, 1, 0)))
        iron.append(bar(beam + (x, -0.215, z - 0.44), beam + (x, -0.215, z + 0.25), 0.13, 0.035, up=(0, 1, 0)))
        iron.append(bar(beam + (x, -0.235, z + 0.24), beam + (x, 0.235, z + 0.24), 0.13, 0.035))
    iron.append(tube([beam + (-1.55, 0, 0.09), beam + (-1.92, 0, 0.115)], 0.085))
    iron.append(tube([at(0, 0, -0.17), at(0, 0, 0.20)], 0.21, 10))
    iron.append(tube([at(0, 0, 0.18), beam + (0, -0.12, -0.05)], 0.07, 6))
    for k in (1, 8, 12, 17, 20):
        a = 2 * math.pi * (k + 0.5) / n
        iron.append(bar(at(a, ROUND - 0.17, -0.14), at(a, ROUND + 0.15, -0.14), 0.16, 0.03, up=(0, 1, 0)))
        iron.append(bar(at(a, ROUND - 0.17, 0.14), at(a, ROUND + 0.15, 0.14), 0.16, 0.03, up=(0, 1, 0)))
    # what's left on it of the rope: once round the bottom, and it's still going over the top
    rope = [tube([at(2 * math.pi * (k / 60), ROUND + 0.085 + 0.014 * math.sin(k * 1.9)) for k in range(16, 59)], 0.075, 6)]
    stone = [slab(r, WHEEL + (0, -0.05, -0.4), np.array([0.5, 0.25, 0.6]), 180 + a, e, w, h, 0.12, 0.2, roll=r.uniform(-30, 30)) for a, e, w, h in ((0, -20, 0.62, 0.60), (-50, 10, 0.50, 0.56), (46, 4, 0.48, 0.50))]
    for k, w in ((10, 0.42), (11, 0.50), (12, 0.44), (14, 0.36), (19, 0.40), (20, 0.34)):
        p = at(2 * math.pi * (k + 0.5) / n, ROUND)
        stone.append(slab(r, p, np.array([0.20, 0.20, 0.20]), r.uniform(-30, 30) + (180 if k % 2 else 0), r.uniform(-30, 30), w, w * 1.15, 0.08, 0.1, roll=r.uniform(-60, 60)))
    return wood, iron, rope, stone


def plates(joints, pieces):
    r = np.random.default_rng(47)
    says = shells(*letters())
    # the crown of it, that it hung by
    ears = [tube([TOP + (math.sin(a) * 0.24, math.cos(a) * 0.20, -0.04), TOP + (math.sin(a) * 0.30, math.cos(a) * 0.24, 0.12), TOP + (math.sin(a) * 0.12, math.cos(a) * 0.10, 0.24)], 0.065, 6) for a in [i * math.pi / 3 for i in range(6)]]
    out = {}
    for name, which in (("bell", 0), ("half", 1)):
        out[name + ":metal"] = ("Spine", [half(which, False, r)] + (ears[:3] if which else ears[3:]))
        out[name + ":says"] = ("Spine", parts(says, which))
        out[name + ":in"] = ("Spine", [half(which, True, r)])
        out[name + ":edge"] = ("Spine", [rim(which)])
        out[name + ":crust"] = ("Spine", [grown(which)])
        out[name + ":stone"] = ("Spine", fringe(which, np.random.default_rng(9)))
        out[name + ":rocks"] = ("Spine", climb(which))
    wood, iron, rope, stone = wheel(r)
    out["wheel:wood"], out["wheel:iron"], out["wheel:rope"], out["wheel:stone"] = ("Spine", wood), ("Spine", iron), ("Spine", rope), ("Spine", stone)
    return out


BRONZE = {"clean": 0.55, "run": TOP[2]}
ROCKS = ("boulder", None, (0.30, 0.282, 0.245), {"tris": 1300})
STONE = ("growth", None, (0.66, 0.62, 0.52), {"cracks": 3.4, "cracked": 0.6})
if __name__ == "__main__":
    tints = {}
    for n in ("bell", "half"):
        tints[n + ":metal"] = ("bronze", None, (0.155, 0.098, 0.045), BRONZE)
        tints[n + ":says"] = ("bronze", None, (0.40, 0.27, 0.115), {**BRONZE, "worn": 1})
        tints[n + ":in"] = ("bronze", None, (0.022, 0.018, 0.014), {**BRONZE, "worn": 2, "boost": 0.35})
        tints[n + ":edge"] = ("bronze", None, (0.30, 0.20, 0.085), {**BRONZE, "worn": 1})
        tints[n + ":stone"] = STONE
        tints[n + ":rocks"] = ROCKS
        tints[n + ":crust"] = ("growth", None, (0.70, 0.655, 0.56), {"cracks": 3.0, "cracked": 0.5, "clean": 0.4, "tris": 1100})
    tints["wheel:wood"] = ("beam", None, (0.225, 0.185, 0.145), {"clean": 0.3, "boost": 0.6})
    tints["wheel:iron"] = ("metal", None, (0.12, 0.105, 0.095), {"clean": 0.3})
    tints["wheel:rope"] = ("rope", None, (0.50, 0.40, 0.25), {"clean": 0.4, "boost": 0.7})
    tints["wheel:stone"] = ROCKS
    crust.main("sexton", plates, wether.NAME, "Written by assets/people/sexton.py. Where each half of the bell sits, and the wheel, from the bone they ride on.",
               [((-17.5, 3.0, 5.0), (0, 0.2, 4.6), 44), ((-6.5, 17.5, 4.2), (0, 0.2, 4.6), 46), ((2.6, 10.5, 1.2), (0, 1.0, 4.4), 34), ((10, -14.5, 8.5), (0, 0, 4.6), 46)],
               tints=tints, soft=("bell:metal", "half:metal", "bell:in", "half:in"), px=1024, who=lambda: ([types.SimpleNamespace(w={"Pelvis": 0})], {}), place=HANG,
               marks={"rope": ("Spine", WHEEL + np.array([0, -0.12, ROUND + 0.05])), "mouth": ("Spine", TOP + np.array([0, 0, -TALL])), "crown": ("Spine", TOP)})
