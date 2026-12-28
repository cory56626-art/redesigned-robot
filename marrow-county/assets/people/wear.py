"""What there is to put on over the top of what you've got on: coats, trousers, boots, and things for your arms.

Each is a garment with nobody in it, on the same bones as everybody else, cut big enough to go over a jumper. Whoever's
wearing it moves it: every bone in here is put where theirs of the same name is. Coats come in two halves that overlap at
the shoulder, since what you see of your own arms isn't the same body as what you see when you look down.
"""
import math
import numpy as np

SHAPE = {"male": 0.95, "age": 0.62, "muscle": 0.55, "weight": 0.5}
ARMS = {"male": 0.8, "age": 0.62, "muscle": 0.6, "weight": 0.45}  # (as arms() has it: the hands are measured against them)


def piece(name, v, faces, w, tris, kind, tint):
    from build import Piece
    return Piece(name, np.asarray(v, float), [[(i, -1) for i in f] for f in faces], np.zeros((0, 2)), w, tris, kind, None, tint)


def normals(p):
    from build import tri_normals
    return tri_normals(p.v, p.faces)


def on(names, w, n):
    """The same weights for everything in it"""
    out = {b: np.zeros(n) for b in names}
    for b, k in w.items():
        out[b][:] = k
    return out


def cloth(p, tint, kind="canvas"):
    p.tex, p.tint, p.kind = None, tint, kind
    return p


def near(p, q, k=4):
    """Weights for loose points, from whatever of the garment they're lying on"""
    from scipy.spatial import cKDTree
    d, i = cKDTree(p.v).query(q, k=k)
    f = 1 / np.maximum(d, 1e-4)
    f /= f.sum(1, keepdims=True)
    return {b: (a[i] * f).sum(1) for b, a in p.w.items()}


def clip(p, s):
    """Cuts a garment along where s is nothing, and keeps what's over it: a clean edge, wherever the seams run"""
    v, w, faces, new = [*p.v], {b: [*a] for b, a in p.w.items()}, [], {}
    s = [*s]

    def between(a, b):
        k = (min(a, b), max(a, b))
        if k not in new:
            t = s[a] / (s[a] - s[b])
            new[k] = len(v)
            v.append(p.v[a] * (1 - t) + p.v[b] * t)
            for x in w:
                w[x].append(p.w[x][a] * (1 - t) + p.w[x][b] * t)
        return new[k]
    for f in p.faces:
        out = []
        for (a, ta), (b, _) in zip(f, f[1:] + f[:1]):
            if s[a] >= 0:
                out.append((a, ta))
            if (s[a] >= 0) != (s[b] >= 0):
                out.append((between(a, b), ta))
        if len(out) >= 3:
            faces.append(out)
    from build import compact
    p.v, p.faces, p.w = compact(np.array(v), faces, {b: np.array(a) for b, a in w.items()})
    return p


def again(p):
    """What it was before it was cut about, to lay things on"""
    return type(p)(p.name, p.v.copy(), p.faces, p.uv, {b: a.copy() for b, a in p.w.items()}, 0, p.kind)


