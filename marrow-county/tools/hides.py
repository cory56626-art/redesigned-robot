#!/usr/bin/env python3
# What people are made of, for the light to catch on. Each body has one picture already (assets/people); this goes over it with
# folds, tears and veins, and works out two more to go with it: which way every bit of it faces, and how wet it is.
#   hides.py make [names]   into build/hides
# Only a start: nothing in the game uses these yet, and it doesn't send anything.
import concurrent.futures as cf, hashlib, io, json, os, struct, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = os.environ.get('MARROW_BUILD', ROOT + '/build')
FROM, OUT, HOME = BUILD + '/people', BUILD + '/hides', ROOT + '/assets/hides'
N = 1024
# How far gone each is: torn and veined, 0 to 1. No blood or wounds are added here, and none may be: the owner's rule is that nothing
# to do with blood or gore goes up to Roblox, ever. Some bodies had blood painted on them long ago, so their colour picture is for
# looking at here and stays here. The other two, which way it faces and how wet it is, have nothing on them to see.
LOOKS = {
    'fresh_denim': dict(torn=.5, vein=.7), 'fresh_nurse': dict(torn=.4, vein=.7), 'fresh_fisher': dict(torn=.6, vein=.7), 'fresh_waitress': dict(torn=.5, vein=.7),
    'resident_logger': dict(torn=.8, vein=.9), 'resident_farmer': dict(torn=.8, vein=.9), 'resident_teacher': dict(torn=.7, vein=.9),
    'arms_a': dict(own=1, vein=.25), 'arms_b': dict(own=1, vein=.25), 'arms_c': dict(own=1, vein=.25), 'arms_d': dict(own=1, vein=.25),
}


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


