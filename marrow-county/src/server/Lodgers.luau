--!strict
-- Lodgers. There can be one in any house worth keeping, folded flat behind the plaster, and it was there before you were.
-- The rest of them come for noise. This comes for the want of it: sit still for long enough, and the paper lifts along the
-- bottom of a wall. It goes about on its hands and feet, and gets behind you, and puts its hands over your eyes. It can't
-- bear to be looked at, and it can't bear a noise, and either sends it back into whichever wall's nearest. So every one you
-- open leaves it one fewer; and when nobody's in, it goes through your things.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Hash = require(Shared.Hash)
local Lodger = require(Shared.Lodger)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Acoustics = require(Shared.Acoustics)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Flares = require(script.Parent.Flares)
local Footing = require(script.Parent.Footing)
local Hollows = require(script.Parent.Hollows)
local Home = require(script.Parent.Home)
local Loot = require(script.Parent.Loot)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local World = require(script.Parent.World)

-- place: the wall it's in, or the one it came out of or is on its way to. plan: what it's about, and t, for how long
export type Guest = {
	w: Brain.Infected, house: number, place: Hollows.Place, plan: string, t: number, secs: number, prey: People.Person?,
	sat: number, want: number, -- how long somebody's been in there with it; and how long it has to have been quiet
	last: number, din: number, -- when it last heard anything, and how much of it there's been just lately
	after: number, peep: number, coming: boolean, -- when it may next come out, or look out; and whether it's only looking
	stop: number, wait: number, beside: number, repath: number, -- it stops now and then on its way, to listen
	pull: number, wrenched: number, bite: number, cried: number, -- how much of a struggle they're putting up
	blows: number, swung: boolean, hp: number,
	empty: number, robbed: boolean, next: number, -- how long there's been nobody in, and what it's done about it
	stage: number, shut: boolean, goal: Vector3?, -- somebody's asleep: how near it's got, whether it can move just now, and where to
}

