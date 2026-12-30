"""Upload changed county recordings only. Record each returned ID immediately."""
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import hashlib
import json
import rbx

ROOT = Path(__file__).resolve().parents[1] / "assets/sound/county"
LEDGER = ROOT / "ids.json"


def recordings():
    """Resolve the supplied alternate takes, preserving their order and sample boundaries."""
    files = json.loads(LEDGER.read_text())
    sheets = json.loads((ROOT / "sheets.json").read_text())
    result = {}
    for sheet, entries in sheets.items():
        source = ROOT / (sheet + ".ogg")
        if files[sheet]["hash"] != hashlib.sha256(source.read_bytes()).hexdigest():
            raise ValueError(f"Upload changed audio with tools/county_audio.py: {sheet}")
        for effect, spans in entries.items():
            if effect == "loop":
                effect, spans = sheet, [spans]
            if effect in result or not spans or any(a < 0 or b <= a for a, b in spans):
                raise ValueError(f"Invalid recording: {effect}")
            result[effect] = (files[sheet]["id"], spans)
    return result


def main():
    old = json.loads(LEDGER.read_text()) if LEDGER.exists() else {}
    sheets = json.loads((ROOT / "sheets.json").read_text())
    assert set(sheets) == {f.stem for f in ROOT.glob("*.ogg")}
    jobs = {}
    with ThreadPoolExecutor(max_workers=3) as workers:
        for name in sorted(sheets):
            path = ROOT / (name + ".ogg")
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            if old.get(name, {}).get("hash") != digest:
                job = workers.submit(rbx.upload, str(path), "Audio", "County " + name, "Marrow County " + name)
                jobs[job] = (name, digest)
        failed = []
        for job in as_completed(jobs):
            name, digest = jobs[job]
            try:
                asset = job.result()
            except Exception as e:
                print(name, str(e)[:180], flush=True)
                failed.append(name)
                continue
            old[name] = {"id": asset, "hash": digest}
            tmp = LEDGER.with_suffix(".tmp")
            tmp.write_text(json.dumps(old, indent=1, sort_keys=True) + "\n")
            tmp.replace(LEDGER)
            print(name, asset, flush=True)
        if failed:
            raise SystemExit("Check uploads for " + ", ".join(failed))


if __name__ == "__main__":
    main()
