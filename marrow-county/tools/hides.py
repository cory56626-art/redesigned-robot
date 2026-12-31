#!/usr/bin/env python3
# What people and animals are made of, for the light to catch on. Each has one picture already, and that's left alone and stays what it
# is. This works out two more to go over it: which way every bit of them faces (folds, seams, veins, fur) and how dull each bit is.
#   hides.py get            the pictures of the animals and the searcher, which have no models here, into build/coats
#   hides.py make [names]   into build/hides
#   hides.py send looked    sends up what's changed, once you've looked at it, and makes assets/hides.model.json: a skin for every picture
#                           anybody has, called by the number of the picture. src/client/Hides.luau puts them on
# NOTHING TO DO WITH BLOOD OR GORE GOES IN THESE, OR UP TO ROBLOX: that's the owner's rule. No colour's sent at all, only the purple one
# and the grey one, and nothing in either comes from what was painted on anybody as a wound.
import concurrent.futures as cf, hashlib, io, json, os, struct, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = os.environ.get('MARROW_BUILD', ROOT + '/build')
FROM, OUT, HOME = BUILD + '/people', BUILD + '/hides', ROOT + '/assets/hides'
N = 1024
# own: one of us, with nothing the matter with their skin. vein: how much it shows, 0 to 1. all: the whole of it's the one thing
YOU, GONE = dict(own=1, vein=.25), dict(vein=.8)
LOOKS = {
    **{n: GONE for n in ('fresh_denim', 'fresh_nurse', 'fresh_fisher', 'fresh_waitress', 'resident_logger', 'resident_farmer', 'resident_teacher', 'doorman', 'crusted_miller', 'crusted_pumps', 'dowser_piano', 'repeater_operator', 'bellwether_sexton', 'dowser_usher', 'stander_hunter', 'lodger_paper', 'wrack_deckhand', 'wrack_oilskin', 'arms_lodger')},
    **{n: YOU for n in ('arms_a', 'arms_b', 'arms_c', 'arms_d', 'you_a', 'you_b', 'you_c', 'you_d', 'survivor_a', 'survivor_b', 'survivor_c', 'survivor_c_bare', 'survivor_d')},
    **{'wear_' + n: dict(all='leather') for n in ('bracers', 'chaps', 'gauntlets', 'gauntlets_own', 'hidecoat_b', 'hidecoat_s', 'hideleggings', 'toecaps')},
    **{'wear_' + n: dict(all='cloth') for n in ('deputyvest', 'feltboots', 'workcoat_b', 'workcoat_s', 'wraps')},
    'bellwether_sexton': dict(vein=.5, stone=1),
    **{'wear_' + n: dict(all='rubber') for n in ('oilskin_b', 'oilskin_s', 'rubberboots', 'waders')}, 'wear_platevest': dict(all='metal'),
}
# what there's only a picture of: how much it stands up, and how dull it is. and which of the others are the same shape
COATS = {'dog_cur': (.9, .93), 'dog_hound': (.8, .93), 'dog_mastiff': (.8, .93), 'dog_shepherd': (1.0, .93), 'goat_ash': (.8, .95), 'wendigo': (1.0, .72), 'searcher_jacket': (.8, .88)}
SAME = {'goat_half': 'goat_ash', 'goat_rust': 'goat_ash'}
FINE = ('arms_a', 'arms_b', 'arms_c', 'arms_d') # your own, a foot from your eyes


