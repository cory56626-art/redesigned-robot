#!/usr/bin/env python3
"""Draws build/map.json (from tests/map.luau) as a picture: map.py OUT.png [x0 z0 x1 z1] [pixels a stud]"""
import math, json, sys
import numpy as np
from PIL import Image, ImageDraw
d = json.load(open("build/map.json"))
H, M = np.array(d["rows"], float), np.array(d["mats"])
TONE = {"LeafyGrass": (104, 84, 58), "Grass": (74, 88, 50), "Ground": (92, 74, 58), "Mud": (66, 54, 44), "Rock": (110, 108, 104), "Limestone": (120, 112, 100), "Asphalt": (58, 58, 62), "Pavement": (140, 138, 132), "void": (20, 20, 24), "Sand": (150, 138, 112), "Sandstone": (138, 112, 84), "Concrete": (134, 134, 130), "Slate": (82, 84, 88), "Cobblestone": (112, 108, 100), "Basalt": (62, 62, 66), "Brick": (120, 78, 64), "WoodPlanks": (120, 92, 62), "Salt": (170, 166, 156), "Water": (58, 84, 96)}
c = np.zeros(M.shape + (3,), float)
for i, n in enumerate(d["names"]):
    c[M == i + 1] = TONE.get(n, (255, 0, 255))
gz, gx = np.gradient(np.where(H < -50, 90, H), d["step"])
shade = np.clip(1 + (gx * -0.7 + gz * -0.5) * 0.9, 0.35, 1.6)
c = np.clip(c * shade[..., None], 0, 255).astype("uint8")
a = [float(v) for v in sys.argv[2:6]] or [d["x0"], d["z0"], d["x0"] + d["step"] * (M.shape[1] - 1), d["z0"] + d["step"] * (M.shape[0] - 1)]
k = float(sys.argv[6]) if len(sys.argv) > 6 else 1.6
s = d["step"]
im = Image.fromarray(c).crop((round((a[0] - d["x0"]) / s), round((a[1] - d["z0"]) / s), round((a[2] - d["x0"]) / s), round((a[3] - d["z0"]) / s))).resize((int((a[2] - a[0]) * k), int((a[3] - a[1]) * k)), Image.BILINEAR)
g = ImageDraw.Draw(im)
P = lambda x, z: ((x - a[0]) * k, (z - a[1]) * k)
for n, x, z in d["plants"]:
    r = {"p": 3.4, "s": 2.8}.get(n[0], 1.0) * k if n[:4] in ("pine", "spru", "snag") else 0.9 * k
    px, pz = P(x, z)
    g.ellipse((px - r, pz - r, px + r, pz + r), outline=(38, 64, 40) if r > 2 else (96, 120, 70))
for h in d["houses"]:
    for x0, z0, x1, z1, n in h["rooms"]:
        p, q = P(min(x0, x1), min(z0, z1)), P(max(x0, x1), max(z0, z1))
        g.rectangle((*p, *q), fill=(150, 116, 86) if n != "shut" else (92, 80, 70), outline=(40, 28, 20))
    x = [r[i] for r in h["rooms"] for i in (0, 2)]; z = [r[i] for r in h["rooms"] for i in (1, 3)]
    g.text(P(min(x) + 1, min(z) + 1), h["name"], fill=(255, 255, 230))
for n, x, z, w, l, turn in d["props"]:
    t = math.radians(turn)
    pts = [P(x + a * w / 2 * math.cos(t) + b * l / 2 * math.sin(t), z - a * w / 2 * math.sin(t) + b * l / 2 * math.cos(t)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    g.polygon(pts, outline=(230, 200, 90))
    if k > 5 and n not in ("Part", "Wedge") and max(w, l) * k > 24:
        g.text(P(x, z), n, fill=(255, 240, 190), anchor="mm")
for v in range(int(a[0] // 50) * 50, int(a[2]) + 1, 50):
    g.text((P(v, a[1])[0], 2), str(v), fill=(255, 255, 255))
for v in range(int(a[1] // 50) * 50, int(a[3]) + 1, 50):
    g.text((2, P(a[0], v)[1]), str(v), fill=(255, 255, 255))
im.save(sys.argv[1])
print(im.size, len(d["plants"]), "plants", len(d["houses"]), "buildings", len(d["props"]), "things")
