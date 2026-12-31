"""Puts what render.js drew on to three pictures the game can load: two of everything that can be carried, eight to a side,
and one of a person, outline and all, with every part of them on its own.

  python assets/icons/sheet.py DRAWN OUT      writes OUT/icons1.png, icons2.png, figure.png, and src/shared/Icons.luau
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter

DRAWN, OUT = sys.argv[1:3]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
IDS = os.path.join(ROOT, "assets", "icons", "ids.json")
N, PX = 8, 128
# what's made of the same thing as something else wants telling from it
TINT = {"cloth": (.62, .66, .78), "poultice": (.60, .78, .48), "moss": (.52, .74, .36), "plantbandage": (.66, .80, .48), "vinegar": (1.0, .74, .42),
        "quiver": (1.1, .86, .62), "parts_gun38": (.62, .58, .55), "parts_gun12": (.62, .58, .55), "parts_rifle": (.62, .58, .55),
        "worn_gun38": (.86, .72, .60), "worn_gun12": (.86, .72, .60), "worn_rifle": (.86, .72, .60), "backedbow": (1.1, .82, .62), "meat": (1.35, 1.32, 1.18), "fuel": (1.3, 1.42, 1.2)}


def icon(name):
    im = np.asarray(Image.open(os.path.join(DRAWN, name + ".png")).convert("RGBA")).astype(float) / 255
    rgb, a = im[..., :3], im[..., 3:]
    rgb = np.where(a > 0, rgb / np.maximum(a, 1e-3) if im[..., :3].max() <= 0 else rgb, 0)
    if name in TINT:
        k = .7 if name == "meat" else .35  # (pale, not red: nothing like blood goes up to Roblox)
        rgb = rgb.mean(2, keepdims=True) * k * np.array(TINT[name]) + rgb * (1 - k) * np.array(TINT[name])
    rgb = np.clip(rgb, 0, 1) ** .84  # it's dark where these are going
    big = Image.fromarray((np.concatenate([rgb, a], 2) * 255).round().clip(0, 255).astype(np.uint8), "RGBA")
    pre = np.asarray(big).astype(float) / 255
    pre[..., :3] *= pre[..., 3:]
    small = [np.asarray(Image.fromarray(pre[..., k].astype(np.float32), "F").resize((PX - 8, PX - 8), Image.LANCZOS)) for k in range(4)]
    t = np.zeros((PX, PX, 4))
    t[4:-4, 4:-4] = np.clip(np.stack(small, 2), 0, 1)
    # a thin light edge, so that black iron's something on a black ground
    a = Image.fromarray((t[..., 3] * 255).astype(np.uint8))
    halo = np.asarray(a.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(.7))).astype(float) / 255 * .30
    edge = np.array([.80, .78, .70])
    al = t[..., 3] + halo * (1 - t[..., 3])
    rgb = (t[..., :3] + edge * (halo * (1 - t[..., 3]))[..., None]) / np.maximum(al, 1e-4)[..., None]
    return Image.fromarray((np.concatenate([rgb, al[..., None]], 2) * 255).round().clip(0, 255).astype(np.uint8), "RGBA")


def figure():
    m = np.asarray(Image.open(os.path.join(DRAWN, "_body.png")).convert("RGBA")).astype(int)
    nrm = np.asarray(Image.open(os.path.join(DRAWN, "_normal.png")).convert("RGBA")).astype(float) / 255
    on = m[..., 3] > 127
    r, g, b = m[..., 0] > 127, m[..., 1] > 127, m[..., 2] > 127
    H, W = on.shape
    y, x = np.mgrid[0:H, 0:W]
    arms = on & b & ~r
    arms = np.asarray(Image.fromarray((arms * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(31))) > 127
    sleeve = Image.fromarray((arms * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))
    arms = on & ((np.asarray(sleeve) > 127) & ((b & ~r) | (np.abs(x - W / 2) > 172)) | (np.abs(x - W / 2) > 200) & (y < 860))
    head = on & (y < 306 + 14 * np.cos((x - W / 2) / 60)) & (np.abs(x - W / 2) < np.where(y > 262, 62, 92)) & ~arms
    feet = on & (y > 1430)
    legs = on & (y > 742) & ~arms & ~feet
    body = on & ~arms & ~head & ~legs & ~feet
    parts = [head, body, arms, legs, feet]
    # the line of them: all round, firm; and inside, where one thing's in front of another, faint
    a = Image.fromarray((on * 255).astype(np.uint8))
    out = np.asarray(a.filter(ImageFilter.MaxFilter(9))).astype(float) / 255 - np.asarray(a.filter(ImageFilter.MinFilter(3))).astype(float) / 255
    sm = np.stack([np.asarray(Image.fromarray((nrm[..., k] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))).astype(float) / 255 for k in range(3)], 2)
    gx, gy = np.abs(np.roll(sm, 3, 1) - np.roll(sm, -3, 1)).sum(2), np.abs(np.roll(sm, 3, 0) - np.roll(sm, -3, 0)).sum(2)
    crease = np.clip((np.hypot(gx, gy) - .16) * 2.2, 0, 1) * np.asarray(a.filter(ImageFilter.MinFilter(9))).astype(float) / 255
    seams = np.zeros((H, W))
    for p in parts:
        q = Image.fromarray((p * 255).astype(np.uint8))
        seams = np.maximum(seams, (np.asarray(q).astype(float) - np.asarray(q.filter(ImageFilter.MinFilter(5)))) / 255)
    inside = np.asarray(a.filter(ImageFilter.MinFilter(9))).astype(float) / 255
    shade = (nrm[..., 2] * .06 + .03) * on
    line = np.clip(np.maximum(out, np.maximum(crease * .34, seams * inside * .30)) + shade, 0, 1)
    sheet = Image.new("RGBA", (1024, 1024), (255, 255, 255, 0))
    for i, q in enumerate([line] + [p.astype(float) for p in parts]):
        t = Image.fromarray((q * 255).astype(np.uint8)).crop((W // 2 - 368, 72, W // 2 + 368, 72 + 1472)).resize((256, 512), Image.LANCZOS)
        rgba = Image.new("RGBA", (256, 512), (255, 255, 255, 255))
        rgba.putalpha(t)
        sheet.paste(rgba, (i % 4 * 256, i // 4 * 512))
    return sheet


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = sorted(f[:-4] for f in os.listdir(DRAWN) if f.endswith(".png") and f[0] != "_")
    assert len(names) <= 2 * N * N, len(names)
    for k in range(2):
        s = Image.new("RGBA", (N * PX, N * PX), (128, 124, 112, 0))
        for i, n in enumerate(names[k * N * N:(k + 1) * N * N]):
            s.paste(icon(n), (i % N * PX, i // N * PX))
        s.save(os.path.join(OUT, f"icons{k + 1}.png"))
    figure().save(os.path.join(OUT, "figure.png"))
    ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
    rows = "".join(f"\t{n} = {i},\n" for i, n in enumerate(names))
    open(os.path.join(ROOT, "src", "shared", "Icons.luau"), "w").write(f"""--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {{}}

