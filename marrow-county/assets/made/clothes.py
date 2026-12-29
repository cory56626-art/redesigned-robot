"""What goes on your head, and what a goat leaves you. Hats are drawn round the joint your head turns on, facing -z, and AT
is where the middle of each is from there, for the game to put them on by.   python assets/made/clothes.py
(Everything else there is to wear is in assets/people/wear.py, and lying about folded up in assets/people/fold.py)"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from field import made, wild

wool, wooldark, woolpale = (.185, .055, .045), (.115, .034, .030), (.42, .38, .30)
shell, shelldark, strap = (.50, .33, .045), (.33, .215, .035), (.06, .055, .05)
helm, helmdark, white, wire = (.052, .078, .115), (.032, .046, .068), (.44, .43, .40), (.36, .36, .35)
fur, furdark, furpale, skin = (.215, .140, .082), (.105, .068, .042), (.47, .42, .33), (.43, .33, .235)


def bend(s, n0, fn):
    s.v[n0:] = [np.array(fn(*p), float) for p in s.v[n0:]]


def woolhat():
    # knitted by somebody, for somebody: ribs, a turned-up edge, and a bobble
    s = made.Shape(71)
    n0 = len(s.v)
    s.lathe([(.99, .20), (1.08, .21), (1.13, .26), (1.13, .34), (1.08, .385), (1.01, .39)], 40, wooldark, jitter=.12, squash=(.345, .425))
    s.lathe([(1.02, .37), (1.03, .43), (.99, .50), (.89, .575), (.70, .635), (.42, .672), (.12, .685), (.0, .685)], 40, wool, jitter=.14, squash=(.345, .425))
    s.lathe([(1.036, .425), (1.012, .475)], 40, woolpale, jitter=.12, squash=(.345, .425))

    def rib(x, y, z):
        a = math.atan2(z / .425, x / .345)
        k = 1 + (.018 if round(a / (2 * math.pi) * 40) % 2 else -.018) * min(1, math.hypot(x, z) / .3)
        return x * k, y + .10 * z * -1 * .55 + .012 * math.sin(a * 3), z * k  # (up at the front, down over the ears behind)
    bend(s, n0, rib)
    r = s.rng
    for i in range(46):  # the bobble
        d = r.normal(0, 1, 3)
        d /= np.linalg.norm(d)
        c = np.array([0, .735, 0])
        side = np.cross(d, r.normal(0, 1, 3))
        side /= np.linalg.norm(side)
        up = np.cross(d, side)
        q = c + d * .085
        for w in (side, up):
            s.two([c + d * .02 - w * .035, c + d * .02 + w * .035, q + w * .030, q - w * .030], [[0, 1, 2, 3]], woolpale if i % 3 else wool, woolpale, .25)
    return s


def hardhat(plate=True):
    # site issue, and it's been dropped a few times
    s = made.Shape(72)
    n0 = len(s.v)
    s.lathe([(1.0, .275), (1.02, .34), (1.0, .45), (.93, .545), (.79, .625), (.56, .69), (.28, .722), (.0, .73)], 28, shell, jitter=.07, squash=(.375, .46))
    s.lathe([(1.0, .285), (1.17, .262), (1.185, .275), (1.175, .29), (1.0, .318)], 28, shell, jitter=.07, squash=(.375, .46))
    s.lathe([(1.0, .285), (.90, .30), (.90, .42)], 28, shelldark, jitter=.1, squash=(.375, .46))

    def peak(x, y, z):
        f = max(0, -z / .46) ** 3 if math.hypot(x / .375, z / .46) > 1.05 else 0
        return x * (1 + .02 * f), y - .035 * f + .03 * z * -1, z - .13 * f
    bend(s, n0, peak)
    for x, w, h in ((0, .055, .030), (-.105, .036, .022), (.105, .036, .022)):  # ridges, back to front
        pts = []
        for i in range(11):
            a = math.pi * (.12 + .76 * i / 10)
            z = -math.cos(a) * .455
            k = max(0, 1 - (z / .46) ** 2 - (x / .375) ** 2)
            pts.append((x, .30 + .425 * k ** .42 + .03 * -z, z))
        s.tube(pts, w * .62, 6, shell, .08)
    if plate:
        s.box((.15, .10, .02), (0, .47, -.462), white, .1, turn=made.rot("x", 14))
    # a webbing band inside, and the strap hanging
    s.lathe([(.89, .22), (.91, .30)], 24, strap, squash=(.36, .43))
    for sx in (-1, 1):
        s.tube([(sx * .335, .28, .05), (sx * .325, .10, .02), (sx * .27, -.12, -.06), (sx * .12, -.235, -.12), (0, -.255, -.13)], .014, 5, strap, .1)
    return s


def hockeyhelmet():
    # somebody's number 7: a shell in two halves, and a cage over the face
    s = made.Shape(73)
    sides, rows, n0 = 32, 9, 0
    v, f, col = [], [], []
    for k in range(rows + 1):
        u = k / rows
        for i in range(sides):
            a = 2 * math.pi * i / sides
            fr = -math.sin(a)  # 1 in front
            low = .315 if fr > .55 else (-.06 if fr < .25 else -.06 + (.375) * (fr - .25) / .30)
            y0 = low
            top = .70
            y = y0 + (top - y0) * (1 - (1 - u) ** 1.55)
            q = max(0, (y - .30) / (top - .30))
            r = math.sqrt(max(0, 1 - q ** 2.1)) if y > .30 else 1 - .05 * ((.30 - y) / .36) ** 2
            v.append((math.cos(a) * r * .385, y, math.sin(a) * r * .46 + .005))
    n = sides
    for k in range(rows):
        for i in range(sides):
            a = 2 * math.pi * (i + .5) / sides
            q = [k * n + i, (k + 1) * n + i, (k + 1) * n + (i + 1) % n, k * n + (i + 1) % n]
            f.append(q)
            fr = -math.sin(a)
            vent = k in (4, 5) and i % 4 == 1 and abs(math.cos(a)) > .3
            col.append(helmdark if vent or abs(fr - .02) < .06 else helm)
    for q, c in zip(f, col):
        s.add([v[i] for i in q], [[0, 1, 2, 3]], c, .06)
        s.add([(v[i][0] * .94, v[i][1], v[i][2] * .94) for i in q], [[3, 2, 1, 0]], strap, .1)
    # a stripe over the top, the edge, and an ear piece each side
    s.tube([(0, .33, -.462), (0, .52, -.405), (0, .655, -.24), (0, .712, 0), (0, .655, .25), (0, .50, .42), (0, .25, .47)], .030, 6, white, .1)
    rim = []
    for i in range(33):
        rim.append(v[i % 32])
    s.tube(rim, .016, 5, helmdark, .1, cap=False)
    for sx in (-1, 1):
        s.lathe([(.0, .40), (.055, .40), (.06, .375)] if sx > 0 else [(.0, -.40), (.055, -.40), (.06, -.375)], 10, white, at=(0, .10, -.02), axis="x", jitter=.1)
        s.box((.03, .12, .10), (sx * .395, .30, -.20), wire, .1)
    # the cage
    def bar(y, half, out, back):
        pts = []
        for i in range(13):
            a = -half + 2 * half * i / 12
            pts.append((math.sin(a) * .40, y, -math.cos(a) * out + back))
        return pts
    rows_ = [(.30, 1.20, .50, 0), (.19, 1.22, .535, .01), (.08, 1.22, .55, .01), (-.03, 1.20, .55, .01), (-.14, 1.10, .53, .0), (-.24, .95, .49, -.02)]
    for k, r in enumerate(rows_):
        s.tube(bar(*r), .0125 if k not in (0, 5) else .017, 5, wire, .15)
    for a in (-.95, -.62, -.31, 0, .31, .62, .95):
        s.tube([(math.sin(a) * .40, y, -math.cos(a) * out + back) for y, half, out, back in rows_ if abs(a) <= half + .02], .0125, 5, wire, .15)
    s.tube([(-.30, -.19, -.17), (-.16, -.275, -.30), (.16, -.275, -.30), (.30, -.19, -.17)], .030, 6, strap, .1)
    return s


# A lamp to go round a hat: a battery on the back of an elastic strap, a wire along the side of it, and at the front a light
housing, housedark, chrome, glass, elastic = (.085, .085, .080), (.045, .045, .042), (.50, .50, .47), (.95, .90, .72), (.30, .052, .038)


def lamp(s, c, tilt=0., big=1.):
    # (c: the middle of the back of it, where the strap goes through. It points along -z)
    n0 = len(s.v)
    s.box((.21, .135, .035), (0, 0, -.012), housedark, .1)
    for sx in (-1, 1):
        s.tube([(sx * .098, -.05, -.02), (sx * .098, .05, -.02)], .014, 5, chrome, .1)
    s.lathe([(.0, -.02), (.068, -.02), (.078, -.055), (.080, -.10), (.094, -.125), (.100, -.150), (.099, -.168)][::-1], 18, housing, axis="z", jitter=.08)
    s.lathe([(.099, -.166), (.102, -.178), (.095, -.184), (.084, -.180)][::-1], 18, chrome, axis="z", jitter=.05)
    s.lathe([(.086, -.180), (.060, -.172), (.026, -.160)][::-1], 18, chrome, axis="z", jitter=.05)
    s.lathe([(.027, -.160), (.022, -.170), (.0, -.173)][::-1], 10, glass, axis="z")
    s.box((.036, .020, .040), (0, .088, -.075), elastic, .05)  # the switch
    m = made.rot("x", tilt)
    for i in range(n0, len(s.v)):
        s.v[i] = (m @ np.array(s.v[i])) * big + np.array(c)


def strapped(s, at, y, wide=.046, back=True, out=.011):
    # at(a): how far out the hat comes at that height, (x, z), all the way round it, a = 0 at the front. y(a): how high
    n = 40
    pts = [(at(2 * math.pi * i / n), 2 * math.pi * i / n) for i in range(n)]
    ring = [np.array([p[0], y(a), p[1]]) for p, a in pts]
    o = [np.array([p[0] / .37, 0, p[1] / .45]) for p, a in pts]
    o = [q / np.linalg.norm(q) for q in o]
    up = np.array([0, wide / 2, 0])
    for i in range(n):
        j = (i + 1) % n
        a, b, oa, ob = ring[i], ring[j], o[i], o[j]
        c = housedark if i % 10 == 7 else elastic
        q = [a - up + oa * out, b - up + ob * out, b + up + ob * out, a + up + oa * out]
        s.two(q, [[0, 1, 2, 3]], c, c, .09)
        s.two([a - up, b - up, q[1], q[0]], [[0, 1, 2, 3]], c, c, .09)
        s.two([a + up, b + up, q[2], q[3]], [[0, 1, 2, 3]], c, c, .09)
    if back:
        k = n // 2
        s.box((.20, .115, .062), ring[k] + o[k] * .040, housing, .08, taper=(.92, .9))
        s.box((.15, .012, .066), ring[k] + o[k] * .040 + np.array([0, .02, 0]), housedark, .08)
        s.tube([ring[i] + o[i] * (.024 if i not in (0, k) else .045) + np.array([0, .030, 0]) for i in range(1, k)], .0075, 5, strap, .1)


def oval(x, z):
    return lambda a: (math.sin(a) * x, -math.cos(a) * z)


def headlamp():
    # off the hat, and lying about: the strap holds itself up in a loop
    s = made.Shape(171)
    strapped(s, lambda a: (math.sin(a) * .30, -math.cos(a) * .27 * (1 if math.cos(a) > 0 else .86)), lambda a: .062 + .006 * math.sin(3 * a), .055)
    lamp(s, (0, .078, -.29), -6, 1.12)
    return s


def woolhatlamp():
    s = woolhat()
    strapped(s, oval(.345 * 1.135, .425 * 1.135), lambda a: .345 + .024 * math.cos(a), .050)
    lamp(s, (0, .372, -.492), -4)
    return s


def hardhatlamp():
    s = hardhat(plate=False)
    strapped(s, oval(.375 * 1.012, .46 * 1.012), lambda a: .385 + .014 * math.cos(a), .046)
    lamp(s, (0, .425, -.478), 4)
    return s


def hockeyhelmetlamp():
    s = hockeyhelmet()
    strapped(s, oval(.385 * .972, .46 * .972), lambda a: .405, .046, out=.018)
    lamp(s, (0, .44, -.478), 6)
    return s


def hide():
    # off a goat, all of it but the goat: hair up, with the legs still on it
    s = made.Shape(74)
    r = s.rng
    n, rows = 44, 6

    def edge(a):
        x, z = math.cos(a), math.sin(a)
        k = .44 + .11 * abs(z) ** 1.5
        for leg in (.72, math.pi - .72, math.pi + .80, -.80):
            d = abs(math.atan2(math.sin(a - leg), math.cos(a - leg)))
            k += .27 * math.exp(-(d / .15) ** 2)
        k += .15 * math.exp(-(abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) / .17) ** 2)  # the neck
        return k + .022 * math.sin(a * 11) + .016 * math.sin(a * 23 + 1)
    v = [(0, .13, 0)]
    for k in range(1, rows + 1):
        for i in range(n):
            a = 2 * math.pi * i / n
            q = edge(a) * k / rows
            x, z = math.cos(a) * q, math.sin(a) * q
            v.append((x, .035 + .10 * math.exp(-(x / .22) ** 2) * (1 - .4 * abs(z)) + .022 * math.sin(x * 9 + 1) * math.cos(z * 8) + r.uniform(-.008, .008), z))
    f = [[0, 1 + (i + 1) % n, 1 + i] for i in range(n)]
    f += [[1 + (k - 1) * n + i, 1 + (k - 1) * n + (i + 1) % n, 1 + k * n + (i + 1) % n, 1 + k * n + i] for k in range(1, rows) for i in range(n)]
    for q in f:
        m = np.mean([v[i] for i in q], 0)
        pale = math.sin(m[0] * 7 + 1.4) * math.cos(m[2] * 6 - .5) + .25 * math.sin(m[0] * 19 + m[2] * 13)
        c = furpale if pale > .42 else (furdark if abs(m[0]) < .07 or pale < -.75 else fur)
        s.add([v[i] for i in q], [list(range(len(q)))], c, .22)
        s.add([(v[i][0], v[i][1] - .030, v[i][2]) for i in q], [list(range(len(q)))[::-1]], skin, .12)
    for i in range(330):  # the lie of the hair: away from the back of it, and down
        a, q = r.uniform(0, 2 * math.pi), r.uniform(.12, 1.0) ** .6
        e = edge(a) * q
        x, z = math.cos(a) * e, math.sin(a) * e
        y = .038 + .10 * math.exp(-(x / .22) ** 2) * (1 - .4 * abs(z)) + .022 * math.sin(x * 9 + 1) * math.cos(z * 8)
        pale = math.sin(x * 7 + 1.4) * math.cos(z * 6 - .5) + .25 * math.sin(x * 19 + z * 13)
        c = furpale if pale > .42 else (furdark if abs(x) < .07 or pale < -.75 else fur)
        d = np.array([math.copysign(.6, x) + r.normal(0, .3), 0, .55 + r.normal(0, .35)])
        d /= np.linalg.norm(d)
        w = np.array([-d[2], 0, d[0]]) * r.uniform(.018, .030)
        p = np.array([x, y, z])
        l = r.uniform(.07, .13)
        s.two([p - w, p + w, p + d * l + np.array([0, r.uniform(.012, .035), 0])], [[0, 1, 2]], c, c, .25)
    return s


def rucksack():
    # army surplus, and it's been further than you have: a flap with two straps, a pocket each side, a blanket on top
    s = made.Shape(75)
    olive, dark, web, brass = (.165, .165, .095), (.105, .108, .066), (.085, .075, .05), (.40, .32, .15)
    blanket, stripe = (.27, .115, .075), (.42, .37, .27)
    # the bag: fuller at the bottom, and it hangs
    rings = [(-.62, .40, .23), (-.60, .50, .30), (-.35, .54, .34), (.0, .52, .32), (.35, .47, .27), (.52, .42, .23)]
    n, v = 20, []
    for y, rx, rz in rings:
        for i in range(n):
            a = 2 * math.pi * i / n
            c, d = math.cos(a), math.sin(a)
            q = (abs(c) ** 3.4 + abs(d) ** 3.4) ** (-1 / 3.4)
            sag = .018 * math.sin(a * 5 + y * 7)
            v.append((c * q * (rx + sag), y, max(-.20, d * q * (rz + sag))))
    f = [[k * n + i, (k + 1) * n + i, (k + 1) * n + (i + 1) % n, k * n + (i + 1) % n] for k in range(len(rings) - 1) for i in range(n)]
    s.add(v, f + [list(range(n)), [len(v) - 1 - i for i in range(n)]], olive, .12)
    # the flap, over the top and down the front of it
    prof = [(-.20, .54), (-.02, .60), (.18, .57), (.30, .42), (.355, .20), (.37, -.02)]
    for w, o, c in ((.46, .0, dark),):
        top = [(x * w * (1 - .05 * abs(k - 3)), y + o, z) for k, (z, y) in enumerate(prof) for x in (-1, -.5, 0, .5, 1)]
        g = [[k * 5 + i, (k + 1) * 5 + i, (k + 1) * 5 + i + 1, k * 5 + i + 1] for k in range(len(prof) - 1) for i in range(4)]
        s.two(top, g, c, web, .1)
    for sx in (-1, 1):  # straps and buckles; pockets; and what goes over your shoulders
        s.tube([(sx * .20, .585, .14), (sx * .20, .43, .325), (sx * .20, .18, .385), (sx * .20, -.10, .395), (sx * .20, -.30, .37)], .026, 5, web, .12)
        s.box((.085, .07, .03), (sx * .20, -.06, .405), brass, .15)
        s.box((.20, .44, .33), (sx * .575, -.28, .06), olive, .12, taper=(.8, .86))
        s.box((.215, .12, .35), (sx * .578, -.075, .06), dark, .12)
        s.tube([(sx * .17, .50, -.20), (sx * .21, .60, -.33), (sx * .25, .46, -.62), (sx * .29, .10, -.72), (sx * .31, -.25, -.52), (sx * .33, -.50, -.22)], .046, 6, web, .12)
    s.box((.44, .30, .10), (0, -.36, .37), dark, .12, taper=(.95, .8))
    s.box((.46, .09, .12), (0, -.21, .375), olive, .1)
    # the blanket
    s.tube([(-.60, .70, .02), (-.3, .705, .025), (.3, .705, .025), (.60, .70, .02)], .145, 12, blanket, .14, capc=stripe)
    for x in (-.42, .42):
        s.tube([(x - .045, .705, .025), (x + .045, .705, .025)], .149, 12, stripe, .1)
    for x in (-.22, .22):
        s.lathe([(.15, x - .02), (.158, x), (.15, x + .02)], 12, web, at=(0, .705, .025), axis="x", jitter=.1)
    return s


def band(s, path, out, wide, thick, c, edge=None, closed=True):
    # a strap along a path: out is which way is away from whoever's in it, at each point
    n = len(path)
    p, o = np.array(path, float), np.array(out, float)
    v = []
    for i in range(n):
        t = p[(i + 1) % n] - p[i - 1] if closed else p[min(i + 1, n - 1)] - p[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        q = o[i] - t * (o[i] @ t)
        q /= np.linalg.norm(q)
        w = np.cross(t, q)
        for a, b in ((-1, 0), (-1, 1), (1, 1), (1, 0)):
            v.append(p[i] + w * a * wide / 2 + q * b * thick)
    f, g = [], []
    for i in range(n if closed else n - 1):
        k = (i + 1) % n
        f += [[i * 4 + 1, i * 4 + 2, k * 4 + 2, k * 4 + 1], [i * 4 + 3, i * 4, k * 4, k * 4 + 3]]
        g += [[i * 4, i * 4 + 1, k * 4 + 1, k * 4], [i * 4 + 2, i * 4 + 3, k * 4 + 3, k * 4 + 2]]
    s.add(v, f, c, .12)
    s.add(v, g, edge or c, .12)


def smooth(pts, per=4):
    p, n, o = np.array(pts, float), len(pts), []
    for i in range(n):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % n], p[(i + 2) % n]
        for k in range(per):
            t = k / per
            o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(o)


leather, leatherdark, leatherpale, iron = (.215, .115, .055), (.120, .062, .032), (.33, .195, .10), (.30, .29, .27)


def toolbelt():
    # a framer's belt: two pouches, a loop with nothing in it yet, and nails still in the bottom of one side. Round their hips
    s = made.Shape(76)
    n, rx, rz = 44, .655, .485

    def at(a, off=0., y=0.):
        c, d = math.sin(a), -math.cos(a)  # nought's in front
        q = (abs(c) ** 2.5 + abs(d) ** 2.5) ** (-1 / 2.5)
        return np.array([c * q * (rx + off), y + .03 * math.cos(2 * a) - .02, d * q * (rz + off)])
    ring = [at(2 * math.pi * i / n) for i in range(n)]
    out = [np.array([p[0] / rx ** 2, 0, p[2] / rz ** 2]) for p in ring]
    band(s, ring, out, .17, .035, leather, leatherdark)
    for y in (-.062, .062):  # stitched along both edges
        band(s, [p + np.array([0, y, 0]) + o / np.linalg.norm(o) * .034 for p, o in zip(ring, out)], out, .012, .006, leatherpale)

    def frame(a):
        p, k = at(a, .035), at(a + .02, .035) - at(a - .02, .035)
        side = k / np.linalg.norm(k)
        side[1] = 0
        return p, side, np.cross(side, [0, 1, 0]) * -1 if np.cross(side, [0, 1, 0]) @ p < 0 else np.cross(side, [0, 1, 0])

    def block(a, y, wide, tall, deep, c, slope=1., lift=0.):
        # a pouch: narrower at the bottom of it, held to the belt at angle a
        p, side, o = frame(a)
        v = []
        for yy, w, d in ((y - tall / 2, wide * .82 / 2, deep * .8), (y + tall / 2, wide / 2, deep * slope)):
            for x, z in ((-w, 0), (w, 0), (w * .94, d), (-w * .94, d)):
                v.append(p + side * x + np.array([0, yy, 0]) + o * (z + lift))
        s.two(v, [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], c, c, .12)
        return p, side, o
    # the pouches, a big one and a small one each side, with their mouths open
    for sx in (-1, 1):
        a = sx * 1.12
        block(a, -.21, .44, .40, .19, leather)
        p, side, o = block(a, -.005, .47, .035, .205, leatherdark)
        block(a, -.27, .26, .24, .06, leatherpale, lift=.185)
        for k in (-.17, .17):
            q = p + side * k + np.array([0, -.10, 0]) + o * .197
            s.box((.03, .03, .03), q, iron, .1)
    # what's in them: a pencil, a rule, and some nails sticking up
    r = s.rng
    p, side, o = frame(1.12)
    s.tube([p + side * .13 + o * .10 + np.array([0, -.1, 0]), p + side * .15 + o * .11 + np.array([0, .16, 0])], .014, 6, (.50, .33, .05), .1)
    s.box((.05, .30, .05), p - side * .10 + o * .10 + np.array([0, .02, 0]), (.45, .36, .12), .1)
    p, side, o = frame(-1.12)
    for i in range(9):
        q = p + side * r.uniform(-.17, .17) + o * r.uniform(.05, .15)
        s.tube([q + np.array([0, -.08, 0]), q + np.array([r.uniform(-.03, .03), r.uniform(.03, .075), r.uniform(-.03, .03)])], .008, 5, iron, .15)
    # the hammer loop, on the right and round towards the back, and a sheath on the other side
    p, side, o = block(1.95, -.03, .13, .20, .03, leatherdark)
    s.tube([p + side * -.06 + o * .03 + np.array([0, -.08, 0]), p + side * -.075 + o * .11 + np.array([0, -.12, 0]), p + o * .17 + np.array([0, -.13, 0]), p + side * .075 + o * .11 + np.array([0, -.12, 0]), p + side * .06 + o * .03 + np.array([0, -.08, 0])], .014, 6, iron, .12)
    block(-1.98, -.16, .14, .36, .05, leatherdark)
    # and the buckle
    p, side, o = frame(0)
    for x, y, w, h in ((-.085, 0, .025, .21), (.085, 0, .025, .21), (0, .095, .19, .025), (0, -.095, .19, .025), (.02, 0, .15, .02)):
        s.box((w, h, .03), p + side * x + np.array([0, y, 0]) + o * .02, iron, .12)
    return s


def sling():
    # webbing off something of the army's, over one shoulder and down under the other arm, with a loop at each end to hang a thing by
    s = made.Shape(77)
    web, dark, brass = (.215, .195, .115), (.120, .108, .066), (.40, .32, .15)
    a, b = np.array([.42, 1.0]), np.array([-.60, -.35])
    d = (b - a) / np.linalg.norm(b - a)
    loop = smooth([(-.17, .13), (-.09, .31), (.1, .43), (.3, .50), (.5, .60), (.7, .68), (.9, .67), (1.1, .65), (1.3, .62), (1.5, .55), (1.68, .42), (1.76, .22),
                   (1.66, .02), (1.5, -.11), (1.3, -.21), (1.1, -.28), (.9, -.30), (.7, -.30), (.5, -.31), (.3, -.31), (.1, -.23), (-.09, -.06)], 3)
    mid = loop.mean(0)

    def to(q):  # out of the way they were stood when they were measured, and into their chest's own
        x, y = a + d * q[0]
        z = q[1]
        return np.array([-x, .993 * y + .12 * z, .12 * y - .993 * z])
    path = [to(q) for q in loop]
    out = [to(q) - to(mid) for q in loop]
    band(s, path, out, .15, .028, web, dark)
    n = len(path)

    def on(i, off=.03):
        o = out[i] / np.linalg.norm(out[i])
        t = path[(i + 1) % n] - path[i - 1]
        t /= np.linalg.norm(t)
        o = o - t * (o @ t)
        o /= np.linalg.norm(o)
        return path[i] + o * off, t, np.cross(t, o), o
    # where it's let out, in front; a pad on the shoulder; and the two loops behind
    p, t, w, o = on(15)
    for x, y, l, m in ((-.10, 0, .022, .19), (.10, 0, .022, .19), (0, .085, .22, .022), (0, -.085, .22, .022), (0, 0, .022, .17)):
        c = p + t * x + w * y + o * .012
        s.two([c + t * l / 2 * i + w * m / 2 * j + o * k for k in (0, .024) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
              [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], brass, brass, .12)
    pad = [(k % n) for k in range(-6, 7)]
    band(s, [on(k, .022)[0] for k in pad], [on(k)[3] for k in pad], .235, .035, dark, web, closed=False)
    for k in (43, 57):
        p, t, w, o = on(k, .03)
        ring = [p + o * (.075 + .085 * math.cos(q)) + t * .085 * math.sin(q) for q in np.linspace(0, 2 * math.pi, 15)]
        s.tube(ring, .018, 6, dark, .12)
        s.tube([p - w * .08, p + w * .08], .026, 6, brass, .12)
    return s


if __name__ == '__main__':
    os.makedirs(wild.props.OUT, exist_ok=True)
    for name, fn, px, tris in [('woolhat', woolhat, 256, 1500), ('hardhat', hardhat, 256, 1400), ('hockeyhelmet', hockeyhelmet, 512, 2600), ('woolhatlamp', woolhatlamp, 512, 2400), ('hardhatlamp', hardhatlamp, 512, 2300), ('hockeyhelmetlamp', hockeyhelmetlamp, 512, 3400), ('headlamp', headlamp, 256, 1100), ('hide', hide, 512, 1500), ('rucksack', rucksack, 512, 1400), ('toolbelt', toolbelt, 512, 1500), ('sling', sling, 256, 1100)]:
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        full = name if name in ('hide', 'headlamp') else 'wear_' + name
        kept = {}

        def make(fn=fn):
            s = fn()
            v = np.array(s.v)
            kept['at'] = (v.min(0) + v.max(0)) / 2
            return s
        wild.WILD[full] = (make, dict(px=px, ao=.55, sat=.92, tris=tris, fine=7., grime=.6))
        wild.one(full)
        print('AT', name, [round(float(x), 3) for x in kept['at']])
