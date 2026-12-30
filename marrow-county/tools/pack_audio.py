"""The second pack of recordings, and which set each sound in the game comes from.

choice.json says, sound by sound: "pack" (this one), "county" (version 102's) or nothing, which means the first ones.
So to put one back, take its line out (or change it), run tools/sounds.py, and that's all: only "pack" ones need a sheet.
levels.json says how loud each sound was, as it was first played in the game, and how high its highest peak, so a new
recording comes in at that level.

  pack_audio.py --from FOLDER   cut the pack's MP3s into sheets (assets/sound/pack/*.ogg, sheets.json)
  pack_audio.py                 upload any sheet that's changed (ids.json), one at a time as they come back
"""
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import argparse, csv, hashlib, json, subprocess

SOUND = Path(__file__).resolve().parents[1] / "assets/sound"
ROOT = SOUND / "pack"
SR = 44100
LOOPS = {"BedForest", "BedNight", "BedHouse", "BedSurf", "BedTown", "BedRain", "BedRoof", "BedPour", "HumLow", "HumMid", "HumHigh", "FlareBurn", "LampBuzz", "Trickle", "Reel"}


def load(p, d):
    return json.loads(Path(p).read_text()) if Path(p).exists() else d


def recordings():
    """name -> (asset, [[start, end], ...], gain), for the sounds that come from this pack"""
    choice, ids, out = load(SOUND / "choice.json", {}), load(ROOT / "ids.json", {}), {}
    for sheet, entries in load(ROOT / "sheets.json", {}).items():
        digest = hashlib.sha256((ROOT / (sheet + ".ogg")).read_bytes()).hexdigest()
        for effect, e in entries.items():
            if choice.get(effect) == "pack":
                if ids.get(sheet, {}).get("hash") != digest:
                    raise ValueError(f"Upload changed audio with tools/pack_audio.py: {sheet}")
                out[effect] = (ids[sheet]["id"], e["at"], e["g"])
    return out


def sheets():
    """The ones with short sounds on, what you'd miss first in front"""
    ids, first = load(ROOT / "ids.json", {}), ["Footsteps", "Body", "Combat", "Barricades", "Fresh", "Dogs", "Shots", "Weapons", "Crusted", "Lodger", "Wendigo"]
    have = [s for s in load(ROOT / "sheets.json", {}) if s not in LOOPS]
    return [ids[s]["id"] for s in sorted(have, key=lambda s: (first.index(s) if s in first else 99, s))]


def loud(x, sr=SR, whole=False):
    """The loudest twentieth of a second (or all of it, for a loop), the way an ear or a phone's speaker weighs it"""
    import numpy as np
    n = max(len(x), 4096)
    f = np.fft.rfftfreq(n, 1 / sr)
    a = 12194**2 * f**4 / ((f**2 + 20.6**2) * np.sqrt((f**2 + 107.7**2) * (f**2 + 737.9**2)) * (f**2 + 12194**2)) * 1.2589
    y = np.fft.irfft(np.fft.rfft(x, n) * a, n)
    if whole:
        return float(10 * np.log10((y * y).mean() + 1e-12))
    w = int(0.05 * sr)
    c = np.cumsum(np.concatenate([np.zeros(w), y * y]))
    return float(10 * np.log10((c[w:] - c[:-w]).max() / w + 1e-12))


def held(x, top, around=False):
    """Kept under a height by turning it down for a moment, not by cutting its top off"""
    import numpy as np
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    mode, n = "wrap" if around else "nearest", int(0.006 * SR) | 1
    need = np.minimum(1, top / np.maximum(maximum_filter1d(np.abs(x), 2 * n + 1, mode=mode), 1e-9))
    return x * uniform_filter1d(uniform_filter1d(need, n, mode=mode), n, mode=mode)


def settle(v, level, peak, loop):
    """Every take at about the level the sound's always had, and none of them spiking a lot higher than it ever did"""
    import numpy as np
    at = [loud(x, whole=loop) for x in v]
    mid = float(np.median(at))
    out = []
    for x, a in zip(v, at):
        goal = level + float(np.clip(a - mid, -2.5, 2.5)) # (some difference is what makes them different)
        top, g = max(1.25 * peak, 0.55 if not loop else 0), 10 ** ((goal - a) / 20)
        for _ in range(4):
            y = held(x * g, top, loop)
            g *= 10 ** (float(np.clip(goal - loud(y, whole=loop), 0, 2)) / 20)
        out.append(held(x * g, top, loop))
    return out


