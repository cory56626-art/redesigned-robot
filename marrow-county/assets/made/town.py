"""What stands about in Tallow: cars nobody came back for, pews, picture-house seats, shop shelves, the bell."""
import math
import numpy as np

CHROME, RUBBER, DARKGLASS = (0.34, 0.34, 0.33), (0.035, 0.035, 0.035), (0.045, 0.052, 0.055)
IRON, WOOD, PALE = (0.12, 0.115, 0.11), (0.24, 0.165, 0.10), (0.42, 0.34, 0.25)
STEEL, RUST = (0.33, 0.34, 0.34), (0.23, 0.12, 0.07)


def wheel(s, x, z, r, w, flat=0.0):
    """Outside face toward |x|; a flat one sits lower and bulges"""
    g = math.copysign(1, x)
    y = r - flat
    s.lathe([(0.0, -w / 2), (r * 0.62, -w / 2), (r * 0.96, -w / 2 + 0.06), (r, -w * 0.2), (r, w * 0.2), (r * 0.96, w / 2 - 0.06), (r * 0.6, w / 2)], 14, RUBBER, at=(x, y, z), axis="x", squash=(1, 1))
    hub = [(r * 0.6, w / 2), (r * 0.52, w / 2 - 0.12), (r * 0.2, w / 2 - 0.05), (0.0, w / 2)]
    s.lathe([(a, g * h) for a, h in hub][:: 1 if g > 0 else -1], 12, (0.22, 0.21, 0.2), at=(x, y, z), axis="x")
    if g < 0:
        s.lathe([(r * 0.6, -w / 2 - 0.005), (0.0, -w / 2 - 0.02)][::-1], 12, (0.2, 0.19, 0.18), at=(x, y, z), axis="x")


def hull(s, stations, c, under=(0.05, 0.05, 0.05)):
    """A car body from slices along z: (z, half width, bottom, top)"""
    rows = []
    for z, w, y0, y1 in stations:
        k = min(0.32, (y1 - y0) * 0.3)
        rows.append([(-w * 0.9, y0, z), (-w, y0 + k * 0.7, z), (-w, y1 - k, z), (-w * 0.9, y1, z), (0, y1 + 0.07, z), (w * 0.9, y1, z), (w, y1 - k, z), (w, y0 + k * 0.7, z), (w * 0.9, y0, z)])
    n = len(rows[0])
    v = [p for r in rows for p in r]
    f = [[j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i] for j in range(len(rows) - 1) for i in range(n - 1)]
    s.add(v, f, c, 0.05)
    s.add(rows[0], [list(range(n))[::-1]], c)
    s.add(rows[-1], [list(range(n))], c)
    s.add(v, [[(j + 1) * n, (j + 1) * n + n - 1, j * n + n - 1, j * n] for j in range(len(rows) - 1)], under)


def cabin(s, z0, z1, z2, z3, y0, y1, w0, w1, c, posts=()):
    """Glass all round under a roof: screen from z0 (bottom) to z1 (top), back glass from z2 (top) to z3 (bottom)"""
    lo = [(-w0, y0, z0), (w0, y0, z0), (w0, y0, z3), (-w0, y0, z3)]
    hi = [(-w1, y1, z1), (w1, y1, z1), (w1, y1, z2), (-w1, y1, z2)]
    s.add(lo + hi, [[4, 5, 1, 0], [5, 6, 2, 1], [6, 7, 3, 2], [7, 4, 0, 3]], DARKGLASS)
    s.box((w1 * 2 + 0.16, 0.17, z2 - z1 + 0.3), (0, y1 + 0.05, (z1 + z2) / 2), c, 0.04, taper=(0.9, 0.95))
    for g in (-1, 1):
        for a, b in ((z0, z1), (z3, z2)):
            s.tube([(g * w0 * 1.0, y0, a), (g * w1 * 1.02, y1, b)], 0.09, 5, c)
        for p in posts:
            s.tube([(g * w0 * 1.01, y0, p), (g * w1 * 1.03, y1, p + 0.1)], 0.1, 5, c)
        s.box((0.06, 0.1, z3 - z0 - 0.2), (g * w0 * 1.01, y0 + 0.03, (z0 + z3) / 2), CHROME)


def lights(s, z, y, w, back=False):
    for g in (-1, 1):
        if back:
            s.box((1.15, 0.5, 0.08), (g * w * 0.66, y, z), (0.24, 0.03, 0.025))
        else:
            for k in (0.52, 0.78):
                s.box((0.62, 0.46, 0.08), (g * w * k, y, z), (0.55, 0.54, 0.47))


