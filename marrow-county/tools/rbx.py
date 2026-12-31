#!/usr/bin/env python3
"""Talks to Roblox's Open Cloud for Marrow County.

  rbx.py create                      make the private experience (once; writes roblox.json)
  rbx.py publish FILE.rbxl [--save]  put a place file live in the private experience (--save: don't publish)
  rbx.py run SCRIPT.luau [--timeout 120] [--out FILE]   run a script on Roblox's servers, print its logs and result
  rbx.py live SCRIPT.luau [--version N] [--timeout N]   the same, inside a real test server: place scripts run, physics runs
  rbx.py flights [N]                 what the last N play sessions wrote down (the game's own flight recorder)
  rbx.py servers VERSION             the servers that ran a version, and what they printed
  rbx.py info                        show the experience

The API key is never handled here: the environment's proxy adds it to requests to apis.roblox.com.
Outside that environment, set ROBLOX_API_KEY.
"""
import base64, json, mimetypes, os, sys, time, urllib.error, urllib.parse, urllib.request, uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONFIG = os.path.join(ROOT, "roblox.json")
API = "https://apis.roblox.com"
TEMPLATE = 95206881  # Roblox's own baseplate template


class ApiError(Exception):
    def __init__(self, code, body, url):
        super().__init__(f"{code} from {url}: {body[:600]}")
        self.code, self.body = code, body


def config():
    with open(CONFIG) as f:
        return json.load(f)


def request(method, path, body=None, files=None, headers=None, raw=False, tries=6, timeout=180):
    url = path if path.startswith("http") else API + path
    h = {"User-Agent": "marrow-tools/1.0"}
    if os.environ.get("ROBLOX_API_KEY") and url.startswith(API):
        h["x-api-key"] = os.environ["ROBLOX_API_KEY"]
    data = None
    if files is not None:
        b = "----marrow" + uuid.uuid4().hex
        parts = []
        for name, value in (body or {}).items():
            parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode())
        for name, (fname, content, ctype) in files.items():
            parts.append(f'--{b}\r\nContent-Disposition: form-data; name="{name}"; filename="{fname}"\r\nContent-Type: {ctype}\r\n\r\n'.encode() + content + b"\r\n")
        data = b"".join(parts) + f"--{b}--\r\n".encode()
        h["Content-Type"] = "multipart/form-data; boundary=" + b
    elif isinstance(body, (bytes, bytearray)):
        data = bytes(body)
        h["Content-Type"] = "application/octet-stream"
    elif body is not None:
        data = json.dumps(body).encode()
        h["Content-Type"] = "application/json"
    h.update(headers or {})
    for k in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, data=data, method=method, headers=h), timeout=timeout) as r:
                out = r.read()
                return out if raw else (json.loads(out) if out.strip() else {})
        except urllib.error.HTTPError as e:
            text = e.read().decode("utf8", "replace")
            wait = e.headers.get("retry-after") or "0"
            # (when there's a date in there it's a quota, and there's no waiting that out: 100 sounds in 30 days, say)
            if e.code in (429, 502, 503, 504) and k < tries - 1 and wait.replace(".", "", 1).isdigit() and float(wait) < 120:
                time.sleep(float(wait) or 4 * (k + 1))
                continue
            raise ApiError(e.code, text, url) from None
        except (urllib.error.URLError, ConnectionError, TimeoutError) as e:
            if k == tries - 1:
                raise
            time.sleep(3 * (k + 1))


def create():
    if os.path.exists(CONFIG):
        sys.exit("roblox.json already exists: the experience has been made")
    d = request("POST", "/universes/v1/universes/create", {"templatePlaceId": TEMPLATE, "isPublish": False})
    cfg = {"universeId": d["universeId"], "placeId": d["rootPlaceId"]}
    with open(CONFIG, "w") as f:
        json.dump(cfg, f, indent=2)
        f.write("\n")
    return cfg


def owner():
    """The user who owns the experience, looked up when needed so it never sits in the repo."""
    u = request("GET", f"/cloud/v2/universes/{config()['universeId']}")
    return (u.get("user") or "").split("/")[-1]


KNOWN = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "published.json")


def versions(n=50):
    """The newest versions of the place there are, newest first: (number, whether it was ever live, when)."""
    d = request("GET", f"/assets/v1/assets/{config()['placeId']}/versions?maxPageSize={n}")
    return [(int(v["path"].split("/")[-1]), bool(v.get("published")), v["createTime"]) for v in d["assetVersions"]]


