"""The man who rang the bell in Tallow, and what the bell's made of him since. You'd have to look to see there was ever a man in
it. What walks is the bell: it's grown four legs, out of the same stone that's come up over everything else, a boulder at a
time, and the front two have hands on. He's what's hanging in it.

  wether.py           writes build/beasts/bellwether_sexton.glb, and build/people/bellwether_sexton.{glb,json,png} for sexton.py
                      to hang the bell on (run that after it)

He starts as anybody in looks.py does: a body, and his good black coat. Then every bone of him is taken from where it was to
where it's got to, and what's on it goes along; and the rest of it's rocks, each one riding stiffly on one bone. The joints have
the names Beast wants.
"""
import json, math, os, shutil, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build
from build import Piece, value_noise
from looks import LOOKS

NAME = "bellwether_sexton"
unit = lambda a: a / max(np.linalg.norm(a), 1e-9)
P = lambda *a: np.array(a, float)
FINGERS = ("Index", "Middle", "Ring", "Pinky", "Thumb")

# Where each joint's got to: (right, forward, up), in studs, stood on all fours. Right side; the left's the same the other way round
NOW = {
    "Pelvis": P(0, -1.05, 3.62), "Spine": P(0, -0.98, 4.15), "Chest": P(0, -0.35, 4.85), "Neck": P(0, 0.52, 4.62), "Head": P(0, 0.72, 2.66),
    "Clav": P(0.25, 0.45, 4.55), "UpArm": P(1.55, 1.45, 3.05), "LoArm": P(2.55, 1.55, 2.15), "Hand": P(2.25, 2.35, 0.86),
    "Thigh": P(1.35, -1.35, 3.10), "Calf": P(2.35, -0.95, 2.42), "Foot": P(2.08, -2.32, 1.38), "Hoof": P(2.16, -2.02, 0.32),
}
TIP = {"Head": P(0, 0.82, 1.86), "Hand": unit(P(0.06, 0.88, -0.48)), "Hoof": P(2.22, -1.30, 0.04)}
# how thick it is now next to how thick it was: (across, through)
THICK = {"Pelvis": (1.05, 1.05), "Spine": (1.0, 1.05), "Chest": (1.0, 1.15), "Neck": (0.80, 0.80), "Head": (1.16, 1.16), "Jaw": (1.16, 1.16), "Clav": (1.1, 1.1), "UpArm": (1.1, 1.1), "LoArm": (1, 1), "Hand": (1, 1),
         "Thigh": (0.95, 0.95), "Calf": (1, 1), "Foot": (1, 1), "Hoof": (1, 1)}
LONG = {"Index": (0.50, 0.40, 0.34), "Middle": (0.54, 0.44, 0.36), "Ring": (0.50, 0.40, 0.34), "Pinky": (0.42, 0.32, 0.28), "Thumb": (0.42, 0.40, 0.32)}  # his fingers
SPREAD = {"Index": (-0.36, -0.10), "Middle": (-0.12, -0.02), "Ring": (0.12, 0.06), "Pinky": (0.35, 0.18), "Thumb": (-0.50, -0.75)}  # where each starts across his hand (from the thumb's side), and which way it goes
PALM = 0.81
LIP, MOUTH = 2.90, 2.28  # how high the edge of the bell is, and how wide
# what swings by itself: what's left of his coat, all round under the edge of it. (which way round, how far in, how long, how many)
RAGS = [(78, 0.35, 1.75, 3), (103, 0.30, 1.45, 3), (-74, 0.35, 1.5, 3), (-101, 0.30, 1.85, 3), (162, 0.35, 1.7, 3), (182, 0.30, 2.05, 3), (203, 0.35, 1.6, 3), (180, 1.15, 1.5, 2)]


def bones():
    """{name: (its parent, which of MakeHuman's it was)}, in order"""
    out = {}
    for b, (parent, src, *_r) in build.skeleton(True).items():
        out[b] = (parent, list(src))
    for s, l in (("L", "l"), ("R", "r")):
        out["Foot" + s] = ("Calf" + s, ["foot_" + l])
        out["Hoof" + s] = ("Foot" + s, ["ball_" + l])
    return out


