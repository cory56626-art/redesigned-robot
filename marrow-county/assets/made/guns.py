"""Guns, cartridges and the boxes they came in, drawn in millimetres.

  guns.py NAME [NAME ...] | --all      writes build/props/NAME.glb, .png and .json, the same as props.py

f runs along the barrel, u up, r to the right, from the middle of the right hand's grip. One mm is 1.1/300 of a stud: a
tenth over life size, so that it reads on a phone. Moving parts are models of their own, and build/props/guns.json says
where the middle of each one is from the grip, for src/shared/Guns.luau.
"""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "props"))
import props

MM = 1.1 / 300
TEX = os.path.join(os.environ.get("MARROW_SRC", ""), "tex")
PART = []  # what's been made for the one in hand


# ------------------------------------------------------------------ surfaces

def nodes(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree, m.node_tree.links.new


def math_(nt, op, a, b=None, clamp=False):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation, n.use_clamp = op, clamp
    for i, x in enumerate((a, b)):
        if x is None:
            continue
        if isinstance(x, (int, float)):
            n.inputs[i].default_value = x
        else:
            nt.links.new(x, n.inputs[i])
    return n.outputs[0]


def ramp(nt, x, lo, hi, a=0.0, b=1.0):
    n = nt.nodes.new("ShaderNodeMapRange")
    n.clamp = True
    for i, v in ((1, lo), (2, hi), (3, a), (4, b)):
        n.inputs[i].default_value = v
    nt.links.new(x, n.inputs[0])
    return n.outputs[0]


def noise(nt, scale, detail=6, stretch=(1, 1, 1), at=0.0):
    g = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = stretch
    mp.inputs["Location"].default_value = (at, at * 1.7, -at)
    nt.links.new(g.outputs["Position"], mp.inputs[0])
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value, n.inputs["Detail"].default_value = scale, detail
    nt.links.new(mp.outputs[0], n.inputs["Vector"])
    return n.outputs[0]


def mix(nt, k, a, b):
    n = nt.nodes.new("ShaderNodeMix")
    n.data_type = "RGBA"
    nt.links.new(k, n.inputs[0])
    for i, x in ((6, a), (7, b)):
        if isinstance(x, tuple):
            n.inputs[i].default_value = (*x, 1)
        else:
            nt.links.new(x, n.inputs[i])
    return n.outputs[2]


def scaled(nt, col, k):
    n = nt.nodes.new("ShaderNodeVectorMath")
    n.operation = "SCALE"
    nt.links.new(col, n.inputs[0])
    nt.links.new(k, n.inputs["Scale"])
    return n.outputs[0]


def edges(nt, mm):
    """1 where a corner's been rubbed, 0 in the middle of a face"""
    b = nt.nodes.new("ShaderNodeBevel")
    b.samples = 8
    b.inputs["Radius"].default_value = mm * MM
    g = nt.nodes.new("ShaderNodeNewGeometry")
    d = nt.nodes.new("ShaderNodeVectorMath")
    d.operation = "DOT_PRODUCT"
    nt.links.new(b.outputs[0], d.inputs[0])
    nt.links.new(g.outputs["True Normal"], d.inputs[1])
    return ramp(nt, d.outputs["Value"], 0.995, 0.86)


def sky(nt, lo, hi):
    """What a hard surface has of the sky in it: tops lighter than undersides"""
    g = nt.nodes.new("ShaderNodeNewGeometry")
    s = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(g.outputs["Normal"], s.inputs[0])
    return ramp(nt, s.outputs[2], -1, 1, lo, hi)


def metal(name, base, bright, rust=0.0, worn=1.0, light=(0.72, 1.3)):
    m, nt, L = nodes(name)
    n1, n2 = noise(nt, 3.2, at=2), noise(nt, 26, at=5)
    col = scaled(nt, mix(nt, ramp(nt, n1, 0.35, 0.7), tuple(x * 0.82 for x in base), tuple(x * 1.2 for x in base)), sky(nt, *light))
    rub = math_(nt, "MULTIPLY", edges(nt, 1.6), ramp(nt, math_(nt, "ADD", n1, math_(nt, "MULTIPLY", n2, 0.35)), 0.42, 0.72, 0.25, 1.0))
    col = mix(nt, math_(nt, "MULTIPLY", rub, worn, True), col, bright)
    if rust > 0:
        n3 = noise(nt, 9, 10, at=9)
        k = ramp(nt, math_(nt, "ADD", n3, math_(nt, "MULTIPLY", n2, 0.4)), 0.86 - 0.2 * rust, 0.98 - 0.2 * rust, 0, 0.9)
        r = mix(nt, ramp(nt, n2, 0.4, 0.62), (0.105, 0.05, 0.03), (0.24, 0.115, 0.055))
        col = mix(nt, k, col, r)
    L(col, nt.nodes["Principled BSDF"].inputs["Base Color"])
    return m


def wood(name, picture, tint, mm=150, along=(1, 0, 0), dirt=0.35, light=(0.86, 1.14)):
    m, nt, L = nodes(name)
    g = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    k = 1 / (mm * MM)
    mp.inputs["Scale"].default_value = (k, k, k)
    if along[0]:
        mp.inputs["Rotation"].default_value = (0, 0, math.pi / 2)  # (the grain runs along the picture's own x)
    L(g.outputs["Position"], mp.inputs[0])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.join(TEX, picture))
    t.projection, t.projection_blend = "BOX", 0.3
    L(mp.outputs[0], t.inputs["Vector"])
    v = nt.nodes.new("ShaderNodeVectorMath")
    v.operation = "MULTIPLY"
    L(t.outputs[0], v.inputs[0])
    v.inputs[1].default_value = tint
    col = scaled(nt, v.outputs[0], sky(nt, *light))
    grime = ramp(nt, noise(nt, 4, 8, at=3), 0.4, 0.68, 1 - dirt, 1.08)
    col = scaled(nt, col, grime)
    rub = math_(nt, "MULTIPLY", edges(nt, 3.0), ramp(nt, noise(nt, 8, at=1), 0.4, 0.62, 0, 0.55))
    col = mix(nt, rub, col, tuple(min(1, x * 0.36) for x in tint))
    L(col, nt.nodes["Principled BSDF"].inputs["Base Color"])
    return m


def plain(name, c, dirt=0.25, light=(0.85, 1.12)):
    m, nt, L = nodes(name)
    rgb = nt.nodes.new("ShaderNodeRGB")
    rgb.outputs[0].default_value = (*c, 1)
    col = scaled(nt, scaled(nt, rgb.outputs[0], ramp(nt, noise(nt, 14, 8, at=4), 0.38, 0.66, 1 - dirt, 1.05)), sky(nt, *light))
    L(col, nt.nodes["Principled BSDF"].inputs["Base Color"])
    return m


KINDS = {
    "blue": lambda: metal("blue", (0.115, 0.12, 0.135), (0.43, 0.42, 0.4), 0.25),
    "park": lambda: metal("park", (0.135, 0.138, 0.135), (0.4, 0.39, 0.37), 0.45),
    "bright": lambda: metal("bright", (0.36, 0.355, 0.345), (0.58, 0.57, 0.55), 0.15),
    "dark": lambda: plain("dark", (0.018, 0.018, 0.02), 0.2),
    "brass": lambda: metal("brass", (0.46, 0.32, 0.13), (0.66, 0.5, 0.24), 0, 0.7),
    "lead": lambda: metal("lead", (0.25, 0.245, 0.24), (0.4, 0.39, 0.38), 0, 0.6),
    "copper": lambda: metal("copper", (0.4, 0.2, 0.11), (0.6, 0.36, 0.22), 0, 0.6),
    "hull": lambda: plain("hull", (0.43, 0.075, 0.055), 0.3),
    "rubber": lambda: plain("rubber", (0.055, 0.045, 0.042), 0.35),
    "paint": lambda: plain("paint", (0.86, 0.86, 0.74), 0.12, (0.95, 1.05)),
    "walnut": lambda: wood("walnut", "american_walnut_veneer.jpg", (1.02, 0.74, 0.56), 130, (0, 0, 1)),
    "stock": lambda: wood("stock", "natural_walnut_veneer.jpg", (0.92, 0.66, 0.48), 330),
    "plank": lambda: wood("plank", "stained_pine.jpg", (1.0, 0.86, 0.68), 260, (1, 0, 0), 0.45),
    "pipe": lambda: metal("pipe", (0.2, 0.19, 0.175), (0.42, 0.4, 0.37), 0.85),
    "wire": lambda: metal("wire", (0.3, 0.29, 0.27), (0.5, 0.48, 0.45), 0.5),
    "orange": lambda: plain("orange", (0.74, 0.17, 0.035), 0.3),
    "yellow": lambda: plain("yellow", (0.6, 0.38, 0.05), 0.38),
}


