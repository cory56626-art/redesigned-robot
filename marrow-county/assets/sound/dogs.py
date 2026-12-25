"""Synthesizes the original canine audio sheet (build/sound/dogs.ogg + build/sound/dogs_sheets.json).

Run with system Python (has python3-soundfile installed):
  /usr/bin/python3 assets/sound/dogs.py
"""
import json, os, sys, zlib
import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from synth import SR, TAU, R, n, t, bp, lp, hp, reson, moving, env, bell, fade, put, modes, grain, crackle, glottal, throat, drive, level, phone, rms_db

OUT = os.environ.get("MARROW_BUILD", os.path.join(HERE, "..", "..", "build")) + "/sound"


def peak50(x):
    w = n(0.05)
    return 10 * np.log10(np.convolve(x * x, np.ones(w) / w, "same").max() + 1e-12) if len(x) > w else rms_db(x)


def centre(x):
    f = np.abs(np.fft.rfft(x)) ** 2
    k = np.fft.rfftfreq(len(x), 1 / SR)
    return (f * k).sum() / (f.sum() + 1e-12)


def paw_step(r, kind):
    """Fleshy canine paw pad impact (plus light claw click on hard/wood — never a hard hoof clack)."""
    sec = 0.22
    y = np.zeros(n(sec))
    f_pad = r.u(95, 138)
    # Soft fleshy pad thump
    x = t(0.10)
    f = f_pad + (f_pad * 1.4 - f_pad) * np.exp(-x / 0.014)
    thud = fade(np.sin(TAU * np.cumsum(f) / SR) * np.exp(-x / 0.022) * np.clip(x / 0.002, 0, 1), 0.0005, 0.012)
    if kind == "soft":
        put(y, thud, 0.005, 0.85)
        # Subtle grass/dirt brush
        put(y, bp(r.white(0.09), 380, 2600) * bell(0.09, 0.028, 0.016, 0.028), 0.004, 0.26)
        y += 0.14 * crackle(r, sec, 12, lambda: r.u(0.0, 0.28), (1100, 4200), (0.0006, 0.0022), (0.08, 0.42), 0.6)
        return level(fade(y, 0.001, 0.03), -26)
    elif kind == "hard":
        put(y, thud, 0.005, 0.65)
        # Two tiny crisp nail/claw clicks hitting concrete/stone
        for at, g in ((0.004, 0.52), (r.u(0.016, 0.034), 0.34)):
            put(y, modes(r, [r.u(1900, 2600), r.u(3600, 4900), r.u(5800, 7400)], [0.0032, 0.0020, 0.0012], [1.0, 0.65, 0.38], 0.03, 0.0003, 0.05), at, g)
        put(y, bp(r.white(0.06), 1400, 5200) * env(0.06, 0.001, 0.010), 0.006, 0.16)
        return level(fade(y, 0.001, 0.03), -24)
    else:  # wood
        base = r.u(145, 210)
        put(y, thud, 0.004, 0.55)
        put(y, modes(r, [base, base * 1.9, base * 3.1], [0.026, 0.016, 0.009], [0.7, 0.45, 0.25], 0.12, 0.0008, 0.03), 0.005, 0.55)
        # tiny nail tick on plank
        for at, g in ((0.004, 0.42), (r.u(0.018, 0.036), 0.28)):
            put(y, modes(r, [r.u(2100, 2800), r.u(4000, 5300)], [0.0028, 0.0018], [0.9, 0.55], 0.025, 0.0003, 0.04), at, g)
        return level(fade(y, 0.001, 0.03), -23)


def single_bark(r, pitch=1.0, harsh=0.22, dur=None):
    """One crisp canine bark: sharp plosive onset, downward chest/muzzle formant sweep."""
    sec = dur if dur is not None else r.u(0.15, 0.24)
    m = n(sec)
    u = np.linspace(0, 1, m)
    f_hi = r.u(285, 360) * pitch
    f_lo = r.u(150, 205) * pitch
    # Fast explosive rise then firm downward bark drop
    f0 = f_lo + (f_hi - f_lo) * (np.clip(u / 0.14, 0, 1) * np.exp(-np.clip(u - 0.10, 0, 1) * 2.8))
    f0 *= 1.0 + 0.03 * r.wander(sec, 24)[:m]
    v = glottal(r, np.clip(f0, 70, 900), rough=harsh, breath=0.22)
    v = v / (np.std(v) + 1e-9)
    # Explosive chest puff / plosive air burst at onset
    air = bp(r.white(sec)[:m], 350, 3200) * np.exp(-u * 14.0)
    src = v + 0.55 * air / (np.std(air) + 1e-9)
    # Canine vocal tract: open "woof/ruff" formants closing slightly at tail
    f1 = np.linspace(640, 440, m) * (0.94 + 0.12 * pitch)
    f2 = np.linspace(1420, 980, m) * (0.95 + 0.10 * pitch)
    y = throat(src, [(f1, 145, 1.0), (f2, 220, 0.78), (2420, 380, 0.40)])
    # Short punchy bark envelope
    e = np.clip(u / 0.06, 0, 1) ** 0.7 * np.exp(-np.clip(u - 0.18, 0, 1) * 4.4) * np.clip((1 - u) / 0.12, 0, 1)
    y = drive(y * e / (np.std(y * e) + 1e-9) * 0.45, 1.55)
    return fade(lp(y, 4800), 0.002, 0.015)