BONES = bones()


def frame(y, x):
    """a turn, as columns, with y down the bone"""
    y = unit(y)
    x = unit(x - y * (x @ y))
    return np.stack([x, y, np.cross(x, y)], 1)


def stem(b):
    """(which kind of a bone, which side it's on, how far along a finger)"""
    k = b.rstrip("123")
    n = b[len(k):]
    return (k[:-1], k[-1], n) if k[-1] in "LR" and k not in ("Neck",) else (k, "", n)


def was(J):
    """Every bone the way it was: {name: (head, tail, turn)}"""
    out = {}
    X = P(1, 0, 0)
    trunk = {"Pelvis": ("pelvis", "spine_01"), "Spine": ("spine_01", "spine_03"), "Chest": ("spine_03", "neck_01"), "Neck": ("neck_01", "head"), "Head": ("head", None)}
    for b, (parent, src) in BONES.items():
        k, s, n = stem(b)
        l = {"L": "l", "R": "r", "": ""}[s]
        g = lambda name, end=0: J[name + "_" + l][end]
        if b in trunk:
            a, c = trunk[b]
            h, t = J[a][0], J[c][0] if c else J[a][1]
            R = frame(t - h, X)
        elif b == "Jaw":
            h = J["head"][0] + P(0, 0.14, 0.02)
            t = h + P(0, 0.30, -0.16)
            R = frame(t - h, -X)
        elif k == "Clav":
            h, t = g("clavicle"), g("upperarm")
            R = frame(t - h, X)
        elif k in ("UpArm", "LoArm"):
            a, e, w = g("upperarm"), g("lowerarm"), g("hand")
            x = np.cross(e - (a + w) / 2, w - a)
            h, t = (a, e) if k == "UpArm" else (e, w)
            R = frame(t - h, x)
        elif k in ("Thigh", "Calf", "Foot", "Hoof"):
            h, t = {"Thigh": (g("thigh"), g("calf")), "Calf": (g("calf"), g("foot")), "Foot": (g("foot"), g("ball")), "Hoof": (g("ball"), g("ball", 1))}[k]
            R = frame(t - h, X)
        else:
            w, m = g("hand"), g("middle_01")
            palm = np.cross(m - w, g("index_01") - g("pinky_01"))
            c = g("middle_03", 1) - m
            palm = palm if palm @ (c - unit(m - w) * (c @ unit(m - w))) > 0 else -palm
            if k == "Hand":
                h, t = w, m
            else:
                h, t = g(f"{k.lower()}_0{n}"), g(f"{k.lower()}_0{n}", 1)
                if k == "Thumb":
                    palm = (m + g("pinky_01")) / 2 + unit(palm) * 0.35 - h
            y = unit(t - h)
            R = frame(y, np.cross(y, palm))
        out[b] = (h, t, R)
    return out


