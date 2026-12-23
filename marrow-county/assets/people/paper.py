"""What a Lodger's wearing: the wallpaper off the inside of the way in, pasted on in lengths, all of it, over its own face
as well. It's been wet and it's dried, so it's split at every joint and hangs off in curls. Somebody it was once has worn
through at one eye and at the mouth. There are laths in its back from the first wall it ever went into.
"""
import math

import numpy as np

UP, FRONT = np.array([0, 0, 1.0]), np.array([0, 1.0, 0])
unit = lambda a: a / max(np.linalg.norm(a), 1e-9)


def lengths(joints):
    """The runs it's been pasted along: (which bones, from, to, how far round one repeat of it goes)"""
    J = lambda n: np.asarray(joints[n][0], float)
    out = [(("pelvis", "spine", "Root", "clavicle"), J("pelvis") - UP, J("neck_01"), 0.46), (("neck", "head", "jaw"), J("neck_01"), J("neck_01") + UP, 0.30)]
    for l in "lr":
        mid = np.asarray(joints[f"middle_01_{l}"][0], float)
        out += [((f"upperarm_{l}",), J(f"upperarm_{l}"), J(f"lowerarm_{l}"), 0.17), ((f"lowerarm_{l}",), J(f"lowerarm_{l}"), J(f"hand_{l}"), 0.14),
                ((f"hand_{l}", f"index_01_{l}", f"middle_01_{l}", f"ring_01_{l}", f"pinky_01_{l}", f"thumb_01_{l}", f"index_02_{l}", f"middle_02_{l}", f"ring_02_{l}", f"pinky_02_{l}", f"thumb_02_{l}",
                  f"index_03_{l}", f"middle_03_{l}", f"ring_03_{l}", f"pinky_03_{l}", f"thumb_03_{l}"), J(f"hand_{l}"), mid, 0.16),
                ((f"thigh_{l}",), J(f"thigh_{l}"), J(f"calf_{l}"), 0.26), ((f"calf_{l}",), J(f"calf_{l}"), J(f"foot_{l}"), 0.20), ((f"foot_{l}", f"ball_{l}"), J(f"foot_{l}"), J(f"foot_{l}") + FRONT, 0.18)]
    return out


def paste(piece, joints):
    """Gives a piece the paper's own measurements: so far round whatever it's on, and so far along, in studs"""
    runs = lengths(joints)
    V = piece.v
    share = np.array([sum((w for b, w in piece.w.items() if any(b == x or b.startswith(x + "_0") for x in bones)), np.zeros(len(V))) for bones, *_ in runs])
    maps = []
    for k, (_bones, a, b, r) in enumerate(runs):
        t = unit(b - a)
        x = unit(np.cross(t, FRONT if abs(t @ FRONT) < 0.8 else UP))
        y = np.cross(t, x)
        q = V - a
        maps.append((np.arctan2(q @ y, q @ x), q @ t, r, k * 0.37))
    paste = []
    for f in piece.faces:
        ids = [i for i, _ in f]
        k = int(np.argmax(share[:, ids].sum(1)))
        an, along, r, off = maps[k]
        first = an[ids[0]]
        paste.append([((first + (an[i] - first + math.pi) % (2 * math.pi) - math.pi) * r + off, along[i] + off * 1.7) for i in ids])
    piece.paste, piece.tex = paste, None


