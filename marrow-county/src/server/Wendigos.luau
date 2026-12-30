--!strict
-- Wendigos. It was a goat, and something bit it. Most of them only die of that. This is what gets up out of the ground
-- where one of them didn't: fourteen foot of it, and most of that's leg. There's next to nothing behind its eyes, and it
-- doesn't need there to be. It can hear you put your foot down from the far side of a wood, and it's there before you've
-- put down the other one; and a shut door's only a thing it has to hit first. But whatever it is that's grown through it
-- has all grown at the top. What it stands on is a goat's legs still, and they'll break. Break one, and it's down on its
-- hands with its head where you can get at it. Break both, and it'll never stand up again; which isn't the same as stopping.
--   It knows what a house is. It doesn't know which room, till it's had a look: it goes round it, and puts its face to a
-- window, and stops. And then you can't hear it any more, because it's down on its belly beside whichever window's nearest
-- to you, with its ear to the wall, and it'll lie there as long as it takes. Walk past that window, and it needn't come in.
-- If nobody does, it comes in, and looks in every room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Terms = require(Shared.Terms)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Lodgers = require(script.Parent.Lodgers)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local People = require(script.Parent.People)
local SOLO = require(script.Parent.Pace).SOLO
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
	chose: number, howl: number, -- when it settled on whoever it's after; and when it'll next scream at them
	call: Call?, shun: { [number]: number }, drawn: number, -- a house it's gone to; the ones it's done with, and till when; and when it'll next go to where people are, for want of anything better
	grab: Grab?, spare: number, -- an arm it's put in after somebody; and when it'll next think of that
	offAt: number, -- when it got light
}
-- What it's about at somebody's house. stage: "round" (on its way to a window), "peer" (its face against it), "hush" (stood
-- there), "creep" (on its way to lie up beside one), "wait" (lying there), "door", "rooms" (on its way to one), "look" (stood
-- in it), "out", "lurk" (stood outside, as if it had gone)
--   mark, spot, side: which it's lying up at, just where, and which side of it that is; waits: how many times it's done that; near: how long there's
-- been somebody in reach of it there
type Call = {
	house: number, stage: string, t: number, secs: number, stops: { Openings.State }, stop: number, rooms: { Room }, room: Room?, came: Vector3?,
	mark: Openings.State?, spot: Vector3?, side: number, waits: number, near: number,
	sly: boolean, -- if it sees somebody, it'll keep it to itself
}
type Room = { cell: number, at: Vector3, done: boolean }
-- s: the window or the door; out: which way's outdoors from it; stand: where it has to stand. stage: "come", "draw" (its arm
-- back), "feel" (in to the shoulder, and nothing there yet), "out" (back out, with somebody), "off" (away with them)
type Grab = { s: Openings.State, out: Vector3, stand: Vector3, stage: string, t: number, who: People.Person?, pull: number, wrenched: number, cried: number, bite: number, sore: number, from: Vector3, far: number, sprung: boolean }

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
local ARM = 6 -- how far in from a window it can get a hand to you
local OFF = 4.3 -- and how far out it has to stand to do it
local DRAW = 0.5 -- how long that takes to come
local SPRUNG = 0.1 -- and how long, if it was lying there waiting for you
local NOOK, LONG = 3.3, 4.5 -- how close in to the wall it lies; and how far along from the end of the window, so there's only its fingers showing
local HAUL, HAULS = 12.5, 4.4 -- how fast it goes off with somebody; and for how long, before it puts them down to see to them
local PULL = 2.2 -- how long you'd have to pull
local rng = Random.new()
local clock = 0

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 0.05 then f.Unit else or_
end

local began: { [People.Person]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- whoever's hit it, since they last came round

-- on their feet, and here long enough to have got their bearings; unless they've started it
local function fair(p: People.Person): boolean
	return p.alive and not p.down and not p.ghost and People.all[p.player] == p and (began[p] or os.clock() - p.bornAt > 8)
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

-- The windows and the doors into a house that it could get an arm through, from outside
local into: { [number]: { Openings.State } } = {}
local function waysInto(house: number): { Openings.State }
	local list = into[house]
	if not list then
		list = {}
		for _, s in Openings.all do
			local way = s.way
			if s.o.house == house and (way.a == 0 or way.b == 0) and (s.o.kind == "door" or (s.o.kind == "window" and s.o.width >= 2.4)) then
				table.insert(list, s)
			end
		end
		into[house] = list
	end
	return list
end

local function outward(s: Openings.State): Vector3
	return if s.way.b == 0 then s.way.normal else -s.way.normal
end

-- What it's doing at one of them, for everybody to see: the middle of it at the bottom, which way's out, and how high it goes
local function tell(what: string, w: Brain.Infected, s: Openings.State, a: any)
	Net.Tell:FireAllClients(what, w.id, s.way.pos + UP * s.o.sill, outward(s), s.o.head - s.o.sill, a)
end

-- Whether that's in reach of an arm through there, and by how much. (It can reach across as well, once it's in a bit)
local function within(at: Vector3, s: Openings.State, arm: number): number?
	local out = outward(s)
	local d = (at - s.way.pos) * FLAT
	local deep = -d:Dot(out)
	local over = math.abs(d:Dot(Vector3.new(-out.Z, 0, out.X)))
	if deep < -0.4 or deep > arm or over > s.o.width / 2 + math.min(2.6, 0.55 * math.max(deep, 0)) or math.abs(at.Y - s.way.pos.Y) > 4 then
		return nil
	end
	return deep + 0.5 * over
end

