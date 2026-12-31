"""What everything in Marrow County sounds like when the library hasn't got it."""
import numpy as np
from scipy import signal
from synth import *

# ------------------------------------------------------------------ feet
def thump(r, f0, f1, d, sec=0.25):
    x = t(sec)
    f = f1 + (f0 - f1) * np.exp(-x / 0.018)
    return fade(np.sin(TAU * np.cumsum(f) / SR) * np.exp(-x / d) * np.clip(x / 0.0015, 0, 1), 0.0005, 0.02)


def sole(r, lo, hi, d, sec=0.12):
    return fade(bp(r.white(sec), lo, hi) * env(sec, 0.0012, d), 0.0005, 0.01)


def press(r):
    """when in a step the weight is on: heel, then the roll to the toe"""
    return lambda: (r.u(0.0, 0.10) ** 1.0 if r.u() < 0.5 else r.nrm(0.05) + 0.30) if r.u() < 0.85 else r.u(0, 0.9)


def step(r, kind):
    y = np.zeros(n(0.62))
    toe = r.u(0.075, 0.12)
    w = {"dirt": (0.9, 0.5), "leaves": (0.6, 0.3), "moss": (0.5, 0.12), "mud": (0.55, 0.2), "gravel": (0.6, 0.35), "sand": (0.45, 0.18), "stone": (0.75, 0.9), "wood": (1.0, 0.7), "carpet": (0.9, 0.12), "metal": (0.55, 0.8), "glass": (0.5, 0.5), "water": (0.4, 0.2)}[kind]
    f = r.u(82, 104)
    for at, g in ((0.004, 1.0), (toe, r.u(0.35, 0.6))):
        put(y, thump(r, f * 1.9, f, r.u(0.028, 0.045)), at, w[0] * g)
        put(y, sole(r, 160, 1100, 0.016), at, w[1] * g * 1.1)
        put(y, sole(r, 1000, 5200, 0.007, 0.06), at, w[1] * g * 0.6)
    p = press(r)
    if kind == "dirt":
        y += 0.9 * crackle(r, 0.62, 46, p, (700, 4200), (0.001, 0.0036), (0.1, 0.7))
        put(y, bp(r.white(0.24), 350, 2200) * bell(0.24, 0.06, 0.025, 0.06), 0.01, 0.26)
    elif kind == "leaves":
        for lo, hi, k, d, g in ((2200, 9000, 150, (0.0004, 0.0016), 0.55), (700, 2600, 34, (0.001, 0.004), 0.6)):
            y += g * crackle(r, 0.62, int(k * r.u(0.75, 1.3)), p, (lo, hi), d, (0.1, 0.8), 0.6)
        put(y, bp(r.white(0.34), 1500, 8000) * bell(0.34, 0.07, 0.03, 0.09), 0, 0.10)
        if r.u() < 0.3:  # a twig
            put(y, grain(r, r.u(1100, 1900), 0.006, 0.5), r.u(0.02, 0.1), 0.9)
    elif kind == "moss":
        put(y, bp(r.white(0.3), 200, 1300) * bell(0.3, 0.07, 0.035, 0.07), 0, 0.16)
        y += 0.10 * crackle(r, 0.62, 14, p, (1500, 5000), (0.0005, 0.002), (0.1, 0.5), 0.6)
    elif kind == "mud":
        m = n(0.42)
        sweep = np.linspace(r.u(420, 560), r.u(820, 1150), m)
        sq = moving(r.white(0.42)[:m], sweep, 170) * r.wander(0.42, 28, 0.1, 1)[:m] ** 2 * bell(0.42, 0.13, 0.07, 0.11)
        put(y, sq, 0.02, 1.7)
        for _ in range(5):
            x = t(0.03)
            put(y, np.sin(TAU * np.cumsum(r.u(380, 700) * (1 + x * 26)) / SR) * np.exp(-x / 0.007), r.u(0.12, 0.36), r.u(0.1, 0.35))
    elif kind == "gravel":
        y += 0.85 * crackle(r, 0.62, 85, p, (1300, 6500), (0.0009, 0.0042), (0.12, 0.95), 0.3)
        y += 0.5 * crackle(r, 0.62, 22, p, (450, 1500), (0.002, 0.006), (0.1, 0.8), 0.4)
    elif kind == "sand":
        put(y, bp(r.white(0.42), 900, 5200) * bell(0.42, 0.09, 0.05, 0.10), 0, 0.22)
        y += 0.10 * crackle(r, 0.62, 60, p, (3000, 9000), (0.0003, 0.001), (0.1, 0.6), 0.7)
    elif kind == "stone":
        put(y, modes(r, [310, 620, 1130, 1900], [0.010, 0.007, 0.005, 0.003], [0.7, 0.5, 0.35, 0.25], 0.1, 0.0004, 0.06), 0.004, 0.6)
        put(y, bp(r.white(0.16), 1400, 6500) * bell(0.16, 0.05, 0.02, 0.03), toe - 0.04, 0.10)
        y += 0.28 * crackle(r, 0.62, 16, p, (2500, 7000), (0.0006, 0.002), (0.1, 0.6))
    elif kind == "wood":
        base = r.u(105, 150)
        fs = [base, base * r.u(1.5, 1.8), base * r.u(2.3, 2.8), base * r.u(3.4, 4.2), base * r.u(5, 6.4), r.u(900, 1300)]
        for at, g in ((0.004, 1.0), (toe, r.u(0.4, 0.65))):
            put(y, modes(r, fs, [0.07, 0.05, 0.035, 0.022, 0.014, 0.007], [1, 0.75, 0.55, 0.42, 0.3, 0.2], 0.4, 0.0010, 0.02), at, 0.85 * g)
        y += 0.10 * crackle(r, 0.62, 12, p, (1500, 5000), (0.0006, 0.002), (0.1, 0.6))
    elif kind == "carpet":
        put(y, bp(r.white(0.22), 160, 900) * bell(0.22, 0.05, 0.03, 0.05), 0, 0.22)
        put(y, bp(r.white(0.3), 1800, 6000) * bell(0.3, 0.10, 0.05, 0.05), 0, 0.03)
    elif kind == "metal":
        base = r.u(190, 260)
        fs = [base * k for k in (1, 1.61, 2.37, 3.42, 4.9, 6.6, 9.1)]
        for at, g in ((0.004, 1.0), (toe, r.u(0.35, 0.6))):
            put(y, modes(r, fs, [0.16, 0.13, 0.11, 0.08, 0.05, 0.04, 0.025], [0.8, 0.8, 0.6, 0.5, 0.35, 0.25, 0.2], 0.55, 0.0005, 0.03), at, 0.7 * g)
    elif kind == "glass":
        y += 0.9 * crackle(r, 0.62, 58, p, (2600, 9500), (0.002, 0.011), (0.1, 0.8), 0.08)
        y += 0.4 * crackle(r, 0.62, 30, p, (1200, 3000), (0.001, 0.004), (0.1, 0.8), 0.5)
    elif kind == "water":
        put(y, bp(r.white(0.5), 500, 5500) * bell(0.5, 0.05, 0.02, 0.10) * r.wander(0.5, 40, 0.3, 1), 0, 0.55)
        for _ in range(9):
            x = t(0.05)
            put(y, np.sin(TAU * np.cumsum(r.u(420, 1100) * (1 + x * 14)) / SR) * np.exp(-x / 0.011), r.u(0.03, 0.42), r.u(0.1, 0.4))
    y = presence(y, {"dirt": 8, "leaves": 6, "moss": 12, "mud": 7, "gravel": 5, "sand": 6, "stone": 7, "wood": 9, "carpet": 13, "metal": 6, "glass": 4, "water": 4}[kind])
    return level(fade(y, 0.001, 0.08), {"moss": -30, "carpet": -29, "sand": -28, "mud": -25, "dirt": -24, "stone": -23, "leaves": -22, "wood": -20, "gravel": -20, "water": -20, "metal": -19, "glass": -19}[kind])


def cloth(r):
    sec = r.u(0.22, 0.4)
    y = bp(r.white(sec), 500, 4200) * bell(sec, sec * r.u(0.3, 0.5), sec * 0.18, sec * 0.22) * r.wander(sec, 45, 0.35, 1)
    return level(fade(y, 0.01, 0.05), -34)


# ------------------------------------------------------------------ breath
def breath(r, way, hard, shiver=0.0, voice=0.0):
    """way: 'in' or 'out'; hard: 0 asleep .. 1 spent"""
    sec = (1.25 if way == "in" else 1.5) * (1 - 0.62 * hard) * r.u(0.92, 1.1)
    m = n(sec)
    air = r.white(sec) * 0.7 + r.pink(sec) * 0.6
    if way == "in":
        # the throat opens as you draw: brighter, and it stops short
        f1 = np.linspace(430, 560 + 120 * hard, m)
        f2 = np.linspace(1500, 1880, m)
        shape = throat(air, [(f1, 190, 0.8), (f2, 330, 1.0), (2850, 420, 0.75), (4300, 900, 0.5)])
        e = np.clip(np.linspace(0, 1.55, m), 0, 1) ** 0.8 * np.clip((sec - t(sec)[:m]) / (0.05 + 0.10 * (1 - hard)), 0, 1)
    else:
        f1 = np.linspace(720 + 60 * hard, 520, m)
        f2 = np.linspace(1240, 1080, m)
        shape = throat(air, [(f1, 210, 1.0), (f2, 260, 0.9), (2500, 420, 0.5), (3700, 800, 0.3)])
        e = np.clip(t(sec)[:m] / (0.03 + 0.10 * (1 - hard)), 0, 1) * np.exp(-t(sec)[:m] / (sec * 0.42))
    y = shape + bp(air, 180, 480) * 0.10
    y = y * e * r.wander(sec, 9, 0.72, 1)[:m]
    if shiver:
        rate = r.u(8.5, 11)
        ph = np.cumsum(rate * (1 + 0.15 * r.wander(sec, 6)[:m])) / SR
        y *= 1 - shiver * (0.5 + 0.5 * np.sin(TAU * ph))
    if voice:
        f0 = (r.u(92, 112) * (1 + 0.10 * np.linspace(1, -1, m)))
        g = throat(glottal(r, f0, 0.5), [(620, 110, 1.0), (1080, 140, 0.6), (2400, 300, 0.2)])
        y = y / np.std(y) + voice * g / (np.std(g) + 1e-9) * e
    return level(fade(y, 0.012, 0.06), -36 + 15 * hard)


def gasp(r):
    sec = r.u(0.5, 0.72)
    m = n(sec)
    air = r.white(sec)
    y = throat(air, [(np.linspace(520, 780, m), 170, 0.9), (np.linspace(1650, 2250, m), 300, 1.0), (3100, 450, 0.7)])
    f0 = np.linspace(r.u(190, 240), r.u(300, 360), m)
    v = throat(glottal(r, f0, 0.8), [(600, 120, 1), (1900, 220, 0.6)])
    y = y / np.std(y) + 0.25 * v / np.std(v)
    e = np.clip(np.linspace(0, 1.9, m), 0, 1) ** 0.6 * np.clip((sec - t(sec)[:m]) / 0.06, 0, 1)
    out = np.concatenate([y * e, np.zeros(n(0.10)), breath(r, "out", 0.75) * 9])
    return level(fade(out, 0.004, 0.05), -17)


def cough(r):
    y = np.zeros(n(1.5))
    at = 0.02
    for k in range(r.g.integers(2, 4)):
        sec = r.u(0.20, 0.30)
        m = n(sec)
        air = r.white(sec) * env(sec, 0.004, 0.05)
        v = glottal(r, np.linspace(r.u(170, 210), 95, m), 0.9) * env(sec, 0.006, 0.07)
        x = throat(air / np.std(air) + 0.9 * v / np.std(v), [(650, 160, 1), (1250, 220, 0.8), (2700, 400, 0.6), (4200, 900, 0.35)])
        put(y, x / np.max(np.abs(x)), at, 1 - 0.18 * k)
        at += sec + r.u(0.07, 0.16)
    return level(fade(y, 0.002, 0.1), -14)


def grunt(r, hard):
    sec = r.u(0.24, 0.4) * (1 + 0.6 * hard)
    m = n(sec)
    f0 = r.u(105, 128) * (1 + (0.25 + 0.5 * hard) * np.exp(-np.linspace(0, 5, m))) * (1 + 0.02 * r.wander(sec, 20)[:m])
    v = glottal(r, f0, 0.35 + 0.5 * hard)
    a = r.white(sec)
    x = throat(v / np.std(v) + (0.22 + 0.3 * hard) * a, [(np.linspace(600, 470, m), 110, 1), (np.linspace(1150, 980, m), 150, 0.7), (2550, 260, 0.3), (3500, 380, 0.2)])
    x *= np.clip(t(sec)[:m] / 0.018, 0, 1) * np.clip((sec - t(sec)[:m]) / (sec * 0.6), 0, 1) ** 0.8
    return level(fade(drive(x / np.max(np.abs(x)), 1.6), 0.003, 0.05), -21 + 7 * hard)


def heart(r):
    y = np.zeros(n(0.6))
    for at, f, g in ((0.01, 58, 1), (0.20, 74, 0.55)):
        put(y, thump(r, f * 1.7, f, 0.055, 0.3), at, g)
        put(y, bp(r.white(0.08), 90, 420) * env(0.08, 0.004, 0.02), at, g * 0.22)  # what a phone speaker can carry of it
    return level(presence(y, 20, 22), -19)


def growl_stomach(r):
    sec = r.u(1.0, 1.9)
    m = n(sec)
    f = 130 + 260 * r.wander(sec, 5, 0, 1)[:m] ** 1.5
    y = np.sin(TAU * np.cumsum(f) / SR) * r.wander(sec, 16, 0, 1)[:m] ** 3
    y += moving(r.white(sec), f * 2.1, 90) * r.wander(sec, 11, 0, 1)[:m] ** 2 * 1.4
    return level(fade(lp(y, 1500) * bell(sec, sec * 0.45, sec * 0.25, sec * 0.25), 0.05, 0.1), -27)


def chatter(r):
    y = np.zeros(n(1.1))
    at = 0.0
    while at < 1.0:
        put(y, grain(r, r.u(2300, 3300), 0.0022, 0.35), at, r.u(0.4, 1))
        put(y, grain(r, r.u(900, 1300), 0.003, 0.4), at, r.u(0.3, 0.6))
        at += 1 / r.u(9, 13) if r.u() < 0.92 else r.u(0.15, 0.25)
    return level(y, -31)


# ------------------------------------------------------------------ the Set
def stone_body(r, size):
    """what hardened marrow rings like. size 1 = a rib, 2 = a thigh, 4 = a slab"""
    b = 1500 / size
    return [(b * k * r.u(0.96, 1.04), d / size ** 0.2, g) for k, d, g in ((0.36, 0.020, 0.7), (0.62, 0.016, 0.9), (1.0, 0.012, 1.0), (1.71, 0.008, 0.75), (2.45, 0.006, 0.5), (3.6, 0.004, 0.35))]


def grind(r, sec, slow, fast, size, arch=True):
    m = n(sec)
    rate = slow + (fast - slow) * r.wander(sec, 5, 0, 1)[:m] ** 1.4
    lv = r.wander(sec, 7, 0.25, 1)[:m]
    y = creak(r, sec, rate, stone_body(r, size), 0.8, 0.22, lv)
    grit = crackle(r, sec, int(90 * sec), lambda: r.u(), (1800, 6500), (0.0005, 0.002), (0.05, 0.5), 0.5) * lv
    y = y / (np.std(y) + 1e-9) + 0.55 * grit / (np.std(grit) + 1e-9)
    return y * (np.sin(np.pi * np.linspace(0.04, 0.98, m)) ** 0.7 if arch else 1)


def hollow(r, sec, f, wob=0.12, width=0.05):
    """air going through something with no reason to be hollow"""
    m = n(sec)
    ff = f * (1 + wob * r.wander(sec, 3.2)[:m])
    air = r.white(sec)
    y = moving(air, ff, f * width) + 0.45 * moving(air, ff * 2.02, f * width * 1.6) + 0.22 * moving(air, ff * 3.05, f * width * 2.4)
    return y / np.std(y)


def fresh_voice(r, mood):
    """still has a throat, and isn't using it properly"""
    sec = {"idle": r.u(1.0, 1.9), "alert": r.u(0.7, 1.1), "chase": r.u(0.6, 1.0), "attack": r.u(0.42, 0.62), "hurt": r.u(0.28, 0.45), "die": r.u(1.5, 2.1)}[mood]
    m = n(sec)
    x = np.linspace(0, 1, m)
    f0 = {"idle": 58 + 26 * r.wander(sec, 4)[:m], "alert": 95 + 190 * x ** 1.5, "chase": 170 + 90 * r.wander(sec, 7)[:m], "attack": 330 * np.exp(-x * 1.1) + 60 * r.wander(sec, 12)[:m], "hurt": 300 * np.exp(-x * 1.8) + 60, "die": 170 * np.exp(-x * 2.2) + 34}[mood]
    v = glottal(r, np.clip(f0, 24, 700), {"idle": 0.95, "alert": 0.8, "chase": 0.85, "attack": 0.8, "hurt": 0.9, "die": 1.0}[mood], 0.5)
    v = v / (np.std(v) + 1e-9) + 0.55 * r.white(sec)[:m]
    open_ = {"idle": 0.25, "alert": 0.5, "chase": 0.8, "attack": 1.0, "hurt": 0.7, "die": 0.35}[mood]
    drift = r.wander(sec, 5)[:m]
    y = throat(v, [(420 + 360 * open_ + 90 * drift, 120, 1.0), (1050 + 320 * open_ - 220 * drift, 170, 0.85), (2450 + 200 * drift, 280, 0.55), (3450, 420, 0.4)])
    y = y / np.std(y)
    # roughness between 30 and 90 a second is what makes a scream unbearable
    rr = {"idle": 24, "alert": 38, "chase": 52, "attack": 68, "hurt": 60, "die": 22}[mood]
    y *= 1 - 0.55 * (0.5 + 0.5 * np.sin(TAU * np.cumsum(rr * (1 + 0.3 * r.wander(sec, 14)[:m])) / SR))
    wet = crackle(r, sec, int(26 * sec), lambda: r.u(), (900, 3400), (0.001, 0.004), (0.1, 0.7), 0.5)
    y += 0.35 * wet / (np.std(wet) + 1e-9)
    if mood in ("idle", "die"):
        y *= np.where(r.wander(sec, 9)[:m] > -0.35, 1, 0.12)  # catches, and starts again
    shape = np.clip(x / 0.06, 0, 1) * np.clip((1 - x) / (0.55 if mood == "die" else 0.28), 0, 1) ** 0.8
    return level(fade(drive(y * shape / 3.2, 1.8), 0.005, 0.06), {"idle": -27, "alert": -19, "chase": -18, "attack": -13, "hurt": -17, "die": -19}[mood])


def resident_voice(r, mood):
    """more stone than throat: grinding, with air moving through it"""
    sec = {"idle": r.u(1.5, 2.6), "alert": r.u(1.1, 1.6), "chase": r.u(0.9, 1.4), "attack": r.u(0.55, 0.8), "hurt": r.u(0.35, 0.55), "die": r.u(1.8, 2.6)}[mood]
    m = n(sec)
    x = np.linspace(0, 1, m)
    slow, fast = {"idle": (9, 26), "alert": (16, 60), "chase": (24, 85), "attack": (50, 170), "hurt": (60, 180), "die": (40, 7)}[mood]
    g = grind(r, sec, slow, fast, r.u(1.7, 2.4))
    air = hollow(r, sec, {"idle": 235, "alert": 330, "chase": 300, "attack": 410, "hurt": 380, "die": 210}[mood] * r.u(0.9, 1.12), 0.16)
    chest = throat(glottal(r, 44 + 20 * r.wander(sec, 5)[:m], 1.0), [(150, 50, 1), (330, 70, 0.8), (720, 120, 0.4)])
    y = g / np.std(g) + 0.42 * air * r.wander(sec, 6, 0.2, 1)[:m] + 0.7 * chest / (np.std(chest) + 1e-9)
    shape = np.clip(x / (0.18 if mood == "idle" else 0.05), 0, 1) * np.clip((1 - x) / 0.3, 0, 1) ** 0.8
    return level(fade(drive(y * shape / 3.4, 1.7), 0.006, 0.08), {"idle": -27, "alert": -20, "chase": -19, "attack": -14, "hurt": -18, "die": -19}[mood])