class Sheets:
    def __init__(self, names):
        self.names, self.v, self.f, self.uv, self.w = names, [], [], [], []

    def ribbon(self, at, n, along, long, wide, curl, ride, r):
        """A length of it that's come away: fixed at `at`, standing off the way n points, hanging the way `along` does"""
        side = unit(np.cross(n, along))
        steps = 5
        rows = []
        u0, v0 = r.uniform(0, 1, 2)
        p, way, gone = at - n * 0.012, unit(along + n * 0.35), 0.0
        twist = r.uniform(-0.5, 0.5)
        # it tore off slantwise, and it's never the same width twice
        l, m, slant = wide / 2, wide / 2, r.uniform(-0.7, 0.7) * wide
        for k in range(steps + 1):
            t = k / steps
            if k:
                l, m = (np.clip(x * r.uniform(0.62, 1.12), wide * 0.10, wide * 0.62) for x in (l, m))
            s = unit(side * math.cos(twist * t) + np.cross(way, side) * math.sin(twist * t))
            tip = way * slant * (1 if k == steps else 0)
            rows.append((p - s * l - tip * 0.5, p + s * m + tip * 0.5, gone, l, m, np.cross(s, way)))
            p = p + way * long / steps
            gone += long / steps
            # it curls the way it was rolled
            out = unit(np.cross(side, way))
            way = unit(way * math.cos(curl / steps * (0.4 + 1.2 * t)) + out * math.sin(curl / steps * (0.4 + 1.2 * t)))
        for flip in (False, True):
            ids = []
            for a, b, g, l, m, up in rows:
                n2 = up * (0.007 if flip else -0.007)
                ids.append((len(self.v), len(self.v) + 1))
                self.v += [a + n2, b + n2]
                self.w += [ride, ride]
                self.uv += [(u0 - l, v0 - g), (u0 + m, v0 - g)]
            for (a, b), (c, d) in zip(ids, ids[1:]):
                q = [(a, a), (b, b), (d, d), (c, c)]
                self.f.append(q[::-1] if flip else q)

    def lath(self, a, b, wide, thick, ride, r):
        t = unit(b - a)
        x = unit(np.cross(t, UP + 0.1 * r.normal(size=3)))
        y = np.cross(t, x)
        base = len(self.v)
        for p, k in ((a, 1.0), (b, 0.55)):
            for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                self.v.append(p + x * sx * wide / 2 * k + y * sy * thick / 2 + t * (0.05 * sx if k < 1 else 0))
                self.w.append(ride)
                self.uv.append((0, 0))
        i = lambda k: (base + k, base + k)
        self.f += [[i(k), i((k + 1) % 4), i(4 + (k + 1) % 4), i(4 + k)] for k in range(4)] + [[i(7), i(6), i(5), i(4)][::-1]]

    def piece(self, name, tris, kind, tint):
        from build import Piece
        w = {b: np.zeros(len(self.v)) for b in self.names}
        for i, d in enumerate(self.w):
            for b, k in d.items():
                w[b][i] = k
        p = Piece(name, np.array(self.v), self.f, np.array(self.uv, float), w, tris, kind, None, tint)
        p.paste = [[self.uv[t] for _, t in f] for f in self.f]
        return p


def wither(piece, joints, how):
    """Draws a body in toward its own bones: nobody this thin has a shape in the library"""
    V, moved, total = piece.v, np.zeros_like(piece.v), np.zeros(len(piece.v))
    for bones, a, b, wide, deep in how:
        a, b = (np.asarray(joints[j][0], float) for j in (a, b))
        t = unit(b - a)
        w = sum((piece.w[x] for x in bones if x in piece.w), np.zeros(len(V)))
        q = V - a
        out = q - np.outer(q @ t, t)
        # across it and through it by different amounts: flat is as good as thin
        y = unit(FRONT - t * (FRONT @ t))
        d = np.outer(out @ y, y)
        moved += w[:, None] * ((out - d) * (wide - 1) + d * (deep - 1))
        total += w
    piece.v = V + moved


THINNER = [(("pelvis", "Root"), "pelvis", "spine_01", 0.80, 0.80), (("spine_01", "spine_02"), "spine_01", "spine_03", 0.70, 0.78), (("spine_03",), "spine_03", "neck_01", 0.86, 0.86)]
for _l in "lr":
    THINNER += [((f"thigh_{_l}",), f"thigh_{_l}", f"calf_{_l}", 0.66, 0.66), ((f"calf_{_l}",), f"calf_{_l}", f"foot_{_l}", 0.70, 0.70),
                ((f"upperarm_{_l}",), f"upperarm_{_l}", f"lowerarm_{_l}", 0.72, 0.72), ((f"lowerarm_{_l}",), f"lowerarm_{_l}", f"hand_{_l}", 0.76, 0.76)]


