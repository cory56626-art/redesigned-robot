#!/usr/bin/env python3
"""Checks every engine property, event and method the game touches against Roblox's documentation, and prints the ones
an ordinary script on a real device isn't allowed to use. (Scripts sent through the API are allowed more, so ask.py
can't see this.)

  allowed.py [STORY ...]     plays each story in the pretend engine to find out what's touched
"""
import concurrent.futures, json, os, re, subprocess, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
LUNE = os.environ.get("LUNE", "lune")
CACHE = os.path.join("build", "docs")
os.makedirs(CACHE, exist_ok=True)
FINE = {"None"}
ODD = re.compile(r"Plugin|OpenCloud|RobloxScript|LocalUser|WritePlayer|NotAccessible|RobloxEngine|Internal|Assistant|RemoteCommand|TestLocalUser")


def page(cls):
    p = os.path.join(CACHE, cls + ".md")
    if not os.path.exists(p):
        try:
            r = urllib.request.Request(f"https://create.roblox.com/docs/reference/engine/classes/{cls}.md", headers={"User-Agent": "marrow-tools/1.0"})
            open(p, "wb").write(urllib.request.urlopen(r, timeout=30).read())
        except Exception as e:
            open(p, "w").write(f"missing {e}")
    return open(p, encoding="utf8", errors="replace").read()


def members(cls, seen=None):
    """name -> (security, capabilities), this class's own and everything it inherits"""
    seen = seen if seen is not None else set()
    if cls in seen:
        return {}
    seen.add(cls)
    t = page(cls)
    out = {}
    up = re.search(r"^inherits:\s*\n((?:\s*-\s*\w+\n)+)", t, re.M)
    for c in re.findall(r"-\s*(\w+)", up.group(1)) if up else []:
        out.update(members(c, seen))
    for m in re.finditer(r"^### (?:Property|Method|Event|Callback|Function): (?:\w+[.:])?(\w+)\s*\n+```json\n(.*?)\n```", t, re.M | re.S):
        try:
            d = json.loads(m.group(2))
        except ValueError:
            continue
        out[m.group(1)] = (d.get("security", "None"), d.get("capabilities", []), d.get("access", ""))
    return out


used = {}
for story in sys.argv[1:] or ["walk", "house"]:
    subprocess.run([LUNE, "run", "tests/play.luau", story], env={**os.environ, "USAGE": "1"}, stdout=subprocess.DEVNULL, check=True)
    for l in open("build/usage.luau", encoding="utf8", errors="replace"):
        m = re.match(r'([SGC])\("(\w+)","(\w+)"', l)
        if m:
            used.setdefault(m.group(2), {}).setdefault(m.group(3), set()).add(m.group(1))
with concurrent.futures.ThreadPoolExecutor(8) as ex:
    known = dict(zip(used, ex.map(members, used)))
bad = 0
for cls in sorted(used):
    if not known[cls]:
        print("no page for", cls)
        continue
    for k, how in sorted(used[cls].items()):
        hit = known[cls].get(k)
        if not hit:
            continue
        sec, caps, access = hit
        kinds = [sec] if isinstance(sec, str) else [sec.get("write" if "S" in how else "read", "None")]
        odd = [c for c in caps if ODD.search(c)]
        if any(x not in FINE for x in kinds) or odd or ("S" in how and "ReadOnly" in str(access)):
            bad += 1
            print(f"{cls}.{k} ({'/'.join(sorted(how))}): security {sec}, needs {caps}, {access}")
print(sum(len(v) for v in used.values()), "members checked,", bad, "not open to ordinary scripts")