def now(old):
    """And the way it is: {name: (head, tail, turn, how much bigger each way)}"""
    out = {}
    X = P(1, 0, 0)
    for b, (parent, _) in BONES.items():
        k, s, n = stem(b)
        m = P(-1 if s == "L" else 1, 1, 1)
        at = lambda q: NOW[q] * m
        h0, t0, R0 = old[b]
        far = np.linalg.norm(t0 - h0)
        if b in ("Pelvis", "Spine", "Chest", "Neck"):
            h, t = NOW[b], NOW[{"Pelvis": "Spine", "Spine": "Chest", "Chest": "Neck", "Neck": "Head"}[b]]
            R = frame(t - h, X)
        elif b == "Head":
            # it's hung upside down, and it's looking the way he's going
            h, t = NOW[b], TIP[b]
            R = frame(t - h, -X)
        elif k == "Clav":
            h, t = at("Clav"), at("UpArm")
            R = frame(t - h, X)
        elif k in ("UpArm", "LoArm"):
            a, e, w = at("UpArm"), at("LoArm"), at("Hand")
            h, t = (a, e) if k == "UpArm" else (e, w)
            R = frame(t - h, np.cross(e - (a + w) / 2, w - a))
        elif k in ("Thigh", "Calf", "Foot"):
            a, e, w = at("Thigh"), at("Calf"), at("Foot")
            h, t = {"Thigh": (a, e), "Calf": (e, w), "Foot": (w, at("Hoof"))}[k]
            R = frame(t - h, np.cross(w - a, e - (a + w) / 2) if k != "Foot" else X)
        elif k == "Hoof":
            h, t = at("Hoof"), TIP["Hoof"] * m
            R = frame(t - h, X)
        elif k == "Hand":
            h = at("Hand")
            y = TIP["Hand"] * m
            t = h + y * PALM
            R = frame(y, np.cross(y, P(0, 0, -1)))
        elif k in FINGERS:
            # out from the end of his palm, each a bit further round than the one before it
            hh, _, hR, _k = out["Hand" + s]
            at_, way = SPREAD[k]
            in_ = -1 if s == "R" else 1  # which way his thumb is, across it
            n_ = int(n) - 1
            if n_ == 0:
                h = hh + hR @ P(in_ * -at_, PALM * (1.0 if k != "Thumb" else 0.36), 0.02)
            else:
                h = out[parent][1]
            bend = (-0.22, 0.12, 0.42)[n_]
            y = hR @ P(in_ * -math.sin(way) * math.cos(bend), math.cos(way) * math.cos(bend), math.sin(bend))
            R = frame(y, np.cross(y, hR[:, 2]))
            t = h + R[:, 1] * LONG[k][n_]
        else:
            # wherever what it's on has taken it
            ph, pt, pR, pk = out[parent]
            oh, _, oR = old[parent]
            h = ph + pR @ (pk * (oR.T @ (h0 - oh)))
            R = pR @ oR.T @ R0
            t = h + R[:, 1] * far * 1.16
        thick = THICK.get(k if s else b, (1.0, 1.0))
        out[b] = (h, t, R, P(thick[0], np.linalg.norm(t - h) / far, thick[1]))
    return out


def gather(w):
    """Its weights, by our names for them"""
    n = len(next(iter(w.values())))
    out = {b: sum((w[s] for s in src if s in w), np.zeros(n)) for b, (_, src) in BONES.items()}
    if "Root" in w:
        out["Pelvis"] = out["Pelvis"] + 0
    tot = sum(out.values())
    out["Pelvis"] = out["Pelvis"] + np.where(tot < 1e-3, 1.0, 0.0)
    tot = np.maximum(sum(out.values()), 1e-9)
    return {b: x / tot for b, x in out.items()}


def carry(p, old, new):
    """Takes it from the way it was to the way it is"""
    v = np.zeros_like(p.v)
    for b in BONES:
        w = p.w[b]
        if w.max() < 1e-4:
            continue
        h0, _, R0 = old[b]
        h1, _, R1, k = new[b]
        v += w[:, None] * (h1 + ((p.v - h0) @ R0 * k) @ R1.T)
    p.v = v


def ease(p, times=6, much=0.5, where=None):
    """Takes the pinch out of wherever it's folded"""
    a = np.concatenate([[(f[k][0], f[(k + 1) % len(f)][0]) for k in range(len(f))] for f in p.faces])
    a = np.unique(np.sort(a, axis=1), axis=0)
    n = np.bincount(a.ravel(), minlength=len(p.v)).astype(float)
    edge = np.zeros(len(p.v), bool)
    cnt = {}
    for f in p.faces:
        for k in range(len(f)):
            e = tuple(sorted((f[k][0], f[(k + 1) % len(f)][0])))
            cnt[e] = cnt.get(e, 0) + 1
    for (i, j), c in cnt.items():
        if c == 1:
            edge[i] = edge[j] = True
    k = np.where(edge | (n == 0), 0.0, much)
    if where is not None:
        k = k * where
    for _ in range(times):
        m = np.zeros_like(p.v)
        np.add.at(m, a[:, 0], p.v[a[:, 1]])
        np.add.at(m, a[:, 1], p.v[a[:, 0]])
        p.v = p.v + (m / np.maximum(n, 1)[:, None] - p.v) * k[:, None]