def sedan(c, seed, flat):
    from made import Shape
    s = Shape(seed)
    hull(s, [(-8.5, 2.75, 0.95, 2.55), (-8.1, 3.0, 0.75, 2.75), (-3.0, 3.1, 0.7, 3.0), (3.6, 3.1, 0.7, 3.05), (7.7, 3.0, 0.8, 2.95), (8.4, 2.8, 1.0, 2.7)], c)
    cabin(s, -3.2, -1.3, 2.7, 4.6, 2.95, 4.62, 2.75, 2.2, c, (0.55,))
    for g in (-1, 1):
        for z, fl in ((-5.2, flat[0]), (5.0, flat[1])):
            s.lathe([(1.42, 0), (0, 0.0)] if g > 0 else [(0, 0.0), (1.42, 0)], 14, (0.03, 0.03, 0.03), at=(g * 3.105, 1.2, z), axis="x")
            wheel(s, g * 2.85, z, 1.12, 0.72, fl)
        s.box((0.03, 0.12, 14), (g * 3.12, 1.9, 0), CHROME)
        s.box((0.06, 0.13, 0.55), (g * 3.13, 2.5, 0.1), CHROME)
        s.box((0.03, 2.0, 0.05), (g * 3.1, 1.9, 0.75), (0.03, 0.03, 0.03))
        s.box((0.5, 0.34, 0.25), (g * 3.15, 3.2, -2.6), c)
    s.box((5.9, 0.45, 0.35), (0, 1.25, -8.6), CHROME)
    s.box((5.9, 0.45, 0.35), (0, 1.3, 8.55), CHROME)
    s.box((3.0, 0.62, 0.08), (0, 2.1, -8.5), (0.07, 0.07, 0.07))
    lights(s, -8.5, 2.1, 2.75)
    lights(s, 8.42, 2.25, 2.75, True)
    s.box((1.15, 0.5, 0.05), (0, 1.75, 8.46), (0.45, 0.45, 0.40))
    return s


def pickup():
    from made import Shape
    s = Shape(33)
    c = (0.27, 0.085, 0.06)
    hull(s, [(-8.6, 2.85, 1.3, 3.2), (-8.2, 3.05, 1.1, 3.45), (-3.4, 3.15, 1.05, 3.6), (1.4, 3.15, 1.05, 3.65)], c)
    cabin(s, -3.3, -2.0, 0.9, 1.3, 3.6, 5.75, 2.85, 2.45, c, ())
    # the bed: a floor and three sides
    s.box((6.1, 0.2, 7.0), (0, 2.1, 5.0), (0.13, 0.10, 0.08), 0.1)
    for g in (-1, 1):
        s.box((0.24, 2.5, 7.1), (g * 3.05, 2.45, 5.0), c, 0.05)
        s.box((0.34, 0.14, 7.1), (g * 3.05, 3.72, 5.0), (0.2, 0.07, 0.05))
        for z, fl in ((-5.6, 0.0), (5.0, 0.28)):
            s.lathe([(1.62, 0), (0, 0.0)] if g > 0 else [(0, 0.0), (1.62, 0)], 14, (0.03, 0.03, 0.03), at=(g * 3.19, 1.45, z), axis="x")
            wheel(s, g * 2.95, z, 1.32, 0.85, fl)
        s.box((0.45, 0.7, 0.3), (g * 3.35, 4.1, -2.7), CHROME)
        s.box((0.06, 0.13, 0.55), (g * 3.18, 3.0, 0.5), CHROME)
    s.box((6.1, 1.6, 0.2), (0, 2.9, 1.5), c, 0.05)
    # the tailgate's down
    s.box((5.8, 0.18, 1.9), (0, 2.15, 9.4), (0.24, 0.08, 0.055), 0.05)
    s.box((6.2, 0.5, 0.35), (0, 1.35, -8.75), CHROME)
    s.box((6.0, 0.4, 0.35), (0, 1.35, 8.65), CHROME)
    s.box((3.4, 0.85, 0.08), (0, 2.65, -8.62), (0.08, 0.08, 0.08))
    lights(s, -8.62, 2.65, 2.9)
    for x, z, h in ((-1.2, 3.2, 0.5), (0.9, 6.0, 0.35)):
        s.box((1.9, h * 2, 1.6), (x, 2.2 + h, z), (0.2, 0.16, 0.11), 0.2)
    return s


