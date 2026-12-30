#!/usr/bin/env python3
# What the county's made of. assets/surfaces/surfaces.json says which photograph (ambientCG's, CC0) goes on which of the engine's
# materials; this fetches them, makes them ours, sends them up, and writes the MaterialVariants the place is built with.
#   surfaces.py get [DIR]    the photographs, into build/photos
#   surfaces.py make         what's sent up, into build/surfaces, and the same for the preview, into build/skins/w
#   surfaces.py send         sends up whatever's changed, and writes ids.json, full.model.json and small.model.json beside it, and
#                            src/shared/Skins.luau
#   surfaces.py send looked  the same, once you've looked: rust's the red that blood is, and rbx.py stops it
# The colour's kept middling and most of its own tint's taken out, so a wall's still whatever colour its part is.
# "rough" is how dull it is on the whole, 0 to 1, and it matters most on the best screens, where the engine puts the sky in anything with
# a sheen: tarmac at 0.5 is a plastic tray. A photograph's own idea of it is only good for which bits are duller than which. Dry and out
# of doors is 0.8 and up. "steep" is the most the bumps lean, in degrees: past 35 or so they glitter.
# "wet" is one of the others when it's been raining: its own colour, and bumps and a shine of its own, with water lying in the lowest part of
# it ("pools", how much of it; "by", another photograph that says where; "still", how dull that is: under 0.2 it's ice). Only big screens have them; the game darkens the ground itself.
# "flat" ones have no photograph: they're only for how much a thing shines. The engine's SmoothPlastic, which everything that isn't told
# otherwise is made of (every prop there is, and everybody), shines like a toy.
import concurrent.futures as cf, hashlib, json, os, subprocess, sys, zipfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = os.environ.get('MARROW_BUILD', ROOT + '/build')
HOME = ROOT + '/assets/surfaces'; LIST = ROOT + '/src/shared/Skins.luau'; ALL = json.load(open(HOME + '/surfaces.json')); ALL = {n: {**ALL[s['wet']], **s, 'part': True, 'dry': ALL[s['wet']]} if 'wet' in s else s for n, s in ALL.items()}; PHOTOS, OUT, SKINS = BUILD + '/photos', BUILD + '/surfaces', BUILD + '/skins'
MAPS = {'c': 'Color', 'n': 'NormalGL', 'r': 'Roughness', 'a': 'AmbientOcclusion', 'h': 'Displacement'}
SMALL = 512 # for a phone


def key(s): # two that'd come out the same are the one picture
    if 'flat' in s: return f"flat_{s['size']}_{s['flat'] * 100:.0f}"
    return '_'.join([s['photo'].lower(), str(s['size']), f"{s['tint'] * 100:.0f}", f"{s['mean'] * 100:.0f}"] + [k for k in ('calm', 'plain', 'turn') if s.get(k)] + ([f"{s['rough'] * 100:.0f}", str(s['steep'])] if 'rough' in s else []) + ([f"wet{s['pools'] * 100:.0f}_{s['still'] * 100:.0f}"] if 'wet' in s else []))


def name(s, m): # and what the picture's called
    return f"{key(s['dry'] if 'wet' in s and m == 'c' else s)}_{m}.jpg"


def sizes(s): # each comes in the size it's meant to be, and a smaller one
    return [s] + ([{**s, 'size': SMALL}] if s['size'] > SMALL and 'wet' not in s else [])


def get():
    os.makedirs(PHOTOS, exist_ok=True)
    def one(p):
        z = f'{PHOTOS}/{p}.zip'
        if not os.path.exists(z):
            subprocess.run(['curl', '-sSfL', '-m', '120', '-o', z, f'https://ambientcg.com/get?file={p}_1K-JPG.zip'], check=True)
        with zipfile.ZipFile(z) as f:
            for m in MAPS.values():
                n = f'{p}_1K-JPG_{m}.jpg'
                if n in f.namelist():
                    open(f'{PHOTOS}/{n}', 'wb').write(f.read(n))
        return p
    with cf.ThreadPoolExecutor(6) as ex:
        print(*ex.map(one, sorted({s[k] for s in ALL.values() for k in ('photo', 'by') if k in s})))


