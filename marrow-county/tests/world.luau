-- raises the world and looks at it. Arguments: x,z,up,yaw,pitch views; writes build/world.json
local process = require("@lune/process")
local Engine = require("./engine")
local Snapshot = require("./snapshot")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = Engine.open("build/x.rbxl", { quiet = false })
e.identity = CF.new()
e.cx = "server"
local server = e.game:GetService("ServerScriptService").Server
local shared = e.game:GetService("ReplicatedStorage").Shared
local Land = e:require(shared.Land, "server")
local Plan, Plans = e:require(shared.Plan, "server"), e:require(shared.Plans, "server")
e.land, e.landMaterial = Land.height, Land.material
local World = e:require(server.World, "server")
local t0 = os.clock()
World.raise(function() end)
local parts, kinds = 0, {}
for _, d in e.workspace:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
		local k = d.Parent.Name .. "/" .. (if d:IsA("MeshPart") then d.Name else d.ClassName)
		kinds[k] = (kinds[k] or 0) + 1
	end
end
print(string.format("raised in %.1fs, %d parts", os.clock() - t0, parts))
local list = {}
for k, n in kinds do table.insert(list, { k, n }) end
table.sort(list, function(a, b) return a[2] > b[2] end)
local s = {}
for i = 1, math.min(#list, 26) do table.insert(s, list[i][1] .. " " .. list[i][2]) end
print(table.concat(s, ", "))
for name, n in e.faults do print("FAULTS", n, name) end
-- figures standing about: LOOK:KIND:X:Z:FACEX:FACEZ:MOOD, separated by commas
for h, n in string.gmatch(process.env.WALLS or "", "(%d+):(%d+)") do -- hollow walls that have been knocked in
	e:require(e.game:GetService("ServerScriptService").Server.Hollows, "server").restore(tonumber(h), tonumber(n))
end
for h in string.gmatch(process.env.KEEP or "", "%d+") do -- houses that have been kept
	local World = e:require(e.game:GetService("ServerScriptService").Server.World, "server")
	World.fall(tonumber(h))
	World.pack(tonumber(h))
end
for f in string.gmatch(process.env.FIGURES or "", "[^,]+") do
	e.cx = "client"
	local a = string.split(f, ":")
	local Rig, Walker = e:require(shared.Rig, "client"), e:require(shared.Walker, "client")
	local m = e.game:GetService("ReplicatedStorage").Kit.People[a[1]]:Clone()
	m.Parent = e.game:GetService("Workspace")
	local x, z = tonumber(a[3]), tonumber(a[4])
	local y = tonumber(a[8] or "") or Land.height(x, z)
	local face = V.new(tonumber(a[5]), 0, tonumber(a[6])).Unit
	local w = Walker.new(Rig.read(m), a[2], tonumber(a[9] or "5"), V.new(x, y, z), face, function(from) return V.new(from.X, y, from.Z), V.new(0, 1, 0) end)
	for i = 1, 90 do Walker.step(w, 1 / 30, { pos = V.new(x, y, z), vel = V.zero, face = face, look = if a[7] == "idle" then nil else V.new(x, y + 5, z) + face * 20, mood = a[7] or "idle", since = i / 30, jaw = 0.4 }, true) end
	e.cx = "server"
end
local snap = Snapshot.new(e)
local reach = tonumber(process.env.REACH or "150")
local cx, cz = 0, 0
for i, a in process.args do
	local n = {}
	-- "clinic:2,-3,5,90,0" is in that building's own drawing: its x and z, up from its floor, turned with it
	local name, rest = string.match(a, "^(%a+):(.+)$")
	for x in string.gmatch(rest or a, "[^,]+") do table.insert(n, tonumber(x)) end
	local x, z, up, yaw, pitch = n[1], n[2], n[3] or 5.3, n[4] or 0, n[5] or 0
	local y
	if name then
		local plan = nil
		for _, p in Plans do if p.name == name then plan = p end end
		local at = Plan.stand(plan, Land.height(plan.x, plan.z)) * V.new(x, up, z)
		x, y, z, yaw = at.X, at.Y, at.Z, yaw + plan.turn
	else
		y = if process.env.ABS then up else Land.height(x, z) + up
	end
	cx, cz = x, z
	snap:take(CF.new(x, y, z) * CF.Angles(0, math.rad(yaw), 0) * CF.Angles(math.rad(pitch), 0, 0), n[6] or 68, if process.env.PLAIN then nil else a, reach)
end
local tones = { LeafyGrass = { 0.30, 0.24, 0.16 }, Grass = { 0.22, 0.26, 0.14 }, Ground = { 0.27, 0.22, 0.17 }, Mud = { 0.20, 0.165, 0.13 }, Rock = { 0.34, 0.34, 0.33 }, Limestone = { 0.30, 0.29, 0.26 }, Asphalt = { 0.145, 0.145, 0.15 }, Pavement = { 0.33, 0.325, 0.31 }, Sand = { 0.42, 0.38, 0.30 }, Cobblestone = { 0.35, 0.355, 0.36 }, Basalt = { 0.17, 0.175, 0.18 } }
local sea = tonumber(process.env.SEA or "0")
local half = tonumber(process.env.HALF or "150")
snap:save("build/world.json", Snapshot.ground(function(x, z) return Land.height(x, z) end, function(x, z) return tones[Land.material(x, z).Name] or { 1, 0, 1 } end, if half > 250 and not process.env.HERE then 0 else cx, if half > 250 and not process.env.HERE then 104 else cz, half, if half > 160 then 3 else 2, function(x, z) return Land.water(x, z, sea) end))