def strangers():
    """Versions somebody else has made since the last one that's in this repository. More than one of us works on this game."""
    with open(KNOWN) as f:
        last = json.load(f)["last"]
    return [v for v in versions() if v[0] > last]


def known(n):
    with open(KNOWN, "w") as f:
        f.write(json.dumps({"last": int(n)}) + "\n")


def publish(path, live=True):
    """Puts a place file into the experience; live makes it the version people play. Returns the version number."""
    p = config()["placeId"]
    theirs = strangers()
    if theirs:
        raise SystemExit(f"NOT PUBLISHED. Somebody else has changed the game: versions {theirs}. Read theirs back, merge it in (tools/theirs.py), "
                         "and then say so with: rbx.py known N")
    with open(path, "rb") as f:
        content = f.read()
    meta = {"assetId": p, "assetType": "Place", "published": live}
    d = request("PATCH", f"/assets/v1/assets/{p}", {"request": json.dumps(meta)}, files={"fileContent": (os.path.basename(path), content, "application/octet-stream")}, timeout=600)
    t0 = time.time()
    while not d.get("done"):
        if time.time() - t0 > 600:
            raise TimeoutError("publish is still processing")
        time.sleep(2)
        d = request("GET", "/assets/v1/" + (d.get("path") or "operations/" + d["operationId"]))
    if d.get("error"):
        raise ApiError(400, json.dumps(d["error"]), "publish")
    r = d["response"]
    known(r["revisionId"])
    return {"version": int(r["revisionId"]), "live": bool(r.get("isPublished")), "moderation": (r.get("moderationResult") or {}).get("moderationState")}


def run(script, timeout=120, version=None, binary=None, want_binary=False, quiet=False):
    """Runs Luau in the place on Roblox's servers. Returns (state, results, logs, binary, error)."""
    c = config()
    base = f"/cloud/v2/universes/{c['universeId']}/places/{c['placeId']}"
    body = {"script": script, "timeout": f"{int(timeout)}s"}
    if want_binary:
        body["enableBinaryOutput"] = True
    if binary is not None:
        up = request("POST", f"/cloud/v2/universes/{c['universeId']}/luau-execution-session-task-binary-inputs", {"size": len(binary)})
        request("PUT", up["uploadUri"], binary, headers={"Content-Type": "application/octet-stream"}, raw=True)
        body["binaryInput"] = up["path"]
    path = f"{base}/versions/{version}/luau-execution-session-tasks" if version else f"{base}/luau-execution-session-tasks"
    t = request("POST", path, body)
    p = t["path"]
    t0 = time.time()
    while t.get("state") not in ("COMPLETE", "FAILED", "CANCELLED"):
        time.sleep(1.5 if time.time() - t0 < 30 else 3)
        t = request("GET", "/cloud/v2/" + p)
        if time.time() - t0 > timeout + 240:
            break
    logs = []
    try:
        d = request("GET", f"/cloud/v2/{p}/logs?maxPageSize=10000&view=STRUCTURED")
        for g in d.get("luauExecutionSessionTaskLogs", []):
            for m in g.get("structuredMessages") or [{"message": x} for x in g.get("messages", [])]:
                logs.append((m.get("messageType", ""), m.get("message", "")))
    except ApiError as e:
        logs.append(("WARNING", f"couldn't read logs: {e}"))
    out = None
    if t.get("binaryOutputUri"):
        out = request("GET", t["binaryOutputUri"], raw=True)
    return t.get("state"), (t.get("output") or {}).get("results"), logs, out, t.get("error")


