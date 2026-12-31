--!strict
-- The fog signal on Gannet Point (shared/Horn says how it goes). A can of fuel in the engine, and over with the lever; and
-- every one of them that's got ears turns round, whatever it was doing, and walks down to the water to stand and look at it.
-- It doesn't keep them there. When it stops they're wherever they've got to, and they've all got their wits about them again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Day = require(Shared.Day)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Sea = require(Shared.Sea)
local Rules = require(Shared.Horn)
local Terms = require(Shared.Terms)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Harbour = require(script.Parent.Harbour)
local Noise = require(script.Parent.Noise)
local Pace = require(script.Parent.Pace)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Swell = require(script.Parent.Swell)
local World = require(script.Parent.World)

local Horn = { going = false }

local FLAT = Vector3.new(1, 0, 1)
local ROOM = 44 -- as many as there can be about in the whole county before no more come down
local BAY = Vector3.new(470, 0, 400)
local rng = Random.new()
local tick, began, gone, more, due, stocked, turn = 0, 0, 0, 0, 0, 0, 0

local function ready()
	local on = Harbour.lever
	if on then
		on:SetAttribute("Ready", not Horn.going and Director.horned ~= Director.night())
	end
end

-- The nearest of the path down off the Point, and all of it from there to the water
local function down(from: Vector3): { Vector3 }
	local best, far = 1, 1e9
	for i, p in Land.climb do
		local d = ((p - from) * FLAT).Magnitude
		if d < far then
			best, far = i, d
		end
	end
	local out = {}
	for i = best, 1, -1 do
		local p = Land.climb[i]
		table.insert(out, Vector3.new(p.X + rng:NextNumber(-1, 1), 0, p.Z + rng:NextNumber(-1, 1)))
	end
	return out
end

-- Where the water is, just now, going out from the Point that way; and how much of it there is there. deep: how deep it wants it
local function water(a: number, deep: number): (Vector3, number)
	local top, out = Sea.now() - deep, Vector3.new(math.cos(a), 0, math.sin(a))
	for r = 46, 118, 6 do
		local p = Land.POINT + out * r
		if Land.height(p.X, p.Z) < top then
			return p + out * 2, r
		end
	end
	return Land.POINT + out * 118, 118
end

