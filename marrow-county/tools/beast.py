#!/usr/bin/env python3
"""One body for shared/Beast to walk: uploads it, and puts it in assets/beasts.rbxm beside the others, which stay exactly as
they are.

  MARROW_BUILD=... python3 tools/beast.py bellwether_sexton [looked]

Looks for BUILD/beasts/NAME.glb and BUILD/people/NAME.json (for how long the last bone of anything that hangs is). Look at the
picture inside it first, and only then say `looked`: nothing to do with blood goes up (rbx.upload). Same ledger as tools/beasts.py.
"""
import base64, hashlib, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import rbx
from beasts import BEASTS, BUILD, LEDGER, ledger

BAKE = r"""
local E = %s
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local ok, m
for try = 1, 5 do
	ok, m = pcall(function() return AssetService:LoadAssetAsync(E.id) end)
	if ok then break end
	task.wait(1.5 * try)
end
if not ok then error(E.name .. ": " .. tostring(m)) end
local mesh = nil
for _, d in m:GetDescendants() do
	if d:IsA("MeshPart") then mesh = d; break end
end
if not mesh then error(E.name .. ": no MeshPart found") end
mesh.Name = E.name
mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.Massless, mesh.AudioCanCollide = true, false, false, false, true, false
mesh.Material = Enum.Material.SmoothPlastic
mesh.Color = Color3.new(1, 1, 1)
for _, c in mesh:GetDescendants() do
	if c:IsA("JointInstance") or c:IsA("Constraint") or c:IsA("SurfaceAppearance") or c:IsA("WrapTarget") then
		c:Destroy()
	end
end
local n = 0
for _, c in mesh:GetDescendants() do
	if c:IsA("Bone") then
		n += 1
		if E.long[c.Name] then c:SetAttribute("Long", E.long[c.Name]) end
	end
end
local folder = Instance.new("Folder")
folder.Name = "One"
mesh.Parent = folder
local buf = game:GetService("SerializationService"):SerializeInstancesAsync({ folder })
return buffer.tostring(game:GetService("EncodingService"):Base64Encode(buf)), HttpService:JSONEncode({ mesh = mesh.MeshId, texture = mesh.TextureID, size = { mesh.Size.X, mesh.Size.Y, mesh.Size.Z }, bones = n, skinned = mesh.HasSkinnedMesh })
"""

MERGE = r"""
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local path, onePath, name = %s, %s, %s
local beasts = roblox.deserializeModel(fs.readFile(path))[1]
local one = roblox.deserializeModel(fs.readFile(onePath))[1]:GetChildren()[1]
local keep = {}
for _, c in beasts:GetChildren() do
	if c.Name == name then
		c:Destroy()
	else
		keep[c.Name] = { c.MeshId, c.TextureID, #c:GetDescendants() }
	end
end
assert(one and one.Name == name)
one:Clone().Parent = beasts
local kids = beasts:GetChildren()
table.sort(kids, function(a, b) return a.Name < b.Name end)
for _, k in kids do k.Parent = nil end
for _, k in kids do k.Parent = beasts end
for was, k in keep do
	local c = beasts:FindFirstChild(was)
	assert(c and c.MeshId == k[1] and c.TextureID == k[2] and #c:GetDescendants() == k[3], "changed: " .. was)
end
fs.writeFile(path, roblox.serializeModel({ beasts }))
local names = {}
for _, c in beasts:GetChildren() do table.insert(names, c.Name) end
print(#names, table.concat(names, " "))
"""


def main(name, looked=False):
    glb = os.path.join(BUILD, name + ".glb")
    bones = json.load(open(os.path.join(os.path.dirname(BUILD), "people", name + ".json")))["bones"]
    led, key = ledger(), "model/" + name
    h = hashlib.sha256(open(glb, "rb").read()).hexdigest()[:16]
    if led.get(key, {}).get("hash") != h:
        led[key] = {"id": rbx.upload(glb, "Model", "MC " + name, "Marrow County " + key, looked=looked), "hash": h}
        with open(LEDGER, "w") as f:
            json.dump(led, f, indent=1, sort_keys=True)
            f.write("\n")
        print("uploaded", led[key]["id"], flush=True)
    long = "{ " + ", ".join(f"{k} = {b['len']:.4f}" for k, b in bones.items() if k.startswith("Rag")) + " }"
    state, results, logs, _, err = rbx.run(BAKE % f'{{ name = "{name}", id = {led[key]["id"]}, long = {long} }}', 240)
    if state != "COMPLETE" or not results:
        sys.exit(f"bake failed: {state} {err} {logs[-3:]}")
    one = os.path.join(BUILD, name + ".rbxm")
    with open(one, "wb") as f:
        f.write(base64.b64decode(results[0], validate=True))
    print(results[1])
    script = os.path.join(BUILD, "_merge_one.luau")
    with open(script, "w") as f:
        f.write(MERGE % (json.dumps(BEASTS), json.dumps(one), json.dumps(name)))
    subprocess.run([os.environ.get("LUNE", "lune"), "run", script], check=True)
    os.remove(script)


if __name__ == "__main__":
    main(sys.argv[1], "looked" in sys.argv[2:])