def bus():
    from made import Shape
    s = Shape(34)
    y, black = (0.40, 0.255, 0.05), (0.05, 0.05, 0.05)
    hull(s, [(-11.6, 3.9, 1.7, 9.6), (-11.2, 4.0, 1.6, 9.9), (15.6, 4.0, 1.6, 9.9), (16.2, 3.85, 1.7, 9.6)], y)
    hull(s, [(-16.6, 2.7, 1.8, 4.9), (-16.1, 2.95, 1.6, 5.2), (-11.4, 3.2, 1.6, 5.7)], y)
    for g in (-1, 1):
        for h in (3.0, 4.6, 5.6):
            s.box((0.05, 0.16, 26.8), (g * 4.03, h, 2.2), black)
        for k in range(10):
            z = -9.0 + k * 2.42
            if g > 0 and k == 0:
                continue
            s.box((0.06, 2.1, 1.95), (g * 4.0, 7.35, z), DARKGLASS if (k * 7 + (3 if g > 0 else 0)) % 9 else (0.30, 0.27, 0.22))
        for z, fl in ((-13.4, 0.35), (9.6, 0.1)):
            s.lathe([(1.95, 0), (0, 0.0)] if g > 0 else [(0, 0.0), (1.95, 0)], 14, black, at=(g * (3.1 if z < 0 else 4.04), 1.75, z), axis="x")
            wheel(s, g * (2.9 if z < 0 else 3.75), z, 1.65, 1.0, fl)
    # the door stands open, and it's black in there
    s.box((0.07, 5.6, 2.3), (4.0, 4.9, -9.6), (0.012, 0.012, 0.012))
    s.box((0.1, 5.5, 1.15), (4.55, 4.9, -10.7), y, turn=[[0, 0, 1], [0, 1, 0], [-1, 0, 0]])
    for x in (-1.95, 1.95):
        s.box((3.4, 2.5, 0.07), (x, 7.3, -11.6), DARKGLASS)
        s.box((1.1, 0.75, 0.07), (x * 1.5, 9.15, -11.62), (0.24, 0.04, 0.03))
        s.box((2.3, 1.9, 0.07), (x * 0.9, 7.3, 16.2), DARKGLASS)
        s.lathe([(0.0, -0.1), (0.42, -0.06), (0.45, 0)], 10, (0.5, 0.5, 0.44), at=(x, 3.9, -16.6), axis="z")
        s.box((0.8, 0.6, 0.08), (x * 1.65, 4.0, 16.22), (0.24, 0.03, 0.025))
    s.box((4.4, 1.1, 0.08), (0, 9.2, -11.64), (0.44, 0.29, 0.07))
    s.box((4.0, 1.1, 0.08), (0, 9.2, 16.2), (0.44, 0.29, 0.07))
    s.box((3.0, 1.9, 0.08), (0, 3.2, -16.65), black)
    s.box((6.4, 0.7, 0.4), (0, 1.75, -16.8), black)
    s.box((7.8, 0.7, 0.4), (0, 1.75, 16.4), black)
    return s


def pump():
    from made import Shape
    s = Shape(35)
    body, face = (0.36, 0.09, 0.06), (0.50, 0.47, 0.40)
    s.box((2.5, 0.35, 1.7), (0, 0.17, 0), (0.28, 0.27, 0.25))
    s.box((2.2, 3.0, 1.4), (0, 1.85, 0), body, 0.05)
    s.box((2.3, 1.5, 1.5), (0, 4.1, 0), face, 0.04)
    s.box((2.4, 0.24, 1.6), (0, 4.95, 0), body)
    for g in (-1, 1):
        s.box((1.7, 0.75, 0.05), (0, 4.3, g * 0.77), (0.03, 0.03, 0.03))
        for k in range(4):
            s.box((0.26, 0.4, 0.04), (-0.5 + k * 0.33, 4.35, g * 0.8), (0.5, 0.5, 0.46))
        s.box((1.5, 0.3, 0.04), (0, 3.62, g * 0.77), (0.30, 0.07, 0.05))
    s.box((0.3, 0.9, 0.5), (1.2, 3.2, 0), IRON)
    s.tube([(1.2, 2.2, 0.1), (1.7, 1.2, 0.3), (1.95, 0.5, 0.2), (1.8, 0.3, -0.4), (1.6, 1.2, -0.45), (1.42, 2.6, -0.1)], 0.09, 6, RUBBER)
    s.tube([(1.42, 2.6, -0.1), (1.45, 3.1, 0.0), (1.5, 3.4, -0.35)], 0.11, 6, STEEL)
    s.segments = 1
    s.bevel = 0.05
    return s


def pew():
    from made import Shape
    s = Shape(36)
    s.box((9.4, 0.16, 1.5), (0, 1.55, -0.05), WOOD, 0.1)
    s.box((9.4, 1.75, 0.14), (0, 2.45, 0.78), WOOD, 0.1, turn=[[1, 0, 0], [0, 0.99, -0.13], [0, 0.13, 0.99]])
    s.box((9.5, 0.14, 0.34), (0, 3.34, 0.92), (0.2, 0.135, 0.08), 0.1)
    s.box((9.2, 0.1, 0.5), (0, 2.1, 1.1), (0.2, 0.135, 0.08), 0.1)
    for x in (-4.65, 0, 4.65):
        s.box((0.2, 1.5, 1.6), (x, 0.75, 0.05), (0.2, 0.135, 0.08), 0.1)
        if x:
            s.box((0.22, 1.9, 0.5), (x, 2.4, 0.72), (0.2, 0.135, 0.08), 0.1)
            s.box((0.26, 0.18, 1.4), (x, 2.45, 0.0), (0.2, 0.135, 0.08), 0.1)
    s.segments = 1
    s.bevel = 0.03
    return s


