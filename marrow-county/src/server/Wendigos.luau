--!strict
-- Wendigos. It was a goat, and something bit it. Most of them only die of that. This is what gets up out of the ground
-- where one of them didn't: fourteen foot of it, and most of that's leg. There's next to nothing behind its eyes, and it
-- doesn't need there to be. It can hear you put your foot down from the far side of a wood, and it's there before you've
-- put down the other one; and a shut door's only a thing it has to hit first. But whatever it is that's grown through it
-- has all grown at the top. What it stands on is a goat's legs still, and they'll break. Break one, and it's down on its
-- hands with its head where you can get at it. Break both, and it'll never stand up again; which isn't the same as stopping.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

export type Hunter = {
	w: Brain.Infected, plan: string, t: number, secs: number, -- what it's about; for how long so far, and for how long it means to be
	left: { [string]: number }, broken: { [string]: boolean }, -- its legs: what each of them will still take, and which have gone
	prey: People.Person?, at: Vector3?, last: number, sees: boolean, -- who it's after, where it last had them, and when; and whether that's by eye
	sure: number, -- how sure it is there's anybody there at all, before it's after them
	home: Vector3, looks: number, -- where it goes about; and how many more places it'll try, once it's lost you
	repath: number, cried: number, called: number, off: boolean, -- off: it's getting light, and it's going
	stuck: number, -- how long it's been walking into something
	hp: number, born: number, fell: number, -- how many times it's been put down
}

local Wendigos = { all = {} :: { [number]: Hunter } }

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local OPEN, ROUND, LAME, CRAWL = 28, 15, 14.5, 8 -- how fast it comes: across country; indoors, where it has to fold itself up; on one good leg; and on none. (You can run at sixteen and a half, for a while)
local MOST = 31 -- and later on, when they're all of them quicker, it's no quicker than this
local LEG, AGAIN = 45, 28 -- what a leg of it will take; and what it'll take after that, once it's been broken
local FLOORED = 2.2 -- (what the main script makes of a blow to something that's down. A leg's no softer for lying on it)
-- what the rest of it's worth hitting. There's a hand's breadth of stone over most of that
local SOFT: { [string]: number } = { head = 0.5, chest = 0.3, belly = 0.36, armL = 0.3, armR = 0.3, legL = 0.6, legR = 0.6 }
-- and how much of a blow it feels, as far as being stopped by one goes. You could stand and hit it in the chest all night. It's
-- its legs that fold
local FEELS: { [string]: number } = { head = 0.5, chest = 0.25, belly = 0.25, armL = 0.25, armR = 0.25 }
local LOUD: { [string]: number } = { hammer = 1, bash = 1, glass = 1.2, door = 1, swing = 0.9, breath = 1.2, cough = 1.4, gasp = 1.4, voice = 1.4, knot = 1.3, gun = 1.6, bell = 0.4, radio = 0.8 }
local BORN, REAR = 3.9, 2.55 -- how long it takes to get up out of there; and how long it stands there screaming about it
local EAR = -10 -- how far under everything else there is to hear it can still pick you out, in decibels. A walk, from fifty studs; a run, from the next farm
local rng = Random.new()
local clock = 0

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 0.05 then f.Unit else or_
end

-- on their feet, and here long enough to have got their bearings
local function fair(p: People.Person): boolean
	return p.alive and not p.down and not p.ghost and People.all[p.player] == p and os.clock() - p.bornAt > 8
end

local function lame(g: Hunter): number
	return (if g.broken.legL then 1 else 0) + (if g.broken.legR then 1 else 0)
end

local function set(g: Hunter, plan: string, secs: number?)
	g.plan, g.t, g.secs = plan, 0, secs or 0
end

local function say(g: Hunter, what: string)
	Net.Tell:FireAllClients("voice", g.w.id, what)
end

