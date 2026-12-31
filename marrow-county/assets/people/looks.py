"""Who the people of Marrow County are: body, clothes, and how far the Set has got.

Positions are in studs on the standing body: x to its right... (its left hand is -x), y forward, z up.
"""

import os

LOOKS = {}
SKIN = "{}/*diffuse*.png"
GAUNT = {"cheek/l-cheek-volume-decr": 0.9, "cheek/r-cheek-volume-decr": 0.9, "cheek/l-cheek-inner-decr": 0.5, "cheek/r-cheek-inner-decr": 0.5, "head/head-fat-decr": 0.6}
MOUTH = {"expression/units/caucasian/mouth-open": 0.7}


def fresh(name, seed, **k):
    look = {"seed": seed, "pallor": 0.5, "dirt": 0.55, "mud": 1.8, "eyes": (0.50, 0.49, 0.43), "sunken": 0.62, "maw": 0.85}
    look.update(k)
    look["shape"] = dict(look["shape"], detail={**GAUNT, **MOUTH, **look["shape"].get("detail", {})})
    LOOKS[name] = look


# -------------------------------------------------------------- Fresh: dressed for the day it happened
fresh("fresh_denim", 3, skin=SKIN.format("middleage_caucasian_male"),
      shape={"age": 0.66, "muscle": 0.45, "weight": 0.38, "detail": {"asym/asym-jaw-2-l": 0.7, "asym/asym-eye-3-r": 0.6}},
      clothes=[{"name": "male_casualsuit01", "tris": 2300, "fade": 0.35, "tint": (0.72, 0.74, 0.78)}, {"name": "shoes01", "tris": 460, "fade": 0.4, "tint": (0.5, 0.42, 0.36)}],
      hair={"name": "short02", "tint": (0.45, 0.36, 0.3)},
      blood_at=[((0.25, 0.5, 4.2), 0.75, 1.0), ((0.02, 0.6, 4.75), 0.4, 0.95), ((1.6, 0.8, 3.5), 0.6, 0.95)])
fresh("fresh_nurse", 5, skin=SKIN.format("middleage_african_female"),
      shape={"male": 0.0, "age": 0.62, "muscle": 0.4, "weight": 0.45, "race": {"african": 1.0}, "detail": {"asym/asym-mouth-1-l": 0.6}},
      clothes=[{"name": "female_casualsuit01", "plain": True, "tris": 1900, "fade": 1.0, "tint": (0.62, 0.78, 0.76), "bands": [(0, 3.02, (0.10, 0.16, 0.24), None)]}, {"name": "shoes04", "tris": 420, "fade": 0.5}],
      hair={"name": "bob01", "tint": (0.35, 0.3, 0.3)}, scalp=(0.09, 0.06, 0.045), pall=(0.24, 0.22, 0.20),
      blood_at=[((-0.3, 0.45, 4.1), 0.75, 1.0), ((-0.62, 0.1, 4.75), 0.5, 0.9), ((-1.5, 0.8, 3.4), 0.5, 0.9)])
fresh("fresh_fisher", 8, skin=SKIN.format("old_caucasian_male"),
      shape={"age": 0.82, "muscle": 0.5, "weight": 0.6, "detail": {"asym/asym-cheek-2-l": 0.8}},
      clothes=[{"name": "toigo_fisherman_sweater", "tris": 1500, "fade": 0.8, "tint": (0.42, 0.50, 0.55), "loose": 0.03}, {"name": "toigo_wool_pants", "tris": 1000, "tint": (0.6, 0.55, 0.45)}, {"name": "toigo_ankle_boots_male", "tris": 460, "tint": (0.5, 0.45, 0.4)}],
      hair={"name": "short02", "tint": (1.5, 1.5, 1.5)}, scalp=(0.4, 0.36, 0.32),
      blood_at=[((0.0, 0.7, 4.5), 0.6, 1.0), ((-0.5, 0.5, 3.6), 0.5, 0.9), ((1.6, 0.9, 3.5), 0.4, 0.9)])
fresh("fresh_waitress", 12, skin=SKIN.format("young_caucasian_female"),
      shape={"male": 0.0, "age": 0.56, "muscle": 0.4, "weight": 0.4, "detail": {"asym/asym-eye-5-l": 0.6}},
      clothes=[{"name": "female_casualsuit01", "plain": True, "tris": 1900, "fade": 0.3, "tint": (0.10, 0.34, 0.33), "bands": [(0, 3.02, (0.055, 0.05, 0.06), None), (3.08, 4.56, (0.62, 0.58, 0.50), 0.2), (4.66, 5.4, (0.62, 0.58, 0.50), 0.42)]}, {"name": "shoes05", "tris": 420, "fade": 0.6, "tint": (0.7, 0.68, 0.6)}],
      hair={"name": "ponytail01", "tint": (0.7, 0.55, 0.4), "tris": 520, "loose": 0.045}, scalp=(0.32, 0.22, 0.14),
      blood_at=[((0.35, 0.4, 4.3), 0.55, 1.0), ((0.0, 0.5, 5.05), 0.25, 0.9), ((-1.4, 0.8, 3.4), 0.6, 0.9)])

# -------------------------------------------------------------- Residents: half-hardened, one side heavier


def resident(name, seed, side, regions, **k):
    s = "_" + side
    grow = [(("clavicle" + s, "upperarm" + s, 1), 0.62, 1.0), (("upperarm" + s, "lowerarm" + s), 0.42, 0.95), ("head", 0.42, 0.55), (("spine_03", "clavicle" + s), 0.55, 0.8)] + regions
    look = {"seed": seed, "pallor": 0.85, "dirt": 0.75, "mud": 2.6, "chalk": 0.75, "eyes": (0.36, 0.35, 0.31), "sunken": 0.75, "maw": 0.9, "maw_colour": (0.05, 0.042, 0.035),
            "blood": (0.018, 0.004, 0.004), "growth": {"regions": grow, "thick": 0.17, "plate": 0.3, "tris": 1500, "spurs": 0.16, "spur": 0.36}, "skin_tris": 1900}
    look.update(k)
    look["shape"] = dict(look["shape"], detail={**GAUNT, **MOUTH, **look["shape"].get("detail", {})})
    LOOKS[name] = look


resident("resident_logger", 21, "l", [(("thigh_l", "calf_l"), 0.36, 0.7), (("lowerarm_l", "hand_l"), 0.36, 0.95)], skin=SKIN.format("middleage_caucasian_male"),
         shape={"age": 0.7, "muscle": 0.65, "weight": 0.5, "height": 0.55, "detail": {"asym/asym-jaw-3-l": 1.0, "asym/asym-eye-8-l": 0.8}},
         clothes=[{"name": "male_casualsuit05", "tris": 1900, "fade": 0.5, "tint": (0.6, 0.58, 0.5)}, {"name": "toigo_ankle_boots_male", "tris": 460, "tint": (0.55, 0.45, 0.35)}],
         hair={"name": "short01", "tint": (0.6, 0.55, 0.5)}, blood_at=[((0.2, 0.6, 4.4), 0.8, 0.9), ((1.6, 0.8, 3.5), 0.6, 0.9)])