def seats():
    """Five picture-house seats bolted together; two are up"""
    from made import Shape
    s = Shape(37)
    plush, worn = (0.20, 0.035, 0.035), (0.25, 0.08, 0.06)
    for k in range(6):
        x = -5 + k * 2
        s.box((0.24, 2.3, 1.5), (x, 1.15, 0.05), IRON)
        s.box((0.3, 0.14, 1.6), (x, 2.36, -0.05), WOOD)
    for k in range(5):
        x = -4 + k * 2
        s.box((1.7, 2.0, 0.28), (x, 2.55, 0.72), plush if k != 3 else worn, 0.06, taper=(0.94, 1), turn=[[1, 0, 0], [0, 0.985, -0.17], [0, 0.17, 0.985]])
        if k in (0, 3):
            s.box((1.66, 1.35, 0.3), (x, 2.2, 0.35), worn, 0.06)
        else:
            s.box((1.66, 0.36, 1.4), (x, 1.5, -0.15), plush, 0.06)
    s.segments = 1
    s.bevel = 0.06
    return s


def booth():
    from made import Shape
    s = Shape(38)
    vinyl = (0.27, 0.05, 0.04)
    s.box((4.6, 1.1, 1.9), (0, 0.55, 0.1), (0.16, 0.14, 0.12), 0.05)
    s.box((4.6, 0.5, 2.0), (0, 1.35, 0.0), vinyl, 0.05)
    for k in range(5):
        s.box((0.88, 2.1, 0.42), (-1.84 + k * 0.92, 2.6, 0.88), vinyl, 0.08, taper=(0.96, 0.8))
    s.box((4.7, 0.16, 0.6), (0, 3.7, 0.95), CHROME)
    s.box((1.1, 0.04, 0.5), (-0.9, 1.62, -0.3), (0.45, 0.40, 0.30), turn=[[0.9, 0, 0.43], [0, 1, 0], [-0.43, 0, 0.9]])
    s.segments = 1
    s.bevel = 0.07
    return s


def gondola(seed, full):
    """Shop shelving with somebody's leavings on it"""
    from made import Shape
    s = Shape(seed)
    r = s.rng
    metal = (0.42, 0.41, 0.36)
    s.box((7.0, 0.5, 3.4), (0, 0.25, 0), (0.3, 0.29, 0.26), 0.04)
    s.box((7.0, 5.2, 0.12), (0, 2.6, 0), metal, 0.04)
    for g in (-1, 1):
        for lv, y in enumerate((0.52, 1.75, 2.95, 4.1)):
            d = 1.55 if lv == 0 else 1.2
            s.box((6.9, 0.08, d), (0, y, g * d / 2), metal, 0.04)
            s.box((6.9, 0.22, 0.04), (0, y - 0.05, g * d), (0.5, 0.46, 0.34))
            x = -3.2
            while x < 3.1:
                x += 0.35 + r.random() * 0.5
                if r.random() < full:
                    tone = [(0.30, 0.09, 0.07), (0.42, 0.38, 0.28), (0.12, 0.18, 0.22), (0.16, 0.22, 0.12), (0.45, 0.33, 0.10)][int(r.random() * 5)]
                    if r.random() < 0.5:
                        s.lathe([(0.17, 0), (0.17, 0.44), (0, 0.44)], 7, tone, at=(x, y + 0.04, g * (0.3 + r.random() * 0.5)), jitter=0.05)
                    else:
                        s.box((0.4 + 0.2 * r.random(), 0.6 + 0.4 * r.random(), 0.24), (x, y + 0.42, g * (0.35 + r.random() * 0.4)), tone, 0.05, turn=[[math.cos(r.random() - .5), 0, 0.2], [0, 1, 0], [-0.2, 0, 1]])
    for x in (-3.45, 3.45):
        s.box((0.1, 5.3, 0.2), (x, 2.65, 0), (0.3, 0.29, 0.26))
    return s


def freezer():
    from made import Shape
    s = Shape(41)
    s.box((7.2, 2.7, 3.0), (0, 1.45, 0), (0.50, 0.50, 0.47), 0.04)
    s.box((7.0, 0.3, 2.7), (0, 0.15, 0), (0.08, 0.08, 0.08))
    s.box((7.3, 0.14, 0.2), (0, 2.85, -1.45), CHROME)
    s.box((7.3, 0.14, 0.2), (0, 2.85, 1.45), CHROME)
    for x in (-1.8, 1.8):
        s.box((3.3, 0.08, 2.7), (x, 2.84, 0), DARKGLASS)
        s.box((0.1, 0.12, 2.8), (x, 2.9, 0), CHROME)
    s.box((7.22, 0.5, 0.04), (0, 2.2, -1.51), (0.10, 0.17, 0.25))
    s.bevel = 0.05
    return s


def counter2():
    from made import Shape
    s = Shape(42)
    s.box((8.0, 3.3, 1.9), (0, 1.65, 0), WOOD, 0.06)
    s.box((8.4, 0.2, 2.4), (0, 3.4, 0), (0.17, 0.12, 0.08), 0.08)
    s.box((8.1, 0.5, 2.0), (0, 0.25, 0), (0.12, 0.09, 0.06), 0.06)
    for k in range(4):
        s.box((1.6, 2.1, 0.08), (-3 + k * 2, 1.75, -0.98), (0.27, 0.19, 0.12), 0.08)
    s.bevel = 0.04
    return s


