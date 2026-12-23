"""Dead trees a Stander could pass for: the same bark, the same torn hollow tops, about as tall. There's nobody in these.

  deadwood.py NAME [NAME ...]     writes build/props/NAME.glb, .json and .png, the way props.py does

They're made and coloured by exactly what makes and colours it (bark.py, build.shade), so the only way to tell is to look.
"""
import json, math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build
from bark import Chain, FRONT, UP, Wood, shell, smooth, unit

OUT = os.path.join(os.path.dirname(build.OUT), "props")
LOOK = {"seed": 113, "dirt": 0.8, "mud": 1.3, "chalk": 0.1, "lichen": 0.55}
BONE = ["Root"]


def limb(wood, r, at, way, bend, long, thick, fingers):
    """One great broken branch: up and out, an elbow in it, and twigs at the end of that"""
    on = lambda _x: {"Root": 1.0}
    a, b = np.asarray(at, float), unit(np.asarray(way, float))
    e = a + b * long * 0.48
    c = unit(np.asarray(bend, float))
    w = e + c * long * 0.52
    mid1, mid2 = (a + e) / 2 + r.normal(0, 0.05, 3), (e + w) / 2 + r.normal(0, 0.05, 3)
    wood.limb([a - b * 0.3, mid1, e, mid2, w], [thick * 1.15, thick, thick * 0.92, thick * 0.66, thick * 0.5], 8, on, r, rough=0.16)
    for q, far in ((0.5, 0.5), (1.0, 0.36)):
        p, s = (mid1 if q < 1 else mid2), unit(np.cross(b if q < 1 else c, r.normal(0, 1, 3)))
        wood.limb([p, p + (s + b * 0.4) * far * 0.6, p + (s + b * 0.5) * far], [thick * 0.36, thick * 0.24, 0.02], 4, on, r)
    for _ in range(fingers):
        way_ = unit(c + r.normal(0, 0.34, 3))
        far = r.uniform(1.0, 2.5)
        x = unit(np.cross(way_, r.normal(0, 1, 3)))
        y = np.cross(way_, x)
        pts, k = [w - c * 0.1], np.zeros(2)
        for q in (0.12, 0.34, 0.58, 0.8, 1.0):
            k = k + r.normal(0, 0.075, 2)
            pts.append(w + way_ * far * q + (x * k[0] + y * k[1]) * far * q)
        t = 0.05 + 0.03 * r.random()
        wood.limb(pts, [t, t * 1.1, t * 0.78, t * 0.55, t * 0.3, 0.008], 5, on, r, rough=0.2)
        for q in (2, 3):
            p = np.asarray(pts[q])
            f = unit(way_ * 0.75 + x * r.choice([-1, 1]) * r.uniform(0.35, 0.8) + y * r.normal(0, 0.4))
            wood.limb([p, p + f * far * 0.17, p + f * far * 0.34], [t * 0.45, t * 0.3, 0.006], 3, on, r)