def doorman_voice(r, mood):
    """a house settling, if a house could want something"""
    sec = {"idle": r.u(2.6, 3.6), "alert": r.u(1.8, 2.4), "attack": r.u(0.9, 1.3), "hurt": r.u(0.6, 0.9), "die": r.u(3.0, 3.8)}[mood]
    m = n(sec)
    x = np.linspace(0, 1, m)
    slow, fast = {"idle": (5, 13), "alert": (8, 26), "attack": (16, 70), "hurt": (24, 60), "die": (22, 4)}[mood]
    g = grind(r, sec, slow, fast, r.u(3.6, 4.6))
    air = hollow(r, sec, {"idle": 92, "alert": 118, "attack": 150, "hurt": 140, "die": 84}[mood], 0.10, 0.07)
    timber = creak(r, sec, 14 + 30 * r.wander(sec, 3, 0, 1)[:m], [(210, 0.05, 1), (385, 0.04, 0.8), (640, 0.03, 0.6), (1120, 0.015, 0.4)], 0.4, 0.05, r.wander(sec, 4, 0, 1)[:m])
    y = g / np.std(g) + 0.8 * air + 0.55 * timber / (np.std(timber) + 1e-9)
    shape = np.clip(x / 0.12, 0, 1) * np.clip((1 - x) / 0.35, 0, 1) ** 0.8
    return level(fade(drive(y * shape / 3.0, 1.6), 0.01, 0.12), {"idle": -24, "alert": -18, "attack": -12, "hurt": -16, "die": -17}[mood])


def slab(r, size, long=1.0, spread=0.05):
    """one plate, struck: what `chip` hits, without whatever hit it"""
    b = stone_body(r, size)
    return modes(r, [f for f, _, _ in b], [d * long for _, d, _ in b], [g for _, _, g in b], 0.3, 0.0003, spread)


def crusted_voice(r, mood):
    """a voice inside a skull that has closed over. It goes round in there before any of it gets out, and the plates
    shift against each other while it does"""
    sec = {"idle": r.u(1.9, 2.8), "alert": r.u(1.3, 1.7), "chase": r.u(1.1, 1.5), "charge": r.u(1.7, 2.0), "attack": r.u(0.7, 0.95), "hurt": r.u(0.4, 0.6), "die": r.u(2.4, 3.0)}[mood]
    m = n(sec)
    x = np.linspace(0, 1, m)
    f0 = {"idle": 40 + 9 * r.wander(sec, 3)[:m], "alert": 44 + 34 * x ** 1.4, "chase": 54 + 14 * r.wander(sec, 6)[:m], "charge": 46 + 84 * x ** 1.5 + 8 * r.wander(sec, 9)[:m],
          "attack": 112 * np.exp(-x * 0.7) + 14 * r.wander(sec, 11)[:m], "hurt": 120 * np.exp(-x * 1.5) + 34, "die": 58 * np.exp(-x * 1.5) + 24}[mood]
    # the breath behind it: long and slow, or in heaves
    heave = {"idle": np.sin(np.pi * np.clip(x * 1.15, 0, 1)) ** 1.2, "chase": 0.25 + 0.75 * np.abs(np.sin(np.pi * x * r.g.integers(2, 4))) ** 0.7, "charge": 0.3 + 0.7 * x ** 0.8}.get(mood, np.ones(m))
    v = glottal(r, np.clip(f0, 20, 300), {"idle": 1.0, "alert": 0.8, "chase": 0.8, "charge": 0.55, "attack": 0.6, "hurt": 0.7, "die": 1.0}[mood], 0.4)
    v = (v / (np.std(v) + 1e-9) + {"idle": 1.5, "die": 1.1}.get(mood, 0.6) * r.pink(sec, 0.3)[:m]) * heave
    # not a mouth: the inside of a pot
    k = r.u(0.92, 1.08)
    y = throat(v, [(182 * k, 30, 1.0), (418 * k, 46, 0.95), (815 * k, 80, 0.6), (1540 * k, 170, 0.3), (2650 * k, 320, 0.14)])
    y = y / np.std(y)
    # and the whole skull buzzes when it's loud
    if mood in ("charge", "attack", "alert"):
        buzz = hp(drive(y * 2.2, 3), 1100)
        y += {"charge": 0.5, "attack": 0.6, "alert": 0.25}[mood] * buzz / np.std(buzz) * np.clip(heave, 0, 1) * (0.4 + 0.6 * x)
    # plate on plate, faster as it gets going
    count = {"idle": 3, "alert": 5, "chase": 6, "charge": 15, "attack": 5, "hurt": 4, "die": 11}[mood]
    for i in range(count):
        u = {"charge": ((i + r.u(0, 0.8)) / count) ** 0.62, "die": 0.35 + 0.65 * r.u() ** 0.7}.get(mood, r.u(0.04, 0.9))
        put(y, slab(r, r.u(2.2, 3.8), 1.3), u * sec, r.u(0.9, 2.3) * (0.6 if mood in ("idle", "chase") else 1))
    g = grind(r, sec, *{"idle": (4, 12), "alert": (10, 34), "chase": (12, 40), "charge": (14, 90), "attack": (40, 120), "hurt": (40, 110), "die": (30, 5)}[mood], r.u(2.8, 3.6))
    y += {"idle": 0.3, "alert": 0.5, "chase": 0.35, "charge": 0.45}.get(mood, 0.5) * g / np.std(g)
    shape = np.clip(x / {"idle": 0.2, "charge": 0.1}.get(mood, 0.05), 0, 1) * np.clip((1 - x) / {"charge": 0.08, "die": 0.4}.get(mood, 0.25), 0, 1) ** 0.8
    return level(fade(drive(y * shape / 3.2, 1.7), 0.006, 0.09), {"idle": -26, "alert": -19, "chase": -19, "charge": -12, "attack": -13, "hurt": -17, "die": -18}[mood])


def cane(r, long=1.0):
    """a finger grown to the length of a walking stick: bone, dry, with nothing in it"""
    f = r.u(880, 1060) / long
    return modes(r, [f, f * 2.76, f * 5.4, f * 8.9], [0.022, 0.012, 0.006, 0.003], [1, 0.75, 0.45, 0.25], 0.14, 0.00025, 0.04)


def dowser_tap(r, on):
    """one finger's end, coming down on something"""
    y = np.zeros(n(0.55 if on == "metal" else 0.32))
    put(y, cane(r), 0.002, 0.5 if on != "soft" else 0.16)
    if on == "soft":
        put(y, bp(cane(r, 1.2), 700, 2600), 0.002, 0.5)
    if on == "wood":
        b = r.u(196, 232)  # the room under the boards
        put(y, modes(r, [b, b * 1.94, b * 3.2, b * 5.1, b * 8.4], [0.055, 0.038, 0.022, 0.012, 0.006], [1, 0.85, 0.7, 0.45, 0.25], 0.3, 0.0006, 0.03), 0.002, 1.0)
        put(y, sole(r, 700, 5200, 0.004, 0.05), 0.002, 0.45)
    elif on == "stone":
        put(y, slab(r, r.u(0.5, 0.66), 1.5, 0.03), 0.002, 0.9)
        put(y, sole(r, 1800, 9000, 0.0025, 0.04), 0.002, 0.6)
    elif on == "metal":
        b = r.u(560, 690)
        put(y, modes(r, [b, b * 2.32, b * 4.1, b * 6.3], [0.16, 0.11, 0.07, 0.04], [0.8, 0.9, 0.6, 0.35], 0.5, 0.0003, 0.03), 0.002, 0.8)
        put(y, sole(r, 1600, 9000, 0.003, 0.04), 0.002, 0.4)
    else:
        put(y, thump(r, 150, 84, 0.028), 0.002, 0.8)
        put(y, sole(r, 260, 1900, 0.010, 0.08), 0.002, 0.8)
    return level(fade(presence(y, 6), 0.0004, 0.05), -19 if on != "soft" else -22)


def dowser_plant(r):
    """all of them put down at once, flat, and then nothing whatever"""
    y = np.zeros(n(0.6))
    for k in range(8):
        at = 0.004 + 0.055 * k / 8 + r.u(0, 0.012)
        put(y, cane(r, r.u(1, 1.25)), at, r.u(0.3, 0.6))
        put(y, thump(r, 170, 96, 0.03), at, r.u(0.3, 0.6))
    put(y, sole(r, 240, 1500, 0.03, 0.2), 0.02, 0.6)
    return level(fade(presence(y, 5), 0.0005, 0.1), -19)


def dowser_voice(r, mood):
    """next to no voice. It never needed one: sniffs, and all those knuckles"""
    sec = {"idle": r.u(0.8, 1.5), "alert": r.u(0.9, 1.2), "attack": r.u(0.6, 0.75), "hurt": r.u(0.35, 0.5), "die": r.u(1.8, 2.3)}[mood]
    m = n(sec)
    x = np.linspace(0, 1, m)
    y = np.zeros(m)
    air = r.white(sec)[:m]
    if mood == "idle":
        # in through the nose, in little pulls, and something dry at the back of the throat
        at = 0.03
        while at < sec - 0.2:
            w = r.u(0.07, 0.13)
            q = n(w)
            e = np.sin(np.pi * np.linspace(0, 1, q)) ** 0.8
            i = n(at)
            seg = bp(r.white(w)[:q], r.u(900, 1300), r.u(2600, 3400)) * e
            y[i:i + q] += seg[:max(0, m - i)] / (np.std(seg) + 1e-9) * r.u(0.5, 1)
            at += w + r.u(0.04, 0.22)
        dry = throat(glottal(r, np.full(m, r.u(22, 30)), 1.0), [(700, 90, 1), (1500, 160, 0.7), (2700, 260, 0.4)])
        y += 0.5 * dry / (np.std(dry) + 1e-9) * (r.wander(sec, 5)[:m] > 0.1)
        shape = np.clip(x / 0.03, 0, 1) * np.clip((1 - x) / 0.1, 0, 1)
        return level(fade(y * shape / 3, 0.004, 0.05), -28)
    if mood == "alert":
        # it draws one long breath in, and every knuckle it has goes off, quicker and quicker
        f = 500 + 1500 * x ** 1.6
        y = moving(air, f, 260) + 0.5 * moving(air, f * 1.9, 500)
        y = y / np.std(y) * np.clip(x / 0.15, 0, 1) * np.clip((1 - x) / 0.06, 0, 1)
        thin = throat(glottal(r, 210 + 190 * x ** 2 + 20 * r.wander(sec, 10)[:m], 0.4, 1.0), [(900, 110, 1), (1900, 200, 0.8), (3300, 320, 0.5)])
        y += 0.8 * thin / np.std(thin) * x ** 1.3
        k = r.g.integers(12, 18)
        for i in range(k):
            put(y, cane(r, r.u(0.9, 1.4)), ((i + r.u(0, 0.6)) / k) ** 0.6 * sec * 0.97, r.u(1.5, 3.6))
        return level(fade(drive(y / 3.4, 1.5), 0.01, 0.04), -18)
    if mood == "attack":
        # eight hollow rods going through the air, and what's on the end of them
        top = r.u(1050, 1300)
        f = top * (0.4 + 0.6 * np.exp(-((x - 0.55) / 0.22) ** 2))
        reed = sum(moving(air, f * a, 46 * a) * g for a, g in ((1, 1), (1.19, 0.8), (1.52, 0.6), (2.03, 0.4)))
        reed = reed / np.std(reed) * np.exp(-((x - 0.55) / 0.26) ** 2)
        wind = moving(air, f * 0.6, 420)
        wind = wind / np.std(wind) * np.exp(-((x - 0.55) / 0.22) ** 2)
        cry = throat(glottal(r, 390 * np.exp(-x * 0.5) + 60 * r.wander(sec, 14)[:m], 0.75, 0.6), [(1150, 130, 1), (2300, 220, 0.9), (3700, 380, 0.5)])
        cry = cry / np.std(cry) * np.clip(x / 0.1, 0, 1) * np.clip((1 - x) / 0.35, 0, 1)
        y = 0.9 * reed + 0.9 * wind + 0.75 * cry
        for _ in range(5):
            put(y, cane(r), r.u(0.5, 0.95) * sec, r.u(1, 2.4))
        return level(fade(drive(y / 3, 1.6), 0.005, 0.06), -14)
    if mood == "hurt":
        cry = throat(glottal(r, 430 * np.exp(-x * 1.2) + 90, 0.7, 0.8), [(1050, 130, 1), (2200, 220, 0.8), (3500, 380, 0.5)])
        y = cry / np.std(cry) * np.clip(x / 0.03, 0, 1) * np.clip((1 - x) / 0.5, 0, 1)
        for _ in range(9):
            put(y, cane(r, r.u(0.9, 1.3)), 0.02 + abs(r.nrm(0.14)), r.u(1.4, 3.4))
        return level(fade(drive(y / 3, 1.5), 0.003, 0.05), -17)
    # die: the breath goes, and then all the sticks fall over
    f = 1300 * np.exp(-x * 1.3) + 260
    y = moving(air, f, 240)
    y = y / np.std(y) * np.clip(x / 0.05, 0, 1) * np.clip((0.75 - x) / 0.55, 0, 1)
    thin = throat(glottal(r, 260 * np.exp(-x * 2) + 40, 0.9, 0.8), [(800, 110, 1), (1700, 200, 0.7), (3000, 320, 0.4)])
    y += 0.8 * thin / np.std(thin) * np.clip((0.6 - x) / 0.5, 0, 1)
    for i in range(26):
        put(y, cane(r, r.u(0.85, 1.4)), sec * np.clip(0.42 + abs(r.nrm(0.19)), 0, 0.97), r.u(1, 3.4) * (1 - 0.02 * i))
    return level(fade(drive(y / 3.2, 1.5), 0.005, 0.12), -18)


def plate_tink(r):
    """an edge, skating off"""
    y = np.zeros(n(0.5))
    b = r.u(2050, 2500)
    put(y, modes(r, [b, b * 1.54, b * 2.31, b * 3.4], [0.13, 0.09, 0.06, 0.03], [0.8, 1, 0.7, 0.4], 0.45, 0.0002, 0.03), 0.002, 0.65)  # the steel
    put(y, slab(r, r.u(2.0, 2.8), 1.2), 0.002, 1.0)  # what it hit
    q = 0.12
    drag = r.white(q) * np.linspace(1, 0, n(q)) ** 1.5
    drag = moving(drag, np.linspace(5200, 2600, len(drag)), 1500)
    put(y, drag / (np.std(drag) + 1e-9), 0.006, 0.28)
    y += 0.25 * crackle(r, 0.5, 20, lambda: 0.04 + abs(r.nrm(0.16)), (2200, 8000), (0.0006, 0.002), (0.1, 0.7), 0.4)
    return level(fade(y, 0.0003, 0.06), -15)


def plate_hit(r):
    """something heavy on it: it holds, this time"""
    y = np.zeros(n(0.6))
    put(y, slab(r, r.u(3.0, 4.2), 2.0), 0.002, 1.0)
    put(y, slab(r, r.u(1.6, 2.2), 1.4), 0.004, 0.55)
    put(y, thump(r, 190, 82, 0.045), 0.002, 1.1)
    put(y, sole(r, 700, 6000, 0.008, 0.08), 0.002, 0.7)
    y += 0.4 * crackle(r, 0.6, 34, lambda: 0.05 + abs(r.nrm(0.2)), (1300, 6500), (0.0008, 0.003), (0.1, 0.8), 0.4)
    return level(fade(presence(y, 5), 0.0004, 0.08), -14)


def plate_break(r):
    """and this time it doesn't. The crack, and then all of it coming down"""
    y = np.zeros(n(1.5))
    put(y, slab(r, r.u(3.2, 4.4), 2.4), 0.002, 1.0)
    put(y, thump(r, 210, 64, 0.06), 0.002, 1.2)
    q = 0.16  # tearing along its length
    rip = crackle(r, q, 60, lambda: r.u() ** 0.8, (900, 5200), (0.001, 0.005), (0.3, 1.0), 0.45)
    put(y, rip / (np.std(rip) + 1e-9), 0.004, 0.42)
    at = 0.22
    for _ in range(r.g.integers(7, 11)):
        at += r.u(0.03, 0.17)
        put(y, slab(r, r.u(1.2, 3.4), 1.4), at, r.u(0.25, 0.8) * max(0.2, 1 - at / 1.5))
        put(y, sole(r, 400, 4000, 0.008, 0.06), at, 0.25)
    y += 0.5 * crackle(r, 1.5, 120, lambda: 0.04 + abs(r.nrm(0.26)), (1100, 6500), (0.0008, 0.004), (0.1, 0.8), 0.4)
    return level(fade(presence(y, 5), 0.0004, 0.2), -11)


def tick(r):
    """a joint that has set, moving anyway"""
    y = np.zeros(n(0.3))
    for k in range(r.g.integers(1, 4)):
        b = stone_body(r, r.u(0.8, 1.6))
        put(y, modes(r, [f for f, _, _ in b], [d for _, d, _ in b], [g for _, _, g in b], 0.1, 0.0002, 0.05), 0.004 + k * r.u(0.025, 0.07), r.u(0.4, 1))
    y += 0.3 * crackle(r, 0.3, 10, lambda: r.u(0, 0.6), (2000, 7000), (0.0005, 0.0018), (0.1, 0.6), 0.5)
    return level(fade(y, 0.0005, 0.03), -24)


def chip(r, big):
    """a plate being hit; big = it gives"""
    y = np.zeros(n(0.75 if big else 0.4))
    b = stone_body(r, r.u(1.4, 2.4))
    put(y, modes(r, [f for f, _, _ in b], [d * 1.7 for _, d, _ in b], [g for _, _, g in b], 0.2, 0.0003, 0.04), 0.002, 1.0)
    put(y, thump(r, 210, 110, 0.03), 0.002, 0.8)
    put(y, sole(r, 900, 7000, 0.009, 0.08), 0.002, 0.7)
    if big:
        put(y, modes(r, [f * 0.8 for f, _, _ in b], [d * 2 for _, d, _ in b], [g for _, _, g in b], 0.2, 0.0003, 0.08), 0.03, 0.9)
        y += 0.75 * crackle(r, 0.75, 70, lambda: 0.05 + abs(r.nrm(0.28)), (1200, 6500), (0.001, 0.005), (0.1, 0.9), 0.35)
    else:
        y += 0.35 * crackle(r, 0.4, 22, lambda: 0.05 + abs(r.nrm(0.25)), (1800, 7500), (0.0006, 0.003), (0.1, 0.7), 0.4)
    return level(fade(y, 0.0004, 0.05), -13 if big else -16)


# ------------------------------------------------------------------ hands, wood and iron
def whoosh(r, weight):
    """weight 0 a stick .. 1 a sledgehammer"""
    sec = 0.24 + 0.26 * weight
    m = n(sec)
    x = np.linspace(0, 1, m)
    top = 2100 * 0.28 ** weight * r.u(0.9, 1.1)
    f = top * (0.45 + 0.55 * np.exp(-((x - 0.55) / 0.2) ** 2))
    a = r.white(sec)[:m]
    y = moving(a, f, f.max() * 0.35) + 0.4 * moving(a, f * 2.1, f.max() * 0.8) * (1 - weight * 0.5)
    y *= np.exp(-((x - 0.55) / 0.19) ** 2)
    return level(fade(y, 0.01, 0.03), -24 + 4 * weight)


