-- Plays the night with pretend players who fight about as well as people do, on the server alone, and counts how it goes.
--   BOTS=2 MINUTES=15 SEED=1 MODE=night|siege TOOLS=1 BOARDS=2 PLACE=build/x.rbxl  lune run tests/night
-- night: down the road, into the house, and hold out there; again from the roadside every time they die
-- BLOCK=0.7: sees that many of the blows coming, and catches two out of three of those, and holds something up for the rest
-- ARMOUR=light or plate: what they've got on when they set out (and it's gone, with everything else, when they die)
-- HEAVY=0.4: and puts everything into that many swings, when there's only one of them
-- TOOL=axe: that, and not whatever comes to hand
-- SAWYER=new: they're one (shared/Sawyer), with nothing learnt but what they learn tonight; SAWYER=all: with all there is to learn
-- SAWSET="RIP.damage=20 COOL=0.16": and his numbers something other than what they are, to see what it'd do
-- siege: shut in the room to hold in HOUSE (the farmhouse, unless you say), BOARDS on its two ways in, and the knot's just gone
-- swell: the same room on the seventh night (DAY=7, or 14, 21...), the house theirs and nothing in it; up again there if they die
local process = require("@lune/process")
local Engine = require("./engine")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local env = process.env
local BOTS, MINUTES, MODE, SEED = tonumber(env.BOTS or "1"), tonumber(env.MINUTES or "15"), env.MODE or "night", tonumber(env.SEED or "1")
local SKILL = tonumber(env.SKILL or "0.55") -- how many swings land
local BLOCK, HEAVY = tonumber(env.BLOCK or "0"), tonumber(env.HEAVY or "0")
math.randomseed(SEED)
local KIT = {
	light = { "woolhat", "workcoat", "wraps", "hideleggings", "feltboots" },
	plate = { "hockeyhelmet", "platevest", "bracers", "chaps", "toecaps" },
}
-- GUN=gun38, or GUN=gun38+gun38 for one in each hand; ROUNDS: how many they've got for it
local GUNS, ROUNDS = string.split(env.GUN or "", "+"), tonumber(env.ROUNDS or "24")
if GUNS[1] == "" then GUNS = {} end
local e = Engine.open(env.PLACE or "build/x.rbxl", { quiet = true })
local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
e:start(sss.Main, "server")
local dt = 1 / 20
local function frame() e:frame(dt) end
while not e.workspace:GetAttribute("Raised") do frame() end
local function mod(n) return e:require(sss[n], "server") end
local Brain, People, Openings, Director, World, Footing = mod("Brain"), mod("People"), mod("Openings"), mod("Director"), mod("World"), mod("Footing")
local Net, Nav, Items = e:require(rs.Shared.Net, "server"), e:require(rs.Shared.Nav, "server"), e:require(rs.Shared.Items, "server")
local FLAT = V.new(1, 0, 1)
-- TERMS="many4 hard4", or sunday, or listens: what sort of a county it is
if env.TERMS then
	local Terms = e:require(rs.Shared.Terms, "server")
	local set = Terms.read(env.TERMS)
	for _, k in Terms.KINDS do if k.id == env.TERMS then set = k.set end end
	Terms.settle(set, true)
	Terms.now = set
	e:require(rs.Shared.Day, "server").stretch(Terms.k("day", set))
end
local Guns = e:require(rs.Shared.Guns, "server")
local Flight = e:require(rs.Shared.ArrowFlight, "server")
local rng = roblox.Random and roblox.Random.new(SEED) or nil
local function rand(a, b) return a + (b - a) * math.random() end

local bots = {}
local log = { deaths = {}, kills = 0, about = {}, reached = {}, fell = 0, raised = 0, caught = 0, held = 0, fired = 0, met = 0, shotdead = 0 }
local function act(b, ...) e.mate = b.player e:say2(Net.Act, ...) end
local function noise(b, kind, level, carry) e.mate = b.player e:say2(Net.Noise, kind, b.p.pos + V.new(0, 3, 0), level, carry or 0.3) end

local ROAD = { V.new(16, 0, 330), V.new(-10, 0, 286), V.new(-16, 0, 244), V.new(-4, 0, 208), V.new(10, 0, 172), V.new(20, 0, 132), V.new(12, 0, 92), V.new(0, 0, 60), V.new(0, 0, 38), V.new(1.5, 0, 24), V.new(1.5, 0, 17.4) }
local HOLD = { V.new(1.2, 0, 7), V.new(-8, 0, 6), V.new(0, 0, 2), V.new(10, 0, 6) }
-- COUNTY=ellery: off the jetty, round behind the line, and into the waiting room for the night; and back from the boat if they die
local UP = env.COUNTY == "ellery"
if UP then
	ROAD = { V.new(-34, 0, 7), V.new(-52, 0, 3), V.new(-74, 0, -14), V.new(-94, 0, -15), V.new(-108.4, 0, -18), V.new(-108.4, 0, -27) }
	HOLD = { V.new(-111, 0, -33.4), V.new(-102.6, 0, -33), V.new(-113, 0, -26), V.new(-106, 0, -33.6) }
end
local HOUSE = 1
for i, b in e:require(rs.Shared.Plans, "server") do if b.name == env.HOUSE then HOUSE = i end end
local PLAN = e:require(rs.Shared.Plans, "server")[HOUSE]
local DOORS = if UP then { 101, 111 } else { HOUSE * 100 + PLAN.lair.hold[1], HOUSE * 100 + PLAN.lair.hold[2] }
-- somewhere to stand by each of them, and two places between
local ROOM = { V.new(-8.2, 0, -4.4), V.new(-9.5, 0, -11.6), V.new(-10, 0, -7), V.new(-8, 0, -8) }
if HOUSE ~= 1 then
	local cf, cell = World.houses[HOUSE], 0
	for i, r in PLAN.rooms do if r.name == string.gsub(PLAN.lair.room, "^the ", "") then cell = HOUSE * 100 + i end end
	local a, b = Nav.beside(Nav.byId and Nav.byId[DOORS[1]] or (function() for _, w in Nav.ways do if w.id == DOORS[1] then return w end end end)(), cell, 2.2), Nav.beside((function() for _, w in Nav.ways do if w.id == DOORS[2] then return w end end end)(), cell, 2.2)
	ROOM = { Footing.clear(a, V.zero, cell, 0.9), Footing.clear(b, V.zero, cell, 0.9), Footing.clear(a:Lerp(b, 0.4), V.zero, cell, 0.9), Footing.clear(a:Lerp(b, 0.7), V.zero, cell, 0.9) }
	print("holding " .. PLAN.name .. ": " .. PLAN.lair.room, cell, table.unpack(ROOM))
	assert(cf)