-- Every way through a pass starts from the mouth of it, even for something that's well inside. At the speed this goes it
-- would be for ever turning back to it, so it doesn't turn round for anywhere it's already gone by, as long as there's no
-- building between it and wherever comes after
local function gone(w: Brain.Infected): boolean
	local a, b = w.legs[1], w.legs[2]
	if w.cell ~= 0 or not a or not b or a.way or b.way then
		return false
	end
	local back, on = (a.at - w.pos) * FLAT, (b.at - w.pos) * FLAT
	if back:Dot(w.vel) >= 0 or on:Dot(w.vel) <= 0 or back.Magnitude > 24 or on.Magnitude > flat(a.at, b.at) then
		return false
	end
	local n = math.ceil(on.Magnitude / 2)
	for i = 1, n do
		local p = w.pos + on * (i / n)
		if Nav.close(p.X, p.Z, 1.4) then
			return false
		end
	end
	return true
end

local function go(g: Hunter, to: Vector3)
	local w = g.w
	if not w.passing then
		g.repath = 0
		Brain.go(w, to)
		if gone(w) then
			w.leg = 2
		end
	end
end

-- Stood where it is, with its head round to whatever that was
local function stand(g: Hunter, mood: string)
	local w = g.w
	if w.state ~= "curious" then
		w.passing = false
		w.cell = Nav.near(w.pos)
		w.legs, w.leg, w.target, w.way = {}, 1, nil, nil
	end
	Brain.become(w, "curious", mood)
	w.burst = w.t + 9 -- (it isn't going anywhere till it's told to)
end

-- Somewhere about there, that it could walk to
local function round(at: Vector3, least: number, most: number): Vector3
	local cell = Nav.cell(at)
	for _ = 1, 6 do
		local a, r = rng:NextNumber(0, 6.283), rng:NextNumber(least, most) * (if cell == 0 then 1 else 0.5)
		local to = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local y = Land.height(to.X, to.Z)
		if Nav.cell(to) == cell and (cell ~= 0 or (Land.outside(to.X, to.Z) <= 0 and not Nav.close(to.X, to.Z, 1.4) and Footing.deep(to, y) < 1.6)) then
			return Vector3.new(to.X, at.Y, to.Z)
		end
	end
	return at
end

-- Noticing ------------------------------------------------------------------------------------------------------------------

local function rear(g: Hunter)
	stand(g, "rear")
	set(g, "rear", REAR)
end

-- It knows there's somebody there, and near enough where
local function found(g: Hunter, p: People.Person, at: Vector3, what: string, level: number)
	local w = g.w
	local far = flat(at, w.pos)
	if g.prey ~= p or clock - g.last > 25 then
		w.woke = { who = p.player, what = what, level = level, far = far, last = clock }
		Recorder.note(p.player, "wendigo", string.format("has them, by %s, from %.0f", what, far))
	end
	g.prey, g.at, g.last, g.sure, g.home = p, at, clock, 1, at
	w.prey, w.sure, w.seen = p.player, 1, 0
	if g.plan == "hunt" or g.plan == "born" or g.plan == "rear" then
		return
	elseif far > 44 and clock - g.cried > 45 and w.cell == 0 and lame(g) == 0 then
		-- a good way off. It lets you know
		rear(g)
	else
		say(g, "Alert")
		g.repath = 9
		set(g, "hunt")
	end
end

