"""Who the people of Marrow County are: body, clothes, and how far the Set has got.

Positions are in studs on the standing body: x to its right... (its left hand is -x), y forward, z up.
"""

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


# -------------------------------------------------------------- The living: what the others look like to you
def survivor(name, seed, **k):
    look = {"seed": seed, "dirt": 0.42, "mud": 1.5, "eyes": (0.62, 0.60, 0.55), "iris": (0.10, 0.07, 0.04), "sunken": 0.25, "maw": 0.0, "skin_boost": 2.0, "skin_tris": 1900}
    look.update(k)
    LOOKS[name] = look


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


for _k, _p in LIVING.items():
    # everybody's arms are the same length: the hands are measured against them
    arms(f"arms_{_k}", skin=_p["skin"], clothes=[dict(jumper(*_p["wool"]), loose=0.035)])