resident("resident_farmer", 27, "r", [(("thigh_r", "calf_r", 1), 0.36, 0.85), (("spine_01", "spine_03"), 0.4, 0.4)], skin=SKIN.format("old_caucasian_male"),
         shape={"age": 0.85, "muscle": 0.4, "weight": 0.35, "height": 0.45, "detail": {"asym/asym-jaw-1-r": 1.0, "asym/asym-brown-1-r": 0.8}},
         clothes=[{"name": "male_worksuit01", "tris": 1900, "fade": 0.45, "tint": (0.62, 0.62, 0.62)}, {"name": "shoes02", "tris": 420, "fade": 0.3, "tint": (0.5, 0.5, 0.5)}],
         hair={"name": "short03", "tint": (1.4, 1.5, 1.5)}, scalp=(0.4, 0.38, 0.33), blood_at=[((-0.2, 0.6, 4.3), 0.7, 0.9), ((0, 0.5, 5.0), 0.3, 0.9)])
resident("resident_teacher", 33, "l", [(("neck_01", "head"), 0.4, 0.8), (("lowerarm_l", "hand_l"), 0.3, 0.8), (("pelvis", "thigh_l"), 0.4, 0.6)], skin=SKIN.format("old_caucasian_female"),
         shape={"male": 0.0, "age": 0.8, "muscle": 0.4, "weight": 0.42, "detail": {"asym/asym-eye-6-l": 0.9, "asym/asym-mouth-2-l": 0.8}},
         clothes=[{"name": "toigo_fisherman_sweater", "tris": 1300, "fade": 0.7, "tint": (0.75, 0.62, 0.45), "loose": 0.02}, {"name": "toigo_wool_pants", "tris": 900, "tint": (0.45, 0.45, 0.55)}, {"name": "shoes03", "tris": 380}],
         hair={"name": "bob02", "tint": (0.8, 0.78, 0.74)}, scalp=(0.4, 0.37, 0.33), blood_at=[((0, 0.6, 4.6), 0.5, 0.9), ((0.6, 0.5, 3.4), 0.5, 0.8)])

# -------------------------------------------------------------- The Doorman: arms fused into a slab
LOOKS["doorman"] = {
    "seed": 41, "skin": SKIN.format("old_caucasian_male"), "pallor": 1.0, "dirt": 0.85, "mud": 2.4, "chalk": 0.9, "eyes": (0.3, 0.3, 0.26), "sunken": 1.0, "maw": 0.9, "maw_colour": (0.05, 0.042, 0.035),
    "blood": (0.018, 0.004, 0.004), "skin_tris": 1500, "lichen": 0.6,
    "shape": {"age": 0.72, "muscle": 0.95, "weight": 0.85, "height": 0.8, "detail": {**GAUNT, **MOUTH, "asym/asym-jaw-2-l": 1.0, "torso/torso-scale-horiz-incr": 1.0, "torso/torso-vshape-incr": 1.0}},
    "clothes": [{"name": "male_worksuit01", "tris": 1700, "fade": 0.7, "tint": (0.42, 0.40, 0.40)}, {"name": "shoes01", "tris": 420, "fade": 0.6, "tint": (0.35, 0.33, 0.3)}],
    "blood_at": [((0, 0.8, 4.8), 0.8, 0.8)],
    "growth": [
        {"regions": [(("clavicle_l", "upperarm_l", 1), 0.75, 1.0), (("clavicle_r", "upperarm_r", 1), 0.75, 1.0), (("neck_01", "head"), 0.55, 0.85), (("spine_03", "neck_01"), 0.6, 0.8)], "thick": 0.24, "plate": 0.4, "tris": 1400, "spurs": 0.22, "spur": 0.5, "tint": (0.38, 0.35, 0.29)},
        {"regions": [(("lowerarm_l", "hand_l", 1), 0.62, 1.1), (("lowerarm_r", "hand_r", 1), 0.62, 1.1), (("upperarm_l", "lowerarm_l"), 0.42, 0.9), (("upperarm_r", "lowerarm_r"), 0.42, 0.9)], "thick": 0.42, "plate": 0.5, "tris": 1800, "spurs": 0.1, "spur": 0.4, "tint": (0.40, 0.37, 0.31)},
    ],
}



# -------------------------------------------------------------- The Crusted: the plates themselves are in crust.py
def crusted(name, seed, **k):
    grow = [(("spine_03", "neck_01"), 0.62, 0.8), (("clavicle_l", "upperarm_l", 1), 0.5, 0.75), (("clavicle_r", "upperarm_r", 1), 0.5, 0.75), (("lowerarm_l", "hand_l"), 0.3, 0.6), (("lowerarm_r", "hand_r"), 0.3, 0.6)]
    look = {"seed": seed, "pallor": 0.9, "dirt": 0.7, "mud": 2.3, "chalk": 0.8, "eyes": (0.34, 0.33, 0.29), "sunken": 1.0, "maw": 1.0, "maw_colour": (0.03, 0.01, 0.009), "blood": (0.030, 0.004, 0.004),
            "growth": {"regions": grow, "thick": 0.13, "plate": 0.3, "tris": 1300, "spurs": 0.1, "spur": 0.25}, "skin_tris": 2300,
            # what's under the plates has never healed
            "raw": 0.42}
    look.update(k)
    look["shape"] = dict(look["shape"], detail={**GAUNT, "expression/units/caucasian/mouth-open": 1.0, **look["shape"].get("detail", {})})
    LOOKS[name] = look


crusted("crusted_miller", 71, skin=SKIN.format("middleage_caucasian_male"),
        shape={"age": 0.68, "muscle": 0.85, "weight": 0.62, "height": 0.5, "detail": {"torso/torso-scale-horiz-incr": 0.8, "torso/torso-vshape-incr": 0.5, "neck/neck-scale-horiz-incr": 1.0, "asym/asym-jaw-3-l": 1.0}},
        clothes=[{"name": "toigo_basic_tucked_t-shirt", "tris": 1000, "fade": 1.0, "tint": (0.62, 0.58, 0.48), "loose": 0.02}, {"name": "cortu_cargo_pants", "tris": 1100, "loose": 0.02, "bands": [(-1, 9, (0.24, 0.19, 0.13), None)]}, {"name": "toigo_ankle_boots_male", "tris": 460, "tint": (0.45, 0.36, 0.27)}])
crusted("crusted_pumps", 77, skin=SKIN.format("middleage_african_male"), pall=(0.24, 0.22, 0.20),
        shape={"age": 0.74, "muscle": 0.7, "weight": 0.78, "height": 0.42, "race": {"african": 1.0}, "detail": {"torso/torso-scale-horiz-incr": 0.6, "neck/neck-scale-horiz-incr": 1.0, "asym/asym-jaw-1-r": 1.0}},
        clothes=[{"name": "namuhekam_male_polo_shirt", "tris": 1100, "fade": 0.9, "tint": (0.62, 0.20, 0.12), "loose": 0.02}, {"name": "toigo_wool_pants", "tris": 1000, "tint": (0.22, 0.24, 0.30), "loose": 0.02}, {"name": "shoes01", "tris": 420, "fade": 0.6, "tint": (0.35, 0.33, 0.3)}])

