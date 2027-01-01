#!/usr/bin/env python3
"""Every check there is, on one build, as fast as this machine will go.

  tests/all.py [PLACE.rbxl]            all of it. What's already been run on this very build isn't run again
  tests/all.py PLACE --after REV       only what has to do with what's changed since REV, and a few that try everything
  tests/all.py PLACE --only REGEX      only those (by name: "pair fire", "night", "save", "siege marsh")
  tests/all.py PLACE --again           whatever's been run before too
  tests/all.py PLACE --learn           what's wrong now is what's to be expected (tests/known.json)
  tests/all.py PLACE --list
  tests/all.py PLACE --shard 3/20 --out FILE    one machine's share of it, out of twenty; what came of it goes in FILE
  tests/all.py --together FOLDER       what all of those came to between them

GitHub does it with twenty machines whenever this branch is pushed: .github/workflows/marrow-tests.yml.

The slow ones go first, so that nothing's left waiting for one of them at the end. Something that goes wrong has two more
goes: chance has a good deal to do with some of these. Prints only what's worse than tests/known.json says it always is.
The scenes are in tests/scenes.txt. Logs are in build/checks/<the build>/, and so is a copy of the tests as they were when it
started: that's what's run, so you can go on working on them.
"""
import argparse, concurrent.futures, hashlib, json, os, re, shutil, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
KNOWN = "tests/known.json"
LUNE = os.environ.get("LUNE", "lune")
# the same answers sooner: fast code for the tests' own scripts as well as the game's, and a quicker allocator if there is one
QUICK = {"LUNE_LUAU_JIT": "true"}
for x in ("/usr/lib/x86_64-linux-gnu/libjemalloc.so.2", "/usr/lib/aarch64-linux-gnu/libjemalloc.so.2"):
    if os.path.exists(x):
        QUICK["LD_PRELOAD"] = x
BAD = re.compile(r"WRONG:|FAULT x|STORY BROKE|^FAILED|\bstack traceback\b", re.M)
TALLY = re.compile(r"(\d+) (?:wrong|WRONG|failed)\b|\bwrong: (\d+)|(\d+) things wrong|hurt \d+ times, (\d+) of them by something not there|stuck (\d+)")
# these try nearly everything there is between them
CORE = r"^(rules|save solo|first_evening|solo|house a|fight a|siege a|mixed|kitbag|friend a|pad a|thumbs small|night duo 1|siege farmhouse 1|nav)"


class Job:
    def __init__(self, name, args, env, story=None, limit=280, stat=None):
        self.name, self.args, self.env, self.story, self.limit, self.stat = name, args, env, story, limit, stat


