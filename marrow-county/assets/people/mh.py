"""Reads MakeHuman's public-domain (CC0) data files: the base body, its shape targets, skeleton weights and clothes.

Only the data is used; none of MakeHuman's own code is run. Everything comes back as numpy arrays in STUDS,
z up, facing +y (which is Roblox's "forward" once exported), with the feet on z = 0.
"""
import glob, gzip, json, os
import numpy as np

SRC = os.environ.get("MARROW_SRC", os.path.join(os.path.dirname(__file__), "..", "..", ".cache", "dl"))
DATA = os.path.join(SRC, "mpfb", "x", "data")
DM = 1 / 3.0  # a MakeHuman unit is 10 cm; a stud is 30 cm


def read_obj(path):
    """verts, uvs, and per group a list of faces ((vert, uv), ...)"""
    v, vt, groups, cur = [], [], {}, None
    with open(path, encoding="utf8", errors="replace") as f:
        for line in f:
            p = line.split()
            if not p:
                continue
            if p[0] == "v":
                v.append([float(x) for x in p[1:4]])
            elif p[0] == "vt":
                vt.append([float(x) for x in p[1:3]])
            elif p[0] == "g":
                cur = groups.setdefault(p[1] if len(p) > 1 else "all", [])
            elif p[0] == "f":
                if cur is None:
                    cur = groups.setdefault("all", [])
                f_ = []
                for c in p[1:]:
                    q = c.split("/")
                    f_.append((int(q[0]) - 1, int(q[1]) - 1 if len(q) > 1 and q[1] else -1))
                cur.append(f_)
    return np.array(v), np.array(vt) if vt else np.zeros((0, 2)), groups


_base = None


def base():
    global _base
    if _base is None:
        _base = read_obj(os.path.join(DATA, "3dobjs", "base.obj"))
    return _base


def target(rel):
    path = os.path.join(DATA, "targets", rel + ".target.gz")
    idx, d = [], []
    with gzip.open(path, "rt") as f:
        for line in f:
            p = line.split()
            if len(p) == 4 and p[0][0] != "#":
                idx.append(int(p[0]))
                d.append([float(x) for x in p[1:]])
    return np.array(idx, int), np.array(d).reshape(-1, 3)


def shape(male=1.0, age=0.5, muscle=0.6, weight=0.45, height=0.5, race=None, detail=None):
    """The body's vertices in MakeHuman space (y up). age: 0.5 = 25 years, 1 = 90. detail: {target path: amount}"""
    v = base()[0].copy()
    race = race or {"caucasian": 1.0}

    def add(rel, w):
        if abs(w) > 1e-4:
            i, d = target(rel)
            v[i] += d * w

    def split(x, lo, mid, hi):
        return {lo: max(0, 1 - 2 * x), mid: 1 - abs(2 * x - 1), hi: max(0, 2 * x - 1)}

    assert age >= 0.5, "adults only"
    ages = {"young": 1 - (age - 0.5) * 2, "old": (age - 0.5) * 2}
    gen = {"male": male, "female": 1 - male}
    mus = split(muscle, "minmuscle", "averagemuscle", "maxmuscle")
    wei = split(weight, "minweight", "averageweight", "maxweight")
    hei = {"minheight": max(0, 1 - 2 * height), "maxheight": max(0, 2 * height - 1)}
    for g, gw in gen.items():
        for a, aw in ages.items():
            for r, rw in race.items():
                add(f"macrodetails/{r}-{g}-{a}", gw * aw * rw)
            for m, mw in mus.items():
                for w_, ww in wei.items():
                    k = gw * aw * mw * ww
                    if k > 1e-4:
                        add(f"macrodetails/universal-{g}-{a}-{m}-{w_}", k)
                        for h, hw in hei.items():
                            add(f"macrodetails/height/{g}-{a}-{m}-{w_}-{h}", k * hw)
    for rel, w in (detail or {}).items():
        add(rel, w)
    return v


def to_studs(p, floor):
    """MakeHuman (x right-of-viewer, y up, z front) -> studs, z up, facing +y. floor: the body's lowest y"""
    p = np.asarray(p, float)
    q = np.empty_like(p)
    q[..., 0] = -p[..., 0]
    q[..., 1] = p[..., 2]
    q[..., 2] = p[..., 1] - floor
    return q * DM


def joints(v):
    """Where every skeleton joint is: {bone: (head, tail)}, in MakeHuman space, plus each bone's parent"""
    _, _, g = base()
    cube = {k: v[sorted({i for f in fs for i, _ in f})].mean(0) for k, fs in g.items() if k.startswith("joint-")}
    rig = json.load(open(os.path.join(DATA, "rigs", "standard", "rig.game_engine.json")))
    out, parent = {}, {}
    for n, b in rig.items():
        if n == "Root":
            continue
        ends = []
        for e in ("head", "tail"):
            s = b[e]
            ends.append(cube[s["cube_name"]] if s["strategy"] == "CUBE" else v[s["vertex_index"]])
        out[n], parent[n] = tuple(ends), (b["parent"] or None)
    return out, parent