def kinds(v, f, c, u, im): # what each piece is: skin, cloth, leather, hair, eye, or the crust
    import numpy as np
    out, head = [], None; box = [(v[f[c == k]].reshape(-1, 3).min(0), v[f[c == k]].reshape(-1, 3).max(0), (c == k).sum()) for k in range(c.max() + 1)]
    for k, (lo, hi, n) in enumerate(box):
        q = u[f[c == k]].mean(1); col = im[(q[:, 1] * (N - 1)).astype(int).clip(0, N - 1), (q[:, 0] * (N - 1)).astype(int).clip(0, N - 1)].mean(0) * 255; size = hi - lo
        if size.max() < .13: kind = 'eye'
        elif hi[1] < .85: kind = 'leather'
        elif lo[1] > 4.85: kind = 'hair'
        elif lo[1] > 4.3 and size[0] < .95 and hi[1] > 5.4: kind = 'skin'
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
    os.makedirs(OUT, exist_ok=True); o = {'torn': 0, 'gore': 0, **LOOKS[name]}; seed = sum(map(ord, name)); v, n, u, f, im, c = body(name); kind = kinds(v, f, c, u, im); P, D, C = flat(v, n, u, f, c); of = lambda *k: np.isin(C, [i for i, x in enumerate(kind) if x in k])
    step = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); blur = lambda x, s: ndimage.gaussian_filter(x, s); V = np.array
    skin, cloth, leather, crust, hair, eye = of('skin').astype('float32'), of('cloth').astype('float32'), of('leather').astype('float32'), of('crust').astype('float32'), of('hair').astype('float32'), of('eye').astype('float32')
    lin = np.clip(im, 0, 1) ** 2.2; mixed = lambda a, col, m: a * (1 - m[..., None]) + (V(col, 'float32') if not hasattr(col, 'shape') or col.ndim == 1 else col) * m[..., None]
    was = step(lin[..., 0] / (lin[..., 1] + lin[..., 2] + .012), 1.15, 2.6) * (1 - eye) * (0 if o.get('own') else 1); red = was.copy()
    lum = im.mean(2); h = np.zeros((N, N), 'float32'); rough = np.full((N, N), .85, 'float32') # h: how far it stands out, in studs
    # what's painted on already: seams, buttons, creases, lips. The paler of two things side by side is most often the nearer
    fine = lum - blur(lum, 5); h += np.clip(fine, -.12, .12) * (.055 * cloth + .05 * skin + .10 * crust + .09 * hair + .07 * leather)
    n1, n2, n3 = noise(P, 2.1, seed, 3), noise(P, 5.5, seed + 1, 3), noise(P, 14, seed + 2, 2)
    # ------------------------------------------------ cloth: hung, not poured on. It creases across the way it's pulled
    warp = P + .12 * np.dstack([n1, noise(P, 2.3, seed + 5, 2), n2]); q = warp * V((1.0, 2.6, 1.0)); fold = 1 - np.abs(noise(q, 1.5, seed + 3, 2)); fold = step(fold, .62, 1.0); small = step(1 - np.abs(noise(warp * V((1.6, 3.6, 1.6)), 2.6, seed + 4, 2)), .72, 1.0)
    h += cloth * (.030 * fold + .012 * small + .006 * n2); lin = lin * (1 - cloth * (.30 * blur(1 - fold, 1) * .5 + .10 * (1 - small)))[..., None] * (1 + .22 * cloth * fold)[..., None]
    weave = np.sin(P[..., 1] * 210 + 1.2 * n3) * np.sin((P[..., 0] + P[..., 2]) * 210); h += cloth * .0016 * weave; rough = np.where(cloth > 0, .93, rough)
    # ------------------------------------------------ skin: blotched, pored, creased at the knuckles, and the veins gone dark
    pore = noise(P, 60, seed + 6); line = step(1 - np.abs(noise(P * V((1, 1.6, 1)), 9, seed + 7, 2)), .80, 1.0); h += skin * (.0022 * pore + .004 * n3 - .0045 * line)
    branch = 1 - np.abs(noise(P + .05 * np.dstack([n2, n3, n1]), 3.6, seed + 8, 3)); vein = step(branch, .90, .985) * step(n1, -.5, .3) * skin * o['vein']
    if not o.get('own'):
        lin = lin * (1 + skin[..., None] * (.30 * n1[..., None] * V((1.0, .55, .45)) + .16 * n2[..., None])); lin = mixed(lin, lin * V((.34, .30, .42)), vein * .85); h += .006 * blur(vein, .8)
        sick = step(noise(P, 1.7, seed + 9, 2), .25, .8) * skin; lin = mixed(lin, lin * V((.62, .60, .66)), sick * .6)
    else: lin = lin * (1 + skin[..., None] * (.10 * n1[..., None] * V((1.0, .5, .4)) + .06 * pore[..., None])); h += .005 * blur(vein, 1.2); lin = mixed(lin, lin * V((.80, .84, .92)), vein * .7)
    rough = np.where(skin > 0, .60 + .10 * n2 - .10 * (P[..., 1] > 4.6), rough)
    # ------------------------------------------------ torn: where it's caught, and at the ends of it, with what's under showing through
    gore, raw = o['gore'], V((.105, .008, .006), 'float32')
    if o['torn'] or gore:
        edge = np.minimum(step(np.abs(P[..., 1] - 1.55), .6, 0) + step(np.abs(np.abs(P[..., 0]) - 1.05), .35, 0) * .8 + step(P[..., 1], .75, .35) + step(noise(P, .9, seed + 11), .2, .8) * .9, 1)
        rip = noise(P * V((1.0, .55, 1.0)), 2.7, seed + 10, 3) + .10 * n3 - .72 + .36 * o['torn'] * edge; hole = step(rip, 0, .035) * cloth; fray = step(rip, -.10, 0) * cloth * (1 - hole)
        lin = mixed(lin, lin * 1.5 + .02, fray * (.45 + .45 * step(n3, -.2, .5))); under = V((.085, .062, .050)) * (1 + .5 * n2[..., None]); wound = step(noise(P, 1.3, seed + 12), -.25, .25) * gore
        lin = mixed(lin, under * (1 - wound[..., None]) + raw * (1 + .6 * n3[..., None]) * wound[..., None], hole); h += .012 * fray - .034 * hole; rough = rough * (1 - hole) + hole * (.62 - .36 * wound)
        dark = np.clip(blur(hole, 5) - hole, 0, 1) * cloth; lin = lin * (1 - .5 * dark)[..., None]
    # ------------------------------------------------ what was painted on already is left as it was, only wetter in places
    h += .004 * blur(red, 1.2); dried = step(noise(P, 3.2, seed + 17, 2), .1, .6); rough = rough * (1 - red) + red * (.20 + .34 * dried)
    if crust.any(): rough = np.where(crust > 0, .74 + .12 * n2, rough); h += crust * (.010 * n3 + .012 * n2); lin = lin * (1 + crust * (.22 * n2 + .16 * n3))[..., None]
    rough = np.where(eye > 0, .10, rough); rough = np.where(hair > 0, .55 + .15 * n3, rough); rough = np.where(leather > 0, .58 + .2 * n2, rough)
    # ------------------------------------------------ and which way that leaves it all facing
    inside = C >= 0; h = np.where(inside, h, 0); du, dv = np.gradient(P, axis=1), np.gradient(P, axis=0); su, sv = np.linalg.norm(du, axis=2), np.linalg.norm(dv, axis=2); same = (C == np.roll(C, 1, 1)) & (C == np.roll(C, -1, 1)) & (C == np.roll(C, 1, 0)) & (C == np.roll(C, -1, 0)) & (su < .06) & (sv < .06)
    gx, gy = np.gradient(h, axis=1) / np.clip(su, .003, None), np.gradient(h, axis=0) / np.clip(sv, .003, None); gx, gy = (np.where(same, np.clip(g, -1.6, 1.6), 0) for g in (gx, gy)); nor = np.dstack([-gx, gy, np.ones_like(gx)]); nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    col = np.where(inside[..., None], np.clip(lin, 0, 1) ** (1 / 2.2), im); save = lambda a, s, q, k: Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8')).resize((s, s), Image.LANCZOS).save(f'{OUT}/{name}_{k}.jpg', quality=q)
    save(col, N, 92, 'c'); save(nor * .5 + .5, 512, 93, 'n'); save(rough, 256, 90, 'r'); print(name, {k: kind.count(k) for k in set(kind)}, 'torn', round(float((hole if o['torn'] or gore else h * 0).sum() / max(1, cloth.sum())), 3), 'red', round(float(was[inside].mean()), 3), flush=True)


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'make':
        for name in a[1:] or LOOKS: make(name)