def cut(p, keep):
    """Only what's kept of it"""
    f = [q for q in p.faces if all(keep[i] for i, _ in q)]
    p.v, p.faces, p.w = build.compact(p.v, f, p.w)


def along(v, a, b):
    return ((v - a) @ (b - a)) / ((b - a) @ (b - a))


def strip(r, at, out, long, wide, names, weights, n=5):
    """A length of torn black cloth, hanging, with a fold down it. It's got a back as well"""
    out = unit(P(out[0], out[1], 0) + 1e-6)
    side = P(-out[1], out[0], 0)
    ph = r.uniform(0, 6)
    v, f = [], []
    ends = [r.uniform(0.80, 1.05) for _ in range(4)]
    for back in (0, 1):
        for i in range(n + 1):
            u = i / n
            for q in range(4):
                x = q / 3 - 0.5
                w = wide * (1 - 0.35 * u) * (1 + 0.12 * math.sin(ph + i * 2.1 + q))
                fold = 0.09 * math.sin(q * 2.1 + ph) + 0.05 * math.sin(ph * 2 + i * 1.7)
                z = -long * u * (ends[q] if i == n else 1)
                v.append(at + side * (x * w + 0.05 * math.sin(ph + i * 0.9)) + out * (fold * (0.3 + 0.7 * u) + 0.10 * u - 0.02 * back) + P(0, 0, z))
    m = (n + 1) * 4
    for back in (0, 1):
        for i in range(n):
            for q in range(3):
                a, b, c, d = (back * m + i * 4 + q, back * m + i * 4 + q + 1, back * m + (i + 1) * 4 + q + 1, back * m + (i + 1) * 4 + q)
                f.append([(a, -1), (d, -1), (c, -1), (b, -1)] if back == 0 else [(a, -1), (b, -1), (c, -1), (d, -1)])
    return np.array(v), f, {b: np.full(len(v), weights.get(b, 0.0)) for b in names}


def lots(names):
    """A heap of pieces, to put one at a time"""
    V, F, W = [], [], {b: [] for b in names}

    def add(v, f, w):
        k = sum(len(x) for x in V)
        V.append(v)
        F.extend([[(int(i[0] if isinstance(i, tuple) else i) + k, -1) for i in q] for q in f])
        for b in names:
            x = w.get(b, 0.0)
            W[b].append(x if isinstance(x, np.ndarray) else np.full(len(v), float(x)))

    def done(name, *rest):
        return Piece(name, np.concatenate(V), F, np.zeros((0, 2)), {b: np.concatenate(W[b]) for b in names}, *rest)
    return add, done


def rag(i):
    """where one's hung from"""
    a, in_, long, _n = RAGS[i]
    a = math.radians(a)
    return P(math.sin(a) * (MOUTH - in_), math.cos(a) * (MOUTH - in_), LIP + 0.28), long, P(math.sin(a), math.cos(a), 0)


def tatters(names, r):
    """What's left of the skirts of his coat"""
    add, done = lots(names)
    for i, (_a, _in, long, n) in enumerate(RAGS):
        at, long, out = rag(i)
        side = P(-out[1], out[0], 0)
        for k in range(n):
            v, f, w = strip(r, at + side * (k - (n - 1) / 2) * 0.33 + out * r.uniform(-0.08, 0.04), out, long * r.uniform(0.70, 1.0) + 0.28, r.uniform(0.34, 0.52), names, {"Rag%d" % (i + 1): 1.0})
            add(v, f, w)
    return done("tatters", 99999, "cloth", None, (0.050, 0.046, 0.048), {"boost": 0.8})


_ball = None


