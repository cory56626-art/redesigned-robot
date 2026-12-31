#!/usr/bin/env python3
"""Upload changed audio and regenerate SoundBank. Use --field to upload only the field pack."""
import argparse, hashlib, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "assets", "sound")]
import rbx
import county_audio, pack_audio
from bank import BEDS, SOUNDS

BUILD = os.environ.get("MARROW_BUILD", os.path.join(ROOT, "build")) + "/sound"
LEDGER = os.path.join(ROOT, "assets", "sound", "uploaded.json")
GAINS = os.path.join(ROOT, "assets", "sound", "gains.json")


def load(p, d):
    try:
        with open(p) as f:
            return json.load(f)
    except FileNotFoundError:
        return d


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--field", action="store_true", help="use the field recordings as the upload source")
    args = parser.parse_args()
    folder = os.path.join(ROOT, "assets", "sound", "field") if args.field else BUILD
    sheets = load(os.path.join(folder, "sheets.json"), {})
    if args.field:
        expected = {key for key in BEDS.values() if key.startswith("Field")} | {"FieldCues"}
        if set(sheets) != expected or {f[:-4] for f in os.listdir(folder) if f.endswith(".ogg")} != expected:
            sys.exit("Incomplete field pack. No uploads made.")
    led = load(LEDGER, {})
    if os.path.isdir(folder):
        for fn in sorted(os.listdir(folder)):
            if fn.endswith(".ogg"):
                name, p = fn[:-4], os.path.join(folder, fn)
                h = hashlib.sha256(open(p, "rb").read()).hexdigest()[:16]
                if led.get(name, {}).get("hash") != h:
                    i = rbx.upload(p, "Audio", "MC " + name, "Marrow County " + name)
                    led[name] = {"id": i, "hash": h, "map": sheets[name]}
                    print("uploaded", name, i, flush=True)
                    json.dump(led, open(LEDGER, "w"), indent=1, sort_keys=True)
    where = {}
    for sheet, e in led.items():
        for name, regions in e["map"].items():
            if name != "loop":
                where[name] = (e["id"], regions)
            else:
                where[sheet] = (e["id"], [regions])
    gains = load(GAINS, {})  # library id -> {"a": start, "b": end, "g": what to turn it up by}, from tools/survey.py
    out = ["--!strict", "-- Written by tools/sounds.py from assets/sound/bank.py. Don't edit by hand.",
           "export type Clip = { id: number, a: number?, b: number?, len: number?, g: number? }",
           "export type Layer = { clips: { Clip }, vol: number, lo: number, hi: number, chance: number?, delay: number? }",
           "export type Sound = { layers: { Layer }, near: number, far: number, prio: number, caption: string?, huge: number? }", "", "local sounds: { [string]: Sound } = {"]
    num = lambda x: ("%.4f" % x).rstrip("0").rstrip(".")
    # Which set each sound comes from was settled one at a time (choice.json). Anything not in there is as it first was
    choice = load(os.path.join(ROOT, "assets", "sound", "choice.json"), {})
    recordings = {k: (*v, 1) for k, v in county_audio.recordings().items() if choice.get(k) == "county"} | pack_audio.recordings()

    def takes(name):
        asset, spans, g = recordings[name]
        return ", ".join(f"{{ id = {asset}, a = {a}, b = {b}" + (f", g = {num(g)}" if g != 1 else "") + " }" for a, b in spans)

    # Each new take is a complete mix. Keep the cue's spatial settings,
    # pitch range and main gain without playing the old layers over it.
    def emit(target, name, s, replace):
        layers = []
        for l in s["layers"][:1] if replace else s["layers"]:
            if replace:
                clips = takes(name)
            elif "own" in l:
                i, regions = where[l["own"]]
                clips = ", ".join(f"{{ id = {i}, a = {num(a)}, b = {num(b)} }}" for a, b in regions)
            elif "cut" in l:
                clips = ", ".join(f"{{ id = {i}, a = {num(a)}, b = {num(b)}, g = {num(g)} }}" for i, a, b, g in l["cut"])
            else:
                cs = []
                for i in l["lib"]:
                    g = gains.get(str(i), {})
                    if g.get("skip"):
                        continue
                    cs.append(f"{{ id = {i}, a = {num(g['a'])}, b = {num(g['b'])}, g = {num(g['g'])} }}" if "b" in g else f"{{ id = {i}, len = {num(l['sec'])} }}")
                clips = ", ".join(cs)
            x = f"{{ vol = {num(l['vol'])}, lo = {num(l['lo'])}, hi = {num(l['hi'])}"
            for k in ("chance", "delay"):
                if l[k]:
                    x += f", {k} = {num(l[k])}"
            layers.append(x + f", clips = {{ {clips} }} }}")
        cap = f', caption = "{s["caption"]}"' if s["caption"] else ""
        target.append(f'\t{name} = {{ near = {num(s["near"])}, far = {num(s["far"])}, prio = {s["prio"]}{cap}, layers = {{')
        target += [f"\t\t{x}," for x in layers]
        target.append("\t} },")

    for name, s in SOUNDS.items():
        emit(out, name, s, name in recordings)

    # The imported creature bank has no Python recipes. Preserve its
    # headers and first layer settings just like the authored cues above.
    with open(os.path.join(ROOT, "assets", "sound", "beasts.txt")) as f:
        for block in f.read().split("\t} },"):
            if not block.strip():
                continue
            lines = block.strip("\n").splitlines()
            name = lines[0].split()[0]
            if name in recordings:
                prefix, separator, _ = lines[1].partition("clips = ")
                if not separator:
                    raise ValueError("Missing clips for " + name)
                lines = [lines[0], prefix + "clips = { " + takes(name) + " } },"]
            out.extend(lines)
            out.append("\t} },")
    out += ["}", "", "local beds: { [string]: Clip } = {"]
    for b, sheet in BEDS.items():
        if b in recordings:
            asset, spans, _ = recordings[b]
            duration = spans[0][1]
        else:
            asset, duration = led[sheet]["id"], led[sheet]["map"]["loop"][1]
        out.append(f'\t{b} = {{ id = {asset}, len = {num(duration)} }},')
    lib = sorted({i for name, s in SOUNDS.items() if name not in recordings
                  for l in s["layers"] for i in l.get("lib", [])})
    new = [i for i in lib if str(i) not in gains]
    out += ["}", "", "-- library recordings nobody's device has listened to yet (Measure)", "local library: { number } = { " + ", ".join(map(str, new)) + " }", "", "-- the sheets the recordings are on, the ones you'd miss first in front", "local sheets = { " + ", ".join(map(str, pack_audio.sheets())) + " }",
             "", "return { sounds = sounds, beds = beds, library = library, sheets = sheets }", ""]
    with open(os.path.join(ROOT, "src", "shared", "SoundBank.luau"), "w") as f:
        f.write("\n".join(out))
    print(len(SOUNDS), "sounds,", len(lib), "library recordings,", len(new), "of them unmeasured,", len(led), "uploads")


if __name__ == "__main__":
    main()
