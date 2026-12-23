#!/usr/bin/env python3
"""The wallpaper somebody pasted over the way into the walls: one repeat of it (tile.png, which is also what a Lodger's
wearing), and a sheet of it that's been lifted from the bottom a great many times (hatch.png).

    make.py OUT_DIR
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

GROUND, BAND, LINE = (171, 153, 112), (147, 141, 99), (92, 86, 55)
ROSE, DEEP, PALE = (128, 45, 34), (74, 21, 18), (173, 92, 70)
LEAF, VEIN = (62, 80, 43), (38, 50, 28)
N = 512  # one repeat, which is a stud each way
K = 4


def rose(d, x, y, r, turn):
    """A cabbage rose the way a block printer cuts one: a dark blot, five fat petals, and a curl in the middle"""
    d.ellipse([x - r * 1.04, y - r * 1.04, x + r * 1.04, y + r * 1.04], fill=DEEP)
    for ring, (n, out, size, tone) in enumerate(((5, 0.56, 0.52, ROSE), (5, 0.50, 0.40, PALE), (4, 0.24, 0.34, ROSE), (3, 0.13, 0.20, PALE))):
        for k in range(n):
            a = turn + ring * 0.6 + 2 * math.pi * k / n
            px, py, s = x + math.cos(a) * r * out, y + math.sin(a) * r * out, r * size
            d.ellipse([px - s, py - s, px + s, py + s], fill=tone)
            d.arc([px - s, py - s, px + s, py + s], math.degrees(a) - 80, math.degrees(a) + 80, fill=DEEP, width=max(1, int(r * 0.07)))
    d.arc([x - r * 0.2, y - r * 0.2, x + r * 0.2, y + r * 0.2], 20, 290, fill=DEEP, width=max(1, int(r * 0.09)))


def leaf(d, x, y, a, long, wide):
    c, s = math.cos(a), math.sin(a)
    side = [(t, math.sin(math.pi * t) ** 0.8 * wide * (1.15 - 0.5 * t)) for t in np.linspace(0, 1, 9)]
    pts = [(t * long, w) for t, w in side] + [(t * long, -w) for t, w in reversed(side)]
    d.polygon([(x + p * c - q * s, y + p * s + q * c) for p, q in pts], fill=LEAF)
    d.line([(x, y), (x + long * c, y + long * s)], fill=VEIN, width=max(1, int(wide * 0.22)))


def tile():
    n = N * K
    im = Image.new("RGB", (n * 3, n * 3), GROUND)
    d = ImageDraw.Draw(im)
    half = n / 2
    for c in range(6):
        x = c * half
        d.rectangle([x + half * 0.03, 0, x + half * 0.20, n * 3], fill=BAND)
        for q in (0.0, 0.035, 0.195, 0.23):
            d.rectangle([x + half * q, 0, x + half * (q + 0.012), n * 3], fill=LINE)
        for row in range(-1, 5):
            y = row * n + (half if c % 2 else 0) + n * 0.24
            fx = x + half * 0.615
            # a stem from each to the next, winding between the stripes
            pts = [(fx + math.sin(t * 2 * math.pi) * half * 0.14, y + t * n) for t in np.linspace(0, 1, 40)]
            d.line(pts, fill=VEIN, width=int(n * 0.007))
            for t, a, l in ((0.30, 0.5, 0.17), (0.42, 2.5, 0.15), (0.58, 0.7, 0.14), (0.70, 2.7, 0.16)):
                px = fx + math.sin(t * 2 * math.pi) * half * 0.14
                leaf(d, px, y + t * n, a, half * l * 1.25, half * 0.055)
            r = half * 0.245
            for a in (0.35, 1.3, 2.7, 3.6, 5.2):
                leaf(d, fx + math.cos(a) * r * 0.8, y + math.sin(a) * r * 0.8, a, r * 0.95, r * 0.30)
            rose(d, fx, y, r * 0.92, 0.4 + c)
            # and a bud, off to one side of the stem
            bx, by = fx + half * 0.20, y + n * 0.5
            leaf(d, bx, by + r * 0.1, 2.0, r * 0.7, r * 0.2)
            d.ellipse([bx - r * 0.34, by - r * 0.4, bx + r * 0.34, by + r * 0.3], fill=ROSE)
            d.arc([bx - r * 0.34, by - r * 0.4, bx + r * 0.34, by + r * 0.3], 160, 330, fill=DEEP, width=int(r * 0.12))
    return im.crop((n, n, n * 2, n * 2)).resize((N, N), Image.LANCZOS)


def cloud(rng, w, h, size, soft=3):
    """Slow blotches, 0..1"""
    out, amp, total = np.zeros((h, w)), 1.0, 0.0
    for _ in range(soft):
        g = rng.random((max(2, int(h / size) + 2), max(2, int(w / size) + 2))) * 255
        out += amp * np.asarray(Image.fromarray(g.astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255
        total += amp
        amp, size = amp * 0.55, size / 2.2
    return out / total


def hatch(paper):
    """A yard of it, brown with paste and damp, its bottom edge in rags and black along one side where it's pushed from"""
    rng = np.random.default_rng(5)
    px = 190  # a stud
    w, h = int(1.9 * px), int(2.1 * px)
    small = paper.resize((px, px), Image.LANCZOS)
    im = Image.new("RGB", (w, h))
    for i in range(3):
        for k in range(3):
            im.paste(small, (i * px - 60, k * px - 40))
    a = np.asarray(im, float) / 255
    grey = a.mean(2, keepdims=True)
    a = a * 0.72 + grey * 0.28 * np.array([1.05, 0.98, 0.84])
    yy, xx = np.mgrid[0:h, 0:w]
    u, v = xx / w, yy / h
    damp = cloud(rng, w, h, 130)
    a *= (0.92 - 0.30 * np.clip((damp - 0.45) * 3, 0, 1))[..., None]
    rim = np.exp(-(((damp - 0.52) / 0.012) ** 2))
    a = a * (1 - 0.35 * rim[..., None]) + np.array([0.20, 0.14, 0.07]) * 0.35 * rim[..., None]
    # hands
    grease = np.exp(-(((u - 0.80) / 0.17) ** 2 + ((v - 0.80) / 0.20) ** 2)) + 0.7 * np.exp(-(((u - 0.28) / 0.13) ** 2 + ((v - 0.86) / 0.13) ** 2))
    grease *= 0.45 + 0.9 * cloud(rng, w, h, 34)
    a *= 1 - 0.72 * np.clip(grease, 0, 1)[..., None]
    a *= (1 - 0.45 * np.clip((v - 0.62) / 0.38, 0, 1) ** 1.6)[..., None]
    fine = rng.normal(0, 0.018, (h, w, 1))
    a = np.clip(a + fine, 0, 1)
    # where it's torn: hardly at all at the top, a lot along the bottom; and the white of the paper along every tear
    edge = np.minimum.reduce([u * w, (1 - u) * w, v * h * 1.4 + 3, (1 - v) * h])
    ragged = 4 + 7 * cloud(rng, w, h, 40) + 34 * np.clip((v - 0.80) / 0.2, 0, 1) * cloud(rng, w, h, 26, 4) ** 1.5
    inside = edge - ragged
    # some of it's hung on in strips
    for c, wide, deep in ((0.17, 0.05, 0.13), (0.46, 0.035, 0.18), (0.66, 0.06, 0.10)):
        cut = deep * h - np.abs(u - c) / wide * deep * h * (0.8 + 0.5 * cloud(rng, w, h, 30))
        inside = np.minimum(inside, np.where((1 - v) * h < deep * h, (1 - v) * h - cut, 1e3))
    alpha = np.clip(inside / 1.6, 0, 1)
    white = np.clip(1 - inside / 5.5, 0, 1) * (0.35 + 0.65 * (cloud(rng, w, h, 18) > 0.45))
    a = a * (1 - white[..., None] * 0.75) + np.array([0.70, 0.66, 0.56]) * white[..., None] * 0.75
    out = np.dstack([a, alpha])
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").resize((456, 504), Image.LANCZOS)


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    t = tile()
    t.save(f"{out}/tile.png")
    hatch(t).save(f"{out}/hatch.png")