def papered(pieces, joints, look, laths=True):
    from build import tri_normals
    r = np.random.default_rng(77)
    skin = pieces[0]
    wither(skin, joints, THINNER)
    names = list(skin.w)
    eyes = [np.asarray(joints["eye_" + s][0], float) for s in "lr"]
    look["_whole"] = [(tuple(np.mean(eyes, 0) + np.array([0, -0.12, -0.02])), 0.52)]
    look["_worn"] = [(tuple(eyes[0] + np.array([0.01, 0.05, 0.0])), 0.125), (tuple(np.asarray(look["_mouth"]) + np.array([0.01, 0.0, -0.05])), 0.14)]
    N = tri_normals(skin.v, skin.faces)
    paste(skin, joints)
    J = lambda n: np.asarray(joints[n][0], float)
    share = lambda *bones: sum(skin.w[b] for b in names if any(b.startswith(x) for x in bones))
    sheets, wood = Sheets(names), Sheets(names)

    def spots(own, n, test=lambda v, m: True):
        ids = np.nonzero(share(*own) > 0.8)[0]
        r.shuffle(ids)
        out = []
        for i in ids:
            if test(skin.v[i], N[i]) and all(np.linalg.norm(skin.v[i] - skin.v[j]) > 0.28 for j in out):
                out.append(i)
                if len(out) == n:
                    break
        return out

    ride = lambda i: {b: float(skin.w[b][i]) for b in names if skin.w[b][i] > 0.05}
    down = -UP
    for own, n, long, wide in ((("spine", "pelvis"), 9, (0.35, 0.95), (0.14, 0.34)), (("upperarm",), 5, (0.25, 0.7), (0.09, 0.2)), (("lowerarm",), 6, (0.2, 0.6), (0.07, 0.15)), (("thigh",), 6, (0.3, 0.8), (0.12, 0.26)),
                               (("calf",), 6, (0.25, 0.6), (0.09, 0.2)), (("head",), 3, (0.18, 0.36), (0.08, 0.15))):
        head = own == ("head",)
        for i in spots(own, n, lambda v, m: (m[1] < 0.35 or not head) and abs(m[2]) < 0.75):
            ribs = down + r.normal(0, 0.22, 3)
            sheets.ribbon(skin.v[i], N[i], unit(ribs - N[i] * (ribs @ N[i]) * 0.8), r.uniform(*long), r.uniform(*wide), r.uniform(0.6, 2.6), ride(i), r)

    # one eye's still papered over, and it's been sucked in by breathing
    for s, sign in (("r", 1),):
        e = np.asarray(joints["eye_" + s][0], float)
        c = e + FRONT * 0.055
        base, n = len(sheets.v), 9
        ring = [(0.0, 0.0, -0.055)] + [(math.cos(2 * math.pi * k / n) * 0.115, math.sin(2 * math.pi * k / n) * 0.085, -0.035 * abs(math.cos(2 * math.pi * k / n)) + 0.02) for k in range(n)]
        for x, z, y in ring:
            sheets.v.append(c + np.array([x, y, z]))
            sheets.w.append({"head": 1.0})
            sheets.uv.append((x + 0.6, z + 0.2))
        for k in range(n):
            sheets.f.append([(base, base), (base + 1 + (k + 1) % n, base + 1 + (k + 1) % n), (base + 1 + k, base + 1 + k)])
    pieces[:] = [p for p in pieces if not (p.kind == "eye" and p.v[:, 0].mean() > 0)]
    pieces.append(sheets.piece("sheets", 520, "paper", (1, 1, 1)))
    if laths:
        chest = J("spine_03")
        for x, z, a, long, lean in ((-0.22, 0.35, 0.5, 0.9, 0.55), (0.10, 0.62, -0.3, 1.15, 0.8), (0.30, 0.10, -0.8, 0.7, 0.25), (-0.36, -0.05, 0.9, 0.55, 0.1), (0.02, -0.25, 0.2, 0.8, -0.2), (-0.08, 0.85, 0.1, 0.6, 1.3), (0.44, 0.60, -1.1, 0.5, 0.6)):
            at = chest + np.array([x, 0, z])
            back = skin.v[(np.abs(skin.v[:, 0] - x) < 0.12) & (np.abs(skin.v[:, 2] - at[2]) < 0.12)]
            at[1] = (back[:, 1].min() if len(back) else -0.3) + 0.1
            way = unit(np.array([math.sin(a) * 0.5, -1.0, lean]))
            wood.lath(at, at + way * long, r.uniform(0.10, 0.15), 0.035, {"spine_03": 1.0}, r)
        for l, s in (("l", -1), ("r", 1)):
            sh = J("upperarm_" + l)
            wood.lath(sh + np.array([0, -0.08, 0.02]), sh + np.array([s * 0.12, -0.55, 0.32 + 0.1 * s]), 0.09, 0.03, {"upperarm_" + l: 1.0}, r)
        pieces.append(wood.piece("laths", 120, "lath", (0.20, 0.145, 0.09)))