# -------------------------------------------------------------- The Dowser: no eyes left, and fingers like a blind man's cane
RODS = {"index": 2.75, "middle": 2.55, "ring": 1.9, "pinky": 1.15}


def rods(pieces, joints):
    """Each finger grown out into a long knuckled rod, riding on our two finger bones"""
    from build import Piece
    import math
    import numpy as np
    r = np.random.default_rng(17)
    names = list(pieces[0].w)
    v, faces, w = [], [], {b: [] for b in names}
    n = 6
    for s in "lr":
        wrist = joints["hand_" + s][0]
        along = joints["middle_01_" + s][0] - wrist
        along /= np.linalg.norm(along)
        for f, long in RODS.items():
            a, b = joints[f"{f}_01_{s}"][0], joints[f"{f}_02_{s}"][0]
            tip = joints[f"{f}_03_{s}"][1]
            way = (tip - a) / np.linalg.norm(tip - a)
            way = way * 0.45 + along * 0.55
            way /= np.linalg.norm(way)
            u = np.cross(way, [0, 0, 1.0])
            u /= np.linalg.norm(u)
            t = np.cross(way, u)
            rings = [(0.0, 0.060), (0.05, 0.072), (0.10, 0.058), (0.27, 0.047), (0.33, 0.062), (0.38, 0.046), (0.60, 0.034), (0.65, 0.047), (0.70, 0.032), (0.97, 0.014)]
            bend = r.normal(0, 0.035, (len(rings), 2)).cumsum(0) * 0.6
            first = len(v)
            for i, (at, rad) in enumerate(rings):
                mid = a - way * 0.04 + way * long * at + (u * bend[i][0] + t * bend[i][1]) * at * long * 0.35
                for k in range(n):
                    an = 2 * math.pi * (k + 0.5 * (i % 2)) / n
                    v.append(mid + (u * math.cos(an) + t * math.sin(an)) * rad * r.uniform(0.86, 1.14))
                    for q in names:
                        w[q].append(0.0)
                    w[f"{f}_01_{s}" if at < 0.12 else f"{f}_02_{s}"][-1] = 1.0
            for i in range(len(rings) - 1):
                for k in range(n):
                    p, q = first + i * n + k, first + i * n + (k + 1) % n
                    faces.append([(p, -1), (q, -1), (q + n, -1), (p + n, -1)])
            end = len(v)
            v.append(a + way * long * 1.0 + (u * bend[-1][0] + t * bend[-1][1]) * long * 0.35)
            for q in names:
                w[q].append(0.0)
            w[f"{f}_02_{s}"][-1] = 1.0
            for k in range(n):
                faces.append([(end - n + k, -1), (end - n + (k + 1) % n, -1), (end, -1)])
    # nothing left to see with: it's grown shut
    from crust import slab
    face = np.mean([joints["eye_l"][0], joints["eye_r"][0]], 0) + np.array([0, -0.29, 0.06])
    skull = np.array([0.255, 0.345, 0.36])
    lots = [slab(r, face, skull, az, el, w_, h_, th, 0.05, roll=ro) for az, el, w_, h_, th, ro in ((-34, -4, 0.30, 0.22, 0.045, 8), (30, -6, 0.32, 0.24, 0.045, -10), (-62, 8, 0.30, 0.26, 0.05, 4), (58, 4, 0.30, 0.24, 0.05, 0), (-14, 9, 0.34, 0.24, 0.05, -6), (18, 15, 0.36, 0.22, 0.055, 10))]
    fv, ff = [], []
    for a, b in lots:
        ff += [[(int(i) + sum(map(len, fv)), -1) for i in t_] for t_ in b]
        fv.append(a)
    fv = np.concatenate(fv)
    pieces.append(Piece("mask", fv, ff, np.zeros((0, 2)), {b: np.full(len(fv), 1.0 if b == "head" else 0.0) for b in names}, 300, "growth", None, (0.56, 0.52, 0.43)))
    pieces.append(Piece("rods", np.array(v), faces, np.zeros((0, 2)), {b: np.array(x) for b, x in w.items()}, 1400, "growth", None, (0.50, 0.45, 0.35)))


def pillbox(pieces, joints):
    """The hat that goes with the jacket"""
    from build import Piece
    import math
    import numpy as np
    rods(pieces, joints)
    names = list(pieces[0].w)
    at = np.mean([joints["eye_l"][0], joints["eye_r"][0]], 0) + np.array([0.05, -0.26, 0.335])
    n, v, faces = 16, [], []
    for z, rad in ((-0.03, 0.285), (0.06, 0.292), (0.065, 0.280), (0.17, 0.272), (0.195, 0.255)):
        for k in range(n):
            a = 2 * math.pi * k / n
            x, y = rad * math.cos(a), rad * 1.12 * math.sin(a)
            v.append(at + np.array([x, y, z + x * 0.22 + y * 0.10]))
    for i in range(4):
        faces += [[(i * n + k, -1), (i * n + (k + 1) % n, -1), ((i + 1) * n + (k + 1) % n, -1), ((i + 1) * n + k, -1)] for k in range(n)]
    faces.append([(4 * n + k, -1) for k in range(n)])
    v = np.array(v)
    w = {b: np.full(len(v), 1.0 if b == "head" else 0.0) for b in names}
    pieces.append(Piece("hat", v, faces, np.zeros((0, 2)), w, 200, "cloth", None, (0.21, 0.028, 0.032)))


def dowser(name, seed, **k):
    grow = [(("lowerarm_l", "hand_l", 1), 0.27, 0.9), (("lowerarm_r", "hand_r", 1), 0.27, 0.9)]
    look = {"seed": seed, "pallor": 1.0, "dirt": 0.6, "mud": 1.6, "chalk": 0.6, "eyes": (0.4, 0.38, 0.32), "sunken": 0.4, "maw": 0.75, "maw_colour": (0.045, 0.02, 0.018), "blood": (0.018, 0.004, 0.004), "lichen": 0.1,
            "growth": {"regions": grow, "thick": 0.085, "plate": 0.17, "tris": 700, "spurs": 0.05, "spur": 0.1, "detail": 0.05, "tint": (0.50, 0.46, 0.37)}, "skin_tris": 2000, "edit": rods}
    look.update(k)
    longer = {f"arms/{s}-{p}arm-scale-vert-incr": 0.8 for s in "lr" for p in ("upper", "lower")}
    look["shape"] = dict(look["shape"], detail={**GAUNT, "neck/neck-scale-vert-incr": 1.0, "head/head-scale-vert-incr": 0.5, "torso/torso-scale-depth-decr": 0.6, **longer, **look["shape"].get("detail", {})})
    LOOKS[name] = look