-- Is this one stood where it could have them, without coming in?
local function gap(p: People.Person, arm: number): Openings.State?
	local best: Openings.State?, least = nil, 1e9
	for _, s in waysInto(p.cell // 100) do
		if p.cell == (if s.way.a == 0 then s.way.b else s.way.a) then
			local far = within(p.pos, s, arm)
			if far and far < least then
				best, least = s, far
			end
		end
	end
	return best
end

-- round to there, no quicker than it turns
local function turn(w: Brain.Infected, to: Vector3, dt: number)
	local a, b = math.atan2(w.face.X, w.face.Z), math.atan2(to.X, to.Z)
	a += math.clamp((b - a + math.pi) % (2 * math.pi) - math.pi, -w.k.turn * dt, w.k.turn * dt)
	w.face = Vector3.new(math.sin(a), 0, math.cos(a))
end

-- It's not walking anywhere: where it is, is up to whatever plan it's on
local function hold(g: Hunter, mood: string)
	local w = g.w
	if w.state ~= "hold" then
		w.passing = false
		w.legs, w.leg, w.target, w.way = {}, 1, nil, nil
		w.vel, w.slide = Vector3.zero, Vector3.zero
	end
	Brain.become(w, "hold", mood)
end

local visit: (g: Hunter, house: number, quiet: boolean?) -> boolean
local stir: (g: Hunter, from: Vector3) -> ()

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

-- Nothing growing there that it'd be stood behind
local function open(at: Vector3, room: number): boolean
	return flat(Footing.clear(at, Vector3.zero, 0, room), at) < 0.05
end

-- Whether it'll leave the one it's after for this one. Not for a few seconds, once it's made up its mind, and not for
-- somebody who's only a bit nearer
local function turns(g: Hunter, p: People.Person): boolean
	local q = g.prey
	if not q or q == p or not fair(q) or clock - g.last > 4 then
		return true
	end
	local a, b = flat(p.pos, g.w.pos), flat(q.pos, g.w.pos)
	return a < 7 and b > 12 or (clock - g.chose > 5 and a < b * 0.5)
end

-- It knows there's somebody there, and near enough where
local function found(g: Hunter, p: People.Person, at: Vector3, what: string, level: number)
	local w = g.w
	local far = flat(at, w.pos)
	if g.plan == "haul" or g.plan == "flee" or not turns(g, p) then
		return
	end
	local c = g.call
	if c and p.cell // 100 == c.house and w.cell == 0 then
		if (c.stage == "round" or c.stage == "peer") and c.sly and what ~= "hit" then
			-- it saw you, and you saw it. And down it goes, out of the light, and there's nothing there
			g.at, g.sure, g.home = at, 0.95, at
			g.repath, c.stage, c.t, c.secs = 9, "hush", 0, 0.25
			return
		elseif (c.stage == "hush" or c.stage == "creep" or c.stage == "wait") and what ~= "hit" then
			-- it knows exactly where you are. It isn't going to tell you that
			g.at, g.sure, g.home = at, 0.95, at
			stir(g, at)
			return
		end
	end
	g.chose = if g.prey == p then g.chose else clock
	if g.prey ~= p or clock - g.last > 25 then
		w.woke = { who = p.player, what = what, level = level, far = far, last = clock }
		Recorder.note(p.player, "wendigo", string.format("has them, by %s, from %.0f", what, far))
	end
	g.prey, g.at, g.last, g.sure, g.home = p, at, clock, 1, at
	w.prey, w.sure, w.seen = p.player, 1, 0
	if g.plan == "hunt" or g.plan == "born" or g.plan == "rear" or g.plan == "reach" then
		return
	end
	g.call = nil
	g.howl = clock + rng:NextNumber(0.9, 1.5)
	if far > 44 and clock - g.cried > 45 and w.cell == 0 and lame(g) == 0 then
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
	if w.dead or g.plan == "born" or g.plan == "haul" or g.plan == "flee" or not p or not fair(p) then
		return -- (the rest of them it knows the sound of)
	end
	local pull = strength * (LOUD[what] or 1)
	local far = flat(from, w.pos)
	-- it's never far out. Something at the very end of what it can hear, it has the direction of, and a fair idea how far
	local miss = far * math.clamp(0.13 - pull * 0.008, 0, 0.13)
	local at = from + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * miss
	if g.plan == "hunt" or g.plan == "rear" or g.plan == "reach" then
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
	local house = Nav.cell(from) // 100
	if g.sure >= 1 then
		found(g, p, at, what, Noise.source)
	elseif g.call and house == (g.call :: Call).house then
		-- it was right about that, then
		stir(g, from)
	elseif g.sure > 0.2 and house > 0 and w.cell // 100 ~= house and g.plan ~= "listen" and visit(g, house) then
		return
	elseif g.plan ~= "listen" and g.sure > 0.2 then
		g.call = nil
		-- up comes its head
		g.looks = math.max(g.looks, 1)
		stand(g, "curious")
		set(g, "listen", rng:NextNumber(1.6, 2.8))
	end
end

-- And there isn't much it sees
local function watch(g: Hunter, dt: number)
	local w = g.w
	local hunting = g.plan == "hunt" or g.plan == "reach"
	local eye = w.pos + UP * (if w.cell == 0 and lame(g) < 2 then 10 else 5)
	local c = g.call
	if c and c.stage == "peer" then
		-- it's got its face against the glass
		local way = c.stops[c.stop].way
		eye = way.pos + w.face * 0.9 + UP * ((c.stops[c.stop].o.sill + c.stops[c.stop].o.head) / 2)
	end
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
	if not best or g.plan == "born" or g.plan == "haul" or g.plan == "flee" then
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

-- It never shuts up, all the while it's running at you
local function howl(g: Hunter, near: number)
	local w = g.w
	if clock > g.howl and lame(g) == 0 and w.real.Magnitude > 9 and near > 11 and near < 260 then
		g.howl = clock + rng:NextNumber(2.9, 4.6)
		say(g, "Howl")
	end
end

-- Nobody to go after, all of a sudden
local function robbed(g: Hunter)
	g.prey, g.w.prey, g.sure = nil, nil, 0.4
	g.looks = 1
	stand(g, "curious")
	set(g, "listen", rng:NextNumber(1.5, 2.5))
end

-- The house this is in, or right outside; 0 if it isn't near one
local function houseBy(at: Vector3, most: number): number
	local id = Nav.cell(at) // 100
	if id > 0 then
		return id
	end
	local best, far = 0, most
	for _, h in Nav.houses do
		if h.id > 0 then
			local d = flat(h.at, at) - h.wide
			if d < far then
				best, far = h.id, d
			end
		end
	end
	return best
end

PLANS.hunt = function(g: Hunter, _dt: number)
	local w, p = g.w, g.prey
	if not p or not fair(p) then
		robbed(g)
		return
	end
	Brain.become(w, "hunt", "hunt")
	w.prey = p.player
	local near, quiet = flat(p.pos, w.pos), clock - g.last
	howl(g, near)
	if p.cell ~= 0 and w.cell == 0 and not w.passing and lame(g) < 2 and not p.caught and clock > g.spare and (g.sees or quiet < 1.2) then
		-- it needn't trouble with the stairs
		local s = gap(p, ARM - 0.6)
		local stood = if s then s.way.pos + outward(s) * OFF else w.pos
		if s and flat(stood, w.pos) < 9 then -- (only if it's as good as there. Nobody stands and waits while it runs up)
			g.grab = { s = s, out = outward(s), stand = stood, stage = "come", t = 0, who = nil, pull = 0, wrenched = -9, cried = 0, bite = 0, sore = 0, from = w.pos, far = 0, sprung = false }
			g.repath = 9
			set(g, "reach")
			return
		end
	end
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
		g.sure = 0.5
		local house = houseBy(at, 9)
		if house > 0 and visit(g, house, rng:NextNumber() < 0.75) then
			return
		end
		g.looks = 3
		stand(g, "curious")
		set(g, "listen", rng:NextNumber(2, 3.2))
		return
	elseif g.repath > (if near < 24 then 0.2 else 0.45) then
		go(g, at)
	end
	w.pace = pace(g, math.min(MOST, OPEN * Brain.aggression * Terms.k("quick")))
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
			local house = if g.at then houseBy(g.at :: Vector3, 24) else 0
			if house > 0 and visit(g, house, rng:NextNumber() < 0.75) then
				return -- they went in somewhere, then
			end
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
	if clock > g.drawn and not g.off and not Brain.swell then
		-- it's always somewhere near where people are, in the end. It couldn't tell you why
		g.drawn = clock + rng:NextNumber(22, 40)
		local best: People.Person?, far = nil, 420
		for _, p in People.list do
			if fair(p) and flat(p.pos, w.pos) < far then
				best, far = p, flat(p.pos, w.pos)
			end
		end
		if best then
			local house = best.cell // 100
			if house > 0 and far < 150 and visit(g, house, rng:NextNumber() < 0.4) then
				return
			end
			g.home = if far > 95 then w.pos + (best.pos - w.pos) * FLAT * (1 - 62 / far) else g.home
			w.target = if far > 95 then nil else w.target
			g.t = if far > 95 then g.secs + 1 else g.t
		end
	end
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

-- Getting at them through the wall ---------------------------------------------------------------------------------------------

local function letGo(g: Hunter, how: string)
	local r = g.grab
	g.grab, g.spare = nil, clock + 5
	local p = r and r.who
	if r and p then
		if p.caught == g.w.id then
			p.caught = nil
		end
		p.model:SetAttribute("Towed", nil)
		Net.Tell:FireAllClients("loose", g.w.id, how)
		Recorder.note(p.player, "loose", string.format("from the wendigo, %s, after %.1f s and %.0f studs, %.0f hp left", how, r.t, flat(r.from, p.pos), p.hp))
	end
end

-- Whoever it can lay a hand on through there: the one it's after, for choice
local function handy(g: Hunter, r: Grab): People.Person?
	local best: People.Person?, least = nil, 1e9
	for _, p in People.list do
		if p.alive and not p.down and not p.ghost and not p.caught and p.cell ~= 0 then
			local far = within(p.pos, r.s, ARM + 0.3)
			if far then
				far -= if p == g.prey then 9 else 0
				if far < least then
					best, least = p, far
				end
			end
		end
	end
	return best
end

local function snatch(g: Hunter, r: Grab, p: People.Person)
	local w = g.w
	if p.bed and Lodgers.dragged then
		(Lodgers.dragged :: any)(p)
	end
	r.who, r.stage, r.t, r.pull, r.wrenched, r.bite, r.sore, r.from, r.far = p, "out", 0, 0, -9, 1.6, 0, p.pos, 0
	g.prey, w.prey, g.at, g.last, g.chose = p, p.player, p.pos, clock, clock
	set(g, "haul")
	p.caught = w.id
	p.model:SetAttribute("Towed", w.id)
	tell("snatch", w, r.s, p.player)
	Recorder.note(p.player, "snatched", string.format("through a %s of %d, %.1f in from it, %.0f hp", r.s.o.kind, r.s.o.house, -((p.pos - r.s.way.pos) * FLAT):Dot(r.out), p.hp))
	Brain.hurt(p.player, w, 12 * Brain.harm * Brain.aggression, w.pos, "snatch")
end

-- Up to the wall, and in through it to the shoulder
PLANS.reach = function(g: Hunter, dt: number)
	local w, p, r = g.w, g.prey, g.grab
	if not p or not fair(p) or not r then
		g.grab = nil
		robbed(g)
		return
	end
	r.t += dt
	local s = r.s
	w.prey = p.player
	w.look_ = s.way.pos - r.out * 4 + UP * 4
	w.seen = 0
	if r.stage == "come" then
		local d = flat(r.stand, w.pos)
		Brain.become(w, "hunt", "hunt")
		howl(g, d)
		if (g.sees or clock - g.last < 0.8) and not within(p.pos, s, ARM + 1.8) or w.cell ~= 0 or r.t > 9 then
			-- they've thought better of standing there
			g.grab, g.repath = nil, 9
			g.spare = clock + (if r.t > 9 then 6 else 0.4)
			set(g, "hunt")
		elseif d < 2.4 then
			r.stage, r.t = "draw", 0
			hold(g, "clutch")
			tell("reach", w, s, DRAW)
		else
			if g.repath > 0.4 then
				go(g, r.stand)
			end
			w.pace = pace(g, math.min(MOST, OPEN * Brain.aggression * Terms.k("quick")))
		end
		return
	end
	hold(g, "clutch")
	w.pos += (Vector3.new(r.stand.X, w.pos.Y, r.stand.Z) - w.pos) * math.min(1, dt * (if r.sprung then 13 else 7))
	turn(w, -r.out, dt * (if r.sprung then 5 else 1.6))
	if r.stage == "draw" and r.t >= DRAW then
		if Openings.count(s) > 0 then
			-- there's wood in the way. For now
			Openings.bash(s, w.k.bash, w.pos)
			r.stage, r.t = "again", 0
			return
		elseif s.o.kind == "door" then
			-- nobody's got the weight to keep this shut
			if Openings.shut(s) then
				Openings.bash(s, 640, w.pos)
			end
		else
			Openings.smash(s, -r.out)
		end
		r.stage, r.t = "feel", 0
	end
	if r.stage == "again" and r.t > 0.75 then
		if not within(p.pos, s, ARM + 1.8) and (g.sees or clock - g.last < 0.8) or lame(g) == 2 then
			g.grab, g.repath, g.spare = nil, 9, clock + 1
			set(g, "hunt")
		else
			r.stage, r.t = "draw", 0
			tell("reach", w, s, DRAW)
		end
	elseif r.stage == "feel" then
		local q = handy(g, r)
		if q then
			snatch(g, r, q)
		elseif r.t > 1.1 then
			-- nothing in its hand
			g.grab, g.repath, g.spare = nil, 9, clock + 3.5
			set(g, "hunt")
		end
	end
end

-- Off with them
PLANS.haul = function(g: Hunter, dt: number)
	local w, r = g.w, g.grab
	local p = r and r.who
	if not r or not p or not p.alive or p.down or p.ghost or p.caught ~= w.id or People.all[p.player] ~= p then
		letGo(g, "gone")
		g.repath = 9
		Brain.become(w, "hunt", "hunt")
		set(g, "hunt")
		return
	end
	r.t += dt
	r.bite -= dt
	g.at, g.last, g.home = p.pos, clock, p.pos
	w.prey, w.seen, w.look_ = p.player, 0, p.pos + UP * 2
	r.far = if r.t > 1.6 and flat(p.pos, w.pos) > 15 then r.far + dt else 0
	if r.far > 0.8 then
		letGo(g, "gone")
		set(g, "hunt")
		return
	elseif r.bite <= 0 then
		r.bite = 1.4
		Brain.hurt(p.player, w, 6 * Brain.harm * Brain.aggression, w.pos, "drag")
		if not p.alive or p.down then
			return
		end
	end
	if r.stage == "out" then
		-- back from the wall, and them after it
		hold(g, "clutch")
		-- (ahead of them, or they'd come out underneath it)
		local u = math.clamp(r.t / 1.05, 0, 1)
		local to = r.stand + r.out * 5.6 * (1 - (1 - u) ^ 2.4)
		w.pos = Vector3.new(to.X, w.pos.Y, to.Z)
		w.pos = Vector3.new(to.X, Footing.height(w.pos), to.Z)
		turn(w, -r.out, dt)
		if u >= 1 then
			-- and away: out from the house, whichever way there's most of nothing
			r.stage = "off"
			local best, most = w.pos + r.out * 40, -1e9
			for i = -4, 4 do
				local a = i * 0.36
				local d = Vector3.new(r.out.X * math.cos(a) - r.out.Z * math.sin(a), 0, r.out.X * math.sin(a) + r.out.Z * math.cos(a))
				local s = -math.abs(i) * 2 + rng:NextNumber(0, 3)
				for far = 4, 56, 4 do
					local at = w.pos + d * far
					local y = Land.height(at.X, at.Z)
					if Land.outside(at.X, at.Z) > 0 or Nav.close(at.X, at.Z, 4) or math.abs(y - w.pos.Y) > 9 or Footing.deep(at, y) > 0.8 then
						break
					end
					-- (it can go round things; but not with its mind on it)
					s += if far < 32 and flat(Footing.clear(at, Vector3.zero, 0, 2), at) > 0.3 then -6 else 4
					-- and where it'll be stood by the end of that, it wants to be looked at
					if far >= 44 and open(at, 6) then
						s += 7
					end
				end
				if s > most then
					best, most = w.pos + d * 56, s
				end
			end
			for _, q in People.list do
				if q ~= p and q.alive and not q.down and flat(q.pos, best) < 20 then
					best = w.pos + r.out * 56
				end
			end
			g.repath = 9
			w.cell, w.passing = 0, false
			go(g, best)
		end
	else
		Brain.become(w, "stalk", "clutch")
		w.look_ = nil
		w.pace = HAUL * (1 - 0.3 * w.limp)
		local done = not w.target and r.t > 2 or r.t > 1.05 + HAULS
		if done and r.t < 2.4 + HAULS and g.stuck < 0.3 and not (open(w.pos, 5) and open(p.pos:Lerp(w.pos, 0.5), 3.5)) then
			-- not in among the trees. It wants to be looked at
			done = false
			if not w.target then
				go(g, w.pos + (if w.real.Magnitude > 1 then (w.real * FLAT).Unit else r.out) * 14)
			end
		end
		if done or g.stuck > 0.5 then
			-- far enough. Down they go; and it stands over them, and lets them know
			local at = p.pos
			letGo(g, "thrown")
			Brain.hurt(p.player, w, 8 * Brain.harm * Brain.aggression, w.pos, "drag")
			if g.plan == "flee" then return end -- a fatal throw ended this hunt
			g.at, g.cried = at, -99
			rear(g)
			g.secs += 0.8 -- (long enough to get your feet under you, and no longer)
		end
	end
end

-- Pulling for all they're worth, or not (0..1). elbow: they've hit out at whatever's got them
function Wendigos.wrench(p: People.Person, k: number, elbow: boolean?): boolean
	for _, g in Wendigos.all do
		local r = g.grab
		if r and r.who == p then
			if elbow then
				r.pull += 0.45
			else
				r.pull += math.clamp(clock - r.wrenched, 0, 0.25) * (0.35 + 0.65 * k)
				r.wrenched = clock
			end
			if clock > r.cried then
				r.cried = clock + 0.9
				Noise.emit(p.pos, 62, 0.4, p.player, "struggle")
			end
			if r.pull > PULL then
				letGo(g, "pulled")
				g.w.t = 0
				Brain.become(g.w, "stagger", "hunt")
				g.w.burst = 1.35
				g.repath = 9
				set(g, "hunt")
			end
			return true
		end
	end
	return false
end

-- Somebody's house --------------------------------------------------------------------------------------------------------------

local function stage(c: Call, what: string, secs: number?)
	c.stage, c.t, c.secs = what, 0, secs or 0
end

-- Where it'd lie up beside that one, out of sight from indoors, on whichever side there's most room for it
local function beside(s: Openings.State): (Vector3?, number)
	local out = outward(s)
	local across = Vector3.new(-out.Z, 0, out.X)
	local best: Vector3?, which, least = nil, 1, 2
	for _, k in { 1, -1 } do
		local at = s.way.pos + out * NOOK + across * (k * (s.o.width / 2 + LONG))
		local y = Footing.height(at)
		local bad = 1.6 * flat(Footing.clear(at, Vector3.zero, 0, 1.5), at) + (if Nav.close(at.X, at.Z, 1) then 3 else 0) + math.max(0, math.abs(y - s.way.pos.Y) - 2.6) + 0.1 * rng:NextNumber()
		if bad < least then
			best, which, least = Vector3.new(at.X, y, at.Z), k, bad
		end
	end
	return best, which
end

-- The one to lie up at: whichever's nearest to anybody, as far as it can tell by listening
local function choose(g: Hunter, c: Call): Openings.State?
	local best: Openings.State?, least = nil, 40
	for _, s in waysInto(c.house) do
		if s ~= c.mark and Openings.count(s) == 0 then
			local cell = if s.way.a == 0 then s.way.b else s.way.a
			local far = if g.at and Nav.cell(g.at) // 100 == c.house then flat(g.at, s.way.pos) else 30
			for _, p in People.list do
				if fair(p) and p.cell // 100 == c.house then
					far = math.min(far, flat(p.pos, s.way.pos) + (if p.cell == cell then 0 else 11))
				end
			end
			far += rng:NextNumber(0, 7) + (if s.o.kind == "door" then 2 else 0)
			if far < least and (beside(s)) then
				best, least = s, far
			end
		end
	end
	return best
end

-- Off to do that. False if there's nowhere to do it
local function lieUp(g: Hunter, c: Call): boolean
	local s = choose(g, c)
	local spot, side = nil, 1
	if s then
		spot, side = beside(s)
	end
	if not s or not spot then
		return false
	end
	c.mark, c.spot, c.side = s, spot, side
	g.repath = 9
	stage(c, "creep")
	return true
end

-- And there you are
local function spring(g: Hunter, s: Openings.State, p: People.Person)
	local w = g.w
	local out = outward(s)
	local c = g.call
	Recorder.note(p.player, "wendigo", string.format("was lying up beside a %s of %d, for %.0f s", s.o.kind, s.o.house, if c then c.t else 0))
	g.call = nil
	g.grab = { s = s, out = out, stand = s.way.pos + out * OFF, stage = "draw", t = DRAW - SPRUNG, who = nil, pull = 0, wrenched = -9, cried = 0, bite = 0, sore = 0, from = w.pos, far = 0, sprung = true }
	g.prey, g.at, g.last, g.sure, g.chose, g.home = p, p.pos, clock, 1, clock, p.pos
	w.prey = p.player
	set(g, "reach")
	hold(g, "clutch")
	tell("reach", w, s, SPRUNG)
end

-- It thinks there's somebody in there. quiet: and it'll say nothing about it. False if it's only just been
function visit(g: Hunter, house: number, quiet: boolean?): boolean
	local w = g.w
	if g.off or lame(g) == 2 or (g.shun[house] or 0) > clock then
		return false
	end
	local rooms: { Room } = {}
	for _, h in Nav.houses do
		if h.id == house then
			for i, r in h.plan.rooms do
				local long, wide = math.max(r.x1 - r.x0, r.z1 - r.z0), math.min(r.x1 - r.x0, r.z1 - r.z0)
				if wide > 4.6 then -- (it's not getting into a cupboard)
					-- one look does for most rooms. Not for a cinema
					local n = math.clamp(math.ceil(long / 26), 1, 2)
					for k = 1, n do
						local u = if n == 1 then 0.5 else (k - 0.5) / n
						local x = if r.x1 - r.x0 == long then r.x0 + long * u else (r.x0 + r.x1) / 2
						local z = if r.x1 - r.x0 == long then (r.z0 + r.z1) / 2 else r.z0 + long * u
						table.insert(rooms, { cell = house * 100 + i, at = h.cf * Vector3.new(x, 0, z), done = false })
					end
				end
			end
		end
	end
	if #rooms == 0 then
		return false
	end
	-- the windows it can see anything through; the nearest first, and then whatever's nearest to that
	local stops: { Openings.State } = {}
	local left: { Openings.State } = {}
	for _, s in waysInto(house) do
		if s.o.kind == "window" and Openings.count(s) < s.slots - 1 then
			table.insert(left, s)
		end
	end
	local at = w.pos
	for _ = 1, if quiet then 0 else rng:NextInteger(1, 2) do
		local best, far = 0, 1e9
		for i, s in left do
			local d = flat(s.way.pos, at)
			if d < far then
				best, far = i, d
			end
		end
		if best > 0 then
			local s = table.remove(left, best) :: Openings.State
			table.insert(stops, s)
			at = s.way.pos
		end
	end
	local inside = w.cell // 100 == house
	local c: Call = { house = house, stage = "round", t = 0, secs = 0, stops = stops, stop = 1, rooms = rooms, room = nil, came = nil, mark = nil, spot = nil, side = 1, waits = 0, near = 0, sly = rng:NextNumber() < 0.7 }
	g.call, g.prey, w.prey, g.repath = c, nil, nil, 9
	stage(c, if inside then "rooms" elseif #stops > 0 then "round" else "hush", if quiet then 0.6 else 2)
	set(g, "call_")
	Recorder.note(nil, "wendigo", string.format("thinks there's somebody in %d%s", house, if inside then ", and it's in there" else ""))
	return true
end

Wendigos.visit = visit -- (the tests send it)

-- Something moved, in the house it's at
function stir(g: Hunter, from: Vector3)
	local c = g.call :: Call
	local cell = Nav.cell(from)
	if g.sure < 0.3 then
		return
	elseif c.stage == "rooms" or c.stage == "look" then
		-- it goes there next
		local best: Room?, far = nil, 1e9
		for _, r in c.rooms do
			local d = flat(r.at, from) + (if r.cell == cell then 0 else 40)
			if d < far then
				best, far = r, d
			end
		end
		if best and best ~= c.room then
			best.done, c.room, g.repath = false, best, 9
			stage(c, "rooms")
		end
	elseif c.stage == "wait" and c.mark then
		-- they're over there, then. It gives them a moment, and goes round
		if c.t > 5 and flat(from, c.mark.way.pos) > 15 and g.sure > 0.45 then
			if c.waits >= 3 or not lieUp(g, c) then
				c.t = math.max(c.t, c.secs - 1)
			end
		end
	elseif c.stage ~= "door" and c.stage ~= "peer" and c.stage ~= "hush" and c.stage ~= "creep" and c.stage ~= "round" and g.sure > 0.45 then
		-- that's enough of that. In it goes
		for _, r in c.rooms do
			r.done = false
		end
		g.repath = 9
		stage(c, "door")
	end
end

-- Done here, for now
local function leave(g: Hunter)
	local c, w = g.call :: Call, g.w
	g.call = nil
	g.shun[c.house] = clock + rng:NextNumber(70, 120)
	g.drawn = clock + rng:NextNumber(40, 60)
	local at = Vector3.zero
	for _, r in c.rooms do
		at += r.at / #c.rooms
	end
	local away = unit(w.pos - at, w.face)
	g.home, g.at, g.sure = w.pos + away * 70, nil, 0
	w.look_ = nil
	set(g, "roam")
	go(g, round(g.home, 0, 24))
end

PLANS.call_ = function(g: Hunter, dt: number)
	local c, w = g.call, g.w
	if not c then
		stand(g, "curious")
		set(g, "listen", 1.5)
		return
	end
	c.t += dt
	local s = c.stops[c.stop]
	if c.stage == "round" and s then
		-- round the outside. It doesn't hurry, and it doesn't care who hears
		local out = outward(s)
		local at = s.way.pos + out * OFF
		if w.cell // 100 == c.house or c.t > 20 then
			g.repath = 9
			stage(c, "door")
		elseif flat(at, w.pos) < 1.9 then
			hold(g, "loom")
			stage(c, "peer", rng:NextNumber(2.8, 4.4))
			tell("peer", w, s, c.secs)
		else
			Brain.become(w, "stalk", "idle")
			w.look_ = nil
			w.pace = pace(g, if flat(at, w.pos) > 40 then 17 else 9)
			if g.repath > 0.6 or not w.target then
				go(g, at)
			end
		end
	elseif c.stage == "peer" and s then
		local out = outward(s)
		local at = s.way.pos + out * (OFF + 0.2)
		hold(g, "loom")
		w.pos += (Vector3.new(at.X, w.pos.Y, at.Z) - w.pos) * math.min(1, dt * 5)
		turn(w, -out, dt)
		-- from one side of the room to the other, and back
		w.look_ = s.way.pos - out * 8 + Vector3.new(-out.Z, 0, out.X) * (6.5 * math.sin(c.t * 1.35)) + UP * 2.6
		for _, p in People.list do
			if fair(p) and not p.caught and p.cell // 100 == c.house and c.t > 0.7 and within(p.pos, s, ARM - 0.8) and Openings.count(s) == 0 then
				spring(g, s, p) -- you went to have a look, did you
				return
			end
		end
		if c.t > c.secs then
			c.stop += 1
			g.repath = 9
			stage(c, if c.stops[c.stop] then "round" else "hush", rng:NextNumber(3.5, 6.5))
		end
	elseif c.stage == "hush" or c.stage == "round" or c.stage == "peer" then
		-- and it stops. All of it
		stand(g, "curious")
		w.look_ = c.rooms[1].at + UP * 4
		if c.t > c.secs and not lieUp(g, c) then
			g.repath = 9
			say(g, "Alert")
			stage(c, "door")
		end
	elseif c.stage == "creep" and c.mark then
		-- on its hands, and putting every one of them down as if the ground was asleep
		local at = c.spot
		if not at or w.cell // 100 == c.house or c.t > 34 then
			g.repath = 9
			stage(c, "door")
			return
		end
		local far = flat(at, w.pos)
		Brain.become(w, "stalk", if far > 60 then "stalk" else "creep")
		w.look_ = nil
		w.pace = pace(g, if far > 60 then 19 elseif far > 25 then 11 else 7)
		if far < 1.7 or (far < 4 and not w.target) then
			hold(g, "creep")
			c.waits += 1
			c.near = 0
			stage(c, "wait", rng:NextNumber(18, 42))
			tell("wait", w, c.mark, c.side * c.mark.o.width)
		elseif g.repath > 0.7 or not w.target then
			go(g, at)
		end
	elseif c.stage == "wait" and c.mark then
		local mark = c.mark
		local out = outward(mark)
		local across = Vector3.new(-out.Z, 0, out.X) * c.side
		local at = c.spot or w.pos
		hold(g, "creep")
		w.pos += (Vector3.new(at.X, w.pos.Y, at.Z) - w.pos) * math.min(1, dt * 3)
		turn(w, unit(-across - out * 0.12, w.face), dt * 0.7)
		w.look_ = nil
		-- it can hear you breathe. Go by it on your hands and knees, and it might be somebody else
		local got: People.Person?, near = nil, 1e9
		for _, p in People.list do
			if fair(p) and not p.caught and p.cell // 100 == c.house then
				local far = within(p.pos, mark, ARM - 0.3)
				if far and far < near then
					got, near = p, far
				end
			end
		end
		if got and Openings.count(mark) == 0 then
			local v = (got.vel * FLAT).Magnitude
			c.near += dt * (if v > 6 or not got.crouch then 1 elseif v > 0.6 then 0.45 else 0.12) * (if near < 2.6 then 2 else 1)
			if c.near > 0.3 and c.t > 1.2 then
				spring(g, mark, got)
				return
			end
		else
			c.near = math.max(0, c.near - dt * 0.2)
		end
		if c.t > c.secs then
			-- somewhere else, then; or that's enough of that
			if c.waits >= 3 or (c.waits == 2 and rng:NextNumber() < 0.5) or not lieUp(g, c) then
				g.repath = 9
				say(g, "Alert")
				stage(c, "door")
			end
		end
	elseif c.stage == "door" then
		if w.cell // 100 == c.house and not w.passing then
			g.repath = 9
			stand(g, "curious")
			w.look_ = w.pos + w.face * 9 + UP * 3
			stage(c, "look", rng:NextNumber(1.3, 2))
			c.room = nil
			return
		elseif c.t > 24 then
			leave(g)
			return
		end
		Brain.become(w, "hunt", "hunt")
		w.look_ = nil
		w.pace = pace(g, 19)
		if g.repath > 1.2 or not w.target then
			local best: Room?, far = nil, 1e9
			for _, r in c.rooms do
				local d = flat(r.at, w.pos)
				if d < far then
					best, far = r, d
				end
			end
			go(g, (best :: Room).at)
		end
	elseif c.stage == "rooms" then
		local r = c.room
		if not r or r.done then
			local best: Room?, far = nil, 1e9
			for _, x in c.rooms do
				local d = flat(x.at, w.pos) + (if x.cell == w.cell then -6 else 0)
				if not x.done and d < far then
					best, far = x, d
				end
			end
			if not best then
				-- nobody. So it goes; or it goes as far as the garden
				g.repath, c.came = 9, w.pos
				stage(c, "out", if rng:NextNumber() < 0.55 then 1 else 0)
				return
			end
			c.room, r, g.repath, c.t = best, best, 9, 0
		end
		local room = r :: Room
		Brain.become(w, "stalk", "stalk")
		w.look_ = nil
		w.pace = pace(g, 7.5)
		if flat(room.at, w.pos) < 2.6 or (w.cell == room.cell and g.stuck > 0.5) or c.t > 8 then
			room.done = true
			stand(g, "curious")
			stage(c, "look", rng:NextNumber(1.7, 2.9))
		elseif g.repath > 1 or not w.target then
			go(g, room.at)
		end
	elseif c.stage == "look" then
		-- into this corner, and then into that one
		stand(g, "curious")
		local a = math.atan2(w.face.X, w.face.Z) + (if c.t < c.secs * 0.5 then 0.9 else -1.1) * dt * 2
		w.look_ = w.pos + Vector3.new(math.sin(a), 0, math.cos(a)) * 8 + UP * 2.4
		if c.t > c.secs then
			g.repath = 9
			stage(c, "rooms")
		end
	elseif c.stage == "out" then
		Brain.become(w, "stalk", "idle")
		w.look_, w.pace = nil, pace(g, 10)
		if not c.came or g.repath > 5 or (g.repath > 1.5 and not w.target) then
			c.came = c.came or w.pos
		end
		if not w.target or g.repath > 3 then
			-- out by the nearest way, and off a bit
			local best: Openings.State?, far = nil, 1e9
			for _, x in waysInto(c.house) do
				local d = flat(x.way.pos, w.pos)
				if x.o.kind == "door" and d < far then
					best, far = x, d
				end
			end
			if best then
				go(g, best.way.pos + outward(best) * 21)
			end
		end
		if c.t > 16 or (w.cell == 0 and not w.passing and (not w.target or flat(w.target, w.pos) < 2.5)) then
			if c.secs == 1 and w.cell == 0 then
				stage(c, "lurk", rng:NextNumber(9, 17))
			else
				leave(g)
			end
		end
	elseif c.stage == "lurk" then
		-- it hasn't gone anywhere
		stand(g, "curious")
		w.look_ = c.rooms[1].at + UP * 4
		if c.t > c.secs then
			leave(g)
		end
	end
end

-- It's getting light. Nobody's ever seen where it goes
PLANS.flee = function(g: Hunter, _dt: number)
	local w = g.w
	Brain.become(w, "stalk", "hunt")
	w.look_, w.prey, g.prey = nil, nil, nil
	w.pace = pace(g, 24)
	if not w.target or g.stuck > 0.8 then
		local best, most = w.pos, -1e9
		for _ = 1, 10 do
			local a, r = rng:NextNumber(0, 6.283), rng:NextNumber(90, 170)
			local at = w.pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			if Land.outside(at.X, at.Z) <= 0 and not Nav.close(at.X, at.Z, 3) then
				local s = People.clear(at) - flat(at, w.pos) * 0.2
				if s > most then
					best, most = at, s
				end
			end
		end
		go(g, round(best, 0, 6))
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
		-- whoever that was, it knows where they are now; however little while they've been back
		g.hp = w.hp
		local by = if w.prey then People.all[w.prey] else nil
		if by then
			began[by] = true
		end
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
	local r = g.grab
	if r and r.who and (r.who.player ~= whose or r.t > 1.1) then
		-- it's only got the one hand free
		r.sore += damage * (if where == "legL" or where == "legR" then 1.6 elseif where == "head" then 1 else 0.6)
		if r.sore > 24 then
			letGo(g, "hit")
			w.t = 0
			Brain.become(w, "stagger", "hunt")
			w.burst, g.repath = 1.2, 9
			set(g, "hunt")
			if g.left[where] == nil or g.left[where] > damage then
				return worth, 0, "stagger"
			end
		end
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

-- A kill cuts the trail across respawns. Use the dawn escape, then take
-- it off the map before the player wakes, even if it got stuck indoors.
local respite: {[Player]: number} = setmetatable({}, {__mode="k"}) :: any
function Wendigos.mourn(p: People.Person, w: Brain.Infected)
	local g = Wendigos.all[w.id]
	if not g or not table.find(People.list, p) then return end
	for _, q in People.list do
		if q.alive and not q.down then return end
	end
	local untilTime = os.clock() + SOLO.wendigoRest
	for _, q in People.list do respite[q.player] = untilTime end
	letGo(g, "gone")
	g.prey, g.call, g.at, g.sure, g.repath = nil, nil, nil, 0, 9
	w.prey, w.look_, w.target, w.way, w.leg = nil, nil, nil, nil, 1
	table.clear(w.legs)
	set(g, "flee")
	Brain.become(w, "stalk", "hunt")
	task.delay(5, function()
		if Wendigos.all[w.id] == g then
			Wendigos.all[w.id] = nil
			Brain.remove(w)
		end
	end)
end

function Wendigos.canRise(): boolean
	if next(Wendigos.all) then return false end
	for _, p in People.list do
		if os.clock() < (respite[p.player] or 0) then return false end
	end
	return true
end

-- Up it comes. Nothing, if there's one about already: the county can't feed two
function Wendigos.raise(at: Vector3, face: Vector3?): Hunter?
	if not Wendigos.canRise() then
		return nil
	end
	local w = Brain.spawn("wendigo", "wendigo", at, face, "rise")
	-- the more of you there are, the more there is of it
	w.hp = w.k.hp * (1 + 0.28 * math.max(0, #People.list - 1))
	local g: Hunter = {
		w = w, plan = "born", t = 0, secs = BORN, left = { legL = LEG, legR = LEG }, broken = { legL = false, legR = false }, prey = nil, at = nil, last = -99, sees = false, sure = 0,
		home = w.pos, looks = 0, repath = 9, cried = -99, called = clock + rng:NextNumber(30, 60), off = false, stuck = 0, hp = w.hp, born = clock, fell = 0,
		chose = -99, howl = 0, call = nil, shun = {}, drawn = clock + rng:NextNumber(14, 24), grab = nil, spare = 0, offAt = 0,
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

-- How far off it is from there. Nobody ought to come round at its feet
function Wendigos.far(at: Vector3): number
	local least = 1e9
	for _, g in Wendigos.all do
		least = math.min(least, flat(g.w.pos, at))
	end
	return least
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
			g.off, g.offAt = true, clock
		end
	end);
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, where: string, by: Player?)
		local g = Wendigos.all[id]
		if g then
			letGo(g, "dead")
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
	Brain.dread = nil
	for id, g in Wendigos.all do
		local w = g.w
		if not Brain.all[id] then
			letGo(g, "gone")
			Wendigos.all[id] = nil
			continue
		end
		g.t += dt
		Brain.dread = if g.plan == "born" or lame(g) == 2 then nil else w.pos -- (they're not so frightened of it once it's down)
		if g.off and g.plan ~= "flee" and g.plan ~= "haul" and g.plan ~= "reach" and clock - g.offAt > (if g.plan == "hunt" or g.plan == "rear" then 25 else 3) and w.state ~= "down" and w.state ~= "rise" and lame(g) < 2 then
			g.call, g.repath = nil, 9
			w.target = nil
			set(g, "flee")
		end
		g.sure = math.max(0, g.sure - dt * 0.1)
		g.stuck = if w.target and w.real.Magnitude < 1.6 and (w.state == "hunt" or w.state == "wander" or w.state == "stalk") then g.stuck + dt else 0
		if w.state == "rise" and lame(g) == 2 then
			-- not this time
			w.shock, w.t = 0, 0
			w.state, w.mood = "hunt", "hunt"
			g.repath = 9
		end
		if g.off and g.plan ~= "hunt" and g.plan ~= "rear" and People.clear(w.pos) > (if clock - g.offAt > 60 then 45 else 70) then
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
