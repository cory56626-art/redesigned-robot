"""Builds one jointed, textured person (or a pair of first-person arms) and exports it as a GLB.

  build.py LOOK [LOOK ...]     names from looks.py; writes build/people/LOOK.glb, LOOK.png (preview), LOOK.json (skeleton)
  build.py --all

The stages: shape a body, dress it, grow the Set's plates over it, thin it down to game detail, bake one texture
(cloth, skin, dirt, blood, chalk, soft shadow), give it bones, export.
"""
import json, math, os, sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mh
from looks import LOOKS

OUT = os.environ.get("MARROW_BUILD", os.path.join(HERE, "..", "..", "build")) + "/people"

# our skeleton: bone -> (parent, MakeHuman bones whose weights it takes, where its head is, where its tail is)
def skeleton(fingers):
    b = {
        "Pelvis": (None, ["Root", "pelvis"], "pelvis", None),
        "Spine": ("Pelvis", ["spine_01", "spine_02"], "spine_01", None),
        "Chest": ("Spine", ["spine_03"], "spine_03", None),
        "Neck": ("Chest", ["neck_01"], "neck_01", None),
        "Head": ("Neck", ["head"], "head", None),
        "Jaw": ("Head", ["jaw"], None, None),
    }
    for s, l in (("L", "l"), ("R", "r")):
        b["Clav" + s] = ("Chest", ["clavicle_" + l], "clavicle_" + l, None)
        b["UpArm" + s] = ("Clav" + s, ["upperarm_" + l], "upperarm_" + l, None)
        b["LoArm" + s] = ("UpArm" + s, ["lowerarm_" + l], "lowerarm_" + l, None)
        b["Hand" + s] = ("LoArm" + s, ["hand_" + l], "hand_" + l, None)
        if fingers:
            for f in ("index", "middle", "ring", "pinky", "thumb"):
                p = "Hand" + s
                for k in "123":
                    n = f.capitalize() + s + k
                    b[n] = (p, [f"{f}_0{k}_{l}"], f"{f}_0{k}_{l}", None)
                    p = n
        else:
            four = ("index", "middle", "ring", "pinky")
            b["Fing" + s + "1"] = ("Hand" + s, [f"{f}_01_{l}" for f in four], [f"{f}_01_{l}" for f in four], None)
            b["Fing" + s + "2"] = ("Fing" + s + "1", [f"{f}_0{k}_{l}" for f in four for k in "23"], [f"{f}_02_{l}" for f in four], None)
            b["Thumb" + s + "1"] = ("Hand" + s, [f"thumb_01_{l}"], f"thumb_01_{l}", None)
            b["Thumb" + s + "2"] = ("Thumb" + s + "1", [f"thumb_0{k}_{l}" for k in "23"], f"thumb_02_{l}", None)
        b["Thigh" + s] = ("Pelvis", ["thigh_" + l], "thigh_" + l, None)
        b["Calf" + s] = ("Thigh" + s, ["calf_" + l], "calf_" + l, None)
        b["Foot" + s] = ("Calf" + s, ["foot_" + l, "ball_" + l], "foot_" + l, None)
    return b


def rnd(seed):
    return np.random.default_rng(seed)


