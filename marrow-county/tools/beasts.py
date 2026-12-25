#!/usr/bin/env python3
"""Uploads the 4 rigged dog breeds and 8 coat textures and appends them to assets/beasts.rbxm alongside goat_*/wendigo.

  ROBLOX_API_KEY="$APIR" python3 tools/beasts.py

Never modifies assets/uploaded.json or overwrites the existing goat_ash, goat_half, goat_rust, or wendigo models in
assets/beasts.rbxm. Uses assets/beasts_uploaded.json as its own ledger.
"""
import base64, concurrent.futures, hashlib, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import rbx

BUILD = os.environ.get("MARROW_BUILD", os.path.join(ROOT, "build")) + "/beasts"
LEDGER = os.path.join(ROOT, "assets", "beasts_uploaded.json")
OUT_DOGS = os.path.join(BUILD, "dogs.rbxm")
BEASTS = os.path.join(ROOT, "assets", "beasts.rbxm")

BREEDS = ["dog_hound", "dog_shepherd", "dog_mastiff", "dog_cur"]
COATS = ["black", "tan", "red", "brindle", "merle", "grey", "white", "bicolor"]

BAKE = r"""
local MODELS = %s
local AssetService = game:GetService("AssetService")
local Ser = game:GetService("SerializationService")
local HttpService = game:GetService("HttpService")
local folder = Instance.new("Folder")
folder.Name = "Dogs"
local notes = {}
for _, e in MODELS do
	local ok, m
	for try = 1, 4 do
		ok, m = pcall(function() return AssetService:LoadAssetAsync(e.id) end)
		if ok then break end
		task.wait(1.5 * try)
	end
	if not ok then error(e.name .. ": " .. tostring(m)) end
	local mesh = nil
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then mesh = d; break end
	end
	if not mesh then error(e.name .. ": no MeshPart found") end
	mesh.Name = e.name
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = false
	mesh.Massless = true
	mesh.AudioCanCollide = false
	mesh.Material = Enum.Material.SmoothPlastic
	mesh.Color = Color3.new(1, 1, 1)
	for _, c in mesh:GetDescendants() do
		if c:IsA("JointInstance") or c:IsA("Constraint") or c:IsA("SurfaceAppearance") or c:IsA("WrapTarget") then
			c:Destroy()
		end
	end
	local bones = {}
	for _, c in mesh:GetDescendants() do
		if c:IsA("Bone") then table.insert(bones, c.Name) end
	end
	for coatName, texId in e.coats do
		mesh:SetAttribute("Coat_" .. coatName, "rbxassetid://" .. tostring(texId))
	end
	if e.default_coat and e.coats[e.default_coat] then
		mesh.TextureID = "rbxassetid://" .. tostring(e.coats[e.default_coat])
	end
	mesh.Parent = folder
	table.insert(notes, {
		name = e.name,
		mesh = mesh.MeshId,
		texture = mesh.TextureID,
		size = { mesh.Size.X, mesh.Size.Y, mesh.Size.Z },
		bones = #bones,
		skinned = mesh.HasSkinnedMesh,
	})
end
local buf = Ser:SerializeInstancesAsync({ folder })
-- Small model bundle. Keep the result on the authenticated Open Cloud endpoint.
return buffer.tostring(game:GetService("EncodingService"):Base64Encode(buf)), HttpService:JSONEncode(notes)
"""