def skirt(p, joints, down, flare=0.10, legs=0.6):
    """Takes the hem off a jumper at the waist and hangs a coat's skirts there instead, that go with the thighs. What it
    gives back is the whole of it, for laying pockets on"""
    z1 = float(joints["spine_01"][0][2]) + 0.02
    lo = float(p.v[:, 2].min()) - down
    c = np.array([0.0, 0.03])
    t = torso(p)
    ang, rad, z = np.arctan2(p.v[:, 1] - c[1], p.v[:, 0]), np.linalg.norm(p.v[:, :2] - c, axis=1), p.v[:, 2]

    def round_(th, lo_, hi_):
        k = t & (z > lo_) & (z < hi_)
        d = np.abs(np.angle(np.exp(1j * (ang[k] - th))))
        f = np.exp(-(d / 0.16) ** 2)
        return float((f * rad[k]).sum() / f.sum())
    sides, rows = 30, 8
    v, w, faces = [], {b: [] for b in p.w}, []
    for r in range(rows + 1):
        d = r / rows
        for s in range(sides):
            th = 2 * math.pi * s / sides
            a, b = round_(th, z1 - 0.08, z1 + 0.10), round_(th, z1 - 0.40, z1 - 0.10)
            out = a + (max(a, b) - a) * min(1, d * 2.2) + flare * d * (0.75 + 0.35 * abs(math.sin(th)))
            out += min(1, d * 5) * (0.07 + 0.06 * max(0, -math.sin(th)))  # (clear of whatever they're sitting on)
            out += 0.012 + 0.016 * d * math.sin(th * 7 + 1.3)  # (it hangs in folds)
            v.append((math.cos(th) * out, c[1] + math.sin(th) * out, z1 + 0.05 - (z1 + 0.05 - lo) * d))
            k = legs * d ** 0.8
            side = min(1, max(0, v[-1][0] / 0.5 + 0.5))
            for b_ in w:
                w[b_].append({"spine_01": max(0, 0.6 - d * 3), "pelvis": (1 - k) - max(0, 0.6 - d * 3) if d < 0.2 else 1 - k, "thigh_r": k * side, "thigh_l": k * (1 - side)}.get(b_, 0.0))
    for r in range(rows):
        for s in range(sides):
            a, b = r * sides + s, r * sides + (s + 1) % sides
            faces += [[a, a + sides, b + sides, b]]
    n = np.cross(np.subtract(v[sides], v[0]), np.subtract(v[1], v[0]))
    if n[0] < 0:
        faces = [f[::-1] for f in faces]
    faces += [f[::-1] for f in faces]  # and there's an inside to it
    clip(p, p.v[:, 2] - z1)
    tail = piece("tails", v, faces, {b: np.array(a) for b, a in w.items()}, 620, p.kind, p.tint)
    whole = again(p)
    o = len(whole.v)
    whole.v = np.concatenate([whole.v, tail.v])
    whole.w = {b: np.concatenate([whole.w[b], tail.w[b]]) for b in whole.w}
    whole.faces = whole.faces + [[(i + o, x) for i, x in f] for f in tail.faces[:len(tail.faces) // 2]]
    return tail, whole


def torso(p):
    return sum(p.w[b] for b in p.w if b[:5] in ("pelvi", "spine", "thigh", "Root")) > 0.5


def front(p, xs, zs, sign=1):
    """How far forward (or back) of the middle the garment is, over a place on the front of it"""
    from scipy.interpolate import griddata
    t = torso(p) & (p.v[:, 1] * sign > -0.05)
    n = normals(p)[:, 1] * sign > 0.05
    q = p.v[t & n]
    pts, y = q[:, [0, 2]], q[:, 1]
    out = griddata(pts, y, (xs, zs), method="linear")
    bad = np.isnan(out)
    if bad.any():
        out[bad] = griddata(pts, y, (xs[bad], zs[bad]), method="nearest")
    return out


def patch(p, at, size, lift, tint, kind="canvas", sign=1, cells=(4, 4), tris=60, round_=0.0, bow=0.0, name="patch", turn=0.0):
    """A pocket, a plate, a badge: something flat laid on the front or the back of it, and as thick as lift"""
    (cx, cz), (w, h), (nx, nz) = at, size, cells
    v, edge = [], []
    us, vs = np.linspace(-1, 1, nx + 1), np.linspace(-1, 1, nz + 1)
    U, V = np.meshgrid(us, vs)
    X, Z = U * w / 2, V * h / 2
    if round_:
        k = 1 - round_ * (np.abs(U) ** 3) * (np.abs(V) ** 3)
        X, Z = X * k, Z * k
    c, s = math.cos(turn), math.sin(turn)
    X, Z = cx + X * c - Z * s, cz + X * s + Z * c
    Y = front(p, X, Z, sign)
    if bow:  # stiffer than what it's on: it only bends the one way
        mid = Y[nz // 2]
        Y = np.maximum(Y * sign, (np.max(Y * sign) * bow + Y * sign * (1 - bow))) * sign
    outer = np.stack([X, Y + sign * lift, Z], 2).reshape(-1, 3)
    inner = np.stack([X, Y - sign * 0.03, Z], 2).reshape(-1, 3)
    m = nx + 1
    f = []
    for a in range(nz):
        for b in range(nx):
            q = [a * m + b, a * m + b + 1, (a + 1) * m + b + 1, (a + 1) * m + b]
            f.append(q if sign < 0 else q[::-1])
    ring = [*range(0, m), *[r * m + nx for r in range(1, nz + 1)], *[nz * m + b for b in range(nx - 1, -1, -1)], *[r * m for r in range(nz - 1, 0, -1)]]
    o = len(outer)
    for i, a in enumerate(ring):
        b = ring[(i + 1) % len(ring)]
        q = [a, b, b + o, a + o]
        f.append(q if sign > 0 else q[::-1])
    v = np.concatenate([outer, inner])
    return piece(name, v, f, near(p, v), tris, kind, tint)


def hoop(p, a, b, t, high, lift, tint, kind="canvas", sides=20, tris=90, only=None, thick=0.02, tilt=0.0, name="hoop", w=None, reach=0.10, arc=None):
    """A band round something: a belt round the middle, a strap or a cuff round an arm. a to b is the line it's round"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ax = (b - a) / np.linalg.norm(b - a)
    u = np.cross(ax, [0.0, 1, 0]) if abs(ax[1]) < 0.9 else np.cross(ax, [1.0, 0, 0])
    u /= np.linalg.norm(u)
    vv = np.cross(ax, u)
    c = a + (b - a) * t
    q = p.v[only] if only is not None else p.v
    rel = q - c
    h = rel @ ax
    q, rel, h = q[np.abs(h) < reach + high], rel[np.abs(h) < reach + high], h[np.abs(h) < reach + high]
    ang, r = np.arctan2(rel @ vv, rel @ u), np.linalg.norm(rel - np.outer(h, ax), axis=1)
    def radius(th, hh):
        d = np.abs(np.angle(np.exp(1j * (ang - th))))
        k = np.exp(-(d / 0.22) ** 2 - ((h - hh) / (reach * 0.8)) ** 2) + 1e-9
        return float((r * k).sum() / k.sum())
    rows = [(-high / 2, lift * 0.4), (-high / 2, lift), (0, lift + thick * 0.5), (high / 2, lift), (high / 2, lift * 0.4)]
    v = []
    for hh, out in rows:
        for s in range(sides):
            th = 2 * math.pi * s / sides if arc is None else arc[0] + (arc[1] - arc[0]) * s / (sides - 1)
            rr = radius(th, hh) + out
            v.append(c + ax * (hh + tilt * math.cos(th)) + (u * math.cos(th) + vv * math.sin(th)) * rr)
    v = np.array(v)
    f = [[r_ * sides + s, r_ * sides + (s + 1) % sides, (r_ + 1) * sides + (s + 1) % sides, (r_ + 1) * sides + s] for r_ in range(len(rows) - 1) for s in range(sides if arc is None else sides - 1)]
    n = np.cross(v[f[sides][1]] - v[f[sides][0]], v[f[sides][3]] - v[f[sides][0]])
    if n @ (v[f[sides][0]] - c) < 0:
        f = [q_[::-1] for q_ in f]
    return piece(name, v, f, near(p, v) if w is None else on(p.w, w, len(v)), tris, kind, tint)


def strap(p, x, wide, lift, tint, z=4.32, front_=1.75, back_=1.75, **k):
    """Over one shoulder: from the chest up, across and down the back"""
    c = np.array([x, 0.02, z])
    near_ = np.abs(p.v[:, 2] - 4.4) < 0.75
    return hoop(p, c, c + np.array([0.1, 0, 0]), 0, wide, lift, tint, only=near_, arc=(-front_, back_), sides=14, tris=90, thick=0.0, name="strap", reach=0.12, **k)


def ball(p, at, r, tint, kind="metal", w=None, sides=8, squash=(1, 1, 1), tris=40, name="ball", half=False):
    at, v, f = np.asarray(at, float), [], []
    rows = 5
    for i in range(rows + 1):
        a = math.pi * i / rows * (0.5 if half else 1)
        for s in range(sides):
            b = 2 * math.pi * s / sides
            v.append(at + np.array([math.sin(a) * math.cos(b) * squash[0], math.sin(a) * math.sin(b) * squash[1], math.cos(a) * squash[2]]) * r)
    for i in range(rows):
        for s in range(sides):
            f.append([i * sides + s, (i + 1) * sides + s, (i + 1) * sides + (s + 1) % sides, i * sides + (s + 1) % sides])
    v = np.array(v)
    return piece(name, v, f, near(p, v) if w is None else on(p.w, w, len(v)), tris, kind, tint)


def shag(p, count, long, wide, seed, tint, where=None, down=(0, 0, -1)):
    """Hair on a hide: tufts laid the way it grows"""
    r = np.random.default_rng(seed)
    n = normals(p)
    ix = np.arange(len(p.v)) if where is None else np.nonzero(where(p.v))[0]
    tri = []
    ok = set(ix.tolist())
    for f in p.faces:
        q = [i for i, _ in f]
        if all(i in ok for i in q):
            for k in range(1, len(q) - 1):
                tri.append((q[0], q[k], q[k + 1]))
    tri = np.array(tri)
    area = np.linalg.norm(np.cross(p.v[tri[:, 1]] - p.v[tri[:, 0]], p.v[tri[:, 2]] - p.v[tri[:, 0]]), axis=1)
    pick = r.choice(len(tri), count, p=area / area.sum())
    v, f, W = [], [], {b: [] for b in p.w}
    down = np.asarray(down, float)
    for t in pick:
        a, b = r.random(2)
        if a + b > 1:
            a, b = 1 - a, 1 - b
        i, j, k = tri[t]
        c = p.v[i] * (1 - a - b) + p.v[j] * a + p.v[k] * b
        nn = n[i] * (1 - a - b) + n[j] * a + n[k] * b
        nn /= max(np.linalg.norm(nn), 1e-6)
        way = down - nn * (down @ nn) + r.normal(0, 0.28, 3)
        way = way - nn * (way @ nn) + nn * r.uniform(0.16, 0.5)
        way /= max(np.linalg.norm(way), 1e-6)
        side = np.cross(way, nn)
        side /= max(np.linalg.norm(side), 1e-6)
        l, w_ = long * r.uniform(0.6, 1.3), wide * r.uniform(0.7, 1.3)
        o = len(v)
        v += [c + side * w_ - nn * 0.012, c - side * w_ - nn * 0.012, c + way * l + nn * 0.01]
        f += [[o, o + 1, o + 2], [o + 2, o + 1, o]]
        for b_ in p.w:
            x = p.w[b_][i] * (1 - a - b) + p.w[b_][j] * a + p.w[b_][k] * b
            W[b_] += [x, x, x]
    return piece("shag", v, f, {b: np.array(x) for b, x in W.items()}, 2 * count, "hide", tint)


def collar(p, joints, high, out, tint, kind="canvas", gap=0.35, drop=0.10, stand=0.0):
    """Lies down round the neck of it, open at the front"""
    c = np.array(joints["neck_01"][0]) + np.array([0, -0.02, -0.03])
    top = p.v[:, 2].max()
    sides, rows = 20, [(0.0, 0.0), (0.45, 0.5), (1.0, 1.0)]
    v, f = [], []
    from scipy.spatial import cKDTree
    n = normals(p)
    tree = cKDTree(p.v)
    for k, o in rows:
        for s in range(sides + 1):
            th = math.pi / 2 + gap + (2 * math.pi - 2 * gap) * s / sides
            way = np.array([math.cos(th), math.sin(th), 0])
            long = high * (1 + 0.55 * math.exp(-((s / sides if s < sides / 2 else 1 - s / sides) / 0.12) ** 2))
            q = c + way * (0.33 + long * k) + np.array([0, 0, top - c[2] + 0.02 + stand * (1 - k) - drop * k])
            _, i = tree.query(q)
            lift = 0.05 - 0.02 * k
            d = (q - p.v[i]) @ n[i]
            q = q + n[i] * (lift - d) if k > 0 else q
            v.append(q)
    m = sides + 1
    for r_ in range(len(rows) - 1):
        for s in range(sides):
            q = [r_ * m + s, r_ * m + s + 1, (r_ + 1) * m + s + 1, (r_ + 1) * m + s]
            f += [q, q[::-1]]
    v = np.array(v)
    return piece("collar", v, f, on(p.w, {"spine_03": 1}, len(v)), 170, kind, tint)


def halves(which):
    """One half of a coat: the arms of it, or everything but"""
    def cut(o, p, joints):
        import bmesh
        arm = {g.index for g in o.vertex_groups if g.name[:5] in ("UpArm", "LoArm") or g.name[:4] in ("Hand", "Fing", "Thum")}
        bm = bmesh.new()
        bm.from_mesh(o.data)
        d = bm.verts.layers.deform.verify()
        bad = []
        for v in bm.verts:
            k = sum(w for g, w in v[d].items() if g in arm)
            if k < 0.22 if which == "arms" else k > 0.82:
                bad.append(v)
        bmesh.ops.delete(bm, geom=bad, context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
    return cut


def sleeve(p, joints, s, t, high, lift, tint, **k):
    """A band round a forearm, so far down it"""
    a, b = joints["lowerarm_" + s][0], joints["hand_" + s][0]
    only = (p.w["lowerarm_" + s] + p.w["hand_" + s] + p.w["upperarm_" + s]) > 0.5
    return hoop(p, a, b, t, high, lift, tint, only=only, sides=12, **k)


CANVAS, CORD, TIN = (0.255, 0.165, 0.085), (0.085, 0.055, 0.035), (0.36, 0.37, 0.37)


def workcoat(pieces, joints):
    tail, p = skirt(cloth(pieces[0], CANVAS), joints, 0.52)
    pieces.append(tail)
    dark, seam = tuple(x * 0.72 for x in CANVAS), tuple(x * 1.22 for x in CANVAS)
    lo, hi = p.v[:, 2].min(), float(joints["neck_01"][0][2]) - 0.16
    pieces.append(patch(p, (0.03, (lo + hi) / 2 + 0.03), (0.17, hi - lo - 0.10), 0.030, dark, cells=(2, 14), tris=150, name="placket"))
    for i in range(6):
        z = hi - 0.16 - i * 0.30
        y = float(front(p, np.array([[0.03]]), np.array([[z]]))[0, 0])
        pieces.append(ball(p, (0.03, y + 0.036, z), 0.040, (0.05, 0.045, 0.04), "rubber", squash=(1, 0.45, 1), tris=36))
    waist = float(joints["spine_01"][0][2])
    for s in (-1, 1):
        pieces.append(patch(p, (s * 0.42, waist - 0.36), (0.40, 0.42), 0.040, seam, round_=0.12, tris=70, name="pocket"))
        pieces.append(patch(p, (s * 0.42, waist - 0.18), (0.43, 0.13), 0.062, dark, cells=(4, 2), tris=40, name="flap"))
    pieces.append(patch(p, (-0.37, 4.30), (0.32, 0.32), 0.034, seam, round_=0.12, tris=60, name="pocket"))
    pieces.append(patch(p, (-0.37, 4.43), (0.34, 0.10), 0.052, dark, cells=(4, 2), tris=40, name="flap"))
    pieces.append(collar(p, joints, 0.22, 0.1, CORD))
    for s in "lr":
        pieces.append(sleeve(p, joints, s, 0.90, 0.17, 0.030, CORD, tris=80))


SLICKER, SLICKDARK = (0.42, 0.27, 0.035), (0.26, 0.16, 0.022)


def oilskin(pieces, joints):
    tail, p = skirt(cloth(pieces[0], SLICKER, "oil"), joints, 0.86, flare=0.18, legs=0.72)
    pieces.append(tail)
    lo, hi = p.v[:, 2].min(), float(joints["neck_01"][0][2]) - 0.14
    pieces.append(patch(p, (0.06, (lo + hi) / 2 + 0.02), (0.26, hi - lo - 0.08), 0.034, SLICKDARK, "oil", cells=(2, 15), tris=150, name="placket"))
    for i in range(5):
        z = hi - 0.14 - i * 0.42
        y = float(front(p, np.array([[0.06]]), np.array([[z]]))[0, 0])
        pieces.append(patch(p, (0.06, z), (0.24, 0.055), 0.060, (0.20, 0.20, 0.19), "metal", cells=(2, 1), tris=24, name="clip"))
    # the yoke, with the rain running off the edge of it; and the hood lying down the back
    pieces.append(patch(p, (0.0, 4.42), (1.02, 0.50), 0.040, SLICKER, "oil", sign=-1, cells=(8, 4), round_=0.16, tris=130, name="yoke"))
    pieces.append(patch(p, (0.0, 4.56), (0.66, 0.42), 0.150, SLICKDARK, "oil", sign=-1, cells=(6, 4), round_=0.30, tris=110, name="hood"))
    for s in (-1, 1):
        pieces.append(patch(p, (s * 0.46, 2.95), (0.40, 0.16), 0.056, SLICKDARK, "oil", cells=(4, 2), tris=40, name="flap"))
    pieces.append(collar(p, joints, 0.19, 0.1, SLICKDARK, "oil", gap=0.30))
    for s in "lr":
        pieces.append(sleeve(p, joints, s, 0.93, 0.11, 0.034, SLICKDARK, kind="oil", tris=70))


HIDE, FLEECE, THONG = (0.30, 0.205, 0.125), (0.46, 0.40, 0.31), (0.13, 0.075, 0.042)


def hidecoat(pieces, joints):
    tail, p = skirt(cloth(pieces[0], HIDE, "hide"), joints, 0.56, flare=0.16)
    pieces.append(tail)
    lo, hi = p.v[:, 2].min(), float(joints["neck_01"][0][2]) - 0.18
    # laced up the front with a thong, not quite straight
    pieces.append(patch(p, (0.0, (lo + hi) / 2 + 0.03), (0.13, hi - lo - 0.10), 0.014, THONG, "canvas", cells=(2, 14), tris=110, name="gap"))
    for i in range(8):
        z = hi - 0.10 - i * 0.215
        for t in (0.5, -0.5):
            pieces.append(patch(p, (0.0, z), (0.30, 0.036), 0.040, THONG, "canvas", cells=(4, 1), tris=26, turn=t, name="lace"))
    pieces.append(shag(p, 520, 0.17, 0.036, 5, FLEECE, lambda v: (v[:, 2] < lo + 0.40) & (np.abs(v[:, 0]) > 0.04)))
    c = collar(p, joints, 0.27, 0.1, FLEECE, "hide", gap=0.30)
    pieces += [c, shag(c, 300, 0.16, 0.038, 7, FLEECE)]
    for s in "lr":
        a = joints["lowerarm_" + s][0] + (joints["hand_" + s][0] - joints["lowerarm_" + s][0]) * 0.80
        way = joints["hand_" + s][0] - joints["lowerarm_" + s][0]
        pieces.append(shag(p, 150, 0.12, 0.030, 8, FLEECE, lambda v: np.linalg.norm(v - a, axis=1) < 0.30, down=way / np.linalg.norm(way)))


def sleeveless(p, keep=0.45):
    """Takes the arms off a jumper"""
    clip(p, keep - sum(p.w[b] for b in p.w if b[:8] in ("upperarm", "lowerarm") or b[:4] in ("hand", "inde", "midd", "ring", "pink", "thum")))


STEEL, STEEL2, WEB = (0.165, 0.17, 0.17), (0.225, 0.215, 0.20), (0.070, 0.062, 0.050)


def platevest(pieces, joints):
    p = cloth(pieces[0], WEB)
    sleeveless(p, 0.30)
    clip(p, p.v[:, 2] - 3.30)
    # road signs and a boiler door, bent over a knee: plates that lap downwards, a big one on the breast, and straps
    pieces.append(patch(p, (0.0, 4.31), (1.02, 0.62), 0.085, STEEL, "metal", cells=(8, 5), round_=0.26, bow=0.35, tris=170, name="breast"))
    for i, z in enumerate((3.86, 3.62, 3.38)):
        pieces.append(patch(p, (0.0, z), (1.10 - i * 0.02, 0.27), 0.074 - i * 0.010, STEEL2 if i % 2 else STEEL, "metal", cells=(8, 2), round_=0.10, bow=0.25, tris=90, name="lame"))
    pieces.append(patch(p, (0.0, 4.22), (1.06, 0.80), 0.080, STEEL2, "metal", sign=-1, cells=(8, 6), round_=0.22, bow=0.3, tris=170, name="back"))
    for z in (3.66, 3.40):
        pieces.append(patch(p, (0.0, z), (1.08, 0.29), 0.066, STEEL, "metal", sign=-1, cells=(8, 2), round_=0.10, bow=0.25, tris=90, name="lame"))
    r = np.random.default_rng(3)
    for x in (-0.40, -0.13, 0.13, 0.40):
        for z in (4.55, 4.06):
            if abs(x) > 0.3 and z > 4.5:
                x *= 0.85
            y = float(front(p, np.array([[x]]), np.array([[z]]))[0, 0])
            pieces.append(ball(p, (x, y + 0.105, z), 0.030, STEEL2, "metal", squash=(1, 0.6, 1), sides=6, tris=24))
    for s in (-1, 1):
        pieces.append(strap(p, s * 0.40, 0.17, 0.045, (0.105, 0.065, 0.038)))
    pieces.append(hoop(p, (0, 0.05, 3.3), (0, 0.05, 4.3), 0.42, 0.10, 0.082, (0.105, 0.065, 0.038), only=torso(p), sides=28, tris=170, name="belt"))
    pieces.append(patch(p, (0.0, 3.72), (0.15, 0.15), 0.125, (0.40, 0.36, 0.26), "metal", cells=(2, 2), tris=24, name="buckle"))


NAVY = (0.030, 0.038, 0.055)


def deputyvest(pieces, joints):
    p = cloth(pieces[0], NAVY)
    sleeveless(p, 0.30)
    clip(p, p.v[:, 2] - 3.36)
    soft = tuple(x * 1.6 for x in NAVY)
    pieces.append(patch(p, (0.0, 4.12), (1.00, 0.94), 0.060, NAVY, cells=(8, 7), round_=0.2, bow=0.12, tris=190, name="panel"))
    pieces.append(patch(p, (0.0, 4.08), (1.04, 1.02), 0.060, NAVY, sign=-1, cells=(8, 7), round_=0.2, bow=0.12, tris=190, name="panel"))
    pieces.append(patch(p, (0.0, 4.30), (0.82, 0.17), 0.082, (0.42, 0.40, 0.34), "canvas", sign=-1, cells=(6, 2), tris=50, name="stripe"))
    for s in (-1, 1):
        pieces.append(patch(p, (s * 0.27, 3.80), (0.34, 0.30), 0.105, soft, round_=0.12, tris=60, name="pouch"))
        pieces.append(patch(p, (s * 0.27, 3.91), (0.36, 0.10), 0.122, NAVY, cells=(4, 2), tris=36, name="flap"))
        pieces.append(strap(p, s * 0.40, 0.21, 0.050, soft))
    y = float(front(p, np.array([[-0.27]]), np.array([[4.36]]))[0, 0])
    star = [(-0.27 + math.sin(math.pi * i / 6) * (0.115 if i % 2 == 0 else 0.066), 4.36 + math.cos(math.pi * i / 6) * (0.115 if i % 2 == 0 else 0.066)) for i in range(12)]
    v = [(x, y + 0.075, z) for x, z in star] + [(x, y + 0.095, z) for x, z in star] + [(-0.27, y + 0.112, 4.36)]
    f = [[i, (i + 1) % 12, (i + 1) % 12 + 12, i + 12] for i in range(12)] + [[i + 12, (i + 1) % 12 + 12, 24] for i in range(12)]
    pieces.append(piece("badge", v, f + [q[::-1] for q in f], near(p, np.array(v)), 72, "metal", (0.50, 0.37, 0.10)))
    pieces.append(patch(p, (0.26, 4.36), (0.34, 0.085), 0.078, (0.42, 0.40, 0.34), "canvas", cells=(3, 1), tris=24, name="name"))
    pieces.append(hoop(p, (0, 0.05, 3.3), (0, 0.05, 4.3), 0.26, 0.13, 0.066, soft, only=torso(p), sides=28, tris=170, name="belt"))


def leg(p, s):
    return (p.w["thigh_" + s] + p.w["calf_" + s] + p.w["foot_" + s]) > 0.5


DUCK, STRAP = (0.34, 0.135, 0.040), (0.050, 0.036, 0.026)


def chaps(pieces, joints):
    p = cloth(pieces[0], DUCK)
    # the seat's not in them: what's left is the fronts and sides of two legs, and a belt
    top = float(joints["pelvis"][0][2])
    whole = again(p)
    clip(p, top + 0.14 - p.v[:, 2])
    clip(p, p.v[:, 1] + 0.12 + 0.05 * p.v[:, 2])
    clip(p, np.maximum(np.abs(p.v[:, 0]) - 0.15 - 0.10 * np.clip(p.v[:, 2] - 2.6, 0, 1), 2.45 - p.v[:, 2]))
    p.faces = p.faces + [f[::-1] for f in p.faces]
    pieces.append(hoop(whole, (0, 0.03, top - 0.3), (0, 0.03, top + 0.5), 0.52, 0.15, 0.040, STRAP, only=whole.v[:, 2] > top - 0.05, sides=26, tris=160, name="belt", w={"pelvis": 1}))
    pieces.append(patchleg(whole, (0.0, top + 0.12), (0.17, 0.15), 0.085, (0.40, 0.36, 0.26), "metal", "pelvis"))
    for s in "lr":
        a, b = joints["thigh_" + s][0], joints["calf_" + s][0]
        c = joints["foot_" + s][0]
        for u, v_, t in ((a, b, 0.72), (b, c, 0.22), (b, c, 0.66)):
            pieces.append(hoop(whole, u, v_, t, 0.085, 0.030, STRAP, only=leg(whole, s), sides=14, tris=70, name="strap"))
        # another thickness over the front, stitched on
        x = a[0] * 1.12
        pieces.append(patchleg(whole, (x + (b[0] - a[0]) * 0.55, (a[2] + b[2]) / 2 - 0.10), (0.44, 1.15), 0.045, tuple(q * 1.18 for q in DUCK), "canvas", None, cells=(4, 8), tris=110))
        pieces.append(patchleg(whole, ((b[0] + c[0]) / 2, b[2] - 0.62), (0.38, 0.92), 0.045, tuple(q * 1.10 for q in DUCK), "canvas", None, cells=(4, 7), tris=100))


def patchleg(p, at, size, lift, tint, kind, bone, cells=(3, 3), tris=50):
    """As patch, for a leg: whichever's under it, whether or not it belongs to the middle of you"""
    class Leg:  # (patch asks the garment what's in front, and takes only what's torso; here it's all of it)
        pass
    q = Leg()
    q.v, q.faces, q.w = p.v, p.faces, dict(p.w)
    q.w = {b: a for b, a in p.w.items()}
    save = globals()["torso"]
    globals()["torso"] = lambda _p: np.ones(len(_p.v), bool)
    try:
        out = patch(q, at, size, lift, tint, kind, cells=cells, tris=tris, round_=0.1)
    finally:
        globals()["torso"] = save
    if bone:
        out.w = on(p.w, {bone: 1}, len(out.v))
    return out


GUM, GUMDARK = (0.085, 0.095, 0.060), (0.040, 0.044, 0.032)


def waders(pieces, joints):
    legs, boots, bib = pieces[0], pieces[1], pieces[2]
    cloth(legs, GUM, "oil")
    cloth(boots, GUMDARK, "rubber")
    cloth(bib, GUM, "oil")
    sleeveless(bib, 0.12)
    clip(bib, 4.24 - bib.v[:, 2])
    clip(bib, bib.v[:, 2] - 3.34)
    pieces.append(hoop(bib, (0, 0.05, 3.3), (0, 0.05, 4.3), 0.90, 0.09, 0.022, GUMDARK, "rubber", only=torso(bib), sides=28, tris=170, name="hem"))
    pieces.append(hoop(bib, (0, 0.05, 3.0), (0, 0.05, 4.0), 0.48, 0.10, 0.030, (0.105, 0.075, 0.045), only=torso(bib), sides=28, tris=170, name="belt"))
    pieces.append(patch(bib, (0.0, 3.92), (0.46, 0.32), 0.034, tuple(x * 1.25 for x in GUM), "oil", round_=0.1, tris=60, name="pocket"))


def braces(joints):
    """Over the shoulders and down to the bib, front and back"""
    def add(pieces, whole):
        for s in (-1, 1):
            pieces.append(strap(whole, s * 0.36, 0.11, 0.030, (0.105, 0.075, 0.045), z=4.20, front_=1.65, back_=1.65))
    return add


def wadersall(pieces, joints):
    whole = again(pieces[2])
    waders(pieces, joints)
    braces(joints)(pieces, whole)


def hideleggings(pieces, joints):
    p = cloth(pieces[0], HIDE, "hide")
    pieces.append(shag(p, 620, 0.15, 0.034, 11, HIDE, lambda v: v[:, 2] < 3.0))
    pieces.append(shag(p, 220, 0.16, 0.036, 12, FLEECE, lambda v: (v[:, 2] < 0.75) | (np.abs(v[:, 2] - 1.72) < 0.14)))
    for s in "lr":
        b, c = joints["calf_" + s][0], joints["foot_" + s][0]
        for i, t in enumerate((0.14, 0.34, 0.54, 0.74)):
            pieces.append(hoop(p, b, c, t, 0.045, 0.034, THONG, only=leg(p, s), sides=12, tris=60, tilt=0.06 * (-1) ** i, name="thong"))
    top = float(joints["pelvis"][0][2])
    pieces.append(hoop(p, (0, 0.03, top - 0.3), (0, 0.03, top + 0.5), 0.66, 0.10, 0.030, THONG, only=p.v[:, 2] > top, sides=26, tris=150, name="belt", w={"pelvis": 1}))


def boot(p, s):
    return p.v[:, 0] > 0 if s == "r" else p.v[:, 0] < 0


def rubberboots(pieces, joints):
    p = cloth(pieces[0], (0.030, 0.040, 0.030), "rubber")
    for s in "lr":
        a, b = joints["foot_" + s][0], joints["calf_" + s][0]
        top = p.v[boot(p, s), 2].max()
        t = (top - a[2] - 0.05) / (b[2] - a[2])
        pieces.append(hoop(p, a, b, t, 0.10, 0.026, (0.33, 0.10, 0.045), "rubber", only=boot(p, s), sides=16, tris=90, name="top"))
        sole(pieces, p, s, (0.33, 0.27, 0.17))


def sole(pieces, p, s, tint, high=0.12, out=0.030, kind="rubber"):
    """The edge of it, all the way round the foot"""
    q = p.v[boot(p, s)]
    lo = q[:, 2].min()
    q = q[q[:, 2] < lo + 0.20]
    from scipy.spatial import ConvexHull
    h = ConvexHull(q[:, :2])
    ring = q[h.vertices][:, :2]
    c = ring.mean(0)
    ring = c + (ring - c) * (1 + out / np.linalg.norm(ring - c, axis=1, keepdims=True))
    n = len(ring)
    v = [(x, y, lo - 0.035) for x, y in ring] + [(x, y, lo - 0.035 + high) for x, y in ring]
    f = [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)] + [list(range(n))[::-1], [i + n for i in range(n)]]
    v = np.array(v)
    pieces.append(piece("sole", v, f, near(p, v), 110, kind, tint))


FELT = (0.215, 0.205, 0.185)


def feltboots(pieces, joints):
    p = cloth(pieces[0], FELT, "felt")
    clip(p, 1.22 - p.v[:, 2])
    for s in "lr":
        a, b = joints["foot_" + s][0], joints["calf_" + s][0]
        top = p.v[boot(p, s), 2].max()
        t = (top - a[2] - 0.06) / (b[2] - a[2])
        pieces.append(hoop(p, a, b, t, 0.17, 0.040, tuple(x * 0.7 for x in FELT), "felt", only=boot(p, s), sides=16, tris=90, name="top"))
        pieces.append(hoop(p, a, b, t * 0.52, 0.06, 0.020, THONG, only=boot(p, s), sides=14, tris=60, name="thong"))
        sole(pieces, p, s, (0.105, 0.070, 0.045), kind="canvas")


def toecaps(pieces, joints):
    p = cloth(pieces[0], (0.085, 0.052, 0.030), "canvas")
    for s in "lr":
        q = p.v[boot(p, s)]
        tip = q[:, 1].max()
        lo = q[:, 2].min()
        t = q[q[:, 1] > tip - 0.34]
        mid, half = (t.min(0) + t.max(0)) / 2, (t.max(0) - t.min(0)) / 2
        pieces.append(ball(p, (mid[0], tip - 0.33, lo + 0.02), 1.0, (0.34, 0.34, 0.33), "metal", sides=16, squash=(half[0] + 0.075, 0.42, half[2] * 1.75 + 0.10), half=True, tris=130, w={"foot_" + s: 1}, name="cap"))
        sole(pieces, p, s, (0.022, 0.020, 0.018), high=0.15, out=0.045)
        a, b = joints["foot_" + s][0], joints["calf_" + s][0]
        top = q[:, 2].max()
        pieces.append(hoop(p, a, b, (top - a[2] - 0.05) / (b[2] - a[2]), 0.10, 0.030, (0.045, 0.030, 0.020), only=boot(p, s), sides=14, tris=70, name="top"))
        for i in range(4):
            z = lo + 0.40 + i * 0.075
            y = tip - 0.42 - i * 0.075
            c = np.array([a[0], y, z])
            pieces.append(ball(p, c + np.array([0, 0.02, 0]), 1.0, (0.30, 0.25, 0.16), sides=6, squash=(0.11, 0.022, 0.018), tris=20, kind="canvas", name="lace"))


def forearms(p, joints, t0, t1):
    """What of a jumper is between here and there along either forearm"""
    keep = np.full(len(p.v), -1.0)
    for s in "lr":
        a, b = joints["lowerarm_" + s][0], joints["hand_" + s][0]
        ax = b - a
        t = ((p.v - a) @ ax) / (ax @ ax)
        arm = p.w["lowerarm_" + s] + p.w["hand_" + s] + p.w["upperarm_" + s]
        keep = np.maximum(keep, np.minimum(np.minimum(t - t0, t1 - t), arm - 0.5))
    clip(p, keep)


RAG, RAG2 = (0.34, 0.285, 0.205), (0.24, 0.20, 0.145)


def wraps(pieces, joints):
    p = cloth(pieces[0], RAG)
    whole = again(p)
    forearms(p, joints, -0.02, 0.70)
    # strips of blanket, wound on over each other, and corded
    for s in "lr":
        for i in range(6):
            pieces.append(sleeve(whole, joints, s, 0.02 + i * 0.118, 0.145, 0.030 + 0.012 * (i % 2), RAG2 if i % 2 else RAG, tris=64, tilt=0.030 * (-1) ** i, name="strip"))
        for t in (0.10, 0.36, 0.60):
            pieces.append(sleeve(whole, joints, s, t, 0.030, 0.062, (0.20, 0.135, 0.070), tris=48, tilt=-0.02, name="cord"))


def bracers(pieces, joints):
    p = cloth(pieces[0], (0.115, 0.075, 0.045))
    whole = again(p)
    forearms(p, joints, 0.0, 0.70)
    for s in "lr":
        # tin, beaten round a fence post: three lengths of it that lap, and the leather it's riveted to
        for i, t in enumerate((0.10, 0.33, 0.56)):
            pieces.append(sleeve(whole, joints, s, t, 0.255, 0.052 - 0.006 * i, TIN if i % 2 == 0 else STEEL2, kind="metal", tris=72, name="tin"))
        for t in (0.20, 0.50):
            pieces.append(sleeve(whole, joints, s, t, 0.060, 0.088, STRAP, tris=54, name="strap"))


SUEDE = (0.30, 0.115, 0.042)


def gauntlets(pieces, joints):
    p = cloth(pieces[0], SUEDE, "canvas")
    for s in "lr":
        only = (p.w["lowerarm_" + s] + p.w["hand_" + s]) > 0.5
        a, b = joints["lowerarm_" + s][0], joints["hand_" + s][0]
        t = float((((p.v[only] - a) @ (b - a)) / ((b - a) @ (b - a))).min())
        pieces.append(sleeve(p, joints, s, t + 0.06, 0.12, 0.045, tuple(x * 0.6 for x in SUEDE), tris=70, name="cuff"))


# --------------------------------------------------------------------------------------------------------------------------

JUMPER = {"name": "toigo_fisherman_sweater", "tris": 1500, "loose": 0.115}
LOW = lambda b: b not in ("Neck", "Head", "Jaw") and not b.startswith("Clav") and b[:5] not in ("UpArm", "LoArm") and b[:4] not in ("Hand", "Fing", "Thum")
ARM = lambda b: b not in ("Pelvis", "Spine", "Neck", "Head", "Jaw")
BODYCAMS = [((2.6, 9.5, 4.4), (0, 0, 3.6), 88), ((5.6, -8.0, 5.0), (0, 0, 3.6), 88)]
LEGCAMS = [((3.0, 11.0, 2.6), (0, 0, 1.7), 74), ((-7.6, -8.0, 3.0), (0, 0, 1.7), 74)]
ARMCAMS = [((4.6, 3.4, 5.4), (1.25, 0.35, 3.95), 78), ((-0.6, 4.6, 5.0), (1.25, 0.35, 3.95), 78)]


def wear(LOOKS):
    def add(name, clothes, edit, **k):
        look = {"seed": 90 + len(LOOKS) % 40, "no_skin": True, "no_eyes": True, "shape": SHAPE, "clothes": clothes, "edit": edit, "dirt": 0.5, "mud": 1.3, "texture": 512, "view_size": (420, 480), "cams": BODYCAMS}
        look.update(k)
        LOOKS["wear_" + name] = look

    for name, fn, k in (("workcoat", workcoat, {}), ("oilskin", oilskin, {"dirt": 0.35}), ("hidecoat", hidecoat, {"dirt": 0.35})):
        add(name + "_b", [dict(JUMPER, tris=1300)], fn, crop=halves("body"), root_at=LOW, texture=1024, **k)
        add(name + "_s", [dict(JUMPER, loose=0.085, tris=1100)], fn, crop=halves("arms"), root_at=ARM, shape=ARMS, cams=ARMCAMS, mud=-9, **k)
    add("platevest", [dict(JUMPER, tris=700, loose=0.10)], platevest, root_at=LOW, dirt=0.4, texture=1024)
    add("deputyvest", [dict(JUMPER, tris=800, loose=0.10)], deputyvest, root_at=LOW, dirt=0.3)
    PANTS = {"name": "toigo_wool_pants", "tris": 1100, "loose": 0.075}
    add("chaps", [dict(PANTS, tris=1000)], chaps, root_at=LOW, cams=LEGCAMS)
    add("waders", [dict(PANTS, tris=1000, loose=0.09), {"name": "scailman_semitransparent_water_boots", "tris": 700, "loose": 0.045}, dict(JUMPER, tris=600, loose=0.095)], wadersall, root_at=LOW, cams=[((2.6, 13.5, 3.4), (0, 0, 2.3), 74), ((-7.6, -10.5, 3.4), (0, 0, 2.3), 74)])
    add("hideleggings", [dict(PANTS, tris=800)], hideleggings, root_at=LOW, cams=LEGCAMS, dirt=0.35)
    add("rubberboots", [{"name": "scailman_semitransparent_water_boots", "tris": 900, "loose": 0.06}], rubberboots, root_at=LOW, cams=[((2.6, 5.4, 2.0), (0, 0.2, 0.75), 70), ((-3.6, -4.4, 2.0), (0, 0.2, 0.75), 70)])
    add("feltboots", [{"name": "scailman_semitransparent_water_boots", "tris": 900, "loose": 0.115}], feltboots, root_at=LOW, cams=[((2.6, 5.4, 2.0), (0, 0.2, 0.75), 70), ((-3.6, -4.4, 2.0), (0, 0.2, 0.75), 70)], dirt=0.35)
    add("toecaps", [{"name": "toigo_ankle_boots_male", "tris": 800, "loose": 0.055}], toecaps, root_at=LOW, cams=[((2.6, 4.2, 1.8), (0, 0.3, 0.4), 80), ((-3.0, -3.4, 1.8), (0, 0.3, 0.4), 80)])
    SLEEVES = dict(JUMPER, loose=0.075, tris=500)
    add("wraps", [SLEEVES], wraps, root_at=ARM, shape=ARMS, cams=ARMCAMS, mud=-9)
    add("bracers", [SLEEVES], bracers, root_at=ARM, shape=ARMS, cams=ARMCAMS, mud=-9, dirt=0.35)
    GLOVES = {"name": "culturalibre_hero-heroine_gloves_2", "tris": 1500, "loose": 0.022}
    add("gauntlets", [dict(GLOVES, tris=900)], gauntlets, root_at=ARM, shape=ARMS, cams=ARMCAMS, mud=-9)
    add("gauntlets_own", [dict(GLOVES, tris=2400)], gauntlets, root_at=ARM, shape=ARMS, cams=ARMCAMS, mud=-9, fingers=True, texture=1024)
