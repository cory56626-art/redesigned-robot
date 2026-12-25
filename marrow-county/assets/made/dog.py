"""Rigged dog breeds and Cycles-baked coat textures matching Marrow County's exact Blender -> Roblox skinned GLB pipeline.

  blender --background --python assets/made/dog.py -- --all | NAME ...

All 4 breeds (dog_hound, dog_shepherd, dog_mastiff, dog_cur) share one analytical UV layout and the exact 26-bone skeleton
driven by Beast.luau (matching goat_ash in assets/beasts.rbxm), so all 8 muted coat textures (black, tan, red, brindle,
merle, grey, white, bicolor) map cleanly onto every breed.

Outputs into build/beasts/:
  dog_<breed>.glb, dog_<breed>.png, dog_<breed>.json
  coat_<name>.png (512x512 Cycles-baked sRGB PNGs)
  coats_grid.png (contact sheet for visual review)
"""
import json, math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PROPS_DIR = os.path.join(HERE, "..", "props")
OUT = os.environ.get("MARROW_BUILD", os.path.join(HERE, "..", "..", "build")) + "/beasts"
sys.path.insert(0, PROPS_DIR)
import props

# 4 distinct working-dog breed silhouettes (game axes: x right, y up, -z front, paws on y = 0)
BREEDS = {
    "dog_hound": dict(
        label="Hound",
        default_coat="red",
        length=3.35,        # rump-to-chest
        shoulder_y=2.30,    # top of withers
        belly_y=1.32,       # lowest chest point
        tuck_y=1.62,        # waist tuck
        chest_w=0.40,
        waist_w=0.30,
        rump_w=0.37,
        leg_sep_f=0.28,     # half-width between front legs
        leg_sep_h=0.29,     # half-width between hind legs
        leg_r=1.00,
        neck_len=0.72,
        neck_r=0.26,
        head_len=0.58,
        head_r=0.26,
        muzzle_len=0.58,
        muzzle_r=0.14,
        ear_style="droop",
        ear_len=0.62,
        ear_w=0.22,
        tail_len=1.45,
        tail_r=0.075,
        tail_lift=0.20,
    ),
    "dog_shepherd": dict(
        label="Shepherd",
        default_coat="bicolor",
        length=3.45,
        shoulder_y=2.42,
        belly_y=1.30,
        tuck_y=1.54,
        chest_w=0.47,
        waist_w=0.36,
        rump_w=0.43,
        leg_sep_f=0.32,
        leg_sep_h=0.33,
        leg_r=1.12,
        neck_len=0.66,
        neck_r=0.31,
        head_len=0.60,
        head_r=0.29,
        muzzle_len=0.50,
        muzzle_r=0.16,
        ear_style="prick",
        ear_len=0.44,
        ear_w=0.19,
        tail_len=1.55,
        tail_r=0.125,
        tail_lift=-0.12,
    ),
    "dog_mastiff": dict(
        label="Mastiff",
        default_coat="brindle",
        length=3.68,
        shoulder_y=2.60,
        belly_y=1.22,
        tuck_y=1.46,
        chest_w=0.60,
        waist_w=0.48,
        rump_w=0.55,
        leg_sep_f=0.42,
        leg_sep_h=0.42,
        leg_r=1.38,
        neck_len=0.56,
        neck_r=0.40,
        head_len=0.64,
        head_r=0.36,
        muzzle_len=0.38,
        muzzle_r=0.24,
        ear_style="fold",
        ear_len=0.38,
        ear_w=0.22,
        tail_len=1.35,
        tail_r=0.115,
        tail_lift=-0.05,
    ),
    "dog_cur": dict(
        label="Cur",
        default_coat="merle",
        length=2.65,
        shoulder_y=1.74,
        belly_y=0.90,
        tuck_y=1.08,
        chest_w=0.38,
        waist_w=0.30,
        rump_w=0.36,
        leg_sep_f=0.26,
        leg_sep_h=0.27,
        leg_r=0.95,
        neck_len=0.46,
        neck_r=0.24,
        head_len=0.48,
        head_r=0.25,
        muzzle_len=0.38,
        muzzle_r=0.135,
        ear_style="semi",
        ear_len=0.32,
        ear_w=0.16,
        tail_len=0.92,
        tail_r=0.088,
        tail_lift=0.32,
    ),
}

# 8 grounded, muted, rain-worn rural coat definitions (RGB linear-ish values fed into Cycles texture baking)
COATS = {
    "black": dict(base=(0.055, 0.052, 0.050), belly=(0.095, 0.082, 0.072), dark=(0.025, 0.024, 0.024), pattern="points", points=(0.14, 0.095, 0.060)),
    "tan": dict(base=(0.44, 0.32, 0.19), belly=(0.56, 0.45, 0.31), dark=(0.12, 0.09, 0.07), pattern="mask"),
    "red": dict(base=(0.35, 0.145, 0.075), belly=(0.54, 0.42, 0.29), dark=(0.17, 0.075, 0.040), pattern="socks"),
    "brindle": dict(base=(0.24, 0.16, 0.095), belly=(0.33, 0.24, 0.15), dark=(0.055, 0.040, 0.030), pattern="brindle"),
    "merle": dict(base=(0.30, 0.31, 0.32), belly=(0.42, 0.40, 0.37), dark=(0.065, 0.068, 0.075), pattern="merle", points=(0.36, 0.24, 0.14)),
    "grey": dict(base=(0.26, 0.265, 0.26), belly=(0.47, 0.46, 0.42), dark=(0.10, 0.105, 0.11), pattern="wolf"),
    "white": dict(base=(0.56, 0.54, 0.49), belly=(0.64, 0.61, 0.55), dark=(0.27, 0.24, 0.21), pattern="cream"),
    "bicolor": dict(base=(0.38, 0.24, 0.125), belly=(0.46, 0.33, 0.19), dark=(0.042, 0.040, 0.038), pattern="saddle"),
}


def to_blender(p):
    """Game (x right, y up, -z front) -> Blender (x right, +y front, z up)."""
    return (float(p[0]), -float(p[2]), float(p[1]))


