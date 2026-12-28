"""What there is to wear, when nobody's in it: the same garments wear.py makes, laid flat, folded, or stood in pairs.

  python assets/people/fold.py      reads wear_*.glb out of build/people, and writes wear_*.glb and coat_hung.glb to build/props
"""
import io, json, math, os, struct, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUILD = os.environ.get("MARROW_BUILD", os.path.join(ROOT, "build"))
KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class Cloth:
    """v: across, up the body, and out in front of it"""

    def __init__(self, v, n, uv, f, tex):
        self.v, self.n, self.uv, self.f, self.tex = v, n, uv, f, tex


def read(name):
    b = open(os.path.join(BUILD, "people", name + ".glb"), "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    o = 28 + n

    def get(i):
        a = j["accessors"][i]
        s = j["bufferViews"][a["bufferView"]]
        at = o + s.get("byteOffset", 0) + a.get("byteOffset", 0)
        w = WIDE[a["type"]]
        return np.frombuffer(b, KIND[a["componentType"]], a["count"] * w, at).reshape(-1, w)
    p = j["meshes"][0]["primitives"][0]
    s = j["bufferViews"][j["images"][0]["bufferView"]]
    at = o + s.get("byteOffset", 0)
    tex = Image.open(io.BytesIO(b[at:at + s["byteLength"]])).convert("RGB")
    v, nn = get(p["attributes"]["POSITION"]).astype(float), get(p["attributes"]["NORMAL"]).astype(float)
    return Cloth(v, nn, get(p["attributes"]["TEXCOORD_0"]).astype(float), get(p["indices"]).astype(int).reshape(-1, 3), tex)


def both(a, b):
    """Two garments with one picture between them"""
    w = max(a.tex.width, b.tex.width) // 2
    t = Image.new("RGB", (w * 2, w))
    t.paste(a.tex.resize((w, w), Image.LANCZOS), (0, 0))
    t.paste(b.tex.resize((w, w), Image.LANCZOS), (w, 0))
    return Cloth(np.concatenate([a.v, b.v]), np.concatenate([a.n, b.n]), np.concatenate([a.uv * [.5, 1], b.uv * [.5, 1] + [.5, 0]]), np.concatenate([a.f, b.f + len(a.v)]), t)


def write(name, c, px=512):
    v = c.v
    # corners that were smooth stay smooth
    key = np.round(np.concatenate([c.v0 / .004, c.n * 1.2], 1)).astype(int)
    _, g = np.unique(key, axis=0, return_inverse=True)
    g = g.reshape(-1)
    fn = np.cross(v[c.f[:, 1]] - v[c.f[:, 0]], v[c.f[:, 2]] - v[c.f[:, 0]])
    acc = np.zeros((g.max() + 1, 3))
    for k in range(3):
        np.add.at(acc, g[c.f[:, k]], fn)
    n = acc[g]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    t = c.tex
    if max(t.size) > px:
        t = t.resize((px, px * t.height // t.width), Image.LANCZOS)
    buf = io.BytesIO()
    t.save(buf, "JPEG", quality=90)
    parts = [v.astype(np.float32).tobytes(), n.astype(np.float32).tobytes(), c.uv.astype(np.float32).tobytes(), c.f.astype(np.uint32).tobytes(), buf.getvalue()]
    views, blob = [], b""
    for p in parts:
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(p)})
        blob += p + b"\0" * (-len(p) % 4)
    m = len(v)
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": name}],
         "materials": [{"doubleSided": True, "name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": .85}}],
         "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
         "textures": [{"sampler": 0, "source": 0}], "samplers": [{"magFilter": 9729, "minFilter": 9987}], "images": [{"bufferView": 4, "mimeType": "image/jpeg", "name": name + "_tex"}],
         "accessors": [{"bufferView": 0, "componentType": 5126, "count": m, "type": "VEC3", "min": v.min(0).astype(float).tolist(), "max": v.max(0).astype(float).tolist()},
                       {"bufferView": 1, "componentType": 5126, "count": m, "type": "VEC3"}, {"bufferView": 2, "componentType": 5126, "count": m, "type": "VEC2"},
                       {"bufferView": 3, "componentType": 5125, "count": c.f.size, "type": "SCALAR"}], "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    h = json.dumps(j).encode()
    h += b" " * (-len(h) % 4)
    os.makedirs(os.path.join(BUILD, "props"), exist_ok=True)
    with open(os.path.join(BUILD, "props", name + ".glb"), "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(h) + len(blob)) + struct.pack("<II", len(h), 0x4E4F534A) + h + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print("FOLDED", name, len(c.f), "triangles,", np.round(v.max(0) - v.min(0), 2))


def crease(s, y, r):
    """s: how far past the fold; y: how far up off the sheet. Folds what's past it back underneath"""
    s, y = np.asarray(s, float), np.asarray(y, float)
    a = np.clip(s / r, 0, math.pi)
    far = np.maximum(s - math.pi * r, 0)
    s2 = np.where(s <= 0, s, np.sin(a) * (r + y) - far)
    y2 = np.where(s <= 0, y, -r + np.cos(a) * (r + y))
    return s2, y2


def flat(c, thick):
    """Laid on its back: across, up off the floor, and its head away from you"""
    x, h, d = c.v.T
    c.v0 = c.v.copy()
    c.v = np.stack([x, (d - np.median(d)) * thick, -(h - np.median(h))], 1)
    return c


def coat(name, r1=.045, r2=.13):
    c = flat(both(read(name + "_b"), read(name + "_s")), .16)
    x, y, z = c.v.T
    side = np.sign(x)
    a, y = crease(np.abs(x) - .52, y, r1)  # the arms in behind
    x = side * (a + .52)
    mid = (z.min() + z.max()) / 2 + .06
    b, y = crease(z - mid, y, r2)  # and the skirts up under
    c.v = np.stack([x, y, b + mid], 1)
    return c


def vest(name):
    return flat(read(name), .62)


def trousers(name, knee, r1=.075, r2=.17, thick=.24):
    c = flat(read(name), thick)
    x, y, z = c.v.T
    a, y = crease(x - .02, y, r1)
    x = a + .02
    b, y = crease(z - knee, y, r2)
    c.v = np.stack([x, y, b + knee], 1)
    return c


def pair(name, gap):
    """Stood side by side, toes to you"""
    c = read(name)
    c.v0 = c.v.copy()
    for s in (-1, 1):
        k = np.sign(c.v[:, 0]) == s
        q = c.v[k]
        q[:, 0] += s * gap - (q[:, 0].min() + q[:, 0].max()) / 2
        a = s * -.10
        q = np.stack([q[:, 0] * math.cos(a) - q[:, 2] * math.sin(a), q[:, 1], q[:, 0] * math.sin(a) + q[:, 2] * math.cos(a)], 1)
        q[:, 2] += .05 * s
        c.v[k] = q
    return c


def arms(name, gap, thick=.8, lean=.16):
    """A pair of something off your arms, laid next to each other"""
    c = read(name)
    c.v0 = c.v.copy()
    out = np.zeros_like(c.v)
    for s in (-1, 1):
        k = np.sign(c.v[:, 0]) == s
        q = c.v[k]
        m = q.mean(0)
        q = q - m
        _, _, ax = np.linalg.svd(q, full_matrices=False)
        long = ax[0] * (1 if ax[0][1] < 0 else -1)  # towards the fingers
        top = ax[2]
        # the back of the hand faces out from you, and up
        if top @ np.array([s * .6, .5, .6]) < 0:
            top = -top
        wide = np.cross(top, long)
        p = np.stack([q @ wide, (q @ top) * thick, q @ long], 1)
        t = s * lean
        p = np.stack([p[:, 0] * math.cos(t) - p[:, 2] * math.sin(t), p[:, 1], p[:, 0] * math.sin(t) + p[:, 2] * math.cos(t)], 1)
        p[:, 1] -= p[:, 1].min()
        p[:, 0] += s * gap
        p[:, 2] += s * .07
        out[k] = p
    c.v = out
    return c


def hung(name):
    """On a hook by its collar, with its arms down"""
    c = both(read(name + "_b"), read(name + "_s"))
    c.v0 = c.v.copy()
    x, h, d = c.v.T
    side = np.sign(x)
    ax, sx, sh = np.abs(x), .50, 4.62
    u, w = ax - sx, h - sh
    k = np.clip((ax - .44) / .32, 0, 1)
    k = k * k * (3 - 2 * k)
    a = -k * math.radians(41)
    u2, w2 = u * np.cos(a) - w * np.sin(a) * -1, w * np.cos(a) + u * np.sin(a)
    x2 = side * (sx + u2 * .92)
    h2 = sh + w2
    droop = np.clip((np.abs(x2) - .1) / .5, 0, 1) * .16  # the shoulders of it slope with nobody in them
    d2 = (d - .02) * .42 + .07 * np.sin(x * 9) * np.clip((4.0 - h) / 2, 0, 1)
    c.v = np.stack([x2 * .92, h2 - droop, d2], 1)
    return c


def lay(c):
    c.v[:, 1] -= c.v[:, 1].min()
    return c


if __name__ == "__main__":
    for n in ("workcoat", "oilskin", "hidecoat"):
        write("wear_" + n, lay(coat("wear_" + n)))
    for n in ("platevest", "deputyvest"):
        write("wear_" + n, lay(vest("wear_" + n)))
    write("wear_chaps", lay(trousers("wear_chaps", .15)))
    write("wear_hideleggings", lay(trousers("wear_hideleggings", .15)))
    write("wear_waders", lay(trousers("wear_waders", .35, r1=.09, r2=.20)))
    for n, g in (("rubberboots", .25), ("feltboots", .27), ("toecaps", .26)):
        write("wear_" + n, lay(pair("wear_" + n, g)))
    write("wear_gauntlets", lay(arms("wear_gauntlets", .24, .9)))
    write("wear_wraps", lay(arms("wear_wraps", .24, .85, .3)))
    write("wear_bracers", lay(arms("wear_bracers", .25, 1, .3)))
    write("coat_hung", lay(hung("wear_workcoat")))