def nailbins():
    from made import Shape
    s = Shape(43)
    s.box((6.4, 1.6, 2.2), (0, 0.8, 0.1), WOOD, 0.08)
    s.box((6.4, 2.8, 0.14), (0, 2.6, 1.1), WOOD, 0.08)
    for row, (y, z) in enumerate(((1.7, -0.6), (2.75, 0.35))):
        s.box((6.4, 0.1, 1.2), (0, y, z), WOOD, 0.08, turn=[[1, 0, 0], [0, 0.94, 0.34], [0, -0.34, 0.94]])
        s.box((6.4, 0.6, 0.1), (0, y - 0.05, z - 0.6), (0.29, 0.2, 0.12), 0.1)
        for k in range(6):
            s.box((0.08, 0.7, 1.2), (-3.16 + k * 1.264, y + 0.18, z), WOOD, 0.1)
            if k < 5 and (k * 3 + row) % 4 == 0:
                s.box((1.0, 0.16, 0.7), (-2.55 + k * 1.264, y + 0.06, z - 0.12), (0.18, 0.16, 0.15), 0.2, turn=[[1, 0, 0], [0, 0.94, 0.34], [0, -0.34, 0.94]])
    s.bevel = 0.02
    return s


def jukebox():
    from made import Shape
    s = Shape(44)
    n = 12
    prof = [(-1.5, 0)] + [(-1.5 * math.cos(math.pi * k / n), 3.6 + 1.5 * math.sin(math.pi * k / n)) for k in range(n + 1)] + [(1.5, 0)]
    m = len(prof)
    v = [(x, y, z) for z in (-1.0, 1.0) for x, y in prof]
    s.add(v, [[k, (k + 1) % m, m + (k + 1) % m, m + k] for k in range(m)], WOOD, 0.05)
    s.add([v[k] for k in range(m, 2 * m)], [list(range(m))[::-1]], (0.1, 0.08, 0.06))
    s.add([v[k] for k in range(m)], [list(range(m))], (0.20, 0.10, 0.06))
    arch = lambda r, z: [(-r * math.cos(math.pi * k / n), 3.6 + r * math.sin(math.pi * k / n), z) for k in range(n + 1)]
    s.tube([(-1.32, 0.3, -1.02)] + arch(1.32, -1.02) + [(1.32, 0.3, -1.02)], 0.13, 6, (0.50, 0.30, 0.09))
    s.tube([(-1.02, 0.6, -1.02)] + arch(1.02, -1.02) + [(1.02, 0.6, -1.02)], 0.08, 6, (0.42, 0.08, 0.06))
    s.box((1.7, 1.2, 0.08), (0, 3.7, -1.02), DARKGLASS)
    s.box((1.9, 0.5, 0.4), (0, 2.6, -1.15), CHROME)
    for k in range(6):
        s.box((0.1, 1.5, 0.08), (-0.7 + k * 0.28, 1.4, -1.03), CHROME)
    return s


def bell():
    from made import Shape
    s = Shape(45)
    bronze = (0.20, 0.17, 0.10)
    s.lathe([(0.0, 3.5), (0.7, 3.45), (1.05, 3.1), (1.15, 2.2), (1.35, 1.2), (1.75, 0.5), (2.2, 0.1), (2.25, 0.0), (2.0, 0.0), (1.55, 0.6), (1.1, 1.6), (0.9, 2.9), (0.0, 3.2)], 22, bronze, jitter=0.03)
    s.tube([(0, 3.3, 0), (0, 0.6, 0)], [0.09, 0.12], 6, IRON)
    s.lathe([(0, 0), (0.3, 0.14), (0.36, 0.35), (0.2, 0.6), (0, 0.65)], 10, IRON, at=(0, 0.15, 0))
    s.box((4.6, 0.55, 0.6), (0, 3.95, 0), WOOD, 0.1)
    for x in (-0.6, 0.6):
        s.box((0.16, 0.7, 0.7), (x, 3.75, 0), IRON)
    return s


def exam():
    from made import Shape
    s = Shape(46)
    pad = (0.13, 0.17, 0.15)
    for x in (-0.95, 0.95):
        for z in (-2.7, 2.7):
            s.tube([(x, 0, z), (x, 2.5, z)], 0.07, 6, STEEL)
        s.box((0.1, 0.16, 5.9), (x, 2.5, 0), STEEL)
    for z in (-2.7, 2.7):
        s.box((2.0, 0.1, 0.1), (0, 0.7, z), STEEL)
    s.box((2.2, 0.34, 4.0), (0, 2.76, -1.05), pad, 0.05)
    s.box((2.2, 0.34, 2.1), (0, 3.2, 1.9), pad, 0.05, turn=[[1, 0, 0], [0, 0.88, 0.47], [0, -0.47, 0.88]])
    s.box((1.6, 0.03, 5.4), (0.1, 2.96, -0.6), (0.48, 0.46, 0.40), 0.08, turn=[[1, 0, 0.03], [0, 1, 0], [-0.03, 0, 1]])
    s.bevel = 0.05
    return s


