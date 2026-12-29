#!/usr/bin/env python3
# Everything written on anything in the county, drawn as it'd really be: chalk that skips where the wall's rough, paint that's
# been put on with a brush, signs that have stood out in the weather, notices typed on paper. One picture to each.
#   lettering.py draw   lists what's written where (tests/words.luau, from build/words.json's place) and draws it, into build/letters
#   lettering.py send   sends up what's new, and writes assets/letters/ids.json and src/shared/Lettering.luau
# Anything written that isn't in the list still shows, in the engine's own type, until this has been run for it.
import concurrent.futures as cf, hashlib, json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = os.environ.get('MARROW_BUILD', ROOT + '/build')
OUT, FONTS, HOME = BUILD + '/letters', BUILD + '/fonts', ROOT + '/assets/letters'
SS = 3 # drawn this much bigger, and brought down

# who painted what: which face it's in, and how they wrote it, if that wasn't all in capitals
FACES = {
    'TALLOW DRUG CO.': ('Yellowtail', 'Tallow Drug Co.'), 'THE BELL': ('Yellowtail', 'The Bell'), 'SUDS  COIN LAUNDRY': ('Yellowtail', 'Suds   Coin Laundry'), "PRUITT'S": ('Bevan', None),
    'HOLLIS HARDWARE': ('AlfaSlabOne', None), 'DUNMORE GAS & REPAIR': ('AlfaSlabOne', None), 'MERCANTILE': ('Rye', None), 'GANNET MARINE SUPPLY': ('Bevan', None), 'MARROW PACKING CO.': ('AlfaSlabOne', None),
    'TALLOW TELEPHONE EXCHANGE': ('OldStandardTT', None), 'ICE': ('AlfaSlabOne', None), 'Rx': ('Bevan', None), 'DUNMORE': ('AlfaSlabOne', None), 'BAIT  ·  ICE  ·  WORMS': ('AlfaSlabOne', None),
    'NAILS\nBY THE POUND': ('Rye', None), 'CURB SERVICE': ('Yellowtail', 'Curb Service'), 'HARLAN': ('AlfaSlabOne', None),
}
PLAIN = {'serif': 'Bitter', 'road': 'Overpass', 'typed': 'SpecialElite', 'tall': 'Oswald', 'stick': 'AlfaSlabOne'}


def noise(r, h, w, cell, octaves=3, ratio=1.0): # 0 to 1, lumps about `cell` across; ratio: how much longer than they're high
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for o in range(octaves):
        ch, cw = max(1.0, cell / 2 ** o), max(1.0, cell * ratio / 2 ** o)
        g = r.random((int(h / ch) + 3, int(w / cw) + 3)).astype('float32')
        big = np.asarray(Image.fromarray(g).resize((int(g.shape[1] * cw) + 1, int(g.shape[0] * ch) + 1), Image.BICUBIC))
        oy, ox = int(r.random() * ch), int(r.random() * cw)
        out += amp * big[oy:oy + h, ox:ox + w]; tot += amp; amp *= .55
    out /= tot; lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / (hi - lo + 1e-6), 0, 1)


def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def soft(a, px): return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(px))).astype('float32') / 255


_glyphs = None
def glyphs():
    global _glyphs
    if _glyphs is None:
        from HersheyFonts import HersheyFonts
        f = HersheyFonts(); f.load_default_font('futural'); _glyphs = {}
        for c in map(chr, range(32, 127)):
            st = [[(float(x), float(y)) for x, y in s] for s in f.strokes_for_text(c)]; _glyphs[c] = st
    return _glyphs


# Written by hand, one stroke at a time: no two letters quite alike, none of them quite on the line. Gives strokes in px
def scribe(text, W, H, R, loose=1.0):
    G = glyphs(); lines = text.split('\n'); rows = []
    # how it falls out at a letter height of 1. Hershey capitals are 21 high, and go down the way
    for t in lines:
        x, row = 0.0, []
        for c in t:
            c = {'·': '.', '’': "'"}.get(c, c); st = G.get(c, [])
            if not st: x += .42 + R.random() * .1; continue
            xs = [p[0] for s in st for p in s]; x0, wide = min(xs), (max(xs) - min(xs)) / 21
            k, lean, up, sq = 1 + R.gauss(0, .055) * loose, R.gauss(.05, .05) * loose, R.gauss(0, .035) * loose, 1 + R.gauss(0, .06) * loose
            for s in st:
                row.append([(x + ((px - x0) / 21 * sq + lean * (py_ := (py / 21))) * k, py_ * k + up) for px, py in s])
            x += wide * k * sq + .24 + R.gauss(0, .035) * loose
        rows.append((row, x - .24))
    ys = [p[1] for r, _ in rows for s in r for p in s]; lo, hi = min(ys), max(ys)
    lead = 1.42; wide = max(w for _, w in rows); high = (hi - lo) + lead * (len(rows) - 1)
    size = min(W / wide, H / high); size *= .98
    out = []; y0 = (H - high * size) / 2
    for i, (row, w) in enumerate(rows):
        slope = R.gauss(0, .012) * loose; off = (W - w * size) / 2 + R.gauss(0, .1) * size * loose * (len(rows) > 1)
        for s in row: out.append([(off + x * size, y0 + (y - lo + i * lead) * size + slope * x * size) for x, y in s])
    return out, size