class DogMesh:
    """Builds dog mesh geometry with exact analytical UVs and per-vertex 26-bone weights."""

    def __init__(self):
        self.v = []
        self.f = []
        self.uvs = []      # per face-loop list of (u, v)
        self.weights = []  # per vertex dict {bone: weight}

    def add_vert(self, p, w):
        idx = len(self.v)
        self.v.append(np.asarray(p, float))
        self.weights.append(dict(w))
        return idx

    def add_face(self, idxs, uv_list):
        self.f.append(list(idxs))
        self.uvs.append(list(uv_list))

    def tube_uv(self, rings, ring_weights, u_vals, v_vals, closed=True, cap_start=None, cap_end=None, cap_uv_s=None, cap_uv_e=None):
        """Connect rings[k][i] with exact analytical UVs. v_vals has len == sides + 1 (wrap seam)."""
        n = len(rings)
        sides = len(rings[0])
        ids = []
        for k in range(n):
            row = []
            for i in range(sides):
                row.append(self.add_vert(rings[k][i], ring_weights[k][i]))
            ids.append(row)
        for k in range(n - 1):
            for i in range(sides):
                i2 = (i + 1) % sides
                va, vb = v_vals[i], v_vals[i + 1]
                ua, ub = u_vals[k], u_vals[k + 1]
                # Outward winding (matches CCW rings)
                self.add_face([ids[k][i], ids[k][i2], ids[k + 1][i2], ids[k + 1][i]], [(ua, va), (ua, vb), (ub, vb), (ub, va)])
        if cap_start is not None:
            wavg = {}
            for rw in ring_weights[0]:
                for bn, wt in rw.items():
                    wavg[bn] = wavg.get(bn, 0.0) + wt / sides
            c = self.add_vert(cap_start, wavg)
            cuv = cap_uv_s or (u_vals[0], 0.5 * (v_vals[0] + v_vals[-1]))
            for i in range(sides):
                i2 = (i + 1) % sides
                self.add_face([c, ids[0][i2], ids[0][i]], [cuv, (u_vals[0], v_vals[i + 1]), (u_vals[0], v_vals[i])])
        if cap_end is not None:
            wavg = {}
            for rw in ring_weights[-1]:
                for bn, wt in rw.items():
                    wavg[bn] = wavg.get(bn, 0.0) + wt / sides
            c = self.add_vert(cap_end, wavg)
            cuv = cap_uv_e or (u_vals[-1], 0.5 * (v_vals[0] + v_vals[-1]))
            for i in range(sides):
                i2 = (i + 1) % sides
                self.add_face([c, ids[-1][i], ids[-1][i2]], [cuv, (u_vals[-1], v_vals[i]), (u_vals[-1], v_vals[i + 1])])


def mix_w(pairs):
    """Normalize a list of (bone_name, weight) tuples."""
    d = {}
    for bn, wt in pairs:
        if wt > 1e-4:
            d[bn] = d.get(bn, 0.0) + wt
    tot = sum(d.values()) or 1.0
    return {k: v / tot for k, v in d.items()}


def spine_w(t):
    """Smooth torso weight from rump (t=0) through pelvis/spine/chest to neck (t=1)."""
    if t < 0.22:
        k = t / 0.22
        return mix_w([("Pelvis", 1.0 - 0.35 * k), ("Spine", 0.35 * k)])
    elif t < 0.52:
        k = (t - 0.22) / 0.30
        return mix_w([("Pelvis", 0.65 * (1 - k)), ("Spine", 0.35 + 0.45 * math.sin(k * math.pi)), ("Chest", 0.65 * k)])
    elif t < 0.78:
        k = (t - 0.52) / 0.26
        return mix_w([("Spine", 0.35 * (1 - k)), ("Chest", 0.65 + 0.35 * k)])
    elif t < 0.90:
        k = (t - 0.78) / 0.12
        return mix_w([("Chest", 1.0 - 0.7 * k), ("Neck", 0.7 * k)])
    else:
        k = (t - 0.90) / 0.10
        return mix_w([("Chest", 0.3 * (1 - k)), ("Neck", 0.7 * (1 - 0.65 * k)), ("Neck2", 0.65 * k)])


def frame_ring(center, fwd, rx, ry_top, ry_bot, sides, bulge=0.0):
    """Cross-section ring in game space perpendicular to fwd (fwd is approximately -Z)."""
    fwd = np.asarray(fwd, float)
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0]))
    if np.linalg.norm(right) < 1e-4:
        right = np.array([1.0, 0.0, 0.0])
    else:
        right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    up /= np.linalg.norm(up)
    pts = []
    # angle a=0 at bottom (-up), pi/2 right (+right), pi top (+up), 3pi/2 left (-right)
    for i in range(sides):
        a = 2 * math.pi * i / sides
        sx = math.sin(a)
        cy = -math.cos(a)
        ry = ry_top if cy >= 0 else ry_bot
        # slight muscular shoulder/rib fullness
        wmul = 1.0 + bulge * (sx * sx) * (0.6 if cy < 0 else 1.0)
        pts.append(np.asarray(center, float) + right * (sx * rx * wmul) + up * (cy * ry))
    return pts