def nail_hit(r, depth):
    """depth 0 just started (rings high) .. 1 home (all wood)"""
    y = np.zeros(n(0.4))
    f = r.u(2300, 2900) * (1 + 0.55 * depth)
    put(y, modes(r, [f, f * 1.52, f * 2.31], [0.05 * (1 - 0.75 * depth), 0.03 * (1 - 0.6 * depth), 0.015], [0.8, 0.5, 0.3], 0.3, 0.0002, 0.01), 0.002, 0.75 - 0.4 * depth)
    base = r.u(150, 190)
    put(y, modes(r, [base, base * 1.7, base * 2.9, base * 4.6], [0.06, 0.04, 0.022, 0.012], [1, 0.8, 0.6, 0.4], 0.3, 0.0007, 0.03), 0.002, 0.55 + 0.6 * depth)
    put(y, sole(r, 1500, 9000, 0.004, 0.03), 0.002, 0.6)
    put(y, thump(r, 190, 88, 0.03), 0.002, 0.4 + 0.5 * depth)
    return level(fade(presence(y, 6), 0.0003, 0.04), -12)


def nail_squeal(r):
    """iron being drawn out of dry timber"""
    sec = r.u(0.45, 0.9)
    m = n(sec)
    x = np.linspace(0, 1, m)
    f = r.u(620, 900) * (1 + 0.5 * x + 0.10 * r.wander(sec, 9)[:m])
    y = creak(r, sec, f, [(1250, 0.006, 1), (2380, 0.005, 0.9), (3650, 0.004, 0.6), (420, 0.02, 0.6)], 0.9, 0.03, r.wander(sec, 11, 0.1, 1)[:m] ** 1.5)
    return level(fade(y * np.clip(x / 0.1, 0, 1), 0.004, 0.02), -17)


def groan(r, size):
    """a board or a door under load"""
    sec = r.u(0.6, 1.3)
    m = n(sec)
    b = 330 / size
    rate = 22 + 70 * r.wander(sec, 4, 0, 1)[:m] ** 1.6
    y = creak(r, sec, rate, [(b, 0.045, 0.9), (b * 1.83, 0.035, 1), (b * 2.9, 0.022, 0.8), (b * 4.4, 0.012, 0.6), (b * 7.1, 0.006, 0.35)], 0.55, 0.06, r.wander(sec, 6, 0.1, 1)[:m])
    return level(fade(y * np.sin(np.pi * np.linspace(0.05, 1, m)) ** 0.5, 0.01, 0.05), -21)


def click(r):
    y = np.zeros(n(0.12))
    put(y, modes(r, [2100, 3400, 5200], [0.004, 0.003, 0.002], [1, 0.7, 0.5], 0.03, 0.0001, 0.05), 0.001, 0.8)
    put(y, modes(r, [1700, 2900], [0.005, 0.003], [1, 0.6], 0.03, 0.0001, 0.05), r.u(0.022, 0.034), 1.0)
    return level(y, -24)


def rattle(r):
    """a head that has worked loose on its handle"""
    y = np.zeros(n(0.32))
    at = 0.003
    while at < 0.24:
        put(y, modes(r, [r.u(700, 1100), r.u(1800, 2600), r.u(3300, 4300)], [0.012, 0.008, 0.005], [0.8, 0.7, 0.4], 0.08, 0.0003), at, r.u(0.3, 1))
        at += r.u(0.03, 0.07)
    return level(y, -25)


def flesh(r, hard):
    """blunt weight into a body: mostly low, a slap on top, something giving underneath"""
    y = np.zeros(n(0.5))
    put(y, thump(r, 240, 66, 0.05 + 0.03 * hard, 0.35), 0.002, 1.0)
    put(y, bp(r.white(0.1), 220, 1600) * env(0.1, 0.0015, 0.018), 0.002, 0.9)
    put(y, bp(r.white(0.05), 1600, 6000) * env(0.05, 0.0008, 0.006), 0.002, 0.35)
    sq = moving(r.white(0.22), np.linspace(900, 480, n(0.22)), 260) * r.wander(0.22, 60, 0, 1) ** 2 * bell(0.22, 0.05, 0.03, 0.06)
    put(y, sq, 0.01, 1.3)
    if hard > 0.4:
        y += hard * 0.55 * crackle(r, 0.5, 14, lambda: 0.03 + abs(r.nrm(0.06)), (900, 3800), (0.0012, 0.004), (0.2, 1), 0.4)
    return level(fade(drive(presence(y, 7) / np.max(np.abs(y)), 1.5), 0.0006, 0.08), -13 + 2 * hard)


def spatter(r):
    y = np.zeros(n(0.5))
    for _ in range(18):
        x = t(0.03)
        put(y, bp(r.white(0.03), 900, 5000) * np.exp(-x / 0.004), 0.02 + abs(r.nrm(0.13)), r.u(0.15, 0.7))
    return level(fade(y, 0.001, 0.06), -27)


def knock_big(r):
    """a slab of a hand on a farmhouse door, once"""
    y = np.zeros(n(0.9))
    b = r.u(74, 84)
    put(y, modes(r, [b, b * 1.62, b * 2.55, b * 3.9, b * 6.1, b * 9.4], [0.16, 0.11, 0.075, 0.045, 0.025, 0.012], [1, 0.9, 0.75, 0.55, 0.4, 0.25], 0.8, 0.0012, 0.02), 0.003, 1.0)
    put(y, sole(r, 250, 2600, 0.012, 0.1), 0.003, 0.7)
    y += 0.10 * crackle(r, 0.9, 16, lambda: 0.05 + abs(r.nrm(0.16)), (1500, 5200), (0.0006, 0.002), (0.1, 0.8), 0.5)
    put(y, modes(r, [1450, 2300, 3100], [0.03, 0.02, 0.012], [0.5, 0.4, 0.3], 0.2, 0.0003, 0.05), 0.02 + r.u(0, 0.02), 0.12)  # the latch, answering
    return level(fade(presence(y, 7), 0.0005, 0.12), -11)


def bash(r):
    """forearms into boards: weight, timber, everything loose on the wall"""
    y = np.zeros(n(0.8))
    b = r.u(96, 128)
    put(y, thump(r, 200, 62, 0.06, 0.3), 0.002, 0.8)
    put(y, modes(r, [b, b * 1.5, b * 2.4, b * 3.7, b * 5.6, b * 8.2], [0.12, 0.09, 0.06, 0.04, 0.02, 0.01], [1, 0.9, 0.8, 0.6, 0.5, 0.3], 0.6, 0.0009, 0.05), 0.002, 1.0)
    put(y, sole(r, 300, 4200, 0.010, 0.1), 0.002, 0.8)
    for _ in range(r.g.integers(3, 7)):
        at = 0.03 + abs(r.nrm(0.09))
        put(y, modes(r, [r.u(260, 520), r.u(700, 1200), r.u(1700, 2600)], [0.03, 0.018, 0.008], [0.7, 0.6, 0.35], 0.15, 0.0005), at, r.u(0.1, 0.4))
    return level(fade(presence(y, 7), 0.0005, 0.1), -12)


def thunder(r):
    sec = r.u(7, 9)
    m = n(sec)
    x = t(sec)[:m]
    y = np.zeros(m)
    for k in range(9):
        at = abs(r.nrm(0.9)) + (0 if k < 3 else r.u(0, 3))
        e = bell(sec, at + 0.12, r.u(0.05, 0.15), r.u(0.5, 1.6))[:m]
        y += r.u(0.4, 1) * e * lp(r.white(sec)[:m], r.u(110, 420) * (1 if k else 2.4), 2)
    y = y * r.wander(sec, 7, 0.35, 1)[:m] * np.exp(-x / 3.2)
    return level(fade(presence(y, 14), 0.02, 0.8), -15)


# ------------------------------------------------------------------ guns
def burst(r, sec, bands):
    """noise that dulls as it dies: every band has its own loudness and its own time to go. bands: (lo, hi, gain, decay)"""
    x = t(sec)
    y = np.zeros(len(x))
    for lo, hi, g, d in bands:
        z = bp(r.white(sec)[:len(x)], lo, hi)
        y += g * z / (np.std(z) + 1e-9) * np.exp(-x / d)
    return y


def gunshot(r, kind):
    """the crack, the blast behind it, the thump in your chest and the ground handing it straight back. No room in it: that's the tails"""
    big, snap, low, long = {"gun38": (0.8, 1.0, 118, 0.045), "gun12": (1.35, 0.72, 74, 0.075), "rifle": (1.1, 1.5, 92, 0.062)}[kind]
    sec = 0.75
    x = t(sec)
    y = burst(r, sec, ((90, 260, 1.1 * big, long * 1.5), (260, 700, 1.0 * big, long), (700, 2100, 1.7, long * 0.72), (2100, 6200, 1.6 * snap, long * 0.42), (6200, 15000, 0.9 * snap, long * 0.22)))
    y *= 1 - np.exp(-x / 0.00022)
    y += 5.5 * snap * hp(r.white(sec)[:len(x)], 1400) * np.exp(-x / 0.0011)
    sweep = low * (0.55 + 1.5 * np.exp(-x / 0.018))
    y += 3.4 * big * np.sin(TAU * np.cumsum(sweep) / SR) * np.exp(-x / (long * 1.7)) * (1 - np.exp(-x / 0.0009))
    back = lp(y, 2600) * 0.42
    put(y, back.copy(), r.u(0.009, 0.013))
    put(y, lp(back, 1300) * 0.7, r.u(0.024, 0.034))
    y = drive(norm(y, 1), {"gun38": 2.6, "gun12": 4.2, "rifle": 3.6}[kind])
    # the works of it, ringing after
    put(y, modes(r, (1240, 2130, 3380, 5150), (0.05, 0.036, 0.024, 0.014), (1, 0.8, 0.6, 0.4), 0.3, 0.0004, 0.03), 0.02, 0.035)
    return level(fade(presence(y, 4), 0.0001, 0.2), -7)


def small_shot(r, kind):
    """what isn't quite a gun. A pipe that rings with it; a tube with a flare in it; and a cell of gas behind a nail"""
    if kind == "pipe":
        sec = 0.8
        x = t(sec)
        y = burst(r, sec, ((100, 300, 0.8, 0.05), (300, 800, 1.2, 0.05), (800, 2400, 1.9, 0.034), (2400, 7000, 1.7, 0.02), (7000, 15000, 1.0, 0.01)))
        y *= 1 - np.exp(-x / 0.0002)
        y += 5 * hp(r.white(sec)[:len(x)], 1700) * np.exp(-x / 0.001)
        y += 2.0 * np.sin(TAU * np.cumsum(128 * (0.6 + 1.3 * np.exp(-x / 0.014))) / SR) * np.exp(-x / 0.05)
        put(y, lp(y, 2400) * 0.4, r.u(0.009, 0.013))
        y = drive(norm(y, 1), 3.1)
        put(y, modes(r, (468, 1010, 1705, 2690, 4120), (0.24, 0.17, 0.11, 0.07, 0.04), (0.8, 1, 0.8, 0.5, 0.3), 0.7, 0.0004, 0.03), 0.004, 0.16)
        for k in range(3):  # everything that's only tied on
            put(y, clack(r, STEEL, r.u(0.9, 1.5), 0.6), 0.05 + 0.045 * k + r.u(0, 0.02), 0.07 / (k + 1))
        return level(fade(presence(y, 4), 0.0001, 0.2), -7.5)
    if kind == "flare":
        sec = 0.95
        x = t(sec)
        y = 3.6 * np.sin(TAU * np.cumsum(96 * (0.5 + 1.1 * np.exp(-x / 0.03))) / SR) * np.exp(-x / 0.075) * (1 - np.exp(-x / 0.0012))
        y += burst(r, sec, ((110, 380, 1.5, 0.08), (380, 1200, 1.1, 0.045), (1200, 4200, 0.6, 0.02)))
        y = drive(norm(y, 1), 1.8)
        go = bp(r.white(sec)[:len(x)], 1300, 9000) * np.exp(-x / 0.3) * (1 - np.exp(-x / 0.03)) * (0.7 + 0.3 * np.sin(TAU * 31 * x))
        y += 0.16 * go / (np.abs(go).max() + 1e-9)
        return level(fade(presence(y, 4), 0.0002, 0.3), -9)
    sec = 0.34
    x = t(sec)
    y = burst(r, sec, ((260, 900, 1.0, 0.012), (900, 3000, 1.3, 0.009), (3000, 9000, 1.0, 0.006)))
    y += 2.6 * hp(r.white(sec)[:len(x)], 2200) * np.exp(-x / 0.0008)
    y += 1.3 * np.sin(TAU * 172 * x) * np.exp(-x / 0.013)
    y = drive(norm(y, 1), 2.2)
    put(y, clack(r, STEEL, 1.3, 0.8, 1.2), 0.012, 0.5)
    gas = hp(r.white(0.2), 2600) * np.exp(-t(0.2) / 0.045)
    put(y, gas / (np.abs(gas).max() + 1e-9), 0.03, 0.13)
    put(y, clack(r, STEEL, 0.8, 0.8, 0.7), 0.085, 0.22)
    return level(fade(presence(y, 4), 0.0001, 0.08), -11)


def tipped(r, on):
    """a barrel that hinges, going down, and coming up"""
    if not on:
        return works(r, 0.4, (clack(r, STEEL, 1.2, 0.8), 0, 0.8), (rasp(r, 0.09, 700, 3600), 0.015, 0.16), (clack(r, STEEL, 0.7, 1.2, 0.7), 0.1, 0.7), db=-18)
    return works(r, 0.4, (rasp(r, 0.05, 800, 4200), 0, 0.12), (clack(r, STEEL, 0.66, 1.5, 1.2), 0.06, 1), (clack(r, STEEL, 1.4, 0.7), 0.074, 0.45), db=-15)


def strip_in(r):
    """a strip of nails going up into the slope of it"""
    y = works(r, 0.5, (rasp(r, 0.17, 1500, 7000), 0, 0.3), (clack(r, STEEL, 1.35, 0.9), 0.19, 1), db=-17)
    put(y, crackle(r, 0.17, 26, lambda: r.u(0, 1), (2600, 7600), (0.002, 0.006), (0.05, 0.25), 0.2), 0, 0.06)
    return y


def shot_tail(r, where):
    """what comes back afterwards"""
    sec = {"room": 0.8, "woods": 2.4, "town": 2.6, "open": 3.8}[where]
    x = t(sec)
    if where == "room":
        y = burst(r, sec, ((90, 300, 1.2, 0.16), (300, 1100, 1.0, 0.13), (1100, 3600, 0.7, 0.085), (3600, 8000, 0.35, 0.045))) * r.wander(sec, 60, 0.55, 1)[:len(x)]
        y += 1.6 * modes(r, (58, 87, 131, 176), (0.16, 0.13, 0.1, 0.08), (1, 0.9, 0.7, 0.5), sec, 0.002, 0.05)[:len(x)]
        return level(fade(presence(y, 6), 0.004, 0.2), -11)
    bands, count, first, over, top = {
        "woods": (((110, 420, 1.0, 0.62), (420, 1300, 0.8, 0.42), (1300, 3800, 0.42, 0.22)), 26, 0.04, 0.34, 2400),
        "town": (((110, 420, 0.7, 0.7), (420, 1400, 0.6, 0.5), (1400, 4200, 0.3, 0.26)), 0, 0, 0, 3400),
        "open": (((70, 260, 1.2, 1.25), (260, 800, 0.75, 0.8), (800, 2200, 0.22, 0.32)), 5, 0.5, 0.7, 900),
    }[where]
    y = burst(r, sec, bands) * r.wander(sec, {"woods": 17, "town": 13, "open": 5}[where], 0.35, 1)[:len(x)] * (1 - np.exp(-x / 0.03))

    def slap(f, d):
        return burst(r, 0.3, ((160, f * 0.4, 1, d), (f * 0.4, f, 0.8, d * 0.6))) * (1 - np.exp(-t(0.3) / 0.002))
    for _ in range(count):  # off this trunk and that one; or off the far side of the bay
        at = first + -np.log(r.u(0.02, 1)) * over
        put(y, slap(top * r.u(0.5, 1), r.u(0.012, 0.03) * (3 if where == "open" else 1)), at, 1.5 * np.exp(-at / 0.55))
    if where == "town":  # from one side of the street to the other and back, duller every time
        at, gap = r.u(0.07, 0.1), r.u(0.125, 0.165)
        for k in range(10):
            put(y, slap(3400 * 0.8 ** k + 300, 0.026 + 0.004 * k), at, 3.1 * 0.7 ** k)
            at += gap * r.u(0.82, 1.18)
    return level(fade(presence(y, 7), 0.006, 0.7), -15)


def shot_far(r):
    sec = 3.4
    x = t(sec)
    y = burst(r, sec, ((70, 240, 1.3, 0.2), (240, 700, 0.8, 0.09))) * (1 - np.exp(-x / 0.006)) * 2.2
    y += burst(r, sec, ((80, 300, 0.8, 1.0), (300, 900, 0.4, 0.6))) * r.wander(sec, 6, 0.2, 1)[:len(x)] * (1 - np.exp(-x / 0.12))
    return level(fade(presence(y, 7), 0.002, 0.8), -15)


STEEL = ((610, 0.010, 0.9), (1180, 0.013, 1.0), (1930, 0.012, 0.9), (2870, 0.010, 0.75), (4310, 0.007, 0.55), (6540, 0.004, 0.35))
BRASS = ((3080, 0.042, 1.0), (4870, 0.034, 0.8), (6950, 0.022, 0.6), (9400, 0.013, 0.35))
HULL = ((540, 0.010, 1.0), (980, 0.009, 0.9), (1720, 0.007, 0.6), (3300, 0.010, 0.25))
WOOD = ((265, 0.016, 1.0), (560, 0.012, 0.9), (1120, 0.008, 0.6), (2150, 0.005, 0.35), (3700, 0.003, 0.2))


def clack(r, of, pitch=1.0, long=1.0, hard=1.0):
    """two small hard things meeting"""
    p = pitch * r.u(0.95, 1.05)
    y = modes(r, [f * p for f, _, _ in of], [d * long for _, d, _ in of], [g for _, _, g in of], 0.25, 0.00025 / hard, 0.03)
    put(y, bp(r.white(0.02), 1500 * p, 9000) * np.exp(-t(0.02) / 0.0016), 0, 0.5 * hard)
    return norm(y, 1)


def rasp(r, sec, lo, hi, rough=90):
    """steel sliding along steel with a bit of rust and old oil in between"""
    x = t(sec)
    y = bp(r.white(sec)[:len(x)], lo, hi) * bell(sec, sec * 0.6, sec * 0.3, sec * 0.25)[:len(x)]
    return norm(y * r.wander(sec, rough, 0.2, 1)[:len(x)], 1)


def works(r, sec, *parts, db=-17):
    y = np.zeros(n(sec))
    for x, at, g in parts:
        put(y, x, at, g)
    return level(fade(presence(y, 5), 0.0004, 0.05), db)


def pump(r, on):
    if on:
        return works(r, 0.42, (rasp(r, 0.085, 500, 4200), 0, 0.3), (clack(r, STEEL, 0.72, 1.5), 0.078, 1), (clack(r, HULL, 0.8), 0.05, 0.3), (clack(r, STEEL, 1.15, 1.1), 0.094, 0.55), db=-14)
    return works(r, 0.42, (clack(r, STEEL, 1.3, 0.7), 0, 0.35), (rasp(r, 0.09, 420, 3600), 0.006, 0.36), (clack(r, STEEL, 0.6, 1.7), 0.088, 1), (clack(r, STEEL, 0.95, 1.2), 0.103, 0.4), db=-14)


