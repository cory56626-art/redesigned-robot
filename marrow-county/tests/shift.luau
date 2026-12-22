-- One whole shift at the cannery, on the server alone: who comes in, how long it takes them, whether they break anything,
-- and whether the ones who live there lie down again where they were.   PLACE=build/x.rbxl BOATS=0  lune run tests/shift
local process = require("@lune/process")
local Engine = require("./engine")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local env = process.env
math.randomseed(tonumber(env.SEED or "1"))
local e = Engine.open(env.PLACE or "build/x.rbxl", { quiet = true })
local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
e:start(sss.Main, "server")
local dt = 1 / 20
while not e.workspace:GetAttribute("Raised") do e:frame(dt) end
local function mod(n) return e:require(sss[n], "server") end
local Brain, People, Openings, Director, Works, Footing = mod("Brain"), mod("People"), mod("Openings"), mod("Director"), mod("Works"), mod("Footing")
local Nav, Sea = e:require(rs.Shared.Nav, "server"), e:require(rs.Shared.Sea, "server")
local FLAT = V.new(1, 0, 1)
local bad = 0
local function want(ok, what) if not ok then bad += 1 print("  WRONG: " .. what) end end
Director.calm = true
-- (nobody's to be got at. It's not what this is about)
Brain.hurt = function() end
e:join2("watcher")
e.cx = "server"
local p = People.spawn(e.mate) or People.all[e.mate]
p = People.all[e.mate]
local function hold()
	-- out at the end of the pier, keeping still
	p.root.CFrame = CF.new(478, 7 + 2.95, 470)
	p.hp, p.food, p.water, p.bleed, p.cold = 100, 1, 1, 0, 0
end
for i = 1, 100 do hold() e:frame(dt) end -- five seconds, for the ones who live here
e.cx = "server"
print(#Works.places .. " places")
-- nobody can stand inside anybody at the line
for i, a in Works.places do
	for j = i + 1, #Works.places do
		want(((a.at - Works.places[j].at) * FLAT).Magnitude > 2.4, string.format("places %d and %d are %.1f apart", i, j, ((a.at - Works.places[j].at) * FLAT).Magnitude))
	end
end
for _, a in { { "fresh", "fresh_fisher", 500, 262 }, { "resident", "resident_logger", 446, 262 }, { "crusted", "crusted_pumps", 556, 236 }, { "fresh", "fresh_denim", 396, 264 }, { "resident", "resident_farmer", 420, 262 }, { "fresh", "fresh_nurse", 610, 262 }, { "resident", "resident_teacher", 640, 262 } } do
	Brain.spawn(a[1], a[2], V.new(a[3], 7, a[4]))
end
local broke, swung = 0, 0
-- what it is that distracts them
local why = {}
local Noise = mod("Noise")
local emit = Noise.emit
Noise.emit = function(at, level, carry, who, kind)
	local before = {}
	for _, w in Brain.all do before[w.id] = w.state end
	emit(at, level, carry, who, kind)
	for _, w in Brain.all do
		if w.state == "curious" and before[w.id] ~= "curious" then
			local key = string.format("%s %.0f dB %s %s", kind, level, if who then "yours" else "theirs", before[w.id])
			why[key] = (why[key] or 0) + 1
		end
	end
end
for _, name in { "smash", "swing" } do
	local f = Openings[name]
	Openings[name] = function(...)
		if name == "smash" then broke += 1 print("  broke", (...).o.kind, (...).o.id, (...).o.pos) else swung += 1 end
		return f(...)
	end
end
local town = Brain.spawn("fresh", "fresh_nurse", V.new(470, 19, 148))
for _ = 1, 20 do hold() e:frame(dt) end
e.cx = "server"
town.leave = false
want(Works.blow(nil), "it blew")
for i = 1, 6 do hold() e:frame(dt) end
e.cx = "server"
want(town.state == "curious" and not town.shift, "up in the town it only turned its head: " .. town.state)
Brain.remove(town)
local list, beds = {}, 0
for _, w in Brain.all do
	if w.shift then
		if w.shift.bed then beds += 1 end
		list[w.id] = { w = w, from = w.pos, face = w.face, bed = w.shift.bed, to = w.shift.at }
	else
		print("  not coming: " .. w.kind .. " " .. w.look, w.state, w.pos)
	end
end
local n = 0
for _ in list do n += 1 end
print(n .. " called, " .. beds .. " of them out of the houses")
local from = e.now
local gone, back = false, {}
for i = 1, 4400 do
	hold()
	e:frame(dt)
	e.cx = "server"
	local t = e.now - from
	local at, home = 0, 0
	for _, l in list do
		local w = l.w
		if w.state == "work" then
			at += 1
			l.there = l.there or t
			if not l.stood then l.stood = w.pos end
			l.stood = w.pos
		end
		if l.there and w.state == "still" and not w.shift then
			home += 1
			l.home = l.home or t
		end
	end
	if env.TRACE and i % 100 == 0 and i <= 2400 then
		for _, l in list do
			local w = l.w
			if not l.there and w.look == env.TRACE and l.bed then
				local legs = {}
				for k = w.leg, math.min(#w.legs, w.leg + 4) do table.insert(legs, string.format("%.0f,%.0f%s", w.legs[k].at.X, w.legs[k].at.Z, if w.legs[k].way then "(" .. w.legs[k].way.kind .. " " .. w.legs[k].way.id .. ")" else "")) end
				print(string.format("    %3.0f %s at %.1f,%.1f cell %d to %s over %s aside %s tries %d: %s", t, w.state, w.pos.X, w.pos.Z, w.cell, if w.target then string.format("%.0f,%.0f", w.target.X, w.target.Z) else "-", tostring(w.over > 0), if w.aside then string.format("%.1f,%.1f", w.aside.X, w.aside.Z) else "-", w.tries, table.concat(legs, " > ")))
			end
		end
	end
	if i % 400 == 0 then print(string.format("%3.0f s: %d at the line, %d back where they were, %d doors opened, %d broken", t, at, home, swung, broke)) end
	if i == 1700 then
		for _, a in list do
			for _, b in list do
				if a.w.id < b.w.id and a.w.state == "work" and b.w.state == "work" then
					local d = ((a.w.pos - b.w.pos) * FLAT).Magnitude
					want(d > 1.4, string.format("%s and %s are %.1f apart at the line", a.w.look, b.w.look, d))
				end
			end
		end
	end
end
for _, l in list do
	local w = l.w
	print(string.format("%-8s %-17s %-6s from %.0f,%.0f there after %s, %s at %.0f,%.0f%s", w.kind, w.look, w.state, l.from.X, l.from.Z, if l.there then string.format("%.0f s", l.there) else "never", if l.home then string.format("home after %.0f s", l.home) else "not home", w.pos.X, w.pos.Z, if l.bed then string.format(" (%.1f from where it lay)", ((w.pos - l.bed.at) * FLAT).Magnitude) else ""))
	want(l.there, w.look .. " got there")
	if l.bed then
		want(l.home and ((w.pos - l.bed.at) * FLAT).Magnitude < 2.2, w.look .. " lay down again")
	else
		want(w.state ~= "work", w.look .. " went home")
	end
end
for k, x in why do print(string.format("  %d looked round at: %s", x, k)) end
want(broke == 0, "nothing broken")
print(if bad == 0 then "all as it should be" else bad .. " wrong")
process.exit(if bad == 0 then 0 else 1)