local Lodgers = {
	all = {} :: { [number]: Guest }, PULL = 1.7, -- PULL: so many seconds of pulling, and it's off you
	dragged = nil :: ((People.Person) -> ())?, -- they were lying down, and they aren't now (Sleep)
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local HUSH = 41 -- anything louder than that isn't quiet
local WIDE, HIGH = 1.15, 0.66 -- half of what's on most people's screens (tangents)
local FAST = 15
local rng = Random.new()
local clock, slow = 0, 0
local vacant: { [number]: number } = {} -- houses that have been rid of one, and how many days in that was
local settled: { [number]: boolean } = {} -- it's been decided whether there's one there
local dawns: { number } = {}

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Whole nights there have been before now
local function days(): number
	return if Director.hour >= 5.5 then Director.day - 1 else math.max(0, Director.day - 2)
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 0.05 then f.Unit else or_
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function ahead(p: People.Person): Vector3
	return unit(p.gaze, unit(p.root.CFrame.LookVector, Vector3.zAxis))
end

-- on their feet, and here long enough to have got their bearings
local function fair(p: People.Person): boolean
	return p.alive and not p.down and not p.ghost and People.all[p.player] == p and os.clock() - p.bornAt > 8
end

-- Who's in there with it
local function tenants(house: number): { People.Person }
	local list: { People.Person } = {}
	for _, p in People.list do
		if p.cell // 100 == house and fair(p) then
			table.insert(list, p)
		end
	end
	return list
end

-- How far off in there you'd know it for what it is
local function far(p: People.Person, at: Vector3): number
	if People.dark < 0.55 or p.light or p.flare then
		return 60
	end
	for _, f in Flares.all do
		if (f.light.at - at).Magnitude < 22 then
			return 60
		end
	end
	-- there's a lamp where you live
	local k = World.knots[p.cell // 100]
	return if k and k.chest and (k.chest.Position - at).Magnitude < 17 then 40 else 10
end

-- Who can see something that high stood there, if anybody can. close: only if they're looking right at it
local function seen(at: Vector3, high: number, close: boolean?): People.Person?
	for _, p in People.list do
		if p.alive and not p.down and not (p.bed and not p.bed.eyes) then
			local d = at + UP * (high / 2) - p.eye
			local z = d:Dot(p.gaze)
			if z > 0.4 and d.Magnitude < far(p, at) then
				local right = p.gaze:Cross(UP)
				right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
				local x, y = math.abs(d:Dot(right)), math.abs(d:Dot(right:Cross(p.gaze)))
				local inside = if close then x < z * 0.34 + 0.4 and y < z * 0.4 + high / 2 else x < z * WIDE + 0.4 and y < z * HIGH + high * 0.4
				if inside and Brain.clear(p.eye, at + UP * high * 0.7) then
					return p
				end
			end
		end
	end
	return nil
end

-- Rain on the roof, or thunder, or something running: it isn't ever quiet with that going on
local function masked(house: number): boolean
	Noise.sky()
	if Noise.drops > 0.33 or Noise.mask > 45 then
		return true
	end
	for _, s in Noise.steady do
		if s.house == house then
			return true
		end
	end
	return false
end

function Lodgers.of(house: number): Guest?
	for _, g in Lodgers.all do
		if g.house == house then
			return g
		end
	end
	return nil
end

local function set(g: Guest, plan: string, secs: number?)
	g.plan, g.t, g.secs = plan, 0, secs or 0
end

local function hatch(g: Guest, what: string, secs: number)
	Net.Tell:FireAllClients("hatch", g.w.id, g.place.id, what, secs)
end

-- Not going anywhere
local function still(g: Guest, mood: string)
	local w = g.w
	Brain.become(w, "root", mood)
	w.vel, w.slide, w.pace = Vector3.zero, Vector3.zero, 0
	w.legs, w.leg, w.target, w.passing = {}, 1, nil, false
end

-- In the wall, and there's an end of it for now
local function tuck(g: Guest, rest: number)
	local w = g.w
	still(g, "root")
	w.pos, w.face, w.cell, w.look_ = g.place.at.Position, g.place.at.LookVector, Nav.cell(g.place.front), nil
	g.prey, g.coming, g.blows, g.swung, g.beside, g.din = nil, false, 0, false, 0, 0
	w.prey, w.shock = nil, 0
	g.after, g.peep, g.want = clock + rest, clock + rng:NextNumber(14, 30), rng:NextNumber(11, 15)
	g.hp = w.hp
	set(g, "in")
end

local bolt: (g: Guest, why: string, except: Hollows.Place?) -> ()

-- There's nothing else for it
local function fight(g: Guest, p: People.Person?)
	local w = g.w
	local best, near = p, 1e9
	if not best then
		for _, q in tenants(g.house) do
			local d = flat(q.pos, w.pos)
			if d < near then
				best, near = q, d
			end
		end
	end
	g.prey = best
	set(g, "fight")
	w.passing = false
	w.cell = Nav.near(w.pos)
	if best then
		w.prey, w.look_, w.repath, w.seen = best.player, best.eye, 9, 0
		Brain.become(w, "hunt", "hunt")
	else
		still(g, "froze")
	end
end

-- Away, as fast as it can go, into the nearest wall that's still got a front to it. Not one that somebody's stood at, if
-- there's another
function bolt(g: Guest, why: string, except: Hollows.Place?)
	local w = g.w
	local best: Hollows.Place?, least = nil, 1e9
	for _, h in Hollows.of[g.house] or {} do
		if not h.open and h ~= except then
			local d = flat(h.front, w.pos)
			for _, p in tenants(g.house) do
				local m = flat(h.front, p.pos)
				d += math.max(0, 8 - m) * 4
			end
			if d < least then
				best, least = h, d
			end
		end
	end
	if g.prey then
		Recorder.note(g.prey.player, "lodger", string.format("off, %s, after %.0f s", why, g.t))
	end
	if not best then
		fight(g, g.prey)
		return
	end
	g.place = best
	set(g, "bolt")
	w.passing = false
	w.cell = Nav.near(w.pos)
	Brain.become(w, "stalk", "stalk")
	w.pace, w.look_, g.repath = FAST, nil, 0
	Brain.go(w, best.front)
end

-- They've seen it. It stops where it is, as if that would help
local function freeze(g: Guest, by: People.Person?)
	still(g, "froze")
	set(g, "froze", rng:NextNumber(0.35, 0.7))
	g.w.look_ = if by then by.eye else g.w.look_
end

-- Out through the front of it, there being no front to it any more
local function burst(g: Guest)
	still(g, "froze")
	set(g, "burst", 1.15)
	local best, near = nil :: People.Person?, 1e9
	for _, p in tenants(g.house) do
		local d = flat(p.pos, g.place.front)
		if d < near then
			best, near = p, d
		end
	end
	g.prey = best
	g.w.look_ = if best then best.eye else nil
	hatch(g, "burst", 1.15)
end

local function loose(g: Guest, how: string)
	local w, p = g.w, g.prey
	if p and p.caught == w.id then
		p.caught = nil
		Recorder.note(p.player, "loose", string.format("%s, %.0f hp left", how, p.hp))
	end
	Net.Tell:FireAllClients("loose", w.id, how)
	if w.state == "hold" then
		-- it lets go all at once, and it's never been looked at from so near
		w.cell = Nav.near(w.pos)
		Brain.become(w, "stagger", "froze")
		w.t, w.burst, w.slide = 0, 0.55, w.face * -11
	end
	g.w.look_ = if p then p.eye else nil
	set(g, "reel")
end

-- Pulling at its wrists for all they're worth, or not (0..1). elbow: they've put one in its ribs
function Lodgers.wrench(p: People.Person, k: number, elbow: boolean?): boolean
	for _, g in Lodgers.all do
		if g.plan == "hold" and g.prey == p then
			if elbow then
				g.pull += 0.85
			else
				g.pull += math.clamp(clock - g.wrenched, 0, 0.25) * (0.35 + 0.65 * k)
				g.wrenched = clock
			end
			if clock > g.cried then
				g.cried = clock + 0.9
				Noise.emit(p.pos, 58 + 5 * k, 0.4, p.player, "struggle")
			end
			if g.pull > Lodgers.PULL then
				loose(g, "pulled")
			end
			return true
		end
	end
	return false
end

-- Where it has to stand to do it, if there's room for it there
local function behind(p: People.Person): Vector3?
	local out = ahead(p)
	local at = p.pos - out * Lodger.BEHIND
	return if Nav.cell(at) == p.cell and Brain.clear(p.pos + UP * 3, at - out * 0.5 + UP * 3) and Brain.clear(p.eye, at - out * 0.4 + UP * 5) then at else nil
end

-- What it's doing -----------------------------------------------------------------------------------------------------------

local PLANS: { [string]: (g: Guest, dt: number) -> () } = {}

PLANS["in"] = function(g: Guest, dt: number)
	local list = tenants(g.house)
	local middle = World.houses[g.house].Position
	local h = Director.houses[g.house]
	if #list == 0 then
		g.sat = 0
		g.empty = if People.clear(middle) > 40 then g.empty + dt else 0
		local k = World.knots[g.house]
		if g.empty > 60 and not g.robbed and clock > g.next and k and k.chest and h and h.state == "sealed" then
			g.robbed, g.next = true, clock + 240
			local w = g.w
			Brain.place(w, k.chest.Position + unit(k.bed.Position - k.chest.Position, UP) * 2.6)
			still(g, "creep")
			w.face, w.look_ = unit(k.chest.Position - w.pos, w.face), k.chest.Position
			set(g, "rob", rng:NextNumber(16, 26))
		end
		return
	end
	g.empty, g.robbed = 0, false
	g.sat += dt
	if g.place.open then
		-- it's only sat there now, in what's left of it
		for _, p in list do
			if flat(p.pos, g.place.front) < 11 and Brain.clear(p.eye, g.place.front + UP * 3) then
				burst(g)
				return
			end
		end
		return
	end
	if g.sat < 9 or (h and h.state == "siege") or masked(g.house) then
		return
	end
	local hush = clock - g.last
	if hush > g.want and clock > g.after and not seen(g.place.front, 2.2) then
		-- somebody who isn't being kept an eye on, and the nearer the better
		local best, least = nil :: People.Person?, 1e9
		for _, p in list do
			local d = flat(p.pos, g.place.front) + (if p.caught then 1e6 else 0)
			for _, q in list do
				if q ~= p and flat(p.pos, q.pos) < 24 and (p.eye - q.eye):Dot(q.gaze) > 0 then
					d += 30
				end
			end
			if d < least then
				best, least = p, d
			end
		end
		if best and not best.caught then
			g.prey, g.coming = best, true
			set(g, "peek", rng:NextNumber(1.2, 1.9))
			hatch(g, "peek", g.secs)
		end
	elseif hush > 6 and clock > g.peep and not seen(g.place.front, 2.2, true) then
		-- no harm in looking
		for _, p in list do
			if p.cell == Nav.cell(g.place.front) and flat(p.pos, g.place.front) < 17 then
				g.coming, g.peep = false, clock + rng:NextNumber(28, 55)
				set(g, "peek", rng:NextNumber(1.6, 3))
				hatch(g, "peek", g.secs)
				break
			end
		end
	end
end

PLANS.peek = function(g: Guest, _dt: number)
	if g.din > 0.6 or seen(g.place.front, 2.2, true) then
		hatch(g, "shut", 0.14)
		tuck(g, rng:NextNumber(10, 22))
	elseif g.t > g.secs then
		local p = g.prey
		if g.coming and p and fair(p) and p.cell // 100 == g.house and not seen(g.place.front, 2.2) then
			set(g, "out", 1.55)
			g.w.look_ = p.eye
			hatch(g, "out", 1.55)
			Recorder.note(p.player, "lodger", string.format("out of %d, %.0f away, quiet for %.0f s", g.place.id, flat(p.pos, g.place.front), clock - g.last))
		else
			hatch(g, "shut", 0.4)
			local after = g.after
			tuck(g, 0)
			g.after = if g.coming then clock + rng:NextNumber(10, 20) else after
		end
	end
end

PLANS.out = function(g: Guest, _dt: number)
	local w = g.w
	w.pos = g.place.at.Position:Lerp(g.place.front, smooth(g.t / g.secs))
	w.cell = Nav.cell(g.place.front)
	if g.t >= g.secs then
		w.pos = g.place.front
		g.stop, g.wait, g.beside, g.repath = clock + rng:NextNumber(2, 4), 0, 0, 9
		set(g, "creep")
		Brain.become(w, "stalk", "creep")
	end
end

PLANS.burst = function(g: Guest, _dt: number)
	local w = g.w
	w.pos = g.place.at.Position:Lerp(g.place.front, smooth(g.t / g.secs))
	w.cell = Nav.cell(g.place.front)
	if g.prey then
		w.look_ = g.prey.eye
	end
	if g.t >= g.secs then
		fight(g, g.prey)
	end
end

PLANS.creep = function(g: Guest, dt: number)
	local w, p = g.w, g.prey
	local h = Director.houses[g.house]
	if not p or not fair(p) or p.cell // 100 ~= g.house or p.caught or (h and h.state == "siege") or g.t > 55 then
		bolt(g, "nobody there")
		w.pace = 6
		return
	end
	local by = seen(w.pos, 2.5)
	if by then
		freeze(g, by)
		return
	elseif g.din > 1.6 or masked(g.house) then
		bolt(g, "a noise")
		return
	end
	local d = flat(p.pos, w.pos)
	w.look_ = p.eye
	if g.din > 0.45 then
		g.wait = math.max(g.wait, clock + 0.5)
	elseif clock > g.stop then
		g.stop, g.wait = clock + rng:NextNumber(2.5, 5.5), clock + rng:NextNumber(0.4, 1.2)
	end
	w.pace = if clock < g.wait then 0 elseif d > 16 then 5.4 elseif d > 8 then 4 else 2.8
	local out = ahead(p)
	local back = unit(w.pos - p.pos, out):Dot(out) < -0.45
	local close = d < 3.7 and math.abs(p.pos.Y - w.pos.Y) < 2 and w.cell == p.cell and Brain.clear(w.pos + UP * 3, p.eye)
	g.beside = if close then g.beside + dt else 0
	if close and (back or g.beside > 1.6) then
		if behind(p) then
			still(g, "rear")
			set(g, "rear", 1.05)
			w.look_ = p.eye
			return
		elseif g.beside > 6 then
			-- with a wall at their back there's nothing it can do about it
			bolt(g, "no way behind them")
			return
		end
	end
	g.repath += dt
	if w.pace > 0 and (g.repath > 0.35 or not w.target) and d > 1.4 then
		g.repath = 0
		Brain.go(w, behind(p) or p.pos - out * 2)
	end
end

-- Its hands are over their eyes
local function clutch(g: Guest, p: People.Person)
	local w = g.w
	g.pull, g.wrenched, g.bite, g.cried = 0, -9, 1.2, 0
	set(g, "hold")
	w.state, w.mood, w.t = "hold", "clutch", 0
	w.legs, w.leg, w.target = {}, 1, nil
	if p.bed and Lodgers.dragged then
		(Lodgers.dragged :: any)(p)
	end
	p.caught = w.id
	Net.Tell:FireAllClients("caught", w.id, p.player)
	Recorder.note(p.player, "caught", string.format("by the lodger in %d, %.0f hp", g.house, p.hp))
end

-- Up behind them, with a hand either side of their face
PLANS.rear = function(g: Guest, dt: number)
	local w, p = g.w, g.prey
	if not p or not fair(p) or p.caught then
		bolt(g, "nobody there")
		return
	end
	local d = flat(p.pos, w.pos)
	w.face, w.look_ = unit(p.pos - w.pos, w.face), p.eye
	local by = seen(w.pos, 7)
	if by then
		if by == p and d < 5.4 and rng:NextNumber() < 0.55 and Brain.turn(w, p.player) then
			fight(g, p)
			g.blows = 1
			Brain.wind(w)
		else
			freeze(g, by)
		end
		return
	elseif g.din > 1.9 then
		bolt(g, "a noise")
		return
	elseif d > 5 then
		set(g, "creep")
		Brain.become(w, "stalk", "creep")
		return
	end
	local at = behind(p)
	if at then
		w.pos = w.pos:Lerp(Vector3.new(at.X, w.pos.Y, at.Z), math.min(1, dt * 3))
	end
	if g.t > g.secs then
		if not at then
			bolt(g, "no way behind them")
			return
		end
		clutch(g, p)
	end
end

-- Somebody's asleep, with it in the house. It only moves while their eyes are shut -------------------------------------------

-- One that would come out for it
function Lodgers.waiting(house: number): Guest?
	local g = Lodgers.of(house)
	return if g and g.plan == "in" and not g.place.open and not masked(house) then g else nil
end

-- Where it'll be stood the next time they look. 3: in the doorway, if there is one. 4: at the foot of the bed. 5: beside
-- their pillow
local function spot(g: Guest, p: People.Person, stage: number): Vector3
	local w, bed = g.w, p.bed :: People.Bed
	local cell = Nav.near(bed.part.Position)
	if stage == 3 then
		local way: Vector3? = nil
		local from = w.pos
		for _, leg in Nav.path(w.pos, bed.stand, 1, "doors") do
			if Nav.cell(leg.at) == cell and Nav.cell(from) ~= cell then
				-- just inside it
				way = from:Lerp(leg.at, 0.5)
				break
			end
			from = leg.at
		end
		return way or w.pos:Lerp(bed.stand, 0.45)
	elseif stage == 4 then
		local foot = unit(bed.at.LookVector, UP)
		for _, off in { 7.6, 7, 8.4, 6.4 } do
			for _, side in { 0, 1.6, -1.6 } do
				local at = bed.at.Position + foot * off + foot:Cross(UP) * side
				at = Vector3.new(at.X, bed.stand.Y, at.Z)
				if Nav.cell(at) == cell and flat(Footing.clear(at, Vector3.zero, cell, 0.8), at) < 0.4 then
					return at
				end
			end
		end
		return bed.by
	end
	return bed.stand
end

local STOOD = { "root", "froze", "froze", "rear", "loom" }

-- Their eyes have just shut, for this long, or come half open. stage: how near it ought to get this time. 1: it hasn't
-- stirred; 2: out of its wall; and after 5, there's only one place left for it to be
function Lodgers.visit(g: Guest, p: People.Person, stage: number, shut: boolean, secs: number)
	local w = g.w
	if (g.plan ~= "in" and g.plan ~= "visit") or not p.bed or p.caught then
		return
	elseif g.plan == "in" and (stage ~= 2 or not shut) then
		return
	elseif g.plan == "visit" and masked(g.house) then
		if shut then
			bolt(g, "rain")
		end
		return
	end
	g.prey, g.shut = p, shut
	w.look_ = p.eye
	if not shut then
		-- not a hair of it moves
		if g.goal and g.stage > 2 then
			w.pos = Vector3.new(g.goal.X, g.goal.Y, g.goal.Z)
			w.cell = Nav.near(w.pos)
		end
		still(g, STOOD[math.min(g.stage, 5)])
		w.face = unit(p.eye - w.pos, w.face)
		return
	end
	g.stage = math.min(stage, 6)
	set(g, "visit", secs)
	if g.stage == 2 then
		hatch(g, "out", 1.55)
		Recorder.note(p.player, "lodger", string.format("out of %d while they were asleep", g.place.id))
	elseif g.stage < 6 then
		local to = spot(g, p, g.stage)
		g.goal = to
		w.passing = false
		w.cell = Nav.near(w.pos)
		Brain.become(w, "stalk", "creep")
		Brain.go(w, to)
		local long, from = 0, w.pos
		for _, leg in w.legs do
			long += flat(leg.at, from)
			from = leg.at
		end
		w.pace = math.clamp((long + flat(from, to)) / math.max(secs - 0.9, 1), 3, FAST)
	end
end

-- They've opened their eyes, all the way
function Lodgers.roused(g: Guest)
	if g.plan == "visit" then
		freeze(g, g.prey)
	end
end

PLANS.visit = function(g: Guest, _dt: number)
	local w, p = g.w, g.prey
	if not p or not p.bed or not p.alive or p.caught then
		freeze(g, nil)
	elseif not g.shut then
		return
	elseif g.stage == 2 then
		w.pos = g.place.at.Position:Lerp(g.place.front, smooth(g.t / 1.55))
		w.cell = Nav.cell(g.place.front)
	elseif g.stage == 6 then
		if g.t > g.secs * 0.6 then
			clutch(g, p)
		end
	elseif g.goal and (flat(w.pos, g.goal) < 0.7 or g.t > g.secs * 0.86) and w.state ~= "root" then
		w.pos = Vector3.new(g.goal.X, w.pos.Y, g.goal.Z)
		still(g, STOOD[g.stage])
		w.face = unit(p.eye - w.pos, w.face)
	end
end

PLANS.hold = function(g: Guest, dt: number)
	local w, p = g.w, g.prey
	if not p or not p.alive or p.down or p.caught ~= w.id or People.all[p.player] ~= p then
		loose(g, "gone")
		return
	end
	w.look_ = p.eye
	g.bite -= dt
	if g.bite <= 0 then
		g.bite = 1.25
		Brain.hurt(p.player, w, 6 * Brain.harm * Brain.aggression, w.pos, "press")
	end
end

-- Let go of, or knocked off, and it's got its feet under it again
PLANS.reel = function(g: Guest, _dt: number)
	if g.w.state ~= "hold" then
		bolt(g, "shaken off")
	end
end

PLANS.froze = function(g: Guest, _dt: number)
	if g.t > g.secs then
		bolt(g, "seen")
	end
end

PLANS.bolt = function(g: Guest, dt: number)
	local w = g.w
	local to = g.place
	if to.open or w.state ~= "stalk" then
		bolt(g, if to.open then "it's open" else "again")
		return
	end
	local d = flat(to.front, w.pos)
	if d < 1.3 and math.abs(to.front.Y - w.pos.Y) < 2 then
		still(g, "stalk")
		set(g, "back", if w.pace > 8 then 0.5 else 1.1)
		w.pace = 0
		hatch(g, "in", g.secs)
		return
	end
	g.repath += dt
	if g.t > 7 then
		-- shut in with nowhere to go
		if seen(w.pos, 2.5) then
			fight(g, g.prey)
		else
			tuck(g, 60)
		end
	elseif g.repath > 0.6 or not w.target then
		g.repath = 0
		Brain.go(w, to.front)
		if not w.legs[1] and g.t > 1 then
			local other = Hollows.near(g.house, w.pos, to)
			if other then
				g.place = other
			end
		end
	end
end

PLANS.back = function(g: Guest, _dt: number)
	local w = g.w
	w.pos = g.place.front:Lerp(g.place.at.Position, smooth(g.t / g.secs))
	w.face = -g.place.at.LookVector
	if g.t >= g.secs then
		tuck(g, rng:NextNumber(70, 120))
	end
end

PLANS.fight = function(g: Guest, dt: number)
	local w, p = g.w, g.prey
	if w.state == "attack" then
		if not g.swung then
			g.swung = true
			g.blows += 1
		end
		return
	end
	g.swung = false
	local any = Hollows.near(g.house, w.pos)
	if any and (g.blows >= 2 or w.hp < w.k.hp * 0.5) then
		bolt(g, "had enough")
		return
	elseif not p or not fair(p) or p.cell // 100 ~= g.house or p.caught then
		g.prey = nil
		for _, q in tenants(g.house) do
			if not q.caught then
				g.prey = q
			end
		end
		p = g.prey
		if not p then
			if any then
				bolt(g, "nobody there")
			elseif g.t > 3 then
				-- it goes back to what's left of its wall, and sits in it
				if not seen(w.pos, 3) and not seen(g.place.front, 5) then
					tuck(g, 0)
				end
			end
			return
		end
	end
	local q = p :: People.Person
	if w.state ~= "hunt" then
		Brain.become(w, "hunt", "hunt")
	end
	local d = flat(q.pos, w.pos)
	local sees = Brain.clear(w.pos + UP * 4, q.eye)
	w.prey, w.look_, w.seen = q.player, q.eye, if sees then 0 else w.seen + dt
	if d < w.k.reach and math.abs(q.pos.Y - w.pos.Y) < 5 and sees then
		if w.cool <= 0 and Brain.turn(w, q.player) then
			Brain.wind(w)
		end
	else
		g.repath += dt
		if g.repath > 0.25 then
			g.repath = 0
			Brain.go(w, q.pos)
		end
	end
end

-- Sat on its heels at your chest with the lid up
PLANS.rob = function(g: Guest, _dt: number)
	local by = seen(g.w.pos, 2.6)
	if by or #tenants(g.house) > 0 then
		g.prey = by
		freeze(g, by)
		if by then
			Recorder.note(by.player, "lodger", "at the chest")
		end
	elseif g.t > g.secs then
		local what = Home.rob()
		Recorder.note(nil, "lodger", "took " .. (what or "nothing"))
		tuck(g, 30)
	end
end

local function mind(w: Brain.Infected, dt: number)
	local g = Lodgers.all[w.id]
	if not g then
		return
	end
	g.t += dt
	g.din = math.max(0, g.din - dt * 1.2)
	local plan = g.plan
	local hurt = w.hp < g.hp
	g.hp = w.hp
	if plan ~= "fight" and plan ~= "reel" and plan ~= "bolt" then
		local by = if w.prey then People.all[w.prey] else nil
		if hurt and plan == "hold" then
			loose(g, "hit")
			return
		elseif hurt and plan == "in" then
			g.prey = by or g.prey
			burst(g)
			return
		elseif w.state == "hunt" or w.state == "curious" or (hurt and (plan == "creep" or plan == "rear" or plan == "froze" or plan == "rob" or plan == "visit")) then
			-- it's been hit, or it's been on the floor. That's the end of whatever it was doing
			g.prey = by or g.prey
			bolt(g, "struck")
			return
		end
	end
	PLANS[g.plan](g, dt)
end

-- Coming and going -----------------------------------------------------------------------------------------------------------

-- One moves in
function Lodgers.lodge(house: number, n: number?, hp: number?): Guest?
	local list = Hollows.of[house] or {}
	local whole: { Hollows.Place } = {}
	for _, p in list do
		if not p.open then
			table.insert(whole, p)
		end
	end
	local place = if n and list[n] and not list[n].open then list[n] elseif #whole > 0 then whole[rng:NextInteger(1, #whole)] else nil
	if not place or Lodgers.of(house) then
		return nil
	end
	local w = Brain.spawn("lodger", "lodger_paper", place.at.Position, place.at.LookVector, "root")
	w.mood = "root"
	w.hp = math.clamp(hp or w.k.hp, 20, w.k.hp)
	local g: Guest = {
		w = w, house = house, place = place, plan = "in", t = 0, secs = 0, prey = nil, sat = 0, want = 12, last = clock, din = 0, after = 0, peep = 0, coming = false, stop = 0, wait = 0, beside = 0, repath = 0,
		pull = 0, wrenched = -9, bite = 0, cried = 0, blows = 0, swung = false, hp = w.hp, empty = 0, robbed = false, next = 0, stage = 0, shut = false, goal = nil,
	}
	Lodgers.all[w.id] = g
	settled[house] = true
	tuck(g, rng:NextNumber(4, 12))
	return g
end

-- and one's gone, and was never there
local function clear(house: number)
	local g = Lodgers.of(house)
	if g then
		Lodgers.all[g.w.id] = nil
		if g.prey and g.prey.caught == g.w.id then
			g.prey.caught = nil
		end
		Brain.remove(g.w)
	end
end

-- how many more walls it's got
local function left(house: number): number
	local n = 0
	for _, p in Hollows.of[house] or {} do
		n += if p.open then 0 else 1
	end
	return n
end

-- Who's got one. Not the farmhouse on the first night; but on the second morning, whoever's kept it, it's there. And once
-- you've been rid of one, it's a night at least before there's another
local function let(morning: boolean)
	for id in World.knots do
		local h = Director.houses[id]
		if Lodgers.of(id) or left(id) == 0 or (h and h.state == "siege") then
			continue
		end
		local chance = 0
		if not settled[id] then
			if id == 1 and days() < 1 then
				continue
			end
			chance = if id == 1 then 1 else 0.6
		elseif morning and days() - (vacant[id] or -1) >= 1 then
			chance = if h and h.state == "sealed" then 0.4 else 0.25
		end
		settled[id] = true
		if rng:NextNumber() < chance then
			Lodgers.lodge(id)
		end
	end
end

-- What was put away in there by whoever boxed it in. Not in the one it's been living in
local function find(p: Hollows.Place)
	if Hash.at(p.id, 61) > 0.55 and not (p.n == 1 + math.floor(Hash.at(p.house, 62) * #Hollows.of[p.house])) then
		return
	end
	local n = 0
	for i = 1, 3 do
		for _, f in Loot.roll("stash", p.id * 17 + i * 71) do
			n += 1
			if n <= 4 then
				local x, z = -0.75 + 0.5 * (n - 1), 0.45 + 0.3 * Hash.at(p.id, n, 63)
				Home.lay(f.name, (p.at * CFrame.new(x, 0.03, -z)).Position, f.count, 0.6 + 0.4 * Hash.at(p.id, n, 64))
			end
		end
	end
end

local function opened(p: Hollows.Place, by: Player?)
	local g: Guest? = nil
	for _, o in Lodgers.all do
		if o.place == p then
			g = o
		end
	end
	if by then
		Home.broken(p)
		local who = People.all[by]
		Recorder.note(by, "wall", string.format("%d open%s", p.id, if g and g.plan ~= "bolt" then ", and it was in there" else ""))
		if not g then
			find(p)
		elseif who then
			g.prey = who
		end
	end
	if not g then
		return
	end
	if g.plan == "in" or g.plan == "peek" or g.plan == "back" then
		if by then
			burst(g)
		end
	elseif g.plan == "bolt" then
		bolt(g, "it's open")
	end
end

-- Something's hit the wall it's in
local function struck(p: Hollows.Place, by: Player)
	for _, g in Lodgers.all do
		if g.place == p and (g.plan == "in" or g.plan == "peek") then
			g.prey = People.all[by]
			local other = Hollows.near(g.house, p.front, p)
			if other and rng:NextNumber() < 0.5 then
				-- out at the bottom, by your feet, and away to another
				still(g, "stalk")
				hatch(g, "out", 0.55)
				set(g, "flush", 0.55)
			else
				Net.Tell:FireAllClients("hatch", g.w.id, p.id, "hiss", 0)
			end
		end
	end
end

PLANS.flush = function(g: Guest, _dt: number)
	local w = g.w
	w.pos = g.place.at.Position:Lerp(g.place.front, smooth(g.t / g.secs))
	if g.t >= g.secs then
		w.pos = g.place.front
		bolt(g, "flushed out", g.place)
	end
end

-- Everything it ever had off you, and whatever it came with
local function hoard(g: Guest)
	local w = g.w
	local list = Home.hoard()
	for _, f in Loot.roll("stash", w.seed) do
		table.insert(list, { name = f.name, count = f.count, wear = 0.8 })
	end
	for i, x in list do
		local a, r = i * 2.4, 0.9 + 0.35 * math.sqrt(i)
		local at = Vector3.new(w.pos.X + math.cos(a) * r, w.pos.Y + 0.05, w.pos.Z + math.sin(a) * r)
		if Nav.cell(at) ~= w.cell then
			at = Vector3.new(w.pos.X, w.pos.Y + 0.05, w.pos.Z)
		end
		Home.lay(x.name, at, x.count, x.wear, x.load, x.suppressed)
	end
end

local function hear(at: Vector3, level: number)
	if next(Lodgers.all) == nil or level < HUSH then
		return
	end
	local house = Acoustics.houseAt(at)
	for _, g in Lodgers.all do
		local got = level
		if not house or house.id ~= g.house then
			-- out in the yard, or down the street
			got -= 14 + 20 * math.log10(math.max(flat(at, World.houses[g.house].Position), 20) / 20 + 1)
		end
		if got > HUSH then
			g.last = clock
			g.din = math.min(3, g.din + (got - HUSH) / 8)
		end
	end
end

function Lodgers.start()
	Brain.minds.lodger = mind
	Hollows.opened, Hollows.struck = opened, struck
	local also = Noise.also
	Noise.also = function(at: Vector3, level: number, who: Player?)
		if also then
			also(at, level, who)
		end
		hear(at, level)
	end
	Home.lodger.describe = function(id: number): any
		local g = Lodgers.of(id)
		return if g then { hp = math.round(g.w.hp), n = g.place.n } else nil
	end
	-- x: what was written down about it. false: there was nobody in there; nil: it was before anybody thought to look
	Home.lodger.restore = function(id: number, x: any, whole: boolean)
		if type(x) == "table" then
			if whole then
				clear(id)
			end
			Lodgers.lodge(id, if type(x.n) == "number" then x.n else nil, if type(x.hp) == "number" then x.hp else nil)
		elseif x == false then
			clear(id)
			settled[id] = id ~= 1 or days() >= 1
		elseif days() >= 1 then
			Lodgers.lodge(id)
		end
	end
	Home.lodger.rid = function(id: number, day: number)
		clear(id)
		settled[id], vacant[id] = true, day - 1
	end
	Home.lodger.any = function(): boolean
		return next(Lodgers.all) ~= nil
	end;
	(Director.dawn :: BindableEvent).Event:Connect(function(day: number)
		table.insert(dawns, day)
	end);
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, _where: string, by: Player?)
		local g = Lodgers.all[id]
		if not g then
			return
		end
		if g.plan == "hold" then
			loose(g, "dead")
		end
		Lodgers.all[id] = nil
		vacant[g.house] = days()
		Home.vacant(g.house)
		hoard(g)
		Net.Tell:FireAllClients("evicted", g.house)
		Recorder.note(by, "lodger", string.format("dead, in %d", g.house))
	end)
end

function Lodgers.step(dt: number)
	if Brain.still then
		return -- (the test panel's stopped all of them)
	end
	clock += dt
	for id, g in Lodgers.all do
		if not Brain.all[id] then
			Lodgers.all[id] = nil
			if g.prey and g.prey.caught == id then
				g.prey.caught = nil
			end
			continue
		end
		local w, p = g.w, g.prey
		if g.plan == "hold" and p then
			if w.state ~= "hold" then
				-- somebody's hit it
				loose(g, "hit")
			else
				-- wherever they go, it goes: it's got them by the head
				local out = ahead(p)
				local at = p.pos - out * Lodger.BEHIND
				w.pos, w.face, w.vel, w.cell = Vector3.new(at.X, p.pos.Y, at.Z), out, p.vel * FLAT, p.cell
			end
		end
	end
	slow += dt
	if slow > 1 and Director.began ~= 0 and not Director.calm and #People.list > 0 then
		slow = 0
		local day = table.remove(dawns, 1)
		let(day ~= nil)
	end
end

return Lodgers