def bolt(r, what):
    if what == "up":
        return works(r, 0.3, (rasp(r, 0.045, 900, 5200), 0, 0.3), (clack(r, STEEL, 1.1, 0.8), 0.04, 0.9))
    if what == "back":
        return works(r, 0.42, (rasp(r, 0.12, 700, 4800, 140), 0, 0.42), (clack(r, STEEL, 0.8, 1.5), 0.112, 1), (clack(r, BRASS, 0.9, 0.5), 0.12, 0.2), db=-15)
    if what == "on":
        return works(r, 0.4, (rasp(r, 0.11, 800, 5200, 140), 0, 0.42), (clack(r, BRASS, 0.8, 0.3), 0.05, 0.2), (clack(r, STEEL, 0.75, 1.0), 0.104, 0.8))
    return works(r, 0.3, (rasp(r, 0.04, 900, 4600), 0, 0.25), (clack(r, STEEL, 0.66, 1.1), 0.036, 1), (clack(r, STEEL, 1.4, 0.6), 0.05, 0.3))


def lever(r, on):
    """a loop of iron going down and away, and everything on top sliding back over your thumb; and home again"""
    if on:
        return works(r, 0.4, (rasp(r, 0.075, 650, 4800), 0, 0.3), (clack(r, BRASS, 0.85, 0.35), 0.03, 0.22), (clack(r, STEEL, 0.7, 1.3), 0.075, 1), (clack(r, STEEL, 1.25, 0.7), 0.092, 0.5), db=-14)
    return works(r, 0.4, (clack(r, STEEL, 1.15, 0.6), 0, 0.4), (rasp(r, 0.085, 520, 4200, 130), 0.008, 0.34), (clack(r, STEEL, 0.78, 1.2), 0.086, 0.9), (clack(r, STEEL, 1.6, 0.5), 0.1, 0.35), db=-14.5)


def hauled(r):
    """a leaf off a truck spring that doesn't care to bend, the wire over your fingers, and your own breath held"""
    sec = r.u(0.8, 0.9)
    x = t(sec)
    y = creak(r, sec, np.linspace(r.u(26, 34), r.u(58, 74), len(x)), [(310, 0.02, 1), (690, 0.014, 0.8), (1280, 0.009, 0.5), (2300, 0.005, 0.25)], 0.5, 0.2, bell(sec, sec * 0.75, 0.3, 0.12))
    y = norm(y, 1)
    y += 0.12 * bp(r.white(sec)[:len(x)], 500, 2600) * np.linspace(0.2, 1, len(x))
    return level(fade(presence(y, 4), 0.02, 0.05), -23)


def caught(r):
    """the wire dropping over a steel nut, and staying"""
    y = works(r, 0.35, (clack(r, STEEL, 0.74, 1.0), 0, 1), (clack(r, WOOD, 0.9, 0.8), 0.002, 0.7), (clack(r, STEEL, 1.5, 0.5), 0.016, 0.35), db=-18)
    return y


def twang(r):
    """no bang at all: the string home against its own arms, the plank kicking, and the wire humming about it"""
    sec = 0.6
    x = t(sec)
    y = np.zeros(len(x))
    put(y, thump(r, 210, 92, 0.03, 0.12), 0, 1.0)
    put(y, clack(r, WOOD, 0.7, 1.4), 0.001, 0.8)
    f0 = r.u(104, 116) * (1 + 0.06 * np.exp(-x / 0.03))
    for k, g in ((1, 0.55), (2, 0.42), (3, 0.3), (4, 0.16), (6, 0.08)):
        y += g * np.sin(TAU * np.cumsum(f0 * k * (1 + 0.0009 * k * k)) / SR + r.u(0, 6)) * np.exp(-x / (0.15 / (0.6 + 0.4 * k))) * (1 - np.exp(-x / 0.002))
    put(y, burst(r, 0.14, ((700, 2200, 0.6, 0.03), (2200, 6000, 0.35, 0.016))), 0.002, 0.45)
    return level(fade(presence(y, 5), 0.0004, 0.12), -17)


def laid_on(r):
    """a shaft laid along a plank and slid back until it meets the string"""
    return works(r, 0.45, (clack(r, WOOD, 1.5, 0.5, 0.6), 0, 0.5), (rasp(r, 0.13, 900, 3600, 60), 0.03, 0.2), (clack(r, WOOD, 1.8, 0.45, 0.8), 0.165, 0.7), db=-23)


def wheel(r, what):
    if what == "open":
        return works(r, 0.4, (clack(r, STEEL, 1.5, 0.7), 0, 0.8), (rasp(r, 0.07, 1200, 6000), 0.02, 0.14), (clack(r, STEEL, 0.9, 1.0, 0.6), 0.085, 0.6), db=-19)
    if what == "close":
        return works(r, 0.4, (rasp(r, 0.05, 1200, 6000), 0, 0.12), (clack(r, STEEL, 0.85, 1.3), 0.05, 1), (clack(r, STEEL, 1.7, 0.6), 0.064, 0.5), db=-16)
    if what == "tick":
        return works(r, 0.12, (clack(r, STEEL, 1.9, 0.45, 0.8), 0, 1), db=-24)
    gap = r.u(0.05, 0.07)  # the hammer coming back: one, and two
    return works(r, 0.32, (clack(r, STEEL, 1.55, 0.6), 0, 0.6), (clack(r, STEEL, 1.2, 0.9), gap, 1), (clack(r, STEEL, 2.0, 0.4), gap + 0.011, 0.3), db=-18)


def dry(r):
    """it falls on nothing. There's no quieter loud noise than this one"""
    return works(r, 0.3, (clack(r, STEEL, 1.05, 1.1, 1.4), 0, 1), (clack(r, STEEL, 1.75, 0.8), 0.0045, 0.5), (modes(r, (240, 455), (0.012, 0.01), (1, 0.7), 0.1, 0.0008), 0, 0.7), db=-14)


def strain(r):
    """leaning on something steel that doesn't want to come"""
    sec = r.u(0.45, 0.6)
    x = t(sec)
    y = creak(r, sec, np.linspace(r.u(70, 95), r.u(170, 230), len(x)), [(820, 0.012, 1), (1570, 0.009, 0.8), (2740, 0.006, 0.6), (4600, 0.003, 0.3)], 0.5, 0.16, bell(sec, sec * 0.6, 0.2, 0.12))
    y = norm(y, 1)
    put(y, clack(r, STEEL, 1.2, 0.6, 0.6), sec * 0.86, 0.45)
    return level(fade(presence(y, 5), 0.01, 0.05), -20)


def let_go(r):
    y = works(r, 0.6, (clack(r, STEEL, 0.62, 1.9, 1.3), 0, 1), (clack(r, STEEL, 1.1, 1.4), 0.02, 0.7), (clack(r, BRASS, 0.7, 0.8), 0.045, 0.35), (modes(r, (410, 835, 1270, 1720), (0.12, 0.09, 0.06, 0.04), (0.4, 0.5, 0.4, 0.3), 0.5, 0.001), 0.01, 0.16))
    return level(y, -13)


def dropped(r, of, pitch, soft=False, sec=0.75):
    """an empty coming down: how it bounces depends on what's under it"""
    y = np.zeros(n(sec))
    at, gap, g = 0.0, r.u(0.1, 0.16), 1.0
    for k in range(2 if soft else r.g.integers(4, 7)):
        put(y, clack(r, of, pitch * r.u(0.96, 1.04), 0.5 if soft else 1), at, g * (0.25 if soft else 1))
        if soft:
            put(y, burst(r, 0.06, ((180, 700, 1, 0.012), (700, 3000, 0.5, 0.008))), at, 0.3 * g)
        at += gap
        gap, g = gap * r.u(0.55, 0.72), g * r.u(0.45, 0.62)
    if not soft:  # and rolls
        put(y, crackle(r, 0.25, 14, lambda: r.u(0, 1), (3000 * pitch, 7000 * pitch), (0.002, 0.006), (0.05, 0.25), 0.2), at, 0.5)
    return level(fade(y, 0.0003, 0.06), -26 if soft else -22)


def handful(r, many, sec):
    y = np.zeros(n(sec))
    for _ in range(many):
        at = r.u() ** 1.4 * (sec - 0.35)
        put(y, clack(r, BRASS, r.u(0.8, 1.15), 0.8), at, r.u(0.4, 1))
        put(y, clack(r, BRASS, r.u(0.8, 1.15), 0.6), at + r.u(0.07, 0.13), r.u(0.1, 0.4))
    return level(fade(y, 0.0004, 0.05), -20)


def pocketful(r):
    sec = r.u(0.5, 0.65)
    y = 0.4 * norm(bp(r.white(sec), 500, 3800) * bell(sec, sec * 0.4, 0.12, 0.14) * r.wander(sec, 40, 0.1, 1)[:n(sec)], 1)
    for _ in range(7):
        put(y, clack(r, BRASS, r.u(0.6, 0.85), 0.35, 0.5), r.u(0.05, sec - 0.2), r.u(0.1, 0.5))
    return level(fade(y, 0.02, 0.08), -26)


def seated(r, shell):
    if shell:  # past the lifter, up the tube, and the spring lets it by
        return works(r, 0.4, (norm(bp(r.white(0.13), 600, 3200) * bell(0.13, 0.09, 0.05, 0.03), 1), 0, 0.22), (clack(r, HULL, 1.1), 0.03, 0.3), (clack(r, STEEL, 0.95, 0.8), 0.13, 1), (clack(r, HULL, 0.7), 0.136, 0.5), db=-19)
    return works(r, 0.28, (rasp(r, 0.05, 2000, 8000), 0, 0.12), (clack(r, BRASS, 0.62, 0.22), 0.05, 0.8), (clack(r, STEEL, 1.5, 0.5, 0.7), 0.054, 0.5), db=-22)


def gun_up(r):
    sec = 0.42
    y = 0.6 * norm(bp(r.white(sec), 300, 2600) * bell(sec, 0.14, 0.07, 0.11) * r.wander(sec, 26, 0.2, 1)[:n(sec)], 1)
    for k in range(3):
        put(y, clack(r, STEEL, r.u(1.0, 1.6), 0.5, 0.5), r.u(0.05, 0.27), r.u(0.12, 0.35))
    return level(fade(y, 0.02, 0.08), -26)


def struck_by_shot(r, what):
    if what == "wood":
        y = modes(r, (150, 292, 560, 1130, 2050), (0.05, 0.04, 0.026, 0.014, 0.008), (1, 0.95, 0.8, 0.6, 0.45), 0.6, 0.0004, 0.12)
        y += 1.4 * burst(r, 0.6, ((300, 1200, 0.5, 0.012), (1200, 7000, 0.7, 0.007)))[:len(y)]
        put(y, crackle(r, 0.4, 30, lambda: r.u() ** 2.2, (700, 5200), (0.001, 0.005), (0.1, 0.6)), 0.015, 0.7)
        return level(fade(presence(y, 5), 0.0002, 0.1), -13)
    if what == "metal":
        f = r.u(0.8, 1.25)
        y = modes(r, [k * f for k in (330, 742, 1218, 1975, 3140, 4720)], (0.16, 0.2, 0.17, 0.12, 0.08, 0.05), (0.7, 1, 0.9, 0.8, 0.6, 0.4), 0.9, 0.0002, 0.05)
        y += 1.6 * burst(r, 0.9, ((900, 9000, 0.8, 0.005),))[:len(y)]
        return level(fade(y, 0.0002, 0.2), -13)
    if what == "dirt":
        y = 1.2 * burst(r, 0.7, ((70, 260, 1.1, 0.045), (260, 900, 0.7, 0.03), (900, 4000, 0.4, 0.02)))
        put(y, crackle(r, 0.55, 60, lambda: r.u() ** 1.5, (900, 6500), (0.0008, 0.003), (0.05, 0.45), 0.8), 0.03, 1.6)
        return level(fade(presence(y, 6), 0.0004, 0.15), -16)
    y = burst(r, 0.8, ((500, 1800, 0.6, 0.012), (1800, 9000, 1, 0.006)))
    y += modes(r, (870, 1690, 2950, 4400), (0.014, 0.01, 0.007, 0.005), (1, 0.8, 0.6, 0.4), 0.8, 0.0002, 0.1)[:len(y)] * 1.4
    put(y, crackle(r, 0.65, 45, lambda: r.u() ** 1.6, (1400, 7500), (0.001, 0.004), (0.08, 0.55), 0.5), 0.02, 1.3)
    return level(fade(presence(y, 5), 0.0002, 0.15), -14)


# ------------------------------------------------------------------ the town
def church_bell(r):
    """One blow of a big old bell with a crack in it: every note is two notes that don't quite agree"""
    sec, f0 = 8.5, 226.0 * r.u(0.996, 1.004)
    x = t(sec)
    y = np.zeros(len(x))
    #   ratio, how long it rings, how loud, how far apart its two halves are
    for k, d, g, split in ((0.5, 5.2, 0.62, 0.35), (1.0, 3.4, 0.85, 0.7), (1.19, 3.0, 0.8, 0.9), (1.51, 1.7, 0.35, 1.4), (2.0, 1.9, 1.0, 1.1), (2.51, 0.9, 0.4, 2.2), (2.67, 0.8, 0.34, 2.6), (3.01, 0.75, 0.42, 1.9),
                           (4.1, 0.5, 0.36, 3.4), (5.35, 0.32, 0.26, 4.1), (6.7, 0.2, 0.2, 5), (8.2, 0.13, 0.15, 7)):
        f = f0 * k
        a = np.exp(-x / d) * (1 - np.exp(-x / 0.0012))
        y += g * a * (np.sin(TAU * f * x + r.u(0, TAU)) + 0.62 * np.sin(TAU * (f + split) * x + r.u(0, TAU)))
    # the clapper, and the crack buzzing for as long as it's loud
    y += 1.5 * np.pad(bp(r.white(0.05), 1200, 6000) * np.exp(-t(0.05) / 0.007), (0, len(x) - n(0.05)))
    y += 0.55 * np.pad(modes(r, (1310, 2070, 3120, 4490), (0.05, 0.035, 0.03, 0.02), (1, 0.8, 0.7, 0.5), 0.3, 0.0004), (0, len(x) - n(0.3)))
    buzz = np.maximum(0, np.sin(TAU * f0 * 0.5 * x)) ** 8 * bp(r.white(sec)[:len(x)], 1500, 5200)
    y += 0.5 * buzz * np.exp(-x / 0.55)
    return level(fade(y, 0.0005, 1.2), -13)


def foghorn(r):
    """A diaphone: air through a slotted piston. One long note, and then the bottom drops out of it, and it ends in a grunt.
    What's left of it comes back off the cliffs, and then the hills"""
    hi, lo, sec = 164.0 * r.u(0.99, 1.01), 97.0 * r.u(0.985, 1.015), 9.2
    x = t(sec)
    long, drop, end = 2.7 + r.u(-0.1, 0.1), 0.2, 4.35 + r.u(-0.1, 0.1)
    # it has to get up to its note; it sags a little as the pressure goes; it drops; and it runs down
    s = lambda a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    f = hi * (0.72 + 0.28 * s(0, 0.24)) * (1 - 0.018 * s(0.4, long)) * (1 - s(long, long + drop)) + lo * s(long, long + drop) * (1 - 0.46 * s(end - 0.3, end + 0.22))
    f = f * (1 + 0.004 * r.wander(sec, 9)[:len(x)] + 0.003 * np.sin(TAU * 5.3 * x))
    ph = np.cumsum(TAU * f / SR)
    a = s(0, 0.11) * (1 - 0.42 * s(long - 0.04, long + 0.07) * (1 - s(long + 0.1, long + 0.3))) * (1 - s(end - 0.02, end + 0.3))
    # the piston doesn't shut cleanly: every stroke's a slap of air, all of it on the one side
    y = np.zeros(len(x))
    for k in range(1, 34):
        y += np.sin(ph * k + 0.35 * k * k ** 0.5) / k ** 0.82 * np.clip((SR * 0.42 - f * k) / 2000, 0, 1)
    y += 0.5 * np.sin(ph * 0.5) * (0.4 + 0.6 * s(long, long + 0.3))
    y = np.tanh(1.5 * y)
    # the trumpet it goes out of
    y = 0.62 * y + 1.15 * reson(y, 310, 120) + 0.85 * reson(y, 640, 190) + 0.6 * reson(y, 1180, 330) + 0.3 * reson(y, 2300, 700)
    slap = np.maximum(0, np.sin(ph)) ** 3
    air = bp(r.white(sec)[:len(x)], 500, 5200)
    y = y * (1 + 0.05 * r.wander(sec, 24)[:len(x)]) + 0.55 * air * slap
    y = lp(y, 5200) * a
    # what's left in the pipe, letting go
    y += 0.28 * bp(r.white(sec)[:len(x)], 900, 4200) * s(end, end + 0.08) * np.exp(-np.clip(x - end, 0, None) / 0.28)
    y /= np.max(np.abs(y)) + 1e-9
    # the cliffs, the harbour front, the hills behind it
    far = np.zeros(len(x))
    for at, g, cut in ((0.34, 0.2, 2100), (0.95, 0.17, 1300), (1.7, 0.14, 900), (2.9, 0.12, 620)):
        put(far, lp(y, cut), at + r.u(-0.03, 0.03), g)
    tail = r.white(3.2) * np.exp(-t(3.2) / 0.85)
    wet = signal.fftconvolve(lp(y, 1500), lp(tail, 1700))[:len(x)]
    y = y + far + 0.24 * wet / (np.max(np.abs(wet)) + 1e-9)
    return level(fade(y, 0.004, 1.6), -10)


