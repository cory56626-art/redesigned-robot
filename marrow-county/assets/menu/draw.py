"""The pictures on the way in: the county board on its two posts, the county's name on its own, and an enamel plate to put
words on. Everything's painted here from noise and from letters.js; nothing's a photograph.

  node assets/menu/letters.js FONTS OUT && python assets/menu/draw.py OUT     writes OUT/sign.png and OUT/plates.png
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = sys.argv[1]
rng = np.random.default_rng(1871)
GREEN, CREAM = np.array([.172, .248, .198]), np.array([.88, .835, .70])
POSTS = (74, 950)


def noise(h, w, fy, fx, seed=0, oct=4):
    """smooth noise, 0..1, with grain fy by fx pixels across"""
    r = np.random.default_rng(seed)
    out, amp, tot = np.zeros((h, w)), 1.0, 0
    for _ in range(oct):
        g = r.random((int(h / fy) + 3, int(w / fx) + 3))
        y, x = np.mgrid[0:h, 0:w]
        out += amp * nd.map_coordinates(g, [y / fy + .5, x / fx + .5], order=1)
        tot += amp
        amp *= .55
        fy, fx = max(fy / 2.1, 1), max(fx / 2.1, 1)
    out /= tot
    return np.clip((out - out.min()) / (out.max() - out.min()), 0, 1)


def mask(name):
    m = Image.open(os.path.join(OUT, name + ".png")).convert("L")
    return np.asarray(m.resize((m.width // 2, m.height // 2), Image.LANCZOS)).astype(float) / 255


def step(x, a, b):
    u = np.clip((x - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def lit(rgb, height, k=1.0, way=(-.55, -.8)):
    """light from up and to the left across whatever's raised"""
    gy, gx = np.gradient(nd.gaussian_filter(height, .7))
    return rgb * np.clip(1 + k * (gx * way[0] + gy * way[1]) * -1, .35, 1.9)[..., None]


def wood(h, w, seed, tone):
    """grey, split, weathered board with its grain along x"""
    warp = (noise(h, w, 60, 240, seed + 1) - .5) * 46
    y, x = np.mgrid[0:h, 0:w]
    grain = noise(h * 3, w, 5, 420, seed + 2, 3)
    g = nd.map_coordinates(grain, [np.clip((y + warp) * 1.6 + 30, 0, h * 3 - 1), x], order=1)
    fine = noise(h, w, 1.4, 90, seed + 3, 2)
    crack = step(nd.map_coordinates(noise(h * 3, w, 9, 330, seed + 4, 2), [np.clip((y + warp) * 1.6 + 30, 0, h * 3 - 1), x], order=1), .815, .86)
    rgb = np.array(tone)[None, None] * (.55 + .62 * g + .28 * (fine - .5))[..., None]
    return rgb * (1 - .78 * crack[..., None]), .7 * g - 2.2 * crack


def over(base, top, a):
    return base * (1 - a[..., None]) + top * a[..., None]


