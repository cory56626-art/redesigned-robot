#!/usr/bin/env python3
"""Asks the real engine for everything the game asks of the pretend one, and prints what it refuses.

  ask.py [STORY ...]     plays each story (tests/stories) in the pretend engine, writes down every property, event and
                         method it touches, then replays the lot in a script run on Roblox's servers
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
LUNE = os.environ.get("LUNE", "lune")
lines = set()
for story in sys.argv[1:] or ["walk", "house"]:
    subprocess.run([LUNE, "run", "tests/play.luau", story], env={**os.environ, "USAGE": "1"}, stdout=subprocess.DEVNULL, check=True)
    for l in open("build/usage.luau", encoding="utf8", errors="replace"):
        l = l.rstrip("\n")
        if len(l) > 6000:
            m = re.match(r'(C\("\w+","\w+",)', l)
            if not m:
                continue
            l = m.group(1) + "function() return end)"
        if re.match(r'G\("(Folder|Model|Workspace)","(World|[A-Z]\w+)"\)', l) and not re.match(r'G\("Workspace","(CurrentCamera|Terrain|Gravity|DistributedGameTime)"', l):
            continue  # looking for a child, not a property
        lines.add(l)
ls = sorted(lines, key=lambda l: (l[0] != "S", l))
chunks = ["task.spawn(function()\n" + "\n".join(ls[i:i + 50]) + "\nend)" for i in range(0, len(ls), 50)]
with open("build/usage_run.luau", "w") as f:
    f.write(open("tests/cloud/usage_head.luau").read() + "\n".join(chunks) + "\n" + open("tests/cloud/usage_tail.luau").read())
sys.exit(subprocess.run([sys.executable, "tools/rbx.py", "run", "build/usage_run.luau", "--timeout", "100"]).returncode)
