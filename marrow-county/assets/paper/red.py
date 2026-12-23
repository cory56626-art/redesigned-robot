#!/usr/bin/env python3
"""The red that comes in at the corners as you're hurt: one corner of it, white, for the game to colour, turn and grow.

  red.py OUT.png

Darkest in the corner itself, thinning along the edges, with small veins that run on ahead of it toward the middle.
"""
import math, sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, BIG = 512, 1024
rng = np.random.default_rng(1986)


def clouds(n, cells):
    """Soft noise, 0..1"""
    out = np.zeros((n, n))
    for k, c in enumerate(cells):
        g = Image.fromarray((rng.random((c, c)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
        out += np.asarray(g, float) / 255 / 1.9 ** k
    return (out - out.min()) / (out.max() - out.min())


def veins():
    """They start at the two edges, make for the middle, fork, and thin out"""
    im = Image.new("L", (BIG, BIG), 0)
    d = ImageDraw.Draw(im)

    def grow(p, a, w, left):
        while left > 0 and w > 0.8:
            a += rng.normal(0, 0.24)
            q = (p[0] + math.cos(a) * 15, p[1] + math.sin(a) * 15)
            far = math.hypot(*q) / BIG
            d.line([p, q], fill=int(255 * max(0, 1 - far * 0.9)), width=max(1, round(w)))
            p, left, w = q, left - 15, w * 0.982
            if rng.random() < 0.13 and w > 1.6:
                grow(p, a + rng.choice((-1, 1)) * rng.uniform(0.45, 1.0), w * 0.66, left * 0.72)

    for k in range(13):
        s = BIG * (k + rng.random()) / 13 * 0.86
        for at, toward in (((s, 0), math.pi / 2), ((0, s), 0)):
            aim = math.pi / 4
            grow(at, toward * 0.45 + aim * 0.55 + rng.normal(0, 0.2), 6.5 * (1 - 0.55 * s / BIG), BIG * (0.62 - 0.34 * s / BIG) * rng.uniform(0.7, 1.15))
    im = Image.blend(im.filter(ImageFilter.GaussianBlur(1.1)), im.filter(ImageFilter.GaussianBlur(5)), 0.45)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255


y, x = np.mgrid[0:N, 0:N] / (N - 1)
# how far in from the corner: along an edge it reaches further than it does straight in
round_ = np.hypot(x, y) * (1 + 0.42 * np.sin(2 * np.arctan2(y, x)) ** 2)
r = round_ + (clouds(N, (5, 11, 23)) - 0.5) * 0.17
wash = np.clip(1 - r / 0.98, 0, 1) ** 1.55
v = veins() * np.clip(1.15 - round_ / 1.04, 0, 1)
a = np.clip(wash * 0.96 + v * 0.42 * (1 - wash * 0.7), 0, 1)
# and nothing at all along the two sides that face the middle
a *= np.clip((1 - x) / 0.16, 0, 1) * np.clip((1 - y) / 0.16, 0, 1)
px = np.empty((N, N, 4), np.uint8)
px[..., :3] = 255
px[..., 3] = (a * 255).round()
Image.fromarray(px, "RGBA").save(sys.argv[1])
print("wrote", sys.argv[1], "mean", round(float(a.mean()), 3), "corner", round(float(a[:20, :20].mean()), 2))