dowser("dowser_usher", 83, skin=SKIN.format("old_caucasian_male"),
       shape={"age": 0.8, "muscle": 0.2, "weight": 0.12, "height": 0.70},
       clothes=[{"name": "toigo_suit_with_dinner_jacket", "tris": 1900, "tint": (0.21, 0.028, 0.032)}, {"name": "shoes02", "tris": 420, "fade": 0.6, "tint": (0.25, 0.23, 0.22)}],
       hair={"name": "short02", "tint": (0.75, 0.74, 0.70), "fade": 0.9}, scalp=(0.34, 0.32, 0.28), blood_at=[((0.0, 0.5, 5.3), 0.35, 0.8)], edit=pillbox)
dowser("dowser_piano", 89, skin=SKIN.format("old_caucasian_female"),
       shape={"male": 0.0, "age": 0.84, "muscle": 0.2, "weight": 0.15, "height": 0.76},
       clothes=[{"name": "female_elegantsuit01", "tris": 1900, "fade": 0.45, "tint": (0.62, 0.60, 0.58)}, {"name": "shoes03", "tris": 420, "fade": 0.6, "tint": (0.4, 0.36, 0.33)}],
       hair={"name": "bob01", "tint": (1.5, 1.5, 1.5), "fade": 0.8}, scalp=(0.42, 0.40, 0.37), blood_at=[((0.2, 0.5, 4.6), 0.5, 0.8)])


# -------------------------------------------------------------- The Repeater: the night operator, from the telephone exchange
STOPS = ((-0.150, 0.50), (-0.076, 0.74), (0.0, 0.96), (0.076, 0.80), (0.150, 0.56))  # how far across, and how long: a set of pipes


def tube(path, rads, n=7, cap=True):
    """A pipe along some points: its corners and its faces"""
    import math
    import numpy as np
    path = [np.array(p, float) for p in path]
    v, faces = [], []
    for i, (p, r) in enumerate(zip(path, rads)):
        way = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        way = way / max(np.linalg.norm(way), 1e-9)
        u = np.cross(way, [0.0, 1.0, 0.15])
        u /= np.linalg.norm(u)
        t = np.cross(way, u)
        v += [p + (u * math.cos(2 * math.pi * k / n) + t * math.sin(2 * math.pi * k / n)) * r for k in range(n)]
    for i in range(len(path) - 1):
        faces += [[(i * n + k, -1), (i * n + (k + 1) % n, -1), ((i + 1) * n + (k + 1) % n, -1), ((i + 1) * n + k, -1)] for k in range(n)]
    if cap:
        faces.append([(k, -1) for k in range(n)][::-1])
        faces.append([((len(path) - 1) * n + k, -1) for k in range(n)])
    return np.array(v), faces


def pipes(pieces, joints):
    """What's grown down the front of its throat, and what it still has on round its neck"""
    from build import Piece
    import math
    import numpy as np
    r = np.random.default_rng(31)
    names = list(pieces[0].w)

    def lay(name, lots, on, tris, kind, tint, clean=0.0):
        vs, fs, n = [], [], 0
        for v, f in lots:
            fs += [[(i + n, -1) for i, _ in q] for q in f]
            vs.append(v)
            n += len(v)
        vs = np.concatenate(vs)
        pieces.append(Piece(name, vs, fs, np.zeros((0, 2)), {b: np.full(len(vs), 1.0 if b == on else 0.0) for b in names}, tris, kind, None, tint, {"clean": clean}))

    neck, head = joints["neck_01"][0], joints["head"][0]
    mouth = np.mean([joints["eye_l"][0], joints["eye_r"][0]], 0) + np.array([0, 0.02, -0.40])
    front = lambda x, z: 0.215 - 2.6 * x * x + 0.07 * max(0.0, (neck[2] + 0.12 - z) / 0.4)
    stops, holes = [], []
    top = mouth[2] - 0.10
    for x, long in STOPS:
        n = 9
        path, rads = [], []
        for i in range(n):
            u = i / (n - 1)
            z = top - abs(x) * 0.25 - long * u
            path.append((x * (1 - 0.1 * u) + r.normal(0, 0.004), neck[1] + front(x, z) + 0.03 + 0.05 * u, z))
            rads.append((0.030 if i == 0 else 0.041 + 0.007 * math.sin(i * 2.1 + x * 40)) * (1.28 if i == n - 1 else 1))
        stops.append(tube(path, rads, 7))
        for k in ((0.30, 0.46, 0.62) if long > 0.6 else (0.4, 0.62)):
            c = np.array(path[int(round(k * (n - 1)))])
            holes.append(tube([c + (0, 0.030, 0), c + (0, 0.0475, 0)], [0.020, 0.020], 6))
        end = np.array(path[-1])
        holes.append(tube([end + (0, 0, 0.004), end - (0, 0, 0.006)], [0.040, 0.040], 7))
    # where they've run together, across the back of them
    from crust import slab
    for z, w in ((top - 0.13, 0.42), (top - 0.34, 0.44)):
        a, b = slab(r, np.array([0, neck[1] - 0.02, z]), np.array([0.20, 0.215, 0.24]), 0, 0, w, 0.13, 0.05, 0.05, roll=r.uniform(-4, 4))
        stops.append((a, [[(int(i), -1) for i in q] for q in b]))
    lay("pipes", stops, "neck_01", 900, "growth", (0.60, 0.56, 0.46))
    lay("stops", holes, "neck_01", 260, "cloth", (0.012, 0.011, 0.010), 1.0)
    # the headset, down round its neck: a band round the back, a cup on each collarbone, and the lead with nothing on the end of it
    mid = np.array([0, neck[1] - 0.01, neck[2] + 0.05])
    band = [mid + np.array([0.31 * math.sin(a), 0.27 * -math.cos(a), 0.10 * math.cos(a)]) for a in np.linspace(-1.95, 1.95, 13)]
    lots = [tube(band, [0.024] * 13, 6)]
    for s in (-1, 1):
        c = band[0 if s < 0 else -1]
        lots.append(tube([c + (0.0, -0.045, 0), c + (0.0, 0.0, 0), c + (0.0, 0.05, -0.01), c + (0.0, 0.062, -0.012)], [0.10, 0.125, 0.125, 0.085], 12))
    c = band[-1]
    lots.append(tube([c + (0.03, 0.05, -0.06), c + (-0.03, 0.14, -0.14), c + (-0.10, 0.17, -0.16)], [0.014, 0.014, 0.026], 5))
    lots.append(tube([band[0] + np.array([0, 0.03, -0.10]) + np.array([0.02 * math.sin(i * 1.4), 0.035 * math.sin(i * 0.5), -0.135 * i]) for i in range(10)], [0.013] * 9 + [0.024], 5))
    lay("headset", lots, "spine_03", 560, "cloth", (0.030, 0.029, 0.031), 0.85)