def build_breed(name, spec):
    dm = DogMesh()
    L = spec["length"]
    sh = spec["shoulder_y"]
    by = spec["belly_y"]
    ty = spec["tuck_y"]
    cw, ww, rw = spec["chest_w"], spec["waist_w"], spec["rump_w"]
    lsf, lsh = spec["leg_sep_f"], spec["leg_sep_h"]
    lr = spec["leg_r"]
    nlen, nr = spec["neck_len"], spec["neck_r"]
    hlen, hr = spec["head_len"], spec["head_r"]
    mlen, mr = spec["muzzle_len"], spec["muzzle_r"]
    tlen, tr, tlift = spec["tail_len"], spec["tail_r"], spec["tail_lift"]

    z_rump = L * 0.48
    z_chest = -L * 0.42
    top_rump = sh - 0.14
    top_mid = sh - 0.16
    top_withers = sh + 0.06

    # Define skeleton joint positions in game axes (x right, y up, -z front)
    pelvis_p = np.array([0.0, top_rump - 0.36, z_rump - 0.22])
    spine_p = np.array([0.0, top_mid - 0.36, z_rump * 0.35 + z_chest * 0.15])
    chest_p = np.array([0.0, sh - 0.46, z_chest + 0.22])
    neck_p = np.array([0.0, sh - 0.16, z_chest - 0.12])
    neck2_p = neck_p + np.array([0.0, nlen * 0.48, -nlen * 0.36])
    head_p = neck2_p + np.array([0.0, nlen * 0.42, -nlen * 0.32])
    muzzle_tip = head_p + np.array([0.0, -hr * 0.22, -(hlen * 0.55 + mlen)])
    jaw_p = head_p + np.array([0.0, -hr * 0.52, -hlen * 0.20])
    jaw_tip = jaw_p + np.array([0.0, -0.04, -(mlen + hlen * 0.22)])
    tail_root = np.array([0.0, top_rump - 0.22, z_rump + 0.02])
    tail_tip = tail_root + np.array([0.0, tlift * tlen - 0.18 * tlen, tlen * 0.92])

    # 1. TORSO + NECK (continuous 13-ring sculpted canine body, 14 sides)
    t_sections = [
        # (u_t, center_y, z, rx, ry_top, ry_bot, fwd_y, bulge)
        (0.00, top_rump - 0.44, z_rump + 0.14, rw * 0.45, 0.20, 0.22, 0.0, 0.0),
        (0.08, top_rump - 0.36, z_rump - 0.08, rw * 0.94, 0.36, 0.42, 0.0, 0.06),
        (0.20, top_rump - 0.34, z_rump - 0.48, rw * 1.04, 0.38, 0.46, 0.0, 0.06),
        (0.35, (top_mid + ty) * 0.50, z_rump - 0.98, ww * 0.98, 0.34, (top_mid - ty) * 0.50, 0.0, 0.0),
        (0.49, (top_mid + ty) * 0.49 + 0.02, 0.04, ww * 1.06, 0.37, (top_mid - ty) * 0.56 + 0.08, 0.0, 0.02),
        (0.61, (sh + by) * 0.49, z_chest + 0.86, cw * 0.98, 0.44, (sh - by) * 0.56, 0.0, 0.09),
        (0.71, (sh + by) * 0.49, z_chest + 0.34, cw * 1.05, 0.50, (sh - by) * 0.58, 0.0, 0.11),
        (0.79, sh - 0.40, z_chest - 0.06, cw * 0.88, 0.46, 0.48, 0.14, 0.06),
        (0.85, neck_p[1] + 0.06, neck_p[2] - 0.02, nr * 1.18, nr * 1.22, nr * 1.14, 0.50, 0.02),
        (0.92, neck2_p[1], neck2_p[2], nr * 0.96, nr * 0.98, nr * 0.95, 0.52, 0.0),
        (1.00, head_p[1] - hr * 0.16, head_p[2] + hlen * 0.24, nr * 0.84, nr * 0.86, nr * 0.82, 0.40, 0.0),
    ]
    sides_t = 14
    t_rings, t_ws, t_us = [], [], []
    for ut, cy, cz, rx, ryt, ryb, fy, bl in t_sections:
        ring = frame_ring((0.0, cy, cz), (0.0, fy, -1.0), rx, ryt, ryb, sides_t, bulge=bl)
        t_rings.append(ring)
        t_ws.append([spine_w(ut) for _ in range(sides_t)])
        t_us.append(0.02 + 0.52 * ut)
    v_torso = [0.52 + 0.44 * (i / sides_t) for i in range(sides_t + 1)]
    dm.tube_uv(
        t_rings, t_ws, t_us, v_torso,
        cap_start=np.array([0.0, top_rump - 0.44, z_rump + 0.20]),
        cap_end=np.array([0.0, head_p[1] - hr * 0.14, head_p[2] + hlen * 0.10]),
    )

    # 2. HEAD + SNOUT + NOSE (12 sides, full rounded cranium & tapered muzzle)
    sides_h = 12
    h_sections = [
        (0.00, head_p + np.array([0.0, -0.01, hlen * 0.46]), hr * 0.78, hr * 0.74, hr * 0.72),
        (0.18, head_p + np.array([0.0, 0.05, hlen * 0.18]), hr * 1.06, hr * 1.00, hr * 0.86),
        (0.40, head_p + np.array([0.0, 0.03, -hlen * 0.16]), hr * 0.96, hr * 0.92, hr * 0.74),  # brow/cheeks
        (0.55, head_p + np.array([0.0, -hr * 0.14, -hlen * 0.42]), mr * 1.24, mr * 1.02, mr * 0.78),  # stop
        (0.75, head_p + np.array([0.0, -hr * 0.17, -(hlen * 0.46 + mlen * 0.52)]), mr * 1.02, mr * 0.86, mr * 0.70),
        (0.90, head_p + np.array([0.0, -hr * 0.18, -(hlen * 0.46 + mlen * 0.88)]), mr * 0.88, mr * 0.74, mr * 0.60),
        (1.00, muzzle_tip + np.array([0.0, 0.02, 0.0]), mr * 0.60, mr * 0.52, mr * 0.44),
    ]
    h_rings, h_ws, h_us = [], [], []
    for uh, hc, hx, hyt, hyb in h_sections:
        ring = frame_ring(hc, (0.0, -0.05, -1.0), hx, hyt, hyb, sides_h)
        h_rings.append(ring)
        wt = mix_w([("Neck2", 0.35), ("Head", 0.65)]) if uh < 0.12 else {"Head": 1.0}
        h_ws.append([wt for _ in range(sides_h)])
        h_us.append(0.58 + 0.38 * uh)
    v_head = [0.56 + 0.40 * (i / sides_h) for i in range(sides_h + 1)]
    dm.tube_uv(
        h_rings, h_ws, h_us, v_head,
        cap_start=head_p + np.array([0.0, 0.0, hlen * 0.52]),
        cap_end=muzzle_tip + np.array([0.0, 0.01, -0.04]),
        cap_uv_e=(0.95, 0.76),
    )

    # 3. LOWER JAW (seated flush under upper muzzle, opens cleanly on Jaw bone!)
    jaw_p = head_p + np.array([0.0, -hr * 0.30, -hlen * 0.14])
    jaw_tip = muzzle_tip + np.array([0.0, -mr * 0.34, 0.06])
    sides_j = 8
    j_rings = [
        frame_ring(jaw_p + np.array([0.0, 0.04, 0.06]), (0.0, -0.03, -1.0), mr * 1.04, mr * 0.52, mr * 0.58, sides_j),
        frame_ring(jaw_p * 0.45 + jaw_tip * 0.55 + np.array([0.0, 0.04, 0.0]), (0.0, -0.03, -1.0), mr * 0.88, mr * 0.44, mr * 0.50, sides_j),
        frame_ring(jaw_tip + np.array([0.0, 0.03, 0.0]), (0.0, -0.03, -1.0), mr * 0.64, mr * 0.32, mr * 0.38, sides_j),
    ]
    j_ws = [[{"Jaw": 1.0} for _ in range(sides_j)] for _ in j_rings]
    dm.tube_uv(j_rings, j_ws, [0.60, 0.74, 0.88], [0.40 + 0.12 * (i / sides_j) for i in range(sides_j + 1)],
               cap_start=jaw_p + np.array([0.0, 0.04, 0.10]), cap_end=jaw_tip + np.array([0.0, 0.02, -0.01]))

    # 4. EYES (dark glossy beads in UV [0.92..0.98, 0.40..0.48])
    for side in (-1.0, 1.0):
        ec = head_p + np.array([side * hr * 0.76, hr * 0.22, -hlen * 0.28])
        er = 0.056 if name != "dog_cur" else 0.048
        erings = [
            frame_ring(ec + np.array([0.0, 0.0, er * 0.85]), (0, 0, -1), er * 0.5, er * 0.5, er * 0.5, 6),
            frame_ring(ec, (0, 0, -1), er, er, er, 6),
            frame_ring(ec + np.array([0.0, 0.0, -er * 0.85]), (0, 0, -1), er * 0.5, er * 0.5, er * 0.5, 6),
        ]
        ews = [[{"Head": 1.0} for _ in range(6)] for _ in erings]
        dm.tube_uv(erings, ews, [0.92, 0.95, 0.98], [0.40 + 0.08 * (i / 6) for i in range(7)],
                   cap_start=ec + np.array([0.0, 0.0, er]), cap_end=ec + np.array([0.0, 0.0, -er]),
                   cap_uv_s=(0.95, 0.44), cap_uv_e=(0.95, 0.44))

    # 5. EARS (distinct per breed, soft rounded silhouettes driven by EarL / EarR!)
    ear_bones = {}
    est = spec["ear_style"]
    elen, ew = spec["ear_len"], spec["ear_w"]
    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        bn = "Ear" + sname
        base = head_p + np.array([sgn * hr * 0.66, hr * 0.68, hlen * 0.14])
        if est == "prick":
            mid = base + np.array([sgn * 0.05, elen * 0.54, -0.04])
            tip = base + np.array([sgn * 0.08, elen * 1.02, -0.06])
            w_m, t_m = ew * 1.08, 0.052
        elif est == "semi":
            mid = base + np.array([sgn * 0.09, elen * 0.62, -0.03])
            tip = base + np.array([sgn * 0.21, elen * 0.82, -0.14])
            w_m, t_m = ew * 1.02, 0.046
        elif est == "fold":
            mid = base + np.array([sgn * 0.19, -elen * 0.28, -0.06])
            tip = base + np.array([sgn * 0.15, -elen * 0.82, -0.12])
            w_m, t_m = ew * 1.25, 0.052
        else:  # droop (hound)
            mid = base + np.array([sgn * 0.22, -elen * 0.36, -0.03])
            tip = base + np.array([sgn * 0.16, -elen * 0.86, -0.06])
            w_m, t_m = ew * 1.48, 0.048
        ear_bones[bn] = (base, tip)
        er_rings = []
        for idx_k, (pt, sc) in enumerate([(base, 0.95), (mid, 0.96), (tip, 0.32)]):
            ring = []
            for i in range(6):
                a = 2 * math.pi * i / 6
                rx = math.cos(a) * t_m * sc
                rz = math.sin(a) * w_m * 0.60 * sc
                ring.append(pt + np.array([rx, 0.0, rz]))
            er_rings.append(ring)
        ear_ws = [[{bn: 1.0} for _ in range(6)] for _ in er_rings]
        u_ear = [0.04, 0.14, 0.24]
        v_ear = [0.24 + 0.24 * (i / 6) for i in range(7)]
        dm.tube_uv(er_rings, ear_ws, u_ear, v_ear, cap_start=base, cap_end=tip)

    # 6. TAIL (driven by Tail bone!)
    sides_tl = 8
    tl_pts = [
        tail_root + np.array([0.0, 0.0, -0.10]),
        tail_root + np.array([0.0, (tlift * 0.42 - 0.10) * tlen, tlen * 0.36]),
        tail_root + np.array([0.0, (tlift * 0.82 - 0.16) * tlen, tlen * 0.72]),
        tail_tip,
    ]
    tl_rads = [tr * 1.18, tr * 1.00, tr * 0.70, tr * 0.28]
    tl_rings, tl_ws = [], []
    for k, (tp, rd) in enumerate(zip(tl_pts, tl_rads)):
        ring = []
        for i in range(sides_tl):
            a = 2 * math.pi * i / sides_tl
            ring.append(tp + np.array([math.cos(a) * rd, math.sin(a) * rd, 0.0]))
        tl_rings.append(ring)
        wt = mix_w([("Pelvis", 0.35), ("Tail", 0.65)]) if k == 0 else {"Tail": 1.0}
        tl_ws.append([wt for _ in range(sides_tl)])
    dm.tube_uv(tl_rings, tl_ws, [0.30, 0.38, 0.46, 0.54], [0.24 + 0.24 * (i / sides_tl) for i in range(sides_tl + 1)],
               cap_start=tail_root + np.array([0.0, 0.0, -0.14]), cap_end=tail_tip + np.array([0.0, 0.0, 0.04]))

    # 7. FOUR LEGS (front: Clav->UpArm->LoArm->Hand->Toe, hind: Thigh->Calf->Foot->Hoof)
    def build_leg(pts, rads, bnames, u0, u1):
        sides_l = 10
        rings, ws = [], []
        n = len(pts)
        for k in range(n):
            p = pts[k]
            rx, rz = rads[k]
            ring = []
            for i in range(sides_l):
                a = 2 * math.pi * i / sides_l
                ox, oz = math.cos(a) * rx, math.sin(a) * rz
                if k == n - 1:  # distinct flat paw pad extending forward
                    oz = oz * 1.32 - rz * 0.55
                ring.append(p + np.array([ox, 0.0, oz]))
            rings.append(ring)
            if k == 0:
                ws.append([mix_w([(bnames[0], 0.72), (bnames[1], 0.28)]) for _ in range(sides_l)])
            elif k < n - 1:
                b_prev = bnames[min(k - 1, len(bnames) - 1)]
                b_cur = bnames[min(k, len(bnames) - 1)]
                ws.append([mix_w([(b_prev, 0.38), (b_cur, 0.62)]) for _ in range(sides_l)])
            else:
                ws.append([{bnames[-1]: 1.0} for _ in range(sides_l)])
        v_band = [0.02 + 0.18 * (1.0 - k / (n - 1)) for k in range(n)]
        ids = [[dm.add_vert(rings[k][i], ws[k][i]) for i in range(sides_l)] for k in range(n)]
        for k in range(n - 1):
            for i in range(sides_l):
                i2 = (i + 1) % sides_l
                ua = u0 + (u1 - u0) * (i / sides_l)
                ub = u0 + (u1 - u0) * ((i + 1) / sides_l)
                dm.add_face([ids[k][i], ids[k + 1][i], ids[k + 1][i2], ids[k][i2]],
                            [(ua, v_band[k]), (ua, v_band[k + 1]), (ub, v_band[k + 1]), (ub, v_band[k])])
        # Top cap tucked inside torso + bottom paw cap
        c_top = dm.add_vert(pts[0] + np.array([0.0, 0.08, 0.0]), {bnames[0]: 1.0})
        c_bot = dm.add_vert(pts[-1] + np.array([0.0, 0.0, -rads[-1][1] * 0.45]), {bnames[-1]: 1.0})
        for i in range(sides_l):
            i2 = (i + 1) % sides_l
            dm.add_face([c_top, ids[0][i], ids[0][i2]], [(u0, 0.20), (u1, 0.20), (u0, 0.20)])
            dm.add_face([c_bot, ids[-1][i2], ids[-1][i]], [(u0, 0.02), (u1, 0.02), (u0, 0.02)])

    leg_bones = {}
    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        # Front leg (shoulder well tucked into chest, soft elbow angle)
        clav = np.array([sgn * lsf * 0.62, sh - 0.36, z_chest + 0.30])
        shoulder = np.array([sgn * lsf * 0.94, sh - 0.68, z_chest + 0.22])
        elbow = np.array([sgn * lsf * 0.96, by - 0.08, z_chest + 0.42])
        wrist = np.array([sgn * lsf * 0.95, 0.22, z_chest + 0.36])
        paw_f = np.array([sgn * lsf * 0.95, 0.04, z_chest + 0.28])
        leg_bones["Clav" + sname] = (clav, shoulder)
        leg_bones["UpArm" + sname] = (shoulder, elbow)
        leg_bones["LoArm" + sname] = (elbow, wrist)
        leg_bones["Hand" + sname] = (wrist, paw_f)
        leg_bones["Toe" + sname] = (paw_f, paw_f + np.array([0.0, -0.04, -0.14]))
        u0f, u1f = (0.02, 0.23) if sgn < 0 else (0.26, 0.47)
        build_leg(
            [clav, shoulder, elbow, wrist, paw_f],
            [(0.20 * lr, 0.26 * lr), (0.18 * lr, 0.23 * lr), (0.135 * lr, 0.155 * lr), (0.105 * lr, 0.115 * lr), (0.135 * lr, 0.155 * lr)],
            ["Clav" + sname, "UpArm" + sname, "LoArm" + sname, "Hand" + sname, "Toe" + sname],
            u0f, u1f,
        )

        # Hind leg (broad muscular thigh tucked inside rump, natural soft canine stifle/hock curve)
        hip = np.array([sgn * lsh * 0.72, top_rump - 0.46, z_rump - 0.28])
        mid_thigh = np.array([sgn * lsh * 0.95, (top_rump - 0.46 + by) * 0.50, z_rump - 0.36])
        stifle = np.array([sgn * lsh * 0.98, by - 0.02, z_rump - 0.42])
        hock = np.array([sgn * lsh * 0.96, sh * 0.34, z_rump - 0.06])
        paw_h = np.array([sgn * lsh * 0.95, 0.04, z_rump - 0.14])
        leg_bones["Thigh" + sname] = (hip, stifle)
        leg_bones["Calf" + sname] = (stifle, hock)
        leg_bones["Foot" + sname] = (hock, paw_h)
        leg_bones["Hoof" + sname] = (paw_h, paw_h + np.array([0.0, -0.04, -0.14]))
        u0h, u1h = (0.52, 0.72) if sgn < 0 else (0.75, 0.96)
        build_leg(
            [hip, mid_thigh, stifle, hock, paw_h],
            [(0.22 * lr, 0.30 * lr), (0.21 * lr, 0.28 * lr), (0.165 * lr, 0.21 * lr), (0.115 * lr, 0.13 * lr), (0.135 * lr, 0.155 * lr)],
            ["Thigh" + sname, "Thigh" + sname, "Calf" + sname, "Foot" + sname, "Hoof" + sname],
            u0h, u1h,
        )

    # Assemble exact 26-bone skeleton (matching goat_ash in assets/beasts.rbxm)
    bones = [
        ("Pelvis", None, pelvis_p, spine_p),
        ("Spine", "Pelvis", spine_p, chest_p),
        ("Chest", "Spine", chest_p, neck_p),
        ("Neck", "Chest", neck_p, neck2_p),
        ("Neck2", "Neck", neck2_p, head_p),
        ("Head", "Neck2", head_p, muzzle_tip),
        ("EarL", "Head", ear_bones["EarL"][0], ear_bones["EarL"][1]),
        ("EarR", "Head", ear_bones["EarR"][0], ear_bones["EarR"][1]),
        ("Jaw", "Head", jaw_p, jaw_tip),
        ("Tail", "Pelvis", tail_root, tail_tip),
    ]
    for sname in ("L", "R"):
        bones += [
            ("Clav" + sname, "Chest", leg_bones["Clav" + sname][0], leg_bones["Clav" + sname][1]),
            ("UpArm" + sname, "Clav" + sname, leg_bones["UpArm" + sname][0], leg_bones["UpArm" + sname][1]),
            ("LoArm" + sname, "UpArm" + sname, leg_bones["LoArm" + sname][0], leg_bones["LoArm" + sname][1]),
            ("Hand" + sname, "LoArm" + sname, leg_bones["Hand" + sname][0], leg_bones["Hand" + sname][1]),
            ("Toe" + sname, "Hand" + sname, leg_bones["Toe" + sname][0], leg_bones["Toe" + sname][1]),
            ("Thigh" + sname, "Pelvis", leg_bones["Thigh" + sname][0], leg_bones["Thigh" + sname][1]),
            ("Calf" + sname, "Thigh" + sname, leg_bones["Calf" + sname][0], leg_bones["Calf" + sname][1]),
            ("Foot" + sname, "Calf" + sname, leg_bones["Foot" + sname][0], leg_bones["Foot" + sname][1]),
            ("Hoof" + sname, "Foot" + sname, leg_bones["Hoof" + sname][0], leg_bones["Hoof" + sname][1]),
        ]
    assert len(bones) == 28, len(bones)
    return dm, bones