def cot():
    from made import Shape
    s = Shape(47)
    for x in (-1.25, 1.25):
        for z in (-3, 3):
            s.box((0.14, 1.5, 0.14), (x, 0.75, z), IRON)
        s.box((0.12, 0.24, 6.1), (x, 1.42, 0), IRON)
    for z in (-3, 3):
        s.box((2.5, 0.24, 0.12), (0, 1.42, z), IRON)
    s.box((2.4, 0.4, 5.9), (0, 1.7, 0), (0.36, 0.34, 0.27), 0.08)
    s.box((1.5, 0.3, 0.9), (0.1, 2.0, 2.3), (0.45, 0.42, 0.34), 0.08)
    s.box((2.6, 0.08, 2.6), (0.2, 1.95, -1.5), (0.16, 0.17, 0.18), 0.12, turn=[[0.97, 0.1, 0.2], [-0.1, 0.99, 0], [-0.2, 0, 0.97]])
    s.bevel = 0.05
    return s


def lockers():
    from made import Shape
    s = Shape(48)
    paint = (0.20, 0.23, 0.21)
    s.box((4.5, 6.4, 1.6), (0, 3.2, 0), paint, 0.05)
    for k in range(3):
        x = -1.5 + k * 1.5
        if k == 1:
            s.box((1.36, 6.0, 0.04), (x, 3.2, -0.81), (0.015, 0.015, 0.015))
            s.box((1.36, 6.0, 0.08), (x - 0.68, 3.2, -1.48), paint, 0.05, turn=[[0, 0, 1], [0, 1, 0], [-1, 0, 0]])
        else:
            s.box((1.36, 6.0, 0.08), (x, 3.2, -0.84), (0.23, 0.26, 0.24), 0.05)
            for j in range(4):
                s.box((0.8, 0.06, 0.03), (x, 5.2 + j * 0.2, -0.89), (0.05, 0.05, 0.05))
            s.box((0.1, 0.5, 0.12), (x + 0.5, 3.2, -0.92), CHROME)
    return s


def stoplight():
    """Hung on a wire over the crossroads, face on all four sides"""
    from made import Shape
    s = Shape(49)
    s.box((1.3, 3.9, 1.3), (0, 1.95, 0), (0.30, 0.21, 0.04), 0.05)
    s.tube([(0, 3.9, 0), (0, 4.6, 0)], 0.07, 6, IRON)
    for ax in range(4):
        w = ax * math.pi / 2
        d = np.array([math.sin(w), 0, math.cos(w)])
        side = np.array([d[2], 0, -d[0]])
        for y, c in ((3.2, (0.20, 0.03, 0.02)), (1.95, (0.28, 0.17, 0.03)), (0.7, (0.03, 0.14, 0.07))):
            p = d * 0.67 + np.array([0, y, 0])
            ring = [p + (side * math.cos(6.283 * k / 10) + np.array([0, 1, 0]) * math.sin(6.283 * k / 10)) * 0.42 for k in range(10)]
            s.two(ring, [list(range(10))], c, c)
            hood = [p + (side * math.cos(math.pi * k / 6) + np.array([0, 1, 0]) * math.sin(math.pi * k / 6)) * 0.5 for k in range(7)]
            s.two(hood + [q + d * 0.55 for q in hood], [[k, k + 1, k + 8, k + 7] for k in range(6)], (0.05, 0.05, 0.05), (0.03, 0.03, 0.03))
    return s


def fence(seed):
    from made import Shape
    s = Shape(seed)
    r = s.rng
    for x in (-3.9, 3.9):
        s.box((0.4, 6.4, 0.4), (x, 3.2, 0.2), (0.17, 0.14, 0.11), 0.1)
    for y in (1.4, 4.7):
        s.box((8.2, 0.4, 0.16), (0, y, 0.12), (0.18, 0.15, 0.12), 0.1)
    for k in range(9):
        if k == 5:
            continue
        x = -3.55 + k * 0.89
        h = 5.9 - 0.5 * r.random() - (2.4 if k == 6 else 0)
        s.box((0.82, h, 0.1), (x, h / 2 + 0.12, 0), PALE, 0.25, turn=[[1, 0.02 * (r.random() - 0.5) * 3, 0], [0, 1, 0], [0, 0, 1]])
    return s


def dumpster():
    from made import Shape
    s = Shape(52)
    g = (0.07, 0.13, 0.10)
    s.box((6.6, 3.4, 3.8), (0, 2.1, 0), g, 0.06, taper=(1.0, 1.1))
    s.box((6.8, 0.2, 4.4), (0, 3.85, 0), (0.05, 0.09, 0.07))
    s.box((3.3, 0.12, 4.3), (-1.65, 4.02, 0), (0.04, 0.04, 0.04), 0.1)
    s.box((3.3, 0.12, 4.3), (1.65, 5.5, 1.75), (0.04, 0.04, 0.04), 0.1, turn=[[1, 0, 0], [0, 0.35, -0.94], [0, 0.94, 0.35]])
    for x in (-3.35, 3.35):
        s.box((0.24, 0.7, 2.4), (x, 2.4, 0), g)
        for z in (-1.4, 1.4):
            s.lathe([(0.0, -0.12), (0.32, -0.12), (0.32, 0.12), (0, 0.12)], 8, IRON, at=(x * 0.85, 0.32, z), axis="x")
    for x in (-2, 0, 2):
        s.box((0.2, 3.2, 0.12), (x, 2.1, -1.98), g, 0.1)
    return s