def smooth(s, R, shake): # corners rounded off the way a hand does, and a tremble in it
    if len(s) < 2: return s
    p = []; n = len(s)
    for i in range(n - 1):
        a, b, c, d = np.array(s[max(0, i - 1)]), np.array(s[i]), np.array(s[i + 1]), np.array(s[min(n - 1, i + 2)])
        m = max(2, int(np.hypot(*(c - b)) / 2.5))
        for t in np.linspace(0, 1, m, endpoint=False):
            cr = .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t ** 3); p.append(cr * .55 + (b + (c - b) * t) * .45)
    p.append(np.array(s[-1], float)); f1, f2 = R.random() * 6, R.random() * 6
    return [(x + shake * math.sin(i * .11 + f1), y + shake * math.sin(i * .083 + f2)) for i, (x, y) in enumerate(p)]


def strokes(text, W, H, R, thick, loose=1.0, ends=False, rot=0, most=1e9): # -> how much chalk or paint, 0 to 1, and the letter height
    c, s_ = abs(math.cos(math.radians(rot))), abs(math.sin(math.radians(rot))); fit = min(1, W / (W * c + H * s_), H / (H * c + W * s_)) * .9; w, h = W * fit, H * fit
    lines, size = scribe(text, w, h, R, loose); lines = [[(x + (W - w) / 2, y + (H - h) / 2) for x, y in s] for s in lines]; t = min(most, max(2.0, thick * size)); m = Image.new('F', (int(W), int(H)), 0); d = ImageDraw.Draw(m); tips = []
    for s in lines:
        p = smooth(s, R, size * .012 * loose); press = .82 + R.random() * .18; f = R.random() * 6
        for i, (x, y) in enumerate(p):
            u = i / max(1, len(p) - 1); w = t * (.86 + .14 * math.sin(i * .05 + f)) * (1 - (.35 * u * u if ends else .12 * u)); v = press * (1 - .22 * u)
            d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=v)
        tips.append(p[-1])
    return np.asarray(m).copy(), size, t, tips


def turned(img, rot): return img.rotate(-rot, Image.BICUBIC, expand=False) if rot else img


def picture(rgb, a): return Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255).astype('uint8'), 'RGBA')


