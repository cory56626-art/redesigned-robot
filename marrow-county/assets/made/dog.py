"""High-detail volumetric sculpted dog breeds & 1024x1024 seam-free Cycles AO coat textures for Marrow County.

  blender --background --python assets/made/dog.py -- --all | NAME ...

All 4 breeds (dog_hound, dog_shepherd, dog_mastiff, dog_cur) are original canine anatomy sculpts built via
Blender voxel remeshing of 60+ muscle/skeletal volumes + thin sculpted ears + articulated separate lower jaw +
recessed glossy eyeballs + 4-toed sculpted paws. Each breed is rigged to the exact 28-bone skeleton expected by
Beast.luau with explicit bone-roll alignment so every non-ear bone's Roblox world XVector is (+1, 0, 0).

Coat textures (8 muted rural-horror coats per breed = 32 total) are baked in TRUE 3D OBJECT SPACE multiplied by
Cycles-baked Ambient Occlusion at 1024x1024 — zero UV seams, realistic directional fur grain, dark wet nose leather,
amber/dark eyes with catchlights, inner ear cups, paw pads, and rain-worn mud.

Blender build axes (matched to assets/people/build.py):
  +X = dog's right, +Y = dog's front (head), +Z = up (paws on Z = 0).
Before glTF export we apply Matrix.Rotation(pi, 4, 'Z') with export_yup=True so Roblox receives:
  +X = dog's right, +Y = up, -Z = dog's front (matching goat_ash in assets/beasts.rbxm).
"""
import json, math, os, sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("MARROW_BUILD", os.path.join(HERE, "..", "..", "build")) + "/beasts"

# 4 distinct working-dog breeds with authentic anatomical proportions (units = Roblox studs)
BREEDS = {
    "dog_hound": dict(
        label="Hound",
        default_coat="red",
        target_tris=5000,
        voxel=0.031,
        scale=1.00,
        # torso profile (Y front +, Z up)
        body_len=2.34,
        withers_z=2.22,
        croup_z=2.08,
        chest_bot_z=1.18,
        tuck_z=1.39,
        chest_w=0.41,
        waist_w=0.30,
        rump_w=0.39,
        shoulder_w=0.38,
        leg_x_f=0.31,
        leg_x_h=0.314,
        leg_r=1.04,
        # neck & head
        neck_len=0.77,
        neck_pitch=0.77,     # angle up from +Y
        neck_r=0.28,
        dewlap=0.05,
        ruff=0.02,
        skull_r=0.325,
        skull_len=0.398,
        stop_drop=0.085,
        muzzle_len=0.42,
        muzzle_w=0.166,
        muzzle_h=0.145,
        jowl=0.07,
        nose_r=0.116,
        # ears & tail
        ear_style="droop",
        ear_len=0.69,
        ear_w=0.34,
        tail_len=1.48,
        tail_r=0.072,
        tail_arch=0.19,
        tail_bush=0.0,
        paw_s=1.04,
    ),
    "dog_shepherd": dict(
        label="Shepherd",
        default_coat="bicolor",
        target_tris=5200,
        voxel=0.032,
        scale=1.02,
        body_len=2.49,
        withers_z=2.34,
        croup_z=2.21,
        chest_bot_z=1.18,
        tuck_z=1.4,
        chest_w=0.47,
        waist_w=0.36,
        rump_w=0.45,
        shoulder_w=0.45,
        leg_x_f=0.336,
        leg_x_h=0.354,
        leg_r=1.18,
        neck_len=0.78,
        neck_pitch=0.69,
        neck_r=0.34,
        dewlap=0.04,
        ruff=0.11,
        skull_r=0.361,
        skull_len=0.452,
        stop_drop=0.095,
        muzzle_len=0.393,
        muzzle_w=0.17,
        muzzle_h=0.165,
        jowl=0.06,
        nose_r=0.131,
        ear_style="prick",
        ear_len=0.496,
        ear_w=0.36,
        tail_len=1.54,
        tail_r=0.094,
        tail_arch=-0.39,
        tail_bush=0.10,
        paw_s=1.14,
    ),
    "dog_mastiff": dict(
        label="Mastiff",
        default_coat="brindle",
        target_tris=5400,
        voxel=0.035,
        scale=1.05,
        body_len=2.51,
        withers_z=2.50,
        croup_z=2.32,
        chest_bot_z=1.16,
        tuck_z=1.21,
        chest_w=0.60,
        waist_w=0.48,
        rump_w=0.56,
        shoulder_w=0.56,
        leg_x_f=0.38,
        leg_x_h=0.389,
        leg_r=1.42,
        neck_len=0.63,
        neck_pitch=0.73,
        neck_r=0.44,
        dewlap=0.14,
        ruff=0.07,
        skull_r=0.427,
        skull_len=0.451,
        stop_drop=0.14,
        muzzle_len=0.257,
        muzzle_w=0.232,
        muzzle_h=0.23,
        jowl=0.16,
        nose_r=0.151,
        ear_style="fold",
        ear_len=0.43,
        ear_w=0.32,
        tail_len=1.38,
        tail_r=0.101,
        tail_arch=-0.29,
        tail_bush=0.03,
        paw_s=1.30,
    ),
    "dog_cur": dict(
        label="Cur",
        default_coat="merle",
        target_tris=4800,
        voxel=0.028,
        scale=0.92,
        body_len=2.04,
        withers_z=1.82,
        croup_z=1.72,
        chest_bot_z=0.94,
        tuck_z=1.16,
        chest_w=0.40,
        waist_w=0.32,
        rump_w=0.39,
        shoulder_w=0.38,
        leg_x_f=0.256,
        leg_x_h=0.27,
        leg_r=1.06,
        neck_len=0.58,
        neck_pitch=0.91,
        neck_r=0.27,
        dewlap=0.03,
        ruff=0.05,
        skull_r=0.302,
        skull_len=0.353,
        stop_drop=0.08,
        muzzle_len=0.314,
        muzzle_w=0.142,
        muzzle_h=0.14,
        jowl=0.05,
        nose_r=0.105,
        ear_style="semi",
        ear_len=0.434,
        ear_w=0.24,
        tail_len=1.08,
        tail_r=0.063,
        tail_arch=0.52,
        tail_bush=0.05,
        paw_s=0.98,
    ),
}

# 8 grounded, rain-worn rural coats (sRGB-ready values — converted nicely in paint_coat_3d)
COATS = {
    "black": dict(base=(0.085, 0.080, 0.078), belly=(0.145, 0.125, 0.110), dark=(0.038, 0.036, 0.038), points=(0.46, 0.28, 0.15), pattern="points", eye=(0.30, 0.18, 0.06)),
    "tan": dict(base=(0.56, 0.40, 0.24), belly=(0.72, 0.59, 0.42), dark=(0.13, 0.10, 0.08), points=(0.68, 0.54, 0.36), pattern="mask", eye=(0.24, 0.13, 0.05)),
    "red": dict(base=(0.48, 0.21, 0.105), belly=(0.68, 0.52, 0.35), dark=(0.22, 0.095, 0.050), points=(0.66, 0.50, 0.34), pattern="socks", eye=(0.26, 0.13, 0.05)),
    "brindle": dict(base=(0.38, 0.255, 0.15), belly=(0.52, 0.38, 0.24), dark=(0.078, 0.058, 0.044), points=(0.45, 0.31, 0.19), pattern="brindle", eye=(0.25, 0.14, 0.05)),
    "merle": dict(base=(0.42, 0.44, 0.46), belly=(0.60, 0.57, 0.52), dark=(0.095, 0.10, 0.115), points=(0.50, 0.31, 0.17), pattern="merle", eye=(0.38, 0.48, 0.56)),
    "grey": dict(base=(0.38, 0.39, 0.37), belly=(0.64, 0.62, 0.56), dark=(0.13, 0.135, 0.14), points=(0.56, 0.54, 0.48), pattern="wolf", eye=(0.36, 0.28, 0.09)),
    "white": dict(base=(0.68, 0.65, 0.59), belly=(0.76, 0.73, 0.66), dark=(0.36, 0.32, 0.27), points=(0.62, 0.57, 0.50), pattern="cream", eye=(0.22, 0.12, 0.05)),
    "bicolor": dict(base=(0.56, 0.36, 0.185), belly=(0.68, 0.50, 0.30), dark=(0.072, 0.068, 0.068), points=(0.62, 0.42, 0.22), pattern="saddle", eye=(0.26, 0.14, 0.05)),
}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.use_denoising = False
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    w = bpy.data.worlds.new("World")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.34, 0.38, 0.44, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.65
    s.world = w


def add_ellipsoid(bm, center, radii, rot_mat=None, segs=16, rings=10):
    """Append a smooth ellipsoid (in Blender XYZ) into a bmesh."""
    m = Matrix.Translation(Vector(center))
    if rot_mat is not None:
        m = m @ rot_mat.to_4x4()
    m = m @ Matrix.Diagonal((radii[0], radii[1], radii[2], 1.0))
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0, matrix=m)


