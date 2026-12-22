#!/usr/bin/env python3
"""Library recordings come at all sorts of levels, and a lot of them start with silence. Players' devices listen to each one
once (src/client/Measure.luau) and send back what they find. This collects it and writes assets/sound/gains.json, which
tools/sounds.py builds into the bank: where each recording really starts, where it ends, and what to turn it up by."""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import rbx

WANT = 0.62  # as in Measure.luau
ASK = """
local store = game:GetService("DataStoreService"):GetDataStore("Survey")
local keys, pages = {}, store:ListKeysAsync("", 100)
while true do
	for _, k in pages:GetCurrentPage() do table.insert(keys, k.KeyName) end
	if pages.IsFinished or #keys > 900 then break end
	pages:AdvanceToNextPageAsync()
end
table.sort(keys)
local got = {}
for i = #keys, math.max(1, #keys - 69), -1 do
	local ok, v = pcall(store.GetAsync, store, keys[i])
	if ok and type(v) == "string" then table.insert(got, v) end
end
return game:GetService("HttpService"):JSONEncode(got)
"""


def main():
    state, res, _, _, err = rbx.run(ASK, 150)
    if state != "COMPLETE":
        sys.exit(f"{state} {err}")
    p = os.path.join(ROOT, "assets", "sound", "gains.json")
    out = json.load(open(p)) if os.path.exists(p) else {}
    before = len(out)
    for text in json.loads(res[0]):
        for i, long, peak, _, first in re.findall(r"(\d{8,}):([\d.]+):([\d.]+):([\d.]+):([\d.]+)", text):
            long, peak, first = float(long), float(peak), float(first)
            if peak < 0.004 or long < 0.05:
                continue
            # it's called a start once it's past .03, which in a faint recording is a good way into it
            lead = 0.012 if peak > 0.3 else 0.06 if peak > 0.12 else 0.25
            out[i] = {"a": round(max(0.0, first - lead), 3), "b": round(long, 2), "g": round(min(5, max(0.35, WANT / peak)), 2)}
    json.dump(out, open(p, "w"), indent=0, sort_keys=True)
    print(f"{len(out)} recordings measured, {len(out) - before} of them new")


if __name__ == "__main__":
    main()