def body(name): # its corners, where they are in the picture, its triangles, the picture, and which triangles are joined to which
    import numpy as np
    from PIL import Image
    b = open(f'{FROM}/{name}.glb', 'rb').read(); L = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + L]); B = b[28 + L:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); t = {5126: '<f4', 5123: '<u2', 5125: '<u4', 5121: 'u1'}[a['componentType']]; n = {'VEC3': 3, 'VEC2': 2, 'SCALAR': 1, 'VEC4': 4}[a['type']]
        return np.frombuffer(B, t, a['count'] * n, o).reshape(-1, n)
    p = j['meshes'][0]['primitives'][0]; at = p['attributes']; v, n, u, f = acc(at['POSITION']).astype(float), acc(at['NORMAL']).astype(float), acc(at['TEXCOORD_0']).astype(float), acc(p['indices']).reshape(-1, 3).astype(int)
    q = j['bufferViews'][j['images'][0]['bufferView']]; im = Image.open(io.BytesIO(B[q.get('byteOffset', 0):q.get('byteOffset', 0) + q['byteLength']])).convert('RGB').resize((N, N))
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    w = np.unique(np.round(v * 2000).astype(int), axis=0, return_inverse=True)[1].ravel(); g = w[f]; k = w.max() + 1
    c = connected_components(coo_matrix((np.ones(len(g) * 2), (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 2]])), (k, k)), directed=False)[1][g[:, 0]]
    return v, n, u, f, np.asarray(im).astype('float32') / 255, np.unique(c, return_inverse=True)[1].ravel()


def kinds(v, f, c, u, im, stone=False): # what each piece is: skin, cloth, leather, hair, eye, or the crust
    import numpy as np
    if stone: # him with the bell: he's a coat with nothing much in it, one pale head, and all the rest of it's boulders
        paint = [im[(q[:, 1] * (N - 1)).astype(int).clip(0, N - 1), (q[:, 0] * (N - 1)).astype(int).clip(0, N - 1)].mean() * 255 for q in (u[f[c == k]].mean(1) for k in range(c.max() + 1))]
        many = np.bincount(c); return ['skin' if many[k] == many.max() else 'crust' if p > 75 else 'cloth' for k, p in enumerate(paint)]
    out, head = [], None; box = [(v[f[c == k]].reshape(-1, 3).min(0), v[f[c == k]].reshape(-1, 3).max(0), (c == k).sum()) for k in range(c.max() + 1)]
    top = max(hi[1] for lo, hi, n in box if n > 300); eyes = [(lo + hi) / 2 for lo, hi, n in box if (hi - lo).max() < .13 and (hi - lo).min() > .04 and lo[1] > .8 * top and abs(lo[0] + hi[0]) < .5]
    face = lambda lo, hi, n: n > 300 and len(eyes) > 1 and all(lo[1] < e[1] - .3 and hi[1] > e[1] + .08 and lo[0] < e[0] < hi[0] and hi[2] > e[2] - .08 and lo[2] < e[2] - .2 for e in eyes[:2])
    for k, (lo, hi, n) in enumerate(box):
        q = u[f[c == k]].mean(1); col = im[(q[:, 1] * (N - 1)).astype(int).clip(0, N - 1), (q[:, 0] * (N - 1)).astype(int).clip(0, N - 1)].mean(0) * 255; size = hi - lo
        if size.max() < .13: kind = 'eye'
        elif hi[1] < .85: kind = 'leather'
        elif lo[1] > 4.85: kind = 'hair'
        elif lo[1] > 4.3 and size[0] < .95 and hi[1] > 5.4: kind = 'skin'
        elif face(lo, hi, n) or 1800 < n < 3000 and size[0] > 3 and hi[1] > .95 * top and lo[1] < 1: kind = 'skin' # and often all the rest of them, with the clothes put on over it
        elif (lo[0] > .4 or hi[0] < -.4) and hi[2] > .95 and lo[1] > 3: kind = 'skin'
        else: kind = 'cloth'
        if kind != 'eye' and 12 < col[0] - col[2] < 24 and 100 < col.mean() < 135 and abs(col[0] - col[1]) < 8: kind = 'crust'
        out.append(kind)
    return out