end

local function join(i)
	e:join2("bot" .. i)
	local b = { i = i, player = e.mate, effort = 0, strain = 0, ready = 0, shoved = 0, wait = 0, at = 1, born = e.now, step = 0, kills = 0, hits = 0, hurt = 0 }
	bots[i] = b
	e.cx = "server"
	People.spawn(b.player)
	return b
end
for i = 1, BOTS do join(i) end
-- (furniture's a box here, headboard and all. On Roblox an arrow goes over a bed)
for _, x in e.workspace.World.Dress:GetChildren() do if x.Name == "bed" or x.Name == "sofa" then x.CanQuery = false end end
Director.open(tonumber(env.DAY or "1"), if env.DAY then 17 else nil)
-- REPEATER=1: there's one about tonight, whatever night it is; REPEATER=0: there never is
local Hers, said, lost = mod("Repeaters"), { copy = 0, goes = 0 }, {}
if env.REPEATER then Hers.FIRST = if env.REPEATER == "0" then 1e9 else tonumber(env.DAY or "1") end
-- BELLWETHER=1: he's about today, whatever day it is; BELLWETHER=0: he never is. STILL: how often somebody hearing that bell
-- has the sense to stand where they are till the ring's gone by. HANDBELL=1: they've one of their own, and it's the first
-- thing they think of
local His, Flock, Bells = mod("Bellwethers"), mod("Flock"), e:require(rs.Shared.Bells, "server")
local STILL, HANDBELL = tonumber(env.STILL or "0"), env.HANDBELL == "1"
local bell = { felt = 0, found = 0, slam = 0, out = 0, rung = 0, led = 0 }
if env.BELLWETHER then Bells.today = function() return env.BELLWETHER ~= "0" end end
do
	local Recorder = mod("FlightRecorder")
	local note = Recorder.note
	Recorder.note = function(who, what, more)
		if what == "bellwether" then
			local s = tostring(more)
			if string.find(s, "felt something") then bell.felt += 1 elseif string.find(s, "felt them") or string.find(s, "came to the house") or string.find(s, "was hit") then bell.found += 1
			elseif string.find(s, "came down on") then bell.slam += 1 elseif string.find(s, "^out") then bell.out += 1 end
			if env.TRACE then print(string.format("  %5.0f s %s", e.now, s)) end
		elseif what == "handbell" then bell.rung += 1 bell.led += tonumber(string.match(tostring(more), "^%d+") or "0") end
		return note(who, what, more)
	end
end
do
	local Noise = mod("Noise")
	local emit = Noise.emit
	Noise.emit = function(at, level, c, who, kind) if kind == "copy" then said.copy += 1 end return emit(at, level, c, who, kind) end
	local tell = Hers.tell
	Hers.tell = function(id, list, how) if how == "say" then said.goes += 1 else table.insert(lost, how) end return tell(id, list, how) end
end
Brain.killed.Event:Connect(function() log.kills += 1 end)
-- KNOWN=head=3,arms=2: what they've learnt by then
for id, n in string.gmatch(env.KNOWN or "", "(%a+)=(%d)") do Brain.levels[id] = tonumber(n) end
Brain.relearn(0)
if People.fell then
	People.fell.Event:Connect(function() log.fell += 1 end)
	People.raised.Event:Connect(function() log.raised += 1 end)
end
People.died.Event:Connect(function(player, how)
	for _, b in bots do
		if b.player == player then
			table.insert(log.deaths, { t = e.now, bot = b.i, how = how, life = e.now - b.born, hour = Director.hour, z = b.p.pos.Z, hits = b.hits, tool = b.tool, kills = b.kills })
			b.dead = true
		end
	end
end)

local function floorAt(p, y) return Footing.height(V.new(p.X, y, p.Z)) end
local function put(b, p)
	local r = b.p.root
	local y = floorAt(p, b.p.pos.Y + 1)
	r.CFrame = CF.lookAt(V.new(p.X, y + 2.95, p.Z), V.new(p.X, y + 2.95, p.Z) + b.face)
end
local function mine(b)
	local t = b.p.slots[b.p.hand]
	return t and Items.all[t.name] or Items.all.fists, t
end

-- walks there the way a person would: round corners, through doors, opening them as it comes to them
local OUT = { V.new(26, 0, -24), V.new(-28, 0, 24), V.new(27, 0, 27), V.new(-26, 0, -22) }
local function travel(b, to, speed)
	local p = b.p
	if not b.legs or (b.legsTo - to).Magnitude > 3 or e.now > b.legsAt then
		b.legs, b.legsTo, b.legsAt, b.leg = Nav.path(p.pos, to, 1, "doors"), to, e.now + 3, 1
	end
	local l = b.legs[b.leg]
	while l and ((l.at - p.pos) * FLAT).Magnitude < 1.1 do b.leg += 1 l = b.legs[b.leg] end
	if not l then return nil end
	if l.way then
		local s = Openings.by[l.way.id]
		if s and Openings.shut(s) and ((s.o.pos - p.pos) * FLAT).Magnitude < 5 then
			if e.now > (b.opened or 0) then b.opened = e.now + 0.6 act(b, "door", s.o.id, 1, 1) end
			return nil
		end
	end
	local d = (l.at - p.pos) * FLAT
	return p.pos + d.Unit * math.min(d.Magnitude, speed * dt), d.Unit
end

-- As good a shot as somebody with a thumb and some help is. True if that's what their hands are doing
local PACE = { gun38 = { 0.7, 0.45 }, gun12 = { 0.7, 0.5 }, rifle = { 0.8, 0.42 }, pipe38 = { 0.6, 0.8 }, flaregun = { 0.6, 0.8 }, nailgun = { 0.7, 0.8 }, hedger = { 0.8, 0.9 },
	lever = { 0.5, 0.36 }, crossbow = { 0.4, 2 } }
local function arm(b, p)
	for i, name in GUNS do
		p.slots[i + 1] = People.tool(name, 0.8, nil)
		local g = Guns.all[name]
		p.slots[i + 1].load = Guns.load(g.holds, 0, 0, 1)
		p.counts[g.ammo] = ROUNDS
	end
	if #GUNS > 0 then p.hand = 2 People.sendBag(p) end
	if #GUNS > 1 then act(b, "pair", 3) end
end
local function shooting(b, p, list, close)
	if #GUNS == 0 or b.dry then return false end
	local two, live, room = {}, 0, 0
	for i = 1, #GUNS do
		local t = p.slots[i + 1]
		if t and Guns.all[t.name] then
			local n = Guns.read(t.load)
			table.insert(two, t)
			live += n
			room += p.counts[Guns.all[t.name].ammo] or 0
		end
	end
	if #two == 0 or live + room < 1 then
		b.dry = true
		if p.hand ~= 1 then act(b, "equip", 1) b.ready = 0.5 end
		return false
	end
	local target
	for _, x in list do if x.d < 26 and x.w.state ~= "down" and x.w.state ~= "rise" and x.w.kind ~= "crusted" and (not Guns.all[two[1].name].power or Brain.clear(p.eye, x.w.pos + V.new(0, 3.2, 0))) then target = x break end end
	local near = list[1] and list[1].d or 99
	if live == 0 then
		-- a hammer, if they're on you already; and otherwise there's time
		if near < 6 and (Guns.small == nil or p.hand == 1 or Guns.small(two[1].name)) then
			if p.hand ~= 1 then act(b, "equip", 1) b.ready = 0.45 end
			b.loading = nil
			return false
		end
	end
	if p.hand ~= 2 then
		if live > 0 and target or near > 9 then act(b, "equip", 2) b.ready = 0.5 end
		return live > 0 and target ~= nil
	end
	if b.ready > 0 then return target ~= nil or b.loading ~= nil end
	local ammo = false
	for i, t in two do
		local g = Guns.all[t.name]
		local n, spent, jam = Guns.read(t.load)
		local left = if i == 2 then true else nil
		if jam > 0 and (live == 0 or not target or #two == 1) then
			act(b, "rack", left) b.ready = 0.32
			return true
		end
		if (live == 0 or not target and near > 14) and n < g.holds and (p.counts[g.ammo] or 0) > 0 and jam == 0 then
			if spent > 0 or b.loading ~= t then b.loading = t if spent > 0 then act(b, "tip", left) end b.ready = PACE[t.name][1]
			else act(b, "feed", left) b.ready = PACE[t.name][2] end
			return true
		end
	end
	b.loading = nil
	if not target or live == 0 then return false end
	local w, d = target.w, target.d
	if b.aimed ~= w.id then b.aimed = w.id b.ready = rand(0.35, 0.7) return true end
	b.face = ((w.pos - p.pos) * FLAT).Magnitude > 0.1 and ((w.pos - p.pos) * FLAT).Unit or b.face
	local longest = 0
	for i, t in two do
		local g = Guns.all[t.name]
		local n, _, jam = Guns.read(t.load)
		if n > 0 and jam == 0 then
			local left = if i == 2 then true else nil
			local what = Guns.pull(g, t.wear, t.seed or 1, t.rev or 0, t.load)
			if what == "dud" or what == "bind" then act(b, "snap", left)
			else
				local hit = math.random() < (if d < 8 then 0.85 elseif d < 16 then 0.75 else 0.55) * (if #two > 1 then 0.8 else 1)
				local q = math.random()
				local on = if q < 0.1 then "head" elseif q < 0.8 then "chest" elseif q < 0.9 then "belly" else "legL"
				local many = if g.shot > 1 then math.max(1, math.floor(g.shot * (if d < 10 then 0.8 elseif d < 18 then 0.5 else 0.3))) else 1
				log.fired += 1 if hit then log.met += 1 end
				if g.power then -- (an arrow finds its own way there; or doesn't)
					local at = w.pos + V.new(0, 3.2, 0) + (if hit then V.zero else V.new(rand(-3, 3), rand(2, 3), rand(-3, 3)))
					local way = (at - p.eye).Unit
					for _ = 1, 3 do -- (over it by as much as it'll drop)
						local pos, vel, low = p.eye, Flight.launch(way, g.power), 0
						for _ = 1, Flight.steps do
							local move, after = Flight.advance(vel, Flight.step)
							if (pos + move - p.eye).Magnitude >= (at - p.eye).Magnitude then
								low = at.Y - (pos + move.Unit * ((at - p.eye).Magnitude - (pos - p.eye).Magnitude)).Y
								break
							end
							pos, vel = pos + move, after
						end
						way = (way * (at - p.eye).Magnitude + V.new(0, low, 0)).Unit
					end
					act(b, "loose", p.eye, way, if hit then w.id else nil, on, at)
				else
					act(b, "shoot", (w.pos + V.new(0, 3.4, 0) - p.eye).Unit, if hit then { { w.id, on, many, 1 } } else {}, {}, { w.pos }, left)
				end
			end
			longest = math.max(longest, g.every)
		end
	end
	b.ready = math.max(longest, 0.32) + rand(0.1, 0.35)
	return true
end

-- And as good a Sawyer as they'd be with a thumb: quick ones from a way off, a wide one when there's somebody close with enough
-- in them to go over, and a hand off it before it seizes, mostly
local SAWYER = env.SAWYER
local PathsS, SawyerS, Saw, Ways = mod("Paths"), mod("Sawyer"), e:require(rs.Shared.Sawyer, "server"), e:require(rs.Shared.Paths, "server")
local WANT = { "oil", "burn", "burn", "teeth", "oil", "teeth", "wide", "dry", "pitch", "teeth", "oil", "kick", "banked" }
if SAWYER then PathsS.may = function() return true end end
for k, n in string.gmatch(env.SAWSET or "", "([%w.]+)=([%d.]+)") do
	local t, keys = Saw, string.split(k, ".")
	for i = 1, #keys - 1 do t = t[keys[i]] end
	assert(t[keys[#keys]], k)
	t[keys[#keys]] = tonumber(n)
end
local sawed = { rips = 0, crosses = 0, burns = 0, seized = 0 }
local function sawyer(b)
	if not SAWYER then return end
	PathsS.turn(b.player, "sawyer", true)
	local s = PathsS.of[b.player]
	if SAWYER == "all" and Ways.spent(s.known) == 0 then Ways.most(s.known) s.sum = Ways.sum(s.known) end
end
local function sawing(b, p, list, close)
	local s = SAWYER and PathsS.on(p)
	if not s then return false end
	for _, id in WANT do if Ways.left(s.known) > 0 and Ways.may(s.known, id) then act(b, "learn", id) break end end
	local now = e.now
	if b.drawn then
		if now - b.drawn < Saw.BURN.wind + 0.15 then return true end
		b.drawn = nil
		local best, most = nil, 0
		for _, x in list do if x.d > 13 and x.d < 45 then local n = 0 for _, y in list do if (y.w.pos - x.w.pos).Magnitude < 12 then n += 1 end end if n > most then best, most = x.w, n end end end
		best = best or (list[1] and list[1].w)
		if not best then act(b, "path", "drop") return false end
		local at = best.pos + V.new(0, 2, 0)
		act(b, "path", "throw", (at - p.eye).Unit, at) sawed.burns += 1
		b.ready = 0.5
		return true
	end
	if now < s.till then if not b.stuck then sawed.seized += 1 end b.stuck = true return false end
	b.stuck = nil
	local target
	for _, x in list do if x.d < 30 and (x.w.state ~= "down" or x.d < 8 or #list == 1) and Brain.clear(p.eye, x.w.pos + V.new(0, 3.2, 0)) then target = x break end end
	if not target then return false end
	local w, d = target.w, target.d
	b.face = ((w.pos - p.pos) * FLAT).Magnitude > 0.1 and ((w.pos - p.pos) * FLAT).Unit or b.face
	if b.ready > 0 then return true end
	if b.aimed ~= w.id then b.aimed = w.id b.ready = if d < 9 then rand(0.15, 0.35) else rand(0.3, 0.6) return true end
	if s.known.nodes.burn and (s.ready.burn or 0) < now and #list >= 3 and list[1].d > 11 then b.drawn = now act(b, "path", "draw") return true end
	local way = (w.pos + V.new(0, 3.4, 0) - p.eye).Unit
	local q = math.random()
	local low = w.state == "down" or w.state == "rise"
	local on = if q < 0.12 then "head" elseif q < 0.78 then "chest" elseif q < 0.9 then "belly" else "legL"
	local near = {}
	for _, x in list do if x.d < 9.5 and x.w.state ~= "down" and #near < 3 then table.insert(near, { x.w.id, if #near == 0 then on else "chest" }) end end
	if d < 9 and (#near >= 2 or SawyerS.kerf(w) >= Saw.need(s.sum, w.kind) or low) and s.hot < 0.84 then
		sawed.crosses += 1
		act(b, "path", "cross", way, if math.random() < 0.85 then (if #near > 0 then near else { { w.id, on } }) else {}, nil, nil, 0)
		b.ready = Saw.CROSS.every + rand(0.1, 0.4)
	elseif s.hot < (if close > 0 then 0.93 else 0.8) then
		local hit = math.random() < (if d < 8 then 0.85 elseif d < 16 then 0.75 else 0.6)
		sawed.rips += 1
		act(b, "path", "rip", way, if hit then { { w.id, on } } else {}, nil, nil, d, 0)
		b.ready = Saw.every(s.sum) + rand(0.04, 0.3)
	else b.ready = 0.3 end
	return true
end

local function brain(b)
	local p = People.all[b.player]
	if p ~= b.p then
		b.p, b.dead, b.born, b.effort, b.hits, b.kills, b.face, b.aware = p, false, e.now, 0, 0, 0, V.new(0, 0, -1), {}
		b.at = 1
		for k, q in ROAD do if q.Z > p.pos.Z - 6 then b.at = k + 1 end end
		b.at = math.min(b.at, #ROAD)
		if UP then
			local Boat = mod("Boat")
			if b.i == 1 then Boat.x, Boat.z, Boat.yaw, Boat.v = -20.5, 7, 0, 0 end
			b.at, b.ashore = 1, e.now + 1
		end
		b.where = "road"
		b.legs = nil
		if MODE == "swell" and p.deaths > 0 then
			b.where = "house"
			p.root.CFrame = CF.new(ROOM[b.i].X, World.houses[HOUSE].Position.Y + 2.97, ROOM[b.i].Z)
			People.give(p, "hatchet", 1)
		end
		if p.deaths == 0 and env.TOOLS ~= "0" then People.give(p, env.TOOL or ({ "crowbar", "wrench", "spade", "bat" })[(b.i - 1) % 4 + 1], 1, nil, nil, env.GRADE) end
		if p.deaths == 0 then for _, x in KIT[env.ARMOUR or ""] or {} do People.wear(p, x, 1) end end
		b.look = e.now + 2
		b.dry = p.deaths > 0
		if p.deaths == 0 then arm(b, p) end
		b.drawn = nil
		sawyer(b)
	end
	if b.ashore then
		-- (tied up; and out of her, on to the boards)
		if e.now < b.ashore then return end
		if p.aboard then act(b, "boat", "ashore", V.new(-28, 2.6, 5 + b.i * 2)) return end
		p.root.CFrame = CF.new(-30, 2.6 + 2.97, 5 + b.i * 2)
		b.ashore = nil
		return
	end
	if not p or not p.alive then return end
	if p.down then b.goto_, b.lifting, b.legs = p.pos, nil, nil return end -- and waits, without a sound
	local item = mine(b)
	b.tool = item.name
	-- what's near, and has it been noticed
	local list, first = {}, nil
	local slab = nil
	for _, w in Brain.all do
		if w.kind == "doorman" and not w.dead then
			-- nobody fights him: they get out of his way
			local d = ((w.pos - p.pos) * FLAT).Magnitude
			local home = p.cell // 100 == HOUSE
			if not w.leave and ((home and (w.state == "knock" or w.state == "bash" or w.cell // 100 == HOUSE)) or d < 14) and MODE ~= "siege" then
				b.warned = b.warned or e.now + rand(0.8, 4)
				if e.now > b.warned then slab = w end
			elseif d < 9 then slab = w end
		elseif not w.dead and not (w.led and w.led.how == "follow" and w.led.flock.who) then
			local d = ((w.pos - p.pos) * FLAT).Magnitude
			if d < 30 and math.abs(w.pos.Y - p.pos.Y) < 5 and (d < 7 or Brain.clear(p.eye, w.pos + V.new(0, 4, 0))) then
				b.aware[w.id] = b.aware[w.id] or e.now + rand(0.25, 0.7)
				if e.now > b.aware[w.id] then table.insert(list, { w = w, d = d }) end
			end
		end
	end
	table.sort(list, function(x, y) return x.d < y.d end)
	first = list[1]
	local close = 0
	for _, x in list do if x.d < 7.5 and x.w.state ~= "down" then close += 1 end end
	b.ready -= dt b.shoved -= dt b.wait -= dt b.strain -= dt
	-- a blow on its way: they see it, or they don't
	if BLOCK > 0 then
		if b.held and e.now > b.held then b.held = nil act(b, "guard", false) end
		for _, x in list do
			local w = x.w
			if w.state == "attack" and not w.struck and w.prey == b.player and w.strikeAt - w.t < 0.2 and x.d < 8 and b.met ~= w.id .. ":" .. math.floor((e.now - w.t) * 4) then
				b.met = w.id .. ":" .. math.floor((e.now - w.t) * 4)
				local r = math.random()
				if r < BLOCK and b.effort < 0.95 and (b.ready < 0.25 or r < BLOCK / 2) then
					b.face = ((w.pos - p.pos) * FLAT).Unit
					if math.random() < 0.66 then
						log.caught += 1
						b.effort = math.max(0, b.effort - 0.12)
						act(b, "turn", { w.id }, b.face)
						b.ready = rand(0.25, 0.45)
					else
						log.held += 1
						b.effort = math.min(1.2, b.effort + 0.18)
						act(b, "guard", true)
						b.held, b.ready = e.now + 0.6, 0.7
					end
				end
			end
		end
	end
	local speed, going = 0, nil
	local tired = 1 - 0.32 * math.min(1, b.effort)
	local fight = first and (first.d < 13 and (first.w.state == "hunt" or first.w.state == "attack" or first.w.state == "stagger" or first.w.state == "down" or first.w.state == "rise" or first.d < 8))
	-- somebody's down: go and get them, unless something's on you already
	local friend = nil
	for _, o in bots do
		if o ~= b and o.p and o.p.down and o.p.alive and People.all[o.player] == o.p then friend = o end
	end
	-- a bell of their own
	local leading = nil
	if HANDBELL then
		if p.deaths == 0 and not b.belled then b.belled = true p.slots[4] = People.tool("handbell", 1) People.sendBag(p) end
		leading = Flock.of(b.player)
		local slot = p.slots[4] and p.slots[4].name == "handbell"
		if slot and (leading and e.now - (b.rang or 0) > Bells.HOLD - 1.4 or not leading and not fight and e.now - (b.rang or 0) > 2) then
			local any = leading ~= nil
			if not any then for _, w in Brain.all do if (w.pos - p.pos).Magnitude < Bells.REACH - 8 and Flock.can(w) then any = true break end end end
			if any then
				if p.hand ~= 4 then act(b, "equip", 4) end
				act(b, "chime") b.rang = e.now
				leading = Flock.of(b.player)
			end
		end
		if leading then fight = nil
		elseif p.hand == 4 and (first or not slot) then act(b, "equip", 1) b.ready = 0.45 end
	end
	-- that bell: there's a ring coming along the ground
	local waits = false
	if STILL > 0 and not fight then
		for id, m in His.all do
			local far = ((m.w.pos - p.pos) * FLAT).Magnitude
			for _, x in m.waves do
				local since = (e.now + 1000) % 86400 - x.t
				if far < Bells.SPREAD and since < far / Bells.SPEED + 0.6 then
					b.sense = b.sense or {}
					if b.sense[x] == nil then b.sense[x] = math.random() < STILL end
					waits = waits or b.sense[x]
				end
			end
		end
	end
	if waits then b.goto_ = p.pos put(b, p.pos) return end
	-- (and between one and the next, they'd sooner be somewhere else: you can hear it coming from the far end of the road)
	if STILL > 0 and not fight and b.where == "road" and p.cell == 0 then
		for id, m in His.all do
			local d = (p.pos - m.w.pos) * FLAT
			if d.Magnitude < 52 and m.stage ~= "alarm" and m.stage ~= "rear" and d.Magnitude > 0.1 then
				local side = V.new(-m.w.face.Z, 0, m.w.face.X)
				local way = (d.Unit + side * (if d:Dot(side) > 0 then 1.4 else -1.4)).Unit
				b.face, b.goto_ = way, p.pos + way * 8 * dt
				put(b, b.goto_)
				return
			end
		end
	end
	if friend then b.called = b.called or e.now + rand(0.6, 1.6) else b.called = nil end
	if friend and e.now > b.called and not slab and not (fight and first.d < (b.lifting and 4.5 or 7.5)) then
		local d = (friend.p.pos - p.pos) * FLAT
		b.effort = math.max(0, b.effort - dt / 12)
		if d.Magnitude < 3.4 then
			if d.Magnitude > 0.1 then b.face = d.Unit end
			if b.bracing then b.bracing = false act(b, "brace", DOORS[1], 0) act(b, "brace", DOORS[2], 0) end
			if not b.lifting then b.lifting = e.now act(b, "lift", friend.p.seat, "on")
			elseif e.now - b.lifting > 3.25 then b.lifting = nil act(b, "lift", friend.p.seat, "done") end
		else
			local to, way = travel(b, friend.p.pos, 13)
			b.goto_, b.face = to or p.pos, way or b.face
			b.step += 13 * dt
			if b.step > 5.5 then b.step = 0 noise(b, "step", 58, 0.5) end
			put(b, b.goto_)
		end
		return
	elseif b.lifting then b.lifting = nil act(b, "lift", 0, "off") end
	if slab and not (first and first.d < 5) then
		local best, far = nil, -1
		for _, q in OUT do
			local m = ((q - slab.pos) * FLAT).Magnitude - 0.4 * ((q - p.pos) * FLAT).Magnitude
			if m > far then best, far = q, m end
		end
		speed = b.effort < 0.8 and 13 or 8
		fight = nil
		local to, way = travel(b, best, speed)
		b.goto_, b.fled = to or p.pos, true
		b.face = way or b.face
		b.step += speed * dt
		if b.step > 5.5 then b.step = 0 noise(b, "step", speed > 9 and 58 or 48, 0.5) end
		b.effort = math.max(0, b.effort - (if speed > 9 then -dt / 13.5 else dt / 15))
		put(b, b.goto_)
		return
	elseif not slab then b.warned = nil end
	local gunning = sawing(b, p, list, close) or shooting(b, p, list, close)
	if gunning then
		if first and close >= 1 and first.d < 6 and (first.w.state == "hunt" or first.w.state == "attack") then speed, going = 6.5, p.pos - ((first.w.pos - p.pos) * FLAT).Unit * 6 end
	elseif fight then
		local w = first.w
		b.face = ((w.pos - p.pos) * FLAT).Magnitude > 0.1 and ((w.pos - p.pos) * FLAT).Unit or b.face
		-- a knocked-down one first, if nothing else is on you
		local low = nil
		for _, x in list do if (x.w.state == "down" or x.w.state == "rise") and x.d < 5.5 then low = x break end end
		local up = nil
		for _, x in list do if x.w.state ~= "down" and x.w.state ~= "rise" and x.d < 6.4 then up = x break end end
		if b.ready <= 0 then
			if low and (not up or up.d > 5) then
				b.ready = rand(0.85, 1.25) / tired
				b.effort = math.min(1.2, b.effort + 0.11) b.strain = 0.8
				if math.random() < SKILL + 0.12 then b.hits += 1 act(b, "stomp", low.w.id, math.random() < 0.3 and "head" or "chest", 1.1 - 0.5 * b.effort, V.new(0, -1, 0)) end
			elseif up then
				local bare = item.name == "fists"
				if b.stuck and b.shoved > 0 then b.ready = 0.15
				elseif (close >= 2 or bare or p.hp < 45) and b.shoved <= 0 and b.effort < 0.95 then
					b.shoved = rand(0.9, 1.5) b.ready = rand(0.45, 0.7)
					b.effort = math.min(1.2, b.effort + 0.1) b.strain = 0.8
					local ids = {}
					for _, x in list do if x.d < 6.2 and #ids < 3 and x.w.state ~= "down" then table.insert(ids, x.w.id) end end
					act(b, "shove", ids, b.face, math.max(0.35, 1.3 - 0.8 * b.effort > 1 and 1 or 1.3 - 0.8 * b.effort))
				else
					local big = HEAVY > 0 and close == 1 and b.effort < 0.6 and math.random() < HEAVY
					b.ready = ((bare and rand(0.5, 0.8)) or rand(0.8, 1.2)) / tired + (if big then 0.8 else 0)
					b.effort = math.min(1.2, b.effort + (if big then e:require(rs.Shared.Moves, "server").cost(item, true) else item.effort))
					noise(b, "swing", 56)
					if math.random() < SKILL then
						b.hits += 1
						local r = math.random()
						act(b, "hit", up.w.id, r < 0.2 and "head" or r < 0.78 and "chest" or r < 0.9 and "armL" or "belly", rand(0.65, 1) * tired, b.face, if big then 1 else nil)
						noise(b, "hit", 74)
					end
				end
			end
		end
		-- gives ground when there are two of them, or when it's going badly
		if close >= 2 or (close >= 1 and p.hp < 40) then speed, going = 6.5, p.pos - b.face * 6 end
	elseif p.bleed > 0.08 and (not first or first.d > 14) then
		if b.wait <= 0 then b.wait = 2.6 act(b, "mend") end
	elseif b.where == "road" then
		do
			going = ROAD[b.at]
			b.running = if UP then false elseif b.effort > 0.85 then false elseif b.effort < 0.35 then true else b.running
			speed = b.running and 16 or 8
			if ((going - p.pos) * FLAT).Magnitude < 3 then
				b.at += 1
				if b.at > #ROAD then
					b.where = "house"
					table.insert(log.reached, { t = e.now - b.born, hp = p.hp, again = p.deaths > 0 })
					act(b, "door", 101, 1, 1)
					b.wait = 1
				end
			end
		end
	else
		if b.wait <= 0 then
			going = (MODE ~= "night" and ROOM or HOLD)[b.i]
			speed = 8
			if ((going - p.pos) * FLAT).Magnitude < 2.5 then going = nil speed = 0
			elseif MODE == "night" then
				local to, way = travel(b, going, speed)
				going = to and p.pos + way * 4 or nil
			end
		end
	end
	if leading then speed = math.min(speed, 8) end
	if going then
		local d = (going - p.pos) * FLAT
		if d.Magnitude > 0.3 then
			local to = p.pos + d.Unit * math.min(d.Magnitude, speed * dt)
			if not fight then b.face = d.Unit end
			if p.cell ~= 0 then to = Footing.confine(to, p.cell, 0.9) if not fight and (to - p.pos).Magnitude < speed * dt * 0.2 then to = p.pos + d.Unit * speed * dt end end
			b.goto_ = to
			b.step += speed * dt
			if b.step > 5.5 then b.step = 0 noise(b, "step", speed > 12 and 62 or 49, 0.5) end
		end
	else b.goto_ = p.pos end
	b.effort = math.max(0, b.effort - (if b.strain > 0 then 0 elseif speed < 1 then dt / 8.5 elseif speed < 9 then dt / 15 else -dt / 13.5))
	if b.effort > 0.6 and math.random() < dt / 1.6 then noise(b, "breath", 34 + 22 * math.min(1, b.effort), 0) end
	put(b, b.goto_)
	if (b.lit or false) ~= (People.dark > 0.5) then b.lit = People.dark > 0.5 act(b, "me", false, b.lit) end
	-- holding the door: the nearest way in that's being hit
	if MODE ~= "night" and b.where == "house" and not fight then
		local s = Openings.by[b.i % 2 == 1 and DOORS[1] or DOORS[2]]
		if BOTS == 1 then for _, w in Brain.all do if not w.dead and w.state == "bash" and w.way and (w.way.o.id == DOORS[1] or w.way.o.id == DOORS[2]) then s = w.way end end end
		local hit = false
		for _, w in Brain.all do if not w.dead and w.state == "bash" and w.way == s then hit = true end end
		if hit and Openings.shut(s) then
			if (e.now - (b.sent or 0)) > 0.2 then b.sent = e.now act(b, "brace", s.o.id, math.clamp(1.15 - 0.5 * b.effort, 0.35, 1)) end
			b.effort = math.min(1.2, b.effort + dt * 0.055) b.bracing = true
		elseif b.bracing then b.bracing = false act(b, "brace", s.o.id, 0) end
	elseif b.bracing then b.bracing = false act(b, "brace", DOORS[1], 0) act(b, "brace", DOORS[2], 0) end
end

local Day_ = e:require(rs.Shared.Day, "server")
local from = e.now
local function skip(hour)
	local Day = e:require(rs.Shared.Day, "server")
	local s = Day.untilHour((e.now + 1000) - Director.began, hour)
	Director.began -= s
	e.workspace:SetAttribute("Began", Director.began)
end
local SHUT = MODE == "siege" or MODE == "swell" -- in a room, with boards up
local Swell = if MODE == "swell" then mod("Swell") else nil
if SHUT then
	skip(tonumber(env.HOUR or "20"))
	frame() frame()
	for _, w in Brain.all do Brain.remove(w) end
	for _, b in bots do
		b.p = People.all[b.player]
		b.face, b.aware, b.where, b.look = V.new(1, 0, 0), {}, "house", 0
		People.give(b.p, ({ "hatchet", "hammer", "crowbar", "bat" })[(b.i - 1) % 4 + 1], 1)
		arm(b, b.p)
		sawyer(b)
		b.p.root.CFrame = CF.new(ROOM[b.i].X, World.houses[HOUSE].Position.Y + 2.95 + 0.02, ROOM[b.i].Z)
	end
	-- whoever's lying about in the buildings near by is there by now, and nobody's left in this one
	Director.calm = true
	if MODE == "swell" then Director.houses[HOUSE].state = "sealed" for _, w in Brain.all do Brain.remove(w) end end
	for _ = 1, 30 do frame() end
	for _, w in Brain.all do if w.cell // 100 == HOUSE then Brain.remove(w) end end
	Director.calm = false
	print("near by: " .. Brain.count)
	for _, id in DOORS do
		local s = Openings.by[id]
		for n = 1, tonumber(env.BOARDS or "2") do
			local slot = Openings.hold(s, ROOM[1] + V.new(0, 3, 0))
			if slot then for i = 1, 40 do local st = Openings.blow(s, slot, 1, 1) if not st then break end end end
		end
	end
	if MODE == "siege" then Director.strike(HOUSE, 1000, World.knots[HOUSE].prop.CFrame.Position) end
	from = e.now
end
local mark, over, traced = 0, nil, -1
while e.now - from < MINUTES * 60 do
	e.cx = "server"
	for _, b in bots do
		local p = People.all[b.player]
		if p and (p.alive or p ~= b.p) then brain(b) end
	end
	frame()
	if e.now - mark > 5 then
		mark = e.now
		if env.TRACE then
			for _, m in His.all do
				local far, who = 1e9, "nobody"
				for _, b in bots do if b.p and b.p.alive then local d = ((m.w.pos - b.p.pos) * FLAT).Magnitude if d < far then far, who = d, if b.p.cell == 0 then "out" else "in " .. b.p.cell end end end
				bell.near = math.min(bell.near or 1e9, far)
				print(string.format("    %4.0f s him %.0f,%.0f %s %.0f from somebody %s, %d behind", e.now, m.w.pos.X, m.w.pos.Z, m.stage .. (if env.TRACE == "2" then string.format(" [%s to %s, path %d %s, repath %.1f tries %d legs %d/%d]", m.w.state, m.w.target and string.format("%.0f,%.0f", m.w.target.X, m.w.target.Z) or "-", m.i, m.path[m.i] and string.format("%.0f,%.0f", m.path[m.i].X, m.path[m.i].Z) or "-", m.w.repath, m.w.tries, m.w.leg, #m.w.legs) else ""), far, who, #m.flock.list))
			end
		end
		if env.DOOR then for _, w in Brain.all do if w.kind == "doorman" then print(string.format("  slab %.0f s at %.0f,%.0f cell %d %s %s knocks %d legs %d/%d t %.1f seen %.1f prey %s hp %.0f", e.now - from, w.pos.X, w.pos.Z, w.cell, w.dead and "DEAD" or w.state, w.leave and "leaving" or "", w.knocks, w.leg, #w.legs, w.t, w.seen, w.prey and w.prey.Name or "-", w.hp)) end end end
		local n, near = 0, 0
		for _, w in Brain.all do if not w.dead and w.state ~= "still" then n += 1 for _, b in bots do if b.p and (w.pos - b.p.pos).Magnitude < 60 then near += 1 break end end end end
		table.insert(log.about, { e.now - from, Director.hour, n, near })
	end
	if MODE == "siege" and env.TRACE and math.floor((e.now - from) / 20) ~= traced then
		traced = math.floor((e.now - from) / 20)
		print(string.format("-- %d s, wave %d, inside %d, %d living", traced * 20, Director.houses[HOUSE].wave, Director.houses[HOUSE].inside, Brain.count))
		for _, w in Brain.all do
			if not w.dead and (w.siege or w.cell // 100 == HOUSE) then
				local l = World.houses[HOUSE]:PointToObjectSpace(w.pos)
				print(string.format("   %s %s in cell %d at %.1f,%.1f, target %s, leg %d of %d, way %s, prey %s seen %.0f, off %.0f", w.look, w.state, w.cell, l.X, l.Z, w.target and string.format("%.0f,%.0f", w.target.X, w.target.Z) or "-", w.leg, #w.legs, w.way and w.way.o.id or "-", w.prey and w.prey.Name or "-", w.seen, (w.pos - World.houses[HOUSE].Position).Magnitude))
			end
		end
	end
	if Swell then
		if Swell.phase .. Swell.wave ~= over then
			over = Swell.phase .. Swell.wave
			local hp = {}
			for _, b in bots do table.insert(hp, if b.p and b.p.alive then string.format("%.0f", b.p.hp) else "dead") end
			local up = 0
			for _, w in Brain.all do if not w.dead then up += 1 end end
			print(string.format("%4.0f s  %s wave %d/%d, %d in it, at once %d, about %d, killed %d so far, health %s, deaths %d", e.now - from, Day_.written(Director.hour) .. " " .. Swell.phase, Swell.wave, #Swell.waves, Swell.all, Swell.most, up, log.kills, table.concat(hp, " "), #log.deaths))
		end
		if Swell.phase == "out" then break end
	end
	if MODE == "siege" then
		if #log.deaths > 0 then local alive = false for _, b in bots do alive = alive or not (b.dead or b.died) if b.dead then b.died = true end end if not alive then over = "lost" break end end
		if Director.houses[HOUSE].state == "open" then over = "held" break end
	end
end
local out = {}
if MODE == "siege" then
	local hp = {}
	for _, b in bots do table.insert(hp, b.dead and "dead" or string.format("%.0f", b.p.hp)) end
	print(string.format("PARRIED %d HELD %d", log.caught, log.held))
	print(string.format("SIEGE %s after %.0f s, fell %d raised %d, health %s, killed %d, waves %d, boards left %d %d", over or "still going", e.now - from, log.fell, log.raised, table.concat(hp, " "), log.kills, Director.houses[HOUSE].wave, (function() local n = 0 for _ in Openings.by[DOORS[1]].boards do n += 1 end return n end)(), (function() local n = 0 for _ in Openings.by[DOORS[2]].boards do n += 1 end return n end)()))
else
	for _, d in log.deaths do print(string.format("DIED %4.0f s bot%d %s hour %.1f z %.0f lived %.0f s, %d hits, %s", d.t - from, d.bot, d.how, d.hour, d.z, d.life, d.hits, d.tool or "?")) end
	local a = {}
	for i, x in log.about do if i % 12 == 1 then table.insert(a, string.format("%.1fh:%d/%d", x[2], x[3], x[4])) end end
	print("ABOUT " .. table.concat(a, " "))
	local r, n = 0, 0
	for _, x in log.reached do if x.again then n += 1 end r += 1 end
	print(string.format("PARRIED %d HELD %d", log.caught, log.held))
	print(string.format("NIGHT fell %d raised %d deaths %d in %.0f min with %d, killed %d, reached the house %d times (%d after dying)", log.fell, log.raised, #log.deaths, MINUTES, BOTS, log.kills, r, n))
end
if #GUNS > 0 then
	print(string.format("GUN %s fired %d, hit %d", env.GUN, log.fired, log.met))
end
if SAWYER then
	local s = PathsS.of[bots[1].player]
	print(string.format("SAWYER %s: %d rips, %d crosscuts, %d burns, seized %d times; %d points spent and %d to spend, %.0f done", SAWYER, sawed.rips, sawed.crosses, sawed.burns, sawed.seized, Ways.spent(s.known), Ways.left(s.known), s.known.xp))
end
if said.goes > 0 then print(string.format("REPEATER had a go %d times, %d noises in all%s", said.goes, said.copy, if #lost > 0 then "; " .. table.concat(lost, " ") else "")) end
if bell.out > 0 then print(string.format("BELLWETHER out %d, felt something %d times, came for them %d, slams %d; %s", bell.out, bell.felt, bell.found, bell.slam, if next(His.all) then "still about" else "not about by the end")) end
if HANDBELL then print(string.format("HANDBELL %d notes, %d led", bell.rung, bell.led)) end
for name, n in e.faults do print("FAULTS", n, name) end