def make():
    import numpy as np
    from PIL import Image, ImageFilter
    os.makedirs(OUT, exist_ok=True); os.makedirs(SKINS + '/w', exist_ok=True)
    lin = lambda a: np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)
    srgb = lambda a: np.where(a <= .0031308, a * 12.92, 1.055 * np.clip(a, 0, None) ** (1 / 2.4) - .055)
    done = {}
    for s in [z for s in ALL.values() for z in sizes(s)]:
        k, n = key(s), s['size']
        if 'flat' in s and k not in done:
            for m, c in (('c', (255, 255, 255)), ('n', (128, 128, 255)), ('r', (round(s['flat'] * 255),) * 3)): Image.new('RGB', (n, n), c).save(f'{OUT}/{k}_{m}.jpg', quality=100, subsampling=0)
            done[k] = 1
        if k not in done:
            def load(m, mode='RGB'):
                p = f"{PHOTOS}/{s['photo']}_1K-JPG_{MAPS[m]}.jpg"
                return Image.open(p).convert(mode).resize((n, n), Image.LANCZOS) if os.path.exists(p) else None
            a = lin(np.asarray(load('c')).astype(float) / 255); L = (a * [.2126, .7152, .0722]).sum(2, keepdims=True); a = L + (a - L) * s['tint']
            if s.get('plain'): # paint's whatever colour the part is, so what's blue in it is made grey, and the rust left as it is
                blue = np.clip((a[..., 2:] - a[..., :1]) / (L + 1e-4) * 6 + .5, 0, 1); a = a * (1 - blue) + L * blue
            if s.get('calm'): # what's dark in it isn't so dark
                a = a * np.clip(L / np.median(L), .02, 1) ** (s['calm'] - 1)
            # the shade in the cracks goes in with the colour, so there's depth to it even where a phone leaves the bumps out
            ao, h, w = load('a', 'L'), load('h', 'L'), np.ones((n, n, 1))
            if ao: w = w * (np.asarray(ao).astype(float) / 255)[..., None] ** 1.6
            if h:
                d = np.asarray(h).astype(float) / 255; lo, mid = np.percentile(d, 2), np.percentile(d, 60)
                w = w * (.55 + .45 * np.clip((d - lo) / (mid - lo + 1e-3), 0, 1))[..., None]
            a = a * w; cast = a.reshape(-1, 3).mean(0) / a.mean(); a = a / cast ** (1 - s.get('cast', .25))
            for _ in range(8): a = np.clip(a * s['mean'] / a.mean(), 0, 1) # as bright, on the whole, as what it's instead of
            col, nor, rou = Image.fromarray((np.clip(srgb(a), 0, 1) * 255).astype('uint8')), load('n'), load('r', 'L') or Image.new('L', (n, n), 225)
            if 'rough' in s:
                q = np.asarray(rou).astype(float) / 255; q = np.clip(s['rough'] + (q - q.mean()) * min(1, .10 / (q.std() + 1e-3)), .05, 1); rou = Image.fromarray((np.clip(q + s['rough'] - q.mean(), .05, 1) * 255).astype('uint8'))
                q = np.asarray(nor).astype(float) / 127.5 - 1; z = np.clip(q[..., 2:], .08, 1); lean = q[..., :2] / z; most = np.percentile(np.hypot(lean[..., 0], lean[..., 1]), 95)
                lean = lean * np.tan(np.radians(s['steep'])) / (most + 1e-6); long = np.hypot(lean[..., 0], lean[..., 1])[..., None]; lean = lean / np.maximum(1, long / np.tan(np.radians(s['steep'] * 1.25)))
                if 'wet' in s: # where it lies: flat, and it shines
                    p = Image.open(f"{PHOTOS}/{s['by']}_1K-JPG_Roughness.jpg").convert('L').resize((n, n), Image.LANCZOS) if 'by' in s else h
                    p = Image.fromarray(np.tile(np.asarray(p), (3, 3))).filter(ImageFilter.GaussianBlur(n / 90)).crop((n, n, 2 * n, 2 * n)) # (it still has to join up with itself)
                    d = np.asarray(p).astype(float); at = np.percentile(d, s['pools'] * 100); soft = d.std() * .8
                    pool = np.clip((at + soft - d) / (2 * soft), 0, 1); pool = (pool * pool * (3 - 2 * pool))[..., None]
                    lean = lean * (1 - .94 * pool) * .8; q = np.asarray(rou).astype(float) / 255; rou = Image.fromarray(((q * (1 - pool[..., 0]) + s['still'] * pool[..., 0]) * 255).astype('uint8'))
                q = np.dstack([lean, np.ones(lean.shape[:2])]); q /= np.sqrt((q ** 2).sum(2, keepdims=True)); nor = Image.fromarray((np.clip(q * .5 + .5, 0, 1) * 255).round().astype('uint8'))
            if s.get('turn'): # a quarter round, for whatever stands up: the grain runs across a thing, whichever way it's long
                col, rou = col.rotate(90), rou.rotate(90); r, g, b = nor.rotate(90).split(); nor = Image.merge('RGB', (g.point(lambda v: 255 - v), r, b))
            if 'wet' not in s: col.save(f'{OUT}/{k}_c.jpg', quality=93)
            nor.save(f'{OUT}/{k}_n.jpg', quality=95); rou.save(f'{OUT}/{k}_r.jpg', quality=90)
            done[k] = a.mean()
    man = {}
    for n, s in ALL.items():
        for who in ([n] if s.get('part') else [s['base'], 'g.' + s['base']] if s.get('ground') else [s['base']]):
            if 'wet' in s: who = 'g.' + who if s.get('ground') else who
            man[who] = [s['tile'], s['mean']]
            for m in 'cnr':
                p = f"{SKINS}/w/{who.replace('g.', 'g_')}_{m}.jpg"
                if os.path.lexists(p): os.remove(p)
                os.link(f'{OUT}/{name(s, m)}', p)
    json.dump({'w': man}, open(SKINS + '/skins.json', 'w'))
    print(len(done), 'surfaces,', sum(os.path.getsize(OUT + '/' + f) for f in os.listdir(OUT)) // 1024, 'KB')


def send():
    sys.path.insert(0, HERE)
    import rbx
    path = HOME + '/ids.json'; ids = json.load(open(path)) if os.path.exists(path) else {}
    def keep(): open(path, 'w').write(json.dumps(dict(ids), indent=1, sort_keys=True) + '\n') # as it goes, in case it's stopped
    def one(f):
        h = hashlib.sha256(open(f'{OUT}/{f}', 'rb').read()).hexdigest()[:16]
        if ids.get(f, {}).get('hash') == h: return
        i = rbx.upload(f'{OUT}/{f}', 'Image', 'surface ' + f.split('.')[0], 'A surface in Marrow County', looked='looked' in sys.argv); ids[f] = {'hash': h, 'id': i}; keep(); print(f, i, flush=True)
    want = sorted({name(z, m) for s in ALL.values() for z in sizes(s) for m in 'cnr'})
    with cf.ThreadPoolExecutor(8) as ex: list(ex.map(one, want))
    ids = {f: ids[f] for f in want}
    keep()
    url = lambda s, m: f"rbxassetid://{ids[name(s, m)]['id']}"
    def write(f, root, small, extra={}):
        kids = [{'Name': n, 'ClassName': 'MaterialVariant', 'Properties': {'BaseMaterial': s['base'], 'ColorMap': url(z, 'c'), 'NormalMap': url(z, 'n'), 'RoughnessMap': url(z, 'r'),
                 'StudsPerTile': s['tile'], 'MaterialPattern': 'Organic' if s.get('organic') else 'Regular'}} for n, s in ALL.items() if not (small and 'wet' in s) for z in [sizes(s)[-1] if small else s]]
        json.dump({'ClassName': root, **extra, 'Children': kids}, open(f'{HOME}/{f}.model.json', 'w'), indent=1); open(f'{HOME}/{f}.model.json', 'a').write('\n')
    write('full', 'MaterialService', False, {'Properties': {'Use2022Materials': True, **{s['base'] + 'Name': n for n, s in ALL.items() if not s.get('part')}}}); write('small', 'Folder', True)
    with open(LIST, 'w') as f:
        f.write('-- Written by tools/surfaces.py: what each surface is instead of, how bright it is, and whether it\'s only for the parts that ask for it, and which one it\'s the wet one of\n')
        f.write('return {\n' + ''.join(f"\t{n} = {{ base = Enum.Material.{s['base']}, mean = {s['mean']:g}, asked = {str(bool(s.get('part'))).lower()}{', wet = ' + repr(s['wet']).replace(chr(39), chr(34)) if 'wet' in s else ''} }},\n" for n, s in ALL.items()) + '} :: { [string]: { base: Enum.Material, mean: number, asked: boolean, wet: string? } }\n')
    print(len(ALL), 'surfaces, and', len(want), 'pictures')


if __name__ == '__main__':
    for what in [w for w in sys.argv[1:] if w != 'looked']: {'get': get, 'make': make, 'send': send}[what]()
