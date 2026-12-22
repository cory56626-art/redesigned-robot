#!/usr/bin/env python3
"""Draws the floor plans written by tests/plans.luau: plans.py IN.json OUT.png NAME[,NAME...] [px per stud] [columns]"""
import json, sys
from PIL import Image, ImageDraw, ImageFont

src, out, names = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
K = float(sys.argv[4]) if len(sys.argv) > 4 else 14
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 2
sheets = {s["name"]: s for s in json.load(open(src))}
font = ImageFont.load_default(size=max(9, int(K * 0.8)))
small = ImageFont.load_default(size=max(8, int(K * 0.62)))


def draw(s):
    x0, x1 = min(r["x0"] for r in s["rooms"]) - 2, max(r["x1"] for r in s["rooms"]) + 2
    z0, z1 = min(r["z0"] for r in s["rooms"]) - 2, max(r["z1"] for r in s["rooms"]) + 2
    im = Image.new("RGB", (int((x1 - x0) * K), int((z1 - z0) * K) + 18), (24, 26, 26))
    d = ImageDraw.Draw(im)
    P = lambda x, z: ((x - x0) * K, (z - z0) * K + 18)
    d.text((4, 2), s["name"], fill=(230, 200, 120), font=font)
    for r in s["rooms"]:
        d.rectangle([P(r["x0"], r["z0"]), P(r["x1"], r["z1"])], fill=(58, 60, 56), outline=(190, 186, 170), width=3)
        d.text(P(r["x0"] + 0.4, r["z0"] + 0.3), r["name"], fill=(140, 140, 126), font=small)
    walls = {r[k] for r in s["rooms"] for k in ("x0", "x1")}
    for i, g in enumerate(s["gaps"]):
        up = any(abs(g["x"] - r[k]) < 0.01 and r["z0"] <= g["z"] <= r["z1"] for r in s["rooms"] for k in ("x0", "x1"))
        a = (g["x"], g["z"] - g["w"] / 2, g["x"], g["z"] + g["w"] / 2) if up else (g["x"] - g["w"] / 2, g["z"], g["x"] + g["w"] / 2, g["z"])
        c = {"door": (214, 120, 60), "arch": (58, 60, 56), "window": (110, 170, 210), "bars": (170, 170, 170)}[g["kind"]]
        d.line([P(a[0], a[1]), P(a[2], a[3])], fill=c, width=6)
        d.text(P(g["x"] + 0.2, g["z"] + 0.1), str(i + 1), fill=c, font=small)
    for b in s["boxes"]:
        c = (118, 100, 74) if b["solid"] and not b["y"] else (88, 104, 88)
        d.polygon([P(*q) for q in b["at"]], fill=c, outline=(20, 20, 20))
        cx, cz = sum(q[0] for q in b["at"]) / 4, sum(q[1] for q in b["at"]) / 4
        d.line([P(cx, cz), P(*b["front"])], fill=(240, 230, 190), width=2)
        d.text(P(cx, cz), b["name"], fill=(245, 240, 225), font=small, anchor="mm")
    for n, x, z, y in s["items"]:
        p = P(x, z)
        d.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], fill=(120, 230, 120))
        d.text((p[0] + 5, p[1] - 5), n, fill=(150, 240, 150), font=small)
    for n, x, z, f in s["rest"]:
        p = P(x, z)
        d.ellipse([p[0] - K * 0.8, p[1] - K * 0.8, p[0] + K * 0.8, p[1] + K * 0.8], outline=(240, 70, 60), width=3)
        q = {"n": (0, -1.6), "s": (0, 1.6), "e": (1.6, 0), "w": (-1.6, 0)}[f]
        d.line([p, P(x + q[0], z + q[1])], fill=(240, 70, 60), width=3)
    if s.get("knot"):
        d.ellipse([*P(s["knot"][0] - 1.4, s["knot"][1] - 1.4), *P(s["knot"][0] + 1.4, s["knot"][1] + 1.4)], outline=(255, 255, 255), width=3)
    return im


ims = [draw(sheets[n]) for n in names]
w = max(i.width for i in ims)
rows = [ims[k : k + cols] for k in range(0, len(ims), cols)]
sheet = Image.new("RGB", (w * min(cols, len(ims)), sum(max(i.height for i in r) for r in rows)))
y = 0
for r in rows:
    for k, i in enumerate(r):
        sheet.paste(i, (k * w, y))
    y += max(i.height for i in r)
sheet.save(out)
