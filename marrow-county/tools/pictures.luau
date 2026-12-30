-- lune run tools/pictures.luau: which picture (or pictures) each person and animal wears, by the picture's number
local fs, serde, roblox = require("@lune/fs"), require("@lune/serde"), require("@lune/roblox")
local out = {}
local function from(f: Instance)
	for _, p in f:GetChildren() do
		if p:IsA("MeshPart") then
			local has = { string.match(tostring(p.TextureID), "%d+") }
			for _, v in p:GetAttributes() do
				local id = if type(v) == "string" then string.match(v, "^rbxassetid://(%d+)$") else nil
				if id and not table.find(has, id) then table.insert(has, id) end
			end
			table.sort(has)
			out[p.Name] = has
		end
	end
end
from((roblox.deserializeModel(fs.readFile("assets/kit.rbxm"))[1] :: any).People)
for _, name in { "beasts", "folk" } do from(roblox.deserializeModel(fs.readFile("assets/" .. name .. ".rbxm"))[1]) end
print(serde.encode("json", out))