def jobs(sizes):
    out = []
    for line in open("tests/scenes.txt"):
        line = line.split("#")[0].split()
        if line:
            env = dict(x.split("=", 1) for x in line[2:])
            env["SPOTS"] = env.get("SPOTS", "").replace(";", " ")
            env = {k: v for k, v in env.items() if v}
            limit = max(280, int(env.pop("T", 0)))
            out.append(Job(" ".join(line[:2]), ["tests/play.luau", line[0]], env, line[0], limit))
    for x in ("rules", "nav", "rooms", "shift"):
        out.append(Job(x, ["tests/" + x], {}))
    for x in ("nav", "rooms"):
        out.append(Job(x + " ellery", ["tests/" + x], {"COUNTY": "ellery"}))
    out.append(Job("plans", ["tests/plans"], {"SIZES": sizes, "OUT": "build/plans.json"}))
    for x in ("solo", "friend", "early", "odd", "belt", "pack", "pair", "long", "terms", "crossing", "crossed", "crossup", "crossowed", "path"):
        out.append(Job("save " + x, ["tests/save"], {"PART": x}))
    out.append(Job("save title", ["tests/save"], {"PART": "solo", "TITLE": "1"}))
    for x, k in (("town", "resident"), ("slip", "fresh"), ("woods", "fresh"), ("point", "resident")):
        out.append(Job("street " + x, ["tests/streets"], {"WHERE": x, "KINDS": k}))
    for n in range(1, 9):
        out.append(Job(f"siege farmhouse {n}", ["tests/night"], dict(MODE="siege", BOTS="2", BOARDS="2", MINUTES="6", SEED=str(n)), stat="siege"))
    for h in ("bunkhouse", "cottage", "office", "sheriff", "marsh"):
        for n in range(1, 5):
            out.append(Job(f"siege {h} {n}", ["tests/night"], dict(MODE="siege", BOTS="2", BOARDS="2", MINUTES="6", SEED=str(n), HOUSE=h), stat="siege"))
    for n in range(1, 5):
        out.append(Job(f"night duo {n}", ["tests/night"], dict(BOTS="2", MINUTES="14", SEED=str(n)), stat="night"))
    for n in range(1, 9):
        out.append(Job(f"night solo {n}", ["tests/night"], dict(BOTS="1", MINUTES="12", SEED=str(n)), stat="night"))
    for name, bots, day, n in (("solo 1", 1, 1, 1), ("solo 2", 1, 3, 2), ("solo 3", 1, 5, 6), ("duo 1", 2, 3, 2)):
        out.append(Job(f"night ellery {name}", ["tests/night"], dict(COUNTY="ellery", BOTS=str(bots), DAY=str(day), MINUTES="12", SEED=str(n)), stat="night"))
    return out


def digest(*paths):
    h = hashlib.sha256()
    for p in paths:
        if p and os.path.exists(p):
            h.update(open(p, "rb").read())
    return h.hexdigest()[:12]


def judge(log, code):
    """How much is wrong with it, and what it had to say for itself"""
    log = re.sub(r"^ *\d+\.\d ", "", log, flags=re.M)  # the time it was, which isn't a number of things wrong
    n = len(BAD.findall(log))
    told = 0
    for m in TALLY.finditer(log):
        told = max(told, sum(int(x) for x in m.groups() if x))
    said = [x.strip() for x in log.splitlines() if BAD.search(x) or re.search(r"\b[1-9]\d* (wrong|WRONG|failed)\b", x)]
    if code == 124 or code is None:
        return max(n, told, 1), ["took too long"] + said
    return max(n, told), said


def changed(rev):
    out = subprocess.run(["git", "diff", "--name-only", rev, "--", "src", "tests", "assets", "default.project.json"], capture_output=True, text=True, check=True).stdout.split()
    return [x.replace("marrow-county/", "", 1) for x in out]


def touched(js, files):
    """The jobs that name any of the modules those files are"""
    mods = {re.sub(r"(\.server|\.client)?\.luau$", "", os.path.basename(f)) for f in files if f.startswith("src/")} - {"Main"}
    stories = {os.path.basename(f)[:-5] for f in files if f.startswith("tests/stories/")}
    word = re.compile(r"\b(" + "|".join(map(re.escape, mods)) + r")\b") if mods else None
    keep = []
    for j in js:
        src = open(f"tests/stories/{j.story}.luau").read() if j.story else ""
        head = "\n".join(x for x in src.splitlines() if "P.client(" in x or "P.server(" in x or "Shared." in x)
        if re.search(CORE, j.name) or j.story in stories or (word and word.search(head)):
            keep.append(j)
    return keep


def share(js, known, i, n):
    """The i-th of n lots, each of them about as much work as any other. Every machine works out the same lots"""
    lots = [[0, []] for _ in range(n)]
    for j in sorted(js, key=lambda j: (-known.get(j.name, {}).get("secs", 60), j.name)):
        lot = min(lots, key=lambda x: x[0])
        lot[0] += known.get(j.name, {}).get("secs", 60)
        lot[1].append(j)
    return lots[i - 1][1]