def horn_engine(r, sec, rate=13):
    """An old engine and a compressor, bolted to a slab out of doors. It goes round and round: no start to it and no end"""
    m = n(sec)
    beats = int(round(sec * rate / 2)) * 2
    drive, clat = np.zeros(m * 2), np.zeros(m * 2)
    k0 = r.wander(1, beats / 5)[:: max(1, SR // beats)]
    for i in range(beats):
        # no two strokes burn alike, and one pot's always weaker than the other
        at, k = i * sec / beats + r.nrm(0.0022) + 0.004, (1.0 if i % 2 else 0.74) * (1 + 0.16 * k0[i % len(k0)]) * r.u(0.86, 1.12)
        x = t(0.12)
        put(drive, (np.exp(-x / 0.011) - np.exp(-x / 0.0016)) * (1 + 0.8 * r.nrm(1, len(x))) , at, k)
        for q in range(3):
            put(clat, bp(r.white(0.03), 1100, 5200) * np.exp(-t(0.03) / 0.0045), at + r.u(0, 1) * sec / beats, 0.05 * r.u(0.4, 1.3))
    wrap = lambda y: y[:m] + y[m:]
    # down the exhaust, and out of a rusty silencer
    d = np.tile(wrap(drive), 3)
    y = 1.0 * reson(d, 74, 34) + 0.8 * reson(d, 148, 60) + 0.62 * reson(d, 262, 110) + 0.5 * reson(d, 455, 190) + 0.34 * reson(d, 860, 380) + 0.1 * lp(d, 2600)
    y = np.tanh(1.3 * y / (np.std(y) * 3 + 1e-9))[m:2 * m]
    # everything on it that's loose, all the time; and the belt
    hiss = np.tile(r.pink(sec), 3)
    roar = (0.75 * bp(hiss, 110, 700) + 0.3 * bp(hiss, 700, 3600))[m:2 * m]
    lump = 0.7 + 0.3 * np.sin(TAU * beats / sec * t(sec) + 1)
    y = 0.8 * y + 0.2 * roar * lump / (np.std(roar) + 1e-9) * 0.5 + 0.55 * wrap(clat)
    return level(y, -20)


def rope_pull(r):
    """your weight going on a thick rope that hasn't moved for weeks, and wood taking it up overhead"""
    sec = r.u(1.7, 2.0)
    x = t(sec)
    rate = np.interp(x, [0, 0.4, sec * 0.7, sec], [34, 95, 150, 60])
    lev = bell(sec, sec * 0.55, 0.45, 0.4)
    y = creak(r, sec, rate, [(205, 0.03, 1.0), (430, 0.022, 0.9), (880, 0.012, 0.6), (1650, 0.007, 0.4)], 0.45, 0.16, lev)
    y = norm(y, 1) + 0.34 * bp(r.white(sec)[:len(x)], 500, 3400) * r.wander(sec, 16, 0.1, 1)[:len(x)] * bell(sec, 0.4, 0.2, 0.7)
    put(y, modes(r, (118, 196, 331, 520), (0.10, 0.07, 0.05, 0.03), (1, 0.8, 0.6, 0.4), 0.5, 0.004), sec * 0.78, 0.8)
    return level(fade(presence(y, 7), 0.02, 0.2), -21)


def sign_swing(r):
    """iron on iron: something hung in a wind that won't leave it alone"""
    sec = r.u(1.3, 2.1)
    x = t(sec)
    y = np.zeros(len(x))
    body = [(612 * r.u(0.93, 1.08), 0.05, 1), (1130 * r.u(0.95, 1.05), 0.06, 0.9), (1880, 0.04, 0.6), (2790 * r.u(0.95, 1.05), 0.03, 0.5), (4100, 0.018, 0.25)]
    at = 0.05
    while at < sec - 0.45:
        d = r.u(0.28, 0.5)
        a, b = r.u(120, 210), r.u(240, 420)
        s = creak(r, d, np.linspace(a, b, n(d)) if r.u() < 0.6 else np.linspace(b, a, n(d)), body, 0.6, 0.05, np.sin(np.pi * np.linspace(0, 1, n(d))) ** 1.4)
        put(y, norm(s, 1), at, r.u(0.4, 1))
        at += d + r.u(0.12, 0.4)
    return level(fade(y, 0.01, 0.1), -23)


def halyard(r):
    """a rope slapping a flagpole"""
    sec = r.u(1.9, 2.6)
    y = np.zeros(n(sec))
    f = r.u(0.96, 1.05)
    at = 0.02
    while at < sec - 0.7:
        hit = modes(r, (742 * f, 1487 * f, 2310 * f, 3890 * f, 5710 * f), (0.30, 0.22, 0.14, 0.08, 0.04), (0.5, 1, 0.8, 0.45, 0.2), 0.7, r.u(0.0003, 0.0011), 0.002)
        put(y, hit, at, r.u(0.25, 1))
        at += r.u(0.09, 0.2) if r.u() < 0.35 else r.u(0.26, 0.62)
    return level(fade(y, 0.0005, 0.15), -25)


def tin_flap(r):
    """a sheet of roofing that's come loose along one edge"""
    sec = r.u(1.5, 2.2)
    y = np.zeros(n(sec))
    at = 0.02
    for _ in range(r.g.integers(2, 5)):
        fs = np.sort(r.u(82, 900, 16))
        hit = modes(r, fs, r.u(0.05, 0.28, 16) * (150 / fs) ** 0.3, r.u(0.3, 1, 16), 0.9, r.u(0.002, 0.005))
        hit += 0.25 * np.pad(crackle(r, 0.25, 14, lambda: r.u() ** 2, (900, 4200), (0.002, 0.008), (0.2, 0.8)), (0, len(hit) - n(0.25)))
        put(y, norm(hit, 1), at, r.u(0.4, 1))
        at += r.u(0.16, 0.42)
        if at > sec - 0.5:
            break
    return level(fade(presence(y, 8), 0.001, 0.25), -22)


def wind_street(r, sec):
    """wind with nothing to blow through but brick: it finds a note between the walls and leans on it"""
    gust = loop_wander(r, sec, 0.15, 0.1, 1, 1.5)
    y = 0.7 * loop_noise(r, sec, lambda f: 1 / (1 + (f / 150) ** 2) * (f > 30)) * gust
    for f0, g, w in ((172, 0.7, 0.10), (298, 1.0, 0.07), (476, 1.0, 0.06), (815, 0.6, 0.07)):
        y += g * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / f0) / w) ** 2)) * gust ** 1.5 * loop_wander(r, sec, 0.3, 0, 1, 1.8)
    y += 0.7 * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 2100) / 0.8) ** 2)) * gust ** 1.8 * loop_wander(r, sec, 1.4, 0.45, 1)
    # grit and paper going along the gutter
    y += 0.3 * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 6800) / 0.4) ** 2)) * gust ** 2.6 * loop_wander(r, sec, 6, 0, 1, 2)
    return level(y, -20)


def lamp_buzz(r, sec):
    """a sodium lamp with too much or too little going through it"""
    x = np.arange(n(sec)) / SR
    y = np.zeros(len(x))
    for k in range(1, 48):
        f = 120.0 * k
        g = 0.5 / k ** 0.5 + 0.9 * np.exp(-((f - 1500) / 620) ** 2) + 0.7 * np.exp(-((f - 3300) / 700) ** 2)
        y += g * np.sin(TAU * f * x + r.u(0, TAU)) * loop_wander(r, sec, 2.0, 0.55, 1)
    y *= loop_wander(r, sec, 7, 0.5, 1)
    y = y / np.std(y)
    for _ in range(int(sec * 9)):
        g = grain(r, r.u(2200, 7000), r.u(0.0006, 0.002), 0.7)
        i = int(r.u(0, len(y) - len(g)))
        y[i:i + len(g)] += g * r.u(1, 5)
    return level(y, -26)


def reel(r, sec):
    """a picture still running with nobody to change it: the claw, the shutter, and the end of the film going round"""
    m = n(sec)
    out = np.zeros(m + n(0.4))
    beats = int(round(sec * 18))
    for k in range(beats):
        at = k * sec / beats + r.nrm(0.0008)
        g = 0.8 + 0.2 * np.sin(TAU * k / 9)
        put(out, modes(r, (430, 910, 1720, 3150), (0.012, 0.008, 0.005, 0.003), (1, 0.9, 0.7, 0.5), 0.09, 0.0006, 0.01), max(0, at), 0.75 * g)
        put(out, modes(r, (690, 1380, 2600, 4800), (0.006, 0.005, 0.003, 0.002), (0.8, 0.8, 0.6, 0.4), 0.06, 0.0004, 0.01), max(0, at + sec / beats * 0.44), 0.5 * g)
    turns = int(round(sec * 2.2))
    for k in range(turns):
        at = k * sec / turns + r.nrm(0.006) + 0.02
        slap = bp(r.white(0.16), 700, 5200) * np.exp(-t(0.16) / 0.02) + 0.5 * bp(r.white(0.16), 1800, 7800) * bell(0.16, 0.05, 0.02, 0.04)
        put(out, fade(slap, 0.001, 0.03), max(0, at), r.u(0.55, 0.85))
    out[:n(0.4)] += out[m:]
    y = out[:m]
    x = np.arange(m) / SR
    snap = lambda f: round(f * sec) / sec
    motor = sum(g * np.sin(TAU * snap(f) * x + r.u(0, TAU)) for f, g in ((59, 0.4), (118, 0.5), (177, 0.25), (354, 0.2), (531, 0.12), (1062, 0.05)))
    y = y + 0.16 * motor * loop_wander(r, sec, 3, 0.7, 1) + 0.05 * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 1300) / 0.7) ** 2))
    return level(y, -20)


# ------------------------------------------------------------------ the coast
def pier_step(r):
    """a boot on thick planks with nothing under them but air and water: the whole span answers"""
    y = np.zeros(n(0.85))
    put(y, norm(step(r, "wood"), 1), 0, 0.75)
    f = r.u(88, 124)
    toe = r.u(0.09, 0.13)
    for at, g in ((0.004, 1.0), (toe, r.u(0.4, 0.65))):
        put(y, modes(r, [f, f * 1.93, f * 2.87, f * 4.31, f * 6.2], [0.17, 0.12, 0.08, 0.05, 0.03], [1, 0.85, 0.6, 0.45, 0.28], 0.7, 0.0022, 0.02), at, 0.62 * g)
        put(y, bp(r.white(0.4), 170, 620) * env(0.4, 0.005, 0.075), at, 0.30 * g)
    # and off the water underneath, a moment after
    late = lp(y, 950)
    d = n(r.u(0.030, 0.048))
    y[d:] += 0.26 * late[:-d]
    if r.u() < 0.45:  # one that's working loose on its nails
        at = r.u(0.02, 0.09)
        for k in range(r.g.integers(2, 5)):
            put(y, modes(r, [r.u(320, 420), r.u(760, 940), r.u(1500, 2100)], [0.02, 0.014, 0.008], [1, 0.7, 0.5], 0.1, 0.0006), at, 0.34 * 0.7 ** k)
            at += r.u(0.03, 0.055)
    return level(fade(presence(y, 8), 0.001, 0.12), -18.5)


def rung(r):
    """an iron rung taking a boot, and the rest of the ladder hearing about it"""
    y = np.zeros(n(0.8))
    b = r.u(410, 520)
    put(y, thump(r, 170, 88, 0.03), 0.004, 0.5)
    put(y, modes(r, [b, b * 2.76, b * 5.4, b * 8.93], [0.10, 0.075, 0.04, 0.02], [1, 0.8, 0.45, 0.2], 0.6, 0.0006, 0.01), 0.004, 0.7)
    put(y, modes(r, [r.u(196, 222), r.u(520, 560), r.u(1010, 1090)], [0.34, 0.26, 0.16], [0.6, 0.5, 0.3], 0.78, 0.001), 0.006, 0.3)
    put(y, bp(r.white(0.12), 1300, 5200) * bell(0.12, 0.04, 0.02, 0.03), 0.03, 0.16)
    if r.u() < 0.6:
        y += 0.16 * np.pad(crackle(r, 0.4, 16, lambda: r.u() ** 1.7, (2400, 7000), (0.0006, 0.002), (0.1, 0.7), 0.6), (0, len(y) - n(0.4)))  # rust
    return level(fade(presence(y, 7), 0.001, 0.1), -21)


def slap(r):
    """a wave with nowhere to go: the clap of the air it's caught against the wall, and what it threw up coming down again"""
    sec = r.u(1.7, 2.2)
    y = np.zeros(n(sec))
    put(y, thump(r, r.u(150, 210), r.u(58, 82), 0.085, 0.4), 0.01, 0.9)
    put(y, bp(r.white(0.5), 180, 1300) * env(0.5, 0.004, 0.06), 0.01, 0.85)
    put(y, bp(r.white(1.1), 900, 6200) * bell(1.1, 0.12, 0.05, 0.24) * r.wander(1.1, 34, 0.35, 1), 0, 0.42)
    y += 0.55 * crackle(r, sec, 150, lambda: 0.16 + 0.6 * r.g.beta(1.7, 3.2), (1400, 6800), (0.0008, 0.0034), (0.05, 0.75), 0.55)
    for _ in range(12):
        x = t(0.05)
        put(y, np.sin(TAU * np.cumsum(r.u(340, 900) * (1 + x * 15)) / SR) * np.exp(-x / 0.012), r.u(0.2, sec * 0.7), r.u(0.08, 0.3))
    return level(fade(presence(y, 6), 0.001, 0.3), -17)


def shingle(r):
    """the wave going back down the beach, and taking the stones with it: thousands of them, each knocking on the next"""
    sec = r.u(2.7, 3.5)
    m = n(sec)
    when = lambda: r.g.beta(2.0, 2.7)
    y = 0.8 * crackle(r, sec, 1500, when, (1100, 5200), (0.0007, 0.0026), (0.05, 0.62), 0.35)
    y += 0.75 * crackle(r, sec, 300, when, (380, 1200), (0.0018, 0.005), (0.05, 0.75), 0.4)
    x = np.linspace(0, 1, m)
    e = np.clip(x / 0.32, 0, 1) ** 1.3 * np.clip((1 - x) / 0.62, 0, 1) ** 1.6
    y = y * (0.35 + 0.65 * r.wander(sec, 9, 0, 1)[:m]) + 0.30 * bp(r.white(sec)[:m], 1800, 7600) * e * r.wander(sec, 14, 0.4, 1)[:m] + 0.22 * bp(r.white(sec)[:m], 220, 700) * e
    return level(fade(y, 0.05, 0.5), -21)


def hull_knock(r):
    """a boat coming up against what she's tied to, and everything she's made of leaning on everything else"""
    sec = r.u(1.5, 2.2)
    y = np.zeros(n(sec))
    f = r.u(62, 80)
    put(y, modes(r, [f, f * 1.87, f * 2.95, f * 4.2, f * 6.6], [0.24, 0.17, 0.11, 0.07, 0.04], [1, 0.9, 0.7, 0.45, 0.25], 0.9, 0.006, 0.02), 0.02, 1.0)
    put(y, bp(r.white(0.3), 130, 520) * env(0.3, 0.01, 0.06), 0.02, 0.4)
    d = r.u(0.7, 1.2)
    k = n(d)
    c = creak(r, d, np.interp(np.arange(k), [0, k * 0.5, k], [16, r.u(34, 60), 12]), [(172, 0.05, 1.0), (318, 0.04, 0.9), (590, 0.022, 0.6), (1120, 0.01, 0.4)], 0.35, 0.18, np.sin(np.pi * np.linspace(0.02, 1, k)) ** 0.8)
    put(y, norm(c, 1), r.u(0.12, 0.3), 0.42)
    put(y, bp(r.white(0.7), 380, 2400) * bell(0.7, 0.2, 0.08, 0.16) * r.wander(0.7, 24, 0.2, 1), 0.1, 0.12)
    if r.u() < 0.4:
        put(y, modes(r, [f * 1.1, f * 2.0, f * 3.1], [0.18, 0.12, 0.07], [1, 0.8, 0.5], 0.6, 0.007), r.u(0.45, 0.8), 0.4)
    return level(fade(presence(y, 9), 0.002, 0.25), -20)


def pier_groan(r):
    """a pile as thick as a man, with the swell leaning on it"""
    sec = r.u(1.9, 3.1)
    m = n(sec)
    b = r.u(96, 128)
    rate = 9 + 34 * r.wander(sec, 2.6, 0, 1)[:m] ** 1.7
    y = creak(r, sec, rate, [(b, 0.09, 1.0), (b * 1.9, 0.06, 0.9), (b * 3.1, 0.035, 0.7), (b * 4.9, 0.018, 0.5), (b * 8.2, 0.008, 0.3)], 0.4, 0.09, r.wander(sec, 3.5, 0.08, 1)[:m])
    y = y * np.sin(np.pi * np.linspace(0.03, 1, m)) ** 0.7
    y = norm(y, 1)
    put(y, modes(r, [b * 0.9, b * 1.7, b * 2.8, b * 4.4], [0.13, 0.09, 0.05, 0.03], [1, 0.8, 0.5, 0.3], 0.6, 0.003), sec * r.u(0.72, 0.85), 0.55)
    return level(fade(presence(y, 9), 0.02, 0.2), -22)


def rope_stretch(r):
    """a wet mooring line as thick as your wrist, taking the strain"""
    sec = r.u(0.9, 1.7)
    m = n(sec)
    a, b = r.u(48, 80), r.u(130, 210)
    rate = np.interp(np.arange(m), [0, m * r.u(0.5, 0.75), m], [a, b, a * 0.8])
    y = creak(r, sec, rate, [(410, 0.018, 0.8), (870, 0.013, 1.0), (1540, 0.009, 0.8), (2760, 0.004, 0.4)], 0.5, 0.14, np.sin(np.pi * np.linspace(0.03, 1, m)) ** 1.2)
    y = norm(y, 1) + 0.12 * bp(r.white(sec)[:m], 700, 3600) * r.wander(sec, 20, 0, 1)[:m] * np.sin(np.pi * np.linspace(0, 1, m))
    return level(fade(y, 0.02, 0.15), -26)


def buoy_bell(r):
    """bronze, on a buoy, with four clappers and only the sea to ring it"""
    sec = 5.2
    y = np.zeros(n(sec))
    x = t(sec)
    f0 = 418.0 * r.u(0.997, 1.003)

    def blow(hard):
        z = np.zeros(len(x))
        for k, d, g, split in ((0.5, 3.0, 0.4, 0.3), (1.0, 2.5, 1.0, 0.55), (1.2, 2.0, 0.75, 0.8), (1.5, 1.2, 0.3, 1.0), (2.0, 1.4, 0.8 * hard, 1.0), (2.62, 0.7, 0.35 * hard, 2.0), (3.0, 0.6, 0.35 * hard, 1.7), (4.2, 0.35, 0.25 * hard, 3.0), (5.4, 0.2, 0.16 * hard, 4.0)):
            z += g * np.exp(-x / d) * (1 - np.exp(-x / 0.0016)) * (np.sin(TAU * f0 * k * x + r.u(0, TAU)) + 0.5 * np.sin(TAU * (f0 * k + split) * x + r.u(0, TAU)))
        z += 0.5 * hard * np.pad(modes(r, (1480, 2510, 3900), (0.03, 0.02, 0.012), (1, 0.7, 0.4), 0.2, 0.0005), (0, len(x) - n(0.2)))
        return z
    put(y, blow(r.u(0.7, 1)), 0.0, 1.0)
    if r.u() < 0.55:
        put(y, blow(r.u(0.3, 0.6)), r.u(0.34, 0.8), r.u(0.3, 0.55))
    return level(fade(y, 0.0005, 0.9), -17)


def drip(r):
    """one drop, into the water it's been making on the floor of a very big room for seven weeks"""
    sec = 1.9
    y = np.zeros(n(sec))
    x = t(0.09)
    f = r.u(760, 1420)
    dry = np.sin(TAU * np.cumsum(f * (1 + x * r.u(5, 11))) / SR) * np.exp(-x / 0.016) * np.clip(x / 0.0012, 0, 1)
    put(y, dry, 0.01, 1.0)
    put(y, fade(bp(r.white(0.02), 2500, 8000) * np.exp(-t(0.02) / 0.003), 0.0002, 0.004), 0.004, 0.3)
    if r.u() < 0.5:
        put(y, dry[::1], r.u(0.05, 0.09), 0.3)
    # the room: the far wall and the roof first, then all of it at once
    for at in (0.031, 0.052, 0.083):
        put(y, lp(dry, 3600, 1), 0.01 + at * r.u(0.9, 1.1), r.u(0.12, 0.2))
    x = t(1.4)
    tail = signal.fftconvolve(dry, lp(r.white(1.4), 3800, 1) * np.exp(-x / 0.3) * np.clip(x / 0.05, 0, 1))[:len(x)]
    put(y, norm(tail, 1), 0.05, 0.17)
    return level(fade(y, 0.0005, 0.4), -29)


def wings(r):
    """something with a big span getting off a post in a hurry"""
    sec = r.u(1.5, 2.0)
    y = np.zeros(n(sec))
    at, k, gap = 0.02, 0, r.u(0.13, 0.16)
    while at < sec - 0.25:
        d = 0.17
        w = bp(r.white(d), 210, 1500) * bell(d, 0.05, 0.022, 0.045) + 0.4 * bp(r.white(d), 1800, 6000) * bell(d, 0.06, 0.015, 0.03)
        put(y, w, at, np.exp(-k * 0.16) * r.u(0.75, 1))
        put(y, thump(r, 150, 90, 0.018, 0.1), at + 0.035, 0.3 * np.exp(-k * 0.2))
        at += gap * r.u(0.92, 1.1)
        gap *= 1.05
        k += 1
    return level(fade(presence(y, 6), 0.002, 0.1), -24)


