"""An eyelid from the inside: dark, and at the bottom an edge that's higher in the middle, going soft, with lashes on it. Both
of yours are drawn with it, the lower one upside down.

  lid.py OUT.png      uploaded as an image; its number's in src/client/Rest.luau
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

W = H = 512
y, x = np.mgrid[0:H, 0:W]
u, v = (x + 0.5) / W * 2 - 1, (y + 0.5) / H
rng = np.random.default_rng(5)


def edge(u):
    return 0.80 + 0.145 * np.abs(u) ** 2.1


lash = np.zeros((H, W))
for k in range(58):
    c = -1.02 + 2.04 * (k + rng.random() * 0.8) / 58
    long = 0.045 + 0.05 * rng.random()
    lean = c * 0.55 + (rng.random() - 0.5) * 0.25
    t = np.clip((v - edge(c) + 0.02) / (long + 0.02), 0, 1.0001)
    wide = 0.0055 * (1.15 - t)
    d = np.abs(u - c - lean * long * t * t * 1.2)
    lash = np.maximum(lash, np.exp(-((d / np.maximum(wide, 1e-4)) ** 2)) * (t > 0) * (t < 1) * (0.8 - 0.45 * t))
lash = np.asarray(Image.fromarray((lash * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.6))) / 255
soft = np.clip((edge(u) + 0.055 - v) / 0.11, 0, 1)
alpha = np.maximum(soft * soft * (3 - 2 * soft), np.minimum(1, lash * 1.15))
alpha[-3:, :] = 0
glow = np.clip((v - 0.45) / 0.5, 0, 1)  # not quite black: there's blood in it
Image.fromarray(np.dstack([9 + 16 * glow, 6 + 5 * glow, 6 + 4 * glow, alpha * 255]).astype("uint8"), "RGBA").save(sys.argv[1])