def flagged(name, got, known):
    want = known.get(name, {}).get("bad", 0)
    flag = "WORSE" if got["bad"] > want else f"chancy ({len(got['tries'])} goes)" if len(got["tries"]) > 1 else ""
    if not flag:
        return ""
    x = got["tries"][0] if flag != "WORSE" else min(got["tries"], key=lambda x: x["bad"])
    return f"{flag}: {name}: {got['bad']} wrong, {want} expected. " + " | ".join(x["said"][:3])[:400] + f"  ({x['log']})"


def summing(names, results, known, took):
    """What they come to between them. Returns the ones that are worse, and the lines to say it in"""
    out, held = [], {}
    for k in names:
        s = results[k].get("stat")
        if s and k.startswith("siege "):
            h = held.setdefault(k.split()[1], [0, 0])
            h[0] += "held" in s
            h[1] += 1
    if held:
        out.append("sieges held: " + ", ".join(f"{k} {x} of {n}" for k, (x, n) in sorted(held.items())))
    for kind in ("duo", "solo", "ellery"):
        ls = [results[k]["stat"] for k in names if k.startswith("night " + kind)]
        if ls:
            n = lambda pat: sum(int(m[1]) for m in (re.search(pat, x) for x in ls) if m)
            out.append(f"nights, {kind}: {len(ls)} of them, {n(r'deaths (\d+)')} deaths, {n(r'killed (\d+)')} killed, reached the house {n(r'house (\d+)')} times")
    worse = [k for k, v in results.items() if v["bad"] > known.get(k, {}).get("bad", 0)]
    out.append(f"{len(names)} checks{took} ({sum(t['secs'] for v in results.values() for t in v['tries']) / 60:.0f} minutes of work). " + (f"{len(worse)} WORSE THAN BEFORE: {', '.join(sorted(worse))}" if worse else "Nothing worse than before."))
    return worse, out


def together(folder, js, known):
    """Everything all the machines had to say. One that never finished has left some undone, and that's as bad as going wrong"""
    results = {}
    for at, _, files in os.walk(folder):
        for f in files:
            if f.endswith(".json"):
                results.update(json.load(open(os.path.join(at, f))))
    names = [j.name for j in js if j.name in results]
    missing = [j.name for j in js if j.name not in results]
    notes = [x for x in (flagged(k, results[k], known) for k in names) if x]
    worse, lines = summing(names, results, known, "")
    if missing:
        lines.append(f"{len(missing)} NEVER RUN: {', '.join(missing)}")
    print("\n".join(notes + lines))
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as f:
            f.write("## Marrow County\n\n" + "\n\n".join(lines) + "\n\n" + "".join(f"- {x}\n" for x in notes))
        flat = lambda x: x.replace("%", "%25").replace("\n", " ")
        for x in notes:
            print(("::error::" if x.startswith("WORSE") else "::notice::") + flat(x))
        for x in lines:
            print(("::error::" if missing and x is lines[-1] else "::notice::") + flat(x))
    return 1 if worse or missing else 0


