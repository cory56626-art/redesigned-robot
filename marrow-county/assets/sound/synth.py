"""Small sound-making kit: noise, filters, struck things, rubbed things, breath and throats. Everything is mono, 44.1 kHz."""
import os
import numpy as np
from scipy import signal

SR = 44100
TAU = 2 * np.pi


def n(sec):
    return int(round(sec * SR))


def t(sec):
    return np.arange(n(sec)) / SR


class R:
    """A repeatable source of chance"""

    def __init__(self, seed):
        self.g = np.random.default_rng(seed)

    def u(self, a=0.0, b=1.0, k=None):
        return self.g.uniform(a, b, k)

    def nrm(self, s=1.0, k=None):
        return self.g.normal(0, s, k)

    def white(self, sec):
        return self.g.normal(0, 1, n(sec))

    def pink(self, sec, slope=0.5):
        m = n(sec)
        f = np.fft.rfft(self.g.normal(0, 1, m))
        k = np.arange(len(f))
        k[0] = 1
        x = np.fft.irfft(f / k ** slope, m)
        return x / (np.std(x) + 1e-9)

    def wander(self, sec, rate, lo=-1.0, hi=1.0):
        """slow random movement, `rate` changes a second"""
        m = n(sec)
        k = max(4, int(sec * rate) + 4)
        p = self.g.uniform(0, 1, k)
        x = np.linspace(0, k - 3.001, m)
        i = x.astype(int)
        f = x - i
        a, b, c, d = p[i], p[i + 1], p[np.minimum(i + 2, k - 1)], p[np.minimum(i + 3, k - 1)]
        y = b + 0.5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
        return lo + (hi - lo) * np.clip(y, 0, 1)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [max(lo, 10), min(hi, SR / 2 - 100)], "band", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return signal.sosfilt(signal.butter(order, min(f, SR / 2 - 100), "low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return signal.sosfilt(signal.butter(order, f, "high", fs=SR, output="sos"), x)


def reson(x, f, bw):
    """one resonance (a formant), gain 1 at its peak"""
    r = np.exp(-np.pi * bw / SR)
    a = [1, -2 * r * np.cos(TAU * f / SR), r * r]
    b = [(1 - r * r) * 0.5, 0, -(1 - r * r) * 0.5]
    return signal.lfilter(b, a, x)


def moving(x, f, bw, block=256):
    """a resonance that moves: f and bw are arrays as long as x"""
    y = np.zeros(len(x) + block)
    win = np.hanning(block * 2)
    pad = np.concatenate([np.zeros(block), x, np.zeros(block)])
    f = np.concatenate([np.full(block, f[0]), f, np.full(block, f[-1])])
    bw = np.broadcast_to(bw, x.shape) if np.ndim(bw) else np.full(len(x), bw)
    bw = np.concatenate([np.full(block, bw[0]), bw, np.full(block, bw[-1])])
    out = np.zeros(len(pad) + block * 4)
    for s in range(0, len(pad) - block * 2, block):
        c = s + block
        seg = np.concatenate([pad[s:s + block * 2] * win, np.zeros(block * 2)])
        out[s:s + block * 4] += reson(seg, float(f[c]), float(bw[c]))
    return out[block:block + len(x)]


def env(sec, attack, decay, curve=1.0, hold=0.0):
    x = t(sec)
    a = np.clip(x / max(attack, 1e-4), 0, 1) ** curve
    d = np.exp(-np.clip(x - attack - hold, 0, None) / decay)
    return a * d


def bell(sec, peak, rise, fall):
    x = t(sec)
    return np.where(x < peak, np.exp(-((x - peak) / rise) ** 2), np.exp(-((x - peak) / fall) ** 2))


def fade(x, a=0.002, b=0.01):
    x = x.copy()
    i, j = min(n(a), len(x)), min(n(b), len(x))
    if i:
        x[:i] *= np.linspace(0, 1, i)
    if j:
        x[-j:] *= np.linspace(1, 0, j) ** 1.5
    return x


def put(dst, x, at, gain=1.0):
    i = n(at)
    if i >= len(dst):
        return dst
    m = min(len(x), len(dst) - i)
    if i < 0:
        x, m, i = x[-i:], min(len(x) + i, len(dst)), 0
    dst[i:i + m] += x[:m] * gain
    return dst


def modes(r, freqs, decays, gains, sec, strike=0.0015, spread=0.0):
    """something solid being struck: a handful of ringing modes. strike is how soft the hammer is"""
    x = t(sec)
    y = np.zeros(len(x))
    for f, d, g in zip(freqs, decays, gains):
        f = f * (1 + r.nrm(spread)) if spread else f
        y += g * np.exp(-x / d) * np.sin(TAU * f * x + r.u(0, 0.4))
    if strike > 0:
        y = lp(y, 0.35 / strike, 1)
    return fade(y, 0.0004, 0.01)


def grain(r, f, d, noise=0.3):
    sec = d * 6
    x = t(sec)
    e = np.exp(-x / d)
    return fade(e * ((1 - noise) * np.sin(TAU * f * x + r.u(0, TAU)) + noise * r.nrm(0.8, len(x))), 0.0002, 0.001)


def crackle(r, sec, count, when, f, d, gain, noise=0.35):
    """a spill of tiny impacts. when(): 0..1 position; f, d, gain: (lo, hi)"""
    y = np.zeros(n(sec) + n(0.1))
    for _ in range(count):
        g = grain(r, np.exp(r.u(np.log(f[0]), np.log(f[1]))), r.u(*d), noise)
        put(y, g, np.clip(when(), 0, 1) * sec, r.u(*gain) ** 2 * (1 if r.u() < 0.9 else 1.8))
    return y[:n(sec)]


def stick(r, sec, rate, jitter=0.25):
    """times at which something rubbing catches and lets go. rate: hz array or number"""
    out, at = [], 0.0
    while at < sec:
        k = rate if np.isscalar(rate) else rate[min(int(at * SR), len(rate) - 1)]
        at += max(0.0006, (1 / max(k, 0.5)) * (1 + r.nrm(jitter)))
        out.append(at)
    return out[:-1]


def creak(r, sec, rate, body, bright=0.5, jitter=0.12, level=None):
    """stick-slip: each release rings the body. body: list of (freq, decay, gain)"""
    y = np.zeros(n(sec) + n(0.4))
    kick = np.zeros(len(y))
    for at in stick(r, sec, rate, jitter):
        i = int(at * SR)
        g = (level[min(i, len(level) - 1)] if level is not None else 1) * r.u(0.55, 1)
        w = max(2, int(r.u(6, 22) * (1.4 - bright)))
        kick[i:i + w] += g * np.hanning(w * 2)[w:][:len(kick[i:i + w])]
    for f, d, g in body:
        y += g * reson(kick, f, 1 / (np.pi * d))
    return y[:n(sec)] + hp(kick, 2500)[:n(sec)] * 0.15 * bright


def glottal(r, f0, rough=0.0, breath=0.0):
    """a voice's buzz before the mouth shapes it. f0: hz array. rough: 0..1 broken, doubled cycles"""
    m = len(f0)
    y = np.zeros(m + 4000)
    at, k = 0.0, 0
    while at < m - 2:
        f = max(18.0, f0[int(at)])
        p = SR / f * (1 + r.nrm(0.012 + 0.10 * rough))
        g = 1 + r.nrm(0.05 + 0.25 * rough)
        if rough > 0.3 and k % 2:
            g *= 1 - 0.6 * rough
        w = int(max(8, p * r.u(0.45, 0.62)))
        x = np.arange(w) / w
        pulse = np.sin(np.pi * x) ** 1.5 * (1 - x) ** 0.4 * x * 3
        i = int(at)
        y[i:i + w] += g * pulse[:max(0, len(y) - i)]
        at += max(p, 12)
        k += 1
    y = np.diff(y[:m], prepend=0) * 6
    if breath:
        y = y + r.white(m / SR)[:m] * breath * 0.12
    return y


def throat(x, formants, moves=None):
    """formants: list of (freq, width, gain); freq may be an array the length of x"""
    y = np.zeros(len(x))
    for f, bw, g in formants:
        y += g * (moving(x, f, bw) if np.ndim(f) else reson(x, f, bw))
    return y


def drive(x, k):
    return np.tanh(x * k) / np.tanh(k)


def norm(x, peak=0.9):
    return x * (peak / (np.max(np.abs(x)) + 1e-9))


def level(x, db=-20.0, peak=0.95):
    """to a loudness (rms of the loudest 50 ms), never clipping"""
    w = n(0.05)
    e = np.sqrt(np.convolve(x * x, np.ones(w) / w, "same").max()) if len(x) > w else np.sqrt(np.mean(x * x))
    y = x * 10 ** (db / 20) / (e + 1e-9)
    m = np.max(np.abs(y))
    if m > peak:
        y = np.where(np.abs(y) > peak * 0.7, np.sign(y) * (peak * 0.7 + peak * 0.3 * np.tanh((np.abs(y) - peak * 0.7) / (peak * 0.3))), y)
    return y


def loop_noise(r, sec, shape):
    """noise that loops without a seam. shape(f) -> gain at each frequency"""
    m = n(sec)
    f = np.fft.rfftfreq(m, 1 / SR)
    s = shape(f) * np.exp(1j * r.u(0, TAU, len(f)))
    s[0] = 0
    x = np.fft.irfft(s, m)
    return x / np.std(x)


def loop_wander(r, sec, rate, lo=0.0, hi=1.0, power=1.0):
    """slow movement that also loops without a seam"""
    m = n(sec)
    k = max(1, int(rate * sec))
    f = np.zeros(m // 2 + 1, complex)
    a = np.arange(1, k + 1)
    f[1:k + 1] = r.nrm(1, k) / a ** 0.5 * np.exp(1j * r.u(0, TAU, k))
    x = np.fft.irfft(f, m)
    x = (x - x.min()) / (x.max() - x.min())
    return lo + (hi - lo) * x ** power


def loop_filter(x, f):
    """a filter applied round the loop, so the seam stays invisible"""
    y = f(np.concatenate([x[-n(1.5):], x, x[:n(0.5)]]))
    return y[n(1.5):n(1.5) + len(x)]


def take(name, a, b):
    """from a to b seconds of a recording (the National Park Service's, in the public domain: where from is in the README)"""
    import soundfile as sf
    x, sr = sf.read(os.environ.get("MARROW_SRC", ".") + "/nps/" + name)
    x = x if x.ndim == 1 else x.mean(1)
    if sr != SR:
        x = signal.resample_poly(x, SR, sr)
    return x[n(a):n(b)] - np.mean(x[n(a):n(b)])


def scatter(r, x, sec, lo, hi, over, pitch=(1, 1)):
    """A few seconds of something steady made as long as you like: pieces of it, taken from anywhere, laid over each other
    `over` deep, each fading in and out. Loops without a seam"""
    m = n(sec)
    y = np.zeros(m)
    at = 0.0
    while at < sec:
        long, p = r.u(lo, hi), r.u(*pitch)
        k = n(long)
        from_ = r.u(0, len(x) - k * p - 2)
        piece = np.interp(np.arange(k) * p + from_, np.arange(len(x)), x) * np.sin(np.pi * (np.arange(k) + 0.5) / k)
        np.add.at(y, (n(at) + np.arange(k)) % m, piece)
        at += long / over * r.u(0.8, 1.2)
    return y


def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-9)


def phone(x):
    """what a phone's speaker keeps of it"""
    return hp(lp(x, 15000), 420, 4)


def presence(x, gap, most=16.0):
    """lifts what a small speaker can play until it's no more than `gap` dB under the whole sound"""
    def loud(y):
        w = n(0.05)
        return 10 * np.log10(np.convolve(y * y, np.ones(w) / w, "same").max() + 1e-12) if len(y) > w else rms_db(y)
    up = hp(x, 380, 2)
    g = 0.0
    y = x
    for _ in range(12):
        d = loud(y) - loud(phone(y))
        if d <= gap or g >= most:
            break
        g = min(most, g + max(0.8, (d - gap) * 0.7))
        y = x + (10 ** (g / 20) - 1) * up
    return y
