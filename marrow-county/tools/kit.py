#!/usr/bin/env python3
"""Turns the generated models into one kit file that ships inside the game.

  kit.py            upload whatever changed, then rebuild assets/kit.rbxm
  kit.py NAME ...   the same, and you've looked at these: they're somebody's body, and there's no blood on them and no wounds
  kit.py --list     show what's been uploaded

Roblox only makes proper meshes out of files uploaded to it. So each GLB in build/people and build/props goes up as a
Model; a script on Roblox's servers then loads them all, strips what the importer adds, and hands back one .rbxm.
"""
import concurrent.futures, hashlib, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import rbx

BUILD = os.environ.get("MARROW_BUILD", os.path.join(ROOT, "build"))
LEDGER = os.path.join(ROOT, "assets", "uploaded.json")
KIT = os.path.join(ROOT, "assets", "kit.rbxm")

BAKE = r"""
local LIST = %s
local AssetService = game:GetService("AssetService")
local Ser = game:GetService("SerializationService")
local kit = Instance.new("Folder")
kit.Name = "Kit"
local notes = {}
local function one(e)
	local ok, m
	for try = 1, 4 do
		ok, m = pcall(function() return AssetService:LoadAssetAsync(e.id) end)
		if ok then break end
		task.wait(1.5 * try)
	end
	if not ok then error(e.name .. ": " .. tostring(m)) end
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then table.insert(parts, d) end
	end
	local group = kit:FindFirstChild(e.group)
	if not group then
		group = Instance.new("Folder")
		group.Name = e.group
		group.Parent = kit
	end
	for _, p in parts do
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.AudioCanCollide = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.new(1, 1, 1)
		for _, c in p:GetDescendants() do
			if c:IsA("JointInstance") or c:IsA("Constraint") or c:IsA("SurfaceAppearance") or c:IsA("WrapTarget") then c:Destroy() end
		end
	end
	if #parts == 1 then
		parts[1].Name = e.name
		parts[1].Parent = group
	else
		local holder = Instance.new("Model")
		holder.Name = e.name
		for _, p in parts do p.Parent = holder end
		holder.Parent = group
	end
	local p = parts[1]
	table.insert(notes, { name = e.name, group = e.group, parts = #parts, mesh = p and p.MeshId, texture = p and p.TextureID, size = p and { p.Size.X, p.Size.Y, p.Size.Z }, skinned = p and p.HasSkinnedMesh })
end
local left, failed = #LIST, nil
for _, e in LIST do
	task.spawn(function()
		local ok, err = pcall(one, e)
		if not ok then failed = (failed or "") .. tostring(err) .. "; " end
		left -= 1
	end)
end
while left > 0 do task.wait(0.1) end
if failed then error(failed) end
for _, g in kit:GetChildren() do
	local c = g:GetChildren()
	table.sort(c, function(a, b) return a.Name < b.Name end)
	for _, x in c do x.Parent = nil end
	for _, x in c do x.Parent = g end
end
local buf = Ser:SerializeInstancesAsync({ kit })
return { BinaryOutput = buf, ReturnValues = { game:GetService("HttpService"):JSONEncode(notes) } }
"""


def ledger():
    try:
        with open(LEDGER) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def main():
    led = ledger()
    if "--list" in sys.argv:
        for k, v in sorted(led.items()):
            print(k, v["id"])
        return
    todo, keep = [], []
    for group in ("people", "props"):
        d = os.path.join(BUILD, group)
        for fn in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            if fn.endswith(".glb"):
                p = os.path.join(d, fn)
                h = hashlib.sha256(open(p, "rb").read()).hexdigest()[:16]
                key = f"{group}/{fn[:-4]}"
                if led.get(key, {}).get("hash") != h:
                    todo.append((key, p, h))

    def up(t):
        key, p, h = t
        return key, h, rbx.upload(p, "Model", "MC " + key.split("/")[1], "Marrow County " + key, looked=key.split("/")[1] in sys.argv[1:])

    with concurrent.futures.ThreadPoolExecutor(4) as ex:
        for key, h, i in ex.map(up, todo):
            led[key] = {"id": i, "hash": h}
            print("uploaded", key, i, flush=True)
            with open(LEDGER, "w") as f:
                json.dump(led, f, indent=1, sort_keys=True)
                f.write("\n")
    items = [f'{{ id = {v["id"]}, group = "{k.split("/")[0].capitalize()}", name = "{k.split("/")[1]}" }}' for k, v in sorted(led.items())]
    state, results, logs, out, err = rbx.run(BAKE % ("{ " + ", ".join(items) + " }"), 280, want_binary=True)
    for kind, m in logs:
        print(kind, m)
    if state != "COMPLETE" or not out:
        sys.exit(f"bake failed: {state} {err} {str(results)[:500]}")
    with open(KIT, "wb") as f:
        f.write(out)
    print("kit:", len(items), "models,", len(out) // 1024, "KB")
    if results:
        r = results[0]
        try:
            r = json.loads(r) if isinstance(r, str) else r
        except ValueError:
            pass
        with open(os.path.join(BUILD, "kit.json"), "w") as f:
            json.dump(r, f, indent=1)


if __name__ == "__main__":
    main()
