"""What a Stander's grown into: bark up both legs, round its body and out along its arms, a torn-off hollow top with its
head in it, roots where its feet are and twigs where its fingers were.

It was somebody who'd gone up there to hunt, and was good at keeping still.
"""
import math
import numpy as np

UP, FRONT = np.array([0, 0, 1.0]), np.array([0, 1.0, 0])
unit = lambda a: a / max(np.linalg.norm(a), 1e-9)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


class Wood:
    """Bark as it's made: points, faces, where on the bark each corner is (round it and along it, in studs) and what
    each point rides on"""

    def __init__(self, names):
        self.names, self.v, self.f, self.uv, self.w = names, [], [], [], []

    def point(self, p, w):
        self.v.append(np.asarray(p, float))
        self.w.append(w)
        return len(self.v) - 1

    def mark(self, u, v):
        self.uv.append((u, v))
        return len(self.uv) - 1

    def face(self, *corners):
        ids = [i for i, _ in corners]
        q = [c for k, c in enumerate(corners) if c[0] not in ids[:k]]
        # nothing with no size to it
        p = [self.v[i] for i, _ in q]
        if len(q) >= 3 and np.linalg.norm(sum(np.cross(p[k] - p[0], p[k + 1] - p[0]) for k in range(1, len(p) - 1))) > 1e-5:
            self.f.append(q)

    def on(self, bone):
        return {bone: 1.0}

    def limb(self, pts, rad, sides, weigh, r, cap=True, rough=0.12):
        """A tapering branch along some points"""
        pts = np.asarray(pts, float)
        n = len(pts)
        t = np.gradient(pts, axis=0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        a = unit(np.cross(t[0], [0.31, 0.93, 0.17]))
        run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        ids, uvs, off = [], [], r.uniform(0, 40)
        for k in range(n):
            a = unit(a - t[k] * (a @ t[k]))
            b = np.cross(t[k], a)
            tip = k == n - 1 and rad[k] < 0.02
            row = []
            for s in range(1 if tip else sides):
                w = 2 * math.pi * s / sides
                q = rad[k] * (1 + rough * r.uniform(-1, 1))
                row.append(self.point(pts[k] + (a * math.cos(w) + b * math.sin(w)) * (0 if tip else q), weigh(k / (n - 1))))
            ids.append(row * sides if tip else row)
            uvs.append([self.mark(off + s * 0.13, off + run[k]) for s in range(sides + 1)])
        for k in range(n - 1):
            for s in range(sides):
                e = (s + 1) % sides
                self.face((ids[k][s], uvs[k][s]), (ids[k][e], uvs[k][s + 1]), (ids[k + 1][e], uvs[k + 1][s + 1]), (ids[k + 1][s], uvs[k + 1][s]))
        if cap and len(set(ids[-1])) > 2:
            self.face(*[(ids[-1][s], uvs[-1][s]) for s in range(sides)])

    def piece(self, name, tris, tint, kind="bark"):
        from build import Piece
        w = {b: np.zeros(len(self.v)) for b in self.names}
        for i, d in enumerate(self.w):
            for b, k in d.items():
                w[b][i] = k
        return Piece(name, np.array(self.v), self.f, np.array(self.uv), w, tris, kind, None, tint)


class Chain:
    """A run of joints with a body round it: turns a point into how far along, which way round and how far out"""

    def __init__(self, pts, ahead):
        self.p = np.asarray(pts, float)
        self.run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(self.p, axis=0), axis=1))]
        self.long = self.run[-1]
        self.t = [unit(b - a) for a, b in zip(self.p, self.p[1:])]
        self.ahead = ahead

    def frame(self, s):
        k = int(np.clip(np.searchsorted(self.run, s, side="right") - 1, 0, len(self.t) - 1))
        at = self.p[k] + self.t[k] * (s - self.run[k])
        # the way it goes bends round a joint rather than snapping
        t = self.t[k]
        for q in range(1, len(self.p) - 1):
            d = s - self.run[q]
            if abs(d) < 0.3:
                t = unit(self.t[q - 1] * (0.5 - d / 0.6) + self.t[q] * (0.5 + d / 0.6))
        x = unit(np.cross(self.ahead, t))
        return at, t, x, np.cross(t, x)  # angle 0 along x, a quarter turn along the last: ahead

    def spot(self, s, an, rad):
        at, t, x, y = self.frame(s)
        return at + (x * math.cos(an) + y * math.sin(an)) * rad

    def read(self, V):
        """For lots of points: how far along, which way round, how far out"""
        best = np.full(len(V), 1e9)
        S, A, R = np.zeros(len(V)), np.zeros(len(V)), np.zeros(len(V))
        for k, t in enumerate(self.t):
            long = self.run[k + 1] - self.run[k]
            raw = (V - self.p[k]) @ t
            s = np.clip(raw, -9 if k == 0 else 0, 9 if k == len(self.t) - 1 else long)
            q = V - (self.p[k] + np.outer(s, t))
            d = np.linalg.norm(q, axis=1)
            x = unit(np.cross(self.ahead, t))
            y = np.cross(t, x)
            m = d < best
            best[m] = d[m]
            S[m], A[m], R[m] = (s + self.run[k])[m], np.arctan2(q @ y, q @ x)[m], d[m]
        return S, A, R