-- There isn't much it doesn't
local function hear(g: Hunter, what: string, from: Vector3, strength: number, who: Player?)
	local w = g.w
	local p = if who then People.all[who] else nil
	if w.dead or g.plan == "born" or not p or not fair(p) then
		return -- (the rest of them it knows the sound of)
	end
	local pull = strength * (LOUD[what] or 1)
	local far = flat(from, w.pos)
	-- it's never far out. Something at the very end of what it can hear, it has the direction of, and a fair idea how far
	local miss = far * math.clamp(0.13 - pull * 0.008, 0, 0.13)
	local at = from + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * miss
	if g.plan == "hunt" or g.plan == "rear" then
		-- it's coming for one of you already. Another would have to be a good deal nearer, or that one's gone quiet
		if p == g.prey then
			if not g.sees then
				g.at, g.last, g.home = at, clock, at
			end
			w.woke = if w.woke and w.woke.who == who then w.woke else { who = p.player, what = what, level = Noise.source, far = far, last = clock }
		elseif not g.sees and (clock - g.last > 1.6 or (g.at and far < flat(g.at, w.pos) * 0.5)) then
			found(g, p, at, what, Noise.source)
		end
		return
	end
	g.sure = math.min(1, g.sure + pull / 13)
	g.at, w.look_ = at, at + UP * 3
	if g.sure >= 1 then
		found(g, p, at, what, Noise.source)
	elseif g.plan ~= "listen" and g.sure > 0.2 then
		-- up comes its head
		g.looks = math.max(g.looks, 1)
		stand(g, "curious")
		set(g, "listen", rng:NextNumber(1.6, 2.8))
	end
end

