"""Renders every recipe, packs them into sheets, and measures them (nobody can listen from here, so it checks numbers).

  make.py            writes build/sound/*.ogg and build/sound/sheets.json
"""
import json, os, sys, zlib
import numpy as np
import soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import SR, R, n, phone, rms_db
from recipes import LOOPS, SHEETS

OUT = os.environ.get("MARROW_BUILD", os.path.join(os.path.dirname(__file__), "..", "..", "build")) + "/sound"


def peak50(x):
    w = n(0.05)
    return 10 * np.log10(np.convolve(x * x, np.ones(w) / w, "same").max() + 1e-12) if len(x) > w else rms_db(x)


def centre(x):
    f = np.abs(np.fft.rfft(x)) ** 2
    k = np.fft.rfftfreq(len(x), 1 / SR)
    return (f * k).sum() / (f.sum() + 1e-12)


def write(name, x):
    p = f"{OUT}/{name}.ogg"
    with sf.SoundFile(p, "w", SR, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(x), SR):  # in pieces: libsndfile's encoder overflows its stack on long writes
            f.write(x[i:i + SR].astype("float32"))
    return os.path.getsize(p) // 1024


def main():
    os.makedirs(OUT, exist_ok=True)
    sheets, rows = {}, []
    only = sys.argv[1:]
    old = {}
    if only and os.path.exists(f"{OUT}/sheets.json"):
        old = json.load(open(f"{OUT}/sheets.json"))
    for sheet, items in SHEETS.items():
        if only and sheet not in only:
            sheets[sheet] = old.get(sheet, {})
            continue
        parts, at, reg = [np.zeros(n(0.05))], 0.05, {}
        for name, f, k in items:
            got = []
            for i in range(k):
                x = f(R(zlib.crc32(f"{sheet}/{name}/{i}".encode())))
                assert np.isfinite(x).all() and np.max(np.abs(x)) <= 1, name
                got.append(x)
                reg.setdefault(name, []).append([round(at, 4), round(at + len(x) / SR, 4)])
                parts += [x, np.zeros(n(0.06))]
                at += (len(x) + n(0.06)) / SR
            a = np.concatenate(got)
            rows.append((name, k, np.mean([len(x) for x in got]) / SR, np.mean([peak50(x) for x in got]), np.mean([peak50(phone(x)) for x in got]), centre(a)))
        x = np.concatenate(parts)
        kb = write(sheet, x)
        sheets[sheet] = reg
        print(f"sheet {sheet}: {len(x) / SR:.1f}s {kb} KB")
    for name, f in LOOPS.items():
        if only and name not in only:
            sheets[name] = old.get(name, {})
            continue
        x = f(R(zlib.crc32(name.encode())))
        # the seam: the jump from the last sample to the first shouldn't stand out from the jumps around it
        d = np.abs(np.diff(x))
        seam = abs(x[0] - x[-1]) / (np.percentile(d, 99.5) + 1e-9)
        kb = write(name, x)
        sheets[name] = {"loop": [0, round(len(x) / SR, 4)]}
        rows.append((name, 1, len(x) / SR, rms_db(x), rms_db(phone(x)), centre(x)))
        print(f"loop {name}: {len(x) / SR:.1f}s {kb} KB seam {seam:.2f} peak {np.max(np.abs(x)):.2f}")
    json.dump(sheets, open(f"{OUT}/sheets.json", "w"), indent=1)
    print(f"{'name':16s} n   sec  loud  phone  centre")
    for r_ in rows:
        print(f"{r_[0]:16s} {r_[1]:2d} {r_[2]:5.2f} {r_[3]:6.1f} {r_[4]:6.1f} {r_[5]:6.0f}")


if __name__ == "__main__":
    main()
