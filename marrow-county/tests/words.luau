-- words.luau PLACE OUT : everything written on anything in the county, how and how big, for tools/lettering.py to draw
local fs, serde, process, roblox = require("@lune/fs"), require("@lune/serde"), require("@lune/process"), require("@lune/roblox")
local Engine = require("./engine")
local e = Engine.open(process.args[1], { quiet = true })
local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
local Build = e:require(sss.Build, "server")
Build.terrain = function() end
local out, write = {}, Build.words
Build.words = function(on, face, text, o)
	local _, x = Build.hand(on, face, text, o)
	x.at, x.on = { on.CFrame.X, on.CFrame.Y, on.CFrame.Z }, on.Name
	if x.kind ~= "live" then table.insert(out, x) end
	-- (the next thing written there has to know this one's there)
	local d = e.wrap(roblox.Instance.new("Decal"))
	d.Face = face
	d.Parent = e.wrap(e.unwrap(on))
end
e:start(sss.Main, "server")
local n = 0
while not e.workspace:GetAttribute("Raised") do
	e:frame(1 / 20)
	n += 1
	assert(n < 4000, "it never went up")
end
fs.writeFile(process.args[2], serde.encode("json", out))
print(#out .. " pieces of writing")