def dead(seed, tall, wide, tip, limbs, stubs, forked=False, tear=None):
    """tall: up to where it's torn off. tip: how far the top of it's come over. limbs: (how high, way out, way on, long, thick, twigs)"""
    r = np.random.default_rng(seed)
    wood, dark = Wood(BONE), Wood(BONE)
    dark.mark(0, 0)
    on = lambda _s: {"Root": 1.0}
    base = 2.3 if forked else 0.0
    pts = [np.array([0, 0, base - 0.35]), np.array([tip[0] * 0.18, tip[1] * 0.18, base + (tall - base) * 0.36]), np.array([tip[0] * 0.5, tip[1] * 0.5, base + (tall - base) * 0.7]), np.array([tip[0], tip[1], tall]), np.array([tip[0] * 1.3, tip[1] * 1.3, tall + 2.2])]
    chain = Chain(pts, FRONT)
    collar = chain.run[3]
    st = np.r_[np.linspace(0, collar, 17), collar + np.array([0.14, 0.34, 0.6, 0.9, 1.2, 1.5, 1.8])]
    n = 26
    an = 2 * math.pi * np.arange(n) / n
    rad = np.zeros((len(st), n))
    lump = r.uniform(0, 6.28, 6)
    for i, s in enumerate(st):
        flare = 0.0 if forked else 0.42 * math.exp(-s / 0.75)
        body = wide * (1 - 0.16 * s / collar) + 0.06 * math.sin(s * 1.7 + lump[0])
        rad[i] = body + flare * (1 + 0.35 * np.sin(an * 5 + lump[1])) + 0.05 * np.sin(an * 2 + s * 0.8 + lump[2]) + 0.04 * np.sin(an * 3 - s * 1.3 + lump[3])
    heights = {}

    def top(a):
        key = round(a, 4)
        if key not in heights:
            k = len(heights)
            t = 1.35 * smooth((0.45 - math.sin(a + lump[4])) / 0.8)
            heights[key] = collar + 0.02 + t * (r.uniform(0.86, 1.02) if k % 2 else r.uniform(0.45, 0.8)) + (r.uniform(0.2, 0.7) if k % 6 in (1, 4) and t > 0.4 else 0)
        return heights[key]

    def split(s, a):
        way, mid, half, open_ = tear
        d = (a - way - 0.12 * math.sin(s * 3.1) + math.pi) % (2 * math.pi) - math.pi
        x = (s - mid) / half
        return abs(x) < 1 and abs(d) < open_ * (1 - x * x) ** 0.6 * (1 + 0.4 * math.sin(s * 8))
    shell(wood, dark, chain, st, rad, on, seed, 0.05, 0.095, gone=split if tear else None, top=top, inner=0.13, hollow=(tear[1] - tear[2] if tear else collar - 0.4))
    if forked:  # two stems that came together, like something with its feet apart
        for side, far, back in ((-1, 0.62, 0.1), (1, 0.5, -0.14)):
            ch = Chain([np.array([side * far, back, -0.3]), np.array([side * far * 0.86, back * 0.8, 0.9]), np.array([side * 0.24, 0, base + 0.35])], FRONT)
            s2 = np.linspace(0, ch.long, 9)
            q = np.outer(0.34 + 0.05 * s2 + 0.26 * np.exp(-s2 / 0.5), np.ones(15)) + 0.03 * np.sin(np.outer(s2, np.ones(15)) * 2 + np.arange(15) * 1.7)
            shell(wood, dark, ch, s2, q, on, seed + 7 + side, 0.05, 0.075)
            for k in range(4):
                w = math.pi / 2 * (1 - side) + r.uniform(-1.5, 1.5)
                root(wood, r, np.array([side * far, back, 0]), w, r.uniform(0.5, 0.95), 0.32)
    else:
        for k in range(8):
            root(wood, r, np.zeros(3), k * math.pi / 4 + r.uniform(-0.25, 0.25), r.uniform(0.6, 1.25), wide + 0.12)
    for high, way, bend, long, thick, twigs in limbs:
        s = collar * high
        p, _t, _x, _y = chain.frame(s)
        limb(wood, r, p + unit(np.array([way[0], way[1], 0]) + 1e-6) * wide * 0.55, way, bend, long, thick, twigs)
    for a, high, long, rise in stubs:
        p, _t, x, y = chain.frame(collar * high)
        w = unit(x * math.cos(a) + y * math.sin(a))
        p = p + w * wide * 0.8
        e = p + (w + UP * rise) * long * 0.55
        wood.limb([p, e, e + (w * 0.8 + UP * rise * 1.2 + np.cross(UP, w) * r.normal(0, 0.3)) * long * 0.5], [0.105, 0.065, 0.012], 5, on, r)
    # its middle is where it stands, whichever way it leans: a sliver under the ground on the light side sees to that
    v = np.array(wood.v)
    for ax in (0, 1):
        far = np.abs(v[:, ax]).max()
        for side in (-1, 1):
            p = np.zeros(3)
            p[ax], p[2] = side * far, -0.3
            q = np.zeros(3)
            q[1 - ax] = 0.03
            i = [dark.point(p + d, {"Root": 1.0}) for d in (q, -q, UP * -0.03)]
            dark.face(*[(k, 0) for k in i])
    return [wood.piece("bark", 3300, (0.215, 0.195, 0.165)), dark.piece("heart", 700, (0.115, 0.070, 0.045), "heart")]


