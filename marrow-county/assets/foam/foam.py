#!/usr/bin/env python3
"""Sea foam, worked out rather than photographed: the lip of a wave as it runs up a beach, and a patch of scum.

  foam.py OUTDIR            draw them
Both are white on nothing. The lip runs along the top edge, and fades at each end over the length its neighbour overlaps it,
so that the two of them add up."""
import sys, os
import numpy as np
from PIL import Image

W, H = 512, 256
LAP = 0.24 # how much of either end fades


def drift(w, h, seed, most):
    """a slow wandering push, the same at both ends"""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    out = np.zeros((h, w), np.float32)
    for k in range(1, 7):
        for _ in range(2):
            out += r.normal() / k * np.sin(2 * np.pi * (k * x / w + r.uniform(-1, 1) * k * y / h) + r.random() * 6.3)
    return out * most / np.abs(out).max()


def cells(n, w, h, seed, stretch=1.0, wrap_y=False, warp=22.0):
    """how far every pixel is from the nearest and next nearest of n scattered points; it wraps left to right"""
    r = np.random.default_rng(seed)
    p = r.random((n, 2)) * (w, h)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = x + drift(w, h, seed + 40, warp), y + drift(w, h, seed + 41, warp)
    a = np.full((h, w), 1e9, np.float32)
    b = a.copy()
    for ox in (-w, 0, w):
        for oy in ((-h, 0, h) if wrap_y else (0,)):
            for px, py in p:
                d = np.hypot(x - px - ox, (y - py - oy) * stretch)
                m = d < a
                b = np.where(m, a, np.minimum(b, d))
                a = np.where(m, d, a)
    return a, b


def wave(w, seed, parts):
    """a wavering line that ends where it began"""
    r = np.random.default_rng(seed)
    x = np.arange(w) / w * 2 * np.pi
    return sum(r.normal() / k ** 0.9 * np.sin(k * x + r.random() * 6.3) for k in range(1, parts))


def lace(n, w, h, seed, thick, **k):
    a, b = cells(n, w, h, seed, **k)
    return np.clip(1 - (b - a) / thick, 0, 1)


def edge():
    y = np.arange(H)[:, None] / H
    lip = (0.055 + 0.016 * wave(W, 3, 14))[None, :]
    d = y - lip  # how far behind the lip
    near = np.clip(1 - d / 0.5, 0, 1)
    big, small = lace(38, W, H, 5, 7 + 15 * near, stretch=1.7), lace(330, W, H, 8, 3.5 + 6 * near, stretch=1.3, warp=30)
    rags = np.clip(0.62 + 0.75 * drift(W, H, 77, 1.0), 0, 1)
    net = np.clip(big ** 1.2 * (0.45 + 0.75 * rags) + small ** 1.4 * (0.25 + 0.7 * near) * (0.4 + 0.8 * rags), 0, 1)
    solid = np.clip(1 - d / (0.05 + 0.03 * np.abs(wave(W, 11, 12))[None, :]), 0, 1) ** 0.7
    fade = np.clip(1 - d / 0.9, 0, 1) ** 1.5 * (0.55 + 0.6 * rags)
    a = np.clip(solid + net * fade, 0, 1) * (d > 0) * np.clip(d / 0.012, 0, 1)
    r = np.random.default_rng(2)
    a *= 0.86 + 0.14 * r.random((H, W))
    x = (np.arange(W) + 0.5) / W
    u = np.clip(np.minimum(x, 1 - x) / LAP, 0, 1)
    return a * (u * u * (3 - 2 * u))[None, :]


def patch():
    n = 256
    y, x = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    ang = np.arctan2(y, x)
    r = np.hypot(x, y) / (0.82 + 0.09 * np.sin(3 * ang + 1) + 0.06 * np.sin(7 * ang + 2.2))
    net = np.clip(lace(30, n, n, 21, 10, warp=14) ** 1.2 + 0.7 * lace(210, n, n, 22, 5, warp=16) ** 1.4, 0, 1)
    return net * np.clip((1 - r) * 2.2, 0, 1) ** 1.1


def save(a, path):
    im = np.zeros(a.shape + (4,), np.uint8)
    im[..., 0], im[..., 1], im[..., 2] = 226, 231, 229
    im[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(im).save(path)


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(edge(), os.path.join(out, "edge.png"))
    save(patch(), os.path.join(out, "patch.png"))