# ------------------------------------------------------------------ places (all loop without a seam)
def bubble(r, rad, rise=None):
    """one bubble letting go. rad in metres: a big one gulps, a small one ticks, and they go up as they go"""
    f, d = 3.26 / rad, 0.13 / rad + 0.0072 * rad ** -1.5
    x = t(min(5 / d, 0.4))
    k = r.u(0.0, 0.10) if rise is None else rise
    return fade(np.exp(-d * x) * np.sin(TAU * f * (x + k * d * x * x / 2)) * np.clip(x / 0.0007, 0, 1), 0.0002, 0.004)


def gurgle(r, sec, rate, small, big, where=None):
    """a run of them. rate: how many a second; where(u) -> 0..1, how likely at each point. Gives the water, and how far open it leaves the throat"""
    m = n(sec)
    y, gate = np.zeros(m), np.zeros(m)
    for _ in range(int(rate * sec * 2)):
        u = r.u()
        if where is not None and r.u() > where(u):
            continue
        rad = np.exp(r.u(np.log(small), np.log(big)))
        put(y, bubble(r, rad), u * sec, (rad / big) ** 0.7 * r.u(0.4, 1))
        if rad > (small * big) ** 0.5:
            put(gate, env(0.22, 0.006, r.u(0.02, 0.06)), u * sec, r.u(0.5, 1))
    return y, np.clip(gate, 0, 1)


def wrack_voice(r, mood):
    """somebody trying to say something with their lungs full. The air only gets out a bubble at a time"""
    sec = {"idle": r.u(2.2, 3.2), "alert": r.u(0.95, 1.3), "chase": r.u(1.1, 1.6), "attack": r.u(0.65, 0.9), "hurt": r.u(0.42, 0.65), "die": r.u(2.8, 3.6)}[mood]
    m = n(sec)
    x = np.linspace(0, 1, m)
    f0 = {"idle": 37 + 9 * r.wander(sec, 3)[:m], "alert": 52 + 60 * x ** 1.3, "chase": 66 + 24 * r.wander(sec, 6)[:m], "attack": 168 * np.exp(-x * 0.75) + 26 * r.wander(sec, 11)[:m], "hurt": 180 * np.exp(-x * 1.6) + 38, "die": 74 * np.exp(-x * 1.2) + 24}[mood]
    v = glottal(r, np.clip(f0, 20, 400), {"idle": 1.0, "alert": 0.8, "chase": 0.85, "attack": 0.7, "hurt": 0.8, "die": 1.0}[mood], 0.5)
    v = v / (np.std(v) + 1e-9) + {"idle": 1.1, "alert": 0.9, "die": 0.9}.get(mood, 0.6) * r.pink(sec, 0.25)[:m]
    drift = r.wander(sec, 4)[:m]
    y = throat(v, [(265 + 50 * drift, 70, 1.0), (640 + 130 * drift, 110, 0.85), (1230 - 160 * drift, 200, 0.5), (2500, 380, 0.28)])
    y = lp(y, {"idle": 1500, "alert": 2600, "chase": 2900, "attack": 5200, "hurt": 4200, "die": 1700}[mood])
    rate = {"idle": 9, "alert": 13, "chase": 17, "attack": 30, "hurt": 26, "die": 15}[mood]
    where = {"die": lambda u: (1 - u) ** 0.8, "idle": lambda u: np.sin(np.pi * u) ** 0.7}.get(mood)
    water, gate = gurgle(r, sec, rate, 0.0016, {"idle": 0.0085, "die": 0.011}.get(mood, 0.0095), where)
    open_ = {"idle": 0.10, "alert": 0.35, "chase": 0.32, "attack": 0.62, "hurt": 0.5, "die": 0.12}[mood]
    y = y / np.std(y) * (open_ + (1 - open_) * gate[:m])
    y = y / np.std(y) + {"idle": 0.95, "alert": 0.6, "chase": 0.7, "attack": 0.6, "hurt": 0.7, "die": 0.95}[mood] * water / (np.std(water) + 1e-9)
    fizz = crackle(r, sec, int(60 * sec), lambda: r.u(), (1600, 5200), (0.0008, 0.0025), (0.1, 0.7), 0.3)
    y += 0.22 * fizz / (np.std(fizz) + 1e-9)
    if mood in ("chase", "attack", "hurt"):
        y *= 1 - 0.4 * (0.5 + 0.5 * np.sin(TAU * np.cumsum({"chase": 27, "attack": 44, "hurt": 38}[mood] * (1 + 0.3 * r.wander(sec, 12)[:m])) / SR))
    shape = np.clip(x / {"idle": 0.2, "alert": 0.25, "chase": 0.15}.get(mood, 0.04), 0, 1) * np.clip((1 - x) / {"die": 0.5, "alert": 0.12}.get(mood, 0.25), 0, 1) ** 0.8
    return level(fade(drive(y * shape / 3.0, 1.7), 0.006, 0.08), {"idle": -26, "alert": -19, "chase": -19, "attack": -13, "hurt": -17, "die": -18}[mood])


def wet_slap(r, big):
    """a strap of weed coming down on wet sand, or on another"""
    sec = 0.10 + 0.12 * big
    x = lp(r.white(sec), 1500 + 1700 * r.u() - 700 * big) * env(sec, 0.0015, 0.012 + 0.035 * big)[:n(sec)]
    b = bp(r.white(sec), 180, 520) * env(sec, 0.003, 0.02 + 0.05 * big)[:n(sec)]
    return x / np.std(x) + (0.5 + 0.7 * big) * b / np.std(b)


def weed_heave(r):
    """the whole heap thrown up from underneath, and then all of it coming down again"""
    sec = r.u(1.25, 1.6)
    m = n(sec)
    y = np.zeros(m)
    suck = lp(r.pink(0.34, 0.4), 900) * bell(0.34, 0.2, 0.09, 0.05)[:n(0.34)]
    put(y, suck / np.std(suck), 0, 0.8)
    put(y, thump(r, 105, 42, 0.10, 0.4), 0.16, 5.5)
    for _ in range(13):
        put(y, wet_slap(r, r.u(0.3, 1)), 0.15 + 0.5 * r.u() ** 1.4, r.u(0.35, 1.1))
    water, _ = gurgle(r, 0.7, 26, 0.0015, 0.008)
    put(y, water / (np.std(water) + 1e-9), 0.12, 0.55)
    # what was lying on it, running off
    sand = crackle(r, sec, 420, lambda: 0.2 + 0.8 * r.u() ** 1.7, (1700, 7000), (0.0004, 0.0016), (0.1, 0.8), 0.7)
    y += 0.5 * sand / np.std(sand)
    return level(fade(drive(y / 3.2, 1.6), 0.01, 0.15), -14)


def weed_creak(r):
    """rubber under strain, more or less: a heap with something under it that's just breathed in"""
    sec = r.u(1.1, 1.8)
    m = n(sec)
    x = np.linspace(0, 1, m)
    swell = np.sin(np.pi * x) ** 1.3 * (0.4 + 0.6 * r.wander(sec, 5, 0, 1)[:m])
    y = np.zeros(m)
    tight = r.wander(sec, 2.4, 0, 1)[:m]  # the tighter it's pulled the higher it goes
    f0 = r.u(210, 300)
    for at in stick(r, sec, 13 + 46 * tight * swell / swell.max(), 0.4):
        i = min(int(at * SR), m - 1)
        f = f0 * (1 + 0.9 * tight[i]) * (1 + r.nrm(0.05))
        for k, g in ((1, 1), (2.31, 0.6), (4.1, 0.28)):
            put(y, grain(r, f * k * (1 + r.nrm(0.04)), r.u(0.005, 0.011) / k ** 0.6, 0.18), at, g * swell[i] * r.u(0.4, 1))
    y = y / (np.std(y) + 1e-9)
    for _ in range(int(r.u(2, 6))):  # bladders
        put(y, grain(r, r.u(620, 1700), r.u(0.003, 0.006), 0.25), r.u(0.2, 0.9) * sec, r.u(1.5, 4))
    slide = bp(r.white(sec)[:m], 500, 3800) * swell ** 2 * r.wander(sec, 17, 0, 1)[:m]
    y += 0.30 * slide / np.std(slide)
    return level(fade(y, 0.02, 0.12), -27)


def weed_drag(r):
    """hauled a yard over wet sand, with a body in it"""
    sec = r.u(0.7, 1.05)
    m = n(sec)
    x = np.linspace(0, 1, m)
    pull = np.clip(x / 0.18, 0, 1) * np.clip((1 - x) / 0.4, 0, 1) ** 0.7
    y = bp(r.pink(sec, 0.25)[:m], 260, 2400) * pull * (0.35 + 0.65 * r.wander(sec, 22, 0, 1)[:m])
    y = y / np.std(y)
    grit = crackle(r, sec, 300, lambda: 0.1 + 0.8 * r.u(), (1500, 6500), (0.0005, 0.0018), (0.1, 0.8), 0.7)
    y += 0.45 * grit / np.std(grit)
    for _ in range(4):
        put(y, wet_slap(r, r.u(0.1, 0.7)), r.u(0.05, 0.8) * sec, r.u(0.3, 0.8))
    put(y, thump(r, 82, 44, 0.06, 0.25), r.u(0.0, 0.08), 2.2)
    return level(fade(y, 0.01, 0.1), -21)


def flare_strike(r):
    """the cap across the end of it, and it takes"""
    sec = r.u(1.7, 2.0)
    m = n(sec)
    x = t(sec)[:m]
    y = np.zeros(m)
    for i in range(int(r.u(1, 3))):  # not always the first time
        s = hp(r.white(0.10), 2200) * env(0.10, 0.012, 0.03)[:n(0.10)] * (0.3 + 0.7 * r.wander(0.10, 90, 0, 1)[:n(0.10)])
        put(y, s / np.std(s), 0.02 + 0.17 * i, 0.55)
    at = 0.40
    go = x - at
    roar = bp(r.white(sec)[:m], 900, 11000) * np.where(go > 0, np.clip(go / 0.03, 0, 1) * (0.30 + 0.9 * np.exp(-np.clip(go, 0, None) / 0.22)), 0)
    y += roar / np.std(roar) * 0.9 * (0.55 + 0.45 * r.wander(sec, 34, 0, 1)[:m])
    low = bp(r.pink(sec, 0.4)[:m], 90, 420) * np.where(go > 0, np.exp(-np.clip(go, 0, None) / 0.28), 0)
    y += low / np.std(low) * 0.7
    spit = crackle(r, sec, 90, lambda: at / sec + (1 - at / sec) * r.u() ** 1.3, (2200, 9000), (0.0004, 0.002), (0.2, 1), 0.6)
    y += 0.5 * spit / np.std(spit)
    return level(fade(drive(y / 3.0, 1.5), 0.002, 0.25), -15)


def flare_burn(r, sec):
    """a red stick of the end of the world, going on being it"""
    hiss = loop_noise(r, sec, lambda f: np.exp(-((np.log2(np.maximum(f, 1) / 4600)) / 1.05) ** 2) + 0.35 * np.exp(-((np.log2(np.maximum(f, 1) / 1500)) / 0.8) ** 2))
    hiss *= loop_wander(r, sec, 26, 0.42, 1.0, 0.8) * loop_wander(r, sec, 1.6, 0.75, 1.0)
    roar = loop_noise(r, sec, lambda f: np.exp(-((np.log2(np.maximum(f, 1) / 210)) / 0.8) ** 2)) * loop_wander(r, sec, 9, 0.3, 1.0)
    y = hiss + 0.42 * roar
    m = len(y)
    spit = np.zeros(m + n(0.2))
    for _ in range(int(sec * 17)):
        put(spit, grain(r, np.exp(r.u(np.log(1800), np.log(9000))), r.u(0.0005, 0.003), 0.7), r.u(0, sec), r.u(0.2, 1) ** 2 * 5)
    spit[:n(0.2)] += spit[m:]
    return norm(y + spit[:m], 0.55)


def surf(r, sec):
    """a whole bay of it, a good way off: no one wave, only all of them, always one falling over somewhere"""
    m = n(sec)
    x = np.arange(m) / SR
    fall, hiss = np.zeros(m), np.zeros(m)
    for _ in range(int(sec * 1.1)):
        at, up, down, g = r.u(0, sec), r.u(0.35, 1.0), r.u(1.2, 3.4), r.u(0.25, 1) ** 1.5
        d = (x - at + sec / 2) % sec - sec / 2
        fall += g * np.where(d < 0, np.exp(-(d / up) ** 2), np.exp(-np.abs(d) / down))
        d2 = (x - at - up * 0.7 + sec / 2) % sec - sec / 2
        hiss += g * np.where(d2 < 0, np.exp(-(d2 / (up * 0.8)) ** 2), np.exp(-np.abs(d2) / (down * 0.75)))
    fall, hiss = fall / fall.max(), hiss / hiss.max()
    low = loop_noise(r, sec, lambda f: 1 / (1 + (f / 170) ** 2) * (f > 34)) * (0.45 + 0.55 * fall)
    mid = loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 560) / 0.75) ** 2)) * (0.22 + 0.78 * fall ** 1.2)
    air = loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 3300) / 0.8) ** 2)) * (0.12 + 0.88 * hiss ** 1.5) * loop_wander(r, sec, 5, 0.75, 1)
    return level(0.75 * low + 0.85 * mid + 0.62 * air, -20)


def wind_trees(r, sec):
    gust = loop_wander(r, sec, 0.16, 0.12, 1, 1.5)
    small = loop_wander(r, sec, 0.9, 0.6, 1)
    low = loop_noise(r, sec, lambda f: 1 / (1 + (f / 190) ** 2) * (f > 30)) * gust
    needles = loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 2600) / 0.75) ** 2)) * gust ** 1.7 * small
    leaves = loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 6200) / 0.45) ** 2)) * gust ** 2.4 * loop_wander(r, sec, 3, 0.3, 1)
    return level(0.55 * low + 1.05 * needles + 0.42 * leaves, -20)


def wind_house(r, sec):
    gust = loop_wander(r, sec, 0.2, 0.08, 1, 1.6)
    y = 0.9 * loop_noise(r, sec, lambda f: 1 / (1 + (f / 120) ** 2) * (f > 28)) * gust
    for f0, g, w in ((236, 0.7, 0.07), (411, 1.1, 0.05), (655, 0.75, 0.05), (1180, 0.22, 0.06)):  # gaps in the frames, each with its own note
        k = loop_wander(r, sec, 0.35, 0, 1, 2.2)
        y += g * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / f0) / w) ** 2)) * gust ** 1.6 * k
    y += 0.16 * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 2600) / 0.6) ** 2)) * gust ** 2
    return level(y, -21)


def spots(r, sec, rate, one):
    """single things falling anywhere in a loop, most of them small. one(): a sound"""
    m = n(sec)
    y = np.zeros(m)
    for _ in range(int(sec * rate)):
        g = one()
        np.add.at(y, (int(r.u(0, m)) + np.arange(len(g))) % m, g * r.u(0.06, 1) ** 2.6)
    return y


def plop(r):
    """a drop going into standing water: the bubble it takes down with it rings, and rises"""
    f, d = np.exp(r.u(np.log(900), np.log(3600))), r.u(0.004, 0.014)
    x = t(d * 7)
    return fade(np.sin(TAU * np.cumsum(f * (1 + 0.35 * x / d / 7)) / SR) * np.exp(-x / d) * np.clip(x / 0.0008, 0, 1), 0.0002, 0.002)


def rain(r, sec, kind):
    """The rain itself is real. light: what you'd stand under a tree for. pour: what you'd run from. roof: the same rain,
    from underneath, through shingles and an attic; what's in it above 1500 Hz is only there for a tin roof to let through"""
    x = hp(take("nri-RainDEPO.mp3", 0.4, 4.55), 110, 2)
    x = x / np.std(x)
    if kind == "light":
        y = scatter(r, x, sec, 0.5, 1.2, 4, (0.94, 1.08)) / 1.5
        y = loop_filter(y, lambda q: q - 0.35 * lp(q, 1500, 1)) * loop_wander(r, sec, 0.5, 0.8, 1)
        y += 1.5 * spots(r, sec, 26, lambda: plop(r))
        return level(y, -21)
    if kind == "pour":
        far = scatter(r, x, sec, 0.6, 1.4, 4, (0.5, 0.66)) / 1.5
        near = scatter(r, x, sec, 0.4, 1.0, 4, (0.8, 1.0)) / 1.5
        low = loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 420) / 0.8) ** 2))
        y = (0.85 * far + 0.6 * near + 0.3 * low) * loop_wander(r, sec, 0.35, 0.72, 1)
        y += 1.7 * spots(r, sec, 70, lambda: plop(r))
        return level(y, -19)
    y = scatter(r, x, sec, 0.5, 1.2, 4, (0.42, 0.6)) / 1.5
    # the boards it falls on: a few broad notes of their own
    body = lambda q: 0.5 * lp(q, 900, 1) + 1.3 * reson(q, 190, 130) + 1.0 * reson(q, 335, 180) + 0.7 * reson(q, 610, 320) + 0.28 * reson(q, 2350, 900) + 0.2 * reson(q, 3900, 1500)
    bed = loop_filter(y, body)
    bed = bed / np.std(bed) * loop_wander(r, sec, 0.35, 0.78, 1)
    taps = spots(r, sec, 150, lambda: grain(r, np.exp(r.u(np.log(170), np.log(760))), r.u(0.006, 0.019), 0.35)) + 0.5 * spots(r, sec, 130, lambda: grain(r, np.exp(r.u(np.log(1700), np.log(4800))), r.u(0.003, 0.012), 0.2))
    return level(bed * 0.5 + 3.2 * taps, -20)


def trickle(r, sec):
    """rain off a roof, coming down a tin pipe into half a barrel of itself"""
    # the thread of it breaking up as it goes in: bubbles, a great many, in little runs
    y = 1.0 * spots(r, sec, 95, lambda: plop(r)) * loop_wander(r, sec, 5, 0.35, 1.0)
    y += 1.1 * spots(r, sec, 34, lambda: grain(r, np.exp(r.u(np.log(170), np.log(470))), r.u(0.012, 0.035), 0.12))
    # and what a cask does with that: it's a drum with water for a skin
    y = loop_filter(y, lambda q: 0.6 * q + 1.5 * reson(q, 232, 90) + 1.1 * reson(q, 405, 120) + 0.6 * reson(q, 940, 260))
    hiss = loop_noise(r, sec, lambda f: np.exp(-((np.log2(np.maximum(f, 1) / 3400)) / 0.95) ** 2)) * loop_wander(r, sec, 7, 0.45, 1)
    tin = loop_noise(r, sec, lambda f: np.exp(-((np.log2(np.maximum(f, 1) / 780)) / 0.35) ** 2)) * loop_wander(r, sec, 12, 0.1, 1, 2)
    return level(y / np.std(y) + 0.11 * hiss + 0.13 * tin, -21)


def rip(r, sec=0.9):
    """what comes first when it's close: the air tearing, a crack at a time"""
    x = t(sec)
    y = np.zeros(len(x))
    at = 0.0
    while at < 0.55:
        k = r.u(0.35, 1) * np.exp(-at / 0.24)
        g = r.white(0.09) * env(0.09, 0.0006, r.u(0.006, 0.022))
        put(y, bp(g, r.u(380, 900), r.u(3800, 9000)), at, k)
        at += r.u(0.012, 0.075)
    return y / np.max(np.abs(y))


