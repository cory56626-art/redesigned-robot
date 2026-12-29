#!/usr/bin/env python3
# The two pictures the mist's made of. mist: a patch of it, as seen from above. shaft: light with something in the air to catch it,
# soft at both ends and both sides, so it doesn't matter which way up the engine puts it. They're all white; it's the clearness that's drawn.
#   mist.py [send]   into build/mist (and build/foam, for the preview); send puts them up and writes assets/mist/ids.json
import json, os, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); BUILD = os.environ.get('MARROW_BUILD', ROOT + '/build'); OUT = BUILD + '/mist'
N = 512
os.makedirs(OUT, exist_ok=True)
step = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def noise(f, seed): # smooth, and joins up with itself
    r = np.random.default_rng(seed).random((f, f)); t = np.arange(N) * f / N; i = t.astype(int); w = t - i; w = w * w * (3 - 2 * w); j = (i + 1) % f
    a = r[np.ix_(i, i)] * (1 - w)[None] + r[np.ix_(i, j)] * w[None]; b = r[np.ix_(j, i)] * (1 - w)[None] + r[np.ix_(j, j)] * w[None]
    return a * (1 - w)[:, None] + b * w[:, None]


y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1; far = np.hypot(x, y)
cloud = sum(noise(f, 11 + f) * a for f, a in ((3, .42), (6, .28), (12, .17), (24, .09), (48, .04)))
mist = step(cloud - .55 * far ** 2.2, .02, .62) * (1 - step(far, .3, .98)) * .95
u, v = (step(np.abs(q), 1, .12) for q in (x, y)); shaft = u ** 1.6 * v ** 1.6
for name, a, s in (('mist', mist, 512), ('shaft', shaft, 256)):
    im = Image.fromarray((np.dstack([np.ones_like(a)] * 3 + [a]) * 255).round().astype('uint8'), 'RGBA').resize((s, s), Image.LANCZOS); im.save(f'{OUT}/{name}.png'); im.save(f'{BUILD}/foam/{name}.png')
    print(name, im.size, 'clear at the edge:', max(np.asarray(im)[0, :, 3].max(), np.asarray(im)[:, 0, 3].max()) == 0)
if 'send' in sys.argv:
    sys.path.insert(0, HERE)
    import rbx
    ids = {n: rbx.upload(f'{OUT}/{n}.png', 'Image', n, 'Mist, in Marrow County') for n in ('mist', 'shaft')}
    json.dump(ids, open(ROOT + '/assets/mist/ids.json', 'w'), indent=1); print(ids)