def sign():
    W, H = 1024, 960
    rgb, al = np.zeros((H, W, 3)), np.zeros((H, W))
    y, x = np.mgrid[0:H, 0:W]
    # two posts, going on down out of the picture
    for cx, s in ((POSTS[0], 60), (POSTS[1], 61)):
        pw = 46
        t, hh = wood(pw, H, s, (.40, .345, .28))
        t = t.transpose(1, 0, 2)
        round_ = np.sqrt(np.clip(1 - ((np.arange(pw) - pw / 2 + 6) / (pw * .62)) ** 2, .02, 1))
        t = t * round_[None, :, None]
        x0 = cx - pw // 2
        top = 26
        rgb[top:, x0:x0 + pw] = t[: H - top]
        al[top:, x0:x0 + pw] = 1
    # what the board throws on them
    rgb[400:470] *= (.35 + .65 * step(np.arange(70), 0, 70))[:, None, None]
    letters, scrawl = mask("board"), mask("scrawl")
    LH = 420
    full = np.zeros((LH, W, 3)); fa = np.zeros((LH, W))
    rows = [(4, 134, 14, 1010, .6), (138, 270, 26, 1016, -.5), (274, 414, 6, 1002, .8)]
    for n, (a, b, l, r, tilt) in enumerate(rows):
        h, w = b - a, r - l
        t, hh = wood(h, w, 100 + n * 17, (.47, .43, .37))
        yy, xx = np.mgrid[0:h, 0:w]
        # green paint, gone where the weather's had it: along the grain, at the ends and round the edges
        edge = np.minimum(np.minimum(yy, h - 1 - yy) / 16, np.minimum(xx, w - 1 - xx) / 60)
        gone = noise(h, w, 9, 74, 300 + n, 4) * .62 + noise(h, w, 46, 90, 330 + n, 3) * .5 + .34 * (1 - np.clip(edge, 0, 1)) + .08 * (hh < -.9)
        paint = 1 - step(gone, .73, .765)
        thick = nd.gaussian_filter(paint, .8)
        shade = .78 + .44 * noise(h, w, 30, 200, 360 + n, 3)
        coat = GREEN[None, None] * shade[..., None] * (1 + .12 * (noise(h, w, 1.5, 60, 370 + n, 2) - .5))[..., None]
        coat = over(coat, coat * np.array([1.35, 1.28, 1.1]), .5 * noise(h, w, 26, 40, 380 + n, 4) ** 2)
        c = over(t, coat, paint)
        # letters cut in, and painted; the paint's lasted better down in the cut
        m = letters[a:b, l:r]
        keep = 1 - step(noise(h, w, 7, 46, 400 + n, 4) * .7 + .42 * noise(h, w, 40, 60, 410 + n, 2), .72, .80)
        c = over(c, t * .82, m * .9)
        cream = CREAM[None, None] * (.80 + .26 * noise(h, w, 16, 90, 420 + n, 4))[..., None]
        c = over(c, cream, m * np.clip(keep, .16, 1))
        height = 1.5 * thick + .35 * hh - 3.4 * nd.gaussian_filter(m, 1.0)
        c = lit(c, height, .26)
        # dark in under the top edge of every cut
        c *= (1 - .55 * np.clip(nd.shift(m, (-3, -2), order=1) * 0 + m - nd.shift(m, (3.2, 1.8), order=1), 0, 1))[..., None]
        # the thickness of it, and the board above's shadow
        c *= np.clip(.55 + yy / 7, 0, 1)[..., None] * np.clip(.42 + (h - 1 - yy) / 5, 0, 1)[..., None]
        # run-off: green up top, brown from the bolts
        for bx in (POSTS[0] - l, POSTS[1] - l):
            for by in (h * .5,):
                d = np.hypot(xx - bx, yy - by)
                run = np.exp(-((xx - bx - 2 * np.sin(yy / 17 + bx)) / (4 + (yy - by).clip(0) * .07)) ** 2) * (yy > by) * np.exp(-(yy - by).clip(0) / 60)
                c = over(c, np.array([.30, .165, .085])[None, None] * (.8 + .4 * noise(h, w, 8, 4, 440 + n)[..., None]), .72 * run)
                c = over(c, np.array([.05, .05, .05])[None, None], .7 * np.exp(-(np.hypot(xx - bx - 2, yy - by - 3) / 13) ** 4))
                head = step(d, 11, 9.6)
                dome = np.clip(.62 - .055 * ((xx - bx) * .6 + (yy - by) * .8), .1, 1.3) * (.75 + .4 * noise(h, w, 4, 4, 450 + n))
                c = over(c, np.array([.40, .29, .21])[None, None] * dome[..., None], head)
        a_ = np.ones((h, w))
        # ends that aren't cut straight, and a bite out of one
        jag = 7 * noise(h, 1, 13, 1, 460 + n, 3)[:, :1]
        a_ *= step(xx, jag - 1, jag + .6) * step(w - 1 - xx, jag[::-1] - 1, jag[::-1] + .6)
        lip = 2.6 * noise(1, w, 1, 30, 470 + n, 4)[:1]
        a_ *= step(yy, lip - 1, lip + .4) * step(h - 1 - yy, lip[:, ::-1] - 1, lip[:, ::-1] + .4)
        full[a:b, l:r] = over(full[a:b, l:r], c, a_)
        fa[a:b, l:r] = np.maximum(fa[a:b, l:r], a_)
    # moss, where the wet sits: on the top edges, thickest in the corners
    yy, xx = np.mgrid[0:LH, 0:W]
    for top, k in ((4, 1.0), (138, .55), (274, .7)):
        d = yy - top
        reach = 5 + 26 * noise(1, W, 1, 44, 500 + top, 4)[:1] ** 2 * k * (1 + 1.1 * np.exp(-(xx[:1] / 190) ** 2) + .8 * np.exp(-((W - xx[:1]) / 130) ** 2))
        m = step(reach - d + 5 * (noise(LH, W, 4, 4, 520 + top, 3) - .5), 0, 3) * (d >= -1)
        col = np.array([.165, .185, .085])[None, None] * (.45 + 1.1 * noise(LH, W, 3, 3, 530 + top, 3))[..., None]
        full = over(full, col, m * .92 * fa)
    # somebody's chalk: it only takes on what's raised
    grit = noise(LH, W, 2.2, 5, 600, 3)
    s = nd.gaussian_filter(scrawl, .5) * step(grit, .20, .52)
    full = over(full, np.array([.86, .845, .79])[None, None], s * .92 * fa)
    # and through how many there are
    line = np.zeros((LH, W))
    for off in (0, 7):
        yl = 199 + off * 1.3 + 3 * np.sin(np.arange(W) / 23 + off)
        line = np.maximum(line, np.clip(3.1 - np.abs(yy - yl[None]), 0, 1) * step(xx, 580 + off, 590) * step(728 - off * 2 - xx, 0, 10))
    full = over(full, np.array([.93, .915, .86])[None, None], line * step(grit, .18, .5) * .95)
    # four long marks across the bottom board, from something with nails
    for i in range(4):
        x0 = 800 + i * 25
        t_ = (yy - 292 - i * 5) / 104
        px = x0 + 58 * t_ + 9 * t_ ** 2
        wide = 2.7 * np.sin(np.clip(t_, 0, 1) * np.pi) ** .6
        cut = np.clip(wide - np.abs(xx - px), 0, 1) * (t_ > 0) * (t_ < 1)
        full = over(full, np.array([.56, .47, .35])[None, None], cut * .95)
        full = over(full, np.array([.03, .03, .03])[None, None], np.clip(wide - np.abs(xx - px + 2.6), 0, 1) * (t_ > 0) * (t_ < 1) * .75)
    rgb[:LH] = over(rgb[:LH], full, fa)
    al[:LH] = np.maximum(al[:LH], fa)
    # what light there is comes from the road, low and to the left of the middle
    fall = np.exp(-(((x - 440) / 640) ** 2 + ((y - 250) / 470) ** 2))
    rgb *= (.40 + .92 * fall)[..., None]
    rgb *= np.where(y > 420, np.clip(1 - (y - 420) / 560, .1, 1), 1)[..., None]
    rgb = rgb ** .92
    save(rgb, al, "sign.png")