# (nothing on this one's bled: it's gone up as it is, and the owner's rule is that nothing that has does)
LOOKS["repeater_operator"] = {
    "seed": 137, "skin": SKIN.format("middleage_caucasian_female"), "pallor": 1.0, "dirt": 0.45, "mud": 1.3, "chalk": 0.7, "eyes": (0.52, 0.51, 0.46), "sunken": 0.7, "maw": 1.0, "maw_colour": (0.020, 0.018, 0.018),
    "blood": (0.030, 0.028, 0.026), "skin_tris": 2300, "edit": pipes, "blood_at": [],
    "shape": {"male": 0.0, "age": 0.7, "muscle": 0.25, "weight": 0.16, "height": 0.74,
              "detail": {**GAUNT, "expression/units/caucasian/mouth-open": 1.0, "neck/neck-scale-vert-incr": 1.0, "head/head-scale-vert-incr": 0.35, "chin/chin-height-incr": 0.5}},
    "clothes": [{"name": "toigo_fisherman_sweater", "tris": 1200, "fade": 1.0, "loose": 0.03, "clean": 0.45, "bands": [(-1, 9, (0.62, 0.47, 0.20), None)]}, {"name": "toigo_wool_pants", "tris": 900, "fade": 0.7, "tint": (0.30, 0.27, 0.27)}, {"name": "shoes03", "tris": 380, "fade": 0.5, "tint": (0.34, 0.30, 0.27)}],
    "hair": {"name": "bob01", "tint": (0.62, 0.60, 0.50), "fade": 0.5, "clean": 0.5}, "scalp": (0.17, 0.15, 0.12),
    "growth": {"regions": [(("neck_01", "head"), 0.20, 0.55), (("spine_03", "neck_01"), 0.34, 0.6)], "thick": 0.06, "plate": 0.16, "tris": 420, "spurs": 0.03, "spur": 0.08, "detail": 0.05, "tint": (0.56, 0.52, 0.43)},
}


# -------------------------------------------------------------- The Bellwether: the sexton of St Brannock's, in Tallow
def tails(pieces, joints):
    """The bottom half of his good black coat, down to the knee and open at the front. (What's come up down the top half is in
    sexton.py: it comes off by itself)"""
    from build import Piece
    import math
    import numpy as np
    r = np.random.default_rng(61)
    names = list(pieces[0].w)
    hip, knee = joints["thigh_l"][0], joints["calf_l"][0]
    top, low = hip[2] + 0.02, knee[2] - 0.16
    cy = joints["pelvis"][0][1] - 0.02
    solid = np.concatenate([p.v for p in pieces if p.kind not in ("eye", "hair")])
    across, rows = 30, 8
    ang = np.linspace(math.radians(-14), math.radians(338), across)  # 0 is straight ahead of him, and one side's buttoned over the other
    v, w = [], []
    for i in range(rows):
        u = i / (rows - 1)
        z = top + (low - top) * u
        if i == 0:
            near = solid[(np.abs(solid[:, 2] - z) < 0.12) & (np.abs(solid[:, 0]) < 0.95)]
            gx, gy = max(0.50, np.percentile(np.abs(near[:, 0]), 97)), max(0.36, np.percentile(np.abs(near[:, 1] - cy), 97))
        rx, ry = gx - 0.06 + 0.30 * u ** 0.7, gy - 0.06 + 0.34 * u ** 0.7  # (it comes out from under the rest of it)
        for k, a in enumerate(ang):
            fold = 1 + 0.07 * u * math.sin(a * 7 + 0.6) + 0.02 * u * r.normal() + (0.05 if k > across - 4 else 0)
            v.append((math.sin(a) * rx * fold, cy + math.cos(a) * ry * fold, z + (0.05 * math.sin(k * 1.7) + r.normal(0, 0.02)) * (i == rows - 1)))
            side = max(-1.0, min(1.0, math.sin(a) * 1.8))
            leg = 0.72 * min(1.0, u * 1.25)
            w.append({"thigh_r": leg * max(0.0, 0.5 + 0.5 * side), "thigh_l": leg * max(0.0, 0.5 - 0.5 * side), "pelvis": 1 - leg})
    n = len(v)
    # (it's got an inside)
    mid = np.array([0, cy, 0])
    for q in list(v):
        d = (np.array(q) - mid) * (1, 1, 0)
        v.append(tuple(np.array(q) - d / max(np.linalg.norm(d), 1e-6) * 0.035))
    w += w
    f = []
    for i in range(rows - 1):
        for k in range(across - 1):
            a, b, c, d = i * across + k, i * across + k + 1, (i + 1) * across + k + 1, (i + 1) * across + k
            f += [[(a, -1), (b, -1), (c, -1), (d, -1)], [(n + d, -1), (n + c, -1), (n + b, -1), (n + a, -1)]]
    rim = [i * across for i in range(rows)], [(i + 1) * across - 1 for i in range(rows)][::-1], [(rows - 1) * across + k for k in range(across)]
    for e in rim:
        for a, b in zip(e, e[1:]):
            f.append([(a, -1), (b, -1), (n + b, -1), (n + a, -1)])
    pieces.append(Piece("tails", np.array(v, float), f, np.zeros((0, 2)), {b: np.array([x.get(b, 0.0) for x in w]) for b in names}, 760, "cloth", None, (0.040, 0.038, 0.042), {"fade": 0.5}))


# (nor on this one)
LOOKS["bellwether_sexton"] = {
    "seed": 149, "skin": SKIN.format("old_caucasian_male"), "pallor": 0.95, "dirt": 0.45, "mud": 1.7, "chalk": 0.85, "eyes": (0.50, 0.49, 0.44), "sunken": 0.8, "maw": 0.3, "maw_colour": (0.05, 0.045, 0.04),
    "blood": (0.030, 0.028, 0.026), "skin_tris": 1700, "edit": tails, "blood_at": [], "lichen": 0.4,
    "shape": {"age": 0.92, "muscle": 0.55, "weight": 0.42, "height": 0.72, "detail": {**GAUNT, "neck/neck-scale-vert-incr": 0.4, "chin/chin-height-incr": 0.6}},
    "clothes": [{"name": "toigo_male_double-breasted_suit", "tris": 1900, "fade": 0.5, "tint": (0.085, 0.08, 0.088)}, {"name": "shoes01", "tris": 420, "fade": 0.5, "tint": (0.16, 0.15, 0.15)}],
    "growth": {"regions": [(("spine_03", "neck_01"), 0.52, 0.75), (("clavicle_l", "upperarm_l", 1), 0.44, 0.7), (("clavicle_r", "upperarm_r", 1), 0.44, 0.7)], "thick": 0.12, "plate": 0.26, "tris": 900, "spurs": 0.08, "spur": 0.16, "tint": (0.54, 0.50, 0.41)},
}


