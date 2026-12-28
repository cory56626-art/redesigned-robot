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


def hardhat():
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


if __name__ == '__main__':
    os.makedirs(wild.props.OUT, exist_ok=True)
    for name, fn, px, tris in [('woolhat', woolhat, 256, 1500), ('hardhat', hardhat, 256, 1400), ('hockeyhelmet', hockeyhelmet, 512, 2600), ('hide', hide, 512, 1500), ('rucksack', rucksack, 512, 1400)]:
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        full = name if name == 'hide' else 'wear_' + name
        kept = {}

        def make(fn=fn):
            s = fn()
            v = np.array(s.v)
            kept['at'] = (v.min(0) + v.max(0)) / 2
            return s
        wild.WILD[full] = (make, dict(px=px, ao=.55, sat=.92, tris=tris, fine=7., grime=.6))
        wild.one(full)
        print('AT', name, [round(float(x), 3) for x in kept['at']])