def live(script, timeout=120, version=None):
    """Starts a private test server, runs Luau in it next to the place's own scripts, then stops it. Returns (state, results, logs, error)."""
    c = config()
    base = f"/game-runtime/v1/universes/{c['universeId']}/places/{c['placeId']}"
    at = f"{base}/versions/{version}/game-servers" if version else f"{base}/game-servers"
    g = request("POST", at, {"serverType": "TEAM_TEST"})
    job = g["path"].split("/game-servers/")[1].split("/")[0]
    here = f"{base}/game-servers/{job}"
    print("server", job[:8], g.get("status"), "version", g.get("placeVersion"), file=sys.stderr)
    try:
        t = None
        for k in range(24):
            try:
                t = request("POST", here + "/tasks", {"script": script, "timeoutSeconds": int(timeout)})
                break
            except ApiError as e:
                if e.code not in (404, 409, 400) or k == 23:
                    raise
                time.sleep(5)
        task = t["path"].split("/tasks/")[1]
        t0 = time.time()
        while t.get("state") not in ("COMPLETE", "FAILED", "CANCELLED", "COMPLETED", "SUCCEEDED"):
            time.sleep(2.5)
            t = request("GET", f"{here}/tasks/{task}")
            if time.time() - t0 > timeout + 120:
                break
        logs = []
        try:
            d = request("GET", f"{here}/tasks/{task}/logs")
            logs = d.get("gameServerLogs") or []
        except ApiError as e:
            logs = [{"message": f"couldn't read logs: {e}"}]
        if os.environ.get("SERVERLOG"):
            try:
                v = version or g.get("placeVersion")
                own = request("GET", f"/server-management/v1/universes/{c['universeId']}/places/{c['placeId']}/versions/{v}/game-servers/{job}/logs?MaxPageSize=100")
                logs += [{"message": "[server] " + str(x.get("severity")) + " " + str(x.get("message")) + " " + str(x.get("stackTrace") or "")} for x in own.get("gameServerLogs") or []]
            except ApiError as e:
                logs.append({"message": f"couldn't read the server's own log: {e}"})
        return t.get("state"), t.get("output"), logs, t.get("error")
    finally:
        try:
            request("DELETE", here)
        except ApiError as e:
            print("couldn't stop the server:", e, file=sys.stderr)


FLIGHTS = """
local store = game:GetService("DataStoreService"):GetDataStore("Flight")
local keys, pages = {}, store:ListKeysAsync("", 100)
while true do
	for _, k in pages:GetCurrentPage() do table.insert(keys, k.KeyName) end
	if pages.IsFinished then break end
	pages:AdvanceToNextPageAsync()
end
table.sort(keys)
print(#keys .. " flights")
for i = math.max(1, #keys - WANT + 1), #keys do
	local d = store:GetAsync(keys[i])
	print("== " .. keys[i] .. " version " .. tostring(d.version) .. ", " .. #d.lines .. " lines")
	for _, l in d.lines do print(l) end
end
return #keys
"""


def servers(version):
    """The servers that have run a version, with their logs."""
    c = config()
    base = f"/server-management/v1/universes/{c['universeId']}/places/{c['placeId']}/versions/{version}/game-servers"
    out = []
    for g in request("GET", base + "?MaxPageSize=20&Filter=" + urllib.parse.quote("shut_down in [true, false]")).get("gameServers", []):
        try:
            logs = request("GET", f"{base}/{g['jobId']}/logs?MaxPageSize=100").get("gameServerLogs") or []
        except ApiError as e:
            logs = [{"severity": 2, "message": str(e)}]
        out.append((g, logs))
    return out


def pictures(path, content):
    """The pictures in a file that's about to go up: the file itself, or the ones inside a .glb."""
    if path.lower().endswith((".png", ".jpg", ".jpeg")):
        return [content]
    if content[:4] != b"glTF":
        return []
    n = int.from_bytes(content[12:16], "little")
    d, body = json.loads(content[20:20 + n]), content[28 + n:]
    views = [d["bufferViews"][i["bufferView"]] for i in d.get("images", []) if "bufferView" in i]
    return [body[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in views]


def bloody(content):
    """How much of a picture is the red that blood is, 0 to 1. Rust and red paint can count too: that's what looking is for."""
    import colorsys
    import io
    from PIL import Image
    im = Image.open(io.BytesIO(content)).convert("RGBA").resize((256, 256), Image.NEAREST)
    seen = [q for q in im.getdata() if q[3] > 40 and max(q[:3]) > 16]
    red = sum(1 for r, g, b, _ in seen for h, s, v in [colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)] if (h < .035 or h > .93) and s > .42 and v < .8)
    return red / max(1, len(seen))


