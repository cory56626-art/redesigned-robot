"""Draws a fishing net to hang on a thin part: knotted twine in diamonds, sagging where it's tired, torn where something
went through it. net.py OUTDIR writes net.png, clear but for the twine."""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, K = 512, 3  # its size, and how much bigger it's drawn
CELLS = 15
rng = np.random.default_rng(71)


def field(seed):
    """something smooth to pull it about by"""
    g = np.random.default_rng(seed).normal(size=(6, 6))
    im = Image.fromarray(((g - g.min()) / (g.max() - g.min()) * 255).astype("uint8")).resize((CELLS * 2 + 3, CELLS * 2 + 3), Image.BICUBIC)
    return np.asarray(im, float) / 127.5 - 1


dx, dy = field(3), field(4)
torn = [(4.2, 9.6, 1.9), (10.6, 4.0, 1.3), (12.5, 12.2, 1.0)]  # where, and how big a hole


def gone(p):
    return any((p[0] - x) ** 2 + (p[1] - y) ** 2 < r * r for x, y, r in torn)


def knot(i, j):
    """the i-th across and j-th down of the knots, half of them between the others"""
    x = i / 2 + dx[j % len(dx), i % len(dx)] * 0.35
    y = j / 2 + dy[j % len(dy), i % len(dy)] * 0.3 + 0.35 * np.sin(np.pi * i / (CELLS * 2)) * (1 - j / (CELLS * 2))
    return x, y


im = Image.new("L", (N * K, N * K), 0)
d = ImageDraw.Draw(im)
u = N * K / CELLS
for j in range(CELLS * 2 + 1):
    for i in range(j % 2, CELLS * 2 + 1, 2):
        a = knot(i, j)
        for s in (-1, 1):
            if not 0 <= i + s <= CELLS * 2 or j + 1 > CELLS * 2:
                continue
            b = knot(i + s, j + 1)
            if gone(a):
                continue
            if gone(b):
                b = (a[0] + (b[0] - a[0]) * 0.3, a[1] + (b[1] - a[1]) * (0.5 + 0.9 * rng.random()))  # an end hanging
            d.line([(a[0] * u, a[1] * u), (b[0] * u, b[1] * u)], fill=240, width=round(2.1 * K))
        if not gone(a):
            d.ellipse([a[0] * u - 2.3 * K, a[1] * u - 2.3 * K, a[0] * u + 2.3 * K, a[1] * u + 2.3 * K], fill=255)
# the rope it hangs by, and the one along the foot of it
d.line([(0, 3 * K), (N * K, 3 * K)], fill=255, width=6 * K)
d.line([knotted for i in range(0, CELLS * 2 + 1, 2) for knotted in [(knot(i, CELLS * 2)[0] * u, min(N * K - 4 * K, knot(i, CELLS * 2)[1] * u))]], fill=255, width=4 * K)
a = np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255
shade = np.asarray(Image.fromarray(rng.integers(0, 255, (40, 40)).astype("uint8")).resize((N, N), Image.BICUBIC).filter(ImageFilter.GaussianBlur(4)), float) / 255
out = np.zeros((N, N, 4))
for c, (lo, hi) in enumerate(((44, 96), (62, 108), (52, 88))):
    out[..., c] = lo + (hi - lo) * shade
out[..., 3] = np.clip(a * 1.15, 0, 1) * 255
Image.fromarray(out.astype("uint8"), "RGBA").save(sys.argv[1] + "/net.png")