def root(wood, r, at, w, long, out0):
    d = np.array([math.cos(w), math.sin(w), 0])
    a, b, c = at + d * out0 * 0.55 + UP * 0.5, at + d * (out0 + long * 0.22) + UP * 0.17, at + d * (out0 + long * 0.7) + UP * 0.02 + np.cross(UP, d) * r.uniform(-0.2, 0.2)
    wood.limb([a, b, c, c + d * long * 0.4 - UP * 0.1], [0.19, 0.15, 0.085, 0.012], 5, lambda _x: {"Root": 1.0}, r)


U = lambda a, up: (math.cos(a), math.sin(a), up)
DEAD = {
    # about its height, its shape and no more than that: arms up, one stem
    "snag3": lambda: dead(5, 6.0, 0.60, (0.12, -0.2), [(0.80, U(0.1, 0.9), U(-0.2, 2.6), 2.5, 0.17, 5), (0.74, U(3.0, 0.7), U(2.6, 3.4), 2.9, 0.20, 5)], [(1.2, 0.5, 0.8, 0.3), (4.2, 0.62, 0.95, 0.5), (5.3, 0.36, 0.5, 0.4)], tear=(1.75, 4.3, 1.05, 0.5)),
    # two stems grown into one, leaning; it's kept one of its limbs
    "snag4": lambda: dead(11, 6.9, 0.58, (-0.55, 0.25), [(0.72, U(-0.5, 1.2), U(0.0, 2.0), 3.3, 0.20, 6), (0.52, U(2.9, 0.4), U(3.3, 0.9), 1.6, 0.13, 3)], [(0.6, 0.86, 0.6, 0.6), (3.9, 0.7, 1.0, 0.5)], forked=True),
    # shorter, and three of them
    "snag5": lambda: dead(23, 4.9, 0.72, (0.25, 0.1), [(0.86, U(0.5, 1.6), U(0.9, 3.2), 3.0, 0.21, 5), (0.80, U(2.5, 1.0), U(2.2, 4.0), 3.6, 0.20, 5), (0.70, U(4.5, 0.6), U(4.2, 1.3), 2.0, 0.15, 4)], [(5.6, 0.5, 0.7, 0.3)], tear=(5.5, 3.2, 0.8, 0.42)),
}


def make(name):
    os.makedirs(OUT, exist_ok=True)
    build.clear()
    pieces = DEAD[name]()
    objs = [(build.to_object(p, {"Root": (None, ["Root"], "Root", None)}), p) for p in pieces]
    for o, p in objs:
        build.thin(o, p.tris)
    build.unwrap(objs, LOOK)
    img = bpy.data.images.new(name, 1024, 1024)
    for o, p in objs:
        o.data.materials.clear()
        o.data.materials.append(build.shade(p, LOOK, img))
        o.data.uv_layers["new"].active_render = True
        for f in o.data.polygons:
            f.use_smooth = False
    build.select(*[o for o, _ in objs])
    s = bpy.context.scene
    s.cycles.samples = 16
    s.render.bake.margin = 6
    bpy.ops.object.bake(type="EMIT")
    img.file_format = "PNG"
    img.pack()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.85
    t = mat.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    mat.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
    for o, _ in objs:
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.data.uv_layers.remove(o.data.uv_layers["old"])
    build.select(*[o for o, _ in objs])
    bpy.ops.object.join()
    o = bpy.context.object
    o.name = o.data.name = name
    v = np.array([x.co for x in o.data.vertices])
    lo, hi = v.min(0), v.max(0)
    size = hi - lo
    o.data.transform(Matrix.Translation(Vector((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))))
    sys.path.insert(0, os.path.join(HERE, "..", "props"))
    import props
    props.preview(o, name, size)
    o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))  # undone by Roblox's importer
    build.select(o)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=90, export_yup=True)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    json.dump({"name": name, "id": "made", "tris": tris, "size": [round(float(size[0]), 3), round(float(size[2]), 3), round(float(size[1]), 3)], "parts": ["made"]}, open(f"{OUT}/{name}.json", "w"))
    print("BUILT", name, tris, "tris", [round(float(x), 2) for x in (size[0], size[2], size[1])], "stands at", [round(float(-(lo[i] + hi[i]) / 2), 2) for i in (0, 1)], os.path.getsize(f"{OUT}/{name}.glb") // 1024, "KB", flush=True)


if __name__ == "__main__":
    for n in [a for a in sys.argv[1:] if not a.startswith("--")] or DEAD:
        make(n)