def make_scene_obj(name, dm, bones):
    me = bpy.data.meshes.new(name)
    verts = [to_blender(p) for p in dm.v]
    me.from_pydata(verts, [], dm.f)
    for p in me.polygons:
        p.use_smooth = True
    uv_layer = me.uv_layers.new(name="UVMap")
    for poly, loop_uvs in zip(me.polygons, dm.uvs):
        for li, uv in zip(poly.loop_indices, loop_uvs):
            uv_layer.data[li].uv = uv
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)

    # Create vertex groups & assign weights
    vgs = {bn: ob.vertex_groups.new(name=bn) for bn, _, _, _ in bones}
    for vi, wd in enumerate(dm.weights):
        for bn, wt in wd.items():
            if wt > 1e-4:
                vgs[bn].add([vi], wt, "REPLACE")

    # Build Armature matching goat_ash bone hierarchy
    arm = bpy.data.armatures.new(name + "_Arm")
    rig = bpy.data.objects.new(name + "_Rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = {}
    for bn, parent, h, t in bones:
        eb = arm.edit_bones.new(bn)
        eb.head = Vector(to_blender(h))
        eb.tail = Vector(to_blender(t))
        if (eb.tail - eb.head).length < 0.04:
            eb.tail = eb.head + Vector((0.0, 0.08, 0.0))
        if parent:
            eb.parent = ebs[parent]
        ebs[bn] = eb
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    ob.parent = rig
    return ob, rig


def bake_coat_image(ob, coat_name, coat_spec, px=512):
    """Cycles-bake a muted rain-worn coat texture using the shared analytical UV layout."""
    # Procedural base coat computed directly on the shared UV grid (deterministic, sharp nose/eyes/saddle/stripes)
    # Then multiplied by Cycles-baked Ambient Occlusion for grounded Marrow County crevice shading!
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)

    # Bake AO pass
    ao_img = bpy.data.images.new(f"ao_{coat_name}", px, px)
    mat = bpy.data.materials.new(f"mat_ao_{coat_name}")
    mat.use_nodes = True
    nt = mat.node_tree
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = ao_img
    nt.nodes.active = n
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    bpy.context.scene.cycles.samples = 16
    bpy.context.scene.world = bpy.context.scene.world or bpy.data.worlds.new("w")
    bpy.ops.object.bake(type="AO", margin=6)
    ao_arr = np.empty(px * px * 4, np.float32)
    ao_img.pixels.foreach_get(ao_arr)
    ao = ao_arr.reshape(px, px, 4)[..., 0]  # (row=v, col=u)

    # Synthesize analytical coat albedo matching our exact UV regions
    u = np.linspace(0.0, 1.0, px, dtype=np.float32)[None, :]  # (1, px)
    v = np.linspace(0.0, 1.0, px, dtype=np.float32)[:, None]  # (px, 1)

    base = np.array(coat_spec["base"], np.float32)
    belly = np.array(coat_spec["belly"], np.float32)
    dark = np.array(coat_spec["dark"], np.float32)
    points = np.array(coat_spec.get("points", coat_spec["belly"]), np.float32)
    pat = coat_spec["pattern"]

    col = np.broadcast_to(base, (px, px, 3)).copy()

    # Isotropic hashed value noise for natural short-hair fur grain (no diagonal corduroy stripes)
    rng_np = np.random.default_rng(1337)
    def vnoise(res):
        g = rng_np.random((res, res)).astype(np.float32)
        yy = np.linspace(0, res - 1e-4, px, dtype=np.float32)
        xx = np.linspace(0, res - 1e-4, px, dtype=np.float32)
        yi = np.floor(yy).astype(np.int32)
        xi = np.floor(xx).astype(np.int32)
        yf = (yy - yi)[:, None]
        xf = (xx - xi)[None, :]
        yi2 = (yi + 1) % res
        xi2 = (xi + 1) % res
        a = g[yi[:, None], xi[None, :]]
        b = g[yi[:, None], xi2[None, :]]
        c = g[yi2[:, None], xi[None, :]]
        d = g[yi2[:, None], xi2[None, :]]
        top = a * (1 - xf) + b * xf
        bot = c * (1 - xf) + d * xf
        return top * (1 - yf) + bot * yf

    def fbm(fx, fy, seed=1.0):
        # Smooth organic blob noise for merle/mottle patches
        res = max(8, min(64, int(fx * 0.8)))
        return 0.65 * vnoise(res) + 0.35 * vnoise(min(128, res * 2))

    fur = 0.86 + 0.24 * (0.55 * vnoise(96) + 0.45 * vnoise(192))

    # Region masks
    in_torso = (u >= 0.0) & (u <= 0.56) & (v >= 0.50) & (v <= 0.98)
    in_head = (u >= 0.56) & (u <= 0.99) & (v >= 0.54) & (v <= 0.99)
    in_jaw = (u >= 0.56) & (u <= 0.91) & (v >= 0.38) & (v <= 0.53)
    in_ear = (u >= 0.0) & (u <= 0.28) & (v >= 0.22) & (v <= 0.50)
    in_tail = (u >= 0.28) & (u <= 0.56) & (v >= 0.22) & (v <= 0.50)
    in_legs = (v >= 0.0) & (v <= 0.22)
    in_eyes = (u >= 0.91) & (u <= 1.0) & (v >= 0.38) & (v <= 0.50)

    # Dorsal weight (1 on top spine/back, 0 on belly)
    back_t = np.clip(1.0 - np.abs(v - 0.74) / 0.22, 0.0, 1.0)
    # Apply subtle belly lightening on torso
    m = in_torso[..., None]
    torso_col = belly[None, None, :] * (1.0 - back_t[..., None]) + base[None, None, :] * back_t[..., None]
    col = np.where(m, torso_col, col)

    # Apply coat-specific markings
    if pat == "saddle":
        saddle = np.clip((back_t - 0.22) / 0.20, 0.0, 1.0) * np.clip(1.0 - np.abs(u - 0.27) / 0.25, 0.0, 1.0)
        col = np.where(in_torso[..., None], col * (1.0 - saddle[..., None]) + dark[None, None, :] * saddle[..., None], col)
        # Black ears & tail upper side
        col = np.where(in_ear[..., None], dark * 1.15, col)
        col = np.where(in_tail[..., None], col * 0.45 + dark * 0.55, col)
        # Dark muzzle mask
        mask = np.clip((u - 0.74) / 0.14, 0.0, 1.0)
        col = np.where(in_head[..., None], col * (1.0 - 0.75 * mask[..., None]) + dark[None, None, :] * (0.75 * mask[..., None]), col)
    elif pat == "mask":
        mask = np.clip((u - 0.75) / 0.13, 0.0, 1.0)
        col = np.where(in_head[..., None], col * (1.0 - 0.8 * mask[..., None]) + dark[None, None, :] * (0.8 * mask[..., None]), col)
        ear_tip = np.clip((u - 0.11) / 0.12, 0.0, 1.0)
        col = np.where(in_ear[..., None], base * (1.0 - 0.65 * ear_tip[..., None]) + dark * (0.65 * ear_tip[..., None]), col)
    elif pat == "socks":
        sock = np.clip((0.085 - v) / 0.045, 0.0, 1.0)
        col = np.where(in_legs[..., None], base * (1.0 - sock[..., None]) + belly * sock[..., None], col)
        ear_d = np.clip((u - 0.10) / 0.12, 0.0, 1.0)
        col = np.where(in_ear[..., None], base * (1.0 - 0.4 * ear_d[..., None]) + dark * (0.4 * ear_d[..., None]), col)
    elif pat == "brindle":
        stripes = np.clip((np.sin(u * 68.0 + np.sin(v * 22.0) * 1.8) + 0.15) * 1.2, 0.0, 1.0)
        col = col * (1.0 - 0.62 * stripes[..., None]) + dark[None, None, :] * (0.62 * stripes[..., None])
        mask = np.clip((u - 0.77) / 0.12, 0.0, 1.0)
        col = np.where(in_head[..., None], col * (1.0 - 0.75 * mask[..., None]) + dark * (0.75 * mask[..., None]), col)
    elif pat == "merle":
        dapple = np.clip((fbm(24.0, 26.0, 4.1) - 0.46) * 3.2, 0.0, 1.0)
        col = col * (1.0 - 0.78 * dapple[..., None]) + dark[None, None, :] * (0.78 * dapple[..., None])
        # Subtle tan points on lower legs & jaw
        pt_leg = np.clip((0.11 - v) / 0.05, 0.0, 1.0)
        col = np.where(in_legs[..., None], col * (1.0 - 0.7 * pt_leg[..., None]) + points * (0.7 * pt_leg[..., None]), col)
        col = np.where(in_jaw[..., None], points * 0.9, col)
    elif pat == "wolf":
        saddle = np.clip((back_t - 0.15) / 0.35, 0.0, 1.0)
        col = np.where(in_torso[..., None], belly * (1.0 - saddle[..., None]) + dark * (0.55 * saddle[..., None]) + base * (0.45 * saddle[..., None]), col)
        col = np.where(in_tail[..., None], base * 0.55 + dark * 0.45, col)
    elif pat == "cream":
        ear_s = np.clip((u - 0.08) / 0.14, 0.0, 1.0)
        col = np.where(in_ear[..., None], base * (1.0 - 0.5 * ear_s[..., None]) + dark * (0.5 * ear_s[..., None]), col)
    elif pat == "points":
        pt_leg = np.clip((0.095 - v) / 0.04, 0.0, 1.0)
        col = np.where(in_legs[..., None], col * (1.0 - 0.8 * pt_leg[..., None]) + points * (0.8 * pt_leg[..., None]), col)
        col = np.where(in_jaw[..., None], points * 0.85, col)

    # Dark wet nose leather & dark eyes (all coats!)
    nose_m = in_head & (u >= 0.90)
    col = np.where(nose_m[..., None], np.array([0.025, 0.023, 0.024], np.float32), col)
    col = np.where(in_eyes[..., None], np.array([0.015, 0.014, 0.016], np.float32), col)

    # Fur grain + Cycles AO shading + slight rain-worn desaturation
    col *= fur[..., None]
    ao_k = 0.52
    col *= (1.0 - ao_k + ao_k * (np.clip(ao, 0.15, 1.0) ** 0.9))[..., None]
    grey = col.mean(axis=2, keepdims=True)
    col = np.clip((grey + (col - grey) * 0.88), 0.0, 1.0)

    rgba = np.ones((px, px, 4), np.float32)
    rgba[..., :3] = col
    out_img = bpy.data.images.new(f"coat_{coat_name}", px, px)
    out_img.pixels.foreach_set(rgba.ravel())
    out_path = os.path.join(OUT, f"coat_{coat_name}.png")
    out_img.filepath_raw = out_path
    out_img.file_format = "PNG"
    out_img.save()
    return out_img, out_path