def bark_alert(r):
    """Natural mix of crisp single and rapid double 'woof-woof' barks."""
    pitch = r.u(0.78, 1.22)  # mastiff low <-> cur higher
    if r.u() < 0.52:
        b1 = single_bark(r, pitch, harsh=r.u(0.18, 0.34))
        b2 = single_bark(r, pitch * r.u(0.94, 1.08), harsh=r.u(0.20, 0.36))
        gap = r.u(0.08, 0.15)
        y = np.zeros(len(b1) + n(gap) + len(b2) + n(0.03))
        put(y, b1, 0.0, 1.0)
        put(y, b2, len(b1) / SR + gap, r.u(0.82, 1.0))
    else:
        y = single_bark(r, pitch, harsh=r.u(0.16, 0.32), dur=r.u(0.17, 0.27))
    return level(fade(y, 0.002, 0.025), -14)


def growl(r):
    """Low rumbling canine chest growl (55-95 Hz rough glottal + throat flutter)."""
    sec = r.u(0.72, 1.18)
    m = n(sec)
    u = np.linspace(0, 1, m)
    f0 = r.u(58, 92) * (1.0 + 0.14 * r.wander(sec, 6)[:m] + 0.08 * np.sin(TAU * r.u(18, 28) * t(sec)[:m]))
    v = glottal(r, np.clip(f0, 38, 180), rough=0.82, breath=0.25)
    v = v / (np.std(v) + 1e-9)
    air = bp(r.white(sec)[:m], 180, 1900) * 0.32
    y = throat(v + air, [(145 + 35 * r.wander(sec, 5)[:m], 65, 1.0), (390 + 60 * r.wander(sec, 4)[:m], 120, 0.85), (920, 220, 0.55), (1950, 420, 0.25)])
    # Characteristic canine soft-palate rumble flutter (~22-32 Hz)
    flutter = 1.0 - 0.38 * (0.5 + 0.5 * np.sin(TAU * np.cumsum(r.u(22, 32) * (1 + 0.2 * r.wander(sec, 8)[:m])) / SR))
    e = np.clip(u / 0.12, 0, 1) * np.clip((1 - u) / 0.22, 0, 1) * (0.68 + 0.32 * r.wander(sec, 5)[:m])
    return level(fade(drive(lp(y * flutter * e, 2800) / (np.std(y) + 1e-9) * 0.55, 1.6), 0.015, 0.06), -17)


def attack_snarl(r):
    """Fierce short bark-snarl followed by crisp teeth/jaw snap."""
    pitch = r.u(0.84, 1.16)
    b = single_bark(r, pitch, harsh=0.65, dur=r.u(0.18, 0.26))
    # Snarly raspy tail
    sec_s = r.u(0.16, 0.24)
    ms = n(sec_s)
    f0 = r.u(110, 165) * (1 + 0.12 * r.wander(sec_s, 14)[:ms])
    sn = glottal(r, f0, rough=0.92, breath=0.4)
    sn = throat(sn / (np.std(sn) + 1e-9) + 0.45 * bp(r.white(sec_s)[:ms], 500, 3800), [(420, 120, 0.9), (1180, 240, 0.8), (2400, 450, 0.5)])
    sn *= env(sec_s, 0.012, 0.085)
    # Crisp jaw/teeth snap transient
    snap = modes(r, [r.u(1400, 1950), r.u(2800, 3600)], [0.004, 0.0022], [1.0, 0.7], 0.04, 0.0002, 0.04)
    y = np.zeros(len(b) + n(0.28))
    put(y, b, 0.0, 0.95)
    put(y, sn / (np.max(np.abs(sn)) + 1e-9), len(b) / SR * 0.55, 0.55)
    put(y, snap, len(b) / SR * 0.65, 0.78)
    return level(fade(y, 0.002, 0.03), -13)


def hurt_yelp(r):
    """High sharp canine yelp / kiyi arc."""
    sec = r.u(0.24, 0.42)
    m = n(sec)
    u = np.linspace(0, 1, m)
    peak_f = r.u(840, 1180)
    f0 = 420 + (peak_f - 420) * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** 0.75 - 120 * u
    v = glottal(r, np.clip(f0, 220, 1600), rough=0.14, breath=0.18)
    y = throat(v / (np.std(v) + 1e-9), [(np.linspace(780, 1120, m), 180, 1.0), (1950, 320, 0.75), (3200, 480, 0.35)])
    e = np.clip(u / 0.05, 0, 1) * np.exp(-np.clip(u - 0.16, 0, 1) * 3.0) * np.clip((1 - u) / 0.12, 0, 1)
    return level(fade(lp(y * e, 5600), 0.003, 0.025), -15)


