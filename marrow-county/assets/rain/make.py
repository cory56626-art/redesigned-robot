"""What the weather's drawn with, white on nothing: a drop going past, a sheet of it further off, what one does when it
lands (from the side, and from above, on water), what's on a window (the beads that stay, and the ones that run), and
lightning.

  make.py OUTDIR
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

g = np.random.default_rng(1987)


def save(a, name):
    a = np.clip(a, 0, 1)
    px = np.empty(a.shape + (4,), np.uint8)
    px[..., :3] = 255
    px[..., 3] = (a * 255).round()
    Image.fromarray(px).save(f"{sys.argv[1]}/{name}.png")


def soft(u):
    u = np.clip(u, 0, 1)
    return u * u * (3 - 2 * u)


def streak():
    n = 64
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n
    along = soft(y / 0.55) * soft((1 - y) / 0.1)  # it comes in out of nothing and ends at the drop
    return along * np.exp(-((x - 0.5) / 0.085) ** 2)


def sheet():
    n = 256
    big = Image.new("L", (n * 3, n * 3), 0)
    y0 = np.zeros((n * 3, n * 3), np.float32)
    for k in range(190):
        x, y, long, a = (k % 38 + g.uniform(0, 1)) / 38 * n * 3, g.uniform(-0.05, 0.85) * n * 3, g.uniform(0.08, 0.2) * n * 3, g.uniform(0.2, 1) ** 1.6
        d = Image.new("L", big.size, 0)
        ImageDraw.Draw(d).line([(x, y), (x, y + long)], fill=255, width=int(g.integers(2, 4)))
        y0 = np.maximum(y0, np.asarray(d, np.float32) / 255 * a)
    im = Image.fromarray((y0 * 255).astype(np.uint8)).resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.5))
    a = np.asarray(im, np.float32) / 255
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n
    return a * soft(x / 0.22) * soft((1 - x) / 0.22) * soft(y / 0.25) * soft((1 - y) / 0.25)


def crown():
    n = 128
    im = Image.new("L", (n * 4, n * 4), 0)
    d = ImageDraw.Draw(im)
    s = n * 4
    for k in range(9):
        a = np.pi * (0.08 + 0.84 * (k + g.uniform(0.2, 0.8)) / 9)
        far, up = 0.42 * g.uniform(0.6, 1), g.uniform(0.35, 0.85)
        p = [(s * (0.5 + np.cos(a) * far * u), s * (0.93 - np.sin(a) * up * (u - 0.45 * u * u) * 1.5)) for u in np.linspace(0.12, 1, 14)]
        for i in range(len(p) - 1):
            d.line([p[i], p[i + 1]], fill=int(70 + 120 * i / len(p)), width=int(7 - 4 * i / len(p)))
        r = g.uniform(6, 11)
        d.ellipse([p[-1][0] - r, p[-1][1] - r, p[-1][0] + r, p[-1][1] + r], fill=255)
    d.ellipse([s * 0.34, s * 0.91, s * 0.66, s * 0.96], outline=70, width=5)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(2)).resize((n, n), Image.LANCZOS), np.float32) / 255


def ring():
    n = 128
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    r = np.hypot(x, y)
    return np.exp(-((r - 0.86) / 0.05) ** 2) + 0.45 * np.exp(-((r - 0.6) / 0.06) ** 2) + 0.18 * np.exp(-((r - 0.36) / 0.06) ** 2)


def bolts():
    """three of them side by side, each a third of the picture wide"""
    w, h, k = 340, 1024, 2
    out = np.zeros((h, 1024), np.float32)

    def path(a, b, rough):
        p = [np.array(a, float), np.array(b, float)]
        while np.hypot(*(p[1] - p[0])) > 9 * k:
            q = [p[0]]
            for i in range(len(p) - 1):
                d = p[i + 1] - p[i]
                q += [(p[i] + p[i + 1]) / 2 + np.array([-d[1], d[0]]) * g.normal(0, rough), p[i + 1]]
            p = q
        return p

    for n in range(3):
        core = Image.new("L", (w * k, h * k), 0)
        d = ImageDraw.Draw(core)

        def strike(a, b, wide, light, deep):
            p = path(a, b, 0.13)
            for i in range(len(p) - 1):
                u = i / len(p)
                d.line([tuple(p[i]), tuple(p[i + 1])], fill=int(255 * light * (1 - 0.35 * u if deep else 1)), width=max(1, int(round(wide * k * (1 - 0.6 * u if deep else 1)))))
            if deep < 3:
                for _ in range(int(g.integers(2, 5)) if deep else int(g.integers(5, 8))):
                    i = int(g.uniform(0.08, 0.8) * len(p))
                    side = g.choice([-1, 1])
                    long = (b[1] - a[1]) * g.uniform(0.12, 0.32)
                    end = p[i] + np.array([side * long * g.uniform(0.45, 1.0), long])
                    end[0] = np.clip(end[0], 16 * k, (w - 16) * k)
                    strike(p[i], end, wide * 0.5, light * 0.62, deep + 1)

        strike((w * k * g.uniform(0.35, 0.65), -4), (w * k * g.uniform(0.35, 0.65), h * k), 4.2, 1.0, 0)
        line = np.asarray(core.resize((w, h), Image.LANCZOS), np.float32) / 255
        glow = sum(np.asarray(Image.fromarray((line * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(s)), np.float32) / 255 * f for s, f in ((3, 0.8), (9, 0.9), (26, 1.3)))
        x = (np.arange(w) + 0.5) / w
        y = (np.arange(h) + 0.5) / h
        out[:, n * 341:n * 341 + w] = np.clip(line + glow, 0, 1) * soft(x / 0.12) * soft((1 - x) / 0.12) * (soft(y / 0.05) * soft((1 - y) / 0.06))[:, None]
    return out


def tiled(draw, n, k):
    """draws nine of it and keeps the middle one, so what goes off one side comes on at the other"""
    im = Image.new("L", (n * 3 * k, n * 3 * k), 0)
    d = ImageDraw.Draw(im)
    for ox in range(3):
        for oy in range(3):
            draw(d, ox * n * k, oy * n * k, k)
    im = im.crop((n * k, n * k, 2 * n * k, 2 * n * k)).resize((n, n), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255


def beads():
    n = 512
    got = []
    for i in range(420):
        r = 1.1 + 5.2 * g.random() ** 3.2
        x, y = g.uniform(0, n, 2)
        if all(np.hypot((x - a + n / 2) % n - n / 2, (y - b + n / 2) % n - n / 2) > r + c + 1.5 for a, b, c in got):
            got.append((x, y, r))

    def draw(d, ox, oy, k):
        for x, y, r in got:
            x, y, r = ox + x * k, oy + y * k, r * k
            # a bead's dark in the middle, and bright along the bottom, where the sky is in it upside down
            d.ellipse([x - r, y - r * 1.12, x + r, y + r * 1.12], fill=96)
            d.ellipse([x - r * 0.72, y - r * 0.95, x + r * 0.72, y + r * 0.55], fill=34)
            d.chord([x - r * 0.8, y - r * 0.8, x + r * 0.8, y + r * 0.95], 25, 155, fill=205)
    return tiled(draw, n, 3)


def runs():
    n = 512
    paths = []
    for i in range(15):
        x, y, long, r = (i + g.uniform(0.1, 0.9)) / 15 * n, g.uniform(0, n), g.uniform(0.3, 0.8) * n, g.uniform(2.6, 5)
        p, dx = [], 0.0
        for q in np.linspace(0, 1, 60):
            dx += g.normal(0, 0.75) - dx * 0.05
            p.append((x + dx, y + q * long))
        paths.append((p, r))

    def draw(d, ox, oy, k):
        for wrap in (-1, 0):
            for p, r in paths:
                for i in range(len(p) - 1):
                    u = i / len(p)
                    a, b = [(ox + q[0] * k, oy + (q[1] + wrap * n) * k) for q in p[i:i + 2]]
                    d.line([a, b], fill=int(12 + 62 * u ** 1.5), width=max(1, int(r * k * (0.5 + 0.5 * u))))
                x, y, r_ = ox + p[-1][0] * k, oy + (p[-1][1] + wrap * n) * k, r * k
                d.ellipse([x - r_, y - r_ * 1.7, x + r_, y + r_ * 1.2], fill=120)
                d.chord([x - r_ * 0.8, y - r_, x + r_ * 0.8, y + r_ * 1.05], 20, 160, fill=230)
    return tiled(draw, n, 2)


for f in (streak, sheet, crown, ring, bolts, beads, runs):
    save(f(), f.__name__)