def save(rgb, al, name):
    im = np.concatenate([np.clip(rgb, 0, 1), np.clip(al, 0, 1)[..., None]], 2)
    Image.fromarray((im * 255).round().astype(np.uint8), "RGBA").save(os.path.join(OUT, name))


def plates():
    """the name at the top; under it an enamel plate and a bare one, to be cut in nine and coloured in"""
    W, H = 1024, 1024
    rgb, al = np.zeros((H, W, 3)), np.zeros((H, W))
    m = mask("name")
    h, w = m.shape
    worn = noise(h, w, 11, 30, 700, 5) * .72 + .4 * noise(h, w, 70, 120, 710, 2)
    keep = 1 - step(worn, .74, .80)
    specks = 1 - .9 * step(noise(h, w, 2.4, 3.2, 720, 2), .86, .93)
    a = m * np.clip(keep, .10, 1) * specks
    tone = CREAM[None, None] * (.84 + .24 * noise(h, w, 40, 160, 730, 4))[..., None]
    c = lit(tone, 2.4 * nd.gaussian_filter(m * keep, 1.1), .22)
    # its own dark behind it, so it's read over anything
    glow = np.clip(nd.gaussian_filter(m, 9) * 1.1, 0, 1) * .62
    tot = a + glow * (1 - a)
    rgb[:h] = (c * a[..., None]) / np.maximum(tot, 1e-4)[..., None]
    al[:h] = tot
    for n, y0 in enumerate((440, 600)):
        ph, pw = 144, 512
        yy, xx = np.mgrid[0:ph, 0:pw]
        r = 13
        qx, qy = np.abs(xx - (pw - 1) / 2) - (pw / 2 - r - 3), np.abs(yy - (ph - 1) / 2) - (ph / 2 - r - 3)
        d = np.hypot(np.clip(qx, 0, None), np.clip(qy, 0, None)) + np.minimum(np.maximum(qx, qy), 0) - r
        rough = 2.2 * (noise(ph, pw, 9, 9, 800 + n, 4) - .5)
        shape = step(-d, -.8, .8)
        base = np.ones((ph, pw)) * (.80 + .16 * noise(ph, pw, 50, 130, 810 + n, 4))
        base *= 1 - .10 * (yy / ph)
        # a raised rim, chips out of it down to the iron, and a scratch or two
        rim = np.exp(-((d + 9) / 2.0) ** 2)
        chip = step(noise(ph, pw, 8, 12, 820 + n, 4) + .33 * np.exp(-((d + 2) / 7) ** 2), .80 if n == 0 else .84, .85 if n == 0 else .88)
        v = base * (1 + .5 * rim)
        v = v * (1 - .62 * chip)
        col = np.repeat(v[..., None], 3, 2) * np.where(chip[..., None] > .4, np.array([1.25, .92, .74])[None, None], 1)
        col = lit(col, 1.5 * rim - 1.2 * chip + rough * .1, .2)
        rgb[y0:y0 + ph, :pw], al[y0:y0 + ph, :pw] = col, shape
        # the same, with the middle of it left out: a rim for whatever's chosen
        ring = np.clip(np.exp(-((d + 5) / 2.3) ** 2) + .5 * np.exp(-((d + 3) / 7) ** 2), 0, 1) * shape
        rgb[y0:y0 + ph, 512:1024], al[y0:y0 + ph, 512:1024] = 1, ring * (1 - .6 * chip) if n == 0 else ring
    # a soft edge for things to fade away under, and the light off the Point going over
    yy, xx = np.mgrid[0:240, 0:1024]
    rgb[770:1010], al[770:1010] = 1, np.exp(-(((xx - 512) / 210) ** 2 + ((yy - 120) / 52) ** 2) * 1.6)
    save(rgb, al, "plates.png")


sign()
plates()