def weights(n_verts):
    """{bone: per-vertex weights} for the body, with the jaw borrowed from the detailed rig"""
    out = {}
    w = json.load(open(os.path.join(DATA, "rigs", "standard", "weights.game_engine.json")))["weights"]
    for b, lst in w.items():
        a = np.zeros(n_verts)
        for i, x in lst:
            a[int(i)] = x
        out[b] = a
    d = json.load(open(os.path.join(DATA, "rigs", "standard", "weights.default.json")))["weights"]
    if "jaw" in d:
        a = np.zeros(n_verts)
        for i, x in d["jaw"]:
            a[int(i)] = x
        out["jaw"] = a
        out["head"] = np.clip(out["head"] - a, 0, 1)
    return out


class Cloth:
    """A garment fitted to a body shape. .v fitted verts (MakeHuman space), .uv, .faces, .bind (three body verts + weights each)"""

    def __init__(self, folder, body):
        clo = glob.glob(os.path.join(folder, "*.mhclo"))[0]
        obj, scale, rows, deleted, mode, self.material = None, {}, [], [], None, None
        for line in open(clo, encoding="utf8", errors="replace"):
            p = line.split()
            if not p or p[0].startswith("#"):
                continue
            if p[0] == "obj_file":
                obj = p[1]
            elif p[0] == "material":
                self.material = os.path.join(folder, p[1])
            elif p[0] in ("x_scale", "y_scale", "z_scale"):
                scale[p[0][0]] = (int(p[1]), int(p[2]), float(p[3]))
            elif p[0] == "verts":
                mode = "v"
            elif p[0] == "delete_verts":
                mode = "d"
                p = p[1:]
            elif p[0] in ("weights", "vertexboneweights_file", "z_depth", "max_pole", "uuid", "name", "tag", "basemesh"):
                if mode and p[0] == "weights":
                    mode = None
            if mode == "v" and (p[0].lstrip("-").isdigit()):
                if len(p) == 1:
                    rows.append((int(p[0]),) * 3 + (1.0, 0.0, 0.0, 0.0, 0.0, 0.0))
                elif len(p) >= 9:
                    rows.append(tuple(int(x) for x in p[:3]) + tuple(float(x) for x in p[3:9]))
                elif len(p) >= 6:
                    rows.append(tuple(int(x) for x in p[:3]) + tuple(float(x) for x in p[3:6]) + (0.0, 0.0, 0.0))
            elif mode == "d":
                k = 0
                while k < len(p):
                    if p[k].isdigit():
                        a = int(p[k])
                        if k + 2 < len(p) and p[k + 1] == "-":
                            deleted += range(a, int(p[k + 2]) + 1)
                            k += 3
                            continue
                        deleted.append(a)
                    k += 1
        r = np.array(rows, float)
        self.bind = (r[:, :3].astype(int), r[:, 3:6])
        s = np.ones(3)
        for ax, c in enumerate("xyz"):
            if c in scale:
                a, b, den = scale[c]
                s[ax] = abs(body[a][ax] - body[b][ax]) / den
        self.v = (body[self.bind[0]] * self.bind[1][:, :, None]).sum(1) + r[:, 6:9] * s
        _, self.uv, g = read_obj(os.path.join(folder, obj))
        self.faces = [f for fs in g.values() for f in fs]
        self.deleted = np.array(sorted(set(deleted)), int)
        self.folder = folder
        if not getattr(self, "material", None):  # some packs leave the line out and put the file beside it
            near = glob.glob(os.path.join(glob.escape(folder), "*.mhmat"))
            self.material = near[0] if near else None

    def weights(self, body_w):
        return {b: np.clip((w[self.bind[0]] * self.bind[1]).sum(1), 0, 1) for b, w in body_w.items()}

    def texture(self, kind="diffuse"):
        key = {"diffuse": "diffuseTexture", "normal": "normalmapTexture"}[kind]
        if not self.material:
            return None
        for line in open(self.material, encoding="utf8", errors="replace"):
            p = line.split(None, 1)
            if len(p) == 2 and p[0].lower() == key.lower():
                t = os.path.join(os.path.dirname(self.material), p[1].strip())
                return t if os.path.exists(t) else None
        return None


def find(kind, name):
    hits = glob.glob(os.path.join(SRC, "*", "x", kind, name))
    if not hits:
        raise FileNotFoundError(f"{kind}/{name}")
    return hits[0]
