"""The plates a Crusted wears: four lots of slabs that come off separately, each riding stiffly on one bone.

  crust.py [LOOK]     fits them to that body (crusted_miller unless told otherwise); writes build/props/crust.glb,
                      build/people/crust.png (preview, on the body) and src/shared/Crust.luau (where each one sits)

Left and right halves of the skull, left and right shoulders. Anyone could grow them: where they sit is given from the
bone they ride on.
"""
import json, math, os, sys
import bpy
import numpy as np
import trimesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build
from build import Piece
from looks import LOOKS

PROPS = os.path.join(os.path.dirname(build.OUT), "props")
unit = lambda a: a / max(np.linalg.norm(a), 1e-9)


def on(c, rad, az, el, lift=0.0):
    """A point on an ellipsoid and the way out of it. az: 0 in front, 90 to its right; el: up"""
    a, e = math.radians(az), math.radians(el)
    d = np.array([math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)])
    p = c + d * rad
    return p + unit(d / rad) * lift, unit(d / rad)


def slab(r, c, rad, az, el, w, h, thick, tilt=0.3, roll=0.0, lift=0.0):
    """One plate, like a broken roof slate: thin, many-cornered, bowed a little over what it grew on, its lower edge
    standing off"""
    p, n = on(c, rad, az, el, lift)
    down = np.array([0, 0, -1.0]) + 1e-3
    t = unit(down - n * (down @ n))
    s = np.cross(n, t)
    a = math.radians(roll)
    t, s = t * math.cos(a) + s * math.sin(a), s * math.cos(a) - t * math.sin(a)
    n2 = unit(n - t * tilt)  # leans so that the bottom edge comes away
    t2 = unit(t - n2 * (t @ n2))
    s2 = np.cross(n2, t2)
    k = int(r.integers(6, 9))
    off = r.uniform(0, 6.28)
    ang = np.sort(off + 2 * math.pi * (np.arange(k) + r.uniform(-0.34, 0.34, k)) / k)
    bow = 0.30 / max(rad.min(), 0.1)
    pts = []
    for an in ang:
        x, y = math.cos(an), math.sin(an)
        q = (abs(x) ** 3.4 + abs(y) ** 3.4) ** (-1 / 3.4) * r.uniform(0.80, 1.14)
        x, y = x * q * w / 2, y * q * h / 2
        sag = -bow * (x * x + (y * y if y < 0 else 0.25 * y * y))
        rim = p + s2 * x + t2 * y + n2 * sag
        pts += [rim - n2 * 0.03, rim * 1.0 + n2 * thick * r.uniform(0.55, 0.9), p + (s2 * x + t2 * y) * r.uniform(0.80, 0.93) + n2 * (sag * 0.8 + thick * r.uniform(0.95, 1.15))]
    pts += [p + n2 * thick * r.uniform(1.0, 1.35) + s2 * r.normal(0, w * 0.12) + t2 * r.normal(0, h * 0.12), p - n2 * 0.06]
    hull = trimesh.Trimesh(np.array(pts)).convex_hull
    return hull.vertices.copy(), hull.faces.copy()


def shard(r, c, rad, az, el, long, wide, lean=(0, 0, 0)):
    """A splinter standing up out of the rest"""
    p, n = on(c, rad, az, el)
    way = unit(n + np.array(lean))
    u = unit(np.cross(way, [0.3, 0.2, 1.0]))
    v = np.cross(way, u)
    pts = [p - way * 0.1 + u * math.cos(a) * wide * r.uniform(0.8, 1.2) + v * math.sin(a) * wide * 0.55 for a in (0.2, 1.4, 2.7, 3.9, 5.2)]
    pts += [p + way * long * 0.5 + u * math.cos(a) * wide * 0.7 + v * math.sin(a) * wide * 0.35 for a in (0.6, 2.4, 4.4)]
    pts += [p + way * long + u * r.normal(0, 0.05), p + way * long * 0.9 + u * wide * 0.25]
    hull = trimesh.Trimesh(np.array(pts)).convex_hull
    return hull.vertices.copy(), hull.faces.copy()


