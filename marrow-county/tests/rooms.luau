-- Can they get about indoors? In every room of every building, from anywhere free to anywhere else, round whatever's in it.
--   TURNS=12 KIND=resident ONLY=mill PLACE=build/x.rbxl lune run tests/rooms
local process = require("@lune/process")
local Engine = require("./engine")
local V = require("@lune/roblox").Vector3
local env = process.env
local e = Engine.open(env.PLACE or "build/x.rbxl", { quiet = true })
local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
e:start(sss.Main, "server")
while not e.workspace:GetAttribute("Raised") do e:frame(1 / 20) end
e.cx = "server"
local Brain, Director, Footing = e:require(sss.Brain, "server"), e:require(sss.Director, "server"), e:require(sss.Footing, "server")
local Nav, Plans = e:require(rs.Shared.Nav, "server"), e:require(rs.Shared.Plans, "server")
Director.calm = true
for _, w in Brain.all do Brain.remove(w) end
-- KEEP=1: with every house that can be kept kept, and somewhere to sleep in it
if env.KEEP then
	for _, id in { 1, 6, 7, 14, 17, 20 } do Director.keep(id) end
	for _ = 1, 10 do e:frame(1 / 20) end
	e.cx = "server"
end
local KIND, TURNS = env.KIND or "resident", tonumber(env.TURNS or "12")
local seed = 11
local function r(a, b) seed = (seed * 16807) % 2147483647 return a + (b - a) * seed / 2147483647 end
local FLAT = V.new(1, 0, 1)
-- somewhere in the room that's not inside anything
local function spot(h, i)
	local room = h.plan.rooms[i]
	for _ = 1, 60 do
		local p = h.cf * V.new(r(room.x0 + 1.5, room.x1 - 1.5), 0, r(room.z0 + 1.5, room.z1 - 1.5))
		if (Footing.clear(p, V.zero, h.id * 100 + i, 1.05) - p).Magnitude < 0.01 then return p end
	end
	return nil
end
-- is there a way from every door to every other, wide enough to walk? And how much of the floor can be got to from them
local cut = 0
for _, h in Nav.houses do
	if (env.ONLY and h.plan.name ~= env.ONLY) or (env.KEEP and not table.find({ 1, 6, 7, 14, 17, 20 }, h.id)) then continue end
	for i, room in h.plan.rooms do
		local cell = h.id * 100 + i
		local doors = {}
		for _, w in Nav.ways do if w.a == cell or w.b == cell then table.insert(doors, { at = Nav.beside(w, cell, 1.7), kind = w.kind, id = w.id, bars = w.kind == "bars" and w.sill > 2 }) end end
		local function say(p) local l = h.inv * p return string.format("%.1f,%.1f", l.X, l.Z) end
		for a = 1, #doors do for b = a + 1, #doors do
			if doors[a].kind == "window" or doors[b].kind == "window" or doors[a].bars or doors[b].bars then continue end -- (nor a ticket window)
			local _, found = Footing.round(doors[a].at, doors[b].at, cell, 1)
			if not found then cut += 1 print(string.format("NO WAY through %s: %s, from the %s at %s to the %s at %s", h.plan.name, room.name, doors[a].kind, say(doors[a].at), doors[b].kind, say(doors[b].at))) end
		end end
		table.sort(doors, function(x, y) return x.kind ~= "window" and y.kind == "window" end)
		if doors[1] then
			local n, ok, lost = 0, 0, {}
			for _ = 1, 60 do
				local p = spot(h, i)
				if p then n += 1 local _, found = Footing.round(doors[1].at, p, cell, 1) if found then ok += 1 else table.insert(lost, say(p)) end end
			end
			if ok < n * 0.85 then print(string.format("only %d%% of %s: %s can be walked to; not %s", ok / n * 100, h.plan.name, room.name, table.concat(lost, "  ", 1, math.min(6, #lost)))) end
		end
	end
end
local jobs = {}
for _, h in Nav.houses do
	if (env.ONLY and h.plan.name ~= env.ONLY) or (env.KEEP and not table.find({ 1, 6, 7, 14, 17, 20 }, h.id)) then continue end
	for i, room in h.plan.rooms do
		table.insert(jobs, { h = h, i = i, name = h.plan.name .. ": " .. room.name, n = 0, ok = 0, slow = 0, bad = {} })
	end
end
local clock, dt = 0, 1 / 30
local spent, calls = 0, 0
local live = #jobs
while live > 0 do
	live = 0
	for _, j in jobs do
		if j.w then
			local d = ((j.w.pos - j.to) * FLAT).Magnitude
			if d < 1.7 or clock > j.till then
				j.n += 1
				if d < 1.7 then j.ok += 1 if clock > j.till - 6 then j.slow += 1 end
				else table.insert(j.bad, string.format("%s > %s stuck %s", j.from_, j.to_, (function() local l = j.h.inv * j.w.pos return string.format("%.1f,%.1f", l.X, l.Z) end)())) end
				Brain.remove(j.w) j.w = nil
			end
		end
		if not j.w and j.n < TURNS then
			local a, b = spot(j.h, j.i), spot(j.h, j.i)
			if not a or not b then j.n = TURNS continue end
			local w = Brain.spawn(KIND, KIND, a, nil, "wander")
			w.k = table.clone(w.k) w.k.walk = 10 w.k.run = 10
			w.think = 1e9
			w.cell = j.h.id * 100 + j.i
			local t0 = os.clock()
			Brain.go(w, b)
			spent += os.clock() - t0 calls += 1
			local way = 0
			local at = a
			for _, l in w.legs do way += ((l.at - at) * FLAT).Magnitude at = l.at end
			j.w, j.to, j.till = w, b, clock + math.max(way, ((a - b) * FLAT).Magnitude) / 6.2 + 8
			local la, lb = j.h.inv * a, j.h.inv * b
			j.from_, j.to_ = string.format("%.1f,%.1f", la.X, la.Z), string.format("%.1f,%.1f", lb.X, lb.Z)
		end
		if j.w then live += 1 end
	end
	Brain.step(dt)
	clock += dt
end
local n, ok, slow = 0, 0, 0
for _, j in jobs do
	n += j.n ok += j.ok slow += j.slow
	if j.ok < j.n then print(string.format("%-26s %d of %d got there; %s", j.name, j.ok, j.n, table.concat(j.bad, "; ", 1, math.min(3, #j.bad)))) end
end
print(string.format("%s: %d of %d got where they were going (%d of them slowly), in %d rooms; %.2f ms to plan each", KIND, ok, n, slow, #jobs, spent / calls * 1000))
for name, k in e.faults do print("FAULTS", k, name) end
process.exit(if ok < n * 0.98 or cut > 0 then 1 else 0)