def add_capsule(bm, a, b, ra, rb=None, rx_scale=1.0, ry_scale=1.0, segs=14, rings=6):
    """Append a smooth tapered capsule connecting 3D points a and b into a bmesh."""
    a, b = Vector(a), Vector(b)
    if rb is None:
        rb = ra
    d = b - a
    L = d.length
    if L < 1e-4:
        add_ellipsoid(bm, a, (ra * rx_scale, ra * ry_scale, ra))
        return
    z_axis = d.normalized()
    ref = Vector((1, 0, 0)) if abs(z_axis.x) < 0.85 else Vector((0, 1, 0))
    y_axis = z_axis.cross(ref).normalized()
    x_axis = y_axis.cross(z_axis).normalized()
    rot = Matrix((x_axis, y_axis, z_axis)).transposed()

    # Build lathed profile with rounded hemispherical ends
    prof = []
    # start cap
    for k in range(3):
        ang = -math.pi * 0.5 + (math.pi * 0.5) * (k / 3.0)
        prof.append((math.sin(ang) * ra, math.cos(ang) * ra))
    # middle interpolated rings
    for k in range(rings + 1):
        u = k / rings
        r = ra * (1.0 - u) + rb * u
        prof.append((u * L, r))
    # end cap
    for k in range(1, 4):
        ang = (math.pi * 0.5) * (k / 3.0)
        prof.append((L + math.sin(ang) * rb, math.cos(ang) * rb))

    v_rings = []
    for zpos, rad in prof:
        if rad < 1e-4:
            v = bm.verts.new(a + z_axis * zpos)
            v_rings.append([v])
        else:
            row = []
            for i in range(segs):
                th = 2.0 * math.pi * i / segs
                p = Vector((math.cos(th) * rad * rx_scale, math.sin(th) * rad * ry_scale, zpos))
                row.append(bm.verts.new(a + rot @ p))
            v_rings.append(row)

    for k in range(len(v_rings) - 1):
        r0, r1 = v_rings[k], v_rings[k + 1]
        if len(r0) == 1 and len(r1) > 1:
            for i in range(segs):
                bm.faces.new((r0[0], r1[(i + 1) % segs], r1[i]))
        elif len(r1) == 1 and len(r0) > 1:
            for i in range(segs):
                bm.faces.new((r0[i], r0[(i + 1) % segs], r1[0]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segs):
                i2 = (i + 1) % segs
                bm.faces.new((r0[i], r0[i2], r1[i2], r1[i]))


def add_paw(bm, ankle, toe_dir_y, paw_s, ground_z=0.0):
    """Sculpt a believable 4-toed canine paw resting cleanly on ground_z."""
    ax, ay, az = ankle
    # metacarpal/heel pad mound
    add_ellipsoid(bm, (ax, ay + 0.06 * paw_s, ground_z + 0.11 * paw_s), (0.125 * paw_s, 0.165 * paw_s, 0.105 * paw_s))
    add_capsule(bm, (ax, ay, az), (ax, ay + 0.08 * paw_s, ground_z + 0.10 * paw_s), 0.10 * paw_s, 0.115 * paw_s)
    # 4 splayed sculpted toe mounds (inner 2 longer than outer 2)
    toe_specs = [
        (-0.088, 0.175, 0.056, -0.22),
        (-0.032, 0.235, 0.060, -0.07),
        (0.032, 0.235, 0.060, 0.07),
        (0.088, 0.175, 0.056, 0.22),
    ]
    for dx, dy, rad, ang in toe_specs:
        tx = ax + dx * paw_s
        ty = ay + dy * paw_s
        tz = ground_z + rad * 0.90 * paw_s
        add_capsule(bm, (ax + dx * 0.55 * paw_s, ay + 0.06 * paw_s, ground_z + 0.105 * paw_s), (tx, ty, tz), rad * 0.95 * paw_s, rad * 0.85 * paw_s, rx_scale=0.92, ry_scale=1.12, segs=10, rings=2)
        # tiny curved claw knob at ground front
        add_ellipsoid(bm, (tx + math.sin(ang) * 0.03 * paw_s, ty + 0.055 * paw_s, ground_z + 0.028 * paw_s), (0.020 * paw_s, 0.034 * paw_s, 0.022 * paw_s))


def compute_landmarks(spec):
    """Compute anatomical landmarks and exact 28-bone rest positions in Blender space (+X right, +Y front, +Z up)."""
    sc = spec["scale"]
    L = spec["body_len"] * sc
    y_rump = -L * 0.52
    y_chest = L * 0.48
    wz = spec["withers_z"] * sc
    cz = spec["croup_z"] * sc
    bz = spec["chest_bot_z"] * sc
    tz = spec["tuck_z"] * sc

    # Spine chain (Pelvis -> Spine -> Chest -> Neck -> Neck2 -> Head)
    pelvis = Vector((0.0, y_rump + 0.16 * sc, cz - 0.30 * sc))
    spine = Vector((0.0, y_rump + L * 0.38, (cz + wz) * 0.50 - 0.26 * sc))
    chest = Vector((0.0, y_chest - 0.34 * sc, (wz + bz) * 0.52))
    neck_base = Vector((0.0, y_chest - 0.02 * sc, wz - 0.26 * sc))

    npitch = spec["neck_pitch"]
    nlen = spec["neck_len"] * sc
    neck_dir = Vector((0.0, math.cos(npitch), math.sin(npitch)))
    neck_mid = neck_base + neck_dir * (nlen * 0.52)
    head_base = neck_base + neck_dir * nlen

    sr = spec["skull_r"] * sc
    slen = spec["skull_len"] * sc
    mlen = spec["muzzle_len"] * sc
    stop_drop = spec["stop_drop"] * sc

    head_center = head_base + Vector((0.0, slen * 0.26, 0.07 * sc))
    muzzle_root = head_center + Vector((0.0, slen * 0.56, -stop_drop))
    nose_tip = muzzle_root + Vector((0.0, mlen, -0.04 * sc))
    jaw_hinge = head_center + Vector((0.0, slen * 0.14, -sr * 0.56))
    jaw_tip = nose_tip + Vector((0.0, -0.06 * sc, -spec["muzzle_h"] * 0.92 * sc))

    # Tail curve points
    tail_root = Vector((0.0, y_rump - 0.08 * sc, cz - 0.24 * sc))
    tlen = spec["tail_len"] * sc
    tarch = spec["tail_arch"]
    tail_pts = []
    for k in range(6):
        u = k / 5.0
        dy = -tlen * u * (0.87 - 0.23 * abs(tarch) + 0.09 * u)
        dz = tlen * (tarch * (u ** 1.4) - 0.41 * math.sin(u * math.pi * 0.83) * (1.0 - max(0.0, tarch)))
        tail_pts.append(tail_root + Vector((0.0, dy, dz)))

    # Ears
    ear_base_x = sr * 0.68
    ear_base_y = head_center.y - 0.02 * sc
    ear_base_z = head_center.z + sr * 0.72

    # Forelegs (authentic canine angulation: scapula down-forward -> humerus down-BACK -> forearm down -> pastern down-forward -> paw)
    fx = spec["leg_x_f"] * sc
    hx = spec["leg_x_h"] * sc
    front = {}
    hind = {}
    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        # Front leg
        scap = Vector((sgn * fx * 0.76, y_chest - 0.46 * sc, wz - 0.26 * sc))
        shld = Vector((sgn * fx * 1.00, y_chest - 0.04 * sc, bz + (wz - bz) * 0.40))
        elbow = Vector((sgn * fx * 0.98, y_chest - 0.44 * sc, bz - 0.05 * sc))
        wrist = Vector((sgn * fx * 0.95, y_chest - 0.36 * sc, 0.30 * sc))
        pknuck = Vector((sgn * fx * 0.95, y_chest - 0.24 * sc, 0.11 * sc))
        ptip = Vector((sgn * fx * 0.95, y_chest - 0.06 * sc, 0.0))
        front[sname] = dict(scap=scap, shld=shld, elbow=elbow, wrist=wrist, pknuck=pknuck, ptip=ptip)

        # Hind leg (pelvis -> stifle down-forward -> hock down-backward -> hind paw down-forward)
        hip = Vector((sgn * hx * 0.88, y_rump + 0.20 * sc, cz - 0.34 * sc))
        stifle = Vector((sgn * hx * 1.02, y_rump + 0.585 * sc, bz + (cz - bz) * 0.12))
        hock = Vector((sgn * hx * 0.94, y_rump - 0.115 * sc, cz * 0.31))
        hknuck = Vector((sgn * hx * 0.94, y_rump - 0.04 * sc, 0.11 * sc))
        htip = Vector((sgn * hx * 0.94, y_rump + 0.14 * sc, 0.0))
        hind[sname] = dict(hip=hip, stifle=stifle, hock=hock, hknuck=hknuck, htip=htip)

    return dict(
        sc=sc, L=L, y_rump=y_rump, y_chest=y_chest, wz=wz, cz=cz, bz=bz, tz=tz,
        pelvis=pelvis, spine=spine, chest=chest,
        neck_base=neck_base, neck_mid=neck_mid, head_base=head_base,
        head_center=head_center, muzzle_root=muzzle_root, nose_tip=nose_tip,
        jaw_hinge=jaw_hinge, jaw_tip=jaw_tip,
        tail_root=tail_root, tail_pts=tail_pts,
        ear_base=(ear_base_x, ear_base_y, ear_base_z),
        front=front, hind=hind,
    )


def _catmull(p0, p1, p2, p3, t):
    t2 = t * t
    t3 = t2 * t
    return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


def _sample_profile(keys, u):
    """Evaluate a smooth piecewise-cubic profile defined by [(u, val), ...]."""
    if u <= keys[0][0]:
        return keys[0][1]
    if u >= keys[-1][0]:
        return keys[-1][1]
    for i in range(len(keys) - 1):
        u0, v0 = keys[i]
        u1, v1 = keys[i + 1]
        if u0 <= u <= u1:
            t = (u - u0) / max(1e-6, u1 - u0)
            vm1 = keys[max(0, i - 1)][1]
            vp2 = keys[min(len(keys) - 1, i + 2)][1]
            return _catmull(vm1, v0, v1, vp2, t)
    return keys[-1][1]


def add_torso_loft(bm, y_r, y_c, wz, cz, bz, tz, cw, ww, rw, sc):
    """Loft a continuous, smooth, zero-gap anatomical canine torso from rump to prosternum."""
    y0 = y_r - 0.14 * sc
    y1 = y_c + 0.18 * sc
    # The loin carries the rib cage right back to the pelvis. Keep the
    # dorsal line almost level, with the tuck confined to the underside.
    loin = max(cz, wz - .11*sc)
    bottom = min(tz, bz + .14*sc)
    z_top_keys = [
        (0, loin-.38*sc), (.065, loin-.11*sc), (.17, loin),
        (.38, loin+.035*sc), (.61, wz+.015*sc), (.80, wz+.08*sc),
        (.92, wz-.03*sc), (1, bz+(wz-bz)*.5),
    ]
    z_bot_keys = [
        (0, loin-.52*sc), (.09, bottom+.06*sc), (.24, bottom),
        (.36, bottom-.015*sc), (.62, bz-.055*sc), (.82, bz-.06*sc),
        (.94, bz+.08*sc), (1, bz+(wz-bz)*.44),
    ]
    w_keys = [
        (0, .18*rw), (.08, .93*rw), (.19, 1.16*rw),
        (.35, max(ww, cw*.96)), (.57, cw*1.09), (.76, cw*1.06),
        (.93, cw*.84), (1, cw*.2),
    ]
    # Egg/heart cross-section keel pinch (deeper chest narrower at sternum, flatter top over spine)
    keel_keys = [
        (0.00, 0.0),
        (0.22, 0.05),
        (0.55, 0.16),
        (0.82, 0.24),
        (1.00, 0.05),
    ]

    stations = 24
    segs = 20
    v_rings = []
    for k in range(stations + 1):
        u = k / stations
        y = y0 + (y1 - y0) * u
        zt = _sample_profile(z_top_keys, u)
        zb = _sample_profile(z_bot_keys, u)
        hw = max(0.03 * sc, _sample_profile(w_keys, u))
        keel = _sample_profile(keel_keys, u)
        zc = 0.5 * (zt + zb)
        hz = max(0.03 * sc, 0.5 * (zt - zb))
        # Rounded end caps
        if k == 0 or k == stations:
            v_rings.append([bm.verts.new((0.0, y, zc))])
            continue
        row = []
        for i in range(segs):
            th = 2.0 * math.pi * i / segs
            ct = math.cos(th)
            st = math.sin(th)
            # Slightly narrower toward sternum keel, slightly broader/flatter over dorsal spine
            width_mod = 1.0 - keel * max(0.0, -st) + 0.08 * max(0.0, st)
            top_flat = 1.0 - 0.02 * (st ** 2) * max(0.0, st)
            px = ct * hw * width_mod
            pz = zc + st * hz * top_flat
            row.append(bm.verts.new((px, y, pz)))
        v_rings.append(row)

    for k in range(len(v_rings) - 1):
        r0, r1 = v_rings[k], v_rings[k + 1]
        if len(r0) == 1:
            for i in range(segs):
                bm.faces.new((r0[0], r1[(i + 1) % segs], r1[i]))
        elif len(r1) == 1:
            for i in range(segs):
                bm.faces.new((r0[i], r0[(i + 1) % segs], r1[0]))
        else:
            for i in range(segs):
                i2 = (i + 1) % segs
                bm.faces.new((r0[i], r0[i2], r1[i2], r1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def build_fused_body(name, spec, lm):
    """Build the continuous anatomical canine body via lofted torso + muscle volumes + voxel remesh."""
    sc = lm["sc"]
    bm = bmesh.new()

    y_r, y_c = lm["y_rump"], lm["y_chest"]
    wz, cz, bz, tz = lm["wz"], lm["cz"], lm["bz"], lm["tz"]
    cw = spec["chest_w"] * sc
    ww = spec["waist_w"] * sc
    rw = spec["rump_w"] * sc

    # 1. Continuous lofted torso (zero hump, zero pinched waist!)
    add_torso_loft(bm, y_r, y_c, wz, cz, bz, tz, cw, ww, rw, sc)

    # 2. Broad arched neck flowing seamlessly from withers & deep brisket into occiput/throat
    nr = spec["neck_r"] * sc
    neck_base_lo = Vector((0.0, y_c - 0.16 * sc, (wz + bz) * 0.52 + 0.06 * sc))
    add_capsule(bm, neck_base_lo, lm["neck_mid"] + Vector((0, -0.02 * sc, -0.04 * sc)), nr * 1.24, nr * 1.00, rx_scale=0.92, ry_scale=1.18)
    add_capsule(bm, lm["neck_mid"] + Vector((0, -0.02 * sc, -0.04 * sc)), lm["head_base"], nr * 1.00, nr * 0.86, rx_scale=0.92, ry_scale=1.08)
    # Smooth nape curve connecting withers straight to back of skull
    add_capsule(bm, (0.0, y_c - 0.42 * sc, wz - 0.12 * sc), lm["head_base"] + Vector((0, -0.06 * sc, 0.08 * sc)), nr * 0.92, nr * 0.74)
    # Chest ruff / throat transition
    ruff = spec["ruff"] * sc
    add_ellipsoid(bm, (0.0, y_c + 0.02 * sc, (wz + bz) * 0.46), (cw * 0.56 + ruff * 0.45, 0.28 * sc + ruff * 0.7, 0.34 * sc + ruff * 0.5))
    if spec["dewlap"] > 0.04:
        dl = spec["dewlap"] * sc
        add_capsule(bm, lm["neck_base"] + Vector((0, 0.08 * sc, -0.22 * sc)), lm["jaw_hinge"] + Vector((0, 0.06 * sc, -0.08 * sc)), dl * 1.05, dl * 0.68)

    # 3. Cranium, Brow Ridges, Cheekbones, Stop, Muzzle, Upper Lips/Flews, Nose Leather
    sr = spec["skull_r"] * sc
    slen = spec["skull_len"] * sc
    mw = spec["muzzle_w"] * sc
    mh = spec["muzzle_h"] * sc
    hc = lm["head_center"]
    mr = lm["muzzle_root"]
    nt = lm["nose_tip"]

    # Cranium (full, slightly rounded canine skull)
    add_ellipsoid(bm, hc, (sr * 0.98, slen * 0.88, sr * 0.92))
    # Occiput / crown fullness
    add_ellipsoid(bm, hc + Vector((0, -slen * 0.48, sr * 0.38)), (sr * 0.54, slen * 0.46, sr * 0.48))
    # Zygomatic cheeks & brow ridges framing recessed eye sockets
    for sgn in (-1.0, 1.0):
        add_ellipsoid(bm, hc + Vector((sgn * sr * 0.60, slen * 0.08, -sr * 0.14)), (sr * 0.48, slen * 0.46, sr * 0.48))
        add_ellipsoid(bm, hc + Vector((sgn * sr * 0.54, slen * 0.56, sr * 0.388)), (sr * 0.31, slen * 0.30, sr * 0.25))
        jl = spec["jowl"] * sc
        add_capsule(bm, mr + Vector((sgn * mw * 0.60, 0.02 * sc, -mh * 0.44)), nt + Vector((sgn * mw * 0.46, -0.04 * sc, -mh * 0.44 - jl * 0.38)), mh * 0.58 + jl * 0.36, mh * 0.48 + jl * 0.24)

    # Upper muzzle bridge (sloping cleanly from brow stop to leather nose)
    add_capsule(bm, mr + Vector((0, -0.08 * sc, 0.05 * sc)), nt + Vector((0, -0.05 * sc, 0.02 * sc)), mw * 1.16, mw * 0.88, rx_scale=0.98, ry_scale=0.88)
    # Sculpted leather nose pad at tip
    nr_pad = spec["nose_r"] * sc
    add_ellipsoid(bm, nt + Vector((0, 0.046 * sc, 0.045 * sc)), (nr_pad * 1.18, nr_pad * 0.85, nr_pad * 0.90))
    for sgn in (-1.0, 1.0):
        add_ellipsoid(bm, nt + Vector((sgn * nr_pad * 0.44, 0.057 * sc, 0.052 * sc)), (nr_pad * 0.62, nr_pad * 0.58, nr_pad * 0.60))

    # Lock the ruff into the shoulder and break up the neck silhouette.
    for side in (-1, 1):
        for i in range(3):
            start = lm["neck_mid"] + Vector((side * nr * .58, -.08 * i * sc, (.12 - i * .13) * sc))
            end = start + Vector((side * (nr * .41 + ruff), -(.24 + ruff), -.19 * sc))
            add_capsule(bm, start, end, nr * .51, .036 * sc)
        # Sloped stop above the bridge, leaving the eye exposed
        add_capsule(bm, hc + Vector((side*sr*.31, slen*.48, sr*.26)),
                    mr + Vector((side*mw*.38, .14*sc, .035*sc)), mw*.86, mw*.56)

        # Hooded brow and an oblique rim below the eye.
        ep = hc + Vector((side*sr*.59, slen*.612, sr*.113))
        for level in (-1, 1):
            add_capsule(bm, ep+Vector((-side*.11*sr, .092*sr, level*.17*sr)),
                        ep+Vector((side*.16*sr, -.084*sr, (level*.16+.07)*sr)),
                        .066*sr, .093*sr)

    # 4. Forelegs (broad muscular scapula & triceps blending tightly into side of chest, sturdy forearms, compact 4-toed paws)
    lr = spec["leg_r"] * sc
    ps = spec["paw_s"] * sc * 1.13
    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        f = lm["front"][sname]
        add_ellipsoid(bm, f["scap"] + Vector((sgn * 0.03 * sc, -0.04 * sc, -0.10 * sc)), (0.16 * lr, 0.34 * sc, 0.38 * sc))
        add_capsule(bm, f["scap"], f["shld"], 0.175 * lr, 0.195 * lr, rx_scale=0.86, ry_scale=1.18)
        add_capsule(bm, f["shld"], f["elbow"], 0.190 * lr, 0.145 * lr, rx_scale=0.88, ry_scale=1.18)
        add_ellipsoid(bm, f["elbow"] + Vector((0, -0.03 * sc, 0.02 * sc)), (0.115 * lr, 0.135 * lr, 0.12 * lr))
        add_capsule(bm, f["elbow"], f["wrist"], 0.140 * lr, 0.098 * lr, rx_scale=0.94, ry_scale=1.08)
        add_ellipsoid(bm, f["wrist"] + Vector((0, -0.02 * sc, 0.03 * sc)), (0.10 * lr, 0.108 * lr, 0.098 * lr))
        add_capsule(bm, f["wrist"], f["pknuck"], 0.096 * lr, 0.10 * lr)
        add_paw(bm, f["pknuck"], 1.0, ps, 0.0)

    # 5. Hindlegs (deep powerful thigh curving smoothly from croup to stifle, strong Achilles sweep to hock, sturdy metatarsus)
    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        h = lm["hind"][sname]
        # Continuous gracilis/gastrocnemius web between the knee and tendon.
        # This closes the channel that used to open above a flexed hock.
        rear = h["hip"] + Vector((0, -.19*sc, -.11*sc))
        knee = h["stifle"]
        for u in (.28, .52, .76):
            add_capsule(bm, rear.lerp(knee, u), h["hock"] + Vector((0,.015*sc,.095*sc)),
                        .166*lr, .102*lr, rx_scale=.89)
        thigh_mid = h["hip"].lerp(h["stifle"], 0.50) + Vector((sgn * 0.02 * sc, -0.08 * sc, 0.03 * sc))
        add_ellipsoid(bm, thigh_mid, (0.186 * lr, 0.32 * sc, 0.415 * sc))
        add_capsule(bm, h["hip"], h["stifle"], 0.19 * lr, 0.158 * lr, rx_scale=0.88, ry_scale=1.22)
        add_capsule(bm, h["hip"] + Vector((0, -0.22 * sc, -0.06 * sc)), h["hock"] + Vector((0, 0.04 * sc, 0.18 * sc)), 0.175 * lr, 0.102 * lr, rx_scale=0.86)
        add_capsule(bm, h["stifle"], h["hock"], 0.160 * lr, 0.106 * lr, rx_scale=0.90, ry_scale=1.18)
        add_ellipsoid(bm, h["hock"] + Vector((0, -0.04 * sc, 0.02 * sc)), (0.102 * lr, 0.125 * lr, 0.118 * lr))
        add_capsule(bm, h["hock"], h["hknuck"], 0.100 * lr, 0.096 * lr, rx_scale=0.92, ry_scale=1.08)
        add_paw(bm, h["hknuck"], 1.0, ps * 0.96, 0.0)

    # 6. Muscular tail (smooth taper with breed brush/plume, deeply anchored into croup)
    tr = spec["tail_r"] * sc
    tpts = lm["tail_pts"]
    # Anchor sleeve connecting croup directly into tail root so no narrow neck forms
    add_capsule(bm, lm["pelvis"] + Vector((0, -0.06 * sc, 0.04 * sc)), tpts[1], tr * 1.45, tr * 1.15, rx_scale=1.05, ry_scale=1.10, segs=12, rings=3)
    for k in range(len(tpts) - 1):
        u0, u1 = k / (len(tpts) - 1), (k + 1) / (len(tpts) - 1)
        r0 = tr * (1.12 - 0.64 * u0)
        r1 = tr * (1.12 - 0.64 * u1)
        bush = spec["tail_bush"] * sc * math.sin(u0 * math.pi)
        add_capsule(bm, tpts[k], tpts[k + 1], r0 + bush * 0.42, r1 + bush * 0.42, rx_scale=0.90, ry_scale=1.22 + (0.25 if spec["tail_bush"] > 0 else 0.0), segs=12, rings=3)

    # Convert to Blender object and run Voxel Remesh -> Smooth -> Decimate
    me = bpy.data.meshes.new(name + "_body")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name + "_body", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)

    rem = ob.modifiers.new("Remesh", "REMESH")
    rem.mode = "VOXEL"
    rem.voxel_size = spec["voxel"] * sc
    rem.adaptivity = 0.02
    rem.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier="Remesh")

    sm = ob.modifiers.new("Smooth", "SMOOTH")
    sm.factor = 0.58
    sm.iterations = 11
    bpy.ops.object.modifier_apply(modifier="Smooth")

    # Feather the seam over the trochanter into the flank. Leave hocks,
    # elbows, ears and facial planes sharp.
    flank = ob.vertex_groups.new(name="Flank")
    for vertex in ob.data.vertices:
        x, y, z = vertex.co
        if y < y_c - .18*sc and y > y_r - .14*sc and z > bz - .12*sc:
            flank.add([vertex.index], min(1, (z-bz)/sc+.12), "REPLACE")
    relax = ob.modifiers.new("Blend flank", "SMOOTH")
    relax.vertex_group, relax.factor, relax.iterations = flank.name, .72, 26
    bpy.ops.object.modifier_apply(modifier=relax.name)
    ob.vertex_groups.remove(ob.vertex_groups["Flank"])

    # Clamp bottom flat to Z >= 0 cleanly (paw pads sit flush on ground)
    for v in ob.data.vertices:
        if v.co.z < 0.0:
            v.co.z = 0.0

    tris_now = sum(max(0, len(p.vertices) - 2) for p in ob.data.polygons)
    target = spec["target_tris"] - 720  # leave room for ears, jaw, eyes
    if tris_now > target:
        dec = ob.modifiers.new("Decimate", "DECIMATE")
        dec.decimate_type = "COLLAPSE"
        dec.ratio = max(0.05, target / float(tris_now))
        bpy.ops.object.modifier_apply(modifier="Decimate")

    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def build_ears(name, spec, lm):
    """Build two anatomically sculpted canine ears seated deeply into the cranium with concave inner cups and soft rims."""
    sc = lm["sc"]
    ex, ey, ez = lm["ear_base"]
    elen = spec["ear_len"] * sc
    ew = spec["ear_w"] * sc
    style = spec["ear_style"]
    ear_objs = []

    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        bm = bmesh.new()
        rings = 9
        segs = 12
        v_rings = []
        # Sink ear root well inside skull so zero floating gap/flat corner ever shows
        base_x = ex * 0.78
        base_y = ey - 0.03 * sc
        base_z = ez - 0.16 * sc
        for k in range(rings + 1):
            u = k / rings
            if style == "prick":
                # Broad, thick, furry Shepherd ear tapering smoothly to a softly rounded apex
                w = ew * 1.20 * (1.0 - 0.91 * (u ** 1.68)) * (1.0 + 0.10 * math.sin(u * math.pi))
                w = max(0.042 * sc, w)
                th = 0.058 * sc * (1.0 - 0.58 * u) + 0.015 * sc
                cx = sgn * (base_x + u * elen * 0.28 + 0.03 * sc * math.sin(u * math.pi))
                cy = base_y + u * elen * 0.18 + 0.02 * sc * math.sin(u * math.pi)
                cz = base_z + u * elen * (1.12 if sgn > 0 else 1.05)
                cup = 0.052 * sc * math.sin(u * math.pi)
                fwd_dir = Vector((-sgn * 0.28, 0.96, 0.0)).normalized()
                lat_dir = Vector((sgn * 0.96, 0.28, 0.0)).normalized()
            elif style == "droop":
                # Wide soft hound ear seated behind eye, hugging the cheek smoothly
                w = ew * (0.88 + 0.32 * math.sin(u * math.pi * 0.85)) * (1.0 - 0.72 * (u ** 5))
                w = max(0.048 * sc, w)
                th = 0.048 * sc * (1.0 - 0.40 * u) + 0.014 * sc
                cx = sgn * (base_x * 1.08 + 0.12 * sc + math.sin(u * math.pi * 0.65) * 0.12 * sc)
                cy = base_y - 0.08 * sc + math.sin(u * math.pi * 0.85) * 0.08 * sc
                cz = base_z + 0.17 * sc - u * elen * 1.00
                cup = 0.044 * sc * math.sin(u * math.pi)
                fwd_dir = Vector((sgn * 0.92, 0.38, 0.0)).normalized()
                lat_dir = Vector((-0.38 * sgn, 0.92, 0.0)).normalized()
            elif style == "fold":
                # Broad heavy mastiff V-flap seated behind brow/eye, folding cleanly down beside cheekbone
                w = ew * (0.94 + 0.22 * math.sin(u * math.pi * 0.8)) * (1.0 - 0.46 * (u ** 1.7))
                w = max(0.048 * sc, w)
                th = 0.052 * sc * (1.0 - 0.40 * u) + 0.014 * sc
                cx = sgn * (base_x * 1.08 + 0.12 * sc + u * 0.08 * sc)
                cy = base_y - 0.06 * sc + u * 0.12 * sc
                cz = base_z + 0.14 * sc - (u ** 1.12) * elen * 0.96
                cup = 0.036 * sc * math.sin(u * math.pi)
                fwd_dir = Vector((sgn * 0.82, 0.57, 0.0)).normalized()
                lat_dir = Vector((-0.57 * sgn, 0.82, 0.0)).normalized()
            else:  # semi-prick (Cur) — thick alert base with gentle folded forward-drooping tip
                fold = max(0.0, (u - 0.55) / 0.45)
                w = ew * (0.98 + 0.16 * math.sin(u * math.pi * 0.65)) * (1.0 - 0.68 * (u ** 1.45))
                w = max(0.042 * sc, w)
                th = 0.052 * sc * (1.0 - 0.42 * u) + 0.014 * sc
                cx = sgn * (base_x + u * elen * 0.24 + fold * 0.06 * sc)
                cy = base_y - 0.02 * sc + u * elen * 0.12 + (fold ** 1.2) * elen * 0.22
                cz = base_z + 0.04 * sc + min(u, 0.62) * elen * 0.95 - (fold ** 1.6) * elen * 0.36
                cup = 0.042 * sc * math.sin(u * math.pi)
                # Smoothly pitch cross-section orientation forward so folded tip stays thick & never flattens!
                tilt = fold * 0.85
                fwd_dir = Vector((-sgn * 0.18, math.cos(tilt), -math.sin(tilt))).normalized()
                lat_dir = Vector((sgn * 0.98, 0.18, 0.0)).normalized()

            row = []
            for i in range(segs):
                a = 2.0 * math.pi * i / segs
                lat = math.cos(a) * w * 0.5
                # Wrap ear root gently around curved skull & cup inner surface forward
                arch_back = -0.04 * sc * (math.cos(a) ** 2) * (1.0 - u)
                front = math.sin(a) * th - cup * (1.0 - math.cos(a) ** 2) * (1.0 if math.sin(a) > 0 else 0.30) + arch_back
                p = Vector((cx, cy, cz)) + lat_dir * lat + fwd_dir * front
                row.append(bm.verts.new(p))
            v_rings.append(row)

        for k in range(rings):
            for i in range(segs):
                i2 = (i + 1) % segs
                bm.faces.new((v_rings[k][i], v_rings[k][i2], v_rings[k + 1][i2], v_rings[k + 1][i]))
        # Rounded dome tip cap instead of flat razor chop
        tip_center = sum((v.co for v in v_rings[-1]), Vector()) / float(segs)
        tip_ext = Vector((0, 0.015 * sc, -0.015 * sc)) if style == "semi" else Vector((0, 0, 0.025 * sc if style == "prick" else -0.02 * sc))
        v_tip = bm.verts.new(tip_center + tip_ext)
        for i in range(segs):
            bm.faces.new((v_rings[-1][i], v_rings[-1][(i + 1) % segs], v_tip))
        bm.faces.new(list(reversed(v_rings[0])))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{name}_ear_{sname}")
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        ob = bpy.data.objects.new(f"{name}_ear_{sname}", me)
        bpy.context.scene.collection.objects.link(ob)
        ear_objs.append((ob, "Ear" + sname))
    return ear_objs


def build_jaw(name, spec, lm):
    """Separate sculpted lower jaw + dark mouth cavity floor so barking/panting opens cleanly."""
    sc = lm["sc"]
    mw = spec["muzzle_w"] * sc
    mh = spec["muzzle_h"] * sc
    jh = lm["jaw_hinge"]
    jt = lm["jaw_tip"]
    bm = bmesh.new()
    add_capsule(bm, jh + Vector((0, 0.02 * sc, -0.02 * sc)), jt + Vector((0, 0.0, 0.02 * sc)), mw * 0.88, mw * 0.68, rx_scale=0.98, ry_scale=0.58, segs=12, rings=4)
    # gentle chin fullness
    add_ellipsoid(bm, jt + Vector((0, -0.06 * sc, 0.01 * sc)), (mw * 0.56, 0.09 * sc, mh * 0.30))
    # slight inner tongue ridge tucked inside
    mid_t = jh.lerp(jt, 0.56) + Vector((0, 0, mh * 0.34))
    add_ellipsoid(bm, mid_t, (mw * 0.44, (jt - jh).length * 0.38, mh * 0.16))

    me = bpy.data.meshes.new(f"{name}_jaw")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(f"{name}_jaw", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def build_eyes(name, spec, lm):
    """Two glossy eyeball spheres recessed cleanly into sculpted brow/cheek sockets."""
    sc = lm["sc"]
    sr = spec["skull_r"] * sc
    slen = spec["skull_len"] * sc
    hc = lm["head_center"]
    er = max(0.042, sr * 0.17)
    bm = bmesh.new()
    for sgn in (-1.0, 1.0):
        ep = hc + Vector((sgn * sr * 0.59, slen * 0.612, sr * 0.113))
        add_ellipsoid(bm, ep, (er, er, er * 0.82), segs=12, rings=8)
    me = bpy.data.meshes.new(f"{name}_eyes")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(f"{name}_eyes", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def build_rig_and_weights(name, spec, lm, body_ob, ear_objs, jaw_ob, eye_ob):
    """Join parts cleanly, assign anatomically isolated vertex weights, and build 28-bone aligned armature."""
    sc = lm["sc"]
    # Tag each sub-object with a vertex integer region attribute so weights NEVER bleed across Jaw/Ears/Eyes/Body
    part_list = [(body_ob, "body"), (jaw_ob, "jaw"), (eye_ob, "eye")] + [(o, bn) for o, bn in ear_objs]
    for ob, tag in part_list:
        attr = ob.data.attributes.new("PartTag", "INT", "POINT")
        tid = {"body": 0, "jaw": 1, "eye": 2, "EarL": 3, "EarR": 4}[tag]
        attr.data.foreach_set("value", [tid] * len(ob.data.vertices))

    # Join into single MeshPart object (matching goat_ash in assets/beasts.rbxm)
    bpy.ops.object.select_all(action="DESELECT")
    for ob, _ in part_list:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = body_ob
    bpy.ops.object.join()
    ob = body_ob
    ob.name = ob.data.name = name

    # Assemble exact 28-bone skeleton in Blender space (+X right, +Y front, +Z up)
    bones = [
        ("Pelvis", None, lm["pelvis"], lm["spine"]),
        ("Spine", "Pelvis", lm["spine"], lm["chest"]),
        ("Chest", "Spine", lm["chest"], lm["neck_base"]),
        ("Neck", "Chest", lm["neck_base"], lm["neck_mid"]),
        ("Neck2", "Neck", lm["neck_mid"], lm["head_base"]),
        ("Head", "Neck2", lm["head_base"], lm["nose_tip"]),
        ("Jaw", "Head", lm["jaw_hinge"], lm["jaw_tip"]),
        ("Tail", "Pelvis", lm["tail_root"], lm["tail_pts"][-1]),
    ]
    ex, ey, ez = lm["ear_base"]
    elen = spec["ear_len"] * sc
    for sgn, sname in ((-1.0, "L"), (1.0, "R")):
        eb_h = Vector((sgn * ex, ey, ez))
        if spec["ear_style"] == "prick":
            eb_t = eb_h + Vector((sgn * 0.14 * sc, 0.12 * sc, elen * 0.9))
        elif spec["ear_style"] == "semi":
            eb_t = eb_h + Vector((sgn * 0.16 * sc, 0.20 * sc, elen * 0.6))
        else:
            eb_t = eb_h + Vector((sgn * 0.10 * sc, 0.06 * sc, -elen * 0.85))
        bones.append(("Ear" + sname, "Head", eb_h, eb_t))
    for sname in ("L", "R"):
        f, h = lm["front"][sname], lm["hind"][sname]
        bones += [
            ("Clav" + sname, "Chest", f["scap"], f["shld"]),
            ("UpArm" + sname, "Clav" + sname, f["shld"], f["elbow"]),
            ("LoArm" + sname, "UpArm" + sname, f["elbow"], f["wrist"]),
            ("Hand" + sname, "LoArm" + sname, f["wrist"], f["pknuck"]),
            ("Toe" + sname, "Hand" + sname, f["pknuck"], f["ptip"]),
            ("Thigh" + sname, "Pelvis", h["hip"], h["stifle"]),
            ("Calf" + sname, "Thigh" + sname, h["stifle"], h["hock"]),
            ("Foot" + sname, "Calf" + sname, h["hock"], h["hknuck"]),
            ("Hoof" + sname, "Foot" + sname, h["hknuck"], h["htip"]),
        ]
    assert len(bones) == 28, len(bones)

    # Create Armature with EXACT bone roll alignment: X_local = (+1, 0, 0) for ALL non-ear bones!
    arm = bpy.data.armatures.new(name + "_Arm")
    rig = bpy.data.objects.new(name + "_Rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = {}
    x_right = Vector((1.0, 0.0, 0.0))
    for bn, parent, hpos, tpos in bones:
        eb = arm.edit_bones.new(bn)
        eb.head = Vector(hpos)
        eb.tail = Vector(tpos)
        if (eb.tail - eb.head).length < 0.04:
            eb.tail = eb.head + Vector((0.0, 0.08, 0.0))
        if parent:
            eb.parent = ebs[parent]
        d = (eb.tail - eb.head).normalized()
        if bn not in ("EarL", "EarR"):
            z_align = x_right.cross(d)
            if z_align.length > 1e-4:
                eb.align_roll(z_align.normalized())
        else:
            ref = Vector((0.0, 1.0, 0.0))
            eb.align_roll(ref)
        ebs[bn] = eb
    bpy.ops.object.mode_set(mode="OBJECT")

    # Verify roll alignment mathematically before export
    for b in arm.bones:
        if b.name not in ("EarL", "EarR"):
            x_col = b.matrix_local.to_3x3().col[0]
            assert x_col.x > 0.90, f"{name} bone {b.name} bad XVector: {x_col}"

    # Anatomically isolated capsule-distance vertex weights
    bone_segs = {bn: (Vector(h), Vector(t)) for bn, _, h, t in bones}
    vgs = {bn: ob.vertex_groups.new(name=bn) for bn, _, _, _ in bones}
    ptag = np.zeros(len(ob.data.vertices), np.int32)
    ob.data.attributes["PartTag"].data.foreach_get("value", ptag)

    def seg_dist(p, a, b):
        ab = b - a
        L2 = ab.length_squared
        if L2 < 1e-6:
            return (p - a).length
        u = max(0.0, min(1.0, (p - a).dot(ab) / L2))
        return (p - (a + ab * u)).length

    lr_leg = spec["leg_r"] * sc
    for vi, vert in enumerate(ob.data.vertices):
        tid = int(ptag[vi])
        if tid == 1:
            vgs["Jaw"].add([vi], 1.0, "REPLACE")
            continue
        elif tid == 2:
            vgs["Head"].add([vi], 1.0, "REPLACE")
            continue
        elif tid == 3:
            vgs["EarL"].add([vi], 1.0, "REPLACE")
            continue
        elif tid == 4:
            vgs["EarR"].add([vi], 1.0, "REPLACE")
            continue

        p = vert.co
        side_name = "R" if p.x >= 0 else "L"
        leg_x = (spec["leg_x_f"] if p.y >= (lm["y_rump"] + lm["y_chest"]) * 0.5 else spec["leg_x_h"]) * sc

        # Candidate torso bones (always available above legs)
        candidates = ["Pelvis", "Spine", "Chest", "Neck", "Neck2", "Head"]

        # Measure against the sculpted curve. A chord misses the hanging brush,
        # leaving a wedge of vertices behind on the hock when the tail lifts.
        t_root_y = lm["tail_root"].y
        pts = lm["tail_pts"]
        tail_d = min(seg_dist(p, a, b) for a, b in zip(pts, pts[1:]))
        in_tail_zone = p.y < t_root_y + .12 * sc and tail_d < .29 * sc
        if (p.y < t_root_y - .24 * sc and tail_d < .31*sc) or in_tail_zone:
            u = max(0, min(1, (t_root_y + .12 * sc - p.y) / (.36 * sc)))
            w = u * u * (3 - 2 * u)
            vgs["Tail"].add([vi], w, "REPLACE")
            vgs["Pelvis"].add([vi], 1 - w, "REPLACE")
            continue

        # The skin around the eyes and lips has to travel with the rigid eyes.
        if p.y > lm["head_center"].y - .09*sc:
            vgs["Head"].add([vi], 1, "REPLACE")
            continue

        # Keep centerline brisket/chest/belly torso-bound so front legs NEVER pull the chest keel!
        in_brisket = abs(p.x) < max(0.18 * sc, leg_x * 0.62) and p.z > lm["bz"] - 0.18 * sc and p.y > lm["y_rump"] + 0.45 * sc
        is_low = (p.z < lm["bz"] + 0.12 * sc) and (not in_brisket) and (not in_tail_zone) and (abs(p.x) >= leg_x * 0.42 or p.z < lm["bz"] - 0.22 * sc)

        # The sternum and belly are carried by the spine, not the nearest elbow.
        if lm["y_rump"]+.81*sc < p.y < lm["y_chest"]-.66*sc and p.z > lm["bz"]-.14*sc:
            vgs["Spine"].add([vi],1.0,"REPLACE")
            continue
        if is_low:
            # Strictly limb bones on matching side & matching front/hind half!
            if p.y >= (lm["y_rump"] + lm["y_chest"]) * 0.5:
                candidates = ["UpArm" + side_name, "LoArm" + side_name, "Hand" + side_name, "Toe" + side_name]
            else:
                candidates = ["Thigh" + side_name, "Calf" + side_name, "Foot" + side_name, "Hoof" + side_name]
        else:
            if p.y >= lm["y_chest"] - 0.85 * sc and abs(p.x) >= leg_x * 0.48:
                candidates += ["Clav" + side_name, "UpArm" + side_name]
            if p.y <= lm["y_rump"] + 0.85 * sc and abs(p.x) >= leg_x * 0.46:
                candidates += ["Thigh" + side_name, "Calf" + side_name]

        # Weight via smooth Gaussian distance falloff
        scores = []
        for bn in candidates:
            a, b = bone_segs[bn]
            d = seg_dist(p, a, b)
            sigma = (0.16 if bn.startswith(("Hand", "Toe", "Foot", "Hoof", "LoArm", "Calf")) else 0.26) * max(0.9, lr_leg)
            if bn == "Head" and p.y > lm["head_base"].y - 0.08 * sc:
                sigma *= 1.45
            w_val = math.exp(-((d / sigma) ** 2.0))
            if bn == "Pelvis" and p.y < t_root_y - 0.04 * sc and p.z > 0.85 * sc:
                p_fade = max(0.0, min(1.0, (p.y - (t_root_y - 0.30 * sc)) / (0.26 * sc)))
                p_fade = p_fade * p_fade * (3.0 - 2.0 * p_fade)
                w_val *= p_fade
            scores.append((bn, w_val))
        scores.sort(key=lambda kv: -kv[1])
        top = scores[:4]
        tot = sum(w for _, w in top) or 1.0
        for bn, w in top:
            if w / tot > 0.02:
                vgs[bn].add([vi], w / tot, "REPLACE")

    # Normalize & limit to 4 influences per vertex
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)

    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    ob.parent = rig
    return ob, rig


def unwrap_and_bake_maps(ob, px=1024):
    """Smart-UV unwrap and bake AO, Object Position, and Object Normal maps at 1024x1024 for seam-free 3D painting."""
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.008, area_weight=0.0, correct_aspect=True, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    s = bpy.context.scene
    s.render.bake.margin = 8
    s.render.bake.use_clear = True

    def bake_emit(tag, setup_fn, samples=4):
        img = bpy.data.images.new(tag, px, px, alpha=False, float_buffer=True)
        mat = bpy.data.materials.new("m_" + tag)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out_n = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(em.outputs["Emission"], out_n.inputs["Surface"])
        setup_fn(nt, em)
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.nodes.active = tex
        ob.data.materials.clear()
        ob.data.materials.append(mat)
        s.cycles.samples = samples
        bpy.ops.object.bake(type="EMIT")
        arr = np.empty(px * px * 4, np.float32)
        img.pixels.foreach_get(arr)
        bpy.data.images.remove(img)
        return arr.reshape(px, px, 4)[..., :3].copy()

    # Exact bounding box for lossless normalized 3D coordinates inside bake
    verts = np.array([v.co for v in ob.data.vertices], np.float32)
    bmin = verts.min(axis=0) - 0.05
    bmax = verts.max(axis=0) + 0.05
    bspan = np.maximum(bmax - bmin, 1e-4)

    def pos_setup(nt, em):
        geom = nt.nodes.new("ShaderNodeNewGeometry")
        sub = nt.nodes.new("ShaderNodeVectorMath")
        sub.operation = "SUBTRACT"
        sub.inputs[1].default_value = tuple(float(x) for x in bmin)
        div = nt.nodes.new("ShaderNodeVectorMath")
        div.operation = "DIVIDE"
        div.inputs[1].default_value = tuple(float(x) for x in bspan)
        nt.links.new(geom.outputs["Position"], sub.inputs[0])
        nt.links.new(sub.outputs["Vector"], div.inputs[0])
        nt.links.new(div.outputs["Vector"], em.inputs["Color"])

    def norm_setup(nt, em):
        geom = nt.nodes.new("ShaderNodeNewGeometry")
        scale_v = nt.nodes.new("ShaderNodeVectorMath")
        scale_v.operation = "SCALE"
        scale_v.inputs["Scale"].default_value = 0.5
        add_v = nt.nodes.new("ShaderNodeVectorMath")
        add_v.operation = "ADD"
        add_v.inputs[1].default_value = (0.5, 0.5, 0.5)
        nt.links.new(geom.outputs["Normal"], scale_v.inputs[0])
        nt.links.new(scale_v.outputs["Vector"], add_v.inputs[0])
        nt.links.new(add_v.outputs["Vector"], em.inputs["Color"])

    def ao_setup(nt, em):
        ao_n = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao_n.samples = 6
        ao_n.inputs["Distance"].default_value = 0.72
        nt.links.new(ao_n.outputs["AO"], em.inputs["Color"])

    def tag_setup(nt, em):
        attr = nt.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = "PartTag"
        div = nt.nodes.new("ShaderNodeMath")
        div.operation = "DIVIDE"
        div.inputs[1].default_value = 4.0
        nt.links.new(attr.outputs["Fac"], div.inputs[0])
        nt.links.new(div.outputs["Value"], em.inputs["Color"])

    pos_norm = bake_emit("pos", pos_setup, samples=1)
    nrm_norm = bake_emit("nrm", norm_setup, samples=1)
    ao = bake_emit("ao", ao_setup, samples=4)[..., 0]
    tag_f = bake_emit("tag", tag_setup, samples=1)[..., 0] * 4.0

    pos = pos_norm * bspan[None, None, :] + bmin[None, None, :]
    nrm = nrm_norm * 2.0 - 1.0
    nrm /= np.maximum(np.linalg.norm(nrm, axis=2, keepdims=True), 1e-6)
    return pos, nrm, np.clip(ao, 0.08, 1.0), tag_f


def vnoise3(px, py, pz, freq, seed=1):
    """Fast vectorized 3D value noise in [0, 1] for seam-free organic fur grain & mottling."""
    qx = np.floor(px * freq + 100.0).astype(np.int64)
    qy = np.floor(py * freq + 100.0).astype(np.int64)
    qz = np.floor(pz * freq + 100.0).astype(np.int64)
    fx = (px * freq + 100.0) - qx
    fy = (py * freq + 100.0) - qy
    fz = (pz * freq + 100.0) - qz
    fx = fx * fx * (3.0 - 2.0 * fx)
    fy = fy * fy * (3.0 - 2.0 * fy)
    fz = fz * fz * (3.0 - 2.0 * fz)

    def h(a, b, c):
        n = ((a * 374761393) ^ (b * 668265263) ^ (c * 2147483647) ^ (seed * 1274126177)) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float32) / 65535.0

    c000 = h(qx, qy, qz)
    c100 = h(qx + 1, qy, qz)
    c010 = h(qx, qy + 1, qz)
    c110 = h(qx + 1, qy + 1, qz)
    c001 = h(qx, qy, qz + 1)
    c101 = h(qx + 1, qy, qz + 1)
    c011 = h(qx, qy + 1, qz + 1)
    c111 = h(qx + 1, qy + 1, qz + 1)
    x00 = c000 * (1 - fx) + c100 * fx
    x10 = c010 * (1 - fx) + c110 * fx
    x01 = c001 * (1 - fx) + c101 * fx
    x11 = c011 * (1 - fx) + c111 * fx
    y0 = x00 * (1 - fy) + x10 * fy
    y1 = x01 * (1 - fy) + x11 * fy
    return (y0 * (1 - fz) + y1 * fz).astype(np.float32)


def smoothstep(e0, e1, x):
    if e0 > e1:
        return 1.0 - smoothstep(e1, e0, x)
    t = np.clip((x - e0) / max(e1 - e0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def paint_coat_3d(coat_name, cspec, spec, lm, pos, nrm, ao, tag_f, out_path):
    """Synthesize a crisp, seam-free 1024x1024 anatomical dog coat in true 3D object space."""
    H, W, _ = pos.shape
    sc = lm["sc"]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    ax = np.abs(x)
    nz = nrm[..., 2]

    base = np.array(cspec["base"], np.float32)
    belly = np.array(cspec["belly"], np.float32)
    dark = np.array(cspec["dark"], np.float32)
    pts = np.array(cspec["points"], np.float32)
    eye_col = np.array(cspec["eye"], np.float32)
    pat = cspec["pattern"]

    # Anisotropic directional fur strand grain (elongated along body Y, finer vertically)
    n_macro = vnoise3(x, y * 0.65, z, 3.2, 11)
    n_clump = vnoise3(x, y * 0.55, z * 1.1, 10.5, 29)
    n_strand = vnoise3(x * 3.8, y * 0.9, z * 3.8, 22.0, 53)
    fur = 0.80 + 0.16 * n_macro + 0.16 * n_clump + 0.14 * n_strand

    # Start with dorsal-to-ventral gradient
    dorsal = smoothstep(lm["bz"] - 0.15 * sc, lm["wz"] - 0.15 * sc, z) * smoothstep(-0.35, 0.45, nz)
    chest_front = smoothstep(lm["y_chest"] - 0.30 * sc, lm["y_chest"] + 0.18 * sc, y) * smoothstep(lm["bz"] - 0.1 * sc, lm["wz"] - 0.5 * sc, z)
    col = belly[None, None, :] * (1.0 - dorsal[..., None]) + base[None, None, :] * dorsal[..., None]

    # Pattern layers in TRUE 3D space (zero seams!)
    hc = lm["head_center"]
    mr = lm["muzzle_root"]
    nt = lm["nose_tip"]
    muzzle_t = smoothstep(mr.y - 0.08 * sc, nt.y - 0.14 * sc, y) * smoothstep(lm["wz"] - 0.4 * sc, hc.z + 0.1 * sc, z)
    in_ear = (tag_f > 2.5)
    in_jaw = (tag_f > 0.5) & (tag_f < 1.5)
    in_eye = (tag_f > 1.5) & (tag_f < 2.5)

    if pat == "saddle":
        saddle = smoothstep(lm["y_rump"] - 0.18 * sc, lm["y_rump"] + 0.58 * sc, y) * (1.0 - smoothstep(lm["y_chest"] - 0.55 * sc, lm["y_chest"] + 0.06 * sc, y))
        saddle *= smoothstep(lm["bz"] + 0.38 * sc, lm["wz"] - 0.30 * sc, z)
        saddle = np.clip(saddle + 0.18 * (n_macro - 0.5) * (saddle > 0.04), 0.0, 1.0)
        col = col * (1.0 - saddle[..., None] * 0.90) + dark * (saddle[..., None] * 0.90)
        # dark mask & ears & upper tail
        col = col * (1.0 - muzzle_t[..., None] * 0.80) + dark * (muzzle_t[..., None] * 0.80)
        col = np.where(in_ear[..., None], dark * 1.15, col)
        tail_top = smoothstep(lm["y_rump"] - 0.05 * sc, lm["y_rump"] - 0.45 * sc, y) * smoothstep(-0.08, 0.42, nz)
        col = col * (1.0 - tail_top[..., None] * 0.80) + dark * (tail_top[..., None] * 0.80)
    elif pat == "mask":
        col = col * (1.0 - muzzle_t[..., None] * 0.88) + dark * (muzzle_t[..., None] * 0.88)
        ear_d = smoothstep(lm["ear_base"][2] - 0.28 * sc, lm["ear_base"][2] + 0.22 * sc, z)
        col = np.where(in_ear[..., None], base * (1.0 - 0.55 * ear_d[..., None]) + dark * (0.55 * ear_d[..., None]), col)
    elif pat == "socks":
        sock = (1.0 - smoothstep(0.28 * sc, 0.58 * sc, z)) * smoothstep(-0.3, 0.8, 1.0 - np.abs(nrm[..., 2]))
        col = col * (1.0 - sock[..., None] * 0.72) + belly * (sock[..., None] * 0.72)
        col = col * (1.0 - chest_front[..., None] * 0.35) + belly * (chest_front[..., None] * 0.35)
    elif pat == "brindle":
        # Authentic mottled, broken canine brindle (irregular tiger flecks, never uniform zebra stripes)
        warp = vnoise3(x, y * 1.4, z * 0.6, 3.2, 41) * 4.6 + vnoise3(x, y * 2.8, z * 0.9, 9.5, 67) * 2.2
        stripe_wave = np.sin(y * 14.5 + z * 1.8 + warp)
        broken = smoothstep(0.28, 0.66, vnoise3(x * 1.4, y * 0.8, z * 1.6, 4.8, 103) * 0.72 + vnoise3(x, y, z, 11.0, 149) * 0.28)
        br = smoothstep(0.02, 0.58, stripe_wave) * broken * smoothstep(0.18 * sc, 0.88 * sc, z)
        col = col * (1.0 - br[..., None] * 0.72) + dark * (br[..., None] * 0.72)
        col = col * (1.0 - muzzle_t[..., None] * 0.76) + dark * (muzzle_t[..., None] * 0.76)
    elif pat == "merle":
        dapple = smoothstep(0.47, 0.68, 0.62 * vnoise3(x, y, z, 3.8, 77) + 0.38 * vnoise3(x, y, z, 9.0, 91))
        col = col * (1.0 - dapple[..., None] * 0.86) + dark * (dapple[..., None] * 0.86)
        # tan points on legs, chest, muzzle sides, eyebrow pips
        leg_pt = (1.0 - smoothstep(0.32 * sc, 0.72 * sc, z))
        col = col * (1.0 - leg_pt[..., None] * 0.72) + pts * (leg_pt[..., None] * 0.72)
        col = col * (1.0 - chest_front[..., None] * 0.45) + pts * (chest_front[..., None] * 0.45)
        brow_pip = np.exp(-(((ax - spec["skull_r"] * sc * 0.46) / (0.075 * sc)) ** 2 + ((y - (hc.y + spec["skull_len"] * sc * 0.48)) / (0.085 * sc)) ** 2 + ((z - (hc.z + spec["skull_r"] * sc * 0.42)) / (0.065 * sc)) ** 2))
        col = col * (1.0 - brow_pip[..., None] * 0.85) + pts * (brow_pip[..., None] * 0.85)
    elif pat == "wolf":
        back_band = smoothstep(lm["bz"] + 0.25 * sc, lm["wz"] - 0.15 * sc, z) * smoothstep(-0.15, 0.55, nz)
        col = col * (1.0 - back_band[..., None] * 0.72) + dark * (back_band[..., None] * 0.72)
        col = col * (1.0 - chest_front[..., None] * 0.50) + belly * (chest_front[..., None] * 0.50)
    elif pat == "cream":
        ear_t = smoothstep(lm["ear_base"][2] - 0.25 * sc, lm["ear_base"][2] + 0.15 * sc, z)
        col = np.where(in_ear[..., None], base * (1.0 - 0.35 * ear_t[..., None]) + dark * (0.35 * ear_t[..., None]), col)
    elif pat == "points":
        leg_pt = (1.0 - smoothstep(0.32 * sc, 0.78 * sc, z))
        col = col * (1.0 - leg_pt[..., None] * 0.86) + pts * (leg_pt[..., None] * 0.86)
        col = col * (1.0 - chest_front[..., None] * 0.42) + pts * (chest_front[..., None] * 0.42)
        brow_pip = np.exp(-(((ax - spec["skull_r"] * sc * 0.46) / (0.075 * sc)) ** 2 + ((y - (hc.y + spec["skull_len"] * sc * 0.48)) / (0.085 * sc)) ** 2 + ((z - (hc.z + spec["skull_r"] * sc * 0.42)) / (0.065 * sc)) ** 2))
        col = col * (1.0 - brow_pip[..., None] * 0.90) + pts * (brow_pip[..., None] * 0.90)
        cheek_pt = smoothstep(mr.y - 0.08 * sc, nt.y - 0.15 * sc, y) * (1.0 - smoothstep(hc.z - 0.08 * sc, hc.z + 0.12 * sc, z))
        col = col * (1.0 - cheek_pt[..., None] * 0.65) + pts * (cheek_pt[..., None] * 0.65)

    # A narrow blaze, torn saddle edge, shaded sockets and silver guard hairs.
    sr, sl = spec["skull_r"] * sc, spec["skull_len"] * sc
    grain = (n_strand - .5) * .12 + (n_clump - .5) * .15
    cheek = (ax / sr - .56)**2 + ((y-hc.y)/sl - .6)**2
    mask = smoothstep(.61, .09, cheek + ((z-hc.z)/sr - .04)**2 + grain)
    mask = np.maximum(mask, muzzle_t * .9)
    col *= (1 - mask * (.65 if pat in ("mask","saddle","brindle") else .34))[...,None]
    brow = smoothstep(.18,.03,cheek + ((z-hc.z)/sr - .43)**2 + grain*.5)
    col += brow[...,None]*pts*.46
    if pat in ("socks", "merle", "points"):
        blaze = smoothstep(.17,.09,ax/sr + grain + .06*np.sin(z*21)) * smoothstep(.4,.68,(y-hc.y)/sl)
        bib = smoothstep(.42,.18,ax/sc + grain + .13*np.sin(z*8)) * smoothstep(.08,.26,nrm[...,1]) * smoothstep(1.0,1.3,z/sc) * smoothstep(hc.z,hc.z-.6*sc,z)
        cream = np.maximum(blaze,bib) * .78
        col = col*(1-cream[...,None]) + np.array([.72,.68,.59],np.float32)*cream[...,None]
    # Mottled flanks and a dark lip tapering towards the cheek.
    col *= (1 + grain*1.75)[...,None]
    lip = smoothstep(.065,.01,np.abs(z - (mr.z - spec["muzzle_h"]*sc*.89 - .06*(y-mr.y)))/sc) * smoothstep(mr.y-.16*sc,mr.y+.06*sc,y)
    col *= (1-.86*lip[...,None])
    # Inner ear soft pinkish-taupe skin
    inner_ear = in_ear & (nrm[..., 1] > 0.10 if spec["ear_style"] in ("prick", "semi") else (ax < lm["ear_base"][0] + 0.05 * sc))
    ear_skin = np.array([0.52, 0.34, 0.28], np.float32)
    col = np.where(inner_ear[..., None], col * 0.35 + ear_skin * 0.65, col)

    # Dark lower jaw mouth interior (tongue slightly muted pink on top)
    if np.any(in_jaw):
        mouth_top = in_jaw & (nz > 0.42) & (y < nt.y - 0.10 * sc)
        tongue = np.array([0.36, 0.15, 0.14], np.float32)
        mouth_dark = np.array([0.06, 0.03, 0.03], np.float32)
        col = np.where(mouth_top[..., None], tongue, col)
        col = np.where((in_jaw & (nz > 0.18) & ~mouth_top)[..., None], mouth_dark, col)

    # Subtle Marrow County rain-worn mud & dampness on lower legs/paws
    mud = (1.0 - smoothstep(0.05 * sc, 0.48 * sc, z)) * smoothstep(0.32, 0.72, vnoise3(x, y, z, 6.2, 131)) * 0.38
    mud_col = np.array([0.11, 0.095, 0.075], np.float32)
    col = col * (1.0 - mud[..., None]) + mud_col * mud[..., None]

    # Fur grain + Cycles AO shading
    col *= fur[..., None]
    ao_k = 0.58
    col *= (1.0 - ao_k + ao_k * (ao ** 0.85))[..., None]

    # Dark wet leather nose (painted AFTER fur grain so nose looks clean leather, not furry!)
    d_nose = np.sqrt((x / (spec["nose_r"] * 1.48 * sc)) ** 2 + ((y - nt.y) / (spec["nose_r"] * 1.25 * sc)) ** 2 + ((z - nt.z - .045*sc) / (spec["nose_r"] * 1.25 * sc)) ** 2)
    nose_m = smoothstep(1.05, 0.72, d_nose) * (tag_f < 0.5)
    nose_base = np.array([0.025, 0.024, 0.026], np.float32)
    # subtle wet nose sheen on upper tip
    nose_hi = smoothstep(0.25, 0.75, nz) * smoothstep(0.25, 0.85, nrm[..., 1]) * nose_m * 0.22
    col = col * (1.0 - nose_m[..., None]) + (nose_base + nose_hi[..., None]) * nose_m[..., None]
    # sculpted nostril pits
    for sgn in (-1.0, 1.0):
        nd = np.sqrt(((x - sgn * spec["nose_r"] * 0.46 * sc) / (0.026 * sc)) ** 2 + ((y - (nt.y + spec["nose_r"] * 0.95 * sc)) / (0.045 * sc)) ** 2 + ((z - (nt.z + 0.045 * sc)) / (0.022 * sc)) ** 2)
        nm = smoothstep(1.0, 0.4, nd)
        col = col * (1.0 - nm[..., None] * 0.85)

    # Nostril slits read even in oblique firelight.
    pad = spec["nose_r"] * sc
    nostril = ((ax/pad-.52)/.29)**2 + (((z-nt.z)/pad-.43-.18*ax/pad)/.20)**2
    pocket = smoothstep(1.32,.42,nostril)*smoothstep(.42,.78,(y-nt.y)/pad)
    col = col*(1-.96*pocket[...,None]) + .063*nose_m[...,None]*(1-pocket[...,None])

    # Dark glossy eyelids & eyeballs with amber/blue iris + pupil + crisp catchlight
    sr = spec["skull_r"] * sc
    slen = spec["skull_len"] * sc
    er = max(0.042, sr * 0.17)
    # Subtle dark eyelid rim on body pixels right around each eye socket
    for sgn in (-1.0, 1.0):
        ep = hc + Vector((sgn * sr * 0.59, slen * 0.612, sr * 0.113))
        d_lid = np.sqrt(((x - ep.x) / (er * 1.38)) ** 2 + ((y - ep.y) / (er * 1.32)) ** 2 + ((z - ep.z) / (er * 1.38)) ** 2)
        lid_m = smoothstep(1.12, 0.85, d_lid) * (tag_f < 0.5)
        col = col * (1.0 - lid_m[..., None] * 0.68) + np.array([0.04, 0.032, 0.028], np.float32) * (lid_m[..., None] * 0.68)
    if np.any(in_eye):
        iris_boost = 1.05 if cspec["pattern"] == "merle" else 1.17
        iris_col = np.clip(eye_col * iris_boost, 0.0, 1.0)
        eye_c = np.full_like(col, iris_col)
        for sgn in (-1.0, 1.0):
            ep = hc + Vector((sgn * sr * 0.59, slen * 0.612, sr * 0.113))
            ex_d = (x - ep.x) / er
            ey_d = (y - ep.y) / er
            ez_d = (z - ep.z) / er
            # pupil looking forward-slightly-outward
            forward_dot = np.clip(ey_d * 0.82 + ex_d * (sgn * 0.56) + ez_d * 0.08, -1.0, 1.0)
            pupil = smoothstep(0.805, 0.89, forward_dot)
            iris = smoothstep(0.42, 0.62, forward_dot)
            eye_side = np.sign(x) == sgn
            c_loc = np.array([0.06, 0.045, 0.036], np.float32) * (1.0 - iris[..., None]) + iris_col * iris[..., None]
            c_loc = c_loc * (1.0 - pupil[..., None]) + np.array([0.008, 0.008, 0.010], np.float32) * pupil[..., None]
            # tilted wet specular catchlight visible from 3/4 face angle
            glint = smoothstep(0.899, 0.936, ey_d * 0.68 + ez_d * 0.52 + ex_d * (sgn * 0.52))
            c_loc = np.clip(c_loc + glint[..., None] * 0.92, 0.0, 1.0)
            eye_c = np.where((in_eye & eye_side)[..., None], c_loc, eye_c)
        col = np.where(in_eye[..., None], eye_c, col)

    # Dark paw pads/claws at very bottom
    claw_m = (1.0 - smoothstep(0.0, 0.048 * sc, z)) * smoothstep(0.35, 0.8, 1.0 - np.abs(nz))
    col = col * (1.0 - claw_m[..., None] * 0.65) + np.array([0.035, 0.032, 0.030], np.float32) * (claw_m[..., None] * 0.65)

    # Slight grounded Marrow County desaturation
    grey = col.mean(axis=2, keepdims=True)
    col = np.clip(grey + (col - grey) * 0.90, 0.0, 1.0)

    rgba = np.ones((H, W, 4), np.float32)
    rgba[..., :3] = col
    img = bpy.data.images.new(os.path.basename(out_path), W, H, alpha=False)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = out_path
    img.file_format = "PNG"
    img.save()
    return img


def apply_coat_material(ob, img, name):
    ob.data.materials.clear()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    bsdf = nt.nodes["Principled BSDF"]
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.78
    ob.data.materials.append(mat)


def render_sheet(out_path, ob, size_vec, cell_w=380, cell_h=300):
    """Render a 2x2 studio contact sheet (side, 3/4 front, face close-up, 3/4 rear) with Marrow County 3-point lighting."""
    s = bpy.context.scene
    s.cycles.samples = 18
    s.cycles.use_denoising = False
    lights = []
    # 3-point AREA studio lighting matching assets/people/build.py
    for loc, energy, sz, col in (
        ((6, 7, 7), 850, 3.2, (1.0, 0.94, 0.85)),
        ((-6, 3, 5), 290, 4.0, (0.64, 0.76, 1.0)),
        ((0, -7, 6), 460, 3.0, (0.82, 0.90, 1.0)),
    ):
        ld = bpy.data.lights.new("L", "AREA")
        ld.energy, ld.size, ld.color = energy, sz, col
        lo = bpy.data.objects.new("L", ld)
        lo.location = loc
        lo.rotation_euler = (Vector((0, 0, size_vec[2] * 0.45)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        s.collection.objects.link(lo)
        lights.append(lo)

    v = np.array([x.co for x in ob.data.vertices])
    vmin, vmax = v.min(0), v.max(0)
    mid = Vector(((vmin[0] + vmax[0]) * 0.5, (vmin[1] + vmax[1]) * 0.5, (vmin[2] + vmax[2]) * 0.48))
    r = float(np.linalg.norm(vmax - vmin))
    head_y = vmax[1] - 0.56
    head_z = vmax[2] - 0.49
    head_mid = Vector((0.0, head_y, head_z))

    cams = [
        (mid + Vector((r * 1.48, 0.05, 0.22)), mid, 50),                   # side profile (full nose to tail)
        (mid + Vector((r * 1.08, r * 1.02, 0.52)), mid, 50),               # 3/4 front
        (head_mid + Vector((1.75, 2.05, 0.28)), head_mid, 56),             # face close-up (ears + nose unclipped)
        (mid + Vector((-r * 1.05, -r * 1.02, 0.58)), mid, 50),             # 3/4 rear
    ]
    tiles = []
    for idx, (loc, at, lens) in enumerate(cams):
        cd = bpy.data.cameras.new(f"cam_{idx}")
        cd.lens = lens
        co = bpy.data.objects.new(f"cam_{idx}", cd)
        co.location = loc
        co.rotation_euler = (at - loc).to_track_quat("-Z", "Y").to_euler()
        s.collection.objects.link(co)
        s.camera = co
        s.render.resolution_x, s.render.resolution_y = cell_w, cell_h
        tmp = f"{out_path}_t{idx}.png"
        s.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        ti = bpy.data.images.load(tmp)
        arr = np.empty(cell_w * cell_h * 4, np.float32)
        ti.pixels.foreach_get(arr)
        tiles.append(arr.reshape(cell_h, cell_w, 4))
        bpy.data.images.remove(ti)
        os.remove(tmp)
        bpy.data.objects.remove(co)

    grid = np.zeros((cell_h * 2, cell_w * 2, 4), np.float32)
    grid[..., 3] = 1.0
    # top-left = side, top-right = 3/4 front, bottom-left = face close-up, bottom-right = 3/4 rear
    grid[cell_h:cell_h * 2, 0:cell_w] = tiles[0]
    grid[cell_h:cell_h * 2, cell_w:cell_w * 2] = tiles[1]
    grid[0:cell_h, 0:cell_w] = tiles[2]
    grid[0:cell_h, cell_w:cell_w * 2] = tiles[3]
    gim = bpy.data.images.new("sheet", cell_w * 2, cell_h * 2, alpha=False)
    gim.pixels.foreach_set(grid.ravel())
    gim.filepath_raw = out_path
    gim.file_format = "PNG"
    gim.save()
    bpy.data.images.remove(gim)
    for lo in lights:
        bpy.data.objects.remove(lo)


def render_posed_test(out_path, ob, rig, size_vec):
    """Deform the actual armature into a trot + open-mouth bark pose and render a side+3/4 check."""
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    pb = rig.pose.bones
    # Open jaw clearly, perk head, wag tail up, stride fore/hind legs cleanly
    if "Jaw" in pb:
        pb["Jaw"].rotation_mode = "XYZ"
        pb["Jaw"].rotation_euler = (-0.52, 0.0, 0.0)
    if "Head" in pb:
        pb["Head"].rotation_mode = "XYZ"
        pb["Head"].rotation_euler = (0.16, 0.0, 0.0)
    if "Tail" in pb:
        pb["Tail"].rotation_mode = "XYZ"
        pb["Tail"].rotation_euler = (0.35, 0.0, 0.0)
    # Trot diagonal pair: L fore forward / R fore back; R hind forward / L hind back
    for bn, rx in (("UpArmL", 0.36), ("LoArmL", -0.18), ("UpArmR", -0.34), ("LoArmR", 0.22), ("ThighL", -0.32), ("CalfL", 0.22), ("ThighR", 0.36), ("CalfR", -0.18)):
        if bn in pb:
            pb[bn].rotation_mode = "XYZ"
            pb[bn].rotation_euler = (rx, 0.0, 0.0)
    bpy.ops.object.mode_set(mode="OBJECT")
    render_sheet(out_path, ob, size_vec, cell_w=340, cell_h=270)
    # Reset pose before export!
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    for b in pb:
        b.rotation_euler = (0.0, 0.0, 0.0)
    bpy.ops.object.mode_set(mode="OBJECT")


def build_breed(name, spec):
    clear_scene()
    lm = compute_landmarks(spec)
    body_ob = build_fused_body(name, spec, lm)
    ear_objs = build_ears(name, spec, lm)
    jaw_ob = build_jaw(name, spec, lm)
    eye_ob = build_eyes(name, spec, lm)
    ob, rig = build_rig_and_weights(name, spec, lm, body_ob, ear_objs, jaw_ob, eye_ob)

    # Unwrap once & bake AO + exact 3D coordinates + normals + region tag at 1024x1024
    pos, nrm, ao, tag_f = unwrap_and_bake_maps(ob, px=1024)
    coat_imgs = {}
    for cn, cspec in COATS.items():
        cp = os.path.join(OUT, f"coat_{name}_{cn}.png")
        img = paint_coat_3d(cn, cspec, spec, lm, pos, nrm, ao, tag_f, cp)
        coat_imgs[cn] = (img, cp)
        print(f"BAKED {name} {cn} {os.path.getsize(cp) // 1024} KB", flush=True)

    # Apply default coat for previews & GLB export
    def_img, _ = coat_imgs[spec["default_coat"]]
    def_img.pack()
    apply_coat_material(ob, def_img, name)

    v = np.array([x.co for x in ob.data.vertices])
    lo, hi = v.min(0), v.max(0)
    sz = hi - lo
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)

    render_sheet(os.path.join(OUT, f"{name}_sheet.png"), ob, sz)
    if name == "dog_shepherd":
        render_posed_test(os.path.join(OUT, "dog_shepherd_posed.png"), ob, rig, sz)

    # Match assets/people/build.py: rotate 180 deg around Z before GLB export with export_yup=True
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
        export_jpeg_quality=92,
        export_normals=True,
    )
    meta = {
        "name": name,
        "tris": tris,
        "bones": 28,
        "size": [round(float(sz[0]), 3), round(float(sz[2]), 3), round(float(sz[1]), 3)],
        "default_coat": spec["default_coat"],
    }
    json.dump(meta, open(os.path.join(OUT, f"{name}.json"), "w"))
    print(f"BUILT {name} {tris} tris 28 bones size={meta['size']} glb={os.path.getsize(glb_path) // 1024} KB", flush=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    names = list(BREEDS) if "--all" in args or not args else args
    for name in names:
        build_breed(name, BREEDS[name])


if __name__ == "__main__":
    main()
