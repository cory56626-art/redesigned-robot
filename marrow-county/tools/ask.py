#!/usr/bin/env python3
"""Asks the real engine for everything the game asks of the pretend one, and prints what it refuses.

  ask.py [STORY ...]     plays each story (tests/stories) in the pretend engine, writes down every property, event and
                         method it touches, then replays the lot in a script run on Roblox's servers
  ask.py --own [...]     the same, but asked by one of the place's own scripts on a real test server. It's slower, and
                         it's the one that counts: a script sent through the API is allowed things a player's isn't
"""
import json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
LUNE = os.environ.get("LUNE", "lune")
lines = set()
own = "--own" in sys.argv
for story in [a for a in sys.argv[1:] if a != "--own"] or ["walk", "house"]:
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
if not own:
    sys.exit(subprocess.run([sys.executable, "tools/rbx.py", "run", "build/usage_run.luau", "--timeout", "100"]).returncode)

# a copy of the place with the questions in it, saved but never made the live version
os.replace("build/usage_run.luau", "build/usage_run.server.luau")


def under(node):
    for k, v in node.items():
        if k == "$path":
            node[k] = "../" + v
        elif isinstance(v, dict) and k != "$properties":
            under(v)


project = json.load(open("default.project.json"))
under(project["tree"])
project["tree"]["ServerScriptService"]["Asking"] = {"$path": "usage_run.server.luau"}
json.dump(project, open("build/asking.project.json", "w"))
subprocess.run([os.environ.get("ROJO", "rojo"), "build", "build/asking.project.json", "-o", "build/asking.rbxl"], check=True, stdout=subprocess.DEVNULL)
saved = subprocess.run([sys.executable, "tools/rbx.py", "publish", "build/asking.rbxl", "--save"], check=True, capture_output=True, text=True).stdout
version = json.loads(saved[saved.index("{"):])["version"]
print("asking from version", version)
sys.exit(subprocess.run([sys.executable, "tools/rbx.py", "live", "tests/cloud/asked.luau", "--version", str(version), "--timeout", "90"]).returncode)