def girth(chain, V, stations, around, least, most):
    """How far out the body comes, all round and all along"""
    S, A, R = chain.read(V)
    out = np.zeros((len(stations), around))
    for i, s in enumerate(stations):
        near = np.abs(S - s) < 0.2
        a, r = A[near], R[near]
        for k in range(around):
            an = 2 * math.pi * k / around
            d = np.abs((a - an + math.pi) % (2 * math.pi) - math.pi)
            q = r[(d < 0.42) & (r < most)]
            out[i, k] = np.percentile(q, 88) if len(q) else np.nan
        row = out[i]
        if np.isnan(row).all():
            out[i] = out[i - 1] if i else least
        elif np.isnan(row).any():
            ok = np.nonzero(~np.isnan(row))[0]
            out[i] = np.interp(np.arange(around), np.r_[ok - around, ok, ok + around], np.tile(row[ok], 3))
    for _ in range(2):  # no lumps that aren't its own
        out = (out + np.roll(out, 1, 1) + np.roll(out, -1, 1)) / 3
        q = np.pad(out, ((1, 1), (0, 0)), "edge")
        out = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    return np.clip(out, least, most)


def furrows(u, v, seed):
    """-1..1: long ridges with the grain, broken across here and there"""
    from build import value_noise
    a = value_noise(np.c_[u * 3.3, v * 0.6, np.full(len(u), 7.7)], 1.0, seed)
    b = value_noise(np.c_[u * 7.0, v * 1.9, np.full(len(u), 3.1)], 1.0, seed + 5)
    return np.clip(1.7 * a + 0.9 * b, -1, 1)


