#!/usr/bin/env python3
"""Upload changed audio and regenerate SoundBank. Use --field to upload only the field pack."""
import argparse, hashlib, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "assets", "sound")]
import rbx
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
    for name, s in SOUNDS.items():
        layers = []
        for l in s["layers"]:
            if "own" in l:
                i, regions = where[l["own"]]
                clips = ", ".join(f"{{ id = {i}, a = {num(a)}, b = {num(b)} }}" for a, b in regions)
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
        out.append(f'\t{name} = {{ near = {num(s["near"])}, far = {num(s["far"])}, prio = {s["prio"]}{cap}, layers = {{')
        out += [f"\t\t{x}," for x in layers]
        out.append("\t} },")
    # the goats' and the Wendigo's, whose recipes aren't here: they came in with somebody else's version of the game, and are
    # kept as they were written
    with open(os.path.join(ROOT, "assets", "sound", "beasts.txt")) as f:
        out += f.read().rstrip("\n").split("\n")
    out += ["}", "", "local beds: { [string]: Clip } = {"]
    for b, sheet in BEDS.items():
        out.append(f'\t{b} = {{ id = {led[sheet]["id"]}, len = {num(led[sheet]["map"]["loop"][1])} }},')
    lib = sorted({i for s in SOUNDS.values() for l in s["layers"] for i in l.get("lib", [])})
    new = [i for i in lib if str(i) not in gains]
    out += ["}", "", "-- library recordings nobody's device has listened to yet (Measure)", "local library: { number } = { " + ", ".join(map(str, new)) + " }", "", "return { sounds = sounds, beds = beds, library = library }", ""]
    with open(os.path.join(ROOT, "src", "shared", "SoundBank.luau"), "w") as f:
        f.write("\n".join(out))
    print(len(SOUNDS), "sounds,", len(lib), "library recordings,", len(new), "of them unmeasured,", len(led), "uploads")


if __name__ == "__main__":
    main()