# -------------------------------------------------------------- The Wrack: what the sea's had for a while
def weed(pieces, joints):
    """Grown over with what grows on anything that's left down there: ribbons of it, by the root"""
    from build import Piece, tri_normals
    from crust import on
    import math
    import numpy as np
    r = np.random.default_rng(23)
    names = list(pieces[0].w)
    solid = [p for p in pieces if p.kind not in ("eye", "hair")]
    V, N = np.concatenate([p.v for p in solid]), np.concatenate([tri_normals(p.v, p.faces) for p in solid])
    W = np.stack([np.concatenate([p.w[b] for p in solid]) for b in names], 1)
    v, faces, w = [], [], []

    def ribbon(path, out, wide, weights):
        """A flat strip along a path. out: which way its face is turned, at each point of it"""
        n = len(path)
        first = len(v)
        ph = r.uniform(0, 6)
        for i, c in enumerate(path):
            u = i / (n - 1)
            way = path[min(i + 1, n - 1)] - path[max(i - 1, 0)]
            way /= np.linalg.norm(way)
            side = np.cross(way, out[i])
            side /= max(np.linalg.norm(side), 1e-6)
            face = np.cross(side, way)
            k = wide * min(1, 0.35 + 3 * u) * (1 - 0.75 * u ** 2.2) * (1 + 0.22 * math.sin(ph + i * 2.3))
            curl = 0.25 * math.sin(ph + i * 1.1)
            for a, b in ((-k, curl * k), (0, 0.012), (k, -curl * k), (0, -0.006)):
                v.append(c + side * a + face * b)
                w.append(weights(u))
        for i in range(n - 1):
            for q in range(4):
                a, b = first + i * 4 + q, first + i * 4 + (q + 1) % 4
                faces.append([(a, -1), (b, -1), (b + 4, -1), (a + 4, -1)])
        faces.append([(first + q, -1) for q in (3, 2, 1, 0)])
        faces.append([(first + (n - 1) * 4 + q, -1) for q in range(4)])

    def bone(name):
        e = np.zeros(len(names))
        e[names.index(name)] = 1
        return e

    def hang(test, count, long, wide, fall, to=None, share=0.0, off=0.55):
        """From wherever on it that is, down"""
        left = count
        for i in r.permutation(len(V)):
            if left == 0:
                break
            if not test(V[i], N[i]):
                continue
            left -= 1
            size = r.uniform(*long)
            at, way = V[i] + N[i] * 0.02, N[i] * off + np.array(fall)
            path, out = [], []
            steps = 6
            turn = r.normal(0, 0.10, 3)
            for s in range(steps + 1):
                path.append(at.copy())
                out.append(N[i] * 1.0 + np.array([0, -0.05, 0]))
                way = way * 0.6 + np.array(fall) * 0.6 + turn
                at = at + way / np.linalg.norm(way) * size / steps
            root = W[i]
            tip = bone(to) if to else root
            ribbon(path, out, r.uniform(*wide), lambda u: root * (1 - share * u) + tip * share * u)

    top = joints["upperarm_l"][0][2]
    hang(lambda p, n: top - 1.0 < p[2] < top + 0.25 and n[1] < -0.35 and abs(p[0]) < 0.62, 11, (1.0, 2.4), (0.06, 0.15), (0, -0.16, -1), "pelvis", 0.7)
    hang(lambda p, n: top - 0.25 < p[2] < top + 0.3 and abs(p[0]) > 0.38 and n[2] > 0.2, 8, (0.8, 1.7), (0.05, 0.12), (0, -0.12, -1), "spine_03", 0.4)
    for s, k in (("l", -1), ("r", 1)):
        elbow, wrist = joints["lowerarm_" + s][0], joints["hand_" + s][0]
        back = (elbow - wrist) / np.linalg.norm(elbow - wrist)
        hang(lambda p, n: np.linalg.norm(p - (elbow * 0.35 + wrist * 0.65)) < 0.36, 7, (0.5, 1.0), (0.04, 0.10), tuple(back), off=0.10)
    # and down over its face, where the hair was
    skull = np.mean([joints["eye_l"][0], joints["eye_r"][0]], 0) + np.array([0, -0.28, 0.07])
    rad = np.array([0.285, 0.375, 0.375])
    head = bone("head")
    for i, az in enumerate((-165, -148, -131, -115, -100, -88, -74, -61, -50, -39, -27, -9, 6, 24, 36, 47, 58, 71, 85, 99, 114, 130, 147, 163)):
        long = r.uniform(0.6, 1.45) * (0.72 if abs(az) < 45 else 1)
        path, out, el, gone = [], [], r.uniform(58, 86), 0.0
        lift = r.uniform(0.02, 0.055)
        az += r.normal(0, 4)
        p, n = on(skull, rad, az, el, lift)
        for s in range(8):
            path.append(p.copy())
            out.append(n + r.normal(0, 0.22, 3))
            if el > -28:
                el -= long / 7 / 0.36 * 57.3
                az += r.normal(0, 3.5)
                p, n = on(skull, rad, az, el, lift + 0.03 * math.sin(i * 1.7 + s))
            else:
                p = p + np.array([n[0] * 0.02 + r.normal(0, 0.015), n[1] * 0.02, -long / 7])
        ribbon(path, out, r.uniform(0.028, 0.095), lambda u: head)
    v, w = np.array(v), np.array(w)
    pieces.append(Piece("weed", v, faces, np.zeros((0, 2)), {b: w[:, i] for i, b in enumerate(names)}, 3000, "cloth", None, (0.150, 0.118, 0.040)))


def wrack(name, seed, **k):
    grow = [(("clavicle_l", "upperarm_l", 1), 0.44, 0.7), (("clavicle_r", "upperarm_r", 1), 0.44, 0.55), (("spine_03", "neck_01"), 0.52, 0.6), (("lowerarm_l", "hand_l", 1), 0.26, 0.6), (("lowerarm_r", "hand_r", 1), 0.26, 0.75), ("head", 0.30, 0.45)]
    look = {"seed": seed, "pallor": 1.0, "pall": (0.25, 0.30, 0.23), "hard": (0.34, 0.36, 0.29), "dirt": 0.85, "dirt_colour": (0.045, 0.052, 0.024), "mud": 5.4, "drench": (0.62, 0.68, 0.62), "eyes": (0.62, 0.63, 0.55), "sunken": 1.0, "maw": 1.0,
            "maw_colour": (0.012, 0.014, 0.010), "blood": (0.018, 0.004, 0.004), "lichen": 0.9, "skin_tris": 2100, "edit": weed,
            # limpets and barnacles, and whatever they've got to hold on to
            "growth": {"regions": grow, "thick": 0.075, "plate": 0.12, "tris": 1500, "spurs": 0.3, "spur": 0.07, "detail": 0.05, "tint": (0.44, 0.42, 0.34)}}
    look.update(k)
    look["shape"] = dict(look["shape"], detail={"expression/units/caucasian/mouth-open": 1.0, "head/head-fat-incr": 0.5, "neck/neck-scale-horiz-incr": 0.5, "stomach/stomach-pregnant-incr": 0.35, **look["shape"].get("detail", {})})
    LOOKS[name] = look