def shell(wood, dark, chain, stations, rad, weigh, seed, thick, deep, gone=None, top=None, foot=None, inner=0.1, hollow=None):
    """Bark all the way round a run of joints. gone(s, angle): holes. top(angle), foot(angle): how far along each side of
    it goes before it's torn off, at either end. hollow: where it starts to have an inside you can see"""
    from build import value_noise
    rows, n = len(stations), rad.shape[1]
    an = 2 * math.pi * np.arange(n) / n
    s2, a2 = np.meshgrid(stations, an, indexing="ij")
    u = (a2 * rad.mean()).ravel()
    ridge = furrows(u, s2.ravel(), seed).reshape(rows, n)
    lump = value_noise(np.c_[np.cos(a2.ravel()) * 1.4, np.sin(a2.ravel()) * 1.4, s2.ravel() * 0.8], 1.0, seed + 11).reshape(rows, n)
    out = rad + thick * (1 + 0.45 * lump) + deep * ridge
    end = np.array([top(a) for a in an]) if top else np.full(n, stations[-1] + 9)
    first = np.array([foot(a) for a in an]) if foot else np.full(n, stations[0] - 9)
    # wood doesn't tear along straight lines
    r = np.random.default_rng(seed)
    row = np.gradient(np.asarray(stations, float))
    shift = r.uniform(-0.36, 0.36, (rows, n)) * row[:, None]
    shift[0], shift[-1] = 0, 0
    turn = r.uniform(-0.27, 0.27, (rows, n)) * 2 * math.pi / n
    ids, ins, uvs = np.zeros((rows, n), int), np.zeros((rows, n), int), np.zeros((rows, n + 1), int)
    for i, s in enumerate(stations):
        for k in range(n):
            at = max(min(s + shift[i, k], end[k]), first[k])
            w = weigh(at)
            ids[i, k] = wood.point(chain.spot(at, an[k] + turn[i, k], out[i, k]), w)
            ins[i, k] = dark.point(chain.spot(at, an[k] + turn[i, k], out[i, k] - inner), w)
        for k in range(n + 1):
            uvs[i, k] = wood.mark(2 * math.pi * k / n * rad.mean(), s + seed * 3.3)
    solid = np.ones((rows - 1, n), bool)
    if gone:
        for i in range(rows - 1):
            for k in range(n):
                solid[i, k] = not gone((stations[i] + stations[i + 1]) / 2, an[k] + math.pi / n)
    for i in range(rows - 1):
        for k in range(n):
            e = (k + 1) % n
            if solid[i, k]:
                if stations[i] < max(end[k], end[e]) + 0.2 and stations[i + 1] > min(first[k], first[e]) - 0.2:
                    wood.face((ids[i, k], uvs[i, k]), (ids[i, e], uvs[i, k + 1]), (ids[i + 1, e], uvs[i + 1, k + 1]), (ids[i + 1, k], uvs[i + 1, k]))
                    if hollow is not None and stations[i + 1] > hollow:
                        c = [(ins[i, k], 0), (ins[i + 1, k], 0), (ins[i + 1, e], 0), (ins[i, e], 0)]
                        dark.face(*c)
            else:
                # the lip round a hole
                for (i1, k1, i2, k2, ni, nk) in ((i, k, i, e, i - 1, k), (i + 1, e, i + 1, k, i + 1, k), (i + 1, k, i, k, i, k - 1), (i, e, i + 1, e, i, e)):
                    if 0 <= ni < rows - 1 and solid[ni, nk % n]:
                        o1, o2 = dark.point(wood.v[ids[i1, k1]], wood.w[ids[i1, k1]]), dark.point(wood.v[ids[i2, k2]], wood.w[ids[i2, k2]])
                        dark.face((o2, 0), (o1, 0), (ins[i1, k1], 0), (ins[i2, k2], 0))
    if top:  # the edge of the tear has a thickness too
        for k in range(n):
            e = (k + 1) % n
            if end[k] < stations[-1] + 1 and (gone is None or solid[-1, k]):
                a, b = ids[-1, k], ids[-1, e]
                o1, o2 = dark.point(wood.v[a], wood.w[a]), dark.point(wood.v[b], wood.w[b])
                dark.face((o1, 0), (o2, 0), (ins[-1, e], 0), (ins[-1, k], 0))
    return solid