NEAR = [("nri-Thunder.mp3", 3.62, 12.3, 1.0), ("nri-Thunder.mp3", 12.52, 22.4, 1.0), ("nri-Thunder.mp3", 14.3, 22.0, 0.82)]
FAR = [("yell-Thunderandbirds140704.mp3", 11.2, 22.4, 1.0), ("yell-Thunderandbirds140704.mp3", 23.7, 30.2, 0.94), ("yell-Thunderandbirds140704.mp3", 77.0, 83.6, 1.0), ("yell-Thunderandbirds140704.mp3", 147.4, 159.0, 1.0),
       ("yell-Thunderandbirds140704.mp3", 159.4, 170.6, 0.9), ("nri-Thunder.mp3", 24.2, 33.4, 0.9)]
COUNT = {}


def storm(r, near):
    """a clap of real thunder: each one's a different one"""
    k = COUNT.get(near, 0)
    COUNT[near] = k + 1
    name, a, b, p = (NEAR if near else FAR)[k % len(NEAR if near else FAR)]
    x = take(name, a, b)
    if p != 1:
        x = np.interp(np.arange(int(len(x) / p)) * p, np.arange(len(x)), x)
    # the machine that recorded it held it down when it was loud. Let it go again: it rolls
    w = n(0.12)
    e = np.sqrt(np.maximum(signal.fftconvolve(x * x, np.hanning(w * 2) / w, "same"), 0))
    x = x * (e / e.max()) ** (0.55 if near else 0.8)
    x = x / np.max(np.abs(x))
    if near:
        y = lp(x, 6500, 2) * (0.3 + 0.7 * np.exp(-np.arange(len(x)) / SR / 2.4))
        put(y, rip(r), 0.0, 0.6)
        y = fade(y, 0.004, 2.6)
        return level(presence(y, 9), -13)
    # there's a bird singing through it, which it's too far away for; and only the bottom of it gets this far
    y = fade(lp(lp(x, 1500, 4), 2400, 2), 0.25, 2.2)
    return level(presence(y, 11), -15)


def plip(r):
    """a drop off the eaves, a long time after the rain's stopped: into its own puddle, or on the sill"""
    y = np.zeros(n(0.3))
    if r.u() < 0.65:
        put(y, plop(r), 0.002, 0.9)
        if r.u() < 0.5:
            put(y, plop(r), r.u(0.03, 0.07), 0.35)
        put(y, fade(bp(r.white(0.02), 1800, 8000) * np.exp(-t(0.02) / 0.003), 0.0002, 0.004), 0.0, 0.22)
    else:
        put(y, modes(r, [r.u(420, 700), r.u(900, 1500), r.u(2100, 3300)], [0.016, 0.009, 0.004], [1, 0.6, 0.4], 0.12, 0.0004, 0.05), 0.001, 0.8)
        put(y, fade(hp(r.white(0.02), 2500) * np.exp(-t(0.02) / 0.0025), 0.0002, 0.004), 0.0, 0.2)
    return level(fade(y, 0.0004, 0.06), -20)


def hum(r, sec, layer):
    """the drone under the county. Every partial fits the loop exactly, so it never repeats audibly"""
    x = np.arange(n(sec)) / SR
    snap = lambda f: round(f * sec) / sec
    y = np.zeros(len(x))
    parts = {
        "low": [(36.0, 1.0), (36.31, 0.9), (54.2, 0.55), (72.1, 0.5), (72.43, 0.42), (108.4, 0.22)],
        "mid": [(144.3, 0.6), (145.05, 0.55), (216.2, 0.6), (217.4, 0.5), (289.0, 0.45), (361.7, 0.4), (433.0, 0.34), (434.1, 0.3), (505.2, 0.2)],
        "high": [(577.3, 0.6), (579.1, 0.55), (866.0, 0.42), (869.6, 0.4), (1155.2, 0.25), (1733.5, 0.16), (1739.0, 0.14), (2311.0, 0.07)],
    }[layer]
    for f, g in parts:
        a = loop_wander(r, sec, 0.12 if layer == "low" else 0.22, 0.35, 1)
        y += g * a * np.sin(TAU * snap(f) * x + r.u(0, TAU) + 0.35 * loop_wander(r, sec, 0.3, -1, 1))
    c = {"low": 60, "mid": 240, "high": 1000}[layer]
    y += {"low": 0.25, "mid": 0.22, "high": 0.10}[layer] * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / c) / 0.35) ** 2)) * loop_wander(r, sec, 0.2, 0.2, 1)
    return level(drive(y / np.max(np.abs(y)), 1.5), {"low": -16, "mid": -20, "high": -24}[layer])


def night(r, sec):
    """late in the year: two crickets left, and nothing answering"""
    m = n(sec)
    y = 0.02 * loop_noise(r, sec, lambda f: np.exp(-(np.log(np.maximum(f, 1) / 5200) / 0.5) ** 2))
    for f0, every, g in ((4310, 1.07, 0.6), (3870, 1.63, 0.32)):
        at = r.u(0, 1)
        while at < sec - 0.6:
            if r.u() < 0.72:
                for k in range(r.g.integers(3, 6)):
                    x = t(0.022)
                    put(y, np.sin(TAU * f0 * (1 + r.nrm(0.003)) * x) * np.sin(np.pi * x / 0.022) ** 1.3, at + k * 0.043, g * r.u(0.7, 1))
            at += every * r.u(0.93, 1.1) if r.u() < 0.9 else r.u(3, 6)
    return level(y, -30)


# ---- the one in the wall: paper over sticks, and it breathes through the paper
def flutter(r, f, depth, sharp=2.2):
    """a loose sheet with air going past it. f: how often it slaps, an array; 1 where it's clear of its frame, less where it's on it"""
    ph = np.cumsum(f * (1 + 0.10 * r.nrm(1, len(f)) * 0.3)) / SR + r.u()
    return 1 - depth * (0.5 + 0.5 * np.cos(TAU * ph)) ** sharp


def reed(r, f0, rough=0.7):
    """the edge of a sheet of paper with somebody blowing across it as hard as they can"""
    m = len(f0)
    x = glottal(r, f0, rough)
    x = x / (np.std(x) + 1e-9) + 0.5 * r.nrm(1, m)
    x = throat(x, [(np.clip(f0 * 1.9, 500, 3400), 260, 1.0), (1750, 320, 0.8), (3150, 480, 0.6), (5200, 1100, 0.25)])
    return drive(x / (np.max(np.abs(x)) + 1e-9), 2.4)


def crumple(r, sec, count, soft=1.0, when=None):
    """paper that's been stiff for years being made to bend"""
    y = crackle(r, sec, count, when or (lambda: r.u()), (900, 6200), (0.0005, 0.0024), (0.15, 0.9), 0.6)
    low = crackle(r, sec, max(2, count // 9), when or (lambda: r.u()), (260, 700), (0.003, 0.009), (0.2, 0.7), 0.4)
    return bp(y, 700, 7500 * soft) + 0.8 * low


def lodger_breath(r):
    """in, and a wait, and out"""
    a, b = r.u(0.95, 1.25), r.u(1.1, 1.45)
    gap = r.u(0.16, 0.3)
    y = np.zeros(n(a + gap + b + 0.12))
    m = n(a)
    air = r.white(a) * 0.8 + r.pink(a) * 0.5
    x = throat(air, [(np.linspace(640, 930, m), 150, 0.9), (np.linspace(1700, 2350, m), 240, 1.0), (3500, 520, 0.45)])
    e = np.sin(np.pi * np.linspace(0, 1, m) ** 0.8) ** 0.8
    x = x / np.std(x) * e * flutter(r, np.linspace(17, 31, m), 0.55)
    whistle = bp(air, 2050, 2350) * e ** 3
    put(y, x + 0.35 * whistle / np.std(whistle), 0.01)
    # it draws the sheet in against its mouth, and there's the tick of it going taut
    put(y, crumple(r, 0.12, 7), a - 0.05, 0.9)
    m = n(b)
    air = r.white(b) * 0.7 + r.pink(b) * 0.7
    x = throat(air, [(np.linspace(560, 420, m), 160, 1.0), (np.linspace(1380, 1090, m), 230, 0.8), (2600, 420, 0.35)])
    e = np.clip(np.linspace(0, 12, m), 0, 1) * np.exp(-np.linspace(0, 2.6, m))
    put(y, x / np.std(x) * e * flutter(r, np.linspace(27, 9, m), 0.75, 1.6) * 0.95, a + gap)
    put(y, crumple(r, 0.5, 9, 0.8), a + gap + b * 0.55, 0.5)
    return level(fade(y, 0.01, 0.09), -27)


def lodger_voice(r, mood):
    if mood == "idle":
        # something in its throat, and all of it's dry
        sec = r.u(0.7, 1.25)
        rate = np.linspace(r.u(34, 50), r.u(16, 24), n(sec))
        y = creak(r, sec, rate, [(r.u(560, 680), 0.012, 1.0), (r.u(1350, 1600), 0.007, 0.8), (2750, 0.004, 0.5)], 0.6, 0.22, np.sin(np.pi * np.linspace(0, 1, n(sec))) ** 0.7)
        # the mouth goes on opening the whole way through it
        a, b = r.u(1150, 1400), r.u(620, 760)
        y = y / (np.max(np.abs(y)) + 1e-9)
        z = moving(y, np.linspace(a, b, len(y)) if r.u() < 0.6 else np.linspace(b, a, len(y)), 190)
        y = 0.45 * y + 0.9 * z / (np.max(np.abs(z)) + 1e-9)
        for _ in range(r.g.integers(1, 4)):
            put(y, modes(r, [r.u(1150, 1700), r.u(2500, 3300)], [0.009, 0.005], [1, 0.7], 0.06, 0.0003), r.u(0.05, sec - 0.1), r.u(0.4, 0.8))
        return level(fade(y, 0.005, 0.05), -24)
    if mood == "alert":
        sec = r.u(0.42, 0.56)
        m = n(sec)
        air = r.white(sec)
        y = throat(air, [(np.linspace(700, 1250, m), 170, 0.8), (np.linspace(1900, 3100, m), 300, 1.0), (4600, 900, 0.5)])
        y = y / np.std(y) * np.clip(np.linspace(0, 1.25, m), 0, 1) ** 1.6 * flutter(r, np.linspace(30, 74, m), 0.6)
        out = np.concatenate([y, np.zeros(n(0.16))])
        put(out, crumple(r, 0.1, 16), sec - 0.02, 1.8)
        return level(fade(out, 0.004, 0.04), -17)
    if mood == "chase":
        y = np.zeros(n(1.05))
        at = 0.01
        for k in range(r.g.integers(3, 6)):
            sec = r.u(0.10, 0.16)
            m = n(sec)
            f0 = np.linspace(r.u(380, 520), r.u(280, 360), m)
            x = reed(r, f0, 0.9) * 0.55 + 0.5 * throat(r.white(sec), [(900, 200, 1), (2300, 360, 0.9)])
            put(y, x * np.sin(np.pi * np.linspace(0, 1, m)) ** 0.6 * flutter(r, np.full(m, r.u(60, 90)), 0.5), at, r.u(0.6, 1))
            at += sec + r.u(0.03, 0.07)
        return level(fade(y[:n(at + 0.05)], 0.003, 0.04), -17)
    if mood == "attack":
        sec = r.u(0.42, 0.55)
        m = n(sec)
        u = np.linspace(0, 1, m)
        f0 = r.u(760, 940) * (1 + 0.3 * np.exp(-((u - 0.18) / 0.12) ** 2) - 0.45 * u)
        x = reed(r, f0, 0.75) * np.clip(u * 18, 0, 1) * (1 - u) ** 0.6 * flutter(r, np.linspace(95, 48, m), 0.55)
        put(x, crumple(r, 0.3, 50), 0.0, 0.8)
        return level(fade(x, 0.002, 0.05), -13)
    if mood == "hurt":
        sec = r.u(0.24, 0.36)
        m = n(sec)
        u = np.linspace(0, 1, m)
        x = reed(r, r.u(900, 1150) * (1 - 0.5 * u), 0.9) * np.clip(u * 30, 0, 1) * (1 - u) ** 0.9
        out = np.zeros(n(0.6))
        put(out, x, 0.0)
        put(out, crumple(r, 0.45, 70, 1.0, lambda: r.u() ** 2), 0.01, 1.1)
        return level(fade(out, 0.001, 0.05), -14)
    # it all comes out, and there's nothing left to hold the paper up
    sec = r.u(2.1, 2.6)
    m = n(sec)
    u = np.linspace(0, 1, m)
    f0 = 330 * np.exp(-1.5 * u) * (1 + 0.05 * r.wander(sec, 7)[:m])
    x = reed(r, f0, 1.0) * np.exp(-3.2 * u) * 0.8
    air = throat(r.white(sec) * 0.7 + r.pink(sec) * 0.6, [(np.linspace(820, 330, m), 170, 1.0), (np.linspace(1900, 950, m), 260, 0.7)])
    y = (x + 0.75 * air / np.std(air) * 0.3 * np.exp(-1.7 * u)) * flutter(r, 34 * np.exp(-2.4 * u) + 3, 0.8, 1.5) * np.clip(u * 40, 0, 1)
    put(y, crumple(r, 1.5, 110, 0.8, lambda: r.u() ** 1.6), sec * 0.36, 0.55)
    return level(fade(y, 0.003, 0.2), -16)


def lodger_hiss(r):
    sec = r.u(0.95, 1.25)
    m = n(sec)
    u = np.linspace(0, 1, m)
    air = r.white(sec)
    x = throat(air, [(2300 + 1500 * u, 700, 0.9), (4300 + 1300 * u, 1200, 1.0), (980, 240, 0.35)])
    x = x / np.std(x) * np.clip(u * 6, 0, 1) ** 1.4 * np.clip((1 - u) * 9, 0, 1) * flutter(r, 24 + 34 * u, 0.42)
    c = creak(r, sec, np.linspace(26, 60, m), [(640, 0.012, 1), (1500, 0.007, 0.8)], 0.5, 0.25)
    y = x + 0.9 * c / (np.max(np.abs(c)) + 1e-9)
    return level(fade(y, 0.006, 0.03), -17)


def lodger_shriek(r):
    sec = r.u(0.95, 1.25)
    m = n(sec)
    u = np.linspace(0, 1, m)
    f = r.u(1020, 1240) * (1 + 0.34 * np.clip(u * 9, 0, 1) - 0.62 * np.clip((u - 0.3) / 0.7, 0, 1) ** 1.4) * (1 + 0.035 * r.wander(sec, 17)[:m])
    a, b = reed(r, f, 0.55), reed(r, f * r.u(1.36, 1.45), 0.7)
    air = throat(r.white(sec), [(1300, 300, 1), (2900, 600, 0.9), (5200, 1300, 0.6)])
    e = np.clip(u * 45, 0, 1) * (1 - np.clip((u - 0.45) / 0.55, 0, 1) ** 1.3)
    y = (a + 0.7 * b + 0.45 * air / np.std(air) * 0.4) * e * flutter(r, 70 - 38 * u, 0.6)
    put(y, crumple(r, 0.4, 80, 1.0, lambda: r.u() ** 2), 0, 0.9)
    return level(fade(drive(y / np.max(np.abs(y)), 1.5), 0.001, 0.08), -10)


def lodger_pat(r):
    """a hand put down on a board: the ends of the fingers one after another, and then the heel of it"""
    y = np.zeros(n(0.24))
    at = 0.002
    for _ in range(r.g.integers(4, 6)):
        put(y, thump(r, r.u(230, 290), 140, 0.010), at, r.u(0.35, 0.6))
        put(y, grain(r, r.u(2100, 3300), 0.0016, 0.35), at, r.u(0.25, 0.5))
        at += r.u(0.006, 0.014)
    put(y, thump(r, 170, 92, 0.022), at + 0.008, 0.9)
    b = r.u(188, 226)
    put(y, modes(r, [b, b * 1.96, b * 3.3], [0.04, 0.026, 0.014], [1, 0.6, 0.35], 0.2, 0.001, 0.03), at + 0.008, 0.6)
    put(y, sole(r, 900, 4800, 0.006, 0.06), at + 0.004, 0.25)
    return level(fade(presence(y, 5), 0.0005, 0.04), -23)


def lodger_pad(r):
    """a bare foot with no weight on it to speak of"""
    y = np.zeros(n(0.32))
    put(y, thump(r, 150, 84, 0.026), 0.002, 0.8)
    put(y, sole(r, 280, 1700, 0.012, 0.1), 0.004, 0.7)
    put(y, sole(r, 420, 2600, 0.008, 0.08), r.u(0.045, 0.07), 0.35)
    # and it sticks a little, coming up
    put(y, bp(r.white(0.03) * env(0.03, 0.012, 0.006), 1500, 4200), r.u(0.16, 0.2), 0.12)
    return level(fade(presence(y, 5), 0.0005, 0.05), -23)


def lodger_joint(r):
    """knuckles, but it hasn't got that many knuckles"""
    y = np.zeros(n(r.u(0.3, 0.6)))
    at = 0.004
    while at < len(y) / SR - 0.08:
        f = r.u(700, 1500)
        put(y, modes(r, [f, f * 1.83, f * 3.1], [0.008, 0.005, 0.003], [1, 0.8, 0.5], 0.05, 0.0003, 0.02), at, r.u(0.3, 1))
        put(y, thump(r, 260, 150, 0.006), at, 0.4)
        at += r.u(0.02, 0.13)
    return level(fade(y, 0.0005, 0.03), -20)


def lodger_clutch(r):
    """both hands over your ears: the thud of it, and everything there was to hear going a long way off"""
    sec = 1.7
    m = n(sec)
    y = np.zeros(m)
    put(y, thump(r, 105, 46, 0.07, 0.5), 0.0, 1.5)
    put(y, thump(r, 190, 80, 0.02, 0.2), r.u(0.012, 0.03), 0.9)
    x = crumple(r, 0.5, 90, 1.0, lambda: r.u() ** 2.2)
    dull = np.zeros(len(x))
    for k, f in enumerate((7000, 3400, 1500, 700)):
        e = np.zeros(len(x))
        i, j = int(len(x) * k / 4), min(len(x), int(len(x) * (k + 1.4) / 4))
        e[i:j] = np.hanning(j - i) ** 0.5
        dull += lp(x, f) * e
    put(y, dull, 0.0, 1.5)
    # the sea in a shell
    air = r.pink(sec)
    roar = throat(air, [(178, 46, 1.0), (430, 80, 0.8), (790, 130, 0.5)])
    u = np.linspace(0, 1, m)
    y += roar / np.std(roar) * 0.16 * np.clip(u * 7, 0, 1) * (1 - u) ** 0.8 * (0.8 + 0.2 * np.sin(TAU * 1.25 * u * sec))
    return level(fade(presence(y, 9), 0.0008, 0.2), -13)


def tap_glass(r):
    """one long finger on a window"""
    y = np.zeros(n(0.4))
    f = r.u(590, 700)
    put(y, cane(r), 0.002, 0.45)
    put(y, modes(r, [f, f * 2.24, f * 3.61, f * 5.5, f * 8.1], [0.05, 0.034, 0.024, 0.014, 0.008], [1, 0.9, 0.7, 0.5, 0.3], 0.3, 0.0002, 0.025), 0.002, 0.8)
    put(y, thump(r, 160, 118, 0.02), 0.002, 0.7)
    # the putty went years ago
    for _ in range(r.g.integers(2, 5)):
        put(y, grain(r, r.u(2600, 4300), 0.0018, 0.3), 0.012 + r.u(0, 0.05), r.u(0.08, 0.22))
    return level(fade(presence(y, 5), 0.0003, 0.06), -20)


def bed_springs(r):
    """an iron bed that's had nobody in it for a while"""
    sec = r.u(0.7, 1.3)
    y = np.zeros(n(sec + 0.5))
    for _ in range(r.g.integers(2, 5)):
        d = r.u(0.16, 0.42)
        m = n(d)
        f = r.u(420, 640)
        x = creak(r, d, np.linspace(r.u(60, 110), r.u(120, 210), m) if r.u() < 0.6 else np.linspace(190, 80, m), [(f, 0.022, 1.0), (f * 2.13, 0.016, 0.9), (f * 3.9, 0.009, 0.6), (f * 6.1, 0.005, 0.3)], 0.35, 0.05, np.sin(np.pi * np.linspace(0, 1, m)) ** 0.6)
        # and it goes up, or down, as the weight comes on
        up = r.u(0.10, 0.26) * (1 if r.u() < 0.65 else -1)
        at = np.cumsum(1 + up * np.linspace(-1, 1, m))
        x = np.interp(np.clip(at, 0, m - 1), np.arange(m), x) * np.clip(np.linspace(0, 9, m), 0, 1) * np.clip(np.linspace(7, 0, m), 0, 1)
        put(y, x / (np.max(np.abs(x)) + 1e-9), r.u(0, sec - d), r.u(0.4, 0.9))
    for _ in range(3):
        f = r.u(190, 270)
        put(y, modes(r, [f, f * 2.7, f * 5.1], [0.16, 0.10, 0.05], [1, 0.6, 0.3], 0.5, 0.002, 0.04), r.u(0, sec * 0.7), 0.16)
    put(y, thump(r, 90, 58, 0.05), 0.01, 0.4)
    return level(fade(presence(y, 5), 0.003, 0.12), -21)


def pip(r, sec):
    """a disc of brass the size of a fingernail, being told to say one thing four thousand times a second"""
    t = np.arange(n(sec + 0.012)) / SR
    y = np.sin(2 * np.pi * 4096 * t) + 0.34 * np.sin(2 * np.pi * 3 * 4096 * t + 0.4)
    on = np.clip(t / 0.0009, 0, 1) * np.where(t < sec, 1, np.exp(-(t - sec) / 0.0022))
    y *= on * (1 - 0.25 * np.exp(-t / 0.006))
    return y + 0.05 * modes(r, [1500, 2600], [0.004, 0.003], [1, 0.6], sec + 0.012, 0.0002, 0.1)[:len(t)]


def watch_pips(r, groups, pips, sec, gap, rest):
    """what your watch has to say about it"""
    y = np.zeros(n(groups * (pips * gap + rest) + 0.05))
    for g in range(groups):
        for k in range(pips):
            put(y, pip(r, sec), 0.004 + g * (pips * gap + rest) + k * gap, 1.0)
    return level(fade(lp(y, 9500), 0.0005, 0.01), -29)


# ------------------------------------------------------------------ sheets: name -> (recipe, how many)
def saw_stroke(r):
    """there and back again through a plank: teeth, one after another, and the plank humming with it"""
    out = np.zeros(n(0.62))
    for at, sec, gain, lo in ((0.0, r.u(0.24, 0.3), 1.0, 700), (0.33, r.u(0.18, 0.23), 0.55, 1000)):
        m = n(sec)
        u = np.linspace(0, 1, m)
        speed = np.sin(np.pi * np.clip(u, 0, 1)) ** 0.6
        teeth = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(r.u(95, 120) * speed) / SR + 0.8 * r.wander(sec, 30)[:m])
        x = bp(r.white(sec), lo, 6800) * (0.35 + 0.65 * teeth ** 2)
        hollow = reson(r.white(sec) * teeth ** 3, r.u(290, 350), 70)
        y = x / np.std(x) * 0.2 + hollow / np.std(hollow) * 0.13
        put(out, y * speed, at, gain)
    return level(fade(out, 0.003, 0.04), -17)


def grind(r):
    """a blade on a wheel somebody's cranking: it bites, and it sings, and it goes round"""
    sec = r.u(0.95, 1.15)
    m = n(sec)
    x = t(sec)[:m]
    f = r.u(2300, 2900)
    lump = 0.62 + 0.38 * np.sin(2 * np.pi * r.u(6.5, 8) * x + r.u(0, 6))
    hiss = bp(r.white(sec), 1500, 9500)[:m]
    ring = sum(reson(r.white(sec), f * k, 40)[:m] * g / 60 for k, g in ((1, 1), (1.52, 0.7), (2.31, 0.4)))
    y = hiss / np.std(hiss) * 0.2 + ring / np.std(ring) * 0.1
    y = y * lump * np.minimum(1, x * 14) * np.minimum(1, (sec - x) * 7)
    low = lp(r.white(sec), 170)[:m]
    y += low / np.std(low) * 0.05 * lump
    return level(fade(drive(y, 1.2), 0.01, 0.06), -18)


def tape_pull(r):
    """a yard of it off the roll, in jerks"""
    sec = r.u(0.42, 0.6)
    out = np.zeros(n(sec + 0.12))
    at = 0.0
    while at < sec:
        p = at / sec
        g = r.white(0.02) * env(0.02, 0.0004, r.u(0.002, 0.005))
        put(out, bp(g, 900 + 900 * p, 7600), at, r.u(0.45, 1) * (0.6 + 0.4 * p))
        at += r.u(0.0016, 0.0044)
    put(out, bp(r.white(0.05) * env(0.05, 0.001, 0.014), 500, 5200), sec + 0.02, 2.4)
    return level(fade(out, 0.004, 0.03), -16)


def wire_twist(r):
    """fence wire round a pair of pliers"""
    out = np.zeros(n(0.55))
    base = r.u(1500, 1950)
    for k in range(int(r.u(3, 5.99))):
        at = 0.02 + k * r.u(0.085, 0.12)
        put(out, creak(r, 0.09, r.u(150, 260), [(base * (1 + 0.05 * k), 0.006, 1), (base * 2.37, 0.004, 0.5), (430, 0.01, 0.4)], 0.8), at, 0.5)
        put(out, modes(r, [base * 1.7, base * 2.9, base * 4.3], [0.03, 0.02, 0.012], [1, 0.6, 0.4], 0.12), at + 0.05, r.u(0.12, 0.25))
    return level(fade(out / (np.max(np.abs(out)) + 1e-9), 0.003, 0.05), -18)


def head_off(r):
    """what was holding it goes, all at once, and it's away through the air"""
    out = np.zeros(n(0.75))
    put(out, bp(r.white(0.05) * env(0.05, 0.0004, 0.011), 600, 7000), 0, 1.3)
    put(out, crackle(r, 0.12, 16, lambda: r.u() ** 1.6, (900, 3400), (0.004, 0.012), (0.3, 0.9)), 0.004, 0.8)
    f = r.u(620, 820)
    put(out, modes(r, [f, f * 2.41, f * 4.1, f * 6.3], [0.34, 0.2, 0.1, 0.05], [1, 0.7, 0.5, 0.3], 0.7), 0.004, 0.32)
    sec = 0.5
    u = np.linspace(0, 1, n(sec))
    w = bp(r.white(sec), 300, 1900)[: len(u)] * np.sin(np.pi * u) * (0.55 + 0.45 * np.sin(2 * np.pi * r.u(11, 15) * u * sec))
    put(out, w / np.std(w) * 0.09, 0.08, 1)
    return level(fade(out, 0.001, 0.08), -14)



def paper(r):
    """a sheet of it, put down in front of you"""
    sec = r.u(0.32, 0.42)
    u = np.linspace(0, 1, n(sec))
    w = bp(r.white(sec), 1500, 9000)[: len(u)] * np.sin(np.pi * u ** 0.7) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * (3 * u + r.u() + 0.6 * np.sin(5 * u)))))
    out = np.zeros(n(sec + 0.2))
    put(out, w / (np.std(w) + 1e-9), 0, 0.10)
    put(out, crackle(r, sec, 60, lambda: r.u(0, sec), (1800, 8000), (0.0006, 0.003), (0.1, 0.8), 0.6), 0, 0.20)
    put(out, bp(r.white(0.05) * env(0.05, 0.001, 0.012), 500, 4000), sec * 0.93, 0.5)
    return level(fade(out, 0.004, 0.06), -20)


