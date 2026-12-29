#!/usr/bin/env python3
# What grows in the county: the trees and the undergrowth, out of one picture that they all share.
#   woods.py get     the photographs (Poly Haven's, CC0), into build/photos/woods
#   woods.py draw    that one picture: strips of bark, whole boughs laid up out of real twigs, a frond, and grass
#   woods.py make    the models, into build/woods, and build/props with the picture in them for the preview
#   woods.py send    sends up what's changed, and makes assets/woods.rbxm of it all. What the kit has by the same names stays in the
#                    kit, for a device that can't keep up with these (src/client/Trees.luau)
# A tree's trunk stands exactly where it did, and the whole of it fills exactly the box it did (made.py drew them first, and is asked
# again here), so nothing that knows where a trunk is, or how high a tree falls, has to know about any of this.
import concurrent.futures as cf, hashlib, json, math, os, random, struct, subprocess, sys, types, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = os.environ.get('MARROW_BUILD', ROOT + '/build')
PH, OUT, HOME = BUILD + '/photos/woods', BUILD + '/woods', ROOT + '/assets/woods'
PHOTOS = {'fir_tree_01': ['twig_alpha', 'twig_diff', 'bark_diff', 'bark_nor_gl', 'bark_rough', 'bark_ao'], 'pine_tree_01': ['twig_alpha', 'twig_diff', 'bark_diff', 'bark_nor_gl', 'bark_rough', 'bark_ao'],
          'fern_02': ['Diffuse', 'Alpha'], 'grass_medium_02': ['dry_diff', 'Alpha'], 'shrub_04': ['Diffuse', 'Alpha']}
N = 1024
# where everything is in the picture, in its pixels: x0, y0, x1, y1. The strips of bark run the whole height of it, and go round and round
CELL = {'bark': (0, 0, 192, 1024), 'dead': (192, 0, 256, 1024), 'fir': (256, 0, 640, 512), 'pine': (640, 0, 1024, 512), 'top': (256, 512, 448, 832), 'moss': (256, 832, 448, 1024), 'frond': (448, 512, 704, 1024), 'grass': (704, 512, 1024, 832), 'leaves': (704, 832, 1024, 1024)}


def get():
    os.makedirs(PH, exist_ok=True); H = {'User-Agent': 'asset-fetch'}
    fetch = lambda u: urllib.request.urlopen(urllib.request.Request(u, headers=H), timeout=60).read()
    from PIL import Image
    def one(a):
        d = json.loads(fetch('https://api.polyhaven.com/files/' + a))
        for m in PHOTOS[a]:
            f = f'{PH}/{a}_{m}'
            if not os.path.exists(f + '.jpg'):
                q = d[m].get('2k') or d[m]['1k']; e = 'jpg' if 'jpg' in q else 'png'; open(f'{f}.{e}', 'wb').write(fetch(q[e]['url']))
                if e == 'png': Image.open(f + '.png').convert('RGB').save(f + '.jpg', quality=95)
        return a
    with cf.ThreadPoolExecutor(5) as ex: print(*ex.map(one, PHOTOS))


