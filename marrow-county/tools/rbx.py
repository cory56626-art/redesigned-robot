#!/usr/bin/env python3
"""Talks to Roblox's Open Cloud for Marrow County.

  rbx.py create                      make the private experience (once; writes roblox.json)
  rbx.py publish FILE.rbxl [--save]  put a place file live in the private experience (--save: don't publish)
  rbx.py run SCRIPT.luau [--timeout 120] [--out FILE]   run a script on Roblox's servers, print its logs and result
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
            if e.code in (429, 502, 503, 504) and k < tries - 1:
                time.sleep(float(e.headers.get("retry-after") or 0) or 4 * (k + 1))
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


def publish(path, live=True):
    """Puts a place file into the experience; live makes it the version people play. Returns the version number."""
    p = config()["placeId"]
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


def upload(path, kind, name, description="", mime=None, wait=True):
    """Uploads an asset (Model, Image, Audio ...) owned by the experience's owner. Returns its id."""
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
    elif a[0] == "publish":
        print(json.dumps(publish(a[1], "--save" not in a)))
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