Icons.SHEETS = {{ "rbxassetid://{ids.get('icons1', 0)}", "rbxassetid://{ids.get('icons2', 0)}" }}
Icons.FIGURE = "rbxassetid://{ids.get('figure', 0)}"
Icons.PARTS = {{ line = 0, head = 1, body = 2, arms = 3, legs = 4, feet = 5 }} :: {{ [string]: number }} -- where each of them is on it
Icons.PX, Icons.ACROSS = {PX}, {N}

local at: {{ [string]: number }} = {{
{rows}}}

-- Which picture it's on, and where. Nil if nobody's drawn it
function Icons.find(name: string): (string?, Vector2, Vector2)
	local i = at[name]
	local size = Vector2.new(Icons.PX, Icons.PX)
	if not i then
		return nil, Vector2.zero, size
	end
	local n = Icons.ACROSS * Icons.ACROSS
	local k = i % n
	return Icons.SHEETS[i // n + 1], Vector2.new(k % Icons.ACROSS, k // Icons.ACROSS) * Icons.PX, size
end

function Icons.part(name: string): (Vector2, Vector2)
	local i = Icons.PARTS[name]
	return Vector2.new(i % 4 * 256, i // 4 * 512), Vector2.new(256, 512)
end

return Icons
""")
    print(len(names), "drawn")