def surface(kind):
    return bpy.data.materials.get(kind) or KINDS[kind]()


# ------------------------------------------------------------------ solids

def solid(v, f, kind, bevel=0.0, seg=2, angle=32):
    """v in (r, f, u) millimetres, which is Blender's own x, y, z"""
    me = bpy.data.meshes.new("part")
    me.from_pydata([tuple(float(x) for x in p) for p in v], [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("part", me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(surface(kind))
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, seg, "ANGLE", math.radians(angle)
        b.use_clamp_overlap = True
        settle(o)
    PART.append(o)
    return o


def settle(o):
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def prism(outline, r0, r1, kind, bevel=0.0, seg=2):
    """A side view with a thickness: outline in (f, u)"""
    n = len(outline)
    v = [(r0, f, u) for f, u in outline] + [(r1, f, u) for f, u in outline]
    return solid(v, [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], kind, bevel, seg)


def turned(prof, u, kind, sides=24, r=0.0, bevel=0.0, squash=1.0):
    """Something off a lathe, its axis along the barrel: prof in (radius, f)"""
    v = [(r + math.cos(a) * q, f, u + math.sin(a) * q * squash) for q, f in prof for a in (2 * math.pi * k / sides for k in range(sides))]
    n = len(prof)
    g = [[k * sides + s, k * sides + (s + 1) % sides, (k + 1) * sides + (s + 1) % sides, (k + 1) * sides + s] for k in range(n - 1) for s in range(sides)]
    if prof[0][0] > 0.01:
        g.append(list(range(sides)))
    if prof[-1][0] > 0.01:
        g.append(list(range((n - 1) * sides, n * sides)))
    o = solid(v, g, kind, bevel)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    return o


def bored(prof, u, kind, hole, deep, sides=24, r=0.0):
    """The same, open at the front end, and dark down the hole"""
    f = prof[-1][1]
    turned(prof + [(hole, f)], u, kind, sides, r).data.polygons  # (the end face runs in to the lip of it)
    o = PART[-1]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for q in [q for q in bm.faces if all(abs(x.co.y - f) < 0.01 and math.hypot(x.co.x - r, x.co.z - u) < hole + 0.05 for x in q.verts)]:
        bm.faces.remove(q)
    bm.to_mesh(o.data)
    bm.free()
    v = [(r + math.cos(a) * hole, y, u + math.sin(a) * hole) for y in (f, f - deep) for a in (2 * math.pi * k / sides for k in range(sides))]
    d = solid(v, [[s, (s + 1) % sides, sides + (s + 1) % sides, sides + s] for s in range(sides)] + [list(range(sides, 2 * sides))], "dark")
    d.data.flip_normals()
    inward(d, (r, f - deep / 2, u))


def inward(o, mid):
    """Seen from inside"""
    m = Vector(mid)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.normal_update()
    for q in bm.faces:
        if q.normal.dot(q.calc_center_median() - m) > 0:
            q.normal_flip()
    bm.to_mesh(o.data)
    bm.free()


def band(path, thick, r0, r1, kind, bevel=0.6, closed=False):
    """A strip bent along a path in (f, u), thick to either side of it"""
    P = np.array(path, float)
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    if not closed:
        T[0], T[-1] = P[1] - P[0], P[-1] - P[-2]
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    N = np.stack([-T[:, 1], T[:, 0]], 1) * (np.broadcast_to(thick, len(P))[:, None] / 2)
    a, b = P + N, P - N
    v = [(r, *q) for r, s in ((r0, a), (r1, a), (r1, b), (r0, b)) for q in s]
    n = len(P)
    g = []
    for k in range(n if closed else n - 1):
        j = (k + 1) % n
        for s in range(4):
            t = (s + 1) % 4
            g.append([s * n + k, s * n + j, t * n + j, t * n + k])
    if not closed:
        g += [[0, n, 2 * n, 3 * n], [n - 1, 2 * n - 1, 3 * n - 1, 4 * n - 1]]
    return solid(v, g, kind, bevel)


def loft(rings, kind, caps=True, smooth=0):
    n = len(rings[0])
    v = [p for q in rings for p in q]
    g = [[k * n + s, k * n + (s + 1) % n, (k + 1) * n + (s + 1) % n, (k + 1) * n + s] for k in range(len(rings) - 1) for s in range(n)]
    if caps:
        g += [list(range(n)), list(range((len(rings) - 1) * n, len(rings) * n))]
    return solid(v, g, kind)


def oval(f, lo, hi, half, sides=20, square=2.4, lean=0.0, egg=0.0):
    """A slice through a stock at f, between two heights: square 2 is an ellipse, more is boxier; lean tips the slice; egg
    makes the top of it narrower"""
    out = []
    for k in range(sides):
        a = 2 * math.pi * k / sides
        c, s = math.cos(a), math.sin(a)
        x, y = abs(c) ** (2 / square) * np.sign(c), abs(s) ** (2 / square) * np.sign(s)
        u = (lo + hi) / 2 + (hi - lo) / 2 * y
        out.append((half * x * (1 - egg * y), f + lean * y, u))
    return out


def cut(o, others, op="DIFFERENCE"):
    for x in others:
        b = o.modifiers.new("cut", "BOOLEAN")
        b.operation, b.object, b.solver = op, x, "EXACT"
        settle(o)
        PART.remove(x)
        bpy.data.objects.remove(x)
    return o


def ball(r, f, u, q, kind, sides=10):
    prof = [(q * math.sin(a), f - q * math.cos(a)) for a in np.linspace(0, math.pi, 7)]
    prof[0], prof[-1] = (0.0, f - q), (0.0, f + q)
    return turned(prof, u, kind, sides, r)


def screw(r, f, u, q, kind="bright", slot=0.5):
    """A screw head on the side of something, r being how far out its face is, either way"""
    s = 1 if r > 0 else -1
    a = [2 * math.pi * k / 12 for k in range(12)]
    v = [(r - s * 1.5, f + math.cos(t) * q, u + math.sin(t) * q) for t in a] + [(r, f + math.cos(t) * q * 0.86, u + math.sin(t) * q * 0.86) for t in a]
    solid(v, [[i, (i + 1) % 12, 12 + (i + 1) % 12, 12 + i] for i in range(12)] + [list(range(12, 24))], kind)
    c, d = math.cos(slot), math.sin(slot)
    w, h = q * 0.8, q * 0.16
    solid([(r + s * 0.05, f + x * w * c - y * h * d, u + x * w * d + y * h * c) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [[0, 1, 2, 3]], "dark")
    facing(PART[-1], s)


def facing(o, s):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.normal_update()
    for q in bm.faces:
        if q.normal.x * s < 0:
            q.normal_flip()
    bm.to_mesh(o.data)
    bm.free()


# ------------------------------------------------------------------ the revolver: a deputy's .38, holster-worn, four inches of barrel

B = 37.5  # the face the cartridges sit against
AXLE, BORE = 50.0, 62.0


def b(pts):
    return [(f + B, u) for f, u in pts]


def gun38_frame():
    W = 7.4
    # the bridge over the cylinder, with a notch at the back of it to look through
    prism(b([(-13, 66), (-9, 73.6), (-3, 74.6), (50, 74.6), (56, 72.5), (56, 67.5), (-2, 67.5)]), -6.4, 6.4, "blue", 1.0)
    for s in (-1, 1):
        prism(b([(-9.5, 73), (-9.5, 77.6), (-3.5, 77.6), (1, 74)]), *sorted((s * 1.9, s * 5.6)), "blue", 0.4)
    # in front of it: what the barrel screws into, and down to the guard
    prism(b([(41.5, 74.4), (56, 73), (58.5, 66), (58.5, 44), (55, 31), (47, 22), (41.5, 22)]), -W, W, "blue", 2.2)
    # under it, back to the lockwork
    prism(b([(-24, 40), (-10, 31), (42, 30.6), (50, 27), (44, 20.5), (-12, 20.5), (-26, 24)]), -W, W, "blue", 1.2)
    turned([(7, B - 17), (13.5, B - 15.2), (17.4, B - 11), (18.5, B - 6), (18.5, B - 0.6), (17.9, B)], AXLE, "blue", 30)
    # the lockwork, and the hump the web of your thumb goes under
    prism(b([(-6, 68), (-8.5, 70.5), (-15, 68.5), (-22, 64), (-31, 60), (-40, 55), (-46.5, 48.5), (-46.5, 42.5), (-42, 37), (-40, 22), (-12, 14), (-8, 24)]), -W, W, "blue", 1.8)
    # the grip frame, bare metal front and back
    prism(b([(-44, 38), (-46, 28), (-49, 14), (-54.5, -6), (-62, -28), (-69, -46), (-68, -50), (-38, -58.5), (-33.5, -55), (-31, -38), (-27, -20), (-22, -6), (-15.5, 6), (-11, 18), (-20, 40)]), -6, 6, "blue", 1.6)
    # and the wood either side of it
    for s in (-1, 1):
        outline = [(-39, 33), (-43.5, 27), (-46.8, 13), (-52.4, -7), (-60, -28.5), (-66, -45), (-64.5, -47.5), (-39.5, -54.6), (-35.5, -51.5), (-33, -37), (-29, -19), (-24, -5), (-19, 6), (-19.5, 14), (-23, 26), (-31, 35)]
        rings = []
        for q, out in ((1.0, 5.4), (0.985, 9.6), (0.93, 12.6), (0.8, 14.6), (0.55, 15.4)):
            c = np.array([-41.5, -10.0])
            rings.append([(s * (out + 0.022 * max(0, -8 - u)), f + B, u) for f, u in ((c + (np.array(p) - c) * q) for p in outline)])
        loft(rings, "walnut")
        screw(s * 15.4, B - 47, -14, 3.4, "bright", 0.9 * s)
        turned([(4.6, 0), (4.2, 0.8)], 0, "brass", 14)
        lay(PART[-1], s, 12.4, B - 32, 24)
    # guard and trigger
    ring = [(41, 21), (42.5, 12), (40, 1), (32, -7.5), (20, -11), (6, -10.5), (-5, -6), (-12, 2), (-16, 12)]
    band(b(ring), 3.4, -4.3, 4.3, "blue", 0.9)
    band(b([(10, 24), (6, 17), (4, 9), (5.6, 1.5), (9.5, -4)]), (6.5, 6, 5, 4.2, 2.6), -3.6, 3.6, "bright", 1.0)
    # the barrel, a ramp with somebody's dab of paint on it, and the lug that holds the front of the rod
    bored([(9.6, B + 41), (9.4, B + 58), (8.8, B + 66), (8.2, B + 141), (7.6, B + 143.4), (6.4, B + 144)], BORE, "blue", 4.7, 22, 26)
    prism(b([(108, 69), (142, 69), (142, 74.5), (139.5, 78.2), (136, 78.2), (114, 71.2)]), -1.9, 1.9, "blue", 0.35)
    prism(b([(127, 75.6), (136, 78.45), (138.6, 78.45), (138.6, 77.4), (127, 74.6)]), -1.95, 1.95, "paint")
    prism(b([(90, 56), (103, 56), (102, 47), (99, 44.5), (92, 44.5), (90, 47)]), -4, 4, "blue", 1.2)
    # the catch, and three screws
    prism(b([(-24, 50.5), (-16, 57.5), (-11, 57), (-9, 52), (-15, 48)]), -11, -7, "blue", 1.0)
    for f, u in ((-33, 44), (-1, 25.5), (36, 25.5)):
        screw(7.55, B + f, u, 2.8, "bright", f)


def lay(o, s, r, f, u):
    """Turns something off the lathe so that it faces sideways, and puts it on the side of the gun"""
    for v in o.data.vertices:
        x, y, z = v.co
        v.co = (s * (r + y), f + x, u + z)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()


def gun38_cyl():
    """The cylinder on its crane, with the rod that throws the empties"""
    o = turned([(17.2, B + 0.6), (18.4, B + 1.8), (18.4, B + 38.4), (17.4, B + 40.2)], AXLE, "blue", 48)
    tools = []
    for k in range(6):
        a = math.pi / 2 + k * math.pi / 3
        tools.append(turned([(4.95, B - 2), (4.95, B + 44)], AXLE + 12 * math.sin(a), "dark", 14, 12 * math.cos(a)))
        a += math.pi / 6
        tools.append(turned([(0.0, B + 13), (3.5, B + 14.5), (5.6, B + 18.5), (6.2, B + 24), (6.2, B + 44)], AXLE + 21.4 * math.sin(a), "blue", 14, 21.4 * math.cos(a)))
        notch = turned([(1.6, B + 4), (1.6, B + 9)], AXLE + 18.6 * math.sin(a), "dark", 6, 18.6 * math.cos(a))
        tools.append(notch)
    cut(o, tools)
    turned([(2.6, B - 0.4), (7.4, B + 0.2), (7.4, B + 1.2)], AXLE, "bright", 12)
    turned([(2.7, B + 40), (2.7, B + 80), (3.5, B + 81), (3.5, B + 89), (2.4, B + 90)], AXLE, "bright", 12)
    turned([(7.6, B + 40.6), (7.6, B + 46), (4.5, B + 48.5)], AXLE, "blue", 18)


def gun38_arm():
    """What it swings out on, which doesn't go round with it"""
    prism(b([(40.8, 55), (46, 55), (46, 28), (40.8, 28)]), -4.6, 4.6, "blue", 1.2)


def gun38_ham():
    prism(b([(-22, 44), (-8.5, 48), (-7.6, 66), (-9.5, 70), (-15, 71.5), (-21, 74.5), (-28, 80.5), (-32.5, 81.5), (-32, 78), (-25.5, 71), (-22.5, 64), (-24.5, 54)]), -3.3, 3.3, "bright", 0.7)
    prism(b([(-21.5, 75.4), (-28, 81), (-32.8, 82), (-32.4, 79.6), (-27.4, 76)]), -4.6, 4.6, "bright", 0.8)


def gun38():
    gun38_frame()
    gun38_cyl()
    gun38_arm()
    gun38_ham()


# ------------------------------------------------------------------ the pump gun: a farm twelve-bore cut down to go in a truck

TUBE, TWELVE = 21.0, 48.0


def gun12_frame():
    W = 17.5
    prism([(26, 62.5), (20, 57), (14, 44), (12, 24), (20, 13), (46, 9.5), (246, 9.5), (246, 60), (238, 63.5), (60, 63.5)], -W, W, "park", 3.0, 3)
    # where they go in, underneath, and where they come out
    prism([(126, 9.3), (218, 9.3), (218, 9.1), (126, 9.1)], -11, 11, "dark")
    prism([(120, 36), (198, 36), (198, 53), (120, 53)], W - 1, W + 0.15, "dark")
    # the plate the trigger hangs from, the guard, the trigger, the safety
    prism([(30, 11), (112, 11), (108, 5.5), (36, 5.5)], -8.5, 8.5, "park", 1.4)
    band([(104, 8), (106, -4), (100, -15), (86, -21), (66, -21.5), (48, -17), (38, -7), (34, 8)], 3.6, -6, 6, "park", 1.0)
    band([(68, 9), (63, 1), (61.5, -6), (64, -13)], (7, 6, 4.6, 3), -4, 4, "bright", 1.0)
    prism([(34, 62), (50, 63.6), (50, 66.4), (36, 65)], -4, 4, "bright", 0.8)
    for f, u in ((52, 27), (92, 27)):
        screw(W + 0.1, f, u, 3.6, "bright", f)
        screw(-W - 0.1, f, u, 3.6, "bright", f)
    # barrel, bead, tube, cap, and the ring that ties the one to the other
    bored([(15, 246), (14.2, 262), (12.4, 290), (11.4, 360), (11.2, 705), (10.6, 707)], TWELVE, "park", 9.2, 40, 28)
    turned([(2.2, 0), (2.2, 5.4)], 0, "brass", 10)
    upright(PART[-1], 0, 700, TWELVE + 10.6)
    ball(0, 700, TWELVE + 17, 2.9, "brass")
    turned([(12.6, 246), (12.6, 578)], TUBE, "park", 24)
    turned([(13, 576), (14.6, 577), (14.6, 588), (12, 598), (5, 600), (4, 604), (0, 604)], TUBE, "park", 20)
    prism([(548, 58), (566, 58), (566, 20), (548, 20)], -5.5, 5.5, "park", 1.5)
    turned([(14.4, 548), (14.4, 566)], TUBE, "park", 24, bevel=0.8)
    turned([(13.2, 548), (13.2, 566)], TWELVE, "park", 24, bevel=0.8)
    # the stock: round at the wrist, deep at the shoulder, and a pad with the maker's lines worn off it
    S = [(30, 11, 60, 16.5, 3.6), (12, 5, 56, 16.6, 3.0), (-8, -7, 47, 16.2, 2.5), (-30, -20, 38, 16.4, 2.3), (-60, -33, 34.5, 17.6, 2.3), (-100, -47, 34.5, 19, 2.4), (-160, -63, 33, 20.5, 2.5), (-230, -80, 29.5, 21.8, 2.6), (-278, -90, 26, 22, 2.7)]
    loft([oval(f, lo, hi, w, 24, q, 0, 0.12) for f, lo, hi, w, q in S], "stock")
    loft([oval(f, lo, hi, w, 24, 2.7, 0, 0.12) for f, lo, hi, w in ((-277.5, -90, 26, 22), (-281, -90, 26, 22))], "bright")
    loft([oval(f, lo, hi, w, 24, 2.7, 0, 0.12) for f, lo, hi, w in ((-280.6, -90.5, 26, 22.2), (-298, -91.5, 24.5, 21.6), (-303, -89, 21, 19.5))], "rubber")


def upright(o, r, f, u):
    for v in o.data.vertices:
        x, y, z = v.co
        v.co = (r + x, f + z, u + y)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()


def gun12_pump():
    """The part you work: ribbed wood on a sleeve, with two bars running back into the receiver"""
    prof, f = [(16.5, 332)], 332
    prof += [(19.5, 334), (21.4, 340)]
    for k in range(15):
        f = 344 + k * 9.6
        prof += [(21.6, f), (21.6, f + 4.6), (19.4, f + 6.2), (19.4, f + 8.0)]
    prof += [(21.4, 490), (19.8, 497), (16.5, 500)]
    o = turned(prof, TUBE + 1.5, "stock", 22, squash=1.04)
    turned([(15.2, 322), (15.2, 508)], TUBE, "park", 22)
    for s in (-1, 1):
        prism([(150, 21), (336, 21), (336, 28), (150, 28)], *sorted((s * 14.6, s * 17)), "park", 0.5)


def gun12_bolt():
    prism([(122, 37), (194, 37), (194, 50), (188, 52), (122, 52)], 8, 16.9, "bright", 1.6)
    prism([(176, 40), (190, 42), (190, 47), (176, 49)], 16, 18.4, "bright", 0.8)


def gun12():
    gun12_frame()
    gun12_pump()
    gun12_bolt()


# ------------------------------------------------------------------ what goes in them. Each points forward, from its base

def round38():
    turned([(5.5, 0), (5.6, 0.3), (5.6, 1.2), (4.5, 1.6), (4.5, 2.2), (4.82, 2.8), (4.82, 29)], 0, "brass", 14)
    turned([(2.4, -0.05), (2.3, 0.2)], 0, "copper", 10)
    turned([(4.6, 28.6), (4.5, 32), (4.0, 35), (3.0, 37.6), (1.6, 39), (0, 39.4)], 0, "lead", 14)


def case38():
    bored([(5.5, 0), (5.6, 0.3), (5.6, 1.2), (4.5, 1.6), (4.5, 2.2), (4.82, 2.8), (4.82, 29), (4.6, 29.2)], 0, "brass", 4.4, 24, 14)
    turned([(2.4, -0.05), (2.3, 0.2)], 0, "copper", 10)


def shell12():
    turned([(10.6, 0), (11.1, 0.4), (11.1, 1.8), (10.2, 2.2), (10.2, 15), (10.05, 15.4)], 0, "brass", 18)
    turned([(3.2, -0.05), (3, 0.2)], 0, "copper", 10)
    turned([(10.0, 15), (10.0, 59), (9.2, 61.2), (7.4, 61.8), (6.2, 60), (2, 58.4), (0, 58.2)], 0, "hull", 18)


def round762():
    turned([(6.9, 0), (7.2, 0.3), (7.2, 1.4), (5.6, 1.9), (5.6, 3.0), (6.2, 3.8), (5.8, 38), (4.3, 43.6), (4.25, 53.5)], 0, "brass", 14)
    turned([(2.8, -0.05), (2.7, 0.2)], 0, "copper", 10)
    turned([(3.95, 53.2), (3.9, 60), (3.3, 68), (2.1, 74), (0.7, 77), (0, 77.2)], 0, "copper", 14)


def case762():
    bored([(6.9, 0), (7.2, 0.3), (7.2, 1.4), (5.6, 1.9), (5.6, 3.0), (6.2, 3.8), (5.8, 38), (4.3, 43.6), (4.25, 53.5)], 0, "brass", 3.9, 30, 14)
    turned([(2.8, -0.05), (2.7, 0.2)], 0, "copper", 10)


# ------------------------------------------------------------------ and the boxes they came in

def label(w, h, ground, lines, band=None, dpi=6):
    """One printed face, in millimetres. lines: (text, height, how far down, colour)"""
    from PIL import Image, ImageDraw, ImageFont
    im = Image.new("RGB", (int(w * dpi), int(h * dpi)), ground)
    d = ImageDraw.Draw(im)
    if band:
        a, z, c = band
        d.rectangle((0, a * h * dpi, w * dpi, z * h * dpi), fill=c)
    for text, tall, down, c in lines:
        f = ImageFont.load_default(int(tall * dpi * 1.3))
        x0, y0, x1, y1 = d.textbbox((0, 0), text, font=f)
        k = min(1, 0.9 * w * dpi / max(1, x1 - x0))
        if k < 1:
            f = ImageFont.load_default(int(tall * dpi * 1.3 * k))
            x0, y0, x1, y1 = d.textbbox((0, 0), text, font=f)
        d.text(((w * dpi - x1 - x0) / 2, down * h * dpi - (y0 + y1) / 2), text, font=f, fill=c)
    return im


def carton(w, h, deep, ground, top, front, side, open_=False):
    """A pasteboard box, w across, h high, deep from front to back, printed on every side but the bottom"""
    from PIL import Image
    faces = [label(w, deep, ground, *top), label(w, h, ground, *front), label(deep, h, ground, *side)]
    W, H = max(f.width for f in faces) + 8, sum(f.height + 8 for f in faces)
    atlas, spots, y = Image.new("RGB", (W, H), ground), [], 4
    for f in faces:
        atlas.paste(f, (4, y))
        spots.append((4 / W, 1 - (y + f.height) / H, f.width / W, f.height / H))
        y += f.height + 8
    path = os.path.join(props.OUT, "carton.png")
    atlas.save(path)
    x, z, q = w / 2, h, deep / 2
    v = [(-x, -q, 0), (x, -q, 0), (x, q, 0), (-x, q, 0), (-x, -q, z), (x, -q, z), (x, q, z), (-x, q, z)]
    # (r, f, u); each face from its own bottom left as you'd read it
    f = [([3, 2, 1, 0], 0), ([4, 5, 6, 7], 0), ([0, 1, 5, 4], 1), ([2, 3, 7, 6], 1), ([1, 2, 6, 5], 2), ([3, 0, 4, 7], 2)]
    me = bpy.data.meshes.new("part")
    me.from_pydata(v, [], [q for q, _ in f])
    uv = me.uv_layers.new(name="print")
    for p, (_, s) in zip(me.polygons, f):
        a, c, dx, dy = spots[s]
        for i, (i0, i1) in zip(p.loop_indices, ((0, 0), (1, 0), (1, 1), (0, 1))):
            uv.data[i].uv = (a + dx * i0, c + dy * i1)
    o = bpy.data.objects.new("part", me)
    bpy.context.scene.collection.objects.link(o)
    m, nt, L = nodes("print")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(path)
    col = scaled(nt, scaled(nt, t.outputs[0], ramp(nt, noise(nt, 7, 8, at=2), 0.36, 0.66, 0.62, 1.04)), sky(nt, 0.86, 1.1))
    rub = math_(nt, "MULTIPLY", edges(nt, 1.8), ramp(nt, noise(nt, 12, at=6), 0.35, 0.6, 0.1, 0.9))
    L(mix(nt, rub, col, (0.5, 0.42, 0.31)), nt.nodes["Principled BSDF"].inputs["Base Color"])
    me.materials.append(m)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments = 0.9, 1
    settle(o)
    PART.append(o)


def box38():
    red, cream, ink = (150, 32, 26), (222, 208, 168), (28, 26, 30)
    carton(82, 36, 56, cream, ([("VALLEY", 11, 0.2, red), (".38 SPECIAL", 15, 0.52, cream), ("158 GR. LEAD ROUND NOSE", 4, 0.72, cream), ("50 CENTER FIRE CARTRIDGES", 4, 0.89, ink)], (0.36, 0.8, red)),
           ([("VALLEY .38 SPECIAL", 10, 0.42, red), ("50 CARTRIDGES", 5, 0.76, ink)],), ([(".38", 17, 0.5, cream)], (0.14, 0.86, red)))


def box12():
    green, cream, ink = (42, 74, 50), (214, 206, 176), (24, 26, 24)
    carton(66, 66, 30, green, ([("12 GAUGE", 8, 0.5, cream)],), ([("NORTHLINE", 9, 0.16, cream), ("12", 25, 0.48, ink), ("GAUGE", 6, 0.7, ink), ("00 BUCK   5 SHELLS", 5, 0.89, cream)], (0.29, 0.78, cream)),
           ([("00", 13, 0.4, cream), ("BUCK", 7, 0.66, cream)],))


def box762():
    brown, ink = (164, 128, 84), (38, 30, 24)
    carton(78, 34, 62, brown, ([("7.62 x 54", 14, 0.34, ink), ("20 CARTRIDGES, BALL", 6, 0.62, ink), ("LOT 7 - 61", 5, 0.82, ink)],), ([("7.62 x 54", 11, 0.45, ink), ("SURPLUS", 5, 0.78, ink)],), ([("7.62", 12, 0.5, ink)],))


# ------------------------------------------------------------------ Harlan's rifle: Poly Haven's old army bolt-action, with a hunter's barrel

def rifle_bits(keep, cocked=False):
    """keep: which pieces of theirs. Their x runs to the muzzle, in metres; the wrist of the stock is at -0.36"""
    pid = "bolt_action_rifle_7_62"
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=props.fetch(pid))
    for o in [o for o in bpy.context.scene.objects if o not in before]:
        tag = o.name[len(pid):].strip("_").split(".")[0]
        if o.type != "MESH" or tag not in keep:
            bpy.data.objects.remove(o)
            continue
        m = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        for v in o.data.vertices:
            x, y, z = m @ v.co
            if tag == "":
                if x > 0.25:
                    x -= 0.2
                elif x > 0.12:
                    x = 0.12 + (x - 0.12) * 0.23
            v.co = (-y * 1000, (x + 0.36) * 1000, (z + 0.012) * 1000)
        o.data.update()
        PART.append(o)


def rifle_frame():
    rifle_bits(("", "trigger"))


def rifle_bolt():
    rifle_bits(("bolt_a",))


def rifle_cock():
    rifle_bits(("bolt_b",))


def rifle():
    rifle_bits(("", "trigger", "bolt_a", "bolt_b"))


# ------------------------------------------------------------------ small ones that nobody's deputy ever carried

def tilted(o, about, turn):
    """Turned in the side view, about (f, u), nose up"""
    c, d = math.cos(turn), math.sin(turn)
    for v in o.data.vertices:
        x, y, z = v.co
        y, z = y - about[0], z - about[1]
        v.co = (x, about[0] + y * c - z * d, about[1] + y * d + z * c)
    return o


GRIP = [(-17, 40), (-24, 34), (-27, 20), (-30, 4), (-36, -16), (-44, -38), (-47, -52), (-42, -58), (-16, -62), (-10, -58), (-7, -42), (-2, -22), (4, -4), (10, 12), (16, 24), (20, 40)]  # (what's made to fit the same hand)

# -------- a length of water pipe, a plank and a nail: somebody made this, and it might even work

HINGE = (62.0, 30.0)


def pipe38_frame():
    # one bit of plank, sawn to a shape with a saw that wasn't up to it
    side = [(-40, 40), (-30, 45), (-8, 46), (24, 38), (118, 34), (124, 28), (122, 16), (76, 12), (52, 13), (45, 23), (21, 24), (13, 13), (10, 0), (5, -18), (1, -40), (-3, -56), (-9, -61), (-38, -57), (-43, -50), (-40, -36), (-33, -14), (-29, 6), (-32, 22)]
    prism(side, -11, 11, "plank", 2.6, 2)
    # the cap that takes the kick, and the strap it's held down with
    turned([(0, -20), (8, -20), (12.5, -18.5), (13.6, -15), (13.6, 6), (12.4, 8), (10.5, 8.2)], 54, "pipe", 6, bevel=0.8)
    turned([(15, -8), (15, -1)], 54, "bright", 18, bevel=0.6)
    for s in (-1, 1):
        prism([(-9.5, 56), (0.5, 56), (2, 20), (-11, 20)], *sorted((s * 10.8, s * 13.0)), "pipe", 0.5)
        screw(s * 13.2, -4.6, 27, 3.6, "bright", 0.7 * s)
        turned([(5.2, 0), (5.2, 1.6), (3.0, 2.4)], 0, "pipe", 6)
        lay(PART[-1], s, 10.8, *HINGE)
    # the nail, on a bent bit of spring, and what lets it go
    turned([(1.7, -42), (1.7, -19)], 54, "bright", 8)
    turned([(4.2, -45), (4.4, -44), (4.4, -42.6), (1.7, -42)], 54, "bright", 10)
    band([(-38, 42), (-41, 50), (-38.5, 60), (-31, 62), (-29, 55)], 2.0, -3.4, 3.4, "pipe", 0.4)
    band([(24, 26), (19, 14), (17.5, 4), (21, -6)], (4.6, 4, 3.4, 2.4), -3.0, 3.0, "bright", 0.8)
    band([(54, 15), (51, -3), (41, -12), (24, -13), (6, -8)], 2.4, -3.2, 3.2, "pipe", 0.5)
    # fence wire round the front of it, a good few times, and twisted off
    for k in range(5):
        loop = [(12.8 * math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)), 39.5 + 25.5 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 20, endpoint=False)]
        hoop(loop, 98 + k * 3.1 + 0.8 * math.sin(k * 2.1), 1.25, "wire")


def hoop(loop, f, q, kind, sides=6):
    """A wire once round something, in the plane across the barrel: loop in (r, u)"""
    P = np.array(loop)
    n = len(P)
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    N = np.stack([-T[:, 1], T[:, 0]], 1)
    v = [(P[i][0] + N[i][0] * q * math.cos(a), f + q * math.sin(a), P[i][1] + N[i][1] * q * math.cos(a)) for i in range(n) for a in (2 * math.pi * k / sides for k in range(sides))]
    return solid(v, [[i * sides + s, i * sides + (s + 1) % sides, (i + 1) % n * sides + (s + 1) % sides, (i + 1) % n * sides + s] for i in range(n) for s in range(sides)], kind)


def pipe38_bar():
    """The pipe itself, which tips"""
    bored([(9.4, 8.6), (9.4, 138), (10.4, 140), (10.6, 158), (10.0, 160)], 54, "pipe", 5.0, 24, 22)
    for k in range(5):
        turned([(9.3, 141 + k * 3.6), (11.1, 142.4 + k * 3.6), (9.3, 144 + k * 3.6)], 54, "pipe", 20)
    turned([(9.2, 9), (12.6, 9.6), (12.6, 26), (9.4, 27)], 54, "bright", 6, bevel=0.7)
    prism([(54, 48), (76, 48), (70, 26), (56, 24)], -6.5, 6.5, "pipe", 1.4)
    prism([(146, 63.5), (154, 63.5), (152, 69.5), (149, 69.5)], -1.6, 1.6, "bright", 0.4)


def pipe38():
    pipe38_frame()
    pipe38_bar()


# -------- off a boat: orange, so that you'd find it when you needed it

FLARE_BORE, FLARE_HINGE = 53.0, (56.0, 24.0)


def flaregun_frame():
    prism(GRIP, -13, 13, "orange", 4.5, 3)
    for s in (-1, 1):
        prism([(-22, 18), (-34, -30), (-38, -46), (-20, -50), (-12, -22), (-2, 8), (-4, 20)], *sorted((s * 12.6, s * 14.4)), "dark", 1.2)
    prism([(-26, 36), (-30, 52), (-26, 72), (-14, 77), (4, 77), (8, 70), (8, 40), (66, 34), (70, 24), (66, 14), (52, 14), (45, 22), (20, 23), (-10, 20)], -15, 15, "orange", 3.6, 3)
    band([(52, 15), (54, 2), (46, -12), (28, -16), (10, -13)], 5, -5, 5, "orange", 1.2)
    band([(28, 25), (23, 14), (21.5, 5), (25, -5)], (6.4, 5.4, 4.6, 3), -3.8, 3.8, "dark", 0.9)
    prism([(-24, 66), (-32, 74), (-40, 84), (-36, 88), (-27, 82), (-16, 74)], -4.2, 4.2, "dark", 1.0)
    for s in (-1, 1):
        turned([(6.4, 0), (6.4, 1.4), (5.4, 2.0)], 0, "bright", 14)
        lay(PART[-1], s, 15, *FLARE_HINGE)


def flaregun_bar():
    bored([(19, 8), (20.4, 10), (20.4, 34), (18.4, 38), (17.6, 112), (19.4, 114), (19.4, 124), (18.6, 126)], FLARE_BORE, "orange", 13.4, 60, 32)
    for k in range(4):
        turned([(18.0, 52 + k * 13), (19.4, 53 + k * 13), (19.4, 57 + k * 13), (17.9, 58 + k * 13)], FLARE_BORE, "orange", 32)
    prism([(48, 40), (66, 40), (64, 20), (50, 20)], -9, 9, "orange", 2)
    prism([(112, 71), (122, 71), (120, 78), (115, 78)], -2, 2, "orange", 0.6)
    turned([(15.5, 7.6), (15.5, 8.4)], FLARE_BORE, "dark", 28)


def flaregun():
    flaregun_frame()
    flaregun_bar()


# -------- it wasn't made for this. A framing nailer, with a gas cell in it, that some crew left on a job

DRUM = 62.0


def nailgun_frame():
    # what does the work: a drum, along the way it's pointing
    turned([(0, -46), (20, -46), (27, -43), (30, -36), (30, -8), (31.5, -6), (31.5, 0), (30, 2), (30, 74), (31.5, 76), (31.5, 84), (28, 90), (20, 96), (15, 98), (0, 98)], DRUM, "yellow", 36)
    turned([(20, -48.5), (24.5, -47.5), (24.5, -44)], DRUM, "dark", 30)
    for k in range(5):
        turned([(30.1, 14 + k * 9), (30.7, 15 + k * 9), (30.7, 18 + k * 9), (30.1, 19 + k * 9)], DRUM, "dark", 36)
    # down to the hand, and where the cell goes in at the bottom
    prism([(-26, 44), (34, 44), (24, 26), (16, 10), (9, -10), (4, -34), (4, -52), (-46, -52), (-44, -34), (-36, -10), (-30, 14)], -14.5, 14.5, "yellow", 5, 3)
    for s in (-1, 1):
        prism([(-24, 26), (-31, 2), (-40, -30), (-14, -32), (-4, -4), (4, 24)], *sorted((s * 13.6, s * 16.0)), "dark", 1.8)
    prism([(-50, -50), (10, -50), (12, -56), (12, -74), (6, -80), (-46, -80), (-52, -74)], -17.5, 17.5, "dark", 3.4, 3)
    prism([(-40, -66), (-4, -66), (-4, -73), (-40, -73)], -17.8, 17.8, "yellow", 0.6)
    band([(26, 24), (20, 14), (19, 4), (23, -5)], (8, 6.6, 5.4, 3.6), -5, 5, "dark", 1.2)
    # the nose they come out of
    prism([(92, 78), (120, 74), (124, 68), (124, 40), (104, 30), (90, 34)], -12, 12, "park", 2.4)
    # and a strip of them, up through the slope of it
    prism([(120, 48), (128, 40), (14, -80), (-2, -80), (-2, -68), (92, 34)], -7.5, 7.5, "park", 1.4)
    for k in range(9):
        t = 0.16 + k * 0.085
        f, u = 124 + (6 - 124) * t, 44 + (-74 - 44) * t
        tilted(prism([(f - 9, u - 1), (f + 9, u - 1), (f + 9, u + 1), (f - 9, u + 1)], -7.9, 7.9, "bright"), (f, u), math.radians(-46))
    for f, u in ((-14, 30), (8, 34)):
        screw(16.2, f, u + 6, 3, "bright", f)


def nailgun_tip():
    """What's pushed against the wood, and slides back as it goes"""
    prism([(118, 71), (150, 68), (156, 65), (156, 57), (150, 54), (118, 50)], -6.5, 6.5, "bright", 1.4)
    prism([(155.6, 63), (156.2, 63), (156.2, 59), (155.6, 59)], -2.2, 2.2, "dark")
    band([(150, 69), (128, 78), (96, 84), (70, 97)], 3.4, -4.5, 4.5, "bright", 0.7)


def nailgun():
    nailgun_frame()
    nailgun_tip()


def nailone():
    """One on its way to somebody"""
    turned([(0, 0), (3.6, 0), (3.6, 1.0), (1.6, 1.6), (1.6, 52), (0, 60)], 0, "bright", 8)


# ------------------------------------------------------------------ the lever gun over the Marsh House mantel: it takes the revolver's rounds, and eight of them

LEVER_BORE, LEVER_TUBE, LEVER_PIVOT, LEVER_HAM = 50.0, 27.0, (74.0, 10.0), (38.0, 50.0)


def lever_frame():
    W = 14.5
    prism([(30, 60), (24, 50), (22, 22), (32, 9), (150, 7), (198, 10), (198, 62), (64, 64), (52, 60), (46, 52), (40, 52)], -W, W, "blue", 2.4, 3)
    # the gate they go in by, and the screws that hold it all together
    prism([(118, 21), (124, 17), (160, 17), (166, 23), (166, 36), (160, 40), (124, 40), (118, 36)], W - 0.6, W + 0.7, "bright", 0.6)
    prism([(117, 20), (123, 16), (161, 16), (167, 22), (167, 37), (161, 41), (123, 41), (117, 37)], W - 1, W + 0.12, "dark")
    for f, u, q in ((44, 22, 3.4), (74, 12, 3.0), (98, 48, 3.0), (184, 18, 3.0)):
        screw(W + 0.12, f, u, q, "bright", f)
        screw(-W - 0.12, f, u, q, "bright", f + 1)
    band([(66, 9), (61, 1), (60, -6), (63, -12)], (6, 5, 4, 2.8), -3.4, 3.4, "bright", 0.8)
    prism([(30, 60), (-34, 45.5), (-37, 43), (-33, 41), (30, 54)], -5, 5, "blue", 0.8)
    # barrel, the tube they wait in, the two bands and the sights
    bored([(12.4, 196), (11.2, 206), (10.2, 300), (9.2, 640), (8.6, 642)], LEVER_BORE, "blue", 5.8, 40, 26)
    turned([(9, 198), (9, 612)], LEVER_TUBE, "blue", 20)
    turned([(9.4, 608), (9.6, 610), (9.6, 618), (7.6, 621), (0, 621)], LEVER_TUBE, "bright", 18)
    for f, w in ((388, 12), (556, 9)):
        loop = [(12.6 * math.copysign(abs(math.cos(a)) ** 0.8, math.cos(a)), 38.5 + 24.5 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 28, endpoint=False)]
        n = len(loop)
        k = 1.2 if f < 400 else 1.0
        v = [(r * k, y, u) for y in (f, f + w) for r, u in loop]
        solid(v, [list(range(n)), list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], "blue", 0.7)
    prism([(618, 58), (636, 58), (633, 68.5), (628, 69.5)], -1.3, 1.3, "bright", 0.3)
    prism([(612, 57.5), (640, 57.5), (638, 60.5), (614, 60.5)], -3.4, 3.4, "blue", 0.6)
    for s in (-1, 1):
        prism([(248, 58), (256, 58), (256, 68), (248, 68)], *sorted((s * 1.6, s * 7.4)), "blue", 0.8)
    prism([(236, 58), (272, 58), (272, 61.2), (236, 63.4)], -5.2, 5.2, "blue", 0.6)
    # wood: a slim one forward, and a straight one to the shoulder with a steel crescent on the end of it
    loft([oval(f, lo, 49, w, 24, 2.6, 0, -0.06) for f, lo, w in ((197.5, 11.5, 14.4), (204, 9.5, 15.8), (260, 9, 16.4), (340, 10, 15.8), (388, 12, 14.8))], "stock")
    S = [(31, 11, 58, 14.2, 3.4), (12, 6, 53, 14.8, 2.8), (-12, -3, 46.5, 14.8, 2.4), (-40, -11, 40, 15, 2.3), (-80, -21, 35.5, 16, 2.3), (-140, -35, 32.5, 17.6, 2.4), (-210, -53, 29.5, 18.8, 2.5), (-262, -68, 26, 19.2, 2.6)]
    loft([oval(f, lo, hi, w, 24, q, 0, 0.1) for f, lo, hi, w, q in S], "stock")
    outer = [(-261, 27), (-270, 30), (-266, 8), (-264, -20), (-267, -48), (-275, -73), (-262, -70)]
    prism(outer, -18.6, 18.6, "bright", 1.6)


def lever_loop():
    """What you work it with: a guard for the trigger, and room behind that for a hand in a glove"""
    band([(94, 9), (93, -6), (84, -18), (66, -22), (50, -18), (40, -17), (22, -31), (-14, -44), (-48, -48), (-70, -42), (-76, -31), (-66, -24), (-40, -18.5), (-8, -11), (20, -1), (42, 6), (52, 8.5)], 4.6, -5, 5, "blue", 1.3)
    prism([(48, 12), (52, 5.5), (92, 4.5), (96, 12)], -6.4, 6.4, "blue", 1.0)


def lever_bolt():
    prism([(62, 58), (188, 58), (188, 65), (184, 67), (70, 67), (62, 64)], -7.4, 7.4, "bright", 1.4)
    prism([(110, 66.6), (180, 66.6), (180, 68.4), (112, 68.4)], -2.6, 2.6, "blue", 0.6)


def lever_ham():
    prism([(33, 48), (42, 46), (47, 54), (47, 70), (43, 74), (37, 77), (27, 80), (24, 77), (33, 71), (36, 62)], -4, 4, "blue", 1.0)


def lever():
    lever_frame()
    lever_loop()
    lever_bolt()
    lever_ham()


# ------------------------------------------------------------------ and one that never makes a sound: a plank, a leaf off somebody's truck, and fence wire

NUT, ROOT, TIP = (172.0, 49.5), (13.0, 478.0), (232.0, 438.0)


def rod(path, q, kind, sides=8, closed=False):
    """A bar bent through points in (r, f, u)"""
    P = np.array(path, float)
    n = len(P)
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    if not closed:
        T[0], T[-1] = P[1] - P[0], P[-1] - P[-2]
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    up = np.array([0.0, 0.0, 1.0]) if abs(T[:, 2]).max() < 0.9 else np.array([1.0, 0.0, 0.0])
    v = []
    for i in range(n):
        a = np.cross(T[i], up)
        a /= np.linalg.norm(a)
        c = np.cross(a, T[i])
        v += [tuple(P[i] + (a * math.cos(k) + c * math.sin(k)) * q) for k in (2 * math.pi * s / sides for s in range(sides))]
    g = [[i * sides + s, i * sides + (s + 1) % sides, (i + 1) % n * sides + (s + 1) % sides, (i + 1) % n * sides + s] for i in range(n if closed else n - 1) for s in range(sides)]
    if not closed:
        g += [list(range(sides)), list(range((n - 1) * sides, n * sides))]
    return solid(v, g, kind)


def crossbow_frame():
    # one plank, sawn, with the corners knocked off it where they'd be in your hand
    side = [(-262, 27), (-120, 33), (-50, 37), (-14, 42), (14, 46), (60, 46), (508, 46), (514, 42), (514, 22), (504, 16), (440, 14), (120, 13), (52, 12), (24, 8), (2, -1), (-30, -12), (-70, -22), (-150, -42), (-262, -72)]
    prism(side, -14.5, 14.5, "plank", 4.2, 3)
    prism([(176, 46.25), (513, 46.25), (513, 45), (176, 45)], -3.2, 3.2, "dark")
    # a strip of tyre on the end that kicks
    prism([(-259, 29), (-270, 28), (-273, -73), (-260, -75)], -16, 16, "rubber", 2.0)
    for u in (14, -20, -54):
        turned([(3.2, 0), (3.2, 1.0), (1.6, 1.6)], 0, "bright", 8)
        for v in PART[-1].data.vertices:
            x, y, z = v.co
            v.co = (x, -271.4 + (14 - u) * -0.03 - y, z + u)
    # two plates, a bolt through them, and what holds the string back
    for s in (-1, 1):
        prism([(140, 55), (196, 55), (204, 44), (196, 20), (146, 20), (134, 38)], *sorted((s * 14, s * 16.6)), "pipe", 0.7)
        for f, u in ((150, 28), (190, 28), (166, 47)):
            turned([(5.0, 0), (5.0, 2.2), (2.6, 2.4), (2.6, 4.0)], 0, "bright", 6)
            lay(PART[-1], s, 16.4, f, u)
    prism([(150, 44), (170, 44), (169, 56.5), (163, 58), (152, 50)], -8.6, 8.6, "bright", 1.4)
    band([(162, 22), (150, 6), (112, -8), (74, -13), (58, -20)], (5, 4.6, 4.2, 4, 3.4), -3.6, 3.6, "pipe", 0.8)
    # what it's bolted down with at the front, wound round with wire, and a loop of bar to put your boot in
    prism([(458, 47.6), (500, 47.6), (500, 46), (458, 46)], -15.6, 15.6, "pipe", 0.6)
    prism([(458, 14.6), (500, 15.8), (500, 13), (458, 12)], -15.6, 15.6, "pipe", 0.6)
    for k in range(5):
        loop = [(16.4 * math.copysign(abs(math.cos(a)) ** 0.55, math.cos(a)), 30.5 + 18.4 * math.copysign(abs(math.sin(a)) ** 0.6, math.sin(a))) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
        hoop(loop, 446 + k * 3.0 + 0.7 * math.sin(k * 2.1), 1.3, "wire")
        hoop(loop, 501 + k * 2.6 + 0.6 * math.sin(k * 1.7), 1.3, "wire")
    rod([(-13, 496, 24), (-22, 508, 24), (-38, 530, 24), (-42, 560, 24), (-34, 584, 24), (-14, 592, 24), (14, 592, 24), (34, 584, 24), (42, 560, 24), (38, 530, 24), (22, 508, 24), (13, 496, 24)], 4.0, "pipe", 8)
    # somewhere to look: a bent tab with a slot filed in it, and a nail
    for s in (-1, 1):
        prism([(72, 46), (75, 46), (75, 68), (72, 68)], *sorted((s * 1.8, s * 8)), "pipe", 0.4)
    prism([(66, 46), (84, 46), (84, 48), (66, 48)], -8, 8, "pipe", 0.4)


def limb(s=1):
    """One arm of a leaf spring, sawn to a taper; a shorter one behind it"""
    rings = []
    for k in np.linspace(0, 1, 9):
        r = 6 + (TIP[0] + 5 - 6) * k
        f = ROOT[1] - (ROOT[1] - TIP[1]) * ((r - 6) / (TIP[0] - 6)) ** 2
        h, q = 13.0 - 6.4 * k, 2.7 - 0.5 * k
        rings.append([(s * r, f - q, 31 - h), (s * r, f + q, 31 - h), (s * r, f + q, 31 + h), (s * r, f - q, 31 + h)])
    solid([p for q in rings for p in q], [[k * 4 + i, k * 4 + (i + 1) % 4, (k + 1) * 4 + (i + 1) % 4, (k + 1) * 4 + i] for k in range(8) for i in range(4)] + [[0, 1, 2, 3], [32, 33, 34, 35]], "pipe", 0.5)
    rings = []
    for k in np.linspace(0, 1, 5):
        r = 6 + 112 * k
        f = ROOT[1] - (ROOT[1] - TIP[1]) * ((r - 6) / (TIP[0] - 6)) ** 2 + 5.6
        rings.append([(s * r, f - 2.6, 19.5), (s * r, f + 2.6, 19.5), (s * r, f + 2.6, 42.5), (s * r, f - 2.6, 42.5)])
    solid([p for q in rings for p in q], [[k * 4 + i, k * 4 + (i + 1) % 4, (k + 1) * 4 + (i + 1) % 4, (k + 1) * 4 + i] for k in range(4) for i in range(4)] + [[0, 1, 2, 3], [16, 17, 18, 19]], "pipe", 0.5)
    for k in range(4):
        r = TIP[0] - 8 + k * 2.4
        rod([(s * (r + 0.5 * math.sin(a)), TIP[1] + 2 + 5.0 * math.cos(a), 31 + 8.6 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 14, endpoint=False)], 1.2, "wire", 6, True)


def crossbow_limb():
    limb(1)


def crossbow():
    crossbow_frame()
    limb(1)
    limb(-1)
    rod([(-TIP[0], TIP[1], 31), (-20, TIP[1] - 3, 48), (0, TIP[1] - 4, 49), (20, TIP[1] - 3, 48), (TIP[0], TIP[1], 31)], 1.7, "wire", 6)


GUNS = {
    "rifle_frame": (rifle_frame, dict(px=1024, ao=0.45, tris=5200, weld=True)),
    "rifle_bolt": (rifle_bolt, dict(px=256, ao=0.4, tris=1100, weld=True)),
    "rifle_cock": (rifle_cock, dict(px=256, ao=0.4, tris=600, weld=True)),
    "rifle": (rifle, dict(px=512, ao=0.5, tris=3000, weld=True)),
    "gun38_frame": (gun38_frame, dict(px=1024, ao=0.5)),
    "gun38_cyl": (gun38_cyl, dict(px=512, ao=0.55)),
    "gun38_arm": (gun38_arm, dict(px=64, ao=0.3)),
    "box38": (box38, dict(px=256, ao=0.3)),
    "box12": (box12, dict(px=256, ao=0.3)),
    "box762": (box762, dict(px=256, ao=0.3)),
    "gun38_ham": (gun38_ham, dict(px=128, ao=0.45)),
    "gun38": (gun38, dict(px=512, ao=0.55, tris=3400)),
    "gun12_frame": (gun12_frame, dict(px=1024, ao=0.5)),
    "gun12_pump": (gun12_pump, dict(px=512, ao=0.55)),
    "gun12_bolt": (gun12_bolt, dict(px=128, ao=0.4)),
    "gun12": (gun12, dict(px=512, ao=0.55, tris=3400)),
    "round38": (round38, dict(px=128, ao=0.4)),
    "case38": (case38, dict(px=128, ao=0.4)),
    "shell12": (shell12, dict(px=128, ao=0.4)),
    "round762": (round762, dict(px=128, ao=0.4)),
    "case762": (case762, dict(px=128, ao=0.4)),
    "pipe38_frame": (pipe38_frame, dict(px=512, ao=0.5)),
    "pipe38_bar": (pipe38_bar, dict(px=256, ao=0.5)),
    "pipe38": (pipe38, dict(px=512, ao=0.55, tris=2600)),
    "flaregun_frame": (flaregun_frame, dict(px=512, ao=0.5)),
    "flaregun_bar": (flaregun_bar, dict(px=512, ao=0.5)),
    "flaregun": (flaregun, dict(px=512, ao=0.55, tris=2600)),
    "nailgun_frame": (nailgun_frame, dict(px=1024, ao=0.5)),
    "nailgun_tip": (nailgun_tip, dict(px=128, ao=0.45)),
    "nailgun": (nailgun, dict(px=512, ao=0.55, tris=2800)),
    "nailone": (nailone, dict(px=64, ao=0.3)),
    "lever_frame": (lever_frame, dict(px=1024, ao=0.5)),
    "lever_loop": (lever_loop, dict(px=256, ao=0.5)),
    "lever_bolt": (lever_bolt, dict(px=128, ao=0.4)),
    "lever_ham": (lever_ham, dict(px=128, ao=0.4)),
    "lever": (lever, dict(px=512, ao=0.55, tris=3400)),
    "crossbow_frame": (crossbow_frame, dict(px=1024, ao=0.5)),
    "crossbow_limb": (crossbow_limb, dict(px=256, ao=0.5)),
    "crossbow": (crossbow, dict(px=512, ao=0.55, tris=3000)),
}


def one(name):
    make, spec = GUNS[name]
    spec = {"tris": 1e9, "weld": False, "sat": 1.0, "sharp": 38, "spp": (3, 16), **spec}
    props.clear()
    PART.clear()
    make()
    bpy.ops.object.select_all(action="DESELECT")
    for o in PART:
        o.select_set(True)
    bpy.context.view_layer.objects.active = PART[0]
    if len(PART) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.data.transform(Matrix.Scale(MM, 4))
    v = np.array([x.co for x in o.data.vertices])
    mid = (v.min(0) + v.max(0)) / 2
    at = [round(float(q), 4) for q in (mid[0], mid[2], -mid[1])]
    path = props.OUT + "/guns.json"
    all_ = json.load(open(path)) if os.path.exists(path) else {}
    all_[name] = at
    json.dump(all_, open(path, "w"), indent=0)
    print("the middle of", name, "is at", at)
    props.finish(o, name, spec, [])


if __name__ == "__main__":
    os.makedirs(props.OUT, exist_ok=True)
    args = sys.argv[1:]
    for n in (list(GUNS) if "--all" in args else args):
        try:
            one(n)
        except Exception as e:
            import traceback
            traceback.print_exc()
            print("FAILED", n, repr(e)[:300], flush=True)