wrack("wrack_oilskin", 101, skin=SKIN.format("old_caucasian_male"),
      shape={"age": 0.78, "muscle": 0.55, "weight": 0.78, "height": 0.52, "detail": {"asym/asym-jaw-2-l": 1.0, "asym/asym-eye-3-r": 0.8}},
      clothes=[{"name": "male_worksuit01", "tris": 1900, "loose": 0.03, "bands": [(-9, 9, (0.62, 0.40, 0.075), None)]}, {"name": "shoes01", "tris": 380, "fade": 0.7, "tint": (0.16, 0.17, 0.14)}])
wrack("wrack_deckhand", 107, skin=SKIN.format("middleage_caucasian_female"),
      shape={"male": 0.12, "age": 0.62, "muscle": 0.5, "weight": 0.66, "height": 0.55, "detail": {"asym/asym-mouth-1-l": 1.0, "asym/asym-cheek-2-l": 0.8}},
      clothes=[{"name": "toigo_fisherman_sweater", "tris": 1500, "bands": [(-9, 9, (0.17, 0.25, 0.32), None)], "loose": 0.03}, {"name": "toigo_wool_pants", "tris": 1000, "tint": (0.30, 0.29, 0.22), "loose": 0.02}, {"name": "toigo_ankle_boots_male", "tris": 420, "tint": (0.22, 0.20, 0.15)}])


# -------------------------------------------------------------- The living: what the others look like to you
def survivor(name, seed, **k):
    look = {"seed": seed, "dirt": 0.42, "mud": 1.5, "eyes": (0.62, 0.60, 0.55), "iris": (0.10, 0.07, 0.04), "sunken": 0.25, "maw": 0.0, "skin_boost": 2.0, "skin_tris": 1900}
    look.update(k)
    LOOKS[name] = look


# -------------------------------------------------------------- The Stander: a hunter who kept still. The bark's in bark.py
def timber(pieces, joints):
    import bark
    bark.timber(pieces, joints)


def stander(name, seed, **k):
    look = {"seed": seed, "pallor": 0.85, "dirt": 0.8, "mud": 1.3, "chalk": 0.1, "eyes": (0.40, 0.39, 0.32), "sunken": 1.0, "skin_tint": (0.52, 0.50, 0.46), "maw": 1.0, "maw_colour": (0.012, 0.007, 0.006), "blood": (0.018, 0.004, 0.004), "blood_at": [],
            "pall": (0.17, 0.16, 0.13), "hard": (0.26, 0.255, 0.19), "lichen": 0.55, "skin_tris": 950, "skin_boost": 2.4, "edit": timber, "view_size": (460, 640),
            "cams": [((0.6, 15.5, 4.2), (0, 0, 3.9), 58), ((-9.5, 12.0, 4.2), (0, 0, 3.9), 58), ((-1.0, 4.4, 6.6), (0, 0.1, 6.35), 58)]}
    look.update(k)
    longer = {f"arms/{s}-{p}arm-scale-vert-incr": 1.0 for s in "lr" for p in ("upper", "lower")}
    look["shape"] = dict(look["shape"], detail={**GAUNT, "expression/units/caucasian/mouth-open": 1.0, **longer, **look["shape"].get("detail", {})})
    LOOKS[name] = look


stander("stander_hunter", 113, skin=SKIN.format("old_caucasian_male"),
        shape={"age": 0.74, "muscle": 0.3, "weight": 0.22, "height": 0.86, "detail": {"asym/asym-jaw-2-l": 1.0}},
        clothes=[{"name": "male_casualsuit05", "tris": 900, "fade": 0.55, "tint": (0.70, 0.24, 0.17), "bands": [(0, 3.75, (0.16, 0.15, 0.10), None)]}, {"name": "toigo_ankle_boots_male", "tris": 420, "tint": (0.42, 0.34, 0.27)}])


