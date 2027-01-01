--!strict
-- What the county does with the night. It never puts anything where you could see it arrive, and it never sends one
-- straight at you: they gather at the trees and wander in, and whether they find you is down to what you let them hear.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Day = require(Shared.Day)
local County = require(Shared.County)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Plans = require(Shared.Plans)
local Sea = require(Shared.Sea)
local Swell = require(Shared.Swell)
local Terms = require(Shared.Terms)
local Weather = require(Shared.Weather)
local Brain = require(script.Parent.Brain)
local Coroner = require(script.Parent.Coroner)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Pace = require(script.Parent.Pace)
local SOLO = Pace.SOLO
local Openings = require(script.Parent.Openings)
local Recorder = require(script.Parent.FlightRecorder)
local Town = require(script.Parent.Town)
local World = require(script.Parent.World)

-- A building with a knot in it. state: knot, siege, open, sealed. inside: how many the players have been told are in it
export type House = { id: number, knot: number, state: string, till: number, wave: number, inside: number }

local Director = { began = 0, hour = 17, day = 1, houses = {} :: { [number]: House }, calm = false, asleep = false, restless = false, called = false, emptied = 0, horned = 0, echoed = 0, tolled = 0, tolls = 0, belled = false, shift = 0, dawn = Instance.new("BindableEvent"), sealed = Instance.new("BindableEvent") }

local rng = Random.new()
local tick, gap, told, omen, walker = 0, 75, {} :: { [string]: any }, nil :: Brain.Infected?, nil :: Brain.Infected?
local rang = -1e3 -- when somebody last rang the church bell
local fired, firedAt = -1e3, Vector3.zero -- and when a gun last went off, and where
local lulled: { [Brain.Infected]: number } = {} -- the ones who've stopped because what was calling them has, and till when

-- The ones who never left the buildings of the town. They're only really there while somebody's near enough for it to
-- matter: which of them that is now, and which won't be getting up again
type Sleeper = { rest: World.Rest, as: Brain.Infected?, gone: boolean, name: string, since: number, stay: boolean, away: boolean? }
local sleepers: { Sleeper } = {}
local FRESH = { "fresh_denim", "fresh_fisher", "fresh_nurse", "fresh_waitress" }
local SET = { "resident_logger", "resident_farmer", "resident_teacher" }
local LOOKS: { [string]: { string } } = { fresh = FRESH, resident = SET, crusted = { "crusted_miller", "crusted_pumps" }, dowser = { "dowser_usher", "dowser_piano" }, doorman = { "doorman" } }
local FLAT = Vector3.new(1, 0, 1)
local DOORS = { harlan = true, sheriff = true, marsh = true, mill = true, hollis = true, clinic = true, church = true, bell = true, drug = true, bunkhouse = true, office = true, cannery = true, cottage = true, waiting = true, lock = true } -- where he'll fit through the front
local plansWith: { [number]: boolean } = {}
for i, plan in Plans do
	plansWith[i] = DOORS[plan.name] == true
end

-- Where: down on the Slip a good half of them went out on the boats
local country = Land.country
-- Is one of those somewhere the other could be roused from? The Point's part of the Slip while you can walk to it
local function together(a: Vector3, b: Vector3): boolean
	local x, y = country(a), country(b)
	return x == y or (Sea.now() < 0.8 and ((x == "slip" and y == "point") or (x == "point" and y == "slip")))
end