def flat(v, n, u, f, c): # every dot of the picture: where on the body it is, which way it faces, and which piece it's of
    import numpy as np
    P, D, C = np.zeros((N, N, 3), 'float32'), np.zeros((N, N, 3), 'float32'), np.full((N, N), -1, int); q = u * N - .5
    for i, t in enumerate(f):
        a, b, d = q[t]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), d) - 1).astype(int).clip(0, N - 1); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), d) + 1).astype(int).clip(0, N - 1); det = (b[0] - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); s = ((X - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (Y - a[1])) / det; r = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det; e = .6 / max(1, abs(det) ** .5); ok = (s > -e) & (r > -e) & (s + r < 1 + e); ok &= (C[Y, X] < 0) | ((s >= 0) & (r >= 0) & (s + r <= 1))
        s, r = s[ok][:, None], r[ok][:, None]; Y, X = Y[ok], X[ok]; P[Y, X] = v[t[0]] * (1 - s - r) + v[t[1]] * s + v[t[2]] * r; D[Y, X] = n[t[0]] * (1 - s - r) + n[t[1]] * s + n[t[2]] * r; C[Y, X] = c[i]
    from scipy import ndimage # and a little past the edge of each piece, the same as at the edge
    far, (iy, ix) = ndimage.distance_transform_edt(C < 0, return_indices=True); return P[iy, ix], D[iy, ix] / (np.linalg.norm(D[iy, ix], axis=2, keepdims=True) + 1e-9), np.where(far < 7, C[iy, ix], -1)


def noise(p, freq, seed, oct=1): # -1 to 1, the same place always the same
    import numpy as np
    out, amp, tot = 0, 1.0, 0
    for o in range(oct):
        q = p * freq * 2 ** o + seed * 13.7 + o * 5.3; i = np.floor(q).astype('int64'); w = (q - i).astype('float32'); w = w * w * (3 - 2 * w); s = 0
        for a in (0, 1):
            for b in (0, 1):
                for d in (0, 1):
                    h = (i[..., 0] + a) * 374761393 + (i[..., 1] + b) * 668265263 + (i[..., 2] + d) * 2147483647 + seed * 9176 + o * 77; h = (h ^ (h >> 13)) * 1274126177; h = ((h ^ (h >> 16)) & 0xffff).astype('float32') / 32767.5 - 1
                    s = s + h * (w[..., 0] if a else 1 - w[..., 0]) * (w[..., 1] if b else 1 - w[..., 1]) * (w[..., 2] if d else 1 - w[..., 2])
        out = out + s * amp; tot += amp; amp *= .5
    return out / tot * 1.6


def make(name):
    import numpy as np
    from PIL import Image
    from scipy import ndimage
    os.makedirs(OUT, exist_ok=True); o = {'vein': 0, **LOOKS[name]}; seed = sum(map(ord, name)); v, n, u, f, im, c = body(name); kind = [o['all']] * (c.max() + 1) if o.get('all') else kinds(v, f, c, u, im, o.get('stone')); P, D, C = flat(v, n, u, f, c)
    of = lambda k: np.isin(C, [i for i, x in enumerate(kind) if x == k]).astype('float32')
    step = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); blur = lambda x, s: ndimage.gaussian_filter(x, s); V = np.array
    skin, cloth, leather, crust, hair, eye, rubber, metal = map(of, ('skin', 'cloth', 'leather', 'crust', 'hair', 'eye', 'rubber', 'metal'))
    # what's painted on already: seams, buttons, creases, lips. The paler of two things side by side is most often the nearer. What's
    # painted red on them that isn't lips or lining is left right out of it: it's flat, and as dull as what it's on
    lum = im.mean(2); lin = im ** 2.2; red = 0 if o.get('own') or o.get('all') else step(blur(step(lin[..., 0] / (lin[..., 1] + lin[..., 2] + .012), 1.0, 1.6), 3), .05, .35)
    h, rough = np.zeros((N, N), 'float32'), np.full((N, N), .88, 'float32') # h: how far it stands out, in studs
    fine = lum - blur(lum, 5); h += np.clip(fine, -.12, .12) * (1 - red) * (.055 * cloth + .05 * skin + .10 * crust + .09 * hair + .07 * leather + .05 * rubber + .05 * metal)
    n1, n2, n3 = noise(P, 2.1, seed, 3), noise(P, 5.5, seed + 1, 3), noise(P, 14, seed + 2, 2)
    # cloth: hung, not poured on. It creases across the way it's pulled. Rubber does the same, only bigger and softer
    hung = cloth + .8 * rubber + .45 * leather
    warp = P + .12 * np.dstack([n1, noise(P, 2.3, seed + 5, 2), n2]); fold = step(1 - np.abs(noise(warp * V((1.0, 2.6, 1.0)), 1.5, seed + 3, 2)), .62, 1.0); small = step(1 - np.abs(noise(warp * V((1.6, 3.6, 1.6)), 2.6, seed + 4, 2)), .72, 1.0)
    h += hung * (.040 * fold + .014 * small + .006 * n2) + cloth * .0016 * np.sin(P[..., 1] * 210 + 1.2 * n3) * np.sin((P[..., 0] + P[..., 2]) * 210); rough = np.where(cloth > 0, .94, rough)
    # leather: grained, and polished where it's rubbed
    h += leather * .0035 * noise(P, 34, seed + 6, 2); rough = np.where(leather > 0, .66 + .14 * n2, rough); rough = np.where(rubber > 0, .40 + .12 * n2 + .06 * n3, rough); h += metal * .010 * n1; rough = np.where(metal > 0, .52 + .16 * n2, rough)
    # skin: pored, creased at the knuckles, and the veins stood up in it. Theirs is damp, and ours isn't
    line = step(1 - np.abs(noise(P * V((1, 1.6, 1)), 9, seed + 7, 2)), .80, 1.0); vein = step(1 - np.abs(noise(P + .05 * np.dstack([n2, n3, n1]), 3.6, seed + 8, 3)), .90, .985) * step(n1, -.5, .3) * skin * o['vein']
    h += skin * (.0012 * noise(P, 60, seed + 6) + .0016 * n3 - .0022 * line) + .006 * blur(vein, .9)
    rough = np.where(skin > 0, .72 + .06 * n2 if o.get('own') else .52 + .14 * n1 + .06 * n2, rough)
    rough = np.where(crust > 0, .80 + .12 * n2, rough); h += crust * (.010 * n3 + .012 * n2); rough = np.where(eye > 0, .10, rough); rough = np.where(hair > 0, .62 + .15 * n3, rough)
    # and which way that leaves it all facing
    inside = C >= 0; h = np.where(inside, h, 0); du, dv = np.gradient(P, axis=1), np.gradient(P, axis=0); su, sv = np.linalg.norm(du, axis=2), np.linalg.norm(dv, axis=2); same = np.all([C == np.roll(C, s, a) for s in (1, -1) for a in (0, 1)], axis=0) & (su < .2) & (sv < .2)
    save(name, np.where(same, np.gradient(h, axis=1) / np.clip(su, .003, None), 0), np.where(same, np.gradient(h, axis=0) / np.clip(sv, .003, None), 0), rough)
    print(name, {k: kind.count(k) for k in set(kind)}, 'dull', round(float(rough[inside].mean()), 2), flush=True)