def rock(r, at, size, turn=None, faces=13, flat=0.30):
    """One boulder: a ball with a dozen slices off it, and then left out in the rain. size: half of it, each way"""
    global _ball
    import trimesh
    if _ball is None:
        _ball = trimesh.creation.icosphere(subdivisions=3)
    v = _ball.vertices.copy()
    for _ in range(faces):
        n = unit(r.normal(size=3))
        d = r.uniform(1 - flat, 0.95)
        v -= np.outer(np.maximum(0, v @ n - d), n)
    s = int(r.integers(1, 9999))
    v = v * (1 + 0.055 * value_noise(v, 1.7, s) + 0.022 * value_noise(v, 4.5, s + 1))[:, None]
    v = v * np.array(size)
    if turn is not None:
        v = v @ np.array(turn).T
    return v + at, _ball.faces.copy()


def boulders(names, new, r):
    """His legs, and his arms. Biggest at the top, where they've grown out through the edge of the bell"""
    out = []

    def put(bone, at, size, turn=None, tris=110, faces=13):
        v, f = rock(r, at, size, turn, faces)
        w = {b: np.full(len(v), 1.0 if b == bone else 0.0) for b in names}
        out.append(Piece("rock%d" % len(out), v, [[(int(i), -1) for i in q] for q in f], np.zeros((0, 2)), w, tris, "boulder", None, (0.30, 0.282, 0.245), {}))

    def jig(k=0.10):
        return frame(P(0, 1, 0) + r.normal(0, k * 2, 3), P(1, 0, 0) + r.normal(0, k * 2, 3))
    for s in "LR":
        m = P(-1 if s == "L" else 1, 1, 1)
        big = 1.06 if s == "L" else 0.97  # he leads with the one side
        A = lambda b, u, off=(0, 0, 0): new[b][0] * (1 - u) + new[b][1] * u + P(*off) * m
        R = lambda b: new[b][2] @ jig(0.05)
        # in front
        put("Clav" + s, NOW["UpArm"] * m + P(0.20, 0.10, 0.10) * m, P(0.98, 0.94, 0.86) * big, jig(), 170, 16)
        put("Clav" + s, NOW["UpArm"] * m + P(-0.42, 0.62, 0.02) * m, P(0.52, 0.46, 0.50) * big, jig(), 90)
        put("Clav" + s, NOW["UpArm"] * m + P(0.62, -0.68, 0.10) * m, P(0.46, 0.50, 0.46) * big, jig(), 90)
        put("UpArm" + s, A("UpArm" + s, 0.62), P(0.70, 0.74, 0.68) * big, R("UpArm" + s), 130)
        put("LoArm" + s, A("LoArm" + s, 0.02, (0.10, -0.12, 0.02)), P(0.64, 0.58, 0.66) * big, R("LoArm" + s), 120)
        put("LoArm" + s, A("LoArm" + s, 0.46), P(0.66, 0.62, 0.62) * big, R("LoArm" + s), 130)
        put("LoArm" + s, A("LoArm" + s, 0.84, (-0.04, 0.02, 0)), P(0.56, 0.42, 0.54) * big, R("LoArm" + s), 110)
        hR = new["Hand" + s][2]
        put("Hand" + s, A("Hand" + s, 0.10), P(0.44, 0.40, 0.36) * big, R("Hand" + s), 100)
        put("Hand" + s, A("Hand" + s, 0.66) - hR[:, 2] * 0.05, P(0.54, 0.44, 0.30) * big, hR @ jig(0.03), 120)
        for k in FINGERS:
            for n in "123":
                b = k + s + n
                w = {"1": 0.185, "2": 0.165, "3": 0.140}[n] * (1.12 if k == "Thumb" else 0.92 if k == "Pinky" else 1.0) * big
                L = np.linalg.norm(new[b][1] - new[b][0])
                put(b, A(b, 0.50), P(w, L * 0.60, w * 0.95), new[b][2] @ jig(0.04), 44, 9)
        # and behind
        put("Pelvis", NOW["Thigh"] * m + P(0.22, -0.14, 0.04) * m, P(0.96, 0.92, 0.86) * big, jig(), 170, 16)
        put("Pelvis", NOW["Thigh"] * m + P(-0.50, -0.52, 0.05) * m, P(0.52, 0.46, 0.46), jig(), 90)
        put("Pelvis", NOW["Thigh"] * m + P(0.62, 0.62, 0.08) * m, P(0.42, 0.46, 0.44), jig(), 80)
        put("Thigh" + s, A("Thigh" + s, 0.62), P(0.70, 0.70, 0.66) * big, R("Thigh" + s), 130)
        put("Calf" + s, A("Calf" + s, 0.02, (0.08, 0.10, 0)), P(0.62, 0.56, 0.62) * big, R("Calf" + s), 120)
        put("Calf" + s, A("Calf" + s, 0.50), P(0.60, 0.62, 0.58) * big, R("Calf" + s), 130)
        put("Foot" + s, A("Foot" + s, 0.02, (0, -0.10, 0.05)), P(0.56, 0.50, 0.56) * big, R("Foot" + s), 120)
        put("Foot" + s, A("Foot" + s, 0.62), P(0.50, 0.48, 0.50) * big, R("Foot" + s), 100)
        put("Hoof" + s, A("Hoof" + s, 0.10, (0, 0, 0.05)), P(0.56, 0.48, 0.32) * big, None, 100)
        for q in (-1, 0, 1):
            put("Hoof" + s, A("Hoof" + s, 0.72, (q * 0.34, -0.06 * abs(q), 0.06)), P(0.20, 0.34, 0.19) * big, frame(P(q * 0.16, 1, 0), P(1, 0, 0)), 54, 9)
        # and what's come off those, and stuck in between
        for b, u, k in (("UpArm" + s, 0.25, 3), ("LoArm" + s, 0.24, 3), ("LoArm" + s, 0.68, 3), ("Thigh" + s, 0.25, 3), ("Calf" + s, 0.26, 3), ("Calf" + s, 0.80, 3), ("Foot" + s, 0.38, 2)):
            for q in range(k):
                an = r.uniform(0, 6.28)
                z = r.uniform(0.10, 0.20)
                at = A(b, u) + new[b][2] @ P(math.cos(an) * 0.50, r.normal(0, 0.05), math.sin(an) * 0.50)
                put(b, at, P(z, z * 0.8, z * 0.9) * 1.1, jig(0.5), 24, 7)
    for p in out:
        low = p.v[:, 2].min()
        if low < 0.0:
            p.v[:, 2] = np.maximum(p.v[:, 2], 0.0)
    return out