def rubble():
    from made import Shape
    s = Shape(53)
    r = s.rng
    n, m = 9, 8
    v = [((i / (n - 1) - 0.5) * 10, max(0.0, 2.4 * math.exp(-(((i / (n - 1) - 0.5) * 3.2) ** 2 + ((j / (m - 1) - 0.5) * 3.2) ** 2)) - 0.12 + 0.35 * (r.random() - 0.5)), (j / (m - 1) - 0.5) * 7.5) for j in range(m) for i in range(n)]
    s.add(v, [[j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1] for j in range(m - 1) for i in range(n - 1)], (0.25, 0.21, 0.18), 0.25)
    for k in range(60):
        a, d = r.random() * 6.28, r.random() ** 0.7
        x, z = math.cos(a) * d * 4.8, math.sin(a) * d * 3.6
        y = 2.3 * math.exp(-((x / 3.1) ** 2 + (z / 2.35) ** 2))
        t = r.random() * 6.28
        c, q = math.cos(t), math.sin(t)
        e = (r.random() - 0.5) * 1.2
        T = np.array([[c, 0, q], [0, 1, 0], [-q, 0, c]]) @ np.array([[1, 0, 0], [0, math.cos(e), -math.sin(e)], [0, math.sin(e), math.cos(e)]])
        big = r.random() < 0.18
        s.box((1.5, 0.9, 0.7) if big else (0.72, 0.24, 0.36), (x, y + 0.1, z), [(0.30, 0.115, 0.075), (0.26, 0.10, 0.07), (0.42, 0.40, 0.36)][int(r.random() * 3)], 0.2, turn=T)
    for k in range(4):
        a = r.random() * 6.28
        s.tube([(math.cos(a) * 1.0, 1.4, math.sin(a) * 1.0), (math.cos(a) * 4.4, 0.7 + 2.4 * r.random(), math.sin(a) * 3.6)], 0.16, 4, WOOD, 0.1)
    return s


def pallet():
    from made import Shape
    s = Shape(54)
    for z in (-1.8, 0, 1.8):
        s.box((4, 0.34, 0.3), (0, 0.24, z), PALE, 0.15)
    for k in range(7):
        s.box((0.46, 0.09, 4), (-1.75 + k * 0.583, 0.46, 0), PALE, 0.2)
    return s


def reels():
    """Film cans, stacked by somebody who meant to come back for them"""
    from made import Shape
    s = Shape(55)
    y = 0
    for k, (r, dx, dz) in enumerate(((0.75, 0, 0), (0.75, 0.05, -0.04), (0.72, -0.06, 0.05), (0.75, 0.12, 0.1))):
        s.lathe([(0, 0), (r, 0), (r, 0.16), (r * 0.97, 0.18), (r * 0.9, 0.17), (0, 0.17)], 18, (0.25, 0.25, 0.24) if k % 2 else (0.28, 0.24, 0.18), at=(dx, y, dz), jitter=0.05)
        y += 0.18
    return s