def cut(folder):
    import numpy as np, soundfile as sf
    choice, levels = load(SOUND / "choice.json", {}), load(SOUND / "levels.json", {})
    rows = [r for r in csv.DictReader(open(Path(folder) / "Index.csv")) if choice.get(r["Effect"]) == "pack"]
    takes = {}
    for r in rows:
        p = Path(folder) / r["Category"] / f"{r['Effect']}_{int(r['Take']):02d}.mp3"
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).copy()
        if r["Effect"] not in LOOPS:
            # an MP3 starts a little late, and a blow has to land when it lands
            on = np.nonzero(np.abs(x) > np.abs(x).max() * 10 ** (-46 / 20))[0]
            x = x[max(0, on[0] - int(0.003 * SR)):min(len(x), on[-1] + int(0.03 * SR))]
            a, b = int(0.0015 * SR), min(len(x) // 3, int(0.02 * SR))
            x[:a] *= np.linspace(0, 1, a)
            x[-b:] *= np.linspace(1, 0, b) ** 1.5
        takes.setdefault((r["Category"], r["Effect"]), []).append(x)
    sheets = {}
    for (category, effect), v in takes.items():
        level, peak = levels[effect]
        bed = effect.startswith(("Bed", "Hum")) # (a bed's played as it comes: Ambience only turns it up and down)
        v = settle(v, level, min(peak, 0.75) if bed else max(peak, 0.1), effect in LOOPS)
        k = 1 if bed else 0.89 / max(np.abs(x).max() for x in v)
        g = 1 / k
        sheets.setdefault(effect if effect in LOOPS else category.replace(" ", ""), []).append((effect, [x * k for x in v], g))
    for old in ROOT.glob("*.ogg"):
        if old.stem not in sheets:
            old.unlink()
    index = {}
    for sheet, items in sheets.items():
        parts, at, reg = [], 0, {}
        if sheet not in LOOPS:
            parts, at = [np.zeros(int(0.05 * SR))], int(0.05 * SR)
        for effect, v, g in items:
            spans = []
            for x in v:
                spans.append([round(at / SR, 5), round((at + len(x)) / SR, 5)])
                parts.append(x)
                at += len(x)
                if sheet not in LOOPS:
                    parts.append(np.zeros(int(0.08 * SR)))
                    at += int(0.08 * SR)
            reg[effect] = {"at": spans, "g": round(float(min(max(g, 0.02), 4)), 3)}
        x = np.concatenate(parts)
        with sf.SoundFile(str(ROOT / (sheet + ".ogg")), "w", SR, 1, format="OGG", subtype="VORBIS", compression_level=0.25) as f:
            for i in range(0, len(x), SR):
                f.write(x[i:i + SR].astype("float32"))
        index[sheet] = reg
        print(f"{sheet}: {len(reg)} sounds, {sum(len(e['at']) for e in reg.values())} takes, {len(x) / SR:.0f} s")
    (ROOT / "sheets.json").write_text(json.dumps(index, indent=1) + "\n")


def upload():
    import rbx
    ids = load(ROOT / "ids.json", {})
    jobs, failed = {}, []
    with ThreadPoolExecutor(max_workers=3) as workers:
        for name in load(ROOT / "sheets.json", {}):
            path = ROOT / (name + ".ogg")
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            if ids.get(name, {}).get("hash") != digest:
                jobs[workers.submit(rbx.upload, str(path), "Audio", "MC sound " + name, "Marrow County sound: " + name)] = (name, digest)
        for job in as_completed(jobs):
            name, digest = jobs[job]
            try:
                ids[name] = {"id": job.result(), "hash": digest}
            except Exception as e:
                print(name, str(e)[:200], flush=True)
                failed.append(name)
                continue
            (ROOT / "ids.json").write_text(json.dumps(ids, indent=1, sort_keys=True) + "\n")
            print(name, ids[name]["id"], flush=True)
    if failed:
        raise SystemExit("Not uploaded: " + ", ".join(failed))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--from", dest="folder")
    a = p.parse_args()
    cut(a.folder) if a.folder else upload()