def sinew(names, new, r):
    """The dark, down the middle of it all"""
    add, done = lots(names)
    for b in BONES:
        k, s, _n = stem(b)
        wide = {"Clav": 0.34, "UpArm": 0.36, "LoArm": 0.34, "Thigh": 0.38, "Calf": 0.34, "Foot": 0.28}.get(k)
        if not wide:
            continue
        h, t, R, _k = new[b]
        L = np.linalg.norm(t - h)
        v = np.array([h + R @ P(math.cos(a) * wide, u * L, math.sin(a) * wide) for u in (-0.08, 0.5, 1.08) for a in [i * math.pi / 3 for i in range(6)]])
        f = [[i * 6 + q, i * 6 + (q + 1) % 6, (i + 1) * 6 + (q + 1) % 6, (i + 1) * 6 + q][::-1] for i in range(2) for q in range(6)] + [[q for q in range(6)], [12 + q for q in range(6)][::-1]]
        add(v, f, {b: 1.0})
    return done("sinew", 99999, "cloth", None, (0.030, 0.027, 0.026), {"boost": 0.4})


def person(look):
    r = np.random.default_rng(149)
    seen = {**{k: look[k] for k in ("shape", "skin", "sunken", "maw", "maw_colour")}, "clothes": [], "no_eyes": True}
    bare, J = build.person(seen)
    suited, _ = build.person({**look, "clothes": look["clothes"], "no_eyes": True})
    skin, suit = bare[0], suited[1]
    for p in (skin, suit):
        p.w = gather(p.w)
    old = was(J)
    new = now(old)
    # there's his head, and his neck; and as much of his coat as goes down into the stone
    arm, leg = np.full(len(suit.v), -9.0), np.full(len(suit.v), -9.0)
    for s in "LR":
        far = sum(suit.w[b] for b in BONES if stem(b)[1] == s and stem(b)[0] in ("LoArm", "Hand") + FINGERS)
        arm = np.where(far > 0.3, 2.0, np.where(suit.w["UpArm" + s] > 0.5, along(suit.v, old["UpArm" + s][0], old["UpArm" + s][1]), arm))
        far = suit.w["Calf" + s] + suit.w["Foot" + s] + suit.w["Hoof" + s]
        leg = np.where(far > 0.3, 2.0, np.where(suit.w["Thigh" + s] > 0.5, along(suit.v, old["Thigh" + s][0], old["Thigh" + s][1]), leg))
    cut(skin, skin.w["Head"] + skin.w["Jaw"] + skin.w["Neck"] > 0.35)
    cut(suit, (arm < 0.6) & (leg < 0.6))
    for p in (skin, suit):
        carry(p, old, new)
        ease(p, 5, 0.5, where=1 - np.clip(p.w["Head"] + p.w["Jaw"], 0, 1))
    # none of him sticks out through the sides of it
    d = np.linalg.norm(suit.v[:, :2], axis=1)
    most = np.interp(suit.v[:, 2], (LIP, 3.6, 4.6, 6.4), (1.95, 1.45, 1.22, 1.05))
    k = np.where(suit.v[:, 2] > LIP, np.minimum(1, most / np.maximum(d, 1e-6)), 1)
    suit.v[:, :2] *= k[:, None]
    h0, _, R0 = old["Head"]
    h1, _, R1, big = new["Head"]
    head = lambda c: tuple(h1 + R1 @ (big * (R0.T @ (np.array(c) - h0))))
    LOOK["_marks"] = [(head(c), rad * 1.2, k_, (0.040, 0.036, 0.034)) for c, rad, k_, _c in seen["_marks"]]
    names = list(BONES) + ["Rag%d" % (i + 1) for i in range(len(RAGS))]
    joints = {b: (new[b][0], new[b][1]) for b in BONES}
    for p in (skin, suit):
        for i in range(len(RAGS)):
            p.w["Rag%d" % (i + 1)] = np.zeros(len(p.v))
    skin.tris, suit.tris = 1100, 1000
    return [skin, suit], joints, names, r, new