def die_whimper(r):
    """Fading downward canine whimper / sigh."""
    sec = r.u(0.95, 1.45)
    m = n(sec)
    u = np.linspace(0, 1, m)
    f0 = r.u(520, 680) * (1.0 - 0.62 * (u ** 0.78)) * (1.0 + 0.04 * np.sin(TAU * 5.2 * t(sec)[:m]))
    v = glottal(r, np.clip(f0, 130, 900), rough=0.18, breath=0.35)
    y = throat(v / (np.std(v) + 1e-9) + 0.25 * bp(r.white(sec)[:m], 450, 2800), [(620 - 240 * u, 160, 1.0), (1450 - 500 * u, 260, 0.65)])
    e = np.clip(u / 0.08, 0, 1) * np.exp(-u * 2.2) * np.clip((1 - u) / 0.16, 0, 1)
    return level(fade(lp(y * e, 4200), 0.01, 0.06), -18)


def idle_pant(r):
    """Quick rhythmic soft dog panting / sniffing breaths."""
    sec = r.u(0.65, 0.95)
    y = np.zeros(n(sec))
    at = 0.02
    rate = r.u(0.16, 0.24)
    k = 0
    while at + 0.14 < sec:
        d = r.u(0.10, 0.15)
        m = n(d)
        air = r.white(d)[:m] * 0.75 + r.pink(d)[:m] * 0.45
        f1 = np.linspace(780, 1120, m) if k % 2 == 0 else np.linspace(1120, 740, m)
        b = throat(air, [(f1, 240, 1.0), (2150, 420, 0.7), (3400, 700, 0.35)])
        b *= bell(d, d * 0.42, d * 0.22, d * 0.26)
        put(y, b / (np.max(np.abs(b)) + 1e-9), at, 0.85 if k % 2 == 0 else 0.62)
        at += rate * r.u(0.88, 1.12)
        k += 1
    return level(fade(lp(y, 5200), 0.008, 0.04), -29)


def happy_huff(r):
    """Warm short canine huff / friendly play-snort."""
    sec = r.u(0.24, 0.38)
    m = n(sec)
    u = np.linspace(0, 1, m)
    air = bp(r.white(sec)[:m], 260, 2200)
    f0 = np.linspace(180, 120, m)
    v = glottal(r, f0, rough=0.35, breath=0.7)
    y = throat(air / (np.std(air) + 1e-9) + 0.42 * v / (np.std(v) + 1e-9), [(480, 180, 1.0), (1180, 320, 0.65)])
    e = bell(sec, sec * 0.28, sec * 0.14, sec * 0.24)
    return level(fade(lp(y * e, 3600), 0.005, 0.03), -24)


ITEMS = [
    ("DogPawSoft", lambda r: paw_step(r, "soft"), 8),
    ("DogPawHard", lambda r: paw_step(r, "hard"), 8),
    ("DogPawWood", lambda r: paw_step(r, "wood"), 8),
    ("DogAlert", bark_alert, 8),
    ("DogGrowl", growl, 6),
    ("DogAttack", attack_snarl, 6),
    ("DogHurt", hurt_yelp, 5),
    ("DogDie", die_whimper, 3),
    ("DogIdle", idle_pant, 6),
    ("DogHappy", happy_huff, 5),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    parts, at, reg, rows = [np.zeros(n(0.05))], 0.05, {}, []
    for name, fn, k in ITEMS:
        got = []
        for i in range(k):
            x = fn(R(zlib.crc32(f"dogs/{name}/{i}".encode())))
            assert np.isfinite(x).all() and np.max(np.abs(x)) <= 1.0, name
            got.append(x)
            reg.setdefault(name, []).append([round(at, 4), round(at + len(x) / SR, 4)])
            parts += [x, np.zeros(n(0.06))]
            at += (len(x) + n(0.06)) / SR
        a = np.concatenate(got)
        rows.append((name, k, np.mean([len(x) for x in got]) / SR, np.mean([peak50(x) for x in got]), np.mean([peak50(phone(x)) for x in got]), centre(a)))
    audio = np.concatenate(parts)
    ogg_path = os.path.join(OUT, "dogs.ogg")
    with sf.SoundFile(ogg_path, "w", SR, 1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(audio), SR):
            f.write(audio[i:i + SR].astype("float32"))
    json.dump(reg, open(os.path.join(OUT, "dogs_sheets.json"), "w"), indent=1)
    print(f"sheet dogs: {len(audio) / SR:.1f}s {os.path.getsize(ogg_path) // 1024} KB")
    print(f"{'name':16s} n   sec  loud  phone  centre")
    for r_ in rows:
        print(f"{r_[0]:16s} {r_[1]:2d} {r_[2]:5.2f} {r_[3]:6.1f} {r_[4]:6.1f} {r_[5]:6.0f}")


if __name__ == "__main__":
    main()
