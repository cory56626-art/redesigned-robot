"""Phase 1 survival props: bow, arrow, raw/cooked goat meat, stick, plant fibre, cord, and cord lashing.

  blender --background --python assets/made/wild.py -- NAME [NAME ...] | --all

Follows made.py's exact convention: everything is drawn in game axes (x right, y up, -z front) in studs, converted to
Blender axes (x, -z, y), vertex-colour painted with grime, and passed to props.finish() for Cycles Diffuse+AO baking,
a 300x300 preview PNG, and GLB export into build/props/.
"""
import math, os, sys
import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
PROPS_DIR = os.path.join(HERE, "..", "props")
sys.path.insert(0, HERE)
sys.path.insert(0, PROPS_DIR)
import made
import props

MM = 1.1 / 300.0


def loft(s, rings, c, jitter=0.0, cap=True, capc=None):
    """Connects a sequence of equal-length vertex rings (closed loops) into a solid skin."""
    n = len(rings)
    sides = len(rings[0])
    v = [np.asarray(p, float) for ring in rings for p in ring]
    f = [
        [k * sides + i, k * sides + (i + 1) % sides, (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i]
        for k in range(n - 1)
        for i in range(sides)
    ]
    s.add(v, f, c, jitter)
    if cap:
        s.add([np.asarray(p, float) for p in rings[0]], [list(range(sides))[::-1]], capc or c, jitter * 0.5)
        s.add([np.asarray(p, float) for p in rings[-1]], [list(range(sides))], capc or c, jitter * 0.5)


def twist_wrap(s, center, axis_vec, rad, length, turns, cord_r, c, sides=7, steps_per_turn=14, jitter=0.08, wobble=0.0):
    """Helical cord wrap around center along axis_vec."""
    axis_vec = np.asarray(axis_vec, float)
    axis_vec = axis_vec / np.linalg.norm(axis_vec)
    ref = np.array([1.0, 0.0, 0.0]) if abs(axis_vec[0]) < 0.8 else np.array([0.0, 0.0, 1.0])
    u = np.cross(axis_vec, ref)
    u /= np.linalg.norm(u)
    w = np.cross(axis_vec, u)
    total = int(turns * steps_per_turn)
    pts = []
    for k in range(total + 1):
        t = k / total
        a = 2 * math.pi * turns * t
        r = rad + (s.rng.random() - 0.5) * 2 * wobble
        h = (t - 0.5) * length
        pts.append(np.asarray(center, float) + axis_vec * h + (u * math.cos(a) + w * math.sin(a)) * r)
    s.tube(pts, cord_r, sides, c, jitter=jitter, cap=True, rough=0.08)


def rot_matrix(axis, angle):
    axis = np.asarray(axis, float)
    axis /= np.linalg.norm(axis)
    c, sn = math.cos(angle), math.sin(angle)
    x, y, z = axis
    return np.array([
        [c + x * x * (1 - c), x * y * (1 - c) - z * sn, x * z * (1 - c) + y * sn],
        [y * x * (1 - c) + z * sn, c + y * y * (1 - c), y * z * (1 - c) - x * sn],
        [z * x * (1 - c) - y * sn, z * y * (1 - c) + x * sn, c + z * z * (1 - c)],
    ])


# ------------------------------------------------------------------ models (game axes: x right, y up, -z front)

def bow():
    """Rough hand-shaped ash/hazel stave bow, ~3.9 studs tall along Y, shooting toward -Z."""
    s = made.Shape(201)
    bark = (0.29, 0.21, 0.14)
    belly = (0.41, 0.31, 0.20)
    hemp = (0.50, 0.42, 0.29)
    hemp_dark = (0.36, 0.29, 0.20)
    nock_col = (0.19, 0.14, 0.09)

    # Smooth shallow-recurve stave profile (y in [-1.95, 1.95], limbs curve back to +Z)
    steps = 26
    sides = 10
    rings = []
    tips = []
    for k in range(steps + 1):
        u = -1.0 + 2.0 * k / steps  # -1 bottom tip .. +1 top tip
        au = abs(u)
        y = u * 1.95
        # Slight deflex near handle, graceful bend backward toward +Z, subtle recurve flick near tips
        z = 0.72 * (au ** 2.15) - 0.09 * math.sin(max(0.0, (au - 0.72) / 0.28) * math.pi)
        # Tapered D-section: thicker & narrower at handle, wider mid-limb, narrow tips
        half_x = 0.068 - 0.032 * (au ** 1.45) + 0.012 * math.exp(-((au - 0.45) / 0.22) ** 2)
        half_z = 0.088 - 0.056 * (au ** 1.15)
        if au > 0.94:  # carved nock pinch
            half_x *= 0.72
            half_z *= 0.76
        tips.append(np.array([0.0, y, z]))
        # Build oriented ring perpendicular to curve tangent (approx)
        dz_du = 0.72 * 2.15 * (max(au, 1e-4) ** 1.15) * (1.0 if u >= 0 else -1.0)
        tang = np.array([0.0, 1.95, dz_du])
        tang /= np.linalg.norm(tang)
        fwd = np.cross(np.array([1.0, 0.0, 0.0]), tang)
        fwd /= np.linalg.norm(fwd)  # roughly -Z/Z
        ring = []
        for i in range(sides):
            a = 2 * math.pi * i / sides
            cx = math.cos(a) * half_x
            cz = math.sin(a) * half_z
            # Flatten front (back of bow at -Z) slightly for classic D-bow section
            if cz < 0:
                cz *= 0.78
            jitter_r = 1.0 + 0.035 * (s.rng.random() - 0.5)
            ring.append(np.array([0.0, y, z]) + np.array([cx, 0.0, 0.0]) * jitter_r + fwd * (cz * jitter_r))
        rings.append(ring)

    # Colour polygons by front (-Z weathered bark) vs belly (+Z lighter wood)
    n_seg = len(rings) - 1
    v = [p for ring in rings for p in ring]
    f = []
    cols = []
    for k in range(n_seg):
        for i in range(sides):
            q = [k * sides + i, k * sides + (i + 1) % sides, (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i]
            f.append(q)
            mid_z = sum(v[idx][2] for idx in q) / 4.0
            u = abs(-1.0 + 2.0 * (k + 0.5) / n_seg)
            if u > 0.90:
                cols.append(nock_col)
            else:
                cols.append(bark if mid_z < (0.72 * u ** 2.15) else belly)
    o = len(s.v)
    s.v += v
    for q, c in zip(f, cols):
        s.f.append([idx + o for idx in q])
        k_j = 1.0 + 0.09 * (s.rng.random() - 0.5) * 2
        s.c.append(tuple(np.clip(np.array(c) * k_j, 0, 1)))
    s.add(rings[0], [list(range(sides))[::-1]], nock_col)
    s.add(rings[-1], [list(range(sides))], nock_col)

    # Cord-wrapped leather/plant grip around y in [-0.23, 0.23]
    twist_wrap(s, (0.0, 0.0, 0.0), (0.0, 1.0, 0.0), rad=0.088, length=0.46, turns=8, cord_r=0.017, c=hemp_dark, sides=7, steps_per_turn=14, jitter=0.10, wobble=0.005)
    # Extra tightening bands at top and bottom of grip
    for gy in (-0.24, 0.24):
        twist_wrap(s, (0.0, gy, 0.004), (0.0, 1.0, 0.0), rad=0.091, length=0.055, turns=2, cord_r=0.018, c=hemp, sides=7, steps_per_turn=12, jitter=0.07)

    # Tip nock collars + taut plant-cord bowstring
    top_tip = tips[-2] + np.array([0.0, 0.0, 0.02])
    bot_tip = tips[1] + np.array([0.0, 0.0, 0.02])
    for tip in (bot_tip, top_tip):
        twist_wrap(s, tip, (0.0, 1.0, 0.0), rad=0.046, length=0.08, turns=3, cord_r=0.012, c=hemp, sides=6, steps_per_turn=10, jitter=0.08)

    # Slight twisted look along bowstring
    str_pts = []
    for k in range(15):
        t = k / 14.0
        p = bot_tip * (1 - t) + top_tip * t
        str_pts.append(p + np.array([0.003 * math.sin(t * 28), 0.0, 0.012]))
    s.tube(str_pts, 0.014, 6, hemp, jitter=0.08, cap=True)
    # Serving wrap at middle of string where arrow nocks
    mid_z = float((bot_tip[2] + top_tip[2]) * 0.5) + 0.012
    twist_wrap(s, (0.0, 0.0, mid_z), (0.0, 1.0, 0.0), rad=0.019, length=0.22, turns=7, cord_r=0.009, c=hemp_dark, sides=6, steps_per_turn=8, jitter=0.06)
    return s


def arrow():
    """Rough sapling arrow ~2.4 studs long along -Z (tip at -Z, nock & fletching at +Z)."""
    s = made.Shape(202)
    shaft_col = (0.34, 0.27, 0.19)
    tip_col = (0.20, 0.19, 0.18)
    hemp = (0.44, 0.37, 0.26)
    vane_col = (0.38, 0.36, 0.32)
    vane_dark = (0.24, 0.22, 0.19)

    # Straight slightly hand-whittled shaft (z from +1.18 to -0.96)
    pts = [np.array([0.004 * math.sin(k * 1.1), 0.003 * math.cos(k * 1.5), 1.18 - k * 0.2675]) for k in range(9)]
    rads = [0.022, 0.024, 0.025, 0.026, 0.026, 0.026, 0.025, 0.024, 0.023]
    s.tube(pts, rads, 8, shaft_col, jitter=0.08, cap=True, rough=0.04)

    # Pointed dark flint / fire-hardened arrowhead (-0.96 to -1.24)
    head_v = [
        np.array([0.0, 0.0, -1.24]),       # tip
        np.array([-0.068, 0.0, -1.00]),    # left barb
        np.array([0.0, 0.026, -0.98]),     # upper ridge
        np.array([0.068, 0.0, -1.00]),     # right barb
        np.array([0.0, -0.026, -0.98]),    # lower ridge
        np.array([0.0, 0.0, -0.94]),       # tang base
    ]
    head_f = [
        [0, 2, 1], [0, 3, 2], [0, 4, 3], [0, 1, 4],
        [5, 1, 2], [5, 2, 3], [5, 3, 4], [5, 4, 1],
    ]
    s.add(head_v, head_f, tip_col, jitter=0.07)
    twist_wrap(s, (0.0, 0.0, -0.96), (0.0, 0.0, 1.0), rad=0.032, length=0.11, turns=4, cord_r=0.009, c=hemp, sides=6, steps_per_turn=10, jitter=0.08)

    # Nock collar + 3 rough feather fletching vanes near +Z end
    twist_wrap(s, (0.0, 0.0, 1.13), (0.0, 0.0, 1.0), rad=0.027, length=0.055, turns=2, cord_r=0.007, c=hemp, sides=6, steps_per_turn=8, jitter=0.06)
    twist_wrap(s, (0.0, 0.0, 0.78), (0.0, 0.0, 1.0), rad=0.028, length=0.05, turns=2, cord_r=0.007, c=hemp, sides=6, steps_per_turn=8, jitter=0.06)
    for j in range(3):
        ang = j * (2 * math.pi / 3) + 0.3
        dx, dy = math.cos(ang), math.sin(ang)
        n_dir = np.array([dx, dy, 0.0])
        vf = [
            n_dir * 0.022 + np.array([0.0, 0.0, 0.80]),
            n_dir * 0.078 + np.array([0.0, 0.0, 0.89]),
            n_dir * 0.095 + np.array([0.0, 0.0, 1.02]),
            n_dir * 0.068 + np.array([0.0, 0.0, 1.10]),
            n_dir * 0.022 + np.array([0.0, 0.0, 1.11]),
        ]
        s.two(vf, [[0, 1, 2, 3, 4]], vane_col, vane_dark, jitter=0.12)
    return s


def _haunch(seed, meat_col, fat_col, bone_col, scale=1.0):
    s = made.Shape(seed)
    r = s.rng
    length_steps = 12
    sides = 14
    rings = []
    for k in range(length_steps + 1):
        t = k / length_steps
        x = (-0.40 + 0.78 * t) * scale
        bulge = math.sin(min(1.0, t * 1.06 + 0.06) * math.pi) ** 0.68
        wy = (0.185 * bulge + 0.042) * scale
        wz = (0.28 * bulge + 0.055) * scale
        bend_z = 0.045 * math.sin(t * math.pi * 1.25) * scale
        ring = []
        for i in range(sides):
            a = 2 * math.pi * i / sides
            lump = 1.0 + 0.09 * math.sin(a * 3 + t * 5.2) + 0.05 * (r.random() - 0.5)
            py = math.sin(a) * wy * lump
            if py < 0:
                py *= 0.60
            pz = math.cos(a) * wz * lump + bend_z
            ring.append(np.array([x, py, pz]))
        rings.append(ring)

    n_seg = len(rings) - 1
    v = [p for ring in rings for p in ring]
    o = len(s.v)
    s.v += v
    for k in range(n_seg):
        for i in range(sides):
            q = [k * sides + i, k * sides + (i + 1) % sides, (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i]
            s.f.append([o + idx for idx in q])
            kj = 1.0 + 0.04 * (r.random() - 0.5) * 2
            s.c.append(tuple(np.clip(np.array(meat_col) * kj, 0, 1)))
    s.add(rings[0], [list(range(sides))[::-1]], meat_col, 0.04)
    s.add(rings[-1], [list(range(sides))], fat_col, 0.04)

    # Marrow bone emerging smoothly from inside the tapered meat end (no seam gap)
    bpts = [
        np.array([0.22 * scale, 0.01 * scale, 0.0]),
        np.array([0.39 * scale, 0.018 * scale, -0.010 * scale]),
        np.array([0.52 * scale, 0.024 * scale, -0.016 * scale]),
        np.array([0.58 * scale, 0.026 * scale, -0.018 * scale]),
    ]
    s.tube(bpts, [0.056 * scale, 0.048 * scale, 0.043 * scale, 0.062 * scale], 10, bone_col, jitter=0.04, cap=True, rough=0.05)
    return s


def meat_raw():
    return _haunch(
        seed=203,
        meat_col=(0.48, 0.13, 0.11),
        fat_col=(0.76, 0.67, 0.58),
        bone_col=(0.74, 0.69, 0.60),
        scale=1.0,
    )


def meat_cooked():
    return _haunch(
        seed=204,
        meat_col=(0.36, 0.18, 0.08),
        fat_col=(0.56, 0.39, 0.22),
        bone_col=(0.58, 0.49, 0.38),
        scale=0.92,
    )


def stick():
    """Fallen deadwood forest branch ~2.3 studs long, crooked, with a snapped fork."""
    s = made.Shape(205)
    bark = (0.19, 0.15, 0.11)
    snap = (0.44, 0.37, 0.26)
    pts = [
        np.array([-1.14, 0.04, -0.09]),
        np.array([-0.68, 0.06, 0.04]),
        np.array([-0.15, 0.05, 0.10]),
        np.array([0.40, 0.06, 0.01]),
        np.array([0.85, 0.05, -0.10]),
        np.array([1.15, 0.04, -0.06]),
    ]
    rads = [0.048, 0.056, 0.062, 0.052, 0.044, 0.036]
    s.tube(pts, rads, 8, bark, jitter=0.14, cap=True, rough=0.12, capc=snap)
    # Short broken fork twig
    fork_pts = [
        np.array([0.12, 0.055, 0.055]),
        np.array([0.28, 0.09, 0.24]),
        np.array([0.39, 0.11, 0.38]),
    ]
    s.tube(fork_pts, [0.034, 0.025, 0.016], 6, bark, jitter=0.14, cap=True, rough=0.10, capc=snap)
    return s


def fibre():
    """Harvested bundle of damp nettle/rush plant stalks (~1.1 studs long), splayed naturally."""
    s = made.Shape(206)
    r = s.rng
    olive = (0.24, 0.27, 0.15)
    ochre = (0.36, 0.31, 0.18)
    dry = (0.30, 0.25, 0.16)
    hemp = (0.42, 0.35, 0.24)
    # 11 splayed fibrous stalks bound lightly off-center
    for k in range(11):
        spread_z = (k - 5) * 0.032 + (r.random() - 0.5) * 0.025
        spread_y = 0.025 + (k % 3) * 0.022 + r.random() * 0.018
        L = 0.48 + r.random() * 0.16
        arch = 0.04 + r.random() * 0.05
        col = (olive, ochre, dry)[k % 3]
        pts = [
            np.array([-L, 0.02 + r.random() * 0.02, spread_z * 1.45]),
            np.array([-0.15, spread_y + arch * 0.4, spread_z * 0.5]),
            np.array([0.16, spread_y + arch * 0.3, spread_z * 0.4]),
            np.array([L * 0.92, 0.03 + r.random() * 0.03, spread_z * 1.55]),
        ]
        s.tube(pts, [0.016, 0.019, 0.017, 0.011], 5, col, jitter=0.16, cap=True, rough=0.12)
        # Small torn leaf strip off every other stalk
        if k % 2 == 0:
            side = 1 if (k // 2) % 2 == 0 else -1
            p0 = pts[2]
            lf = [
                p0,
                p0 + np.array([0.14, 0.03, side * 0.07]),
                p0 + np.array([0.28, -0.01, side * 0.11]),
                p0 + np.array([0.16, -0.02, side * 0.03]),
            ]
            s.two(lf, [[0, 1, 2, 3]], olive, dry, jitter=0.18)
    # Loose stalk tying the bundle together
    twist_wrap(s, (-0.02, 0.055, 0.0), (1.0, 0.0, 0.0), rad=0.072, length=0.09, turns=2, cord_r=0.014, c=hemp, sides=6, steps_per_turn=10, jitter=0.08)
    return s


def cord():
    """Tightly coiled flat round roll of twisted plant-fibre rope (~0.56 studs wide), bound at 3 rim points."""
    s = made.Shape(207)
    hemp = (0.48, 0.39, 0.25)
    hemp_dark = (0.35, 0.28, 0.18)
    r = s.rng
    # 7 neatly stacked circular coils (like bench.py's wire coil, slightly smaller and hemp-toned)
    for c in range(7):
        q = 0.23 + (r.random() - 0.5) * 0.028
        hy = 0.025 + c * 0.019
        off_x = (r.random() - 0.5) * 0.014
        off_z = (r.random() - 0.5) * 0.014
        pts = []
        n = 28
        for k in range(n + 1):
            a = 2 * math.pi * k / n
            pts.append(np.array([q * math.cos(a) + off_x, hy + 0.005 * math.sin(a * 4 + c), q * math.sin(a) + off_z]))
        s.tube(pts, 0.021, 7, hemp if c % 2 == 0 else hemp_dark, jitter=0.08, cap=False, rough=0.06)
    # 3 tight tie-wraps clamping the coil rim (matching wire.py's clean silhouette)
    for ta in (0.5, 2.6, 4.7):
        cx, cz = math.cos(ta) * 0.23, math.sin(ta) * 0.23
        tx, tz = -math.sin(ta), math.cos(ta)
        nx, nz = math.cos(ta), math.sin(ta)
        tpts = []
        for k in range(18):
            a = 2 * math.pi * k / 17
            tpts.append(np.array([cx + nx * (0.044 * math.cos(a)), 0.082 + 0.082 * math.sin(a), cz + nz * (0.044 * math.cos(a))]))
        s.tube(tpts, 0.016, 6, hemp_dark, jitter=0.07, cap=False, rough=0.05)
    # Loose tucked rope tail sticking slightly out from the top coil
    s.tube([np.array([0.23, 0.135, 0.02]), np.array([0.27, 0.130, 0.12]), np.array([0.29, 0.105, 0.20])], 0.020, 6, hemp, jitter=0.08, cap=True)
    return s


def lash_cord():
    """Plant-cord tool lashing matching bench.py's exact dimensions (Y up the shaft, XZ around it)."""
    s = made.Shape(208)
    hemp = (0.47, 0.39, 0.26)
    hemp_dark = (0.33, 0.27, 0.18)
    r = s.rng
    turns = 11
    steps = 16
    pts = []
    for k in range(turns * steps + 1):
        t = k / (turns * steps)
        a = 2 * math.pi * turns * t
        q = (22.0 + (r.random() - 0.5) * 1.4) * MM
        y = (-48.0 + 96.0 * t + 1.8 * math.sin(a) * (1 if (k // steps) % 2 else -1)) * MM
        pts.append(np.array([q * math.cos(a), y, q * math.sin(a)]))
    s.tube(pts, 4.2 * MM, 7, hemp, jitter=0.08, cap=True, rough=0.06)

    # Tight knot seated flush on the +X surface of the coil + two short hanging tails
    knot_pos = np.array([25.5 * MM, 4.0 * MM, 0.0])
    s.lathe([(3.0 * MM, -9.0 * MM), (9.5 * MM, -5.0 * MM), (11.0 * MM, 0.0), (9.5 * MM, 5.0 * MM), (3.0 * MM, 9.0 * MM)], 8, hemp_dark, at=knot_pos, axis="y", jitter=0.08)
    s.tube([knot_pos, knot_pos + np.array([8 * MM, -16 * MM, 6 * MM]), knot_pos + np.array([12 * MM, -34 * MM, 9 * MM])], 3.2 * MM, 6, hemp, jitter=0.07)
    s.tube([knot_pos, knot_pos + np.array([7 * MM, -18 * MM, -6 * MM]), knot_pos + np.array([10 * MM, -36 * MM, -10 * MM])], 3.0 * MM, 6, hemp_dark, jitter=0.07)
    return s


def paint_meat(o, cooked, seed):
    """Smooth procedural Cycles marbling/searing shader for raw or cooked goat meat."""
    m = bpy.data.materials.new("meat")
    m.use_nodes = True
    nt = m.node_tree
    L = nt.links.new
    b = nt.nodes["Principled BSDF"]
    a = nt.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "col"
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Location"].default_value = (seed, seed * 1.3, -seed)
    mp.inputs["Scale"].default_value = (3.5, 6.0, 5.0)
    L(geo.outputs["Position"], mp.inputs[0])

    # Marbling streaks (pale fat on raw, dark char crust on cooked)
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 7.5 if not cooked else 6.0
    n.inputs["Detail"].default_value = 6.0
    n.inputs["Roughness"].default_value = 0.65
    L(mp.outputs[0], n.inputs["Vector"])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    elems = ramp.color_ramp.elements
    if cooked:
        elems[0].position, elems[0].color = 0.34, (0.09, 0.05, 0.03, 1)  # seared char
        elems[1].position, elems[1].color = 0.66, (0.40, 0.21, 0.10, 1)  # roasted brown
    else:
        elems[0].position, elems[0].color = 0.48, (0.46, 0.12, 0.10, 1)  # lean red meat
        elems[1].position, elems[1].color = 0.72, (0.76, 0.65, 0.56, 1)  # fat marbling
    L(n.outputs["Fac"], ramp.inputs["Fac"])

    # Only blend marbling onto the meat (not onto the pale bone vertex colour)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    L(a.outputs["Color"], sep.inputs["Color"])
    bone_mask = nt.nodes.new("ShaderNodeMapRange")
    bone_mask.inputs[1].default_value = 0.45
    bone_mask.inputs[2].default_value = 0.62
    bone_mask.inputs[3].default_value = 0.0
    bone_mask.inputs[4].default_value = 1.0
    L(sep.outputs["Blue"], bone_mask.inputs["Value"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    L(bone_mask.outputs["Result"], mix.inputs["Factor"])
    L(ramp.outputs["Color"], mix.inputs[6])
    L(a.outputs["Color"], mix.inputs[7])
    L(mix.outputs[2], b.inputs["Base Color"])
    o.data.materials.append(m)


WILD = {
    "bow": (bow, dict(px=512, ao=0.62, sat=0.90, tris=900, fine=6.0, grime=0.55)),
    "arrow": (arrow, dict(px=256, ao=0.55, sat=0.88, tris=450, fine=8.0, grime=0.6)),
    "meat_raw": (meat_raw, dict(px=256, ao=0.52, sat=0.92, tris=500, meat="raw")),
    "meat_cooked": (meat_cooked, dict(px=256, ao=0.55, sat=0.90, tris=500, meat="cooked")),
    "stick": (stick, dict(px=256, ao=0.62, sat=0.85, tris=400, fine=5.0, grime=0.75)),
    "fibre": (fibre, dict(px=256, ao=0.60, sat=0.85, tris=700, fine=6.0, grime=0.65)),
    "cord": (cord, dict(px=256, ao=0.58, sat=0.88, tris=1100, fine=7.0, grime=0.55)),
    "lash_cord": (lash_cord, dict(px=256, ao=0.58, sat=0.88, tris=1000, fine=9.0, grime=0.55)),
}


def one(name):
    make, spec = WILD[name]
    props.clear()
    bpy.context.scene.cycles.use_denoising = False
    s = make()
    v = np.array(s.v)
    me = bpy.data.meshes.new(name)
    me.from_pydata([(p[0], -p[2], p[1]) for p in v], [], s.f)
    ca = me.color_attributes.new(name="col", type="FLOAT_COLOR", domain="CORNER")
    for p, c in zip(me.polygons, s.c):
        for i in p.loop_indices:
            ca.data[i].color = (*c, 1)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    if spec.get("meat"):
        paint_meat(o, spec["meat"] == "cooked", sum(map(ord, name)) % 17)
    else:
        made.paint(o, spec, sum(map(ord, name)) % 17)
    props.finish(o, name, dict(dict(tris=99999, sat=1.0, weld=name not in ("fibre",), sharp=180 if name == "fibre" else 42), **spec), ["wild"])


if __name__ == "__main__":
    os.makedirs(props.OUT, exist_ok=True)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    names = list(WILD) if "--all" in args else args
    if not names:
        sys.exit("Usage: blender --background --python assets/made/wild.py -- --all | NAME ...")
    failed = 0
    for n in names:
        try:
            one(n)
        except Exception:
            import traceback
            traceback.print_exc()
            print("FAILED", n, flush=True)
            failed += 1
    if failed:
        sys.exit(1)