def upload(path, kind, name, description="", mime=None, wait=True, looked=False):
    """Uploads an asset (Model, Image, Audio ...) owned by the experience's owner. Returns its id.

    Nothing to do with blood or gore goes up, ever: that's the owner's rule. One bloody picture got the account a warning, and
    a few more could get it banned. This stops anything with that red in it, or that it can't see into. Pass looked=True only
    once you've opened the picture yourself and it's rust, paint or the like."""
    if not looked:
        with open(path, "rb") as f:
            inside = pictures(path, f.read())
        try:
            worst = max([bloody(c) for c in inside], default=0)
        except ImportError:
            raise SystemExit(f"{path}: not sent. PIL isn't here, so nobody's checked it for blood. Look at it, then pass looked=True")
        if worst > .001:
            raise SystemExit(f"{path}: not sent. {worst:.1%} of it is the red that blood is. Look at it: if it's rust or paint pass looked=True, and if it's blood it doesn't go")
        if any(w in os.path.abspath(path).split(os.sep) for w in ("people", "hides", "beasts")):
            raise SystemExit(f"{path}: not sent. It's somebody's body, so it wants looking at first: no blood, no wounds, no bare flesh. Then pass looked=True")
    mime = mime or {".glb": "model/gltf-binary", ".gltf": "model/gltf+json", ".fbx": "model/fbx", ".rbxm": "model/x-rbxm",
                    ".png": "image/png", ".jpg": "image/jpeg", ".ogg": "audio/ogg", ".mp3": "audio/mpeg", ".wav": "audio/wav", ".flac": "audio/flac"}.get(
        os.path.splitext(path)[1].lower()) or mimetypes.guess_type(path)[0]
    with open(path, "rb") as f:
        content = f.read()
    meta = {"assetType": kind, "displayName": name[:50], "description": description[:900] or name,
            "creationContext": {"creator": {"userId": owner()}}}
    d = request("POST", "/assets/v1/assets", {"request": json.dumps(meta)}, files={"fileContent": (os.path.basename(path), content, mime)})
    if not wait:
        return d
    return finish(d)


def finish(d, limit=300):
    t0 = time.time()
    while not d.get("done"):
        if time.time() - t0 > limit:
            raise TimeoutError("still processing: " + json.dumps(d)[:200])
        time.sleep(2)
        d = request("GET", "/assets/v1/" + (d.get("path") or "operations/" + d["operationId"]))
    if d.get("error"):
        raise ApiError(400, json.dumps(d["error"]), "asset operation")
    return int(d["response"]["assetId"])


def main():
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    if a[0] == "create":
        print(json.dumps(create()))
    elif a[0] == "info":
        u = request("GET", f"/cloud/v2/universes/{config()['universeId']}")
        u.pop("user", None)
        print(json.dumps(u, indent=1))
    elif a[0] == "versions":
        for v in versions(int(a[1]) if len(a) > 1 else 10):
            print(*v)
        print("not from here:", strangers() or "none")
    elif a[0] == "known":
        known(a[1])
    elif a[0] == "publish":
        print(json.dumps(publish(a[1], "--save" not in a)))
    elif a[0] == "flights":
        n = int(a[1]) if len(a) > 1 else 1
        state, results, logs, out, err = run(f"local WANT = {n}\n" + FLIGHTS, 60)
        for kind, m in logs:
            print(m)
        if err:
            print("ERROR:", json.dumps(err))
    elif a[0] == "servers":
        for g, logs in servers(a[1]):
            print("==", g["jobId"][:8], "up", g["uptime"], "players", g["occupancy"], f"{g['memoryUsageBytes'] / 1e6:.0f} MB", f"{g.get('frameRate') or 0:.0f}/s", g["status"])
            for m in logs:
                print("  ", m.get("severity"), str(m.get("message"))[:400], str(m.get("stackTrace") or "")[:300])
    elif a[0] == "live":
        with open(a[1]) as f:
            src = f.read()
        opt = lambda n, d: int(a[a.index(n) + 1]) if n in a else d
        state, out, logs, err = live(src, opt("--timeout", 120), opt("--version", None))
        for m in logs:
            print(("" if m.get("severity", 0) in (0, 1) else f"[{m['severity']}] ") + str(m.get("message"))[:2500])
        if err:
            print("ERROR:", json.dumps(err)[:3000])
        print("==", state, json.dumps(out)[:8000])
    elif a[0] == "run":
        with open(a[1]) as f:
            src = f.read()
        to = int(a[a.index("--timeout") + 1]) if "--timeout" in a else 120
        state, results, logs, out, err = run(src, to, want_binary="--out" in a)
        for kind, m in logs:
            print(("" if kind in ("OUTPUT", "") else kind + ": ") + m)
        if err:
            print("ERROR:", json.dumps(err))
        print("==", state, json.dumps(results)[:6000] if results is not None else "")
        if out is not None:
            with open(a[a.index("--out") + 1], "wb") as f:
                f.write(out)
            print("wrote", len(out), "bytes")
        sys.exit(0 if state == "COMPLETE" else 1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