def lump(r, c, rad, az, el, size):
    p, n = on(c, rad, az, el)
    q = r.normal(size=(9, 3))
    q = q / np.linalg.norm(q, axis=1, keepdims=True) * size * r.uniform(0.75, 1.1, (9, 1))
    hull = trimesh.Trimesh(p + n * size * 0.35 + q + n * (q @ n)[:, None] * 0.6).convex_hull
    return hull.vertices.copy(), hull.faces.copy()


def plates(joints):
    """name -> (bone, list of (verts, faces))"""
    r = np.random.default_rng(5)
    head = np.mean([joints["eye_l"][0], joints["eye_r"][0]], 0) + np.array([0, -0.30, 0.09])
    skull = np.array([0.315, 0.40, 0.41])
    out = {}
    for name, side in (("headR", 1), ("headL", -1)):
        j = lambda x: x + r.normal(0, 4)
        g = [  # from the bottom up, each lying over the one below
            slab(r, head, skull, side * j(64), j(-26), 0.50, 0.50, 0.075, 0.22),
            slab(r, head, skull, side * j(112), j(-20), 0.56, 0.54, 0.08, 0.30, roll=side * 8),
            slab(r, head, skull, side * j(160), j(-20), 0.56, 0.60, 0.08, 0.36, roll=-side * 6),
            slab(r, head, skull * 1.05, side * j(86), j(6), 0.58, 0.54, 0.085, 0.34, roll=side * 14),
            slab(r, head, skull * 1.05, side * j(140), j(10), 0.64, 0.62, 0.09, 0.36, roll=side * 10),
            slab(r, head, skull * 1.06, side * j(34), j(33), 0.50, 0.46, 0.085, 0.34, roll=-side * 16),
            slab(r, head, skull * 1.10, side * j(104), j(34), 0.70, 0.62, 0.10, 0.34, roll=side * 18),
            slab(r, head, skull * 1.14, side * j(66), j(58), 0.66, 0.70, 0.11, 0.24, roll=-side * 20),
            slab(r, head, skull * 1.14, side * j(158), j(48), 0.66, 0.70, 0.11, 0.30, roll=side * 12),
        ]
        if side > 0:  # one eye's gone under
            g.append(slab(r, head, skull * 1.03, 24, 6, 0.42, 0.40, 0.08, 0.26, roll=10))
            g.append(slab(r, head, skull * 1.2, 46, 80, 0.62, 0.74, 0.12, 0.08, roll=34))
        g += [lump(r, head, skull * 1.1, side * a, e, s) for a, e, s in ((48, 14, 0.07), (78, -34, 0.07))]
        out[name] = ("Head", g)
    for name, side, l in (("backR", 1, "r"), ("backL", -1, "l")):
        sh = joints["upperarm_" + l][0]
        nk = joints["neck_01"][0]
        ball, rb = sh + np.array([0, -0.02, 0.0]), np.array([0.37, 0.36, 0.30])
        hump, rh = np.array([side * abs(sh[0]) * 0.50, nk[1] - 0.13, sh[2] + 0.02]), np.array([0.44, 0.42, 0.30])
        j = lambda x: x + r.normal(0, 4)
        g = [
            slab(r, ball, rb, side * j(92), j(-24), 0.62, 0.64, 0.085, 0.36),
            slab(r, ball, rb, side * j(36), j(-2), 0.54, 0.60, 0.08, 0.32, roll=side * 10),
            slab(r, ball, rb, side * j(148), j(-6), 0.62, 0.66, 0.085, 0.36, roll=-side * 10),
            slab(r, hump, rh, side * j(170), j(-34), 0.66, 0.74, 0.085, 0.24, roll=side * 6),
            slab(r, hump, rh, side * j(20), j(6), 0.50, 0.52, 0.075, 0.30),
            slab(r, ball, rb * 1.08, side * j(90), j(14), 0.76, 0.68, 0.10, 0.40, roll=side * 6),
            slab(r, hump, rh * 1.08, side * j(166), j(6), 0.78, 0.74, 0.10, 0.36, roll=-side * 10),
            slab(r, ball, rb * 1.18, side * j(80), j(54), 0.84, 0.72, 0.12, 0.30, roll=-side * 10),
            slab(r, hump, rh * 1.18, side * j(150), j(44), 0.80, 0.80, 0.12, 0.30, roll=side * 14),
            slab(r, hump, rh * 1.16, side * j(58), j(64), 0.66, 0.58, 0.11, 0.18, roll=side * 26),
        ]
        # and some that have been pushed up on end behind the head, like ice along a shore
        back = hump + np.array([0, -0.16, 0.30])
        g += [slab(r, back, rh * 0.8, side * 150, 4, 0.62, 0.86, 0.11, -0.10, roll=-side * 14), slab(r, back + np.array([side * 0.22, 0.02, -0.06]), rh * 0.8, side * 128, 2, 0.50, 0.66, 0.10, -0.05, roll=side * 18)]
        g += [shard(r, ball, rb, side * 118, 46, 0.30, 0.17, lean=(side * 0.3, -0.35, 0.35))]
        out[name] = ("Chest", g)
    return out