def main():
    a = argparse.ArgumentParser()
    a.add_argument("place", nargs="?", default="build/x.rbxl")
    a.add_argument("--after"), a.add_argument("--only"), a.add_argument("--jobs", type=int, default=os.cpu_count() or 4)
    a.add_argument("--again", action="store_true"), a.add_argument("--learn", action="store_true"), a.add_argument("--list", action="store_true")
    a.add_argument("--sizes", default=os.environ.get("SIZES", "build/kit.json"))
    a.add_argument("--shard"), a.add_argument("--out"), a.add_argument("--together")
    a = a.parse_args()
    js = jobs(a.sizes)
    if a.after:
        js = touched(js, changed(a.after))
    if a.only:
        js = [j for j in js if re.search(a.only, j.name)]
    known = json.load(open(KNOWN)) if os.path.exists(KNOWN) else {}
    if a.together:
        return together(a.together, js, known)
    if a.shard:
        js = share(js, known, *map(int, a.shard.split("/")))
    if a.list:
        for j in js:
            print(j.name, known.get(j.name, {}))
        return 0
    harness = digest(*(f"tests/{x}.luau" for x in ("engine", "play", "night", "save", "rules")))
    build = digest(a.place)
    where = f"build/checks/{build}"
    os.makedirs(where, exist_ok=True)
    was = os.path.abspath(f"{where}/as_it_was")
    shutil.rmtree(was, ignore_errors=True)
    shutil.copytree(".", was, ignore=shutil.ignore_patterns("build", ".cache", "__pycache__"))
    os.symlink(os.path.abspath("build"), was + "/build")
    js.sort(key=lambda j: -known.get(j.name, {}).get("secs", 60))
    t0, done, results = time.time(), 0, {}

    def play(j):
        slug = j.name.replace(" ", "_")
        note = f"{where}/{slug}.json"
        key = harness + digest(was + "/" + (f"tests/stories/{j.story}.luau" if j.story else j.args[0] + ".luau"))
        if not a.again and os.path.exists(note):
            old = json.load(open(note))
            if old["key"] == key:
                for x in old["tries"]:  # (by today's rules)
                    x["bad"], x["said"] = judge(open(x["log"], errors="replace").read(), x.get("code", 0))
                old["bad"] = min(x["bad"] for x in old["tries"])
                return j, old, True
        want = known.get(j.name, {}).get("bad", 0)
        tries = []
        for go in range(3):
            log = f"{where}/{slug}{'' if go == 0 else '.' + str(go + 1)}.log"
            t = time.time()
            env = {**os.environ, **QUICK, "PLACE": os.path.abspath(a.place), **j.env}
            env.pop("SHOTS", None)
            with open(log, "w") as f:
                try:
                    code = subprocess.run([LUNE, "run", *j.args], cwd=was, env=env, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, timeout=j.limit).returncode
                except subprocess.TimeoutExpired:
                    code = None
            text = open(log, errors="replace").read()
            bad, said = judge(text, code)
            tries.append({"bad": bad, "secs": round(time.time() - t, 1), "said": said[:6], "log": log, "code": code})
            if bad <= want:
                break
        got = {"key": key, "tries": tries, "bad": min(x["bad"] for x in tries), "secs": tries[0]["secs"]}
        if j.stat:
            line = [x for x in text.splitlines() if x.startswith("SIEGE" if j.stat == "siege" else "NIGHT")]
            got["stat"] = line[-1] if line else "nothing said"
        json.dump(got, open(note, "w"))
        return j, got, False

    print(f"{len(js)} checks on {a.place} ({build}), {a.jobs} at a time", flush=True)
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as ex:
        for f in concurrent.futures.as_completed([ex.submit(play, j) for j in js]):
            j, got, old = f.result()
            done += 1
            results[j.name] = got
            said = flagged(j.name, got, known)
            if said:
                print(f"[{time.time() - t0:4.0f}s {done}/{len(js)}] {said}", flush=True)
            elif done % 40 == 0:
                print(f"[{time.time() - t0:4.0f}s {done}/{len(js)}]", flush=True)
    worse, lines = summing([j.name for j in js], results, known, f" in {(time.time() - t0) / 60:.1f} minutes")
    print("\n".join(lines))
    if a.out:
        json.dump(results, open(a.out, "w"))
        return 0  # (whoever puts them all together says how it went)
    if a.learn:
        for k, v in results.items():
            known[k] = {"secs": round(v["secs"]), **({"bad": v["bad"]} if v["bad"] else {})}
    else:
        for k, v in results.items():
            known.setdefault(k, {})["secs"] = round(v["secs"])
    json.dump(known, open(KNOWN, "w"), indent=0, sort_keys=True)
    return 1 if worse else 0


if __name__ == "__main__":
    sys.exit(main())