def steeple():
    """What stands on the front of the church: boarded tower, louvres round the bell, and a spire that's started to lean"""
    from made import Shape, rot
    s = Shape(56)
    board, trim, slate = (0.50, 0.49, 0.45), (0.55, 0.54, 0.49), (0.115, 0.115, 0.125)
    w, top = 5.4, 27.0
    s.box((w * 2 - 0.2, top, w * 2 - 0.2), (0, top / 2, 0), board)
    # clapboard, lapped
    n = 34
    for k in range(n):
        y = (k + 0.5) / n * top
        c = tuple(q * (0.9 + 0.16 * s.rng.random()) for q in board)
        for g, turn in ((0, 0), (1, 90), (2, 180), (3, 270)):
            R = rot("y", turn)
            s.box((w * 2, top / n * 1.05, 0.16), R @ np.array([0, y, w - 0.02]), c, 0.03, taper=(1, 0.35), turn=R)
    for x in (-w, w):
        for z in (-w, w):
            s.box((0.75, top, 0.75), (x, top / 2, z), trim, 0.05)
    # louvres, in the dark
    for turn in (0, 90, 180, 270):
        R = rot("y", turn)
        s.box((4.0, 7.4, 0.2), R @ np.array([0, 21.2, w + 0.06]), (0.03, 0.03, 0.03), turn=R)
        for k in range(8):
            if turn == 180 and k in (2, 3):
                continue
            s.box((3.9, 0.16, 0.75), R @ np.array([0, 18.0 + k * 0.92, w + 0.16]), trim, 0.12, turn=R @ rot("x", 38))
        for g in (-1, 1):
            s.box((0.5, 7.8, 0.4), R @ np.array([g * 2.2, 21.2, w + 0.14]), trim, 0.05, turn=R)
        s.box((5.2, 0.5, 0.5), R @ np.array([0, 25.2, w + 0.16]), trim, turn=R)
        s.box((5.0, 0.3, 0.7), R @ np.array([0, 17.2, w + 0.2]), trim, turn=R)
    s.box((w * 2 + 1.9, 0.7, w * 2 + 1.9), (0, top + 0.2, 0), trim, 0.04)
    s.box((w * 2 + 1.2, 0.5, w * 2 + 1.2), (0, top - 0.45, 0), trim, 0.04)
    # the spire, in courses of slate
    base, tall, rows = w + 0.55, 23.0, 22
    lean = lambda u: np.array([0.55 * u * u, 0, -0.35 * u * u])
    for k in range(rows):
        a, b = k / rows, min(1, (k + 1.12) / rows)
        ra, rb = base * (1 - a) + 0.12, base * (1 - b) + 0.05
        ya, yb = top + 0.5 + a * tall, top + 0.5 + b * tall
        la, lb = lean(a), lean(b)
        c = tuple(q * (0.82 + 0.4 * s.rng.random()) for q in slate)
        lo = [np.array([x * ra, ya, z * ra]) + la for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        hi = [np.array([x * rb, yb, z * rb]) + lb for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        s.add(lo + hi, [[4, 5, 1, 0], [5, 6, 2, 1], [6, 7, 3, 2], [7, 4, 0, 3]], c, 0.12)
    tip = np.array([0, top + 0.5 + tall, 0]) + lean(1)
    R = rot("z", -9)
    s.box((0.24, 3.4, 0.24), tip + R @ np.array([0, 1.5, 0]), IRON, turn=R)
    s.box((1.7, 0.24, 0.24), tip + R @ np.array([0, 2.3, 0]), IRON, turn=R)
    return s


def grave(kind, seed):
    from made import Shape
    s = Shape(seed)
    c = (0.27, 0.27, 0.25)
    if kind == 1:
        pts = [(-0.95, 0), (-0.95, 1.9)] + [(-0.95 * math.cos(a), 1.9 + 0.8 * math.sin(a)) for a in np.linspace(0.3, math.pi - 0.3, 7)] + [(0.95, 1.9), (0.95, 0)]
        n = len(pts)
        v = [(x, y, -0.2) for x, y in pts] + [(x, y, 0.2) for x, y in pts]
        s.add(v, [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)], c, 0.05)
        for k, w in enumerate((1.2, 0.9, 1.05)):
            s.box((w, 0.13, 0.04), (0, 1.85 - k * 0.32, -0.205), (0.13, 0.13, 0.12))
        s.box((2.4, 0.3, 0.8), (0, 0.1, 0), (0.24, 0.24, 0.22), 0.05)
    else:
        s.box((1.7, 0.45, 1.3), (0, 0.2, 0), c, 0.05)
        s.box((1.2, 0.5, 0.9), (0, 0.65, 0), c, 0.05)
        s.box((0.42, 2.9, 0.34), (0, 2.3, 0), c, 0.05)
        s.box((1.7, 0.42, 0.34), (0, 2.95, 0), c, 0.05)
    return s


TOWN = {
    "steeple": (steeple, dict(px=1024)), "grave1": (lambda: grave(1, 57), dict(px=128)), "grave2": (lambda: grave(2, 58), dict(px=128)),
    "sedan1": (lambda: sedan((0.17, 0.125, 0.075), 31, (0.0, 0.3)), dict(px=512)), "sedan2": (lambda: sedan((0.10, 0.145, 0.175), 32, (0.35, 0.0)), dict(px=512)), "pickup": (pickup, dict(px=512)), "bus": (bus, dict(px=1024)),
    "pump": (pump, dict(px=256)), "pew": (pew, dict(px=256)), "seats": (seats, dict(px=256)), "booth": (booth, dict(px=256)), "gondola1": (lambda: gondola(39, 0.5), dict(px=512, grime=0.7)), "gondola2": (lambda: gondola(40, 0.1), dict(px=256, grime=0.7)),
    "freezer": (freezer, dict(px=256, grime=0.7)), "counter2": (counter2, dict(px=256)), "nailbins": (nailbins, dict(px=512)), "jukebox": (jukebox, dict(px=512, grime=0.7)), "bell": (bell, dict(px=256)), "exam": (exam, dict(px=256, grime=0.7)), "cot": (cot, dict(px=256)),
    "lockers": (lockers, dict(px=256)), "stoplight": (stoplight, dict(px=256)), "fence1": (lambda: fence(50), dict(px=256)), "fence2": (lambda: fence(51), dict(px=256)), "dumpster": (dumpster, dict(px=256)), "rubble": (rubble, dict(px=512)), "pallet": (pallet, dict(px=256)), "reels": (reels, dict(px=256)),
}