def main(kind="crust", give=lambda joints, pieces: plates(joints), on_="crusted_miller", what="Written by assets/people/crust.py. Where each lot of a Crusted's plates sits, from the bone it rides on.", views=None, tints={}, soft=(), px=1024, who=None, place=None, marks={}):
    a = [x for x in sys.argv[1:] if not x.startswith("--")] or [on_]
    look = {} if who else dict(LOOKS[a[0]])
    os.makedirs(PROPS, exist_ok=True)
    build.clear()
    pieces, joints = who() if who else build.person(look)
    if "--dress" in sys.argv or "--nopreview" not in sys.argv:
        if look.get("growth"):
            build.growth(pieces, joints, look["growth"], look["seed"] * 17)
    bones = build.skeleton(False)
    names = list(pieces[0].w)
    made = {}
    for name, (bone, lots) in give(joints, pieces).items():
        v, f, n = [], [], 0
        for pv, pf in lots:
            v.append(pv)
            f += [[(int(i) + n, -1) for i in t] for t in pf]
            n += len(pv)
        v = np.concatenate(v)
        made[name] = (bone, Piece(name, v, f, np.zeros((0, 2)), {b: np.zeros(len(v)) for b in names}, 900, *tints.get(name, ("growth", None, (0.52, 0.47, 0.375), {}))))
    objs = [(build.to_object(p, bones), p) for _, p in made.values()]
    for o, p in objs:
        if p.opts.get("tris"):
            build.thin(o, p.opts["tris"])
    look.update(seed=9, dirt=0.35, chalk=0.55, lichen=0.55, mud=-9, blood_at=[])
    build.unwrap(objs, look)
    img = bpy.data.images.new(kind, px, px)
    for o, p in objs:
        o.data.materials.clear()
        o.data.materials.append(build.shade(p, look, img))
        o.data.uv_layers["new"].active_render = True
        for q in o.data.polygons:
            q.use_smooth = o.name in soft
    build.select(*[o for o, _ in objs])
    s = bpy.context.scene
    s.cycles.samples = 24
    s.render.bake.margin = 6
    bpy.ops.object.bake(type="EMIT")
    img.filepath_raw = f"{build.OUT}/{kind}_tex.png"
    img.file_format = "PNG"
    img.save()
    mat = bpy.data.materials.new(kind)
    mat.use_nodes = True
    bs = mat.node_tree.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = 0.9
    t = mat.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    mat.node_tree.links.new(t.outputs[0], bs.inputs["Base Color"])
    for o, _ in objs:
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.data.uv_layers.remove(o.data.uv_layers["old"])
        for g_ in list(o.vertex_groups):
            o.vertex_groups.remove(g_)
    # (one piece can be made of several things: "bell:stone" goes in with "bell")
    whole = {}
    for o, _ in objs:
        whole.setdefault(o.name.split(":")[0], []).append(o)
    bones_ = {n.split(":")[0]: b for n, (b, _) in made.items()}
    for name, lot in whole.items():
        if len(lot) > 1:
            build.select(*lot)
            bpy.ops.object.join()
        lot[0].name = name
        lot[0].data.name = name
    objs = [(lot[0], None) for lot in whole.values()]
    if place:  # (made where it's easiest to make it, and then put where it goes)
        for o, _ in objs:
            o.data.transform(place)
    # where they sit, from the bone they ride on
    rest = json.load(open(f"{build.OUT}/{a[0]}.json"))["bones"]
    lines = []
    from mathutils import Matrix, Vector
    def sits(name, bone, mid, size):
        c = rest[bone]["cf"]
        R = np.array(c[3:]).reshape(3, 3)
        p = np.array([mid[0], mid[2], -mid[1]]) - np.array(c[:3])
        cf = ", ".join(("%.4f" % x).rstrip("0").rstrip(".") for x in (*(R.T @ p), *R.T.reshape(-1)))
        lines.append(f'\t{name} = {{ bone = "{bone}", at = CFrame.new({cf}), size = Vector3.new({", ".join("%.3f" % x for x in size)}) }},')
    for name, (bone, at) in marks.items():
        sits(name, bone, place @ Vector(at) if place else Vector(at), (0, 0, 0))
    for o, _ in objs:
        bone = bones_[o.name]
        co = np.array([v.co[:] for v in o.data.vertices])
        lo, hi = co.min(0), co.max(0)
        mid = (lo + hi) / 2
        size = (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1])
        sits(o.name, bone, mid, size)
        tris = sum(len(q.vertices) - 2 for q in o.data.polygons)
        print("PLATE", o.name, bone, tris, "triangles", size)
    with open(os.path.join(HERE, "..", "..", "src", "shared", kind.capitalize() + ".luau"), "w") as f:
        f.write("--!strict\n-- " + what + "\n"
                "export type Plate = { bone: string, at: CFrame, size: Vector3 }\n\nreturn {\n" + "\n".join(lines) + "\n} :: { [string]: Plate }\n")
    turn = Matrix.Rotation(math.pi, 4, "Z")
    for o, _ in objs:
        o.data.transform(turn)
    build.select(*[o for o, _ in objs])
    bpy.ops.export_scene.gltf(filepath=f"{PROPS}/{kind}.glb", export_format="GLB", use_selection=True, export_yup=True, export_image_format="JPEG", export_jpeg_quality=92, export_normals=True)
    for o, _ in objs:
        o.data.transform(turn.inverted())
    if "--nopreview" not in sys.argv:
        skin = f"{build.OUT}/{a[0]}.glb"
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=skin)
        for o in set(bpy.data.objects) - before:
            if o.type == "ARMATURE":
                o.rotation_mode = "XYZ"
                o.rotation_euler = (0, 0, math.pi)
                for b, (ax, ay, az) in {}.items():
                    pass
        bpy.context.view_layer.update()
        build.preview(f"{build.OUT}/{kind}.png", look, (520, 640), views or [((0.6, 12.5, 3.6), (0, 0, 3.1), 62), ((9.4, 7.5, 4.2), (0, 0, 3.3), 62), ((-1.6, 4.4, 5.3), (0, 0, 5.1), 58), ((-4.4, -5.4, 6.0), (0, 0, 4.8), 58)])


if __name__ == "__main__":
    main()