-- And there isn't much it sees
local function watch(g: Hunter, dt: number)
	local w = g.w
	local hunting = g.plan == "hunt"
	local eye = w.pos + UP * (if w.cell == 0 and lame(g) < 2 then 10 else 5)
	local best: People.Person?, near = nil, 1e9
	for _, p in People.list do
		if fair(p) then
			local far = flat(p.pos, w.pos)
			local reach = w.k.sight * p.visible * (if hunting then 1.7 else 1)
			local on = unit(p.pos - w.pos, w.face):Dot(w.face)
			-- (it won't turn from the one it's after to another that's hardly any nearer)
			local d = far * (if p == g.prey then 0.6 else 1)
			if d < near and math.abs(p.pos.Y - w.pos.Y) < 14 and (far < 5.5 or (far < reach and on > (if hunting then -0.3 else 0.3))) and Brain.clear(eye, p.eye) then
				best, near = p, d
			end
		end
	end
	g.sees = best ~= nil and best == g.prey
	if not best or g.plan == "born" then
		return
	elseif g.sees and hunting then
		g.at, g.last, g.home = (best :: People.Person).pos, clock, (best :: People.Person).pos
	else
		g.sure = math.min(1, g.sure + dt * (0.9 + 5 * (1 - math.min(1, near / w.k.sight))))
		if g.sure >= 1 then
			local p = best :: People.Person
			found(g, p, p.pos, if p.flare then "flare" elseif p.light and Brain.dark > 0.4 then "light" else "seen", 0)
		end
	end
end

-- What it's doing -----------------------------------------------------------------------------------------------------------

local PLANS: { [string]: (g: Hunter, dt: number) -> () } = {}

-- How fast, just here
local function pace(g: Hunter, most: number): number
	local w = g.w
	local leg = w.legs[w.leg]
	local n = lame(g)
	if n == 2 then
		return CRAWL / (1 - 0.35 * w.limp)
	elseif n == 1 then
		most = math.min(most, LAME) / (1 - 0.35 * w.limp)
	end
	if w.cell ~= 0 or (leg and leg.way and flat(leg.at, w.pos) < 11) then
		most = math.min(most, ROUND)
	end
	-- there's a lot of it, and it doesn't go round corners at that speed
	if leg and w.vel.Magnitude > 5 then
		most *= 0.45 + 0.55 * math.clamp(w.vel.Unit:Dot(unit(leg.at - w.pos, w.face)) * 1.15, 0, 1)
	end
	return most
end

-- Still coming up
PLANS.born = function(g: Hunter, _dt: number)
	Brain.become(g.w, "root", "root")
	if g.t > g.secs then
		rear(g)
	end
end

-- Up on its hind legs, for all of you to hear
PLANS.rear = function(g: Hunter, _dt: number)
	local w = g.w
	stand(g, "rear")
	w.look_ = if g.at then (g.at :: Vector3) + UP * 4 else w.look_
	if g.t > 0.45 and clock - g.cried > 3 then
		g.cried = clock
		say(g, "Scream")
		Noise.emit(w.pos + UP * 11, 96, 0.5, nil, "voice") -- and for the rest of them
	end
	if g.t > g.secs then
		if g.prey then
			g.repath = 9
			set(g, "hunt")
		else
			g.looks = 1
			stand(g, "curious")
			set(g, "listen", 2)
		end
	end
end

PLANS.hunt = function(g: Hunter, _dt: number)
	local w, p = g.w, g.prey
	if not p or not fair(p) then
		g.prey, w.prey, g.sure = nil, nil, 0.4
		g.looks = 1
		stand(g, "curious")
		set(g, "listen", rng:NextNumber(1.5, 2.5))
		return
	end
	Brain.become(w, "hunt", "hunt")
	w.prey = p.player
	local near, quiet = flat(p.pos, w.pos), clock - g.last
	local at = if g.sees then p.pos else (g.at or p.pos)
	w.look_ = if g.sees then p.eye else at + UP * 3
	w.seen = if g.sees or quiet < 0.7 then 0 else quiet
	if near < w.k.reach and math.abs(p.pos.Y - w.pos.Y) < 5.2 and (g.sees or quiet < 0.8) and (p.cell == w.cell or Brain.clear(w.pos + UP * 4, p.pos + UP)) then
		if w.cool <= 0 and Brain.turn(w, p.player) then
			Brain.wind(w)
			return
		end
		-- it stands over them till it can
		w.pace = if near < 4.2 then 0 else 5
		if g.repath > 0.3 then
			go(g, p.pos)
		end
		return
	elseif quiet > 0.9 and (flat(at, w.pos) < 3.6 or (not w.target and g.repath > 0.3)) then
		-- here, or hereabouts; and now there's nothing
		g.looks, g.sure = 3, 0.5
		stand(g, "curious")
		set(g, "listen", rng:NextNumber(2, 3.2))
		return
	elseif g.repath > (if near < 24 then 0.2 else 0.45) then
		go(g, at)
	end
	w.pace = pace(g, math.min(MOST, OPEN * Brain.aggression))
end

-- Not a sound out of it. It's sharper like that than it ever is on the move
PLANS.listen = function(g: Hunter, _dt: number)
	local w = g.w
	stand(g, "curious")
	w.look_ = if g.at then (g.at :: Vector3) + UP * 3 else nil
	if g.t < g.secs then
		return
	elseif g.looks > 0 and g.at then
		-- somewhere about there
		g.looks -= 1
		local near = flat(g.at :: Vector3, w.pos)
		go(g, if near > 14 then round(g.at :: Vector3, 0, near * 0.2) else round(g.at :: Vector3, 6, 19))
		set(g, "seek", 10)
	else
		if g.prey then
			Recorder.note((g.prey :: People.Person).player, "wendigo", "lost them")
		end
		g.home = g.at or g.home
		g.at, g.prey, w.prey, w.look_ = nil, nil, nil, nil
		set(g, "roam")
	end
end

-- Going to see
PLANS.seek = function(g: Hunter, _dt: number)
	local w = g.w
	Brain.become(w, "hunt", "stalk")
	w.prey, w.look_ = nil, if g.at then (g.at :: Vector3) + UP * 3 else nil
	local far = if w.target then flat(w.target, w.pos) else 0
	w.pace = pace(g, if far > 30 then 21 elseif far > 12 then 11 else 7)
	if not w.target or g.stuck > 0.8 or g.t > g.secs + far * 0.1 then
		stand(g, "curious")
		set(g, "listen", rng:NextNumber(1.3, 2.4))
	end
end

-- Nobody. It goes about, and stops, and goes on; and now and then it makes the only other noise it ever knew
PLANS.roam = function(g: Hunter, _dt: number)
	local w = g.w
	Brain.become(w, "wander", "idle")
	w.sure, w.look_ = g.sure, nil
	if w.target and g.stuck < 1 then
		return
	elseif clock > g.called and w.cell == 0 and Brain.dark > 0.25 and not g.off then
		stand(g, "idle")
		set(g, "call", rng:NextNumber(14, 30))
		g.called = clock + 4
	elseif g.t > g.secs then
		set(g, "roam", rng:NextNumber(1.5, 6))
		go(g, round(g.home, if g.off then 40 else 14, if g.off then 90 else 52))
	end
end

PLANS.call = function(g: Hunter, _dt: number)
	stand(g, "idle")
	if clock > g.called then
		g.called = clock + rng:NextNumber(4, 9)
		say(g, "Bleat")
	end
	if g.t > g.secs then
		g.called = clock + rng:NextNumber(35, 80)
		set(g, "roam")
	end
end

local function mind(w: Brain.Infected, dt: number)
	local g = Wendigos.all[w.id]
	if not g then
		return
	end
	g.repath += dt
	watch(g, dt)
	if w.hp < g.hp then
		-- whoever that was, it knows where they are now
		g.hp = w.hp
		local by = if w.prey then People.all[w.prey] else nil
		if by and fair(by) and g.plan ~= "born" then
			found(g, by, by.pos, "hit", 60)
			if g.plan == "rear" and g.t < g.secs - 0.3 and flat(by.pos, w.pos) < 14 then
				g.repath = 9
				set(g, "hunt") -- there's no call for that now
			end
		end
	end
	if w.state == "attack" or w.state == "bash" or w.state == "knock" then
		return
	end
	PLANS[g.plan](g, dt)
end

-- Its legs ------------------------------------------------------------------------------------------------------------------

-- A blow, before it's done anything: what it comes to, on one of these
local function blow(w: Brain.Infected, where: string, damage: number, impact: number, whose: Player?): (number, number, string?)
	local g = Wendigos.all[w.id]
	local worth = damage * (SOFT[where] or 1)
	if not g then
		return worth, impact, nil
	end
	local floored = w.state == "down" or w.state == "rise"
	local what: string? = if floored then "hurt" else nil -- it's got the ground to push against. It doesn't reel about on that
	if (where == "legL" or where == "legR") and lame(g) < 2 then
		g.left[where] -= damage / (if floored then FLOORED else 1)
		if g.left[where] <= 0 then
			local first = not g.broken[where]
			g.broken[where], g.left[where] = true, AGAIN
			local n = lame(g)
			w.limp = if n == 2 then 1 else 0.5
			Net.Tell:FireAllClients("leg", w.id, where, 1, true)
			Noise.emit(w.pos + UP * 2, 76, 0.8, nil, "hit")
			if w.hp - worth > 0 then
				-- and down it comes, on its hands
				if w.passing then
					w.passing = false
					w.cell = Nav.near(w.pos)
				end
				w.way, w.legs, w.leg, w.target = nil, {}, 1, nil
				w.state, w.mood, w.t, w.shock = "down", "hunt", 0, 0
				w.burst = if n == 2 then 2.4 elseif first then 5 else 3.6
				-- backward, a step, with its head to you
				local by = if whose then People.all[whose] else nil
				if by then
					local d = (w.pos - by.pos) * FLAT
					w.face = unit(-d, w.face)
					w.slide += -w.face * math.clamp((7.4 - d.Magnitude) * 6.5, 0, 26)
				end
				g.fell += 1
				what = "down"
				Recorder.note(whose, "wendigo", string.format("%s %s, %.0f left of it", if n == 2 then "both legs gone:" elseif first then "broke" else "broke again", where, w.hp - worth))
			end
		elseif not g.broken[where] then
			local how = 1 - g.left[where] / LEG
			w.limp = math.max(w.limp, 0.3 * how)
			Net.Tell:FireAllClients("leg", w.id, where, 0.85 * how, true)
		end
	end
	return worth, impact * (FEELS[where] or 1), what
end

-- Coming and going ------------------------------------------------------------------------------------------------------------

function Wendigos.one(): Hunter?
	local _, g = next(Wendigos.all)
	return g
end

-- Up it comes. Nothing, if there's one about already: the county can't feed two
function Wendigos.raise(at: Vector3, face: Vector3?): Hunter?
	if next(Wendigos.all) then
		return nil
	end
	local w = Brain.spawn("wendigo", "wendigo", at, face, "rise")
	-- the more of you there are, the more there is of it
	w.hp = w.k.hp * (1 + 0.28 * math.max(0, #People.list - 1))
	local g: Hunter = {
		w = w, plan = "born", t = 0, secs = BORN, left = { legL = LEG, legR = LEG }, broken = { legL = false, legR = false }, prey = nil, at = nil, last = -99, sees = false, sure = 0,
		home = w.pos, looks = 0, repath = 9, cried = -99, called = clock + rng:NextNumber(30, 60), off = false, stuck = 0, hp = w.hp, born = clock, fell = 0,
	}
	Wendigos.all[w.id] = g
	Noise.ears[w.id] = {
		pos = w.pos + UP * 5, house = w.cell // 100, floor = EAR, feel = nil,
		hear = function(what: string, from: Vector3, strength: number, who: Player?)
			hear(g, what, from, strength, who)
		end,
	}
	Noise.emit(w.pos, 80, 1, nil, "hit")
	Recorder.note(nil, "wendigo", string.format("up, at %.0f,%.0f", w.pos.X, w.pos.Z))
	return g
end

-- What somebody who's only just come has missed
function Wendigos.describe(to: Player)
	for id, g in Wendigos.all do
		for where, left in g.left do
			local how = if g.broken[where] then 1 else 0.85 * (1 - left / LEG)
			if how > 0.01 then
				Net.Tell:FireClient(to, "leg", id, where, how, false)
			end
		end
	end
end

function Wendigos.start()
	Brain.minds.wendigo = mind
	Brain.blows.wendigo = blow;
	(Director.dawn :: BindableEvent).Event:Connect(function()
		for _, g in Wendigos.all do
			g.off = true
		end
	end);
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, where: string, by: Player?)
		local g = Wendigos.all[id]
		if g then
			Wendigos.all[id] = nil
			Recorder.note(by, "wendigo", string.format("dead, by the %s, after %.0f s, %d times down", where, clock - g.born, g.fell))
		end
	end)
end

function Wendigos.step(dt: number)
	if Brain.still then
		return
	end
	clock += dt
	for id, g in Wendigos.all do
		local w = g.w
		if not Brain.all[id] then
			Wendigos.all[id] = nil
			continue
		end
		g.t += dt
		g.sure = math.max(0, g.sure - dt * 0.1)
		g.stuck = if w.target and w.real.Magnitude < 1.6 and (w.state == "hunt" or w.state == "wander") then g.stuck + dt else 0
		if w.state == "rise" and lame(g) == 2 then
			-- not this time
			w.shock, w.t = 0, 0
			w.state, w.mood = "hunt", "hunt"
			g.repath = 9
		end
		if g.off and g.plan ~= "hunt" and g.plan ~= "rear" and People.clear(w.pos) > 70 then
			-- gone back down, or into the dark somewhere. There'll be nothing there to show for it but the hole
			local out = false
			for _, p in People.list do
				out = out or (p.alive and Brain.clear(w.pos + UP * 9, p.eye))
			end
			if not out then
				Recorder.note(nil, "wendigo", "gone, with the dark")
				Wendigos.all[id] = nil
				Brain.remove(w)
			end
		end
	end
end

return Wendigos