# -------------------------------------------------------------- The Lodger: what's been in the walls. Its paper's in paper.py
PAPER = os.path.join(os.environ.get("MARROW_BUILD", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build")), "paper", "tile.png")


def papered(pieces, joints, look=None):
    import paper
    paper.papered(pieces, joints, look)


THIN = {**GAUNT, "neck/neck-scale-vert-incr": 1.0, "neck/neck-scale-horiz-decr": 0.7, "neck/neck-scale-depth-decr": 0.6, "head/head-scale-vert-incr": 0.6, "head/head-scale-horiz-decr": 0.7, "torso/torso-scale-depth-decr": 1.0,
        "torso/torso-scale-horiz-decr": 0.55, "hip/hip-scale-horiz-decr": 1.0, "hip/hip-scale-depth-decr": 0.7, "expression/units/caucasian/mouth-open": 1.0,
        **{f"arms/{s}-{p}arm-scale-vert-incr": 1.0 for s in "lr" for p in ("upper", "lower")}, **{f"arms/{s}-{p}arm-scale-{w}-decr": 0.7 for s in "lr" for p in ("upper", "lower") for w in ("horiz", "depth")},
        **{f"legs/{s}-{p}leg-scale-vert-incr": 0.8 for s in "lr" for p in ("upper", "lower")}, **{f"legs/{s}-{p}leg-scale-{w}-decr": 0.7 for s in "lr" for p in ("upper", "lower") for w in ("horiz", "depth")},
        **{f"hands/{s}-hand-fingers-length-incr": 1.0 for s in "lr"}, **{f"hands/{s}-hand-fingers-diameter-decr": 0.8 for s in "lr"}}


def lodger(name, seed, **k):
    look = {"seed": seed, "paper": PAPER, "dirt": 0.34, "dirt_colour": (0.10, 0.075, 0.05), "mud": 1.1, "chalk": 0.32, "eyes": (0.66, 0.64, 0.55), "sunken": 0.75, "maw": 1.0, "maw_colour": (0.012, 0.005, 0.004), "blood": (0.03, 0.005, 0.004),
            "skin_tris": 3300, "skin_boost": 1.0, "edit": papered, "view_size": (460, 640)}
    look.update(k)
    look["shape"] = dict(look["shape"], detail={**THIN, **look["shape"].get("detail", {})})
    LOOKS[name] = look


lodger("lodger_paper", 127, shape={"age": 0.72, "muscle": 0.12, "weight": 0.0, "height": 0.82})


BOOTS = {"name": "toigo_ankle_boots_male", "tris": 460, "tint": (0.5, 0.42, 0.34)}
WOOL = {"name": "toigo_wool_pants", "tris": 1000, "tint": (0.42, 0.42, 0.40), "loose": 0.02}


def jumper(r, g, b):
    """The same oiled wool in a colour you'd know across a field"""
    return {"name": "toigo_fisherman_sweater", "tris": 1500, "loose": 0.035, "boost": 0.8, "bands": [(-1, 9, (r, g, b), None)]}


def cargo(r, g, b):
    return {"name": "cortu_cargo_pants", "tris": 1100, "loose": 0.015, "bands": [(-1, 9, (r, g, b), None)]}


# who they are, letter by letter: the same person seen by a friend, by themselves looking down, and as a pair of arms
LIVING = {
    "a": {"skin": SKIN.format("middleage_caucasian_male"), "wool": (0.16, 0.33, 0.17), "legs": WOOL,
          "shape": {"male": 0.95, "age": 0.62, "muscle": 0.55, "weight": 0.45, "detail": {"head/head-fat-decr": 0.4}},
          "extra": {"hair": {"name": "short02", "tint": (0.42, 0.33, 0.27)}, "scalp": (0.07, 0.05, 0.04), "iris": (0.06, 0.10, 0.12)}},
    "b": {"skin": SKIN.format("middleage_african_female"), "wool": (0.72, 0.20, 0.08), "legs": cargo(0.30, 0.27, 0.20),
          "shape": {"male": 0.0, "age": 0.6, "muscle": 0.5, "weight": 0.42, "race": {"african": 1.0}},
          "extra": {"hair": {"name": "afro01", "tint": (0.30, 0.25, 0.24), "tris": 520}, "scalp": (0.05, 0.035, 0.03), "iris": (0.05, 0.028, 0.014)}},
    "c": {"skin": SKIN.format("old_caucasian_male"), "wool": (0.80, 0.50, 0.10), "legs": WOOL,
          "shape": {"male": 1.0, "age": 0.8, "muscle": 0.5, "weight": 0.55}, "hat": {"name": "jujube_newsboy_cap", "tris": 420, "bands": [(-1, 9, (0.20, 0.17, 0.14), None)]},
          "extra": {"hair": {"name": "short02", "tint": (0.62, 0.62, 0.62), "fade": 0.95}, "scalp": (0.20, 0.19, 0.18), "iris": (0.08, 0.13, 0.17)}},
    "d": {"skin": SKIN.format("young_caucasian_female"), "wool": (0.09, 0.19, 0.50), "legs": cargo(0.14, 0.15, 0.19),
          "shape": {"male": 0.0, "age": 0.55, "muscle": 0.5, "weight": 0.4},
          "extra": {"hair": {"name": "ponytail01", "tint": (0.75, 0.5, 0.35), "tris": 520, "loose": 0.045}, "scalp": (0.12, 0.07, 0.04), "iris": (0.09, 0.06, 0.03)}},
}


def below_the_neck(o, p, joints):
    """What you see of yourself when you look down: no head and no arms"""
    import bmesh
    drop = {g.index for g in o.vertex_groups if g.name[:4] in ("Head", "Neck", "Jaw", "UpAr", "LoAr", "Hand", "Fing", "Thum")}
    collar = {g.index for g in o.vertex_groups if g.name[:4] in ("Head", "Neck", "Jaw")}
    bm = bmesh.new()
    bm.from_mesh(o.data)
    d = bm.verts.layers.deform.verify()
    bm.verts.ensure_lookup_table()
    # the roll of the collar belongs to the neck, and it's the first thing you see
    top = float(joints["neck_01"][0][2]) - 0.06
    bad = [v for v in bm.verts if sum(w for g, w in v[d].items() if g in drop and g not in collar) > 0.5 or v.co.z > top]
    bmesh.ops.delete(bm, geom=bad, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


for _k, _p in LIVING.items():
    _hat = [_p["hat"]] if "hat" in _p else []
    survivor(f"survivor_{_k}", 51 + 6 * "abcd".index(_k), skin=_p["skin"], shape=_p["shape"], clothes=[dict(jumper(*_p["wool"]), loose=0.055), _p["legs"], BOOTS] + _hat, **_p["extra"])
    if _hat:  # (and with nothing on their head, for when there is something else)
        survivor(f"survivor_{_k}_bare", 51 + 6 * "abcd".index(_k), skin=_p["skin"], shape=_p["shape"], clothes=[dict(jumper(*_p["wool"]), loose=0.055), _p["legs"], BOOTS], **_p["extra"])
    survivor(f"you_{_k}", 51 + 6 * "abcd".index(_k), skin=_p["skin"], shape=_p["shape"], no_eyes=True, no_skin=True, lining=True, crop=below_the_neck,
             clothes=[dict(jumper(*_p["wool"]), loose=0.055, tris=1300), dict(_p["legs"], tris=1300), dict(BOOTS, tris=700)],
             root_at=lambda b: b not in ("Neck", "Head", "Jaw") and not b.startswith("Clav"),
             cams=[((0.0, 0.05, 5.35), (0.0, 0.6, 2.0), 24), ((5.0, 6.5, 3.6), (0, 0, 2.6), 62)], view_size=(560, 640))


# -------------------------------------------------------------- Your own arms, seen from inside
def arms_only(o, p, joints):
    """Cuts a piece down to the arms"""
    import bmesh
    keep = {g.index for g in o.vertex_groups if g.name[:5] in ("UpArm", "LoArm", "Hand", "HandL", "HandR", "Thumb", "Index", "Middl", "Ring", "RingL", "RingR", "Pinky")}
    bm = bmesh.new()
    bm.from_mesh(o.data)
    d = bm.verts.layers.deform.verify()
    bm.verts.ensure_lookup_table()
    bad = [v for v in bm.verts if sum(w for g, w in v[d].items() if g in keep) < 0.5]
    bmesh.ops.delete(bm, geom=bad, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def arm_view(joints=None):
    return [((0.0, -1.1, 5.3), (0.0, 1.2, 3.6), 30), ((1.5, 2.6, 4.4), (1.65, 1.0, 3.45), 70), ((2.9, 0.4, 3.0), (1.65, 1.0, 3.45), 70)]


def arms(name, **k):
    look = {"seed": 60, "skin": SKIN.format("middleage_caucasian_male"), "fingers": True, "no_eyes": True, "skin_tris": 3600, "skin_boost": 2.6, "dirt": 0.55, "mud": -9, "dirt_colour": (0.05, 0.034, 0.024),
            "shape": {"male": 0.8, "age": 0.62, "muscle": 0.6, "weight": 0.45},
            "clothes": [{"name": "toigo_fisherman_sweater", "tris": 1500, "fade": 0.85, "tint": (0.42, 0.45, 0.40), "loose": 0.035, "boost": 0.8}],
            "crop": arms_only, "root_at": lambda b: b not in ("Pelvis", "Spine", "Neck", "Head", "Jaw"), "cams": arm_view(), "view_size": (560, 560)}
    look.update(k)
    LOOKS[name] = look


# whose hands those are, over your eyes. The same paper, from close to
arms("arms_lodger", seed=127, skin=None, clothes=[], paper=PAPER, edit=papered, shape={"age": 0.72, "muscle": 0.12, "weight": 0.0, "height": 0.82, "detail": THIN}, dirt=0.42, dirt_colour=(0.10, 0.075, 0.05), chalk=0.25, skin_boost=1.0)


for _k, _p in LIVING.items():
    # everybody's arms are the same length: the hands are measured against them
    arms(f"arms_{_k}", skin=_p["skin"], clothes=[dict(jumper(*_p["wool"]), loose=0.035)])



# -------------------------------------------------------------- What there is to put on over all that
import wear
wear.wear(LOOKS)