def rubber_stamp(r):
    """off the pad, and down, and the desk under it"""
    out = np.zeros(n(0.45))
    put(out, thump(r, 170, 78, 0.05), 0.004, 1.2)
    f = r.u(250, 300)
    put(out, modes(r, [f, f * 1.9, f * 3.3, f * 5.2], [0.07, 0.045, 0.025, 0.012], [1, 0.6, 0.4, 0.25], 0.3), 0.004, 0.7)
    put(out, bp(r.white(0.04) * env(0.04, 0.0005, 0.008), 700, 5000), 0.003, 0.9)
    put(out, bp(r.white(0.05) * env(0.05, 0.004, 0.014), 900, 4200), r.u(0.13, 0.17), 0.28)  # and it lets go
    return level(fade(out, 0.0005, 0.06), -15)


def scab_break(r):
    """crockery, more or less, and something wet under it"""
    y = np.zeros(n(0.7))
    put(y, slab(r, r.u(0.9, 1.4), 1.2), 0.002, 0.8)
    put(y, thump(r, 170, 80, 0.035), 0.002, 0.8)
    at = 0.004
    for _ in range(r.g.integers(5, 9)):
        at += r.u(0.008, 0.06)
        put(y, slab(r, r.u(0.5, 1.1), 0.8), at, r.u(0.25, 0.7) * max(0.2, 1 - at / 0.5))
    y += 0.5 * crackle(r, 0.7, 70, lambda: 0.004 + abs(r.nrm(0.12)), (1800, 7600), (0.0006, 0.003), (0.1, 0.9), 0.45)
    return level(fade(presence(y, 4), 0.0004, 0.1), -14)


SHEETS = {
    "Steps": [("Step" + k.capitalize(), (lambda k: lambda r: step(r, k))(k), 8) for k in ("dirt", "leaves", "moss", "mud", "gravel", "sand", "stone", "wood", "carpet", "metal", "glass", "water")]
    + [("Cloth", cloth, 10)],
    "Breath": [("In0", lambda r: breath(r, "in", 0.05), 4), ("Out0", lambda r: breath(r, "out", 0.05), 4), ("In1", lambda r: breath(r, "in", 0.4), 5), ("Out1", lambda r: breath(r, "out", 0.4), 5),
               ("In2", lambda r: breath(r, "in", 0.72), 5), ("Out2", lambda r: breath(r, "out", 0.72, 0, 0.06), 5), ("In3", lambda r: breath(r, "in", 1.0), 5), ("Out3", lambda r: breath(r, "out", 1.0, 0, 0.16), 6),
               ("InCold", lambda r: breath(r, "in", 0.35, 0.7), 3), ("OutCold", lambda r: breath(r, "out", 0.35, 0.75), 3), ("Gasp", gasp, 4), ("Cough", cough, 5),
               ("Grunt", lambda r: grunt(r, 0.15), 6), ("Pain", lambda r: grunt(r, 0.9), 6), ("Heart", heart, 1), ("Stomach", growl_stomach, 3), ("Chatter", chatter, 3)],
    "Fresh": [(f"Fresh{m.capitalize()}", (lambda m: lambda r: fresh_voice(r, m))(m), k) for m, k in (("idle", 8), ("alert", 6), ("chase", 8), ("attack", 6), ("hurt", 6), ("die", 4))],
    "Resident": [(f"Resident{m.capitalize()}", (lambda m: lambda r: resident_voice(r, m))(m), k) for m, k in (("idle", 8), ("alert", 5), ("chase", 6), ("attack", 5), ("hurt", 5), ("die", 4))]
    + [("Tick", tick, 12)],
    "Doorman": [(f"Doorman{m.capitalize()}", (lambda m: lambda r: doorman_voice(r, m))(m), k) for m, k in (("idle", 5), ("alert", 3), ("attack", 4), ("hurt", 3), ("die", 2))],
    "Crusted": [(f"Crusted{m.capitalize()}", (lambda m: lambda r: crusted_voice(r, m))(m), k) for m, k in (("idle", 6), ("alert", 3), ("chase", 5), ("charge", 4), ("attack", 4), ("hurt", 4), ("die", 2))]
    + [("PlateTink", plate_tink, 5), ("PlateHit", plate_hit, 6), ("PlateBreak", plate_break, 4)],
    "Dowser": [(f"Dowser{m.capitalize()}", (lambda m: lambda r: dowser_voice(r, m))(m), k) for m, k in (("idle", 8), ("alert", 4), ("attack", 5), ("hurt", 4), ("die", 2))]
    + [("Tap" + k.capitalize(), (lambda k: lambda r: dowser_tap(r, k))(k), c) for k, c in (("wood", 12), ("stone", 12), ("soft", 8), ("metal", 6))] + [("Plant", dowser_plant, 4)],
    "Hands": [("Chip", lambda r: chip(r, False), 8), ("Crack", lambda r: chip(r, True), 6), ("WhooshLight", lambda r: whoosh(r, 0.1), 5), ("WhooshMid", lambda r: whoosh(r, 0.5), 5), ("WhooshHeavy", lambda r: whoosh(r, 0.95), 5),
              ("Nail0", lambda r: nail_hit(r, 0.0), 4), ("Nail1", lambda r: nail_hit(r, 0.5), 4), ("Nail2", lambda r: nail_hit(r, 1.0), 4), ("Squeal", nail_squeal, 6), ("Groan", lambda r: groan(r, 1.0), 6), ("GroanBig", lambda r: groan(r, 1.7), 5),
              ("Click", click, 3), ("Rattle", rattle, 5), ("Flesh", lambda r: flesh(r, 0.2), 6), ("FleshHard", lambda r: flesh(r, 0.9), 6), ("Spatter", spatter, 5), ("KnockBig", knock_big, 5), ("Bash", bash, 7), ("Thunder", thunder, 3)],
    "Coast": [("StepPier", pier_step, 8), ("Rung", rung, 6), ("Slap", slap, 5), ("Shingle", shingle, 5), ("HullKnock", hull_knock, 5), ("PierGroan", pier_groan, 5), ("RopeStretch", rope_stretch, 4), ("BuoyBell", buoy_bell, 3), ("Drip", drip, 6), ("Wings", wings, 3)],
    "Strand": [(f"Wrack{m.capitalize()}", (lambda m: lambda r: wrack_voice(r, m))(m), k) for m, k in (("idle", 7), ("alert", 4), ("chase", 6), ("attack", 5), ("hurt", 5), ("die", 3))]
    + [("WeedHeave", weed_heave, 5), ("WeedCreak", weed_creak, 7), ("WeedDrag", weed_drag, 7), ("FlareStrike", flare_strike, 3)],
    "Lodger": [(f"Lodger{m.capitalize()}", (lambda m: lambda r: lodger_voice(r, m))(m), k) for m, k in (("idle", 6), ("alert", 4), ("chase", 5), ("attack", 5), ("hurt", 5), ("die", 3))]
    + [("LodgerBreath", lodger_breath, 6), ("LodgerHiss", lodger_hiss, 4), ("LodgerShriek", lodger_shriek, 4), ("LodgerPat", lodger_pat, 10), ("LodgerPad", lodger_pad, 8), ("LodgerJoint", lodger_joint, 8), ("LodgerClutch", lodger_clutch, 3),
       ("TapGlass", tap_glass, 8), ("BedSprings", bed_springs, 5)],
    "Storm": [("ThunderNear", lambda r: storm(r, True), 3), ("ThunderFar", lambda r: storm(r, False), 6), ("Plip", plip, 12)],
    "Guns": [("Shot38", lambda r: gunshot(r, "gun38"), 4), ("Shot12", lambda r: gunshot(r, "gun12"), 4), ("ShotRifle", lambda r: gunshot(r, "rifle"), 4), ("ShotFar", shot_far, 4)]
    + [("Tail" + k.capitalize(), (lambda k: lambda r: shot_tail(r, k))(k), 3) for k in ("room", "woods", "town", "open")]
    + [("PumpBack", lambda r: pump(r, False), 4), ("PumpOn", lambda r: pump(r, True), 4)] + [("Bolt" + k.capitalize(), (lambda k: lambda r: bolt(r, k))(k), 4) for k in ("up", "back", "on", "down")]
    + [("CylOpen", lambda r: wheel(r, "open"), 3), ("CylClose", lambda r: wheel(r, "close"), 3), ("CylTick", lambda r: wheel(r, "tick"), 6), ("HamBack", lambda r: wheel(r, "ham"), 4), ("GunClick", dry, 4), ("GunStrain", strain, 5), ("GunFree", let_go, 4),
       ("CaseDrop", lambda r: dropped(r, BRASS, 1), 6), ("CaseSoft", lambda r: dropped(r, BRASS, 0.8, True, 0.35), 4), ("HullDrop", lambda r: dropped(r, HULL, 1), 5), ("HullSoft", lambda r: dropped(r, HULL, 0.9, True, 0.35), 3),
       ("CasesFall", lambda r: handful(r, 6, 0.9), 3), ("RoundsPick", pocketful, 4), ("RoundIn", lambda r: seated(r, False), 6), ("ShellIn", lambda r: seated(r, True), 5), ("GunUp", gun_up, 3)]
    + [("Bullet" + k.capitalize(), (lambda k: lambda r: struck_by_shot(r, k))(k), 4) for k in ("wood", "metal", "dirt", "stone")],
    "Small": [("ShotPipe", lambda r: small_shot(r, "pipe"), 4), ("ShotFlare", lambda r: small_shot(r, "flare"), 3), ("ShotNail", lambda r: small_shot(r, "nail"), 6), ("TipDown", lambda r: tipped(r, False), 3), ("TipUp", lambda r: tipped(r, True), 3), ("StripIn", strip_in, 3)],
    "Long": [("LeverDown", lambda r: lever(r, True), 4), ("LeverUp", lambda r: lever(r, False), 4), ("BowHaul", hauled, 4), ("BowCatch", caught, 3), ("BowTwang", twang, 4), ("BowNock", laid_on, 4)],
    "Bench": [("SawStroke", saw_stroke, 5), ("Grind", grind, 4), ("TapePull", tape_pull, 4), ("WireTwist", wire_twist, 4), ("HeadOff", head_off, 3)],
    "Report": [("Paper", paper, 3), ("Stamp", rubber_stamp, 2), ("Scab", scab_break, 5)],
    "Wrist": [("WatchChirp", lambda r: watch_pips(r, 1, 2, 0.05, 0.105, 0.02), 1), ("WatchAlarm", lambda r: watch_pips(r, 2, 4, 0.034, 0.07, 0.16), 1)],
    "Fog": [("Foghorn", foghorn, 2)],
    "Town": [("ChurchBell", church_bell, 2), ("RopePull", rope_pull, 2), ("SignSwing", sign_swing, 5), ("Halyard", halyard, 4), ("TinFlap", tin_flap, 5)],
}
LOOPS = {
    "BedForest": lambda r: wind_trees(r, 40), "BedHouse": lambda r: wind_house(r, 32), "BedRain": lambda r: rain(r, 26, "light"), "BedPour": lambda r: rain(r, 26, "pour"), "BedRoof": lambda r: rain(r, 26, "roof"), "BedNight": lambda r: night(r, 44),
    "BedTown": lambda r: wind_street(r, 38), "BedSurf": lambda r: surf(r, 34), "Buzz": lambda r: lamp_buzz(r, 7), "Reel": lambda r: reel(r, 10), "FlareBurn": lambda r: flare_burn(r, 8), "Trickle": lambda r: trickle(r, 9), "HornEngine": lambda r: horn_engine(r, 6),
    "HumLow": lambda r: hum(r, 36, "low"), "HumMid": lambda r: hum(r, 30, "mid"), "HumHigh": lambda r: hum(r, 34, "high"),
}