def coat(name): # there's only its picture to go by: fur's painted a hair at a time, and the pale ones are the ones on top
    import numpy as np
    from PIL import Image
    from scipy import ndimage
    up, dull = COATS[name]; im = np.asarray(Image.open(f'{BUILD}/coats/{name}.png').convert('RGB').resize((N, N))).astype('float32') / 255; lum = im.mean(2); blur = ndimage.gaussian_filter
    h = np.clip(lum - blur(lum, 4), -.1, .1) * 9 * up + np.clip(blur(lum, 2) - blur(lum, 9), -.1, .1) * 14 * up; off = ndimage.binary_opening(np.abs(np.asarray(Image.open(f'{BUILD}/coats/{name}.png').convert('RGB')).astype(int) - ndimage.uniform_filter(np.asarray(Image.open(f'{BUILD}/coats/{name}.png').convert('RGB')).astype(float), (5, 5, 1))).max(2) < .6, iterations=2); k = np.clip(ndimage.distance_transform_edt(~off) / 10 - .5, 0, 1) # (none of it at the edge of a piece, where it meets the plain between them)
    dark = np.clip((.16 - blur(lum, 2)) / .08, 0, 1) * name.startswith('dog') # noses, claws and eyes are wet, or as good as
    save(name, np.gradient(h, axis=1) * k, np.gradient(h, axis=0) * k, dull * (1 - dark) + .42 * dark); print(name, flush=True)