def apply_coat_material(ob, img, name):
    ob.data.materials.clear()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    bsdf = nt.nodes["Principled BSDF"]
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.88
    ob.data.materials.append(mat)


def render_preview(out_path, size_vec, width=420, height=340):
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y = width, height
    s.cycles.samples = 14
    s.cycles.use_denoising = False
    w = s.world or bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.46, 0.49, 0.52, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.85
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.8
    sun.rotation_euler = (0.72, 0.15, 0.55)
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    mid = Vector((0.0, 0.0, size_vec[2] * 0.48))
    r = float(np.linalg.norm(size_vec))
    d = Vector((0.88, 0.72, 0.34)).normalized()  # 3/4 front-side profile (+Y is front in Blender)
    cam.location = mid + d * r * 1.48
    cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 55
    s.camera = cam
    s.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    for x in (sun, cam):
        bpy.data.objects.remove(x)


def build_all(targets):
    os.makedirs(OUT, exist_ok=True)
    coat_paths = {}

    # 1. Bake all 8 coats cleanly on dog_shepherd (shared UV layout)
    props.clear()
    bpy.context.scene.cycles.use_denoising = False
    dm_ref, bones_ref = build_breed("dog_shepherd", BREEDS["dog_shepherd"])
    ob_ref, rig_ref = make_scene_obj("dog_shepherd", dm_ref, bones_ref)
    for cn, cspec in COATS.items():
        img, cp = bake_coat_image(ob_ref, cn, cspec, px=512)
        coat_paths[cn] = cp
        print("BAKED COAT", cn, os.path.getsize(cp) // 1024, "KB", flush=True)

    # Save a quick coat contact sheet via numpy/Blender image (no PIL dependency inside Blender!)
    # Render 4×2 grid of dog_shepherd wearing all 8 coats
    thumbs = []
    v_ref = np.array([x.co for x in ob_ref.data.vertices])
    sz_ref = v_ref.max(0) - v_ref.min(0)
    for cn in COATS:
        im = bpy.data.images.load(coat_paths[cn], check_existing=True)
        apply_coat_material(ob_ref, im, f"dog_{cn}")
        tp = os.path.join(OUT, f"_thumb_{cn}.png")
        render_preview(tp, sz_ref, width=240, height=200)
        ti = bpy.data.images.load(tp)
        arr = np.empty(240 * 200 * 4, np.float32)
        ti.pixels.foreach_get(arr)
        thumbs.append(arr.reshape(200, 240, 4))
    grid = np.zeros((400, 960, 4), np.float32)
    grid[..., 3] = 1.0
    for idx, th in enumerate(thumbs):
        r, c = idx // 4, idx % 4
        y0 = (1 - r) * 200  # Blender images are bottom-up
        grid[y0:y0 + 200, c * 240:(c + 1) * 240] = th
    gim = bpy.data.images.new("coats_grid", 960, 400)
    gim.pixels.foreach_set(grid.ravel())
    gim.filepath_raw = os.path.join(OUT, "coats_grid.png")
    gim.file_format = "PNG"
    gim.save()
    for cn in COATS:
        tp = os.path.join(OUT, f"_thumb_{cn}.png")
        if os.path.exists(tp):
            os.remove(tp)

    # 2. Build, bake default coat, preview, and export each breed as a skinned GLB
    for name in targets:
        spec = BREEDS[name]
        props.clear()
        bpy.context.scene.cycles.use_denoising = False
        dm, bones = build_breed(name, spec)
        ob, rig = make_scene_obj(name, dm, bones)
        im = bpy.data.images.load(coat_paths[spec["default_coat"]])
        im.pack()
        apply_coat_material(ob, im, name)

        v = np.array([x.co for x in ob.data.vertices])
        lo, hi = v.min(0), v.max(0)
        sz = hi - lo
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)

        render_preview(os.path.join(OUT, f"{name}.png"), sz, width=420, height=340)

        # Match assets/people/build.py: rotate 180 deg around Z before GLB export (undone by Roblox importer)
        turn = Matrix.Rotation(math.pi, 4, "Z")
        ob.data.transform(turn)
        rig.data.transform(turn)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        rig.select_set(True)
        bpy.context.view_layer.objects.active = rig
        glb_path = os.path.join(OUT, f"{name}.glb")
        bpy.ops.export_scene.gltf(
            filepath=glb_path,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_skins=True,
            export_animations=False,
            export_image_format="JPEG",
            export_jpeg_quality=90,
            export_normals=True,
        )
        json.dump(
            {
                "name": name,
                "tris": tris,
                "bones": len(bones),
                "size": [round(float(sz[0]), 3), round(float(sz[2]), 3), round(float(sz[1]), 3)],
                "default_coat": spec["default_coat"],
            },
            open(os.path.join(OUT, f"{name}.json"), "w"),
        )
        print(f"BUILT {name} {tris} tris {len(bones)} bones {[round(float(x), 2) for x in (sz[0], sz[2], sz[1])]} {os.path.getsize(glb_path) // 1024} KB", flush=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    names = list(BREEDS) if "--all" in args or not args else args
    build_all(names)