# ------------------------------------------------------------------ the picture
def draw():
    import numpy as np
    from PIL import Image, ImageDraw
    os.makedirs(OUT, exist_ok=True)
    def pic(n, mode='RGB'): return Image.open(f'{PH}/{n}.jpg').convert(mode)
    def sprite(a, box, col='twig_diff', al='twig_alpha', scale=1.0): # one twig, cut out, with its foot in the middle of the bottom
        c, m = pic(f'{a}_{col}').crop(box), pic(f'{a}_{al}', 'L').crop(box); x = np.asarray(m).astype(float) / 255
        # everything in the box that isn't joined to its foot is somebody else's: spread out from there through whatever's not clear
        small = np.asarray(Image.fromarray((x * 255).astype('uint8')).resize((max(1, m.width // 6), max(1, m.height // 6)), Image.BOX)) > 14; keep = np.zeros_like(small); keep[len(small) // 3:len(small) * 5 // 6, small.shape[1] * 2 // 5:small.shape[1] * 3 // 5] = 1; keep &= small
        for _ in range(400):
            g = keep.copy(); g[1:] |= keep[:-1]; g[:-1] |= keep[1:]; g[:, 1:] |= g[:, :-1]; g[:, :-1] |= g[:, 1:]; g &= small
            if (g == keep).all(): break
            keep = g
        x = x * np.asarray(Image.fromarray((keep * 255).astype('uint8')).resize(m.size, Image.NEAREST)) / 255
        im = np.dstack([np.asarray(c).astype('float32') / 255 * x[..., None], x]).astype('float32')
        s = Image.fromarray((np.clip(im, 0, 1) * 255).astype('uint8'), 'RGBA')
        return s.resize((max(1, int(s.width * scale)), max(1, int(s.height * scale))), Image.LANCZOS)
    FIR = [sprite('fir_tree_01', b) for b in ((610, 810, 1330, 1600), (1280, 900, 1970, 1700), (1310, 70, 1920, 770), (370, 70, 890, 650))]
    SPRIG = sprite('fir_tree_01', (1070, 170, 1220, 480))
    PINE = [sprite('pine_tree_01', (80, 75, 445, 885)), sprite('pine_tree_01', (1310, 700, 1945, 1050)).rotate(75, expand=True)]
    def over(base, s, foot, length, ang, k=1.0, wide=1.0): # lays a twig down: its foot there, that long, leaning so many degrees over from straight up
        f = length / s.height; t = s.resize((max(2, int(s.width * f * wide)), max(2, int(s.height * f))), Image.LANCZOS)
        pad = Image.new('RGBA', (2 * max(t.size) + 4,) * 2); m = pad.width // 2; pad.paste(t, (m - t.width // 2, m - t.height)); t = np.asarray(pad.rotate(-ang, resample=Image.BICUBIC)).astype('float32') / 255
        x, y = int(foot[0]) - m, int(foot[1]) - m; h, w = base.shape[:2]; x0, y0, x1, y1 = max(0, x), max(0, y), min(w, x + pad.width), min(h, y + pad.width)
        if x1 <= x0 or y1 <= y0: return
        q = t[y0 - y:y1 - y, x0 - x:x1 - x]; a = q[..., 3:]; b = base[y0:y1, x0:x1]; b[:] = np.concatenate([q[..., :3] * k, a], 2) + b * (1 - a)
    def stem(base, pts, r0, r1, c): # a stick, thinner as it goes
        h, w = base.shape[:2]; m = Image.new('L', (w, h)); d = ImageDraw.Draw(m); n = len(pts)
        for i in range(n - 1):
            r = r0 + (r1 - r0) * i / (n - 1); d.line([pts[i], pts[i + 1]], fill=255, width=max(1, int(r * 2))); d.ellipse([pts[i][0] - r, pts[i][1] - r, pts[i][0] + r, pts[i][1] + r], fill=255)
        a = np.asarray(m).astype('float32')[..., None] / 255; base[:] = np.concatenate([np.array(c, 'float32') * a, a], 2) + base * (1 - a)
    def bough(w, h, seed, twigs, spread, n, ang, bare=.04, small=1.0): # a whole one, seen from above, its foot at the bottom
        r = random.Random(seed); S = 2; W, H = w * S, h * S; base = np.zeros((H, W, 4), 'float32')
        line = lambda t: (W * (.5 + .035 * math.sin(t * 4 + seed)), H * (1 - .985 * t)); env = lambda t: spread * W * min(1, (t / .16) ** .7 * .75 + .25) * (1 - max(0, t - .22) / .8) ** .8
        jobs = []
        for i in range(n):
            t = bare + (.93 - bare) * (i + r.random() * .6) / n; sg = 1 if i % 2 else -1; L = max(.13 * W, env(t)) * (.8 + .4 * r.random()) * small; jobs.append((t, sg, L, sg * (ang[0] + (ang[1] - ang[0]) * t + r.uniform(-9, 9))))
        for t, sg, L, a in sorted(jobs, key=lambda j: r.random()): over(base, r.choice(twigs), line(t), L * 1.12, a, .62 + .5 * r.random(), .8 + .35 * r.random())
        stem(base, [line(t / 20) for t in range(20)], W * .012, W * .004, (.17, .13, .10))
        for i in range(n // 2): t = .1 + .85 * r.random(); over(base, r.choice(twigs), line(t), max(.14 * W, env(t) * .55), r.uniform(-32, 32), .85 + .4 * r.random())
        over(base, twigs[0], line(.86), H * .15, r.uniform(-6, 6), 1.05)
        return base.reshape(h, S, w, S, 4).mean((1, 3))
    def bark(a, w, lift=0.0, grey=0.0, cut=0): # a strip that meets itself at the sides (it does already at top and bottom)
        e = 48; q = {}
        for m in ('diff', 'nor_gl', 'rough', 'ao'):
            x = np.asarray(pic(f'{a}_bark_{m}').resize((N, N), Image.LANCZOS)).astype('float32') / 255; s = x[:, cut:cut + w + e].copy(); k = np.linspace(0, 1, e)[None, :, None]; s[:, :e] = s[:, :e] * k + s[:, w:w + e] * (1 - k); q[m] = s[:, :w]
        c = q['diff'] * (.45 + .55 * q['ao']); g = c.mean(2, keepdims=True); return (c * (1 - grey) + g * grey) * (1 + lift), q['nor_gl'], q['rough'][..., :1]
    col, alpha = np.zeros((N, N, 3), 'float32'), np.zeros((N, N, 1), 'float32'); nor = np.zeros((N, N, 3), 'float32') + (.5, .5, 1); rou = np.ones((N, N, 1), 'float32')
    def blur(f, r):
        h, w = f.shape[:2]; k = np.exp(-2 * (math.pi * r) ** 2 * (np.fft.fftfreq(h)[:, None] ** 2 + np.fft.rfftfreq(w)[None] ** 2)); return np.fft.irfft2(np.fft.rfft2(f, axes=(0, 1)) * k[..., None], s=(h, w), axes=(0, 1)).astype('float32')
    def put(cell, im, want=None): # im: colour times cover, and cover. want: what it ought to come to, on the whole, 0 to 255
        x0, y0, x1, y1 = CELL[cell]; a = np.clip(im[..., 3:], 0, 1); c = np.clip(im[..., :3] / np.maximum(a, 1e-3), 0, 1)
        if want is not None:
            lin = c ** 2.2; m = (lin * a).sum((0, 1)) / a.sum(); w = (np.array(want) / 255) ** 2.2; c = np.clip(lin * (w / m), 0, 1) ** (1 / 2.2)
        # what's clear takes the colour of what's nearest it, or there's a dark line round every needle
        f = np.dstack([c * a, a]); s = f.copy()
        for r in (2, 5, 12, 30, 80):
            b = blur(f, r); s += b * np.clip(1 - s[..., 3:] * 50, 0, 1)
        c = np.where(a > .03, c, s[..., :3] / np.maximum(s[..., 3:], 1e-5)); col[y0:y1, x0:x1] = np.clip(c, 0, 1)
        alpha[y0:y1, x0:x1] = np.clip((a - .30) / .28, 0, 1) # with an edge to it: half clear's no good to a phone
    def strip(cell, got, want):
        x0, y0, x1, y1 = CELL[cell]; c, n, r = got; lin = c ** 2.2; c = np.clip(lin * ((np.array(want) / 255) ** 2.2 / lin.mean((0, 1))), 0, 1) ** (1 / 2.2); col[y0:y1, x0:x1] = c; alpha[y0:y1, x0:x1] = 1; nor[y0:y1, x0:x1] = n; rou[y0:y1, x0:x1] = r
    strip('bark', bark('fir_tree_01', 192), (72, 66, 56)); strip('dead', bark('pine_tree_01', 64, grey=.6, cut=300), (116, 111, 102))
    W, H = 384, 512
    put('fir', bough(W, H, 1, FIR, .62, 30, (74, 40)), want=(51, 62, 41)); put('pine', bough(W, H, 5, FIR[:3] + PINE, .60, 26, (68, 34), bare=.12), want=(54, 63, 41))
    put('top', bough(192, 320, 9, FIR, .55, 20, (62, 34)), want=(53, 65, 43))
    # moss that hangs, off whatever's dead: thin wet strands, longer in the middle
    im = np.zeros((768, 768, 4), 'float32'); r = random.Random(11)
    for i in range(74):
        x = 384 + r.gauss(0, 120); o = 70 * r.random() + 90 * abs(x - 384) / 384; L = 700 * (.25 + .75 * r.random()) * math.exp(-((x - 384) / 260) ** 2); w = r.uniform(1.0, 2.6); a, b, c = r.uniform(6, 34), r.uniform(.005, .014), r.random() * 6; k = r.uniform(.6, 1.25)
        stem(im, [(x + a * math.sin(j * L / 22 * b + c) * j / 22, o + j * L / 22) for j in range(23)], w + 1.8, w * .5, (.44 * k, .46 * k, .37 * k))
        for _ in range(3): j = r.random() * .8; q = (x + a * math.sin(j * L * b + c) * j, o + j * L); stem(im, [(q[0] + (m * r.uniform(2, 7) * (1 if _ % 2 else -1)), q[1] + m * L * .045) for m in range(5)], w * .9, w * .4, (.42 * k, .44 * k, .35 * k))
    put('moss', im.reshape(192, 4, 192, 4, 4).mean((1, 3)), want=(80, 84, 68))
    # a frond, going over: two of them side by side
    im = np.zeros((1024, 512, 4), 'float32')
    for i, b in enumerate(((180, 200, 480, 2000), (630, 40, 930, 1590))): over(im, sprite('fern_02', b, 'Diffuse', 'Alpha'), (128 + 256 * i, 1020), 1000, 0, 1, 1.15)
    x = im[..., :3]; g = x.mean(2, keepdims=True); im[..., :3] = x * .55 + g * .45; put('frond', im.reshape(512, 2, 256, 2, 4).mean((1, 3)), want=(76, 68, 42))
    # grass: a good many blades out of the one root
    r = random.Random(4); im = np.zeros((640, 640, 4), 'float32'); B = [sprite('grass_medium_02', b, 'dry_diff', 'Alpha') for b in ((30, 80, 130, 2010), (290, 300, 520, 2010), (680, 460, 800, 1500), (930, 60, 1230, 1580), (1330, 380, 1460, 1840), (1650, 540, 1760, 1300), (1820, 60, 1990, 2030))]
    for i in range(95): x = r.gauss(0, 88); over(im, r.choice(B), (320 + x, 640), 640 * r.uniform(.3, .97) * math.exp(-(x / 260) ** 2), x / 9 + r.gauss(0, 9), r.uniform(.55, 1.25), .62)
    put('grass', im.reshape(320, 2, 320, 2, 4).mean((1, 3)), want=(92, 86, 57))
    # and what's left on a thicket at the end of the year
    im = np.zeros((384, 640, 4), 'float32'); L = [sprite('shrub_04', b, 'Diffuse', 'Alpha') for b in ((112, 1478, 298, 1930), (884, 822, 1096, 1290), (1244, 794, 1418, 1194), (112, 1478, 298, 1930), (272, 204, 456, 656))]
    for j in range(2):
        for i in range(13): t = i / 13; over(im, r.choice(L), (160 + 320 * j + r.uniform(-5, 5), 380 - 330 * t), 120 * r.uniform(.6, 1.1), (1 if i % 2 else -1) * r.uniform(28, 75) * (1 - .4 * t), r.uniform(.6, 1.2))
        stem(im, [(160 + 320 * j + 4 * math.sin(k), 384 - 34 * k) for k in range(11)], 4, 2, (.2, .15, .11))
    x = im[..., :3]; g = x.mean(2, keepdims=True); im[..., :3] = x * .8 + g * .2; put('leaves', im.reshape(192, 2, 320, 2, 4).mean((1, 3)), want=(92, 74, 48))
    Image.fromarray((np.dstack([col, alpha]).clip(0, 1) * 255).astype('uint8'), 'RGBA').save(OUT + '/woods_c.png'); Image.fromarray((nor.clip(0, 1) * 255).astype('uint8')).resize((512, 512), Image.LANCZOS).save(OUT + '/woods_n.jpg', quality=93)
    Image.fromarray((rou[..., 0].clip(0, 1) * 255).astype('uint8')).resize((512, 512), Image.LANCZOS).save(OUT + '/woods_r.jpg', quality=90); print('the picture:', {k: round(float(alpha[b[1]:b[3], b[0]:b[2]].mean()), 2) for k, b in CELL.items()})


# ------------------------------------------------------------------ the models
class Leafy: # triangles with a place in the picture for each corner, and a way that each corner faces
    def __init__(self): self.v, self.u, self.n, self.f = [], [], [], []

    def add(self, v, u, n, f):
        o = len(self.v); self.v += [tuple(map(float, p)) for p in v]; self.u += [tuple(map(float, p)) for p in u]; self.n += [tuple(map(float, p)) for p in n]; self.f += [tuple(i + o for i in q) for q in f]


def at(cell, u, v): # u across a piece of the picture, v up it
    x0, y0, x1, y1 = CELL[cell]; e = 1.5; return (x0 + e + (x1 - x0 - 2 * e) * u) / N, (y1 - e - (y1 - y0 - 2 * e) * v) / N


def unit(a):
    import numpy as np
    return a / (np.linalg.norm(a) + 1e-9)


def card(m, spine, side, wide, cell, u0=0.0, u1=1.0, sag=.18, heart=None, under=.45): # a bough, lying along a line and hanging off both sides of it
    import numpy as np
    n = len(spine); up = np.array([0, 1.0, 0]); v, u, top, low = [], [], [], []
    for k, p in enumerate(spine):
        t = k / (n - 1); along = unit(spine[min(k + 1, n - 1)] - spine[max(k - 1, 0)]); over = unit(np.cross(side, along)); over = over if over[1] > 0 or abs(along[1]) > .95 else -over
        for s in (-1, 0, 1):
            q = p + side * s * wide / 2 - over * abs(s) * sag * wide; v.append(q); u.append(at(cell, u0 + (u1 - u0) * (s + 1) / 2, t))
            out = unit(q - heart) if heart is not None else up; top.append(unit(over * .75 + side * s * .3 + out * .7 + up * .25)); low.append(unit(out * .8 - over * under))
    f = []
    for k in range(n - 1):
        a = k * 3
        for s in (0, 1): f += [(a + s, a + s + 1, a + s + 4), (a + s, a + s + 4, a + s + 3)]
    w = np.cross(np.array(v[1]) - v[0], np.array(v[4]) - v[0]); flip = w @ np.array(top[1]) < 0
    m.add(v, u, top, [q[::-1] for q in f] if flip else f); m.add(v, u, low, f if flip else [q[::-1] for q in f])


def grown(): # what made.py would have drawn, with each stick and each bough kept as it's asked for
    import numpy as np
    for n in ('bpy', 'mathutils', 'props'): sys.modules.setdefault(n, types.ModuleType(n))
    sys.modules['mathutils'].Matrix = sys.modules['mathutils'].Vector = object
    sys.path.insert(0, ROOT + '/assets/made'); import made
    tube, bough = made.Shape.tube, made.bough
    def tube_(self, pts, rad, sides, c, jitter=0.0, cap=True, rough=0.0, capc=None):
        o = len(self.v); tube(self, pts, rad, sides, c, jitter, cap, rough, capc); n = len(pts); self.__dict__.setdefault('sticks', []).append((np.array(self.v[o:o + n * sides]).reshape(n, sides, 3), c))
    def bough_(s, root, yaw, length, droop, width, c=made.NEEDLE, under=made.NEEDLE_DARK, teeth=4, lift=0.0, full=False):
        bough(s, root, yaw, length, droop, width, c, under, teeth, lift, full); s.__dict__.setdefault('boughs', []).append((np.asarray(root, float), yaw, length, droop, width, lift))
    made.Shape.tube, made.bough = tube_, bough_; made.fern.__globals__['bough'] = bough_
    return made.MADE


def grow(name, was):
    import numpy as np
    m, r, up = Leafy(), random.Random(name), np.array([0, 1.0, 0]); V = np.array(was.v); lo, hi = V.min(0), V.max(0); tall = hi[1]; tree = name[:4] in ('pine', 'spru'); dead = name.startswith('snag')
    # wood: the same sticks, with bark on them
    for ring, c in getattr(was, 'sticks', []):
        n, sides, _ = ring.shape; mid = ring.mean(1); big = np.linalg.norm(ring[0] - mid[0], axis=1).mean(); cell = 'dead' if dead or (tree and big < .2) else 'bark'; x0, _, x1, _ = CELL[cell]; far = 0; v, u, nn = [], [], []
        half = (sides + 1) // 2; round_ = [min(s / half, 1) if s <= half else (sides - s) / (sides - half) for s in range(sides + 1)]; wide = min(1, big * 1.1 + .12); scale = 5.33 * math.pi * big / wide * (1 if cell == 'bark' else 3); go = r.random()
        for k in range(n):
            if k: far += np.linalg.norm(mid[k] - mid[k - 1])
            for s in range(sides + 1): p = ring[k][s % sides]; v.append(p); u.append(((x0 + 1.5 + (x1 - x0 - 3) * wide * round_[s]) / N, go - far / scale)); nn.append(unit(p - mid[k]))
        W = sides + 1; f = [q for k in range(n - 1) for s in range(sides) for q in ((k * W + s, k * W + s + 1, (k + 1) * W + s + 1), (k * W + s, (k + 1) * W + s + 1, (k + 1) * W + s))]
        a, b, c_ = (np.array(v[i]) for i in f[0]); f = f if np.cross(b - a, c_ - a) @ np.array(nn[0]) > 0 else [q[::-1] for q in f]; m.add(v, u, nn, f)
    if name == 'log': # where it was sawn, or snapped
        for ring, w in ((was.sticks[0][0][0], -1), (was.sticks[0][0][-1], 1)):
            n = len(ring); mid = ring.mean(0); w = np.array([w, 0, 0.0]); v = [mid] + list(ring); f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]; f = f if np.cross(v[1] - mid, v[2] - mid) @ w > 0 else [q[::-1] for q in f]
            m.add(v, [at('dead', .5, .62)] + [at('dead', .5 + .45 * math.cos(6.283 * i / n), .62 + .03 * math.sin(6.283 * i / n)) for i in range(n)], [w] * (n + 1), f)
    if dead: # and the splinters at the top of it
        for ring in [np.array(was.v[i:i + 8]) for i in was.boxes]:
            mid = ring.mean(0)
            for q in ([0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]): p = ring[q]; w = unit(np.cross(p[1] - p[0], p[3] - p[0])); w = w if w @ (p.mean(0) - mid) > 0 else -w; f = [(0, 1, 2), (0, 2, 3)]; f = f if np.cross(p[1] - p[0], p[2] - p[0]) @ w > 0 else [z[::-1] for z in f]; m.add(p, [at('dead', a, b) for a, b in ((.1, .1), (.1, .4), (.3, .4), (.3, .1))], [w] * 4, f)
    B = getattr(was, 'boughs', [])
    def drape(p, L, w=None): # moss, hanging from there: two bits of it, crossing
        w = w or L * .7; yaw = r.random() * 3
        for a in (yaw, yaw + 1.5): side = np.array([math.cos(a), 0, math.sin(a)]); d = np.array([-side[2], 0, side[0]]); card(m, [p - up * L, p + up * .1], side, w, 'moss', sag=0, under=-.3, heart=p - d)
    if dead or (tree and name.startswith('pine')):
        thin = [q for q, c in was.sticks if np.linalg.norm(q[0] - q[0].mean(0), axis=1).mean() < .3 and len(q) > 2]
        for q in thin: p = q[1].mean(0); (drape(p, r.uniform(1.1, 2.6)) if r.random() < .42 else None)
    if tree:
        pine, foot = name.startswith('pine'), min(b[0][1] for b in B); more = []
        for i, b in enumerate(B): # and one more in between, every so often, so it's not all in rings
            if i % 4 == 1 and b[0][1] < tall * .9: more.append((b[0] + up * tall * .022, b[1] + r.uniform(.5, .9), b[2] * r.uniform(.72, .95), b[3], b[4], b[5]))
        for root, yaw, L, droop, width, lift in B + more:
            d = np.array([math.cos(yaw), 0, math.sin(yaw)]); side = np.array([-d[2], 0, d[0]]); t = (root[1] - foot) / (tall - foot); heart = np.array([root[0], root[1] - tall * .06, root[2]])
            if droop < 0: # the leader, straight up
                card(m, [root - up * 1.2 + (up + d * .02) * tall * .09 * k / 2 for k in range(3)], side, tall * .05, 'top', sag=.05, heart=heart); continue
            n = 3 if L > tall * .07 else 2; L *= 1.06; sp = [root + d * L * k / n + up * (lift * L * k / n - droop * L * (k / n) ** 2) for k in range(n + 1)]
            card(m, sp, side, L * (.74 if pine else .86) * r.uniform(.9, 1.1), 'top' if t > .8 else ('pine' if (pine and r.random() < .6) else 'fir'), sag=.2, heart=heart)
    elif name == 'fern': # long ones going right over, and young ones still standing up in the middle
        for i in range(16):
            old = i < 10; yaw = i * 6.283 / 10 + r.uniform(-.2, .2) if old else i * 6.283 / 6 + r.uniform(-.3, .3); d = np.array([math.cos(yaw), 0, math.sin(yaw)]); side = np.array([-d[2], 0, d[0]]); L = (3.0 if old else 1.7) * r.uniform(.82, 1.04); top_ = hi[1] * (r.uniform(.72, .95) if old else 1.0); n = 5 if old else 3
            sp = [d * L * k / n * (1 if old else .8) + up * (.05 + top_ * (math.sin(k / n * (2.5 if old else 1.75)) ** .8)) for k in range(n + 1)]; h = i % 2 * .5; card(m, sp, side, L * (.42 if old else .5), 'frond', h, h + .5, sag=.10, under=.2)
    elif name == 'tuft':
        for i in range(5):
            w = i * math.pi / 5 + r.uniform(-.2, .2); side = np.array([math.cos(w), 0, math.sin(w)]); d = np.array([-side[2], 0, side[0]]) * (1 if i % 2 else -1); o = d * r.uniform(0, .25); h = (hi[1] - lo[1]) * r.uniform(.8, 1.02); sp = [o - up * .06 + up * h * k / 2 + d * .32 * (k / 2) ** 2 for k in range(3)]
            card(m, sp, side * (1 if r.random() < .5 else -1), 2.5 * r.uniform(.8, 1.1), 'grass', sag=0, under=0)
    elif name == 'thicket':
        for ring, c in was.sticks:
            if len(ring) == 2: # each twig has what's left of its leaves
                a, b = ring.mean(1); d = unit(b - a); side = unit(np.cross(d, up + .01)); L = np.linalg.norm(b - a) * 1.5; h = r.randrange(2) * .5; card(m, [a, a + d * L], side, L * .8, 'leaves', h, h + .5, sag=.05, under=.1)
    # kept inside the box it always had, and out to the corners of it
    P = np.clip(np.array(m.v), lo + .02, hi - .02); m.v = [tuple(p) for p in P]; e = .012; c = at('dead', .5, .5)
    for q, s in ((lo, 1), (hi, -1)): m.add([q, q + (e * s, 0, 0), q + (0, e * s, 0), q + (0, 0, e * s)], [c] * 4, [(0, 1, 0)] * 4, [(0, 1, 2), (0, 2, 3), (0, 3, 1)])
    mid = (lo + hi) / 2; mid[1] = lo[1]; m.v = [tuple(np.array(p) - mid) for p in m.v]; return m


def glb(m, picture=None):
    import numpy as np
    v, n, u, f = np.array(m.v, '<f4'), np.array(m.n, '<f4'), np.array(m.u, '<f4'), np.array(m.f, '<u4'); B, views, acc = b'', [], []
    def view(b, target=None): nonlocal B; B += b'\0' * (-len(B) % 4); views.append({'buffer': 0, 'byteOffset': len(B), 'byteLength': len(b), **({'target': target} if target else {})}); B += b; return len(views) - 1
    for a, t in ((v, 'VEC3'), (n, 'VEC3'), (u, 'VEC2')): acc.append({'bufferView': view(a.tobytes(), 34962), 'componentType': 5126, 'count': len(a), 'type': t, **({'min': v.min(0).tolist(), 'max': v.max(0).tolist()} if a is v else {})})
    acc.append({'bufferView': view(f.ravel().tobytes(), 34963), 'componentType': 5125, 'count': f.size, 'type': 'SCALAR'}); mat = {'name': 'woods', 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': .9}}
    j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': 'tree'}], 'meshes': [{'primitives': [{'attributes': {'POSITION': 0, 'NORMAL': 1, 'TEXCOORD_0': 2}, 'indices': 3, 'material': 0}]}], 'materials': [mat], 'accessors': acc, 'bufferViews': views}
    if picture: j['images'] = [{'bufferView': view(open(picture, 'rb').read()), 'mimeType': 'image/png'}]; j['samplers'] = [{'wrapS': 10497, 'wrapT': 10497, 'minFilter': 9987, 'magFilter': 9729}]; j['textures'] = [{'source': 0, 'sampler': 0}]; mat['pbrMetallicRoughness']['baseColorTexture'] = {'index': 0}; mat['alphaMode'], mat['alphaCutoff'] = 'MASK', .5
    B += b'\0' * (-len(B) % 4); j['buffers'] = [{'byteLength': len(B)}]; h = json.dumps(j).encode(); h += b' ' * (-len(h) % 4)
    return b'glTF' + struct.pack('<II', 2, 28 + len(h) + len(B)) + struct.pack('<I', len(h)) + b'JSON' + h + struct.pack('<I', len(B)) + b'BIN\0' + B


NAMES = ['pine1', 'pine2', 'pine3', 'spruce1', 'spruce2', 'snag1', 'snag2', 'log', 'fern', 'tuft', 'thicket']


def make():
    MADE = grown(); import made
    box = made.Shape.box
    def box_(self, *a, **k): self.__dict__.setdefault('boxes', []).append(len(self.v)); box(self, *a, **k)
    made.Shape.box = box_; os.makedirs(BUILD + '/woods/preview', exist_ok=True)
    for n in NAMES:
        m = grow(n, MADE[n][0]())
        # Roblox's importer turns models half round, so they go up turned half round (the kit's do too: props.finish). Without it the trunk you
        # see is on the wrong side of the middle, a few studs from the one in Trunks.luau that's solid
        m.v, m.n = [[-p[0], p[1], -p[2]] for p in m.v], [[-p[0], p[1], -p[2]] for p in m.n]
        open(f'{OUT}/{n}.glb', 'wb').write(glb(m)); open(f'{OUT}/preview/{n}.glb', 'wb').write(glb(m, OUT + '/woods_c.png')); import numpy as np; v = np.array(m.v); print(n, len(m.f), 'triangles', v.min(0).round(2), v.max(0).round(2))


def send():
    sys.path.insert(0, HERE); import rbx, kit
    os.makedirs(HOME, exist_ok=True); path = HOME + '/ids.json'; ids = json.load(open(path)) if os.path.exists(path) else {}
    def one(f):
        h = hashlib.sha256(open(f'{OUT}/{f}', 'rb').read()).hexdigest()[:16]
        if ids.get(f, {}).get('hash') == h: return
        ids[f] = {'hash': h, 'id': rbx.upload(f'{OUT}/{f}', 'Model' if f.endswith('.glb') else 'Image', 'woods ' + f.split('.')[0], 'What grows in Marrow County')}
        open(path, 'w').write(json.dumps(dict(ids), indent=1, sort_keys=True) + '\n'); print(f, ids[f]['id'], flush=True)
    with cf.ThreadPoolExecutor(4) as ex: list(ex.map(one, [n + '.glb' for n in NAMES] + ['woods_c.png', 'woods_n.jpg', 'woods_r.jpg']))
    state, results, logs, out, err = rbx.run(kit.BAKE % ('{ ' + ', '.join(f'{{ id = {ids[n + ".glb"]["id"]}, group = "Woods", name = "{n}" }}' for n in NAMES) + ' }'), 280, want_binary=True)
    if state != 'COMPLETE' or not out: sys.exit(f'bake failed: {state} {err} {logs}')
    open(OUT + '/baked.rbxm', 'wb').write(out)
    open(OUT + '/skin.luau', 'w').write("""local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local a = require("@lune/process").args
local woods = roblox.deserializeModel(fs.readFile(a[1]))[1]:FindFirstChild("Woods")
for _, p in woods:GetChildren() do
	local s = roblox.Instance.new("SurfaceAppearance")
	s.Name, s.AlphaMode, s.ColorMap, s.NormalMap, s.RoughnessMap = "Skin", roblox.Enum.AlphaMode.Transparency, a[3], a[4], a[5]
	s.Parent = p
	print(p.Name, p.Size)
end
fs.writeFile(a[2], roblox.serializeModel({ woods }))
""")
    subprocess.run(['lune', 'run', OUT + '/skin.luau', OUT + '/baked.rbxm', ROOT + '/assets/woods.rbxm'] + [f"rbxassetid://{ids[f]['id']}" for f in ('woods_c.png', 'woods_n.jpg', 'woods_r.jpg')], check=True, stdin=subprocess.DEVNULL)


if __name__ == '__main__':
    for what in sys.argv[1:]: {'get': get, 'draw': draw, 'make': make, 'send': send}[what]()