def one(name): (coat if name in COATS else make)(name)


def save(name, gx, gy, rough):
    import numpy as np
    from PIL import Image
    os.makedirs(OUT, exist_ok=True); long = np.hypot(gx, gy); k = 1 / np.maximum(1, long / .75); nor = np.dstack([-gx * k, gy * k, np.ones_like(gx)]); nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    for a, s, q, m in ((nor * .5 + .5, N if name in FINE else 512, 94, 'n'), (rough, 256, 92, 'r')): Image.fromarray((np.clip(a, 0, 1) * 255).round().astype('uint8')).resize((s, s), Image.LANCZOS).save(f'{OUT}/{name}_{m}.jpg', quality=q)


def get(): # out of the game: the pictures are up there already, and this only looks at them
    import gzip, urllib.request, rbx
    from PIL import Image
    has = worn(); os.makedirs(BUILD + '/coats', exist_ok=True); tan = json.loads(open(HOME + '/like.json').read()) if os.path.exists(HOME + '/like.json') else {}
    for n in COATS:
        i = tan.get(n) or has[n][0]; b = urllib.request.urlopen(rbx.request('GET', f'/asset-delivery-api/v1/assetId/{i}')['location'], timeout=60).read()
        Image.open(io.BytesIO(gzip.decompress(b) if b[:2] == b'\x1f\x8b' else b)).convert('RGB').save(f'{BUILD}/coats/{n}.png'); print(n, i)


def worn(): return json.loads(subprocess.run(['lune', 'run', 'tools/pictures.luau'], cwd=HERE + '/..', capture_output=True, text=True, check=True, stdin=subprocess.DEVNULL).stdout)


def send():
    import rbx
    path = HOME + '/ids.json'; ids = json.load(open(path)) if os.path.exists(path) else {}; has = worn(); os.makedirs(HOME, exist_ok=True)
    def one(f):
        h = hashlib.sha256(open(f'{OUT}/{f}', 'rb').read()).hexdigest()[:16]
        if ids.get(f, {}).get('hash') == h: return
        i = rbx.upload(f'{OUT}/{f}', 'Image', 'folds and seams' if f[-5] == 'n' else 'how dull it is', 'How the light falls on clothes, in Marrow County', looked='looked' in sys.argv); ids[f] = {'hash': h, 'id': i}; open(path, 'w').write(json.dumps(dict(ids), indent=1, sort_keys=True) + '\n'); print(f, i, flush=True)
    with cf.ThreadPoolExecutor(6) as ex: list(ex.map(one, [f'{n}_{m}.jpg' for n in [*LOOKS, *COATS] for m in 'nr']))
    kids = {i: like for n in has for like in [SAME.get(n, n)] if like in LOOKS or like in COATS for i in has[n]}; url = lambda f: f"rbxassetid://{ids[f]['id']}"
    json.dump({'ClassName': 'Folder', 'Children': [{'Name': i, 'ClassName': 'SurfaceAppearance', 'Properties': {'ColorMap': f'rbxassetid://{i}', 'NormalMap': url(n + '_n.jpg'), 'RoughnessMap': url(n + '_r.jpg')}} for i, n in sorted(kids.items())]}, open(HOME + '.model.json', 'w'), indent=1)
    print(len(kids), 'pictures have one; nothing for:', *[n for n in has if SAME.get(n, n) not in LOOKS and SAME.get(n, n) not in COATS])


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] in ('get', 'send'): sys.path.insert(0, HERE); {'get': get, 'send': send}[a[0]]()
    if a[0] == 'make':
        with cf.ProcessPoolExecutor(int(os.environ.get('JOBS', 2))) as ex: list(ex.map(one, a[1:] or [*LOOKS, *COATS]))