def chalk(x, w, h, R, r):
    col = np.array(x.get('col') or [.87, .855, .80]); size, pos = x['size'], x['pos']; W, H = int(w * size[0] * .97), int(h * size[1] * .97)
    m, s, t, _ = strokes(x['text'], W, H, R, .15, 1.25, False, x['rot'], .13 * w / x['w'])
    grain, tooth = noise(r, H, W, 2.2 * SS, 2), noise(r, H, W, 5 * SS, 2, 5) # what it's written on: fine, and the way the boards run
    edge = soft(m, t * .16); rough = grain * .62 + tooth * .5
    a = step(.0, .3, edge - rough * .62) * (.62 + .38 * noise(r, H, W, 40 * SS, 2))
    a = np.maximum(a * .93, soft(m, t * .9) * .10) # and the dust round it
    full = np.zeros((h, w)); y0, x0 = int((pos[1] + size[1] * .015) * h), int((pos[0] + size[0] * .015) * w); a = a[:h - y0, :w - x0]; full[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
    return picture(np.ones((h, w, 3)) * col, full)


def brush(x, w, h, R, r): # house paint, and whatever brush there was
    col = np.array(x.get('col') or [.80, .785, .72]); size, pos = x['size'], x['pos']; W, H = int(w * size[0] * .95), int(h * size[1] * .9)
    m, s, t, tips = strokes(x['text'], W, H, R, .175, .9, True, x['rot'], .2 * w / x['w'])
    img = Image.fromarray(m); d = ImageDraw.Draw(img)
    for px, py in tips: # it ran
        if R.random() < .3:
            n, q = R.uniform(.15, .75) * s, t * R.uniform(.10, .17)
            d.line([(px, py), (px, py + n)], fill=.95, width=max(2, int(q))); d.ellipse([px - q * .8, py + n - q, px + q * .8, py + n + q], fill=1.0)
    m = np.asarray(img); streak = noise(r, H, W, 1.6 * SS, 2, 9); grain = noise(r, H, W, 2.5 * SS, 2)
    a = step(.18, .5, soft(m, t * .05) - .42 * streak * (1 - .5 * grain) - .12 * grain) * .96
    shade = 1 - .13 * streak - .10 * noise(r, H, W, 60 * SS, 2)
    full, rgb = np.zeros((h, w)), np.ones((h, w, 3)) * col; y0, x0 = int(pos[1] * h), int(pos[0] * w); a = a[:h - y0, :w - x0]
    full[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a; rgb[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] *= shade[:a.shape[0], :a.shape[1], None]
    return picture(rgb, full)


def lettered(text, face, W, H, even=False): # set in type, each line as big as it'll go: how much of each px is letter
    f = f'{FONTS}/{face}.ttf'; lines = [l for l in text.split('\n')]; script = face == 'Yellowtail'; at100 = ImageFont.truetype(f, 200); bb = at100.getbbox('H'); per = (bb[3] - bb[1]) / 200
    word = [l.replace('<', '').replace('>', '').strip() for l in lines]; arrow = [1.5 if '<' in l or '>' in l else 0 for l in lines]
    long = [at100.getlength(w or ' ') / 200 / per + a for w, a in zip(word, arrow)] # how long, in capitals' heights
    low = max(0, max(at100.getbbox(w or 'H')[3] for w in word) - bb[3]) / 200 / per if script else 0
    top = lambda c: [min(W / n, c) for n in long]
    lo, hi = 1.0, H
    for _ in range(30): # how high the tallest of them can be
        c = (lo + hi) / 2; q = top(c); q = [min(q)] * len(q) if even else q; lo, hi = (c, hi) if sum(q) + .42 * (sum(q) / len(q)) * (len(q) - 1) + low * q[-1] <= H else (lo, c)
    q = top(lo); q = [min(v, (1 if even else 2.1) * min(q)) for v in q]; gap = .42 * sum(q) / len(q)
    im = Image.new('L', (int(W), int(H)), 0); d = ImageDraw.Draw(im); y = (H - sum(q) - gap * (len(q) - 1) - low * q[-1]) / 2
    for l, w, cap, a, n in zip(lines, word, q, arrow, long):
        t = ImageFont.truetype(f, max(4, int(cap / per))); x = (W - n * cap) / 2
        if '<' in l: pointer(d, x + cap * .55, y + cap / 2, cap, -1); x += a * cap
        d.text((x, y - t.getbbox('H')[1]), w, font=t, fill=255)
        if '>' in l: pointer(d, x + (n - .55) * cap, y + cap / 2, cap, 1)
        y += cap + gap
    return np.asarray(im).astype('float32') / 255, min(q)


def pointer(d, x, y, c, way): # an arrow as they're painted on roads' signs
    q = c * .11; d.rectangle([x - c * .52, y - q, x + c * .5, y + q] if way > 0 else [x - c * .5, y - q, x + c * .52, y + q], fill=255)
    tip = x + way * c * .58; d.polygon([(tip, y), (tip - way * c * .5, y - c * .42), (tip - way * c * .32, y), (tip - way * c * .5, y + c * .42)], fill=255)


def warp(a, r, px, cell): # nobody's hand's as straight as type
    h, w = a.shape; dx, dy = (noise(r, h, w, cell, 2) - .5) * px * 2, (noise(r, h, w, cell, 2) - .5) * px * 2
    yy, xx = np.mgrid[0:h, 0:w]; return a[np.clip((yy + dy).astype(int), 0, h - 1), np.clip((xx + dx).astype(int), 0, w - 1)]


def painted(x, w, h, R, r):
    kind, size, pos = x['kind'], x['size'], x['pos']; ink = np.array(x['col']); face, said = FACES.get(x['text'], (PLAIN[kind], None)); text = said or x['text']
    W, H = int(w * size[0]), int(h * size[1]); m = np.zeros((h, w), 'float32')
    if face == 'Yellowtail': H, pos = int(h * .84), [pos[0], .09]
    if kind == 'road' and x['bg']: b = min(w, h) * .15; W, H, pos = int(w - 2 * b), int(h - 2 * b), [b / w, b / h] # inside the line
    a, cap = lettered(text, face, W, H); y0, x0 = int(pos[1] * h), int(pos[0] * w); a = a[:h - y0, :w - x0]
    m[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a; m = warp(m, r, cap * .018, cap * .5)
    age, speck, big = noise(r, h, w, 46 * SS, 3), noise(r, h, w, 3 * SS, 3), noise(r, h, w, 150 * SS, 2); grain = noise(r, h, w, 1.5 * SS, 2, 14)
    # paint goes first where it's oldest, and in flakes
    gone = step(.70, .80, age * .55 + speck * .33 + grain * .17) if x['bg'] else step(.74, .86, age * .5 + speck * .35 + grain * .2)
    body = m * (1 - gone * .92) * (.90 + .10 * grain)
    if not x['bg']:
        return picture(np.ones((h, w, 3)) * ink * (1 - .18 * big[..., None]), body * .95)
    back = np.array(x['back']); iron = kind == 'road' or x.get('iron'); rgb = np.ones((h, w, 3)) * back * (1.04 - .2 * big - .07 * grain)[..., None]
    yy, xx = np.mgrid[0:h, 0:w]; rim = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / SS
    if kind == 'road': # a line round it
        b = min(w, h) / SS; line = step(b * .05, b * .05 + 1.2, rim) * (1 - step(b * .085, b * .085 + 1.2, rim)); rgb += (ink * .92 - rgb) * (line * (1 - gone * .9))[..., None]
    rgb += (ink - rgb) * body[..., None]
    # down to the wood, or the iron, in places and all round the edge
    chip = step(.74, .80, age * .42 + speck * .40 + noise(r, h, w, 14 * SS, 2) * .18 + .36 * np.exp(-rim / 3.2) - .02); bare = np.array([.30, .17, .10]) if iron else np.array([.34, .295, .24])
    rgb += (bare * (.7 + .5 * grain[..., None]) - rgb) * (chip * .93)[..., None]
    # what's run down it: rust from the bolts, dirt from the top
    run = np.zeros((h, w)); inset = min(w * .06, h * .16)
    for bx in (inset, w - inset) if w > h * .6 else (w / 2,):
        for by in (inset, h - inset) if h / SS > 60 else (h / 2 if w > h * 3 else inset,):
            q = np.hypot(xx - bx, yy - by) / SS; rgb += (np.array([.16, .13, .11]) - rgb) * (1 - step(2.2, 3.4, q))[..., None]
            for _ in range(3):
                ox, wd, ln = bx + R.gauss(0, 2.2) * SS, R.uniform(1.2, 3) * SS, R.uniform(.25, .8) * h; run = np.maximum(run, np.exp(-((xx - ox) / wd) ** 2) * step(by, by + 3 * SS, yy) * np.clip(1 - (yy - by) / ln, 0, 1) * R.uniform(.4, .8))
    rgb += (np.array([.27, .15, .085]) - rgb) * (run * .62)[..., None]
    drip = noise(r, 1, w, 7 * SS, 3)[0][None, :] * np.clip(1 - yy / h * 1.3, 0, 1); rgb *= (1 - .26 * step(.35, .95, drip) - .22 * np.exp(-rim / 7))[..., None]
    if x['text'] in ('QUIET  PLEASE', 'EVERY\nNIGHT'): # letters hung on rails
        n = 4; rgb *= (1 - .3 * np.exp(-((((yy / h * n) % 1) - .5) * h / n / SS / 1.3) ** 2) * (1 - body))[..., None]
    return picture(rgb, np.ones((h, w)))


def typed(x, w, h, R, r): # a sheet of paper, up there a good while
    ink, back = np.array(x['col']), np.array(x['back']); yy, xx = np.mgrid[0:h, 0:w]; rim = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / SS
    ragged = noise(r, h, w, 9 * SS, 3); a = step(1.2, 2.2, rim - ragged * 3.2)
    for _ in range(R.randint(1, 2)): # a corner's gone
        cx, cy, n = R.choice([0, w]), R.choice([0, h]), R.uniform(.12, .3) * min(w, h); a = a * step(n - 2 * SS, n + 1 * SS, np.abs(xx - cx) * R.uniform(.7, 1.3) + np.abs(yy - cy) + (ragged - .5) * 9 * SS)
    big, fine = noise(r, h, w, 60 * SS, 3), noise(r, h, w, 1.4 * SS, 2); rgb = np.ones((h, w, 3)) * back * (1.06 - .13 * big - .05 * fine)[..., None]
    damp = step(.62, .66, noise(r, h, w, 90 * SS, 2)); ring = np.exp(-((noise(r, h, w, 80 * SS, 2) - .6) / .02) ** 2); rgb *= 1 - (damp * .10 + ring * .16)[..., None] * np.array([.6, .9, 1.4])
    for f, along in ((R.uniform(.44, .56) * h, yy + (xx - w / 2) * R.gauss(0, .01)), (R.uniform(.44, .56) * w, xx + (yy - h / 2) * R.gauss(0, .01))): # it's been folded
        q = (along - f) / SS; rgb *= (1 - .16 * np.exp(-((q + .6) / 1.1) ** 2) + .10 * np.exp(-((q - 1) / 1.2) ** 2))[..., None]
    W, H = int(w * .84), int(h * .74); t, cap = lettered(x['text'], 'SpecialElite', W, H, True); m = np.zeros((h, w), 'float32'); y0, x0 = (h - H) // 2, (w - W) // 2; m[y0:y0 + H, x0:x0 + W] = t
    m = m * (.72 + .28 * noise(r, h, w, 5 * SS, 2)) * (1 - .5 * damp * big); rgb += (ink * .9 - rgb) * (m * .93)[..., None]
    for tx in ((w * .5,) if w < h * 1.4 else (w * .08, w * .92)):
        q = np.hypot(xx - tx, yy - 6 * SS - h * .02) / SS; rgb += (np.array([.24, .15, .10]) - rgb) * (1 - step(1.6, 2.6, q))[..., None]; a = np.maximum(a, 1 - step(1.6, 2.6, q))
    return picture(rgb * (1 - .16 * np.exp(-rim / 5))[..., None], a)


def draw(x):
    seed = int(hashlib.sha256(x['key'].encode()).hexdigest()[:12], 16); R, r = random.Random(seed), np.random.default_rng(seed)
    px = min(96, 1000 / max(x['w'], x['h'])) if x['kind'] in ('serif', 'road', 'tall') else min(110, 640 / max(x['w'], x['h'])); w, h = max(32, round(x['w'] * px)), max(32, round(x['h'] * px))
    f = {'chalk': chalk, 'brush': brush, 'typed': typed}.get(x['kind'], painted); im = turned(f(x, w * SS, h * SS, R, r), x['rot'])
    # what's clear keeps the colour it's beside, or there's a dark line round everything
    im = im.resize((w, h), Image.LANCZOS); p = f"{OUT}/{x['id']}.png"; im.save(p, optimize=True); return p


def every():
    done = {}
    for x in json.load(open(BUILD + '/words.json')):
        done.setdefault(x['key'], {**x, 'id': hashlib.sha256((x['key'] + '5').encode()).hexdigest()[:14]})
    return done


if __name__ == '__main__':
    if sys.argv[1] == 'draw':
        os.makedirs(OUT, exist_ok=True); all_ = every(); only = sys.argv[2] if len(sys.argv) > 2 else ''
        with cf.ProcessPoolExecutor(3) as ex: print(len(list(ex.map(draw, [x for x in all_.values() if only in x['text']]))), 'drawn')
        json.dump({k: x['id'] for k, x in all_.items()}, open(OUT + '/list.json', 'w'))
    elif sys.argv[1] == 'send':
        sys.path.insert(0, HERE); import rbx
        os.makedirs(HOME, exist_ok=True); path = HOME + '/ids.json'; ids = json.load(open(path)) if os.path.exists(path) else {}; all_ = every()
        def one(x):
            h = hashlib.sha256(open(f"{OUT}/{x['id']}.png", 'rb').read()).hexdigest()[:14]
            if ids.get(x['key'], {}).get('hash') != h:
                ids[x['key']] = {'hash': h, 'id': rbx.upload(f"{OUT}/{x['id']}.png", 'Image', 'writing ' + x['id'], 'Something written on something in Marrow County')}; open(path, 'w').write(json.dumps(dict(ids), indent=1, sort_keys=True) + '\n')
        with cf.ThreadPoolExecutor(8) as ex: list(ex.map(one, all_.values()))
        ids = {k: ids[k] for k in sorted(all_)}; open(path, 'w').write(json.dumps(ids, indent=1, sort_keys=True) + '\n')
        with open(ROOT + '/src/shared/Lettering.luau', 'w') as f:
            f.write('-- Written by tools/lettering.py: the picture of everything written on anything, by what it says, how, and how big (Build.words)\nreturn {\n' + ''.join(f'\t[{json.dumps(k, ensure_ascii=False)}] = "{v["id"]}",\n' for k, v in ids.items()) + '} :: { [string]: string }\n')
        print(len(ids), 'pieces of writing')