def value_noise(p, freq, seed):
    """smooth 3d noise in -1..1"""
    q = p * freq + 100.0
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    def h(a):
        n = (a[:, 0] * 374761393 + a[:, 1] * 668265263 + a[:, 2] * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 32767.5 - 1
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * h(i + np.array([dx, dy, dz]))
    return out


class Piece:
    def __init__(self, name, v, faces, uv, w, tris, kind, tex=None, tint=(1, 1, 1), opts=None):
        self.name, self.v, self.faces, self.uv, self.w = name, v, faces, uv, w
        self.tris, self.kind, self.tex, self.tint, self.opts = tris, kind, tex, tint, opts or {}


def compact(v, faces, w):
    used = sorted({i for f in faces for i, _ in f})
    m = {a: k for k, a in enumerate(used)}
    return v[used], [[(m[i], t) for i, t in f] for f in faces], {b: a[used] for b, a in w.items()}


def tri_normals(v, faces):
    n = np.zeros_like(v)
    for f in faces:
        ix = [i for i, _ in f]
        for k in range(1, len(ix) - 1):
            c = np.cross(v[ix[k]] - v[ix[0]], v[ix[k + 1]] - v[ix[0]])
            for i in (ix[0], ix[k], ix[k + 1]):
                n[i] += c
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def person(look):
    """The pieces of a dressed body (in studs) and its joints"""
    raw = mh.shape(**look.get("shape", {}))
    _, uv, g = mh.base()
    body_ids = sorted({i for f in g["body"] for i, _ in f})
    floor = raw[body_ids][:, 1].min()
    bw = mh.weights(len(raw))
    clothes = [mh.Cloth(mh.find("clothes", c["name"]), raw) for c in look.get("clothes", [])]
    gone = set()
    for c in clothes:
        gone |= set(c.deleted.tolist())
    J, _ = mh.joints(raw)
    pieces = []
    V = mh.to_studs(raw, floor)
    keep = look.get("keep")  # which part of the body to export: a test on (verts in studs, weights)
    skin_faces = [f for f in g["body"] if not any(i in gone for i, _ in f)]
    v, fs, w = compact(V, skin_faces, bw)
    if not look.get("no_skin"):
        pieces.append(Piece("skin", v, fs, uv, w, look.get("skin_tris", 2400), "skin", mh.find("skins", look["skin"]) if look.get("skin") else None, look.get("skin_tint", (1, 1, 1))))
    if look.get("lining"):
        # the dark inside a jumper with nobody's neck in it: an egg that stops short of the wool
        nz = float(mh.to_studs(J["neck_01"][0], floor)[2])
        wide = abs(float(mh.to_studs(J["upperarm_r"][0], floor)[0])) / 0.63
        mid = float(mh.to_studs(J["neck_01"][0], floor)[1])
        rings = [(nz - 0.20, 0.19 * wide, 0.16, 0), (nz - 0.28, 0.27 * wide, 0.20, 0), (nz - 0.48, 0.46 * wide, 0.24, 0), (nz - 0.85, 0.50 * wide, 0.29, 0), (nz - 1.3, 0.42 * wide, 0.29, 0)]
        lv, n_ = [], 12
        for z_, rx, ry, oy in rings:
            lv += [(rx * math.cos(2 * math.pi * k_ / n_), mid - oy + ry * math.sin(2 * math.pi * k_ / n_), z_) for k_ in range(n_)]
        lf = [[(r_ * n_ + k_, 0), (r_ * n_ + (k_ + 1) % n_, 0), ((r_ + 1) * n_ + (k_ + 1) % n_, 0), ((r_ + 1) * n_ + k_, 0)][::-1] for r_ in range(len(rings) - 1) for k_ in range(n_)]
        lf.append([(k_, 0) for k_ in range(n_)])
        lw = {b_: np.zeros(len(lv)) for b_ in bw}
        next(v_ for k_, v_ in lw.items() if k_ == look.get("lining_bone", "spine_03") or k_ == "Chest")[:] = 1
        pieces.append(Piece("lining", np.array(lv, float), lf, np.zeros((0, 2)), lw, 300, "cloth", None, (0.007, 0.007, 0.008)))
    for side in ("l", "r"):
        fs_ = g.get(f"helper-{side}-eye", [])
        if fs_ and not look.get("no_eyes"):
            ew = {b: np.zeros(len(raw)) for b in bw}
            ew["head"][:] = 1
            v, f2, w = compact(V, fs_, ew)
            pieces.append(Piece("eye", v, f2, uv, w, 60, "eye", None, look.get("eyes", (0.75, 0.74, 0.68))))
    for spec, c in zip(look.get("clothes", []), clothes):
        cv = mh.to_studs(c.v, floor)
        n = tri_normals(cv, c.faces)
        cv = cv + n * spec.get("loose", 0.0)
        pieces.append(Piece(spec["name"], cv, c.faces, c.uv, c.weights(bw), spec.get("tris", 1200), spec.get("kind", "cloth"), c.texture(), spec.get("tint", (1, 1, 1)), spec))
    if "hair" in look:
        c = mh.Cloth(mh.find("hair", look["hair"]["name"]), raw)
        hw = {b: np.zeros(len(c.v)) for b in bw}
        hw["head"][:] = 1
        hv = mh.to_studs(c.v, floor)
        hv = hv + tri_normals(hv, c.faces) * look["hair"].get("loose", 0.0)
        pieces.append(Piece("hair", hv, c.faces, c.uv, hw, look["hair"].get("tris", 350), "hair", c.texture(), look["hair"].get("tint", (1, 1, 1)), look["hair"]))
    joints = {k: (mh.to_studs(a, floor), mh.to_studs(b, floor)) for k, (a, b) in J.items()}
    marks = []
    eyes = [mh.to_studs(raw[sorted({i for f in g[f"helper-{s}-eye"] for i, _ in f})], floor) for s in "lr"]
    for e in eyes:
        c = e.mean(0)
        marks.append((tuple(c + np.array([0, 0.06, -0.01])), 0.17, look.get("sunken", 0.0), (0.055, 0.032, 0.034)))
    mouth = np.mean([e.mean(0) for e in eyes], 0) + np.array([0, 0.10, -0.235])
    marks.append((tuple(mouth), 0.15, look.get("maw", 0.0), look.get("maw_colour", (0.035, 0.008, 0.008))))
    look["_marks"] = [m for m in marks if m[2] > 0]
    look["_eyes"], look["_mouth"] = [tuple(e.mean(0)) for e in eyes], tuple(mouth)
    for s, e in zip("lr", eyes):
        joints["eye_" + s] = (e.mean(0), e.mean(0))
    return pieces, joints


def region_mask(p, joints, regions):
    """0..1 over points: how thick the growth is. regions: list of (joint or (joint, joint), radius, strength)"""
    m = np.zeros(len(p))
    for r in regions:
        at, rad, k = r[0], r[1], r[2]
        if isinstance(at, str):
            d = np.linalg.norm(p - joints[at][0], axis=1)
        else:
            a, b = joints[at[0]][0], joints[at[1]][0]
            if len(at) > 2:
                b = joints[at[1]][1]
            t = np.clip(((p - a) @ (b - a)) / max((b - a) @ (b - a), 1e-9), 0, 1)[:, None]
            d = np.linalg.norm(p - (a + t * (b - a)), axis=1)
        if len(r) > 3:
            d = np.where(((p - (joints[at][0] if isinstance(at, str) else joints[at[0]][0])) @ np.array(r[3])) < r[4], 9, d)
        m = np.maximum(m, k * np.clip(1.6 * (1 - d / rad), 0, 1))
    return m


def growth(pieces, joints, spec, seed):
    """The Set: plates of hardened mineral over part of a body, each plate stiff and riding on one bone"""
    import trimesh
    V, F, N, W, off = [], [], [], {}, 0
    names = list(pieces[0].w)
    for p in pieces:
        if p.kind in ("eye", "hair"):
            continue
        for f in p.faces:
            ix = [i + off for i, _ in f]
            for k in range(1, len(ix) - 1):
                F.append((ix[0], ix[k], ix[k + 1]))
        V.append(p.v)
        N.append(tri_normals(p.v, p.faces))
        off += len(p.v)
    V, N, F = np.concatenate(V), np.concatenate(N), np.array(F)
    W = np.stack([np.concatenate([p.w[b] for p in pieces if p.kind not in ("eye", "hair")]) for b in names], 1)
    m = region_mask(V, joints, spec["regions"])
    m = m * np.clip(0.75 + 0.6 * value_noise(V, 2.2, seed), 0, 1.2)
    F = F[(m[F] > 0.22).all(1)]
    if len(F) == 0:
        return None
    sv, sf = trimesh.remesh.subdivide_to_size(V, F, max_edge=spec.get("detail", 0.075))
    sv, inv = np.unique(np.round(sv, 5), axis=0, return_inverse=True)
    sf = inv.reshape(-1)[sf]
    sf = sf[(sf[:, 0] != sf[:, 1]) & (sf[:, 1] != sf[:, 2]) & (sf[:, 0] != sf[:, 2])]
    tree = cKDTree(V)
    d, ix = tree.query(sv, k=4)
    k = 1 / np.maximum(d, 1e-4)
    k /= k.sum(1, keepdims=True)
    n = (N[ix] * k[:, :, None]).sum(1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    mask = (m[ix] * k).sum(1)
    w = (W[ix] * k[:, :, None]).sum(1)
    r = rnd(seed)
    # plates: scatter centres over the surface, spaced out
    size = spec.get("plate", 0.3)
    order = r.permutation(len(sv))
    centres = []
    for i in order:
        if all(np.linalg.norm(sv[i] - sv[c]) > size * (0.6 + 0.8 * r.random()) for c in centres[-400:]):
            centres.append(i)
        if len(centres) > 900:
            break
    C = sv[centres]
    warp = np.stack([value_noise(sv, 5.0, seed + s) for s in (1, 2, 3)], 1) * size * 0.16
    dd, ci = cKDTree(C).query(sv + warp, k=2)
    edge = np.clip((dd[:, 1] - dd[:, 0]) / (size * 0.32), 0, 1)
    edge = edge * edge * (3 - 2 * edge)
    height = (0.45 + 0.9 * r.random(len(C)))[ci[:, 0]]
    lump = 0.75 + 0.25 * value_noise(sv, 7.0, seed + 9)
    t = spec.get("thick", 0.16)
    out = t * np.clip(mask, 0, 1.1) * height * lump * edge - 0.012 * (1 - edge)
    pos = sv + n * out[:, None]
    # some plates grow into spurs
    spur = (r.random(len(C)) < spec.get("spurs", 0.12))[ci[:, 0]]
    cd = np.linalg.norm(sv - C[ci[:, 0]], axis=1) / (size * 0.45)
    lean = r.normal(0, 0.35, (len(C), 3))[ci[:, 0]]
    s = np.where(spur, np.clip(1 - cd, 0, 1) ** 1.3 * np.clip(mask, 0, 1) * spec.get("spur", 0.35), 0)
    pos = pos + (n + lean) * s[:, None]
    # each plate rides on the bone most of it belongs to
    rigid = np.zeros_like(w)
    for c in range(len(C)):
        q = ci[:, 0] == c
        if q.any():
            rigid[q, np.argmax(w[q].sum(0))] = 1
    faces = [[(int(a), -1) for a in f] for f in sf]
    return Piece("growth", pos, faces, np.zeros((0, 2)), {b: rigid[:, i] for i, b in enumerate(names)}, spec.get("tris", 1100), "growth", None, spec.get("tint", (0.44, 0.40, 0.33)))


# ------------------------------------------------------------------------------------------------ Blender

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 24
    s.view_settings.view_transform = "Standard"


def to_object(p, bones):
    me = bpy.data.meshes.new(p.name)
    me.from_pydata([tuple(x) for x in p.v], [], [[i for i, _ in f] for f in p.faces])
    uvl = me.uv_layers.new(name="old")
    if len(p.uv):
        k = 0
        for f in p.faces:
            for _, t in f:
                uvl.data[k].uv = p.uv[t] if t >= 0 else (0, 0)
                k += 1
    if getattr(p, "paste", None):  # where on a second pattern each corner is, whatever the first one says
        two = me.uv_layers.new(name="paste")
        k = 0
        for f in p.paste:
            for c in f:
                two.data[k].uv = c
                k += 1
    me.validate()
    o = bpy.data.objects.new(p.name, me)
    bpy.context.collection.objects.link(o)
    for b, (parent, src, *_r) in bones.items():
        w = sum((p.w[s] for s in src if s in p.w), np.zeros(len(p.v)))
        ix = np.nonzero(w > 0.004)[0]
        g = o.vertex_groups.new(name=b)
        for i in ix:
            g.add([int(i)], float(min(1, w[i])), "REPLACE")
    if "Pelvis" in o.vertex_groups:
        g = o.vertex_groups["Pelvis"]
        for v in me.vertices:
            if not v.groups:
                g.add([v.index], 1.0, "REPLACE")
    return o


def select(*objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def thin(o, tris):
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > tris:
        select(o)
        m = o.modifiers.new("thin", "DECIMATE")
        m.ratio = tris / n
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="thin")


def node(nt, kind, loc=(0, 0), **inputs):
    n = nt.nodes.new(kind)
    n.location = loc
    for k, v in inputs.items():
        n.inputs[k.replace("_", " ")].default_value = v
    return n


def plain(path):
    """A copy of a shirt's picture with the printed logo painted out"""
    from PIL import Image
    from scipy import ndimage
    out = os.path.join(OUT, "plain_" + os.path.basename(path))
    if not os.path.exists(out):
        im = Image.open(path).convert("RGB")
        a = np.asarray(im).astype(float)
        warm = (a[..., 0] > a[..., 2] * 0.95) & (a.sum(2) > 200)
        lab, n = ndimage.label(ndimage.binary_dilation(warm, iterations=6))
        sizes = ndimage.sum(warm, lab, range(1, n + 1))
        mask = np.isin(lab, [i + 1 for i, k in enumerate(sizes) if k > 0.0006 * warm.size])
        mask = ndimage.binary_fill_holes(ndimage.binary_dilation(mask, iterations=5))
        ix = ndimage.distance_transform_edt(mask, return_distances=False, return_indices=True)
        fill = a[tuple(ix)]
        fill = np.stack([ndimage.gaussian_filter(fill[..., c], 9) for c in range(3)], 2)
        a[mask] = fill[mask] + np.random.default_rng(1).normal(0, 2.5, a.shape)[mask]
        Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(out)
    return out


def shade(p, look, image):
    """A material that outputs the finished colour, for baking: texture x tint, dirt, chalk, blood, soft shadow"""
    m = bpy.data.materials.new(p.name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = node(nt, "ShaderNodeOutputMaterial")
    em = node(nt, "ShaderNodeEmission")
    L(em.outputs[0], out.inputs[0])
    geo = node(nt, "ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]

    def mix(a, b, fac, mode="MIX"):
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = mode
        n.clamp_factor = True
        for s, v in ((n.inputs[0], fac), (n.inputs[6], a), (n.inputs[7], b)):
            if hasattr(v, "links") or hasattr(v, "is_output"):
                L(v, s)
            else:
                s.default_value = v if not isinstance(v, tuple) or len(v) == 4 else (*v, 1)
        return n.outputs[2]

    def noise(scale, detail=6, lo=0.4, hi=0.65, seed=0.0, rough=0.6):
        mp = node(nt, "ShaderNodeMapping")
        mp.inputs["Location"].default_value = (seed, seed * 1.7, -seed)
        L(pos, mp.inputs[0])
        n = node(nt, "ShaderNodeTexNoise", Scale=scale, Detail=detail, Roughness=rough)
        L(mp.outputs[0], n.inputs["Vector"])
        r = node(nt, "ShaderNodeMapRange")
        L(n.outputs[0], r.inputs[0])
        r.inputs[1].default_value, r.inputs[2].default_value = lo, hi
        r.interpolation_type = "SMOOTHSTEP"
        return r.outputs[0]

    def crack(scale, width, seed=0.0):
        mp = node(nt, "ShaderNodeMapping")
        mp.inputs["Location"].default_value = (seed, -seed, seed * 0.3)
        L(pos, mp.inputs[0])
        wn = node(nt, "ShaderNodeTexNoise", Scale=scale * 1.6, Detail=3)
        L(mp.outputs[0], wn.inputs["Vector"])
        ad = nt.nodes.new("ShaderNodeVectorMath")
        ad.operation = "MULTIPLY_ADD"
        L(wn.outputs[1], ad.inputs[0])
        ad.inputs[1].default_value = (0.35 / scale * 2,) * 3
        L(mp.outputs[0], ad.inputs[2])
        v = node(nt, "ShaderNodeTexVoronoi", Scale=scale)
        v.feature = "DISTANCE_TO_EDGE"
        L(ad.outputs[0], v.inputs["Vector"])
        r = node(nt, "ShaderNodeMapRange")
        L(v.outputs[0], r.inputs[0])
        r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = 0, width, 1, 0
        return r.outputs[0]

    def math_(op, a, b):
        n = nt.nodes.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = True
        for s, v in zip(n.inputs, (a, b)):
            if hasattr(v, "is_output"):
                L(v, s)
            else:
                s.default_value = v
        return n.outputs[0]

    seed = look.get("seed", 1) * 3.7
    kept = 1 - p.opts.get("clean", 0)  # how much of the county's got onto this bit of it
    dirt = look.get("dirt", 0.5) * kept
    chalk = look.get("chalk", 0.0) * kept
    tint = (*p.tint, 1)
    if p.tex:
        uvn = node(nt, "ShaderNodeUVMap")
        uvn.uv_map = "old"
        t = node(nt, "ShaderNodeTexImage")
        t.image = bpy.data.images.load(plain(p.tex) if p.opts.get("plain") else p.tex)
        L(uvn.outputs[0], t.inputs[0])
        col = mix(t.outputs[0], tint, 1.0, "MULTIPLY")
        if p.kind == "hair":
            r = node(nt, "ShaderNodeMapRange")
            L(t.outputs[1], r.inputs[0])
            r.inputs[1].default_value, r.inputs[2].default_value = 0.15, 0.6
            col = mix(look.get("scalp", (0.30, 0.25, 0.21)), col, r.outputs[0])
        fade = p.opts.get("fade", 0)
        if fade:
            hs = node(nt, "ShaderNodeHueSaturation", Saturation=1 - fade)
            L(col, hs.inputs["Color"])
            col = hs.outputs[0]
        # one garment can be several: (lowest, highest, colour, half width across the front or None for all round)
        for lo, hi, colour, wide in p.opts.get("bands", []):
            sep = node(nt, "ShaderNodeSeparateXYZ")
            L(pos, sep.inputs[0])

            def above(v, edge, soft=0.02):
                r = node(nt, "ShaderNodeMapRange")
                L(v, r.inputs[0])
                r.inputs[1].default_value, r.inputs[2].default_value = edge - soft, edge + soft
                return r.outputs[0]

            def flip(v):
                return math_("SUBTRACT", 1.0, v)
            mask = math_("MULTIPLY", above(sep.outputs[2], lo), flip(above(sep.outputs[2], hi)))
            if wide:
                ab = nt.nodes.new("ShaderNodeMath")
                ab.operation = "ABSOLUTE"
                L(sep.outputs[0], ab.inputs[0])
                mask = math_("MULTIPLY", math_("MULTIPLY", mask, flip(above(ab.outputs[0], wide))), above(sep.outputs[1], 0.0))
            grey = node(nt, "ShaderNodeHueSaturation", Saturation=0.0)
            L(t.outputs[0], grey.inputs["Color"])
            col = mix(col, mix(grey.outputs[0], (*colour, 1), 1.0, "MULTIPLY"), mask)
    else:
        col = mix(tint, tint, 0.0)
    if look.get("paper") and p.kind in ("skin", "paper"):
        # the paper, where it's held; plaster and what's left of somebody, where it hasn't; and the white of a tear between
        uvn = node(nt, "ShaderNodeUVMap")
        uvn.uv_map = "paste"
        t = node(nt, "ShaderNodeTexImage")
        t.image = bpy.data.images.load(look["paper"])
        L(uvn.outputs[0], t.inputs[0])
        old = node(nt, "ShaderNodeHueSaturation", Saturation=0.86, Value=0.86)
        L(t.outputs[0], old.inputs["Color"])
        sheet = mix(old.outputs[0], (0.40, 0.29, 0.13), math_("MULTIPLY", noise(1.5, 9, 0.46, 0.66, seed + 21), 0.55), "MULTIPLY")
        rim = math_("MULTIPLY", noise(1.5, 9, 0.455, 0.475, seed + 21), math_("SUBTRACT", 1.0, noise(1.5, 9, 0.475, 0.50, seed + 21)))
        sheet = mix(sheet, (0.13, 0.075, 0.03), math_("MULTIPLY", rim, 0.55))
        under = mix((0.255, 0.225, 0.18), (0.10, 0.08, 0.062), noise(3.5, 9, 0.40, 0.62, seed + 31))
        under = mix(under, (0.025, 0.018, 0.014), math_("MULTIPLY", crack(4.2, 0.05, seed + 5), 0.9))
        under = mix(under, (0.12, 0.022, 0.018), math_("MULTIPLY", noise(2.6, 9, 0.56, 0.66, seed + 41), 0.75))
        if p.kind == "skin":
            worn = noise(1.7, 6, 0.560, 0.568, seed + 51, 0.55)
            lip = math_("MULTIPLY", noise(1.7, 6, 0.545, 0.553, seed + 51, 0.55), math_("SUBTRACT", 1.0, worn))
            for c, rad in look.get("_whole", []):  # and here it's held
                vm = nt.nodes.new("ShaderNodeVectorMath")
                vm.operation = "DISTANCE"
                L(pos, vm.inputs[0])
                vm.inputs[1].default_value = c
                r = node(nt, "ShaderNodeMapRange")
                L(vm.outputs[1], r.inputs[0])
                r.inputs[1].default_value, r.inputs[2].default_value = rad, rad + 0.02
                worn, lip = math_("MULTIPLY", worn, r.outputs[0]), math_("MULTIPLY", lip, r.outputs[0])
            for c, rad in look.get("_worn", []):
                vm = nt.nodes.new("ShaderNodeVectorMath")
                vm.operation = "DISTANCE"
                L(pos, vm.inputs[0])
                vm.inputs[1].default_value = c
                wob = noise(9.0, 5, 0.2, 0.8, seed + 61)
                away = nt.nodes.new("ShaderNodeMath")
                away.operation = "MULTIPLY_ADD"
                L(wob, away.inputs[0])
                away.inputs[1].default_value = rad * 0.55
                L(vm.outputs[1], away.inputs[2])
                for lo, hi, what in ((rad * 1.02, rad * 0.98, "worn"), (rad * 1.18, rad * 1.12, "lip")):
                    r = node(nt, "ShaderNodeMapRange")
                    L(away.outputs[0], r.inputs[0])
                    r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = hi, lo, 1, 0
                    if what == "worn":
                        worn = math_("MAXIMUM", worn, r.outputs[0])
                    else:
                        lip = math_("MULTIPLY", math_("MAXIMUM", lip, r.outputs[0]), math_("SUBTRACT", 1.0, worn))
            col = mix(sheet, (0.50, 0.45, 0.35), math_("MULTIPLY", lip, 0.75))
            col = mix(col, under, worn)
        else:
            col = sheet
    if p.kind in ("canvas", "oil", "felt", "rubber", "hide", "metal"):
        # what somebody's put on over the top (wear.py): each of these has been out in all weathers
        lo_, hi_ = tuple(x * 0.62 for x in p.tint), tuple(min(1, x * 1.38) for x in p.tint)
        if p.kind == "canvas":
            col = mix(col, lo_, math_("MULTIPLY", noise(5.0, 9, 0.44, 0.64, seed + 3, 0.7), 0.7))
            col = mix(col, hi_, math_("MULTIPLY", noise(9.0, 9, 0.52, 0.72, seed + 13, 0.75), 0.75))
        elif p.kind == "felt":
            col = mix(col, lo_, math_("MULTIPLY", noise(14.0, 9, 0.42, 0.62, seed + 3, 0.8), 0.6))
            col = mix(col, hi_, math_("MULTIPLY", noise(4.0, 9, 0.50, 0.70, seed + 13, 0.75), 0.6))
        elif p.kind in ("oil", "rubber"):
            col = mix(col, lo_, math_("MULTIPLY", noise(1.7, 7, 0.46, 0.72, seed + 5, 0.6), 0.75))
            col = mix(col, hi_, math_("MULTIPLY", noise(3.2, 7, 0.56, 0.66, seed + 13, 0.6), 0.45))
        elif p.kind == "hide":
            # brown goat with some white goat in it, and the lie of the hair
            col = mix(col, (0.47, 0.41, 0.32), math_("MULTIPLY", noise(1.15, 5, 0.545, 0.60, seed + 3, 0.6), 0.85))
            col = mix(col, tuple(x * 0.40 for x in p.tint), math_("MULTIPLY", noise(1.5, 5, 0.56, 0.62, seed + 23, 0.6), 0.8))
            col = mix(col, tuple(x * 0.45 for x in p.tint), math_("MULTIPLY", noise(22.0, 8, 0.44, 0.64, seed + 13, 0.8), 0.55))
        else:
            col = mix(col, (0.155, 0.070, 0.032), math_("MULTIPLY", noise(2.6, 10, 0.50, 0.62, seed + 3, 0.72), 0.85))
            col = mix(col, hi_, math_("MULTIPLY", noise(11.0, 9, 0.56, 0.68, seed + 13, 0.75), 0.8))
            col = mix(col, tuple(x * 0.35 for x in p.tint), math_("MULTIPLY", crack(4.0, 0.03, seed + 5), 0.35))
    if p.kind == "bronze":
        # green where the rain's run down it and brown where it hasn't; and rubbed bright wherever anything's rubbed it
        sep = node(nt, "ShaderNodeSeparateXYZ")
        L(pos, sep.inputs[0])
        ang = nt.nodes.new("ShaderNodeMath")
        ang.operation = "ARCTAN2"
        L(sep.outputs[0], ang.inputs[0])
        L(sep.outputs[1], ang.inputs[1])

        def runs(across, down, lo, hi, at):
            cb = node(nt, "ShaderNodeCombineXYZ")
            for i, (src, k) in enumerate(((ang.outputs[0], across), (sep.outputs[2], down))):
                q = nt.nodes.new("ShaderNodeMath")
                q.operation = "MULTIPLY_ADD"
                L(src, q.inputs[0])
                q.inputs[1].default_value, q.inputs[2].default_value = k, at
                L(q.outputs[0], cb.inputs[i])
            n = node(nt, "ShaderNodeTexNoise", Scale=1.0, Detail=7, Roughness=0.62)
            L(cb.outputs[0], n.inputs["Vector"])
            r = node(nt, "ShaderNodeMapRange")
            L(n.outputs[0], r.inputs[0])
            r.inputs[1].default_value, r.inputs[2].default_value = lo, hi
            r.interpolation_type = "SMOOTHSTEP"
            return r.outputs[0]
        worn = p.opts.get("worn", 0)
        k = (1.0, 0.38, 0.25)[worn]
        col = mix(col, tuple(x * 0.45 for x in p.tint), noise(3.0, 8, 0.45, 0.65, seed + 3))
        col = mix(col, (0.105, 0.285, 0.225), math_("MULTIPLY", noise(1.3, 9, 0.40, 0.58, seed + 9, 0.7), 0.88 * k))
        col = mix(col, (0.22, 0.47, 0.375), math_("MULTIPLY", runs(7.0, 0.55, 0.50, 0.66, 3.0), 0.92 * k))
        col = mix(col, (0.42, 0.62, 0.50), math_("MULTIPLY", runs(15.0, 0.9, 0.58, 0.72, 11.0), 0.7 * k))
        if not worn:
            col = mix(col, (0.030, 0.026, 0.020), math_("MULTIPLY", runs(11.0, 0.35, 0.60, 0.70, 23.0), 0.75))
            col = mix(col, (0.48, 0.33, 0.14), math_("MULTIPLY", noise(5.0, 8, 0.62, 0.70, seed + 17, 0.75), 0.8))
    if p.kind == "boulder":
        # what's come up out of the ground to get at him: pale where it's new and dark where the wet stands, moss wherever it's
        # been let alone with the sky on it, and green down it from the bell
        col = mix(col, tuple(x * 0.42 for x in p.tint), noise(1.3, 9, 0.42, 0.66, seed + 3))
        col = mix(col, tuple(min(1, x * 1.75) for x in p.tint), math_("MULTIPLY", noise(6.5, 10, 0.50, 0.72, seed + 13, 0.8), 0.8))
        col = mix(col, tuple(x * 0.16 for x in p.tint), math_("MULTIPLY", crack(1.25, 0.022, seed + 5), 0.9))
        col = mix(col, tuple(x * 0.30 for x in p.tint), math_("MULTIPLY", crack(4.2, 0.030, seed + 9), 0.45))
        sep = node(nt, "ShaderNodeSeparateXYZ")
        L(pos, sep.inputs[0])

        def between(v, lo, hi):
            r = node(nt, "ShaderNodeMapRange")
            L(v, r.inputs[0])
            r.inputs[1].default_value, r.inputs[2].default_value = lo, hi
            r.interpolation_type = "SMOOTHSTEP"
            return r.outputs[0]
        run = node(nt, "ShaderNodeMapping")
        run.inputs["Scale"].default_value = (3.4, 3.4, 0.30)
        L(pos, run.inputs[0])
        n = node(nt, "ShaderNodeTexNoise", Scale=1.0, Detail=7, Roughness=0.65)
        L(run.outputs[0], n.inputs["Vector"])
        col = mix(col, (0.105, 0.215, 0.175), math_("MULTIPLY", math_("MULTIPLY", between(n.outputs[0], 0.50, 0.64), between(sep.outputs[2], 0.7, 3.2)), 0.80))
        nz = node(nt, "ShaderNodeSeparateXYZ")
        L(geo.outputs["Normal"], nz.inputs[0])
        moss = math_("MULTIPLY", between(nz.outputs[2], 0.15, 0.75), noise(2.3, 9, 0.44, 0.58, seed + 33, 0.75))
        col = mix(col, mix((0.050, 0.062, 0.022), (0.120, 0.135, 0.050), noise(16.0, 6, 0.4, 0.65, seed + 43)), math_("MULTIPLY", moss, 0.9))
    if p.kind == "beam":
        col = mix(col, tuple(x * 0.42 for x in p.tint), noise(5.5, 9, 0.42, 0.62, seed + 3, 0.7))
        col = mix(col, tuple(min(1, x * 1.65) for x in p.tint), math_("MULTIPLY", noise(9.0, 9, 0.52, 0.70, seed + 13, 0.75), 0.8))
        col = mix(col, (0.16, 0.20, 0.10), math_("MULTIPLY", noise(1.9, 8, 0.54, 0.66, seed + 21), 0.55))
    if p.kind == "rope":
        col = mix(col, tuple(x * 0.35 for x in p.tint), crack(16.0, 0.10, seed + 3))
    if p.kind == "lath":
        col = mix(col, tuple(x * 0.45 for x in p.tint), noise(6.0, 8, 0.4, 0.62, seed + 3))
        col = mix(col, (0.45, 0.42, 0.36), math_("MULTIPLY", noise(4.0, 8, 0.52, 0.6, seed + 9), 0.8))
    if p.kind == "skin" and look.get("pallor", 0) > 0:
        hs = node(nt, "ShaderNodeHueSaturation", Saturation=1 - 0.75 * look["pallor"], Value=1.0)
        L(col, hs.inputs["Color"])
        col = mix(hs.outputs[0], look.get("pall", (0.42, 0.42, 0.37)), look["pallor"] * 0.45)
        # hardening under the skin: pale veins and blotches
        col = mix(col, look.get("hard", (0.52, 0.49, 0.42)), math_("MULTIPLY", noise(3.2, lo=0.5, hi=0.72, seed=seed), look["pallor"] * 0.8))
        col = mix(col, (0.10, 0.075, 0.08), math_("MULTIPLY", crack(5.5, 0.04, seed), look["pallor"] * 0.75))
    if p.kind == "skin":
        for c, rad, k, tone in look.get("_marks", []):
            vm = nt.nodes.new("ShaderNodeVectorMath")
            vm.operation = "DISTANCE"
            L(pos, vm.inputs[0])
            vm.inputs[1].default_value = c
            r = node(nt, "ShaderNodeMapRange")
            r.interpolation_type = "SMOOTHSTEP"
            L(vm.outputs[1], r.inputs[0])
            r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = rad * 0.35, rad, k, 0
            col = mix(col, tone, r.outputs[0])
    if p.kind == "skin" and look.get("raw"):
        # the scalp, where plates have come away with whatever they'd grown to
        vm = nt.nodes.new("ShaderNodeVectorMath")
        vm.operation = "DISTANCE"
        L(pos, vm.inputs[0])
        vm.inputs[1].default_value = tuple(np.mean(look["_eyes"], 0) + np.array([0, -0.20, 0.16]))
        r = node(nt, "ShaderNodeMapRange")
        r.interpolation_type = "SMOOTHSTEP"
        L(vm.outputs[1], r.inputs[0])
        r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = look["raw"] * 0.75, look["raw"], 1, 0
        flesh = mix((0.17, 0.028, 0.022), (0.055, 0.007, 0.007), noise(7.0, 8, 0.35, 0.62, seed + 3, 0.7))
        flesh = mix(flesh, (0.40, 0.30, 0.22), math_("MULTIPLY", noise(5.0, 8, 0.58, 0.68, seed + 8), 0.8))
        col = mix(col, flesh, math_("MULTIPLY", r.outputs[0], noise(5.0, 8, 0.22, 0.42, seed + 1)))
    if p.kind in ("bark", "heart"):
        # it knows where on the bark it is: so far round, and so far along, in studs
        uvn = node(nt, "ShaderNodeUVMap")
        uvn.uv_map = "old"

        def grain(across, down, detail, lo, hi, at=0.0):
            mp = node(nt, "ShaderNodeMapping")
            mp.inputs["Scale"].default_value = (across, down, 1)
            mp.inputs["Location"].default_value = (at, at * 1.3, 0)
            L(uvn.outputs[0], mp.inputs[0])
            n = node(nt, "ShaderNodeTexNoise", Scale=1.0, Detail=detail, Roughness=0.62, Distortion=0.5)
            L(mp.outputs[0], n.inputs["Vector"])
            r = node(nt, "ShaderNodeMapRange")
            L(n.outputs[0], r.inputs[0])
            r.inputs[1].default_value, r.inputs[2].default_value = lo, hi
            r.interpolation_type = "SMOOTHSTEP"
            return r.outputs[0]
        if p.kind == "bark":
            col = mix(col, tuple(x * 0.50 for x in p.tint), grain(5.5, 0.7, 7, 0.45, 0.62, 3.0))
            col = mix(col, tuple(x * 1.40 for x in p.tint), grain(9.0, 0.9, 7, 0.52, 0.72, 11.0))
            col = mix(col, tuple(x * 0.16 for x in p.tint), math_("MULTIPLY", grain(3.1, 0.42, 5, 0.545, 0.60, 21.0), 0.9))
            col = mix(col, tuple(x * 0.16 for x in p.tint), math_("MULTIPLY", grain(1.4, 3.6, 5, 0.60, 0.64, 31.0), 0.7))
            col = mix(col, (0.34, 0.355, 0.285), math_("MULTIPLY", noise(2.1, 9, 0.55, 0.66, seed + 11, 0.72), look.get("lichen", 0.5)))
        else:
            col = mix(col, tuple(x * 0.35 for x in p.tint), grain(6.0, 1.2, 6, 0.4, 0.62, 5.0))
    if p.kind == "growth":
        col = mix(col, tuple(x * 0.55 for x in p.tint), noise(2.4, seed=seed))
        col = mix(col, tuple(min(1, x * 1.45) for x in p.tint), noise(9.0, lo=0.5, hi=0.8, seed=seed + 4))
        col = mix(col, tuple(x * 0.22 for x in p.tint), math_("MULTIPLY", crack(p.opts.get("cracks", 6.5), 0.05, seed), 0.85 * p.opts.get("cracked", 1.0)))
        col = mix(col, (0.13, 0.15, 0.09), math_("MULTIPLY", noise(1.7, lo=0.55, hi=0.7, seed=seed + 11), look.get("lichen", 0.35)))
    if p.kind == "eye":
        col = mix(col, (0.20, 0.16, 0.13), 0.0)
        if look.get("iris"):  # the living still have some colour in theirs
            mid = (p.v.min(0) + p.v.max(0)) / 2
            r_ = float((p.v.max(0) - p.v.min(0)).max() / 2)
            for size, tone in ((0.62, look["iris"]), (0.30, (0.004, 0.004, 0.004))):
                vm = nt.nodes.new("ShaderNodeVectorMath")
                vm.operation = "DISTANCE"
                L(pos, vm.inputs[0])
                vm.inputs[1].default_value = (mid[0], mid[1] + r_, mid[2] - 0.004)
                r = node(nt, "ShaderNodeMapRange")
                L(vm.outputs[1], r.inputs[0])
                r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = r_ * size * 0.9, r_ * size, 1, 0
                col = mix(col, tone, r.outputs[0])
    else:
        grime = noise(1.6, 9, 0.38, 0.72, seed + 2)
        col = mix(col, look.get("dirt_colour", (0.075, 0.056, 0.038)), math_("MULTIPLY", grime, dirt * (0.55 if p.kind == "growth" else 0.85)))
        # mud climbs from the feet
        sep = node(nt, "ShaderNodeSeparateXYZ")
        L(pos, sep.inputs[0])
        r = node(nt, "ShaderNodeMapRange")
        L(sep.outputs[2], r.inputs[0])
        r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = 0.1, look.get("mud", 1.6), 1, 0
        col = mix(col, (0.085, 0.062, 0.042), math_("MULTIPLY", math_("MULTIPLY", r.outputs[0], noise(4.0, 8, 0.3, 0.6, seed + 7)), 0.9 * min(1, dirt * 1.5)))
        if chalk:
            col = mix(col, (0.46, 0.44, 0.38), math_("MULTIPLY", noise(2.2, 10, 0.45, 0.75, seed + 5, 0.75), chalk))
        for c, rad, k in look.get("blood_at", []):
            vm = nt.nodes.new("ShaderNodeVectorMath")
            vm.operation = "DISTANCE"
            L(pos, vm.inputs[0])
            vm.inputs[1].default_value = c
            r = node(nt, "ShaderNodeMapRange")
            L(vm.outputs[1], r.inputs[0])
            r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = rad * 0.2, rad, 1, 0
            f = math_("MULTIPLY", r.outputs[0], noise(6.0, 8, 0.38, 0.56, seed + c[0], 0.7))
            col = mix(col, look.get("blood", (0.045, 0.004, 0.004)), math_("MULTIPLY", f, k))
        if look.get("drench"):  # it's been in the sea, and hasn't had time to dry
            col = mix(col, (*look["drench"], 1), 1.0, "MULTIPLY")
    ao = node(nt, "ShaderNodeAmbientOcclusion", Distance=0.5)
    ao.samples = 16
    a = node(nt, "ShaderNodeMapRange")
    L(ao.outputs[1], a.inputs[0])
    a.inputs[3].default_value = 0.34
    comb = node(nt, "ShaderNodeCombineColor")
    for i in range(3):
        L(a.outputs[0], comb.inputs[i])
    col = mix(col, comb.outputs[0], 0.12 if p.kind == "paper" else 0.9, "MULTIPLY")  # (the two sides of a sheet are one place)
    L(col, em.inputs[0])
    tgt = node(nt, "ShaderNodeTexImage")
    tgt.image = image
    uvt = node(nt, "ShaderNodeUVMap")
    uvt.uv_map = "new"
    L(uvt.outputs[0], tgt.inputs[0])
    nt.nodes.active = tgt
    return m


def unwrap(objs, look):
    """One texture sheet for every piece: keeps each piece's own seams, sizes them fairly, gives faces and hands more"""
    boost = {"skin": look.get("skin_boost", 1.7), "eye": 5.0 if look.get("iris") else 1.0, "growth": 0.8, "hair": 0.8, "bark": 0.8, "heart": 0.45}
    for o, p in objs:
        me = o.data
        new = me.uv_layers.new(name="new")
        me.uv_layers.active = new
        select(o)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        if p.kind in ("growth", "bark", "heart", "paper", "lath") or not len(p.uv):
            bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")
    for o, _ in objs:
        o.data.uv_layers.active = o.data.uv_layers["new"]
    select(*[o for o, _ in objs])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    for o, p in objs:
        k = boost.get(p.kind, p.opts.get("boost", 1.0))
        d = o.data.uv_layers["new"].data
        for l in d:
            l.uv = (l.uv[0] * k, l.uv[1] * k)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=0.004, margin_method="FRACTION")
    bpy.ops.object.mode_set(mode="OBJECT")


def armature(bones, joints, wanted):
    """Bones whose y runs down the limb and whose x is the hinge: turning +x bends a knee's thigh forward, an elbow
    or finger closed. Returns the object and each bone's rest frame."""
    H = {}
    for b, (parent, src, at, _t) in bones.items():
        if b == "Jaw":
            H[b] = joints["head"][0] + np.array([0, 0.14, 0.02])
        elif isinstance(at, list):
            H[b] = np.mean([joints[a][0] for a in at], 0)
        else:
            H[b] = joints[at][0]
    kids = {}
    for b, (parent, *_r) in bones.items():
        kids.setdefault(parent, []).append(b)
    follow = {"Pelvis": "Spine", "Spine": "Chest", "Chest": "Neck", "Neck": "Head"}
    T, Z = {}, {}
    fwd, up = np.array([0, 1.0, 0]), np.array([0, 0, 1.0])
    unit = lambda a: a / max(np.linalg.norm(a), 1e-9)
    for b in bones:
        s = b.rstrip("123")[-1]
        l = {"L": "l", "R": "r"}.get(s)
        if b in follow:
            T[b], Z[b] = H[follow[b]], -fwd
        elif b == "Head":
            T[b], Z[b] = joints["head"][1], -fwd
        elif b == "Jaw":
            T[b], Z[b] = H[b] + np.array([0, 0.22, -0.12]), -up
        elif b[:-1] == "Clav":
            T[b], Z[b] = H["UpArm" + s], fwd
        elif b[:-1] in ("UpArm", "LoArm"):
            a, e, h = H["UpArm" + s], H["LoArm" + s], H["Hand" + s]
            u, f = unit(e - a), unit(h - e)
            hinge = unit(np.cross(u, f))
            T[b] = e if b[:-1] == "UpArm" else h
            Z[b] = np.cross(hinge, unit(T[b] - H[b]))
        elif b[:-1] in ("Thigh", "Calf"):
            T[b], Z[b] = (H["Calf" + s] if b[:-1] == "Thigh" else H["Foot" + s]), fwd
        elif b[:-1] == "Foot":
            T[b], Z[b] = joints["foot_" + l][1] + np.array([0, 0.25, 0]), up
        else:  # hand and fingers
            wr = joints["hand_" + l][0]
            mid = joints["middle_01_" + l][0]
            tip = joints["middle_03_" + l][1]
            along = unit(mid - wr)
            across = joints["index_01_" + l][0] - joints["pinky_01_" + l][0]
            palm = np.cross(along, across)
            c = (tip - mid) - along * ((tip - mid) @ along)
            palm = unit(palm if palm @ c > 0 else -palm)
            if b[:-1] == "Hand":
                T[b], Z[b] = mid, palm
            else:
                k = [x for x in kids.get(b, [])]
                if k:
                    T[b] = H[k[0]]
                else:
                    names = [n for n in bones[b][1]]
                    last = [n.replace("_02_", "_03_") for n in names]
                    T[b] = np.mean([joints[n][1] for n in last], 0)
                if b.startswith("Thumb"):
                    Z[b] = unit((mid + joints["pinky_01_" + l][0]) / 2 + palm * 0.35 - H[b])
                else:
                    Z[b] = palm
    arm = bpy.data.armatures.new("Rig")
    ob = bpy.data.objects.new("Rig", arm)
    bpy.context.collection.objects.link(ob)
    select(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    for b, (parent, *_r) in bones.items():
        if b not in wanted:
            continue
        e = arm.edit_bones.new(b)
        e.head, e.tail = Vector(H[b]), Vector(T[b])
        if (e.tail - e.head).length < 0.02:
            e.tail = e.head + Vector((0, 0.05, 0))
        p = parent
        while p and p not in wanted:
            p = bones[p][0]
        if p:
            e.parent = arm.edit_bones[p]
        e.align_roll(Vector(Z[b]))
    bpy.ops.object.mode_set(mode="OBJECT")
    rest = {}
    to_roblox = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
    for b in arm.bones:
        m = to_roblox @ b.matrix_local
        rest[b.name] = {"parent": b.parent.name if b.parent else None, "length": round(b.length, 4),
                        "cf": [round(x, 5) for x in (*m.translation, *m[0][:3], *m[1][:3], *m[2][:3])]}
    return ob, rest


def preview(path, look, size, cams):
    s = bpy.context.scene
    s.cycles.samples = 40
    s.cycles.use_denoising = False
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.36, 0.42, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    for loc, e, sz, c in (((5, 7, 8), 900, 3, (1, 0.93, 0.82)), ((-6, 3, 5), 260, 4, (0.6, 0.75, 1)), ((0, -7, 7), 420, 3, (0.8, 0.9, 1))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = e, sz, c
        o = bpy.data.objects.new("l", l)
        o.location = loc
        o.rotation_euler = (Vector((0, 0, 3)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(o)
    from PIL import Image
    ims = []
    for loc, at, lens in cams:
        cam = bpy.data.cameras.new("c")
        cam.lens = lens
        co = bpy.data.objects.new("c", cam)
        co.location = loc
        co.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(co)
        s.camera = co
        s.render.resolution_x, s.render.resolution_y = size
        s.render.filepath = path + ".tmp.png"
        bpy.ops.render.render(write_still=True)
        ims.append(Image.open(path + ".tmp.png").convert("RGB"))
    sheet = Image.new("RGB", (sum(i.width for i in ims), ims[0].height))
    x = 0
    for i in ims:
        sheet.paste(i, (x, 0))
        x += i.width
    sheet.save(path)
    os.remove(path + ".tmp.png")


def build(name):
    look = dict(LOOKS[name])
    os.makedirs(OUT, exist_ok=True)
    clear()
    bones = skeleton(look.get("fingers", False))
    pieces, joints = person(look)
    if "growth" in look:
        for i, gspec in enumerate(look["growth"] if isinstance(look["growth"], list) else [look["growth"]]):
            g = growth(pieces, joints, gspec, look.get("seed", 1) * 17 + i)
            if g:
                pieces.append(g)
    if look.get("edit"):
        look["edit"](pieces, joints, look) if look.get("paper") else look["edit"](pieces, joints)
    objs = [(to_object(p, bones), p) for p in pieces]
    if look.get("crop"):
        for o, p in objs:
            look["crop"](o, p, joints)
        objs = [(o, p) for o, p in objs if len(o.data.polygons)]
    for o, p in objs:
        thin(o, p.tris)
    unwrap(objs, look)
    px = look.get("texture", 1024)
    img = bpy.data.images.new(name, px, px)
    for o, p in objs:
        o.data.materials.clear()
        o.data.materials.append(shade(p, look, img))
        o.data.uv_layers["new"].active_render = True
        for f in o.data.polygons:
            f.use_smooth = p.kind not in ("growth", "bark", "heart")
    select(*[o for o, _ in objs])
    s = bpy.context.scene
    s.cycles.samples = look.get("bake_samples", 16)
    s.render.bake.margin = 6
    bpy.ops.object.bake(type="EMIT")
    img.filepath_raw = f"{OUT}/{name}_tex.png"
    img.file_format = "PNG"
    img.save()
    mat = bpy.data.materials.new(name)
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
    select(*[o for o, _ in objs])
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = ob.data.name = name
    used = {g.name for g in ob.vertex_groups if any(any(x.group == g.index and x.weight > 0.01 for x in v.groups) for v in ob.data.vertices)}
    wanted = set()
    for b in used | set(look.get("bones", [])):
        while b:
            wanted.add(b)
            b = bones[b][0]
    if look.get("root_at"):
        wanted = {b for b in wanted if look["root_at"](b)}
    # whatever hung on a bone that isn't coming goes to the nearest one that is
    heirs = {}
    for g in ob.vertex_groups:
        up = g.name
        while up and up not in wanted:
            up = bones[up][0] if up in bones else None
        heirs[g.index] = ob.vertex_groups[up or "Chest"].index if (up or "Chest") in ob.vertex_groups else g.index
    for v in ob.data.vertices:
        have = [(x.group, x.weight) for x in v.groups]
        for gi, wt in have:
            if heirs[gi] != gi and wt > 0:
                ob.vertex_groups[heirs[gi]].add([v.index], wt, "ADD")
    for g in list(ob.vertex_groups):
        if g.name not in wanted:
            ob.vertex_groups.remove(g)
    rig, rest = armature(bones, joints, wanted)
    select(ob)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    m = ob.modifiers.new("Armature", "ARMATURE")
    m.object = rig
    ob.parent = rig
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    lo, hi = [min(v.co[i] for v in ob.data.vertices) for i in range(3)], [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    json.dump({"name": name, "tris": tris, "min": [lo[0], lo[2], -hi[1]], "max": [hi[0], hi[2], -lo[1]], "bones": rest}, open(f"{OUT}/{name}.json", "w"), indent=0)
    turn = Matrix.Rotation(math.pi, 4, "Z")  # Roblox's importer turns models half round; this turns them back
    ob.data.transform(turn)
    rig.data.transform(turn)
    select(ob, rig)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_yup=True, export_skins=True,
                              export_animations=False, export_image_format="JPEG", export_jpeg_quality=92, export_normals=True)
    ob.data.transform(turn.inverted())
    rig.data.transform(turn.inverted())
    if "--nopreview" not in sys.argv:
        if look.get("pose"):
            for b, (ax, ay, az) in look["pose"].items():
                pb = rig.pose.bones.get(b)
                if pb:
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler = (math.radians(ax), math.radians(ay), math.radians(az))
        preview(f"{OUT}/{name}.png", look, look.get("view_size", (420, 640)), look.get("cams") or [((0.6, 12.5, 3.6), (0, 0, hi[2] / 2), 62), ((10.4, 6.5, 3.6), (0, 0, hi[2] / 2), 62), ((-1.2, 3.8, hi[2] - 0.25), (0, 0.1, hi[2] - 0.75), 62)])
    print(f"BUILT {name}: {tris} triangles, {len(rest)} bones, {os.path.getsize(f'{OUT}/{name}.glb') // 1024} KB")


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    for n in (LOOKS if "--all" in sys.argv else a):
        build(n)