def limbs_(new):
    """{name: (parent, head, tail, turn)}: what the rig's made of"""
    out = {b: (BONES[b][0], new[b][0], new[b][1], new[b][2]) for b in BONES}
    for i in range(len(RAGS)):
        at, long, _out = rag(i)
        out["Rag%d" % (i + 1)] = ("Spine", at, at + P(0, 0.02, -long), frame(P(0, 0.02, -long), P(1, 0, 0)))
    return out


def armature(ob, L):
    arm = bpy.data.armatures.new(NAME + "_rig")
    rig = bpy.data.objects.new(NAME + "_rig", arm)
    bpy.context.collection.objects.link(rig)
    build.select(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    made, rest = {}, {}
    for n, (up, a, b, R) in L.items():
        e = arm.edit_bones.new(n)
        e.head, e.tail = Vector(a), Vector(a + R[:, 1] * max(np.linalg.norm(b - a), 0.04))
        e.align_roll(Vector(R[:, 2]))
        if up:
            e.parent = made[up]
        made[n] = e
        Q = np.stack([[c[0], c[2], -c[1]] for c in R.T], 1)
        rest[n] = {"parent": up, "cf": [float(a[0]), float(a[2]), float(-a[1]), *[float(q) for q in Q.reshape(-1)]], "len": float(np.linalg.norm(b - a))}
        if n.startswith("Rag"):
            rest[n]["long"] = rest[n]["len"]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig, rest


LOOK = {**LOOKS[NAME], "dirt": 0.40, "mud": 1.5, "chalk": 0.35, "lichen": 0.35, "sunken": 0.95}
LOOK["shape"] = {**LOOK["shape"], "age": 0.92}


def main():
    os.makedirs(build.OUT, exist_ok=True)
    beasts = os.path.join(os.path.dirname(build.OUT), "beasts")
    os.makedirs(beasts, exist_ok=True)
    build.clear()
    pieces, joints, names, r, new = person(LOOK)
    pieces += [tatters(names, r), sinew(names, new, r)] + boulders(names, new, r)
    table = {n: (None, [n], None, None) for n in names}
    objs = [(build.to_object(p, table), p) for p in pieces]
    for o, p in objs:
        build.thin(o, p.tris)
    # (all the rocks are one thing from here on)
    rocks = [o for o, p in objs if p.kind == "boulder"]
    build.select(*rocks)
    bpy.ops.object.join()
    first = next(p for p in pieces if p.kind == "boulder")
    objs = [(o, p) for o, p in objs if p.kind != "boulder"] + [(rocks[0], first)]
    build.unwrap(objs, LOOK)
    img = bpy.data.images.new(NAME, 1024, 1024)
    for o, p in objs:
        o.data.materials.clear()
        o.data.materials.append(build.shade(p, LOOK, img))
        o.data.uv_layers["new"].active_render = True
        for q in o.data.polygons:
            q.use_smooth = p.kind in ("skin", "cloth")
    build.select(*[o for o, _ in objs])
    s = bpy.context.scene
    s.cycles.samples = 16
    s.render.bake.margin = 6
    bpy.ops.object.bake(type="EMIT")
    img.filepath_raw = f"{build.OUT}/{NAME}_tex.png"
    img.file_format = "PNG"
    img.save()
    mat = bpy.data.materials.new(NAME)
    mat.use_nodes = True
    bs = mat.node_tree.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = 0.85
    t = mat.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    mat.node_tree.links.new(t.outputs[0], bs.inputs["Base Color"])
    for o, _ in objs:
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.data.uv_layers.remove(o.data.uv_layers["old"])
    build.select(*[o for o, _ in objs])
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = ob.data.name = NAME
    rig, rest = armature(ob, limbs_(new))
    build.select(ob)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = rig
    ob.parent = rig
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    co = np.array([v.co[:] for v in ob.data.vertices])
    lo, hi = co.min(0), co.max(0)
    json.dump({"name": NAME, "tris": tris, "min": [lo[0], lo[2], -hi[1]], "max": [hi[0], hi[2], -lo[1]], "bones": rest}, open(f"{build.OUT}/{NAME}.json", "w"), indent=0)
    turn = Matrix.Rotation(math.pi, 4, "Z")
    ob.data.transform(turn)
    rig.data.transform(turn)
    build.select(ob, rig)
    bpy.ops.export_scene.gltf(filepath=f"{build.OUT}/{NAME}.glb", export_format="GLB", use_selection=True, export_yup=True, export_skins=True, export_animations=False, export_image_format="JPEG", export_jpeg_quality=92, export_normals=True)
    shutil.copy(f"{build.OUT}/{NAME}.glb", f"{beasts}/{NAME}.glb")
    ob.data.transform(turn.inverted())
    rig.data.transform(turn.inverted())
    if "--nopreview" not in sys.argv:
        build.preview(f"{build.OUT}/{NAME}.png", LOOK, (560, 460), [((-13, 2.0, 4.0), (0, 0, 2.4), 44), ((-4.5, 12, 3.0), (0, 0, 2.4), 46), ((8, -10, 6.5), (0, 0, 2.4), 46)])
    print(f"BUILT {NAME}: {tris} triangles, {len(rest)} bones, {os.path.getsize(f'{build.OUT}/{NAME}.glb') // 1024} KB; from", lo.round(2), "to", hi.round(2))


if __name__ == "__main__":
    main()