-- Where that one's to go: the edge of it, on whichever side's nearest, or as near to there as it can get without going under.
-- When the tide's a long way out that's a long way round. They don't all stand in a row
local function spot(w: Brain.Infected): Brain.Call
	local on = Land.country(w.pos) == "point" and Land.height(w.pos.X, w.pos.Z) > 3
	local from = (if on then Land.climb[1] else w.pos) - Land.POINT
	local deep = rng:NextNumber(0.9, 2.9)
	-- (the horn's on the far side of it, over the open sea; this side's the only one there's any way to)
	local a = if from.Z > 0 then -1.55 else math.clamp(math.atan2(from.Z, from.X), -2.75, -0.4)
	local best, least = Land.POINT, 1e9
	for _ = 1, 5 do
		local p, r = water(math.clamp(a + rng:NextNumber(-0.7, 0.7), -2.95, -0.2), deep)
		local far = ((p - Land.POINT - from) * FLAT).Magnitude + r * 0.5 + rng:NextNumber(0, 26)
		if far < least then
			best, least = p, far
		end
	end
	return { at = Harbour.horn, to = best, deep = deep, till = began + Rules.LONG, way = if on then down(w.pos) else nil, on = false }
end

-- Is there anybody who'd see them come?
local function witness(): boolean
	for _, p in People.list do
		if Land.country(p.pos) == "point" or ((p.pos - BAY) * FLAT).Magnitude < 260 then
			return true
		end
	end
	return false
end

-- From behind the beach somewhere, or between the sheds, where nobody's looking
local function another(): boolean
	local line = Land.shore
	for _ = 1, 8 do
		local i = rng:NextInteger(6, #line - 5)
		local a, b = line[i], line[i + 1]
		local d = b - a
		if d.Magnitude > 4 then
			local inland = Vector3.new(d.Z, 0, -d.X).Unit
			local q = a + d * rng:NextNumber() + inland * rng:NextNumber(14, 34)
			local at = Director.treeline(q, 0, 16)
			if at and Land.country(at) == "slip" and Nav.cell(at) == 0 and Footing.deep(at, at.Y) < 0.4 and People.clear(at) > 60 then
				local kind = if rng:NextNumber() < 0.55 then "resident" elseif rng:NextNumber() < 0.12 then "crusted" else "fresh"
				local w = Brain.spawn(kind, Director.lookOf(kind, at), at, Harbour.horn - at, "wander")
				w.drift = at
				w.called = spot(w)
				return true
			end
		end
	end
	return false
end

local function county(): number
	return workspace:GetServerTimeNow() - Director.began
end

-- True if it's going
function Horn.sound(who: Player?): boolean
	if Horn.going or Director.began == 0 or Director.horned == Director.night() then
		return false
	end
	Horn.going, Director.called = true, true
	began, gone, due = os.clock(), 0, os.clock() + 7
	Director.horned = Director.night()
	-- so many hours from now, by the clock
	local day, hour = Director.day, Director.hour + Rules.QUIET
	if hour >= 24 then
		day, hour = day + 1, hour - 24
	end
	Director.empty(math.max(Day.when(day, hour), county() + Rules.LONG))
	more = Rules.crowd(Pace.tide(math.max(0, Director.night() - 1)), Terms.k("many"))
	ready()
	workspace:SetAttribute("Horn", workspace:GetServerTimeNow())
	Recorder.note(who, "horn", string.format("%d about", Brain.count))
	Swell.horn(who, Rules.LONG + Rules.REST)
	return true
end

-- Somebody's still out there, near enough to it for any of them to get to
local function stood(): People.Person?
	for _, p in People.list do
		if p.alive and not p.ghost and Land.country(p.pos) == "point" then
			return p
		end
	end
	return nil
end

local function finish()
	Horn.going, Director.called, Brain.horn = false, false, false
	workspace:SetAttribute("Horn", 0)
	ready()
	local list: { Brain.Infected } = {}
	for _, w in Brain.all do
		w.roused = nil
		if w.called then
			Brain.release(w)
			if not w.dead then
				table.insert(list, w)
			end
		end
	end
	table.sort(list, function(a: Brain.Infected, b: Brain.Infected): boolean
		return (a.pos - Harbour.horn).Magnitude < (b.pos - Harbour.horn).Magnitude
	end)
	-- the most of them go back where they came from. There's always somebody wants to know what it was
	local n = if stood() and not Brain.swell then math.floor(Rules.callers(Pace.tide(math.max(0, Director.night() - 1)), #People.list) * math.min(1.5, Terms.k("many")) + 0.5) else 0
	local up = 0
	for _, w in list do
		if up < n and not w.dead and not w.k.apart and ((w.pos - Land.POINT) * FLAT).Magnitude < 130 then
			up += 1
			w.siege, w.leave, w.home, w.drift = false, false, w.pos, Harbour.horn
			Brain.hear(w, "voice", Harbour.horn, 14, nil)
		elseif not w.k.apart then
			Director.enough(w)
		end
	end
	Recorder.note(nil, "horn", string.format("stopped: %d down at the water, %d gone up to look", #list, up))
end

-- (for the test panel)
function Horn.stop(): boolean
	if not Horn.going then
		return false
	end
	finish()
	return true
end

-- There's always one more can of it somewhere, for whoever goes to look: but not two in a day
local function stock()
	if Director.day == stocked or Director.hour < 6 then
		return
	end
	stocked = Director.day
	local s, lying = World.spares[Rules.FUEL], false
	for _, x in (workspace :: any).World.Items:GetChildren() do
		if x:GetAttribute("Item") == Rules.FUEL then
			lying = true
		end
	end
	if s and not lying and People.clear(s.at.Position) > 40 then
		World.spare(Rules.FUEL)
	end
end

function Horn.step(dt: number)
	tick += dt
	if tick < 0.25 then
		return
	end
	tick = 0
	if Director.began == 0 then
		return
	end
	if not Horn.going then
		ready()
		stock()
		return
	end
	local now = os.clock()
	local t = now - began
	if t >= Rules.LONG then
		finish()
		return
	end
	local n = Rules.blast(t)
	if n > gone then
		gone = n
		if Noise.also then
			(Noise.also :: any)(Harbour.horn, 126, nil)
		end
	end
	if n == 0 then
		return -- it's only the engine, so far
	end
	Brain.horn = true
	-- whoever's about, and whoever turns up
	for _, w in Brain.all do
		if Brain.heeds(w) then
			w.called, w.siege = spot(w), false
		end
	end
	-- (and it's not where it was a minute ago. They go after it)
	if now > turn then
		turn = now + 6
		for _, w in Brain.all do
			local c = w.called
			if c and c.on and not c.way and not w.target and not w.dead and Footing.deep(w.pos, w.pos.Y) < 0.5 then
				c.to = spot(w).to
			end
		end
	end
	if more > 0 and now > due and t < Rules.LONG - 24 and Brain.count < ROOM and #People.list > 0 and not Director.calm and witness() then
		due = now + rng:NextNumber(0.9, 2.6)
		if another() then
			more -= 1
		end
	end
end

return Horn
