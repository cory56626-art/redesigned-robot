--!strict
-- Goats. Some of them were the Harlans' and the rest were anybody's, and nobody's let them in at night for weeks. They get
-- by. They're the only thing left out there that isn't after you, and they've better ears than you have: when every head
-- in the field comes up at once, and stays up, look where they're looking.
--   What walks about out there now doesn't smell of anything a goat was ever taught to run from. They'll let a slow one
-- come right up to them. And one that's been bitten is only sorry for itself, to begin with. Then it starts to come up
-- through its back. Most of them only die of that.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local County = require(Shared.County)
local Goat = require(Shared.Goat)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Wendigos = require(script.Parent.Wendigos)

-- A few of them that keep together. (That really is what it's called)
export type Trip = {
	id: number, goats: { One }, many: number, -- how many there ought to be
	home: Vector3, at: Vector3, mid: Vector3, till: number, -- where they belong; where they've got to, till when; and the middle of them
	ran: number, used: number, -- when something last put them up; and how used to you they are, 0 to a half
}
export type One = {
	w: Brain.Infected, trip: Trip, plan: string, t: number, secs: number, -- what it's about; for how long so far, and for how long it means to be
	at: Vector3?, tree: Vector3?, -- where whatever it's minding is; and what it's got its feet up on
	repath: number, looks: number, called: number, hp: number, quick: number, -- quick: how fast this one can go
	wait: number, froze: number, -- till when it hasn't taken it in yet; and till when it can't move for looking at it
	faints: boolean, fainted: number,
	by: Brain.Infected?, bit: number?, lasts: number, turns: boolean, -- what's got hold of it; when it was bitten; how long that'll take; and whether that's the end of it
}
type Chase = { goat: One, t: number, repath: number, near: number, rush: boolean } -- near: how close it'll get before it runs at it

local Goats = {
	all = {} :: { [number]: One }, trips = {} :: { Trip },
	next = 0, -- not another one bitten till then
	sure = nil :: boolean?, -- (for trying things out) what becomes of the next one that is
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local COATS = { "goat_ash", "goat_rust", "goat_half" }
local FIELDS: { { at: Vector3, many: number } } = {
	{ at = Vector3.new(-38, 0, 38), many = 4 }, -- the Harlans' yard, or as near as they'll come to it
	{ at = Vector3.new(-60, 0, 262), many = 4 }, -- this side of the creek, off the forest road
	{ at = Vector3.new(342, 0, 236), many = 3 }, -- the rough grass behind the boat shed
}
local HUNGRY: { [string]: number } = { fresh = 1, resident = 1, crusted = 0.5 } -- who'd stoop to it
local LOUD: { [string]: number } = { hammer = 1, bash = 1.1, glass = 1.3, door = 0.9, step = 1, swing = 0.7, breath = 0.6, cough = 1.2, gasp = 1.1, voice = 1.3, hit = 1.1, gun = 2.5, bell = 0.3, splash = 0.7 }
local OURS: { [string]: boolean } = { goat = true, gull = true, bell = true }
local GRAB = 3.4 -- how near something has to get to have hold of one
local GOING = 4.4 -- how long it lies there kicking, once it's stone enough
local rng = Random.new()
local clock, tick = 0, 0
local put = false
local serial = 0

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 0.05 then f.Unit else or_
end

local function set(g: One, plan: string, secs: number?)
	g.plan, g.t, g.secs = plan, 0, secs or 0
end

local function say(g: One, what: string, level: number)
	Net.Tell:FireAllClients("voice", g.w.id, what)
	Noise.emit(g.w.pos + UP * 3, level, 0.05, nil, "goat")
	g.called = clock + rng:NextNumber(16, 50)
end

local function loose(w: Brain.Infected)
	w.passing = false
	w.way, w.legs, w.leg, w.target = nil, {}, 1, nil
end

-- Stood there, with its head whichever way that goes
local function stand(g: One, mood: string, look: Vector3?)
	local w = g.w
	if w.state ~= "curious" then
		loose(w)
	end
	Brain.become(w, "curious", mood)
	w.look_, w.burst = look, w.t + 9
end

-- Anywhere it would put its feet
local function fit(x: number, z: number, side: number): Vector3?
	local p = Vector3.new(x, 0, z)
	if Land.outside(x, z) > 0 or Nav.close(x, z, 2.2) or Nav.side(p) ~= side then
		return nil
	end
	local y = Land.height(x, z)
	p = Vector3.new(x, y, z)
	if y > 40 or Nav.cell(p) ~= 0 or Footing.deep(p, y) > 0.3 then
		return nil
	end
	return p
end

local function near(at: Vector3, least: number, most: number): Vector3?
	local side = Nav.side(at)
	for _ = 1, 8 do
		local a, r = rng:NextNumber(0, 6.283), rng:NextNumber(least, most)
		local p = fit(at.X + math.cos(a) * r, at.Z + math.sin(a) * r, side)
		if p then
			return p
		end
	end
	return nil
end

local function go(g: One, to: Vector3)
	g.repath = 0
	Brain.go(g.w, to)
end

-- Being frightened --------------------------------------------------------------------------------------------------------------

-- Which way they'd all go, from there. Not back past it, not through anybody else, and home if it's all the same
local function away(t: Trip, from: Vector3): Vector3
	local out = unit(t.mid - from, Vector3.new(math.cos(clock), 0, math.sin(clock)))
	local a0, side = math.atan2(out.X, out.Z), Nav.side(t.mid)
	local best, score = t.mid + out * 40, -1e9
	for _ = 1, 16 do
		local a, r = a0 + rng:NextNumber(-1.35, 1.35), rng:NextNumber(42, 82)
		local p = fit(t.mid.X + math.sin(a) * r, t.mid.Z + math.cos(a) * r, side)
		if p then
			local s = flat(p, from) - 0.4 * flat(p, t.home) + rng:NextNumber(0, 14)
			for _, q in People.list do
				s -= if q.alive then 1.3 * math.max(0, 48 - flat(p, q.pos)) else 0
			end
			for _, o in Brain.all do
				s -= if o.dead or o.k.tame or o.state == "still" then 0 else math.max(0, (if o.kind == "wendigo" then 150 else 30) - flat(p, o.pos))
			end
			if s > score then
				best, score = p, s
			end
		end
	end
	return best
end

-- Over it goes, with all four legs out straight. It's perfectly all right
local function faint(g: One)
	local w = g.w
	loose(w)
	w.state, w.mood, w.t, w.shock = "down", "idle", 0, 0
	w.burst = rng:NextNumber(5, 8.5)
	g.fainted = clock
	Net.Tell:FireAllClients("faint", w.id, false)
	Noise.emit(w.pos, 48, 0.4, nil, "goat")
	Recorder.note(nil, "goat", "one's fainted")
	set(g, "up", 0.75)
end

local BUSY: { [string]: boolean } = { held = true, going = true, up = true }

-- That's it, they're off. from: what they're going away from; first: whoever saw it
local function scatter(t: Trip, from: Vector3, first: One?)
	if clock - t.ran < 1.5 then
		return
	end
	t.ran, t.used = clock, math.max(0, t.used - 0.1)
	t.at, t.till = away(t, from), clock + rng:NextNumber(30, 70)
	local n = 0
	for _, g in t.goats do
		local w = g.w
		if BUSY[g.plan] or w.limp > 0.55 or w.state == "down" or w.state == "rise" then
			continue
		elseif g.faints and not g.bit and clock - g.fainted > 70 and flat(from, w.pos) < 38 and rng:NextNumber() < 0.8 then
			faint(g)
			continue
		end
		n += 1
		g.wait = math.max(g.froze, clock + (if first then math.min(0.45, 0.016 * flat(w.pos, first.w.pos)) else 0) + rng:NextNumber(0, 0.16))
		g.at, g.tree, g.repath = from, nil, 9
		set(g, "bolt", rng:NextNumber(4.4, 6.6))
	end
	if first and not BUSY[first.plan] then
		say(first, "Alarm", 70)
	end
	Recorder.note(nil, "goat", string.format("%d of them put up, at %.0f,%.0f", n, t.mid.X, t.mid.Z))
end

-- What there is about. 0: nothing. 1: something worth a look. 2: something it would sooner wasn't standing quite so close.
-- 3: something to run from. And where that is
local function about(g: One): (number, Vector3?)
	local w, t = g.w, g.trip
	local worst: number, at: Vector3? = 0, nil
	local eye = w.pos + UP * 3
	for _, p in People.list do
		if p.alive and not p.ghost and p.cell == 0 and math.abs(p.pos.Y - w.pos.Y) < 12 then
			local d, v = flat(p.pos, w.pos), (p.vel * FLAT).Magnitude * (if p.crouch then 0.7 else 1)
			local close = (if v < 0.5 then 4.2 elseif v < 5 then 8 elseif v < 9 then 13 elseif v < 13 then 18 else 25) * (1 - t.used)
			if d < close * 1.9 + 6 + (if p.light and Brain.dark > 0.4 then 18 else 0) and (d < 6 or Brain.clear(eye, p.eye)) then
				local how = if d < close then 3 else 1
				if how > worst then
					worst, at = how, p.pos
				end
			end
		end
	end
	for _, o in Brain.all do
		if o == w or o.dead or o.cell ~= 0 or o.state == "still" or o.state == "root" then
			continue
		end
		local d = flat(o.pos, w.pos)
		local how = 0
		if o.k.tame then
			-- one of their own; but not any more, and they know it
			how = if o.limp > 0 and d < 8 then 2 else 0
		elseif o.kind == "wendigo" then
			how = if d < 100 then 3 elseif d < 180 then 1 else 0
		elseif d < 42 then
			local v = o.real.Magnitude
			how = if v > 7 and (d < 12 or (d < 25 and o.real.Unit:Dot(unit(w.pos - o.pos, UP)) > 0.7)) then 3 elseif d < 5.4 then 2 elseif v > 7 or d < 13 then 1 else 0
		end
		if how > worst then
			worst, at = how, o.pos
		end
	end
	return worst, at
end

local CALM: { [string]: boolean } = { graze = true, still = true, amble = true, browse = true, rear = true, alert = true }

local function mindful(g: One)
	if not CALM[g.plan] or g.bit then
		return
	end
	local how, at = about(g)
	if how == 0 or not at then
		return
	elseif how == 3 and clock >= g.froze then
		scatter(g.trip, at, g)
	elseif how == 2 then
		-- out of its way, but no more than that
		local w = g.w
		local d = unit(w.pos - at, w.face)
		local p = fit(w.pos.X + d.X * 9 + rng:NextNumber(-3, 3), w.pos.Z + d.Z * 9 + rng:NextNumber(-3, 3), Nav.side(w.pos))
		if p and g.plan ~= "amble" then
			set(g, "amble", 4)
			go(g, p)
		end
	elseif g.plan == "alert" then
		g.at, g.secs = at, math.min(9, math.max(g.secs, g.t + 0.9))
	elseif rng:NextNumber() < 0.3 then
		g.at = at
		set(g, "alert", rng:NextNumber(1.6, 3.4))
	end
end

-- And what there is to be heard. There's one pair of ears does for the lot of them
local function hear(t: Trip, what: string, from: Vector3, strength: number)
	if OURS[what] then
		return
	end
	local pull, d = strength * (LOUD[what] or 1), flat(from, t.mid)
	if pull > 30 and (what ~= "gun" or d < 250) or (pull > 16 and d < 42) then -- (a gun three fields off's only a gun)
		scatter(t, from, t.goats[1])
	elseif pull > 4 then
		for _, g in t.goats do
			if CALM[g.plan] and g.plan ~= "alert" and not g.bit and rng:NextNumber() < 0.8 then
				g.at = from
				set(g, "alert", rng:NextNumber(1.8, 4))
			end
		end
	end
end

-- What it's doing ---------------------------------------------------------------------------------------------------------------

local PLANS: { [string]: (g: One, dt: number) -> () } = {}

-- Nothing's the matter
-- Is that about? They'd know, before anybody
local function dreads(g: One): Vector3?
	local at = Brain.dread
	return if at and flat(at, g.w.pos) < 240 then at else nil
end

local function calm(g: One)
	if dreads(g) then
		set(g, "still", rng:NextNumber(3, 8))
		return
	end
	local w, t = g.w, g.trip
	if g.bit then
		set(g, "sick", 0)
		return
	end
	local far, late = flat(w.pos, t.at), Brain.dark > 0.6
	local least = if late then 8 else 15 -- they stand closer together after dark
	if far > least then
		local p = near(t.at, 0, least * 0.8)
		if p then
			set(g, "amble", 4 + far / 2.4)
			go(g, p)
			return
		end
	end
	local x = rng:NextNumber()
	if x < 0.13 then
		-- something up in that tree
		local tree = Footing.trunk(w.pos, 24, 0.35)
		if tree and not Nav.close(tree.X, tree.Z, 4) then
			local c = Vector3.new(tree.X, 0, tree.Z)
			local p = c + unit(w.pos - c, w.face) * (tree.Y + Goat.REACH)
			local at = fit(p.X, p.Z, Nav.side(w.pos))
			if at and math.abs(at.Y - Land.height(c.X, c.Z)) < 0.9 then
				g.tree = tree
				set(g, "browse", 14)
				go(g, at)
				return
			end
		end
	elseif x < 0.36 then
		local p = near(w.pos, 3, 9)
		if p then
			set(g, "amble", 8)
			go(g, p)
			return
		end
	end
	if rng:NextNumber() < (if late then 0.6 else 0.22) then
		set(g, "still", rng:NextNumber(3, 8))
	else
		set(g, "graze", rng:NextNumber(5, 14))
	end
end

PLANS.graze = function(g: One, _dt: number)
	stand(g, "work", nil)
	if g.t > g.secs or (g.t > 1.5 and dreads(g)) then
		calm(g)
	end
end

PLANS.still = function(g: One, _dt: number)
	local dread = dreads(g)
	if dread then
		-- not a sound out of any of them. They only stand there, all looking the same way
		stand(g, "froze", dread + UP * 8)
		g.called = clock + rng:NextNumber(9, 40)
		return
	end
	stand(g, "idle", nil)
	if clock > g.called then
		say(g, "Idle", 56)
	end
	if g.t > g.secs then
		calm(g)
	end
end

PLANS.amble = function(g: One, _dt: number)
	local w = g.w
	Brain.become(w, "stalk", "idle")
	w.look_, w.pace = nil, 2.7 + 1.1 * ((w.seed % 10) / 10)
	if not w.target or g.t > g.secs then
		calm(g)
	end
end

PLANS.browse = function(g: One, _dt: number)
	local w = g.w
	Brain.become(w, "stalk", "idle")
	w.look_, w.pace = nil, 3
	if not g.tree or g.t > g.secs then
		calm(g)
	elseif not w.target then
		set(g, "rear", rng:NextNumber(4, 9))
	end
end

-- Up on its hind legs, for what the rest of them can't reach. From a long way off, in a bad light, it isn't a goat you'd
-- take that for
PLANS.rear = function(g: One, dt: number)
	local w, tree = g.w, g.tree
	if not tree or g.t > g.secs then
		g.tree = nil
		set(g, "still", rng:NextNumber(1.5, 3))
		return
	end
	local c = Vector3.new(tree.X, w.pos.Y, tree.Z)
	local at = c + unit(w.pos - c, -w.face) * (tree.Y + Goat.REACH)
	stand(g, if g.t > 0.6 then "rear" else "idle", c + UP * 5)
	w.pos += (at - w.pos) * FLAT * math.min(1, dt * 5)
end

PLANS.alert = function(g: One, _dt: number)
	stand(g, "curious", if g.at then (g.at :: Vector3) + UP * 3 else nil)
	if g.t > g.secs then
		g.at = nil
		calm(g)
	end
end

PLANS.bolt = function(g: One, _dt: number)
	local w = g.w
	if clock < g.wait then
		stand(g, "curious", if g.at then (g.at :: Vector3) + UP * 3 else nil)
		g.t = 0
		return
	end
	Brain.become(w, "stalk", "hunt")
	w.look_ = nil
	if g.repath > 8 then
		go(g, near(g.trip.at, 1, 9) or g.trip.at)
	end
	local leg = w.legs[w.leg]
	local bend = if leg and w.vel.Magnitude > 5 then math.clamp(w.vel.Unit:Dot(unit(leg.at - w.pos, w.face)) * 1.15, 0, 1) else 1
	w.pace = g.quick * (0.45 + 0.55 * bend)
	if g.t > g.secs or (g.t > 0.7 and not w.target) then
		set(g, "blown", rng:NextNumber(0.8, 1.9))
		if not w.target then
			local p = fit(w.pos.X + w.face.X * 14, w.pos.Z + w.face.Z * 14, Nav.side(w.pos))
			if p then
				go(g, p)
			end
		end
	end
end

-- Slower, and then round to see if it's still there
PLANS.blown = function(g: One, _dt: number)
	local w = g.w
	Brain.become(w, "stalk", "idle")
	w.look_, w.pace = nil, 8.4
	if g.t > g.secs or not w.target then
		if g.bit then
			calm(g)
		else
			set(g, "alert", rng:NextNumber(1.6, 3.6))
		end
	end
end

-- On its feet again, and working out what that was
PLANS.up = function(g: One, _dt: number)
	stand(g, "idle", nil)
	if g.t > g.secs then
		local how, at = about(g)
		if how == 3 and at then
			g.at, g.wait, g.repath = at, 0, 9
			set(g, "bolt", rng:NextNumber(3, 5))
		else
			calm(g)
		end
	end
end

-- Bitten ------------------------------------------------------------------------------------------------------------------------

-- It only ever happens in the dark; and not every night, or you'd be ready for it. Which nights, nobody knows till they're
-- on them. The more there have been the likelier it is, and it's likelier again if there wasn't one last night.
--   `one`: it's one of those. `had`: and it's been. `dry`: how many there have been since the last
local night = { n = -1, one = false, had = false, dry = 0 }
Goats.tonight = night
local DARK = 0.6

local function nightfall()
	if Brain.dark < DARK or night.n == Director.night() then
		return
	end
	night.dry = if night.had then 0 else night.dry + 1
	night.n, night.had = Director.night(), false
	night.one = rng:NextNumber() < math.min(0.95, 0.4 + 0.1 * (math.min(night.n, 4) - 1) + 0.3 * (night.dry - 1))
	if night.one then
		-- so that it isn't left to chance whether anything gets to a goat in time
		Goats.next = math.min(Goats.next, clock + rng:NextNumber(20, 90))
	end
	Recorder.note(nil, "goat", if night.one then "it's one of those nights" else "nothing doing tonight")
end

local function odds(): number
	if not Wendigos.canRise() or Brain.dark < DARK or not night.one or night.had then
		return 0
	end
	return 0.8
end

local function bite(g: One)
	local w, by = g.w, g.by
	g.bit, g.lasts = clock, rng:NextNumber(22, 36)
	g.turns = if Goats.sure ~= nil then Goats.sure else rng:NextNumber() < odds()
	Goats.sure, Goats.next = nil, clock + (if night.one and not night.had and not g.turns then rng:NextNumber(35, 80) else rng:NextNumber(70, 150))
	w.limp = 0.02
	local push = if by then unit(w.pos - by.pos, w.face) * 6 else Vector3.new(0, 0.1, 0)
	Net.Tell:FireAllClients("struck", w.id, "chest", push, 0.7, "hurt", true, nil)
	say(g, "Hurt", 82)
	g.called = clock + 3
	Recorder.note(nil, "goat", string.format("bitten%s at %.0f,%.0f: %s", if by then " by a " .. by.kind else "", w.pos.X, w.pos.Z, if g.turns then "it won't stay a goat" else "it'll only die"))
end

local function die(g: One, push: Vector3, power: number)
	Brain.struck(g.w, "belly", 1e5, Vector3.zero, 0, nil)
	Net.Tell:FireAllClients("struck", g.w.id, "belly", push, power, "dead", false, nil)
end

-- It's got loose, or whatever had it has let go
local function free(g: One)
	local w, by = g.w, g.by
	g.by = nil
	local from = if by then by.pos else w.pos - w.face * 3
	if by and not by.dead then
		by.game = nil
		if by.state == "hold" then
			-- both back feet, wherever they land
			local d = unit(by.pos - w.pos, -w.face)
			local fate = Brain.shoved(by, d, 0.65, 0.3, nil)
			Net.Tell:FireAllClients("shoved", by.id, d * 12, fate, nil)
		end
	end
	Brain.become(w, "stalk", "hunt")
	if g.bit and not g.turns and rng:NextNumber() < 0.2 then
		die(g, UP * 2, 0.5) -- there wasn't enough left of it to get up
		return
	end
	local t = g.trip
	t.at = if clock - t.ran > 4 then away(t, from) else t.at
	g.at, g.wait, g.froze, g.repath = from, 0, 0, 9
	set(g, "bolt", rng:NextNumber(4, 6))
end

PLANS.held = function(g: One, dt: number)
	local w, by = g.w, g.by
	if not by or by.dead or by.state ~= "hold" then
		free(g)
		return
	end
	Brain.become(w, "hold", "clutch")
	-- in at the side of its neck, with a hand in the wool
	local at = w.pos + w.face * 0.85 + UP:Cross(w.face) * 1.95
	by.pos += (at - by.pos) * FLAT * math.min(1, dt * 9)
	by.face = unit(w.pos + w.face * 0.6 - by.pos, by.face)
	by.look_ = w.pos + w.face * 0.8 + UP * 2.2
	if not g.bit then
		if g.t > 0.4 then
			bite(g)
			Net.Tell:FireAllClients("wind", by.id, 0.5)
		end
	elseif g.t > g.secs then
		free(g)
	end
end

-- Off by itself, shaking. The others won't have it near them
PLANS.sick = function(g: One, _dt: number)
	local w = g.w
	if w.target and g.t < g.secs then
		Brain.become(w, "stalk", "loom")
		w.look_, w.pace = nil, 3 * (1 - 0.6 * w.limp)
	else
		stand(g, "loom", nil)
		if g.t > g.secs then
			set(g, "sick", rng:NextNumber(2.5, 5.5))
			local p = if w.limp < 0.8 and rng:NextNumber() < 0.75 then near(w.pos, 4, 11) else nil
			if p then
				go(g, p)
			end
		end
	end
	if clock > g.called then
		say(g, "Sick", 62)
		g.called = clock + rng:NextNumber(3, 6.5)
	end
end

PLANS.going = function(_g: One, _dt: number) end

-- That's all of it stone that's going to be, and down it goes
local function collapse(g: One)
	local w = g.w
	loose(w)
	w.state, w.mood, w.t, w.shock, w.burst = "down", "loom", 0, 0, 99
	Net.Tell:FireAllClients("faint", w.id, true)
	say(g, "Sick", 66)
	Noise.emit(w.pos, 58, 0.6, nil, "hit")
	set(g, "going", GOING * rng:NextNumber(0.85, 1.15))
end

local function finish(g: One)
	local at, face = g.w.pos, g.w.face
	if g.turns and not Wendigos.canRise() then
		g.turns = false -- (one of the others got there first)
	end
	die(g, if g.turns then UP * 8 else Vector3.new(0, 0.1, 0), if g.turns then 1 else 0.1)
	if g.turns then
		night.had = true
		Wendigos.raise(at, -face)
	else
		Recorder.note(nil, "goat", "died of it")
	end
end

-- What it looks like to whatever's hungry ----------------------------------------------------------------------------------------

local function leave(w: Brain.Infected)
	w.game = nil
	if w.state == "stalk" or w.state == "hold" then
		loose(w)
		Brain.become(w, "curious", "curious")
		w.t, w.burst, w.home = 0, rng:NextNumber(1, 2.4), w.pos
	end
end

local function seize(w: Brain.Infected, g: One)
	local q = g.w
	g.by = w
	loose(w)
	loose(q)
	w.vel, q.vel = Vector3.zero, Vector3.zero
	Brain.become(w, "hold", "attack")
	Brain.become(q, "hold", "clutch")
	Net.Tell:FireAllClients("wind", w.id, 0.36)
	set(g, "held", rng:NextNumber(1.3, 1.9))
	say(g, "Hurt", 80)
	Recorder.note(nil, "goat", string.format("a %s has one, at %.0f,%.0f", w.kind, q.pos.X, q.pos.Z))
	scatter(g.trip, w.pos, nil)
end

-- One of them's after a goat. True if that's all there is for it to think about
local function chase(w: Brain.Infected, dt: number): boolean
	local c = w.game :: Chase
	local g = c.goat
	local q = g.w
	c.t += dt
	c.repath += dt
	if w.state == "hold" then
		if g.by == w then
			return true
		end
		leave(w)
		return false
	end
	local d = flat(q.pos, w.pos)
	if q.dead or g.bit or g.by or Goats.all[q.id] ~= g or w.prey or w.siege or w.leave or w.shift or w.light or w.cell ~= 0 or (w.state ~= "stalk" and c.t > 0.3) or c.t > 18 or d > 60 then
		leave(w)
		return false
	end
	Brain.become(w, "stalk", if c.rush then "hunt" else "curious")
	w.look_ = q.pos + UP * 2.2
	if not c.rush and (d < c.near or g.plan == "bolt") then
		c.rush, c.repath = true, 9
		Net.Tell:FireAllClients("voice", w.id, "Alert")
		-- and about half the time it only stands there and looks at it coming
		g.froze = clock + (if rng:NextNumber() < 0.5 then 1.7 else rng:NextNumber(0, 0.3))
	end
	w.pace = if c.rush then w.k.run else w.k.walk
	if d < GRAB and math.abs(q.pos.Y - w.pos.Y) < 2.5 and (CALM[g.plan] or g.plan == "bolt" or g.plan == "up" or q.state == "down") then
		if q.state == "down" then
			q.burst = 0 -- that's woken it up
			g.fainted = clock
		else
			seize(w, g)
		end
	elseif c.repath > (if d < 14 then 0.2 else 0.5) then
		c.repath = 0
		Brain.go(w, q.pos)
	end
	return true
end

-- Has any of them noticed there's a goat?
local function hunger()
	if clock < Goats.next or (Director.day == 1 and Director.hour > 16.9 and Director.hour < 18) then
		return -- (the first hour of all, nobody wants to see that)
	end
	for _, w in Brain.all do
		local keen = HUNGRY[w.kind]
		if not keen or w.dead or w.game or w.prey or w.siege or w.leave or w.shift or w.light or w.post or w.fall or w.cell ~= 0 or w.wet > 1 or w.sure > 0.3 or not (w.state == "wander" or w.state == "curious") then
			continue
		end
		local best: One?, far = nil, if night.one and not night.had then 70 else 44
		for _, g in Goats.all do
			local d = flat(g.w.pos, w.pos)
			if d < far and not g.bit and not g.by and math.abs(g.w.pos.Y - w.pos.Y) < 8 then
				best, far = g, d
			end
		end
		if best and rng:NextNumber() < 0.24 * keen and Brain.clear(w.pos + UP * 5, best.w.pos + UP * 2.4) then
			w.game = { goat = best, t = 0, repath = 9, near = rng:NextNumber(9, 17), rush = false } :: Chase
			Recorder.note(nil, "goat", string.format("a %s is after one, from %.0f", w.kind, far))
			return
		end
	end
end

local function mind(w: Brain.Infected, dt: number)
	local g = Goats.all[w.id]
	if not g then
		return
	end
	g.repath += dt
	if w.hp < g.hp then
		-- somebody's hit it
		g.hp = w.hp
		local by = if w.prey then People.all[w.prey] else nil
		g.trip.used = 0
		if g.plan ~= "held" then
			local from = if by then by.pos else w.pos - w.face * 4
			scatter(g.trip, from, nil)
			if g.plan ~= "bolt" and not BUSY[g.plan] and w.limp < 0.55 then
				g.at, g.wait, g.repath = from, 0, 9
				set(g, "bolt", rng:NextNumber(4, 6))
			end
		end
	end
	w.prey, w.sure = nil, 0
	g.looks -= dt
	if g.looks <= 0 then
		g.looks = rng:NextNumber(0.16, 0.26)
		mindful(g)
	end
	PLANS[g.plan](g, dt)
end

-- Coming and going --------------------------------------------------------------------------------------------------------------

local function add(t: Trip, at: Vector3, coat: string?): One
	local w = Brain.spawn("goat", coat or COATS[rng:NextInteger(1, #COATS)], at, nil, "curious")
	local lone = true
	for _, o in t.goats do
		lone = lone and not o.faints
	end
	local g: One = {
		w = w, trip = t, plan = "graze", t = 0, secs = rng:NextNumber(1, 9), at = nil, tree = nil, repath = 0, looks = rng:NextNumber(0, 0.3), called = clock + rng:NextNumber(4, 40), hp = w.hp,
		quick = rng:NextNumber(18.6, 20.6), wait = 0, froze = 0, faints = lone and #t.goats > 0, fainted = -99, by = nil, bit = nil, lasts = 30, turns = false,
	}
	table.insert(t.goats, g)
	Goats.all[w.id] = g
	return g
end

-- A few of them, there
function Goats.put(at: Vector3, many: number, coat: string?): Trip
	serial += 1
	local home = Vector3.new(at.X, Land.height(at.X, at.Z), at.Z)
	local t: Trip = { id = serial, goats = {}, many = many, home = home, at = home, mid = home, till = clock + rng:NextNumber(20, 60), ran = -99, used = 0 }
	table.insert(Goats.trips, t)
	for i = 1, many do
		local a = i / many * 6.283 + rng:NextNumber(-0.4, 0.4)
		local r = if many == 1 then 0 else rng:NextNumber(4, 10)
		add(t, fit(home.X + math.cos(a) * r, home.Z + math.sin(a) * r, Nav.side(home)) or home, coat)
	end
	Noise.ears["trip" .. t.id] = {
		pos = home + UP * 3.4, house = 0, floor = 2, feel = nil,
		hear = function(what: string, from: Vector3, strength: number)
			hear(t, what, from, strength)
		end,
	}
	return t
end

-- (for trying things out) As if something had just had its teeth in that one
function Goats.bitten(g: One, turns: boolean?)
	if not g.bit and not g.w.dead then
		Goats.sure = turns
		bite(g)
		if not BUSY[g.plan] then
			set(g, "sick", 0)
		end
	end
end

-- The nearest there is
function Goats.nearest(at: Vector3): (One?, number)
	local best: One?, far = nil, 1e9
	for _, g in Goats.all do
		local d = flat(g.w.pos, at)
		if d < far and not g.w.dead then
			best, far = g, d
		end
	end
	return best, far
end

-- Can anybody see that?
local function seen(at: Vector3): boolean
	for _, p in People.list do
		local d = (p.pos - at).Magnitude
		if p.alive and (d < 50 or (d < 170 and Brain.clear(at + UP * 3, p.eye))) then
			return true
		end
	end
	return false
end

local carcasses: { { part: BasePart, at: number } } = {}

local function dropCarcass(g: One)
	local world = workspace:FindFirstChild("World")
	local items = (world and world:FindFirstChild("Items")) or workspace
	local p = Instance.new("Part")
	p.Name = "Carcass"
	p.Size = Vector3.new(2.6, 1.5, 2.6)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.CFrame = CFrame.new(g.w.pos + UP * 0.8)
	p:SetAttribute("Use", "butcher")
	p:SetAttribute("Cuts", rng:NextInteger(2, 3))
	p:SetAttribute("Tainted", g.bit ~= nil)
	CollectionService:AddTag(p, "Use")
	p.Parent = items
	table.insert(carcasses, { part = p, at = clock })
end

-- Cut meat off a dead goat. Bitten ones are spoiled straight through
function Goats.butcher(p: People.Person, part: BasePart): boolean
	if not p.alive or p.down or not part.Parent or part:GetAttribute("Use") ~= "butcher" or part:GetAttribute("Searched") then
		return false
	end
	if (p.pos - part.Position).Magnitude > 11 then
		return false
	end
	if part:GetAttribute("Tainted") == true then
		part:SetAttribute("Searched", true)
		part:Destroy()
		Net.Tell:FireClient(p.player, "note", "Bitten. Spoiled right through.")
		return false
	end
	-- the hide comes off it first, the once
	local got = {}
	if not part:GetAttribute("Skinned") and People.give(p, "hide", 1) > 0 then
		part:SetAttribute("Skinned", true)
		table.insert(got, { name = "hide", count = 1 })
	end
	local cuts = math.max(1, (part:GetAttribute("Cuts") or 2) :: number)
	if p.sk.skin > 0 and not part:GetAttribute("Trimmed") then
		part:SetAttribute("Trimmed", true)
		cuts += p.sk.skin
		part:SetAttribute("Cuts", cuts)
	end
	local most = Items.limit("meat",p.counts)
	if (p.counts.meat or 0) >= most then
		Net.Tell:FireClient(p.player, "full", "meat")
		return false
	end
	local gave = People.give(p, "meat", cuts)
	if gave < cuts then
		part:SetAttribute("Cuts", cuts-gave)
	else
		part:SetAttribute("Searched", true)
		part:Destroy()
	end
	Noise.emit(part.Position, 44, 0.15, p.player, "hit")
	table.insert(got, 1, { name = "meat", count = gave })
	Net.Tell:FireClient(p.player, "loot", got)
	People.learn(p, "woods", 8)
	Recorder.note(p.player, "butcher", string.format("%d raw meat", gave))
	return true
end

function Goats.start()
	Brain.minds.goat = mind
	-- (what a blow does to its legs is nothing to do with what's the matter with it)
	Brain.blows.goat = function(_w: Brain.Infected, _where: string, damage: number, impact: number): (number, number, string?)
		return damage, impact, nil
	end
	Brain.chase = chase;
	(Director.dawn :: BindableEvent).Event:Connect(function()
		-- there are always more, out in the trees; and by the morning a few of those have come down
		for _, t in Goats.trips do
			for _ = #t.goats + 1, t.many do
				local at = near(t.home, 0, 14)
				if at and not seen(at) then
					add(t, at)
				end
			end
		end
	end);
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, where: string, by: Player?)
		local g = Goats.all[id]
		if g then
			Goats.all[id] = nil
			local i = table.find(g.trip.goats, g)
			if i then
				table.remove(g.trip.goats, i)
			end
			if g.by then
				g.by.game = nil
			end
			dropCarcass(g)
			if by then
				Recorder.note(by, "goat", if g.bit then string.format("put one down, bitten %.0f s before%s", clock - g.bit, if g.turns then ": it would have turned" else "") else "killed one, by the " .. where)
				if not g.bit then
					scatter(g.trip, g.w.pos, g.trip.goats[1])
				end
			end
		end
	end)
end

function Goats.step(dt: number)
	if Brain.still then
		return -- (the test panel's stopped them, and that goes for what's the matter with them)
	end
	clock += dt
	for i = #carcasses, 1, -1 do
		local c = carcasses[i]
		if not c.part.Parent or clock - c.at > 180 then
			if c.part.Parent then
				c.part:Destroy()
			end
			table.remove(carcasses, i)
		end
	end
	if not put and Director.began ~= 0 and not Director.calm and County.land() == "coast" then
		put = true
		for _, f in FIELDS do
			Goats.put(f.at, f.many)
		end
	end
	for id, g in Goats.all do
		local w = g.w
		if Brain.all[id] ~= w then
			Goats.all[id] = nil -- (somebody's cleared them away)
			local i = table.find(g.trip.goats, g)
			if i then
				table.remove(g.trip.goats, i)
			end
			continue
		end
		g.t += dt
		if not g.bit then
			w.limp = 0
			continue
		end
		local gone = (clock - g.bit) / g.lasts
		w.limp = math.clamp((gone - 0.1) / 0.9, 0.02, 1)
		if g.plan == "going" then
			w.t, w.burst = 0, 99
			if g.t > g.secs then
				finish(g)
			end
		elseif gone >= 1 and g.plan ~= "held" then
			collapse(g)
		end
	end
	tick += dt
	if tick < 0.5 then
		return
	end
	local s = tick
	tick = 0
	for _, t in Goats.trips do
		local sum, n = Vector3.zero, 0
		for _, g in t.goats do
			if not g.bit then
				sum += g.w.pos
				n += 1
			end
		end
		t.mid = if n > 0 then sum / n else t.home
		local ear = Noise.ears["trip" .. t.id]
		if ear then
			ear.pos = t.mid + UP * 3.4
		end
		if n > 0 and clock - t.ran > 12 then
			local p = People.clear(t.mid)
			t.used = math.clamp(t.used + s * (if p < 45 then 0.005 else -0.001), 0, 0.5)
		end
		if clock > t.till then
			-- somewhere else to eat, and never very far from where they started
			t.till = clock + rng:NextNumber(35, 90)
			t.at = near(t.home, 0, 30) or t.home
		end
	end
	nightfall()
	hunger()
end

return Goats
