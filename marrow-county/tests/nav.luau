-- Way-finding, checked: nothing walks through a building, every room can be reached, and none of it takes long.
local process = require("@lune/process")
local Engine = require("./engine")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = Engine.open(process.env.PLACE or "build/x.rbxl", { quiet = true })
e.cx = "server"
local server, shared = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage").Shared
local Land = e:require(shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
local World, Nav, Openings, Footing = e:require(server.World, "server"), e:require(shared.Nav, "server"), e:require(server.Openings, "server"), e:require(server.Footing, "server")
World.raise(function() end)
if process.env.KEEP then -- (with somewhere to sleep in every house that can be kept)
	for _, id in { 1, 6, 7, 14, 17, 20 } do World.fall(id) World.pack(id) end
end
-- at low water, or there's no getting out to the Point
local Sea = e:require(shared.Sea, "server")
for t = 0, 1400, 5 do
	if Sea.level(t) < -2 then
		e.workspace:SetAttribute("Began", e.now + 1000 - t)
		break
	end
end
local passed, failed, said = 0, 0, {}
local function check(what, ok, why)
	if ok then passed += 1 else
		failed += 1
		said[what] = (said[what] or 0) + 1
		if said[what] <= 3 then print("FAILED: " .. what .. "  " .. tostring(why or "")) end
	end
end
local FLAT = V.new(1, 0, 1)
local function inside(p, gap)
	for _, h in Nav.houses do
		local l, b = h.inv * p, h.built
		if l.X > b.x0 - gap and l.X < b.x1 + gap and l.Z > b.z0 - gap and l.Z < b.z1 + gap then return h end
	end
	return nil
end
local seed = 4
local function roll() seed = (seed * 48271) % 2147483647 return seed / 2147483647 end
for _ = 1, 3 do roll() end
local rng = { NextNumber = function(_, a, b) return a + (b - a) * roll() end, NextInteger = function(_, a, b) return a + math.floor(roll() * (b - a + 1)) end }
-- somewhere outdoors that can be stood on
local ELLERY = process.env.COUNTY == "ellery"
local function anywhere(side)
	while ELLERY do
		local p = V.new(rng:NextNumber(-200, -30), 0, rng:NextNumber(-170, 112))
		if Land.height(p.X, p.Z) > 0.5 and not inside(p, 3) and Land.outside(p.X, p.Z) == 0 then return V.new(p.X, Land.height(p.X, p.Z), p.Z) end
	end
	while true do
		local p = if side == 5 then V.new(rng:NextNumber(340, 404), 0, rng:NextNumber(510, 566)) elseif side == 4 then V.new(rng:NextNumber(290, 650), 0, rng:NextNumber(208, 470)) elseif side == 3 then V.new(rng:NextNumber(312, 600), 0, rng:NextNumber(-156, 112)) elseif side == 2 then V.new(rng:NextNumber(-150, 150), 0, rng:NextNumber(-140, 150)) else V.new(rng:NextNumber(-150, 150), 0, rng:NextNumber(250, 345))
		if Land.side(p) == side and not inside(p, 3) and Land.outside(p.X, p.Z) == 0 then return V.new(p.X, Land.height(p.X, p.Z), p.Z) end
	end
end
local t0, n = os.clock(), 0
local worst, far, spent = 0, 0, 0
for i = 1, 1500 do
	local s0, s1 = rng:NextInteger(1, 5), rng:NextInteger(1, 5)
	local a, b = anywhere(s0), anywhere(s1)
	local t = os.clock()
	local list, d = Nav.around(a, b, true)
	local took = os.clock() - t
	worst, spent = math.max(worst, took), spent + took
	n += 1
	local at, sum = a * FLAT, 0
	table.insert(list, b * FLAT)
	for _, p in list do
		local step = (p - at).Magnitude
		sum += step
		-- walk it
		for k = 1, math.floor(step) do
			local q = at + (p - at) * (k / step)
			local h = inside(q, 0.6)
			if h then check("goes round buildings", false, string.format("%s to %s passes %s at %.0f, %.0f", tostring(a), tostring(b), h.plan.name, q.X, q.Z)) break end
			if Land.outside(q.X, q.Z) > 1 then check("stays off the hills", false, string.format("%.0f,%.0f to %.0f,%.0f is up at %.0f, %.0f", a.X, a.Z, b.X, b.Z, q.X, q.Z)) break end
		end
		at = p
	end
	check("is as long as it says", math.abs(sum - d) < 0.1, string.format("%.1f said %.1f", sum, d))
	local _, back = Nav.around(b, a, true)
	check("is as far back as there", math.abs(back - d) < 12, string.format("%.1f and %.1f, %.1f, %.1f to %.1f, %.1f", d, back, a.X, a.Z, b.X, b.Z))
	check("isn't silly", d < (a - b).Magnitude * 2.6 + (if (s0 == 5) ~= (s1 == 5) then 420 elseif s0 ~= s1 then 260 else 160), string.format("%.0f for %.0f, from %.0f, %.0f to %.0f, %.0f", d, (a - b).Magnitude, a.X, a.Z, b.X, b.Z))
	far = math.max(far, d)
end
print(string.format("%d ways between places outdoors, %.2f ms each, worst %.1f ms, longest %.0f studs", n, spent * 1000 / n, worst * 1000, far))
-- every room, from outdoors, for each sort of body
t0, n = os.clock(), 0
for _, fit in { "small", "doors", "none" } do
	for _, h in Nav.houses do
		for i, r in h.plan.rooms do
			local to = h.cf * V.new((r.x0 + r.x1) / 2, 0, (r.z0 + r.z1) / 2)
			for _ = 1, 4 do
				local from = anywhere(rng:NextInteger(1, 5))
				local legs = Nav.path(from, to, 1, if fit == "none" then nil else fit)
				n += 1
				local through = 0
				for _, l in legs do if l.way then through += 1 end end
				check("gets into " .. h.plan.name .. " " .. r.name .. " (" .. fit .. ")", through > 0 and legs[#legs].at == to)
				local out = Nav.path(to, from, 1, if fit == "none" then nil else fit)
				local count = 0
				for _, l in out do if l.way then count += 1 end end
				check("gets out of " .. h.plan.name .. " " .. r.name .. " (" .. fit .. ")", count > 0)
			end
		end
	end
end
print(string.format("%d ways into rooms and out, %.2f ms each", n, (os.clock() - t0) * 1000 / n / 2))
-- a building's own doors: each has floor on one side at least, and somewhere to stand on the other
for _, w in Nav.ways do
	for _, c in { w.a, w.b } do
		local p = Nav.beside(w, c, 1.7)
		if c == 0 then
			check("a way out isn't blocked", inside(p, 0) == nil, string.format("%d opens into %s", w.id, tostring((inside(p, 0) or { plan = { name = "?" } }).plan.name)))
			if w.kind == "door" then check("a door is near the ground", math.abs(Footing.height(p + V.new(0, 1, 0)) - (w.pos.Y)) < 2.2, string.format("%d is %.1f up", w.id, w.pos.Y - Footing.height(p + V.new(0, 1, 0)))) end
		else
			check("a way in leads to its room", Nav.near(p) == c, string.format("%d %d %d", w.id, c, Nav.near(p)))
		end
	end
end
print(string.format("%d passed, %d failed; %d buildings, %d ways", passed, failed, #Nav.houses, #Nav.ways))
for name, k in e.faults do print("FAULTS", k, name) end