def timber(pieces, joints):
    from build import Piece, value_noise
    r = np.random.default_rng(31)
    names = list(pieces[0].w)
    J = lambda n: np.asarray(joints[n][0], float)
    body = [p for p in pieces if p.kind not in ("eye", "hair")]
    V = np.concatenate([p.v for p in body])
    W = {b: np.concatenate([p.w[b] for p in body]) for b in names}
    share = lambda *bones: sum(W[b] for b in names if any(b.startswith(x) for x in bones))
    wood, dark = Wood(names), Wood(names)
    dark.mark(0, 0)
    hidden = []  # (chain, stations, solid, mask of points it covers)
    head = np.mean([joints["eye_l"][0], joints["eye_r"][0]], 0) + np.array([0, -0.30, 0.06])

    # -- the body, up to where it's torn off round its head
    pel, s1, s3, nk = J("pelvis"), J("spine_01"), J("spine_03"), J("neck_01")
    low = pel - UP * 1.30
    chain = Chain([low, s1, s3, nk + FRONT * -0.02, np.array([0, head[1] - 0.05, head[2] + 1.5])], FRONT)
    collar = chain.run[3]
    st = np.r_[np.linspace(0, collar, 19), collar + np.array([0.14, 0.32, 0.55, 0.80, 1.06, 1.34, 1.64, 1.96])]
    n = 34
    own = (share("pelvis", "Root", "spine", "clavicle", "thigh") > 0.5) & (np.abs(V[:, 0]) < 0.84) & (V[:, 2] > low[2] - 0.2)
    rad = girth(chain, V[own], st, n, 0.42, 0.90)
    hem = np.searchsorted(st, 1.0)
    for i in range(hem):  # over the tops of its legs: room enough in there for both
        an = 2 * math.pi * np.arange(n) / n
        rad[i] = 0.62 + 0.10 * np.abs(np.cos(an)) + 0.05 * (1 - st[i])
    rad[hem] = (rad[hem - 1] + rad[hem + 1]) / 2
    for i, s in enumerate(st):  # above the shoulders there's only the hollow, and room in it to turn its head
        k = smooth((s - collar + 0.35) / 0.5)
        an = 2 * math.pi * np.arange(n) / n
        rad[i] = rad[i] * (1 - k) + (0.60 - 0.05 * np.sin(an) - 0.03 * max(0, s - collar - 0.5)) * k
    heights = {}

    def top(a):
        f = math.sin(a)  # 1 in front, -1 behind
        key = round(a, 4)
        if key not in heights:
            k = len(heights)
            # higher at one shoulder than the other, and torn: a few long splinters and a lot of short ones
            tall = 0.02 + 1.45 * smooth((0.45 - f) / 0.8) * (0.78 + 0.24 * math.cos(a + 0.5))
            heights[key] = collar + tall * (r.uniform(0.86, 1.02) if k % 2 else r.uniform(0.52, 0.80)) + (r.uniform(0.25, 0.75) if k % 7 in (1, 5) and f < 0.1 else 0)
        return heights[key]

    lows = {}

    def hang(a):
        key = round(a, 4)
        if key not in lows:
            k = len(lows)
            lows[key] = r.uniform(0.0, 0.35) if k % 3 == 0 else r.uniform(0.35, 0.85)
        return lows[key]

    def split(s, a):
        # a long tear down the front of it, where you can see who it was
        d = (a - math.pi / 2 - 0.10 * math.sin(s * 3.1) + math.pi) % (2 * math.pi) - math.pi
        mid, half = collar - 0.80, 0.95
        x = (s - mid) / half
        return abs(x) < 1 and abs(d) < 0.36 * (1 - x * x) ** 0.6 * (1 + 0.40 * math.sin(s * 8))
    seg = [("pelvis", 0.0), ("spine_01", chain.run[1] + 0.1), ("spine_03", chain.run[2])]

    def bones_at(s):
        a, b, c = seg[1][1], seg[2][1], 0.35
        k1, k2 = float(smooth((s - a + c / 2) / c)), float(smooth((s - b + c / 2) / c))
        return {"pelvis": 1 - k1, "spine_01": k1 * (1 - k2), "spine_03": k1 * k2}
    ok = shell(wood, dark, chain, st, rad, bones_at, 41, 0.075, 0.095, gone=split, top=top, foot=hang, inner=0.13, hollow=collar - 0.3)
    hidden.append((chain, st, ok, share("pelvis", "Root", "spine", "clavicle") > 0.5, collar - 0.1))

    # -- legs: two stems that stand like one
    for l, side in (("l", -1), ("r", 1)):
        hip, knee, foot = J("thigh_" + l), J("calf_" + l), J("foot_" + l)
        ch = Chain([hip + UP * 0.12, knee, foot + UP * 0.02], FRONT)
        m = 17
        st = np.linspace(0.05, ch.long - 0.02, 15)
        own = share("thigh_" + l, "calf_" + l) > 0.5
        rad = np.minimum(girth(ch, V[own], st, m, 0.20, 0.50), (0.40 - 0.13 * smooth(st / ch.long * 1.3))[:, None])
        rad += (0.15 * smooth((st - ch.long + 0.7) / 0.7))[:, None]  # wider where it goes into the ground
        torn = (lambda s, a, k=ch.run[1]: abs((a - 1.9 + math.pi) % (2 * math.pi) - math.pi) < 0.62 * max(0, 1 - ((s - k + 0.55) / 0.42) ** 2) ** 0.6) if side > 0 else None
        k = ch.run[1]
        ok = shell(wood, dark, ch, st, rad, lambda s, k=k, l=l: {"thigh_" + l: 1 - float(smooth((s - k + 0.16) / 0.32)), "calf_" + l: float(smooth((s - k + 0.16) / 0.32))}, 53 + side, 0.055, 0.07, gone=torn)
        hidden.append((ch, st, ok, own, 99))
        # roots, over its boots and down into the ground
        for w_, long in ((1.57 + side * 0.25, 0.95), (1.57 - side * 0.55, 0.75), (1.57 - side * 1.5, 0.62), (1.57 + side * 2.6, 0.55), (1.57 + side * 1.35 * -1.9, 0.60)):
            out = np.array([math.cos(w_), math.sin(w_), 0])
            a = foot + np.array([0, 0, 0.18]) + out * 0.16
            b = np.array([foot[0], foot[1], 0.16]) + out * (0.30 + long * 0.28)
            c = np.array([foot[0], foot[1], 0.02]) + out * (0.30 + long * 0.75) + np.cross(UP, out) * r.uniform(-0.14, 0.14)
            wood.limb([a, b, c, c + out * long * 0.35 - UP * 0.08], [0.17, 0.13, 0.075, 0.01], 5, lambda _u, l=l: {"foot_" + l: 1.0}, r)

    # -- arms: broken limbs, and what's left of its hands gone to twigs
    for l, side in (("l", -1), ("r", 1)):
        sh, el, wr = J("upperarm_" + l), J("lowerarm_" + l), J("hand_" + l)
        mid = np.asarray(joints["middle_01_" + l][0], float)
        ch = Chain([sh, el, wr, mid + unit(mid - wr) * 0.03], FRONT)
        m = 12
        st = np.linspace(0.02, ch.long, 17)
        own = share("upperarm_" + l, "lowerarm_" + l, "hand_" + l) > 0.5
        rad = np.minimum(girth(ch, V[own], st, m, 0.10, 0.30), (0.235 - 0.12 * smooth(st / ch.long * 1.05))[:, None])
        kb, kw = ch.run[1], ch.run[2]
        rad *= (1 - 0.42 * smooth((st - kw + 0.25) / (ch.long - kw + 0.25)))[:, None]
        bare = (lambda s, a, k=kb: abs((a - 4.4 + math.pi) % (2 * math.pi) - math.pi) < 0.9 * max(0, 1 - ((s - k - 0.42) / 0.30) ** 2) ** 0.6) if side < 0 else None

        def ride(s, l=l, kb=kb, kw=kw):
            a, b = float(smooth((s - kb + 0.13) / 0.26)), float(smooth((s - kw + 0.08) / 0.16))
            return {"upperarm_" + l: 1 - a, "lowerarm_" + l: a * (1 - b), "hand_" + l: a * b}
        ok = shell(wood, dark, ch, st, rad, ride, 67 + side, 0.04, 0.05, gone=bare)
        hidden.append((ch, st, ok, own, 99))
        along = unit(mid - wr)
        for f, long, thick in (("index", 2.1, 0.072), ("middle", 2.55, 0.08), ("ring", 1.65, 0.066), ("pinky", 1.25, 0.056), ("thumb", 0.95, 0.06)):
            a = np.asarray(joints[f"{f}_01_{l}"][0], float)
            tip = np.asarray(joints[f"{f}_03_{l}"][1], float)
            way = unit(unit(tip - a) * 0.5 + along * (0.5 if f != "thumb" else 0.25))
            u_ = unit(np.cross(way, UP))
            v_ = np.cross(way, u_)
            pts, k = [a - way * 0.08], np.zeros(2)
            for q in (0.10, 0.32, 0.56, 0.80, 1.0):  # it changes its mind at every joint
                k = k + r.normal(0, 0.075, 2)
                pts.append(a + way * long * q + (u_ * k[0] + v_ * k[1]) * long * q)
            rides = lambda x, f=f, l=l: {f"{f}_01_{l}" if x < 0.35 else f"{f}_02_{l}": 1.0}
            wood.limb(pts, [thick, thick * 1.1, thick * 0.78, thick * 0.55, thick * 0.3, 0.008], 5, rides, r, rough=0.2)
            for q in ((2, 3) if long > 1.5 else (3,)):
                p, s_ = np.asarray(pts[q]), 1 if r.random() < 0.5 else -1
                w = unit(way * 0.75 + u_ * s_ * r.uniform(0.35, 0.8) + v_ * r.normal(0, 0.4))
                far = long * r.uniform(0.28, 0.42)
                wood.limb([p, p + w * far * 0.5 + v_ * 0.03, p + w * far], [thick * 0.45, thick * 0.3, 0.006], 3, lambda _x, f=f, l=l: {f"{f}_02_{l}": 1.0}, r)
        # a stub or two where it's lost a branch
        for q, sw, long in ((0.55, 0.9, 0.55), (0.85, -0.7, 0.38)):
            p = sh + (el - sh) * q
            w = unit(np.cross(el - sh, FRONT) * side * sw * -1 + unit(el - sh) * 0.35 + FRONT * r.normal(0, 0.5))
            wood.limb([p, p + w * long * 0.6, p + w * long + UP * 0.03], [0.075, 0.05, 0.03], 4, lambda _x, l=l: {"upperarm_" + l: 1.0}, r)

    # -- and what's broken off the trunk of it
    for a, s, long, rise in ((-1.9, collar - 0.35, 1.15, 0.7), (-0.35, collar - 0.95, 0.75, 0.35), (3.6, collar - 1.35, 0.95, 0.5), (4.3, collar + 0.45, 0.70, 0.9), (2.75, collar - 0.5, 0.5, 0.45)):
        p, _t, x, y = chain.frame(s)
        w = unit(x * math.cos(a) + y * math.sin(a))
        p = p + w * 0.42
        e = p + (w + UP * rise) * long * 0.55
        wood.limb([p, e, e + (w * 0.8 + UP * rise * 1.2 + np.cross(UP, w) * r.normal(0, 0.3)) * long * 0.5], [0.105, 0.065, 0.012], 5, lambda _x: {"spine_03": 1.0}, r)
        if long > 0.7:
            q = unit(w * 0.5 + UP * 0.5 + np.cross(UP, w) * (1 if r.random() < 0.5 else -1))
            wood.limb([e, e + q * long * 0.42], [0.042, 0.006], 3, lambda _x: {"spine_03": 1.0}, r)

    # and it's started on its face
    from crust import slab
    skull = np.array([0.300, 0.375, 0.39])
    lots = [slab(r, head, skull, az, el, w_, h_, th, tl, roll=ro) for az, el, w_, h_, th, tl, ro in (
        (-34, 2, 0.24, 0.40, 0.055, 0.10, 6), (-58, -14, 0.30, 0.52, 0.06, 0.14, -8), (-20, 34, 0.26, 0.42, 0.055, 0.12, 12), (-66, 24, 0.34, 0.50, 0.065, 0.16, 4),
        (22, 44, 0.24, 0.36, 0.05, 0.10, -14), (-95, 2, 0.36, 0.58, 0.07, 0.2, 0), (88, 8, 0.32, 0.54, 0.06, 0.16, 8), (62, 32, 0.28, 0.40, 0.055, 0.14, -10), (-30, 62, 0.34, 0.36, 0.06, 0.08, 20), (30, 72, 0.34, 0.36, 0.06, 0.06, -20))]
    fv, ff = [], []
    for a, b in lots:
        ff += [[(int(i) + sum(map(len, fv)), -1) for i in t_] for t_ in b]
        fv.append(a)
    fv = np.concatenate(fv)
    mask = Piece("mask", fv, ff, np.zeros((0, 2)), {b: np.full(len(fv), 1.0 if b == "head" else 0.0) for b in names}, 420, "growth", None, (0.205, 0.180, 0.150))

    # what can't be seen any more needn't be there, and can't poke through
    for p in body:
        cover = np.zeros(len(p.v), bool)
        for ch, st, ok, _own, stop in hidden:
            S, A, R = ch.read(p.v)
            i = np.clip(np.searchsorted(st, S) - 1, 0, len(st) - 2)
            k = np.floor((A % (2 * math.pi)) / (2 * math.pi) * ok.shape[1]).astype(int) % ok.shape[1]
            full = ok & np.roll(ok, 1, 1) & np.roll(ok, -1, 1)
            q = np.pad(full, ((1, 1), (0, 0)), "edge")
            full = q[:-2] & q[1:-1] & q[2:]
            cover |= full[i, k] & (S > st[0] + (1.0 if ch is chain else 0.05)) & (S < min(st[-1], stop) - 0.02) & (R < 0.72)
        hands = sum(p.w[b] for b in names if b[:4] in ("hand", "inde", "midd", "ring", "pink", "thum")) > 0.5
        cover |= hands
        p.faces = [f for f in p.faces if not all(cover[i] for i, _ in f)]
        used = sorted({i for f in p.faces for i, _ in f})
        m = {a: k for k, a in enumerate(used)}
        p.v, p.faces, p.w = p.v[used], [[(m[i], t) for i, t in f] for f in p.faces], {b: a[used] for b, a in p.w.items()}
    pieces[:] = [p for p in pieces if len(p.faces)]
    pieces.append(mask)
    pieces.append(wood.piece("bark", 4700, (0.215, 0.195, 0.165)))
    pieces.append(dark.piece("heart", 800, (0.115, 0.070, 0.045), "heart"))
