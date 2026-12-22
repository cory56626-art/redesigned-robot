-- the county from above, as numbers: how high the ground is, what it's made of, what's planted and what's built.
--   STEP=2 lune run tests/map   (writes build/map.json; tools/map.py draws it)
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Engine = require("./engine")
local e = Engine.open(process.env.PLACE or "build/x.rbxl", { quiet = true })
e.cx = "server"
local server, shared = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage").Shared
local Land = e:require(shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
local World, Nav = e:require(server.World, "server"), e:require(shared.Nav, "server")
local V = require("@lune/roblox").Vector3
local t0 = os.clock()
World.raise(function() end)
print(string.format("raised in %.1f s", os.clock() - t0))
local step = tonumber(process.env.STEP or "4")
local rows, mats, names, void = {}, {}, {}, {}
for z = Land.MIN.Z, Land.MAX.Z, step do
	local r, m = {}, {}
	for x = Land.MIN.X, Land.MAX.X, step do
		local out = Land.outside(x, z) > 60
		table.insert(r, if out then -99 else math.floor(Land.height(x, z) * 10) / 10)
		local n = if out then "void" else Land.material(x, z).Name
		if not void[n] then table.insert(names, n) void[n] = #names end
		table.insert(m, void[n])
	end
	table.insert(rows, r) table.insert(mats, m)
end
local plants, houses, props = {}, {}, {}
for _, p in e.workspace.World.Plants:GetChildren() do table.insert(plants, { p.Name, math.floor(p.CFrame.X * 10) / 10, math.floor(p.CFrame.Z * 10) / 10 }) end
for _, h in Nav.houses do
	local rooms = {}
	for _, r in h.plan.rooms do
		local a, b = h.cf * V.new(r.x0, 0, r.z0), h.cf * V.new(r.x1, 0, r.z1)
		table.insert(rooms, { a.X, a.Z, b.X, b.Z, r.name })
	end
	if #rooms == 0 then
		-- something nobody can get into: a shut-up building, a bus
		local b = h.built
		local a, c = h.cf * V.new(b.x0, 0, b.z0), h.cf * V.new(b.x1, 0, b.z1)
		table.insert(rooms, { a.X, a.Z, c.X, c.Z, "shut" })
	end
	table.insert(houses, { name = h.plan.name, rooms = rooms })
end
for _, p in e.workspace.World.Dress:GetChildren() do if p:IsA("BasePart") and p.Transparency < 1 then table.insert(props, { p.Name, math.floor(p.CFrame.X * 10) / 10, math.floor(p.CFrame.Z * 10) / 10, math.floor(p.Size.X * 10) / 10, math.floor(p.Size.Z * 10) / 10, math.floor(math.deg(select(2, p.CFrame:ToOrientation()))) }) end end
fs.writeFile("build/map.json", serde.encode("json", { x0 = Land.MIN.X, z0 = Land.MIN.Z, step = step, rows = rows, mats = mats, names = names, plants = plants, houses = houses, props = props }))
for name, n in e.faults do print("FAULTS", n, name) end
