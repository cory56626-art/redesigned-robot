#!/usr/bin/env python3
"""Searches Roblox's licensed audio library: findsounds.py "query|min|max" ...   prints id, seconds, title, description"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rbx
src = open(os.path.join(rbx.ROOT, "tools", "findsounds.luau")).read()
qs = []
for a in sys.argv[1:]:
    p = a.split("|")
    qs.append([p[0]] + [int(x) for x in p[1:3]] + ([int(p[3])] if len(p) > 3 else []))
state, res, logs, _, err = rbx.run(src.replace("__Q__", json.dumps(qs)), 200)
if state != "COMPLETE":
    sys.exit(f"{state} {err} {logs[-3:]}")
d = json.loads(res[0])
top = int(os.environ.get("TOP", "14"))
for q in qs:
    print("##", "|".join(map(str, q)))
    series = {}
    for i, t, s, desc in d.get(q[0], []):
        text = desc.replace("\n", " ").split("  Duration")[0].split("  Full Name")[0]
        series.setdefault(text, []).append((i, s))
    for text, ids in list(series.items())[:top]:
        print(f"  {text[:105]}: " + " ".join(f"{i}({s:.0f})" for i, s in ids[:10]))