local function lookOf(kind: string, at: Vector3): string
	local list = LOOKS[kind]
	local where = country(at)
	if (where == "slip" or where == "point" or where == "landing") and rng:NextNumber() < 0.5 then
		if kind == "fresh" then
			return "fresh_fisher"
		elseif kind == "crusted" then
			return "crusted_pumps"
		end
	end
	return list[rng:NextInteger(1, #list)]
end
Director.lookOf = lookOf

-- Who comes out of the trees. The first night they're only people, more or less. After that it begins to show how long
-- they've had it: `since` is how many nights there have been before this one.
local function draw(dark: number, since: number): string
	local about: { [string]: number } = { crusted = 0, dowser = 0 }
	for _, w in Brain.all do
		if not w.dead and w.state ~= "still" and not w.k.apart then
			about[w.kind] = (about[w.kind] or 0) + 1
		end
	end
	local most = 1 + since // 3
	if since > 0 and about.crusted < most and rng:NextNumber() < math.min(0.17, 0.07 + 0.025 * since) then
		return "crusted"
	elseif since > 0 and dark > 0.3 and about.dowser < most and rng:NextNumber() < math.min(0.15, 0.07 + 0.02 * since) then
		return "dowser"
	end
	return if rng:NextNumber() < math.min(0.8, 0.28 + 0.14 * dark + 0.1 * since) then "fresh" else "resident"
end

local function inTown(p: Vector3): boolean
	return country(p) == "town"
end

local function wild(p: Vector3): boolean
	if Land.outside(p.X, p.Z) > 0 or Nav.close(p.X, p.Z, 1.4) then
		return false
	end
	local where = country(p)
	if where == "slip" or where == "point" or where == "landing" then
		local y = Land.height(p.X, p.Z)
		return y < 40 and Footing.deep(p, y) < 0.7
	end
	return where == "town" or (Land.height(p.X, p.Z) < 38 and Land.near(Land.creek, p.X, p.Z) > 9 and Land.yard(p.X, p.Z) > 0.6)
end

-- Where they hang about, down on the water
local HAUNTS: { [string]: { Vector3 } } = {
	slip = { Vector3.new(400, 0, 264), Vector3.new(446, 0, 266), Vector3.new(500, 0, 290), Vector3.new(556, 0, 262), Vector3.new(616, 0, 258), Vector3.new(478, 0, 336), Vector3.new(348, 0, 304), Vector3.new(436, 0, 196) },
	point = { Vector3.new(380, 0, 548), Vector3.new(396, 0, 534), Vector3.new(352, 0, 520) },
	-- (and up at Ellery: about the houses, and along under the trees)
	landing = { Vector3.new(-88, 0, -12), Vector3.new(-126, 0, -46), Vector3.new(-148, 0, 22), Vector3.new(-176, 0, 34), Vector3.new(-82, 0, -92), Vector3.new(-120, 0, -112), Vector3.new(-150, 0, -84), Vector3.new(-128, 0, 74), Vector3.new(-250, 0, 30) },
}
local function haunt(where: string): Vector3
	local list = HAUNTS[where] or HAUNTS.slip
	return list[rng:NextInteger(1, #list)]
end

-- the front door of a building: where it is, and which way is out
local function frontOf(id: number): (Vector3, Vector3)
	local s = Openings.by[id * 100 + 1]
	return Vector3.new(s.o.pos.X, World.houses[id].Position.Y, s.o.pos.Z), s.o.normal * (if s.o.b == 0 then 1 else -1)
end
Director.frontOf = frontOf

-- Would he fit through the front of it?
function Director.admits(id: number): boolean
	return World.houses[id] ~= nil and plansWith[id] == true
end

-- the building with a knot still in it, or just gone from it, that's nearest
local function calling(p: Vector3): (House?, number)
	local best: House? = nil
	local far = 1e9
	for id, h in Director.houses do
		local d = ((World.houses[id].Position - p) * FLAT).Magnitude
		if h.state ~= "sealed" and d < far and together(p, World.houses[id].Position) then
			best, far = h, d
		end
	end
	return best, far
end

-- can anybody see that far, to there?
local function seen(at: Vector3, close: number): boolean
	for _, x in People.list do
		if x.alive then
			local d = (x.pos - at).Magnitude
			if d < close or (d < 120 and Brain.clear(at + Vector3.new(0, 5, 0), x.eye) and People.dark < 0.7) then
				return true
			end
		end
	end
	return false
end

-- Is there nobody stood about on anybody's front step?
function Director.unseen(): boolean
	for id in Director.houses do
		if seen(frontOf(id), 9) then
			return false
		end
	end
	return true
end

-- There's only the one way on to Gannet Point. When the tide's over it they come up out of that
local LANDING = { Vector3.new(370, 0, 490), Vector3.new(369, 0, 484), Vector3.new(365, 0, 494), Vector3.new(368, 0, 477), Vector3.new(373, 0, 487) }
local function landing(): Vector3?
	local from = rng:NextInteger(1, #LANDING)
	for i = 1, #LANDING do
		local p = LANDING[(from + i) % #LANDING + 1]
		local at = Vector3.new(p.X, Land.height(p.X, p.Z), p.Z)
		if People.clear(at) > 38 and (Footing.deep(at, at.Y) > 2.4 or not seen(at, 38)) then
			return at
		end
	end
	return nil
end

-- somewhere out among the trees that nobody is looking at
local function treeline(near: Vector3, least: number, most: number): Vector3?
	if least > 0 and country(near) == "point" then
		return landing()
	end
	for _ = 1, 14 do
		local a, r = rng:NextNumber(0, 6.283), rng:NextNumber(least, most)
		local p = Vector3.new(near.X + math.cos(a) * r, 0, near.Z + math.sin(a) * r)
		if wild(p) then
			local at = Vector3.new(p.X, Land.height(p.X, p.Z), p.Z)
			if not seen(at, 62) then
				return at
			end
		end
	end
	return nil
end
Director.treeline = treeline

local function anyone(): any?
	local alive = {}
	for _, p in People.list do
		if p.alive then
			table.insert(alive, p)
		end
	end
	return if #alive > 0 then alive[rng:NextInteger(1, #alive)] else nil
end

function Director.say(where: string, lines: { string })
	Net.Tell:FireAllClients("radio", where, lines)
end

-- What there is to say about the sky, for the day ahead
local function forecast(t: number): { string }
	local b = Weather.next(t)
	if not b or b.from > t + Day.CYCLE * 0.8 then
		return {}
	end
	-- nobody's ever been told to expect rain at eleven minutes to ten
	local function about(at: number): string
		return Day.said(math.floor((Day.at(at)) * 2 + 0.5) / 2 % 24)
	end
	local out = { (if b.from <= t then "Rain" else "Rain from about " .. about(b.from)) .. (if b.from <= t then ", clearing by about " else ", and clearing by ") .. about(b.till) .. "." }
	if b.storm > 0 then
		table.insert(out, "There will be thunder. Thunder covers most things.")
	end
	return out
end

-- Which night it is, or was: the date turns at midnight, and the night doesn't
function Director.night(): number
	return if Director.hour > 12 then Director.day else Director.day - 1
end

-- As if that much longer had gone by, all in a moment
function Director.skip(secs: number)
	Director.began -= secs
	workspace:SetAttribute("Began", Director.began)
	Director.hour, Director.day = Day.at(workspace:GetServerTimeNow() - Director.began)
	Lighting.ClockTime = Director.hour
end

-- Nights before this one
local function nights(): number
	return if Director.hour > 12 then Director.day - 1 else math.max(0, Director.day - 2)
end

-- These are seconds of play, independent of the hours skipped in bed.
local alone: People.Person? = nil
local hurt, lastKill, quietUntil = false, -math.huge, 0

function Director.breathe()
	if #People.list == 1 then quietUntil = os.clock() + SOLO.breath end
end

function Director.putDown(by: Player?)
	if #People.list ~= 1 or People.list[1].player ~= by then return end
	local now = os.clock()
	if now - lastKill <= SOLO.pair then
		lastKill = -math.huge
		Director.breathe()
	else
		lastKill = now
	end
end

local function condition(p: People.Person?)
	if alone ~= p then
		alone, hurt, lastKill, quietUntil = p, false, -math.huge, 0
	end
	if p and p.alive then
		if p.hp > SOLO.recovered then
			hurt = false
		elseif p.hp < SOLO.hurt and not hurt then
			hurt = true
			Director.breathe()
		end
	end
end

function Director.busy(scriptedKnock: boolean?): boolean
	if #People.list ~= 1 then return false end
	-- Sleep schedules its own knock. Do not send a roamer or a Searcher as well.
	if Director.asleep and not scriptedKnock then return true end
	local p = People.list[1]
	local now = os.clock()
	if now < quietUntil or (p.hurtAt > 0 and now - p.hurtAt < SOLO.recent) then return true end
	for _, w in Brain.all do
		if w.dead or w.k.tame or w.state == "still" or w.state == "root" then continue end
		if w.prey == p.player and w.seen < SOLO.lostAfter and ((w.pos - p.pos) * FLAT).Magnitude <= SOLO.nearby then return true end
		if p.cell > 0 and (w.state == "bash" or w.state == "knock") and w.way and w.way.o.house == p.cell // 100 then
			return true
		end
	end
	return false
end

local function mayVisit(): boolean
	if #People.list ~= 1 then return true end
	return Director.night() >= SOLO.doorman and (Director.hour > 22 or Director.hour < 3) and not Director.busy(true)
end

-- Whoever's nearest to a house that's calling, and hasn't been called yet. The farther off they are, the later they set out
local function call(h: House): boolean
	local middle = World.houses[h.id].Position
	local best: Brain.Infected?, far = nil, 260
	for _, w in Brain.all do
		local d = ((w.pos - middle) * FLAT).Magnitude
		if d < far and not (w.dead or w.siege or w.leave or w.shift or w.queued or w == omen or w.kind == "doorman" or w.k.apart or lulled[w]) and together(w.pos, middle) then
			best, far = w, d
		end
	end
	if best then
		best.siege, best.home, best.drift = true, middle, middle
		if best.state == "still" then
			Brain.become(best, "wander", "idle")
		end
		h.wave += 1
	end
	return best ~= nil
end

-- The knot has been hit
function Director.strike(id: number, power: number, at: Vector3)
	local h = Director.houses[id]
	if not h or h.state ~= "knot" then
		return
	end
	h.knot -= power
	Noise.emit(at, 94, 1, nil, "knot")
	Net.Tell:FireAllClients("knot", id, math.max(0, h.knot), power)
	if h.knot <= 0 then
		h.state = "siege"
		h.till = os.clock() + 105
		h.wave = 0
		h.inside = -1
		gap = 14 -- a breath, to get your back against something
		Recorder.note(nil, "house", "knot broken, siege: " .. id)
		Net.Tell:FireAllClients("house", id, "siege", 105)
		World.fall(id)
		-- every one of them for a long way felt that go. The nearest are on their way already; the rest come one after another
		for _ = 1, #People.list do
			call(h)
		end
	end
end

function Director.seal(id: number): boolean
	local h = Director.houses[id]
	if h and h.state == "open" then
		h.state = "sealed"
		World.pack(id)
		People.beds[id] = World.knots[id].bed
		Net.Tell:FireAllClients("house", id, "sealed", 0)
		Recorder.note(nil, "house", "sealed: " .. id);
		(Director.sealed :: BindableEvent):Fire(id)
		return true
	end
	return false
end

-- Somebody kept this one before today: it's theirs from the start, and there's nothing in it but what somebody who got
-- here before them is looking at
function Director.keep(id: number): boolean
	local h = Director.houses[id]
	if not h or h.state ~= "knot" then
		return false
	end
	h.state, h.knot, h.till = "sealed", 0, 0
	World.fall(id)
	World.pack(id)
	People.beds[id] = World.knots[id].bed
	for _, w in Brain.all do
		if not w.dead and not w.k.lives and w.cell // 100 == id and People.clear(w.pos) > 40 then
			Brain.remove(w)
		end
	end
	for _, z in sleepers do
		if z.rest.house == id and z.as and not Brain.all[z.as.id] then
			z.as = nil
		end
	end
	Net.Tell:FireAllClients("house", id, "sealed", 0)
	return true
end

-- Everyone who's lying in wait in a stretch of country, there for certain, whether or not anybody's been near enough for it
-- to matter till now; and where each of them was lying
function Director.rouse(where: string): { [Brain.Infected]: World.Rest }
	local out: { [Brain.Infected]: World.Rest } = {}
	for _, z in sleepers do
		local h = Director.houses[z.rest.house]
		if not z.gone and not z.away and country(z.rest.at) == where and not (h and h.state == "sealed") then
			local as = z.as
			if not as then
				as = Brain.spawn(z.rest.kind, z.rest.look, z.rest.at, z.rest.face, "still")
				z.as = as
			end
			if as and not as.dead and as.state == "still" then
				out[as] = z.rest
			end
		end
	end
	return out
end

-- The ones who were lying in wait in the houses and won't be again: which, and since what day
function Director.laid(): { [string]: number }
	local out = {}
	for _, z in sleepers do
		if z.gone or (z.as and z.as.dead) then
			out[z.name] = z.since
		end
	end
	-- (and which night the horn was last sounded, and till when it's quiet for it)
	if Director.echoed > 0 then
		out.echo = Director.echoed -- (the first night there was a Repeater about)
	end
	if Director.tolled > 0 then
		out.toll = Director.tolled -- (and the first day the Bellwether was, and how often he has been)
		out.tolls = Director.tolls
	end
	if Director.horned > 0 then
		out.horn = Director.horned
		out.quiet = math.ceil(Director.emptied)
	end
	return out
end

-- at: what time it is, in seconds since the county's clock started
function Director.lay(gone: { [string]: number }, at: number?)
	Director.horned = gone.horn or 0
	Director.echoed = gone.echo or 0
	Director.tolled, Director.tolls = gone.toll or 0, gone.tolls or 0
	if gone.quiet and gone.quiet > (at or 0) then
		Director.empty(gone.quiet)
	end
	for _, z in sleepers do
		local since = gone[z.name]
		if since then
			z.gone, z.since = true, since
			if z.as then
				Brain.remove(z.as)
				z.as = nil
			end
		end
	end
end

-- A house nobody's kept doesn't stay empty
local function stir(day: number)
	for _, z in sleepers do
		local h = Director.houses[z.rest.house]
		if z.gone and day - z.since >= 2 and not (h and h.state == "sealed") and rng:NextNumber() < 0.34 then
			z.gone = false
		end
	end
end

-- Somebody's rung it. Everything in the town that can walk is on its way to the church
function Director.ring(who: Player?)
	if os.clock() - rang < 7 then
		return
	end
	rang = os.clock()
	Noise.emit(Town.bell, 128, 0, nil, "bell")
	Net.Tell:FireAllClients("bell")
	Recorder.note(who, "bell", "")
	gap = math.min(gap, 5)
end

-- The horn's gone, and it's as good as empty out there for a while (Horn). till: in seconds since the county's clock started,
-- so that sleeping through it counts. The ones who were lying in wait have got up and gone with the rest
function Director.empty(till: number)
	Director.emptied = till
	for _, z in sleepers do
		z.away = not (Brain.KINDS[z.rest.kind] and Brain.KINDS[z.rest.kind].blind)
	end
end

function Director.quiet(): boolean
	return Director.emptied > 0 and Director.began ~= 0 and workspace:GetServerTimeNow() - Director.began < Director.emptied
end

-- A gun. Everything with ears has heard it already (Noise); this is the ones who weren't near enough to be anywhere yet
function Director.shot(at: Vector3)
	if #People.list == 1 then return end
	fired, firedAt = os.clock(), at
	gap = math.min(gap, 11)
end

-- off you go
local function send(w: Brain.Infected)
	w.siege, w.leave, w.prey, w.sure = false, true, nil, 0
	w.way, w.target, w.legs, w.leg = nil, nil, {}, 1
	w.home = w.pos
	-- the way it was already going, if it was going; off to one side if it was in the house. Never down the road: that's
	-- the way you'd be coming
	local out, far = Vector3.zero, 1e9
	for _, h in World.houses do
		local d = (w.pos - h.Position) * FLAT
		if d.Magnitude < far then
			out, far = d, d.Magnitude
		end
	end
	local where = country(w.pos)
	if where == "point" then
		-- there's only one way off, and nothing says it has to be dry
		w.drift = Vector3.new(369, 0, 478)
		Brain.become(w, "wander", "idle")
		w.burst = 0.3
		return
	elseif where == "landing" then
		-- up under the trees, and not into the river
		w.drift = w.pos + Vector3.new(-150, 0, rng:NextNumber(-60, 60))
		Brain.become(w, "wander", "idle")
		w.burst = 0.3
		return
	elseif where == "town" or where == "slip" then
		-- between the buildings, and away east or west
		local middle = if where == "town" then Land.TOWN.X else 500
		w.drift = w.pos + Vector3.new(if w.pos.X > middle then 150 else -150, 0, if where == "town" then rng:NextNumber(-60, 60) else rng:NextNumber(-50, 10))
		Brain.become(w, "wander", "idle")
		w.burst = 0.3
		return
	end
	if far < 34 or w.kind == "doorman" then
		out = Vector3.new(if out.X > 4 or (out.X > -4 and rng:NextNumber() < 0.5) then 1 else -1, 0, rng:NextNumber(-0.5, 0.3))
	end
	w.drift = w.pos + out.Unit * 260
	Brain.become(w, "wander", "idle")
	w.burst = 0.3
end

-- What was calling it has stopped. So does it, and then it goes
function Director.enough(w: Brain.Infected)
	if w.kind == "doorman" then
		send(w)
		return
	end
	w.siege = false
	Brain.lull(w)
	lulled[w] = os.clock() + rng:NextNumber(3, 4.2)
end

-- He won't be coming on his own account, on a night like this one
function Director.tonight()
	told["door" .. Director.night()] = true
end

-- Nothing here, then: it walks off, away from a place
local function forget(w: Brain.Infected, at: Vector3)
	local out = (w.pos - at) * FLAT
	out = CFrame.Angles(0, rng:NextNumber(-0.7, 0.7), 0):VectorToWorldSpace(if out.Magnitude > 1 then out.Unit else w.face)
	w.prey, w.sure, w.interest, w.look_ = nil, 0, 0, nil
	Brain.become(w, "wander", "idle")
	w.home = at + out * rng:NextNumber(24, 34)
	w.drift = at + out * rng:NextNumber(60, 90)
	w.burst = rng:NextNumber(4, 8)
	Brain.go(w, w.home)
end

-- Somebody's lying there not moving. Whatever comes to look stands over them for a bit, and goes away again
local function sniff(p: People.Person)
	for _, w in Brain.all do
		if not w.dead and not w.siege and not w.leave and w.cell == 0 and w.kind ~= "doorman" and not w.k.apart and (w.state == "curious" or w.state == "wander") and not w.target then
			if ((w.pos - p.pos) * FLAT).Magnitude < 15 and w.sure < 0.5 and w.t > w.burst + 1.2 + (w.seed % 7) * 0.35 then
				forget(w, p.pos)
			end
		end
	end
end

-- Somebody's down but not dead, and has stopped moving: whatever did it stops caring. It'll look about for a moment, find
-- whoever's still making a noise, or go. The Doorman has done what he came for.
function Director.faint(player: Player, at: Vector3)
	gap = math.max(gap, 18)
	for _, w in Brain.all do
		if not w.dead and w.prey == player and not w.k.apart then
			if w.kind == "doorman" then
				if not w.leave and (w.pos - at).Magnitude < 12 then
					send(w)
					Recorder.note(player, "doorman", "took one")
				end
			else
				w.prey, w.sure, w.interest, w.look_ = nil, 0, 0, nil
				w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
				Brain.become(w, "curious", "curious")
				w.burst = rng:NextNumber(0.8, 2)
			end
		end
	end
end

-- Somebody's dead. Whatever did it has nothing left here to want: it loses the thread and wanders off, and nothing
-- else turns up for a while. The Doorman only ever takes one.
function Director.mourn(player: Player, at: Vector3)
	gap = math.max(gap, 45)
	for _, w in Brain.all do
		if w.kind == "doorman" then
			if not w.dead and not w.leave and w.prey == player and (w.pos - at).Magnitude < 12 then
				send(w)
				Recorder.note(player, "doorman", "took one")
			end
		elseif not w.dead and not w.siege and not w.k.apart then
			if w.prey == player then
				w.prey, w.sure, w.interest = nil, 0, 0
			end
			local out = (w.pos - at) * FLAT
			if out.Magnitude < 70 and w.state ~= "still" and w.cell == 0 then
				w.home = w.pos
				w.drift = at + (if out.Magnitude > 1 then out.Unit else Vector3.xAxis) * rng:NextNumber(110, 170) + Vector3.new(rng:NextNumber(-50, 50), 0, rng:NextNumber(-50, 50))
			end
		end
	end
end

-- Somebody's about to come round in a house they've kept. Whatever was in there with them has had the time to lose
-- interest and find its own way out, and it's off among the trees by now: unless there's somebody else on their feet who
-- would have had to see it go
function Director.hush(player: Player, bed: Vector3)
	local id = Nav.cell(bed) // 100
	for _, w in Brain.all do
		if not w.dead and not w.k.apart and ((id > 0 and w.cell // 100 == id) or ((w.pos - bed) * FLAT).Magnitude < 40) then
			local seen = false
			for _, p in People.list do
				local d = (p.pos - w.pos).Magnitude
				if p.player ~= player and p.alive and (d < 30 or (d < 120 and Brain.clear(w.pos + Vector3.new(0, 5, 0), p.eye))) then
					seen = true
				end
			end
			local to = if seen then nil else treeline(bed, 64, 104)
			if to then
				Brain.place(w, to)
				if not w.carrying then -- what you had on you doesn't go far
					send(w)
				end
			end
		end
	end
end

-- The evening starts when somebody's there to see it; or it carries on from where whoever that is left it
function Director.open(day: number?, hour: number?)
	if Director.began ~= 0 then
		return
	end
	local d, h = day or 1, hour or 17
	Director.began = workspace:GetServerTimeNow() - Day.when(d, h)
	Director.day, Director.hour = d, h
	workspace:SetAttribute("Began", Director.began)
	if d > 1 or h > 17.6 then
		-- none of what's already been said is said again
		told.first = true
		for i = 1, d do
			told["dusk" .. i] = i < d or h > 18.6
			told["dawn" .. i] = i < d or h > 5.6
		end
	end
	if d > 1 then
		-- and the first two you ever met aren't waiting in the road
		if omen then
			Brain.remove(omen :: Brain.Infected)
			omen = nil
		end
		if walker then
			Brain.remove(walker :: Brain.Infected)
			walker = nil
		end
	end
end

function Director.start()
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, _where: string, by: Player?)
		local w = Brain.all[id]
		if by and w and not w.k.tame then Director.putDown(by) end
	end)
	for id in World.knots do
		Director.houses[id] = { id = id, knot = 170, state = "knot", till = 0, wave = 0, inside = -1 }
	end
	local function sleeper(r: World.Rest, stay: boolean): Sleeper
		local z: Sleeper = { rest = r, as = nil, gone = false, name = string.format("r%d:%d,%d", r.house, math.round(r.at.X), math.round(r.at.Z)), since = 1, stay = stay }
		table.insert(sleepers, z)
		return z
	end
	for _, r in World.rest do
		sleeper(r, false)
	end
	if County.land() ~= "coast" then
		told.first = true -- (and there's no car)
		Coroner.start()
		return
	end
	-- who's been in the farmhouse the whole time
	local h = World.houses[1]
	for _, r in {
		{ house = 1, kind = "resident", look = "resident_farmer", at = h * Vector3.new(-11.6, 0, -10.2), face = h:VectorToWorldSpace(Vector3.new(-0.95, 0, -0.3)) }, -- facing it
		{ house = 1, kind = "resident", look = "resident_teacher", at = h * Vector3.new(13, 0, 9), face = -h.RightVector },
		{ house = 1, kind = "fresh", look = "fresh_waitress", at = h * Vector3.new(14.5, 0, -9), face = h.LookVector },
	} :: { World.Rest } do
		local z = sleeper(r, true)
		z.as = Brain.spawn(r.kind, r.look, r.at, r.face, "still")
	end
	-- one in the road before the bridge, and one that only wants to be seen
	local p = World.onRoad(262)
	walker = Brain.spawn("resident", "resident_logger", Vector3.new(p.X + 3, 0, p.Z), Vector3.new(0, 0, -1), "wander");
	(walker :: Brain.Infected).home = Vector3.new(p.X, 0, p.Z)
	local q = World.onRoad(296)
	omen = Brain.spawn("resident", "resident_farmer", Vector3.new(q.X - 46, 0, q.Z - 12), Vector3.new(1, 0, 0.6), "still");
	Coroner.start()
end

-- Him, on his way to a front door
local function visitor(id: number, at: Vector3): Brain.Infected
	local door, out = frontOf(id)
	local w = Brain.spawn("doorman", "doorman", at, -out, "wander")
	w.siege, w.post, w.home, w.drift = true, id, World.houses[id].Position, World.houses[id].Position
	-- straight up to it
	Brain.become(w, "hunt", "idle")
	Brain.go(w, door - out * 6)
	return w
end
Director.visitor = visitor

-- He's nearly there already: he came up the path while everybody was asleep
function Director.knock(id: number): Brain.Infected?
	local night = "door" .. Director.night()
	if told[night] or not plansWith[id] or not mayVisit() then
		return nil
	end
	local door, out = frontOf(id)
	local sent = visitor(id, Footing.clear(door + out * 13, Vector3.zero, 0, 2))
	told[night] = true
	return sent
end

function Director.step(dt: number)
	tick += dt
	if tick < 0.5 then
		return
	end
	local s = tick
	tick = 0
	if Director.began == 0 then
		return
	end
	local t = workspace:GetServerTimeNow() - Director.began
	local hour, day = Day.at(t)
	Director.hour, Director.day = hour, day
	Lighting.ClockTime = hour
	local dark = Day.dark(hour)
	People.dark = dark
	People.night = if hour < 12 then day - 1 else day -- (which night it is, or is going to be)
	-- wind by day, the Hum by night; both hide small sounds, and the Hum hides more as it thickens
	Noise.floor = 29 + 3 * (1 - dark) + 4 * Day.hum(hour) + 2 * math.noise(t * 0.05, 3.3, 0)
	Brain.dark = dark
	Brain.aggression = Pace.quick(day)
	Brain.patience = math.max(0.6, 1.25 - 0.2 * (day - 1)) -- they get bolder
	Brain.harm = (if day == 1 and #People.list < 2 and dark < 0.6 then 0.75 else 1) * Terms.k("hard") -- the first evening, on your own, is for learning
	local crew, since = #People.list, Pace.tide(nights())
	local solo = crew == 1
	condition(if solo then People.list[1] else nil)
	if crew == 0 then
		-- with nobody there it waits, exactly as it is
		Director.began += s
		workspace:SetAttribute("Began", Director.began)
		for _, h in Director.houses do
			h.till += s
		end
		return
	end

	-- the voice on the emergency band
	if t > 7 and not told.first then
		told.first = true
		local lines = { "This is the emergency band for Marrow County.", "If you can hear this, you are making noise.", "Go inside. Board what you can. Keep your hands off the walls after dark." }
		table.move(forecast(t), 1, 2, #lines + 1, lines)
		table.insert(lines, "This message will repeat.")
		Director.say("car", lines)
	end
	if hour > 5.6 and hour < 8 and told["dusk" .. day - 1] and not told["dawn" .. day] then
		told["dawn" .. day] = true
		local lines = { "This is the emergency band for Marrow County. Good morning." }
		local said, v = Coroner.dawn(day)
		table.move(said, 1, #said, 2, lines)
		local coast = County.land() == "coast"
		for _, x in Sea.turns(day) do
			if coast and x.low and x.hour > hour then
				table.insert(lines, "Low water at Gannet Point is at " .. Day.said(x.hour) .. ". Stay off the bar.")
				break
			end
		end
		table.move(forecast(t), 1, 2, #lines + 1, lines)
		if not coast then
			table.insert(lines, "Ellery Landing is closed. There is no boat. If you are in a line, step out of it.")
		elseif day == 2 then
			-- (it's from today that there are Standers)
			table.insert(lines, "If you walk the forest road, count the dead trees. Count them again on the way back.")
			table.insert(lines, "If you are cutting wood, look up first.")
		elseif day == 3 then
			-- (and from this morning, whoever's kept the farmhouse isn't the only one living in it)
			table.insert(lines, "If your house has been quiet, ask yourself who's been listening. Sit with your back to a wall.")
		end
		if Director.echoed == day - 1 then
			table.insert(lines, "If you heard yourself outside last night, that was not you. Do not answer it. It only has what you give it.")
		end
		if coast and Director.tolled == day - 1 then
			table.insert(lines, "There is a bell walking the county roads. The people behind it are not a procession. Do not join it. If it rings, stand still until it has finished with you.")
		end
		if coast and Director.horned == day - 1 then
			table.insert(lines, "Somebody sounded the fog signal at Gannet Point last night. Whoever you are, they all came to hear it.")
		end
		local said_ = Swell.said(day)
		if said_ then
			table.insert(lines, said_)
		end
		table.insert(lines, "The county thanks you for your quiet.")
		Director.say("house", lines)
		Recorder.note(nil, "dawn", table.concat(said, " ") .. (if v.learnt then string.format(" [%s, %d]", v.learnt, v.level) else ""))
		stir(day);
		(Director.dawn :: BindableEvent):Fire(day)
	end
	if hour > 18.6 and not told["dusk" .. day] then
		told["dusk" .. day] = true
		Net.Tell:FireAllClients("dusk", day)
	end

	for _, p in People.list do
		if p.down then
			sniff(p)
		end
	end

	-- the one at the edge of the trees leaves when it's been seen
	if omen then
		local o = omen :: Brain.Infected
		if o.dead or not Brain.all[o.id] then
			omen = nil
		else
			for _, p in People.list do
				local d = ((p.pos - o.pos) * FLAT).Magnitude
				if d < 66 and o.state == "still" then
					Brain.become(o, "wander", "idle")
					o.leave, o.drift, o.home, o.burst = true, o.pos + Vector3.new(-120, 0, -20), o.pos, 0.2
					Recorder.note(p.player, "omen", "")
				elseif o.leave and d > 105 then
					Brain.remove(o)
					omen = nil
					break
				end
			end
		end
	end

	local hushed = Director.quiet()
	-- the ones who never left: there when somebody's near, and gone again once nobody is
	for _, z in sleepers do
		local as = z.as
		if z.away then
			-- it's walked off with the others. It'll be back where it was by the time anybody comes to look
			if as and as.dead then
				z.as, z.away, z.gone, z.since = nil, false, true, day
			elseif as and Brain.all[as.id] then
				continue
			else
				z.as = nil
				if not hushed and People.clear(z.rest.at) > 90 then
					z.away = false
				end
			end
		elseif as and (as.dead or not Brain.all[as.id]) then
			z.as, z.gone, z.since = nil, true, day
		elseif not z.gone and not (Director.houses[z.rest.house] and Director.houses[z.rest.house].state == "sealed") then
			local near = 1e9
			for _, p in People.list do
				near = math.min(near, ((p.pos - z.rest.at) * FLAT).Magnitude)
			end
			if not as and near < 130 and os.clock() > Director.shift then
				z.as = Brain.spawn(z.rest.kind, z.rest.look, z.rest.at, z.rest.face, "still")
			elseif as and near > 190 and as.state == "still" and not z.stay then
				Brain.remove(as)
				z.as = nil
			end
		end
	end

	-- how many ought to be about. One that's got into your kitchen is still about: nothing's sent to replace it. The ones
	-- standing in the dark in the farmhouse count for something too, since sooner or later you'll wake them; in the town
	-- there's one behind every door, and they hardly count at all
	-- (two people can have a house each to hold: then it's whichever's had fewer come to it)
	local held: House? = nil
	for _, h in Director.houses do
		if h.state == "siege" and not (held and held.wave <= h.wave) then
			held = h
		end
	end
	local living, about, coming = 0, 0, 0
	for _, w in Brain.all do
		if not w.dead and not w.k.apart then
			living += 1
			if w ~= omen and not (w.queued and w.state == "still") then
				about += if solo and w.kind == "doorman" then 2 elseif w.state ~= "still" then 1 elseif inTown(w.pos) then 0.1 else 0.5
			end
			if held and w.state ~= "still" and w.siege then
				coming += 1
			end
		elseif solo and not w.dead and w.prey == People.list[1].player
			and (w.kind == "searcher" or w.kind == "stander" or w.kind == "wendigo" or w.kind == "climber" or w.kind == "repeater" or w.kind == "bellwether") then
			about += 1
		end
	end
	local want = Pace.want(crew, since, dark)
	local bell = os.clock() - rang < 75
	local p = anyone()
	local where = if p then country(p.pos) else ""
	if where == "town" then
		want += if bell then 6 else 1
	elseif where == "slip" then
		want += if dark > 0.5 then 1 else 0
	elseif where == "point" then
		want = math.min(want, 2 + since // 2) -- it's a small place, with one way in
	elseif where == "landing" then
		want = math.min(want, 3 + since // 3) -- so's this, and there's a line of them in it already (Queue)
	end
	Brain.most, Brain.gunMost = Pace.wakes(crew, since, want)
	local shot = not solo and os.clock() - fired < 70
	local many = Terms.k("many")
	if shot then
		want += Pace.shot(crew, dark)
	end
	local room = 38
	if held then
		local most, all = Pace.crowd(crew, since)
		want, about = if held.wave < Pace.times(all, many) then most else 0, coming
	end
	if many ~= 1 then
		want = Pace.times(want, many)
		Brain.most, Brain.gunMost = Pace.times(Brain.most, many), Pace.times(Brain.gunMost, many)
		room = if many > 1 then 48 else room
	end
	if solo and not held and about >= want then
		-- Start the replacement wait when a place opens, even after a long fight.
		gap = math.max(gap, SOLO.rest)
	else
		gap -= s * many * (if held then 3 elseif bell and where == "town" then 5 else 1)
	end
	local pause = solo and (Director.asleep or (not held and os.clock() < quietUntil))
	if hushed and not held then
		want = math.floor(want * 0.34) -- there's always one that didn't go
	end
	if Director.calm or Director.called or (Brain.swell and not held) then want = 0 end
	if not pause and gap <= 0 and held and about < want and call(held) then
		gap = rng:NextNumber(24, 48)
	elseif not pause and gap <= 0 and about < want and living < room and p and not (where == "slip" and not held and os.clock() < Director.shift) then
		local at = treeline(p.pos, 82, 128)
		if at then
			local kind = draw(dark, since)
			local w = Brain.spawn(kind, lookOf(kind, at), at, p.pos - at, "wander")
			-- a knot draws most of them; the rest are only passing
			local h, far = calling(at)
			if shot and not held and (at - firedAt).Magnitude < 260 then
				w.drift = firedAt + Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
			elseif inTown(at) then
				w.drift = if bell then Town.bell elseif h and far < 160 and rng:NextNumber() < 0.45 then World.houses[h.id].Position else Land.TOWN + Vector3.new(rng:NextNumber(-120, 120), 0, rng:NextNumber(-14, 14))
			elseif where == "slip" or where == "point" or where == "landing" then
				w.drift = if h and far < 170 and rng:NextNumber() < 0.4 then World.houses[h.id].Position else haunt(country(at))
			else
				w.drift = if h and rng:NextNumber() < 0.6 then World.houses[h.id].Position elseif (not solo or Director.houses[1].state ~= "sealed") and rng:NextNumber() < 0.3 then World.houses[1].Position else World.onRoad(rng:NextNumber(40, 300))
			end
			if held then
				held.wave += 1
				w.siege, w.home = true, World.houses[held.id].Position
				Brain.become(w, "hunt", "hunt")
				Brain.go(w, World.houses[held.id].Position)
			end
			gap = if shot then rng:NextNumber(12, 24) else rng:NextNumber(24, 48)
		else
			gap = 3
		end
	end
	-- the Doorman comes once a night, to the front of whatever house somebody's in
	local night = "door" .. Director.night()
	if p and dark > 0.95 and (hour > 23.2 or hour < 3) and not told[night] and not Director.calm and not Brain.swell and not Director.asleep and not held and p.cell > 0 and mayVisit() then
		local id = p.cell // 100
		local h = Director.houses[id]
		if World.houses[id] and plansWith[id] and not (h and os.clock() < h.till + 45) then
			local door, out = frontOf(id)
			visitor(id, (if where == "point" then landing() else treeline(door + out * 46, 0, 34)) or door + out * 50)
			told[night] = true
			Recorder.note(p.player, "doorman", "sent to " .. id)
		end
	end

	-- a house that's been opened
	for _, h in Director.houses do
		if h.state == "siege" then
			local middle = World.houses[h.id].Position
			local inside = 0
			for _, w in Brain.all do
				if not w.dead and not w.k.lives and w.cell // 100 == h.id then
					inside += 1
				end
				if w.state ~= "still" and not (w.dead or w.siege or w.leave or w.shift or w.called or w.led or w == omen or w.k.apart) and ((w.pos - middle) * FLAT).Magnitude < 45 then
					-- it was in there with you already, or it's come to see what the noise is. Either way, that's one of them
					w.siege, w.home = true, middle
					h.wave += 1
				end
			end
			if os.clock() > h.till then
				if inside == 0 then
					h.state = "open"
					Net.Tell:FireAllClients("house", h.id, "open", 0)
					Recorder.note(nil, "house", "held: " .. h.id)
					-- whatever was calling them has stopped. So do they, every one of them at the same moment
					for _, w in Brain.all do
						if w.siege and not w.swell and not w.dead and w.kind ~= "doorman" and w.home == middle then
							w.siege = false
							Brain.lull(w)
							lulled[w] = os.clock() + rng:NextNumber(3, 4.2)
						end
					end
				elseif h.inside ~= inside then
					h.inside = inside
					Net.Tell:FireAllClients("house", h.id, "inside", inside)
				end
			end
		end
	end
	-- and then they turn round and go. Not the ones you've woken since, till they've lost you again
	for w, till in lulled do
		if w.dead or not Brain.all[w.id] or os.clock() > till + 40 then
			lulled[w] = nil
		elseif os.clock() > till and not (w.prey and w.seen < 2.5) and (w.state == "still" or w.state == "hunt" or w.state == "wander" or w.state == "curious" or w.state == "bash") then
			lulled[w] = nil
			send(w)
		end
	end

	-- clearing up: what's far off and forgotten, and the dead once nobody's near
	for _, w in Brain.all do
		local near = 1e9
		for _, p in People.list do
			near = math.min(near, ((p.pos - w.pos) * FLAT).Magnitude)
		end
		if w.dead then
			w.t += s
			if w.t > 240 or (w.t > 80 and near > 45) or (Brain.swell and w.t > 25 and near > 24 and not seen(w.pos, 34)) then
				Brain.remove(w)
			end
		elseif w.k.apart then
			continue -- it keeps its own hours
		elseif w.leave and w.cell == 0 and near > 45 and country(w.pos) == "point" and not seen(w.pos, 45) then
			Brain.remove(w)
		elseif w.cell == 0 and w ~= omen and not w.carrying and not w.shift and not w.led and not w.queued and near > (if w.called then 460 elseif w.leave and dark > 0.7 then 105 else 185) and w.state ~= "hunt" then
			Brain.remove(w)
		elseif w.kind == "doorman" and w.state == "bash" and w.t > 19 then
			-- held out long enough: it isn't worth his while tonight
			send(w)
			Recorder.note(nil, "doorman", "gave up")
		elseif w.kind == "doorman" and not w.leave and w.cell > 0 and w.state ~= "attack" and w.state ~= "bash" then
			-- he looks in the rooms, and if you're not in them, he goes back the way he came
			if w.came == 0 then
				w.came = os.clock()
			elseif os.clock() - w.came > (if w.seen > 9 then 34 else 75) then
				send(w)
				Recorder.note(nil, "doorman", "left")
			end
		elseif dark < 0.3 and hour > 5.6 and hour < 16 and not w.leave then
			-- they thin out with the light, and he never stays for it
			if w.kind == "doorman" or (w.cell == 0 and w.state == "wander" and not w.siege and not w.led and living > want + 3) then
				send(w)
			end
		end
	end
end

return Director