MERGE_LUAU = r"""
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local beastsPath, dogsPath = __BEASTS_PATH__, __DOGS_PATH__
local beasts = roblox.deserializeModel(fs.readFile(beastsPath))[1]
local dogs = roblox.deserializeModel(fs.readFile(dogsPath))[1]

-- Snapshot original non-dog beasts to guarantee zero mutation
local keep = {}
for _, c in beasts:GetChildren() do
	if c.Name:sub(1, 4) ~= "dog_" then
		keep[c.Name] = { mesh = c.MeshId, tex = c.TextureID }
	else
		c:Destroy()
	end
end

for _, d in dogs:GetChildren() do
	d:Clone().Parent = beasts
end

-- Sort children stably
local kids = beasts:GetChildren()
table.sort(kids, function(a, b) return a.Name < b.Name end)
for _, k in kids do k.Parent = nil end
for _, k in kids do k.Parent = beasts end

-- Verify existing beasts preserved + all 4 dog breeds have 28 bones and 8 Coat_* attributes
local REQ = {
	"Pelvis", "Spine", "Chest", "Neck", "Neck2", "Head", "EarL", "EarR", "Jaw", "Tail",
	"ClavL", "UpArmL", "LoArmL", "HandL", "ToeL", "ClavR", "UpArmR", "LoArmR", "HandR", "ToeR",
	"ThighL", "CalfL", "FootL", "HoofL", "ThighR", "CalfR", "FootR", "HoofR",
}
local COATS = { "black", "tan", "red", "brindle", "merle", "grey", "white", "bicolor" }
for name, orig in keep do
	local inst = beasts:FindFirstChild(name)
	assert(inst and inst.MeshId == orig.mesh and inst.TextureID == orig.tex, "Original beast altered: " .. name)
end
for _, bn in { "dog_hound", "dog_shepherd", "dog_mastiff", "dog_cur" } do
	local d = beasts:FindFirstChild(bn)
	assert(d, "Missing dog breed: " .. bn)
	local have = {}
	for _, x in d:GetDescendants() do
		if x:IsA("Bone") then have[x.Name] = true end
	end
	local missing = {}
	for _, r in REQ do
		if not have[r] then table.insert(missing, r) end
	end
	assert(#missing == 0, bn .. " missing bones: " .. table.concat(missing, ", "))
	for _, cn in COATS do
		local v = d:GetAttribute("Coat_" .. cn)
		assert(type(v) == "string" and v:match("^rbxassetid://%d+$"), bn .. " bad Coat_" .. cn .. ": " .. tostring(v))
	end
	print(string.format("OK %-14s size=(%.2f, %.2f, %.2f) bones=28 coats=8 mesh=%s", bn, d.Size.X, d.Size.Y, d.Size.Z, tostring(d.MeshId)))
end
fs.writeFile(beastsPath, roblox.serializeModel({ beasts }))
print("TOTAL BEASTS:", #beasts:GetChildren())
"""


def ledger():
    try:
        with open(LEDGER) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


DEFAULT_COATS = {
    "dog_hound": "red",
    "dog_shepherd": "bicolor",
    "dog_mastiff": "brindle",
    "dog_cur": "merle",
}


def main():
    led = ledger()
    jobs = []
    for bn in BREEDS:
        p = os.path.join(BUILD, f"{bn}.glb")
        h = hashlib.sha256(open(p, "rb").read()).hexdigest()[:16]
        if led.get(f"model/{bn}", {}).get("hash") != h:
            jobs.append((f"model/{bn}", p, "Model", f"MC {bn}", h))
        for cn in COATS:
            cp = os.path.join(BUILD, f"coat_{bn}_{cn}.png")
            ch = hashlib.sha256(open(cp, "rb").read()).hexdigest()[:16]
            key = f"coat/{bn}/{cn}"
            if led.get(key, {}).get("hash") != ch:
                jobs.append((key, cp, "Image", f"MC {bn} {cn}", ch))

    def up(j):
        key, p, kind, display, h = j
        return key, h, rbx.upload(p, kind, display, f"Marrow County {key}")

    if jobs:
        print(f"Uploading {len(jobs)} changed beast/coat assets...", flush=True)
        with concurrent.futures.ThreadPoolExecutor(4) as ex:
            for key, h, i in ex.map(up, jobs):
                led[key] = {"id": i, "hash": h}
                print("uploaded", key, i, flush=True)
                with open(LEDGER, "w") as f:
                    json.dump(led, f, indent=1, sort_keys=True)
                    f.write("\n")

    model_entries = []
    for bn in BREEDS:
        coats_tbl = "{ " + ", ".join(f'{cn} = {led[f"coat/{bn}/{cn}"]["id"]}' for cn in COATS) + " }"
        dc = DEFAULT_COATS[bn]
        model_entries.append(f'{{ name = "{bn}", id = {led["model/" + bn]["id"]}, default_coat = "{dc}", coats = {coats_tbl} }}')
    models_lua = "{ " + ", ".join(model_entries) + " }"
    state, results, logs, _, err = rbx.run(BAKE % models_lua, 240)
    out = base64.b64decode(results[0], validate=True) if results else None
    for kind, m in logs:
        print(kind, m)
    if state != "COMPLETE" or not out:
        sys.exit(f"bake failed: {state} {err} {str(results)[:500]}")
    with open(OUT_DOGS, "wb") as f:
        f.write(out)
    print("baked dogs.rbxm:", len(out) // 1024, "KB")
    if results:
        print("notes:", results[1:])

    merge_script = os.path.join(BUILD, "_merge_beasts.luau")
    with open(merge_script, "w") as f:
        f.write(MERGE_LUAU.replace("__BEASTS_PATH__", json.dumps(BEASTS)).replace("__DOGS_PATH__", json.dumps(OUT_DOGS)))
    lune = os.environ.get("LUNE", "lune")
    subprocess.run([lune, "run", merge_script], check=True)
    os.remove(merge_script)


if __name__ == "__main__":
    main()
