--!strict
-- What the tide leaves. Every high water takes up the strand and lays it again: heaps of weed and net, a box or two off
-- something that never came in; and under a few of the heaps, one of the people it belonged to. A Wrack waits till there's
-- a foot near enough, takes hold of the ankle, and goes back the way it came. It can't stand up, and it can't catch
-- anybody who walks. All it needs is for you not to look where you're going.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Net = require(Shared.Net)
local Sea = require(Shared.Sea)
local Wrack = require(Shared.Wrack)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Gulls = require(script.Parent.Gulls)
local Home = require(script.Parent.Home)
local Loot = require(script.Parent.Loot)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- look: who's under it, if anybody is; quiet: till when it won't stir, whoever's there
export type Heap = { part: BasePart, name: string, size: number, at: Vector3, look: string?, hp: number, quiet: number, gull: Gulls.Gull?, ebb: number }
type Find = { part: BasePart, at: Vector3, free: (() -> ())?, ebb: number }
-- One that's out from under. from: where it's throwing itself from, and most: how far it can; held: it's got somebody, at,
-- where it's got their foot; pull: how many seconds' worth of pulling they've done
type Out = {
	w: Brain.Infected, name: string, size: number, long: Vector3, prey: People.Person?, bed: Vector3, from: Vector3, most: number, strike: number, prodded: boolean,
	held: boolean, at: Vector3, pull: number, wrenched: number, bite: number, warned: boolean, far: number, cried: number, since: number, lost: number, ebb: number,
}

local Strand = { heaps = {} :: { Heap }, finds = {} :: { Find }, out = {} :: { [number]: Out }, most = nil :: number? } -- most: how many to have people under, if it isn't to go by the day

local FLAT = Vector3.new(1, 0, 1)
local LOOKS = { "wrack_oilskin", "wrack_deckhand" }
local MOST = 5 -- however long it's been, no more than this
local rng = Random.new()
local clock, tick, slow = 0, 0, 0
local ebb = -1e9 -- which one the strand's laid for
local drowned: { string } = {} -- who's gone off an edge since the last one, and hasn't come back yet
local rest = Vector3.zero

local PLACES = {
	-- up and down the beach at the west end, along where the tide turns
	{ n = 3, x0 = 324, x1 = 398, z0 = 297, z1 = 350, lo = -1.2, hi = 2.6 },
	-- the flats, in front of the quay
	{ n = 6, x0 = 408, x1 = 634, z0 = 309, z1 = 396, lo = -2.8, hi = -1.45 },
	{ n = 1, x0 = 640, x1 = 672, z0 = 300, z1 = 345, lo = -1.2, hi = 2.6 },
}
-- where you'd come down on to it, and shouldn't have to look first
local KEEP = { { 467, 304 }, { 528, 304 }, { 562, 304 }, { 473, 355 }, { 461, 443 }, { 420, 304 }, { 402, 316 }, { 402, 334 }, { 402, 350 }, { 368, 301 }, { 350, 293 }, { 370, 488 } }
local WEED = { "kelp1", "net1", "kelp2", "kelp1", "net2" }
local FINDS = { "crate2", "fishbox", "barrel", "suitcase", "creel", "fishbox", "crate2" }

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 0.05 then f.Unit else or_
end

-- on their own two feet, on the ground, with somewhere to have hold of
local function afoot(p: People.Person): boolean
	return p.alive and not p.down and not p.ghost and p.deep < 3.2 and os.clock() - p.bornAt > 5
end

-- Laying it -----------------------------------------------------------------------------------------------------------------

-- Is there room for something here, and nothing else about?
local function free(x: number, z: number, gap: number): Vector3?
	local y = Land.height(x, z)
	local p = Vector3.new(x, y, z)
	if math.abs(Footing.height(p) - y) > 0.1 or (Footing.clear(p, rest, 0, 3.4) - p).Magnitude > 0.05 then
		return nil
	end
	for _, k in KEEP do
		if (Vector3.new(k[1], y, k[2]) - p).Magnitude < 9 then
			return nil
		end
	end
	for _, h in Strand.heaps do
		if ((h.at - p) * FLAT).Magnitude < gap then
			return nil
		end
	end
	for _, f in Strand.finds do
		if ((f.at - p) * FLAT).Magnitude < 4 then
			return nil
		end
	end
	return if People.clear(p) > 34 then p else nil
end

local function heap(name: string, size: number, at: Vector3, face: Vector3, look: string?, tilt: number): Heap
	local p = Build.furnish(name, CFrame.identity, size, false, "weed")
	p.CFrame = Wrack.rest(p.Size, at, face) * CFrame.Angles((rng:NextNumber() - 0.5) * tilt, 0, (rng:NextNumber() - 0.5) * tilt)
	p:SetAttribute("Breath", if look then rng:NextInteger(1, 99) else nil)
	CollectionService:AddTag(p, "Heap")
	local h: Heap = { part = p, name = name, size = size, at = at, look = look, hp = Brain.KINDS.wrack.hp, quiet = clock + 2.5, gull = nil, ebb = ebb }
	table.insert(Strand.heaps, h)
	return h
end

local function take(h: Heap)
	local i = table.find(Strand.heaps, h)
	if i then
		table.remove(Strand.heaps, i)
	end
	if h.gull then
		Gulls.gone(h.gull)
		h.gull = nil
	end
	CollectionService:RemoveTag(h.part, "Use")
	h.part:Destroy()
end

local function find(at: Vector3)
	local name = FINDS[rng:NextInteger(1, #FINDS)]
	local p = Build.furnish(name, CFrame.new(at.X, at.Y - rng:NextNumber(0.12, 0.4), at.Z) * CFrame.Angles(rng:NextNumber(-0.22, 0.22), rng:NextNumber(0, 6.28), rng:NextNumber(-0.22, 0.22)), 1, false, "tide")
	p.CanCollide = true
	table.insert(Strand.finds, { part = p, at = at, free = Footing.block(CFrame.new(at), Vector3.new(p.Size.X, 4, p.Size.Z)), ebb = ebb })
end

-- a few boards off something, half in the sand. It's all one to a nail
local function drift(at: Vector3)
	local p = Home.lay("plank", at, rng:NextInteger(2, 3), 1)
	p.CFrame = CFrame.new(at + Vector3.new(0, p.Size.Y * 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.05, 0.05))
	table.insert(Strand.finds, { part = p, at = at, free = nil, ebb = ebb })
end

local function lift(f: Find)
	if f.free then
		f.free()
	end
	CollectionService:RemoveTag(f.part, "Use")
	f.part:Destroy()
end

local function weed(at: Vector3)
	heap(WEED[rng:NextInteger(1, #WEED)], rng:NextNumber(0.88, 1.12), at, CFrame.Angles(0, rng:NextNumber(0, 6.28), 0).LookVector, nil, 0.14)
end

-- Who's under them this time. One on the way to the Point at the very most: there's no other way to go
local function people(want: number)
	local list: { Heap } = {}
	local n, bar = 0, 0
	for _, h in Strand.heaps do
		if h.look then
			n += 1
		elseif h.ebb == ebb and h.at.X < 636 then
			table.insert(list, h)
		end
	end
	rng:Shuffle(list)
	for _, h in list do
		if n >= want then
			break
		end
		local on = Land.near(Land.bar, h.at.X, h.at.Z) < 9
		if not (on and bar > 0) then
			bar += if on then 1 else 0
			n += 1
			h.look = table.remove(drowned) or LOOKS[rng:NextInteger(1, #LOOKS)]
			h.part:SetAttribute("Breath", rng:NextInteger(1, 99))
		end
	end
	-- and a gull won't stand on something that breathes
	local gulls = 0
	for _, h in list do
		if not h.look and gulls < 4 and rng:NextNumber() < 0.5 then
			gulls += 1
			h.gull = Gulls.perch(h.at + Vector3.new(0, h.part.Size.Y - Wrack.SETTLED - 0.12, 0), true)
			h.part:SetAttribute("Perch", true)
		end
	end
end

local function lay()
	for _, place in PLACES do
		local n = 0
		for _ = 1, 60 do
			if n >= place.n then
				break
			end
			local at = free(rng:NextNumber(place.x0, place.x1), rng:NextNumber(place.z0, place.z1), 15)
			if at and at.Y > place.lo and at.Y < place.hi and Land.near(Land.bar, at.X, at.Z) > 9 then
				n += 1
				weed(at)
			end
		end
	end
	-- off to one side of the way over, so there's always another side
	local line = Land.bar
	local n = 0
	for _ = 1, 30 do
		if n >= 2 then
			break
		end
		local i = rng:NextInteger(4, #line - 4)
		local along = (line[i + 1] - line[i]) * FLAT
		local p = line[i] + along.Unit:Cross(Vector3.yAxis) * rng:NextNumber(3.2, 4.6) * (if rng:NextNumber() < 0.5 then 1 else -1)
		local at = free(p.X, p.Z, 34)
		if at then
			n += 1
			weed(at)
		end
	end
	-- what else has come in. A good deal of it's fetched up against something
	local want = rng:NextInteger(3, 5)
	for _ = 1, 80 do
		if want <= 0 then
			break
		end
		local at: Vector3?
		if rng:NextNumber() < 0.45 and #Strand.heaps > 0 then
			local h = Strand.heaps[rng:NextInteger(1, #Strand.heaps)]
			local a = rng:NextNumber(0, 6.28)
			local r = rng:NextNumber(4.4, 5.6)
			at = free(h.at.X + math.cos(a) * r, h.at.Z + math.sin(a) * r, 4.2)
		else
			at = if rng:NextNumber() < 0.6 then free(rng:NextNumber(410, 632), rng:NextNumber(310, 384), 7) else free(rng:NextNumber(326, 396), rng:NextNumber(300, 346), 7)
		end
		if at and at.Y > -2.7 and at.Y < 1.6 then
			want -= 1
			find(at)
		end
	end
	local boards = rng:NextInteger(1, 2)
	for _ = 1, 40 do
		if boards <= 0 then
			break
		end
		local at = if rng:NextNumber() < 0.5 then free(rng:NextNumber(410, 632), rng:NextNumber(310, 360), 7) else free(rng:NextNumber(326, 396), rng:NextNumber(298, 330), 7)
		if at and at.Y > -2.4 and at.Y < 3 then
			boards -= 1
			drift(at)
		end
	end
	people(Strand.most or math.min(MOST, 1 + math.max(1, Director.day - 1)))
end

-- One that's been asked for (Command): somebody under a heap, there. False if it isn't anywhere the sea would leave one
function Strand.bury(at: Vector3): boolean
	if Land.outside(at.X, at.Z) > 0 or at.Y > 4.4 or at.Y < -2.9 or at.Z < 280 or math.abs(Footing.height(at) - Land.height(at.X, at.Z)) > 0.1 then
		return false
	end
	heap(WEED[rng:NextInteger(1, #WEED)], 1, at, CFrame.Angles(0, rng:NextNumber(0, 6.28), 0).LookVector, LOOKS[rng:NextInteger(1, #LOOKS)], 0.14)
	return true
end

-- Once it's covered, what was there goes, and there's something else there when it's uncovered again. Nothing's ever moved
-- that anybody's near enough to miss
local function sweep()
	local now = Sea.ebb()
	if now == ebb then
		return
	end
	local sea = Sea.now()
	local first = #Strand.heaps == 0
	local left = false
	for i = #Strand.heaps, 1, -1 do
		local h = Strand.heaps[i]
		if People.clear(h.at) > 34 then
			take(h)
		else
			left = true
		end
	end
	for i = #Strand.finds, 1, -1 do
		local f = Strand.finds[i]
		if People.clear(f.at) > 34 then
			lift(f)
			table.remove(Strand.finds, i)
		else
			left = true
		end
	end
	for _, s in Strand.out do
		if not s.w.dead and People.clear(s.w.pos) > 50 then
			Brain.remove(s.w)
			Strand.out[s.w.id] = nil
		end
	end
	if first or not left or sea < 1.6 then
		ebb = now
		lay()
	end
end

-- Coming up -----------------------------------------------------------------------------------------------------------------

local function lunge(s: Out, p: People.Person, wind: number, most: number)
	local w = s.w
	s.prey, s.from, s.most, s.strike = p, w.pos, most, wind
	w.state, w.mood, w.t = "attack", "attack", 0
	w.prey = p.player
	Net.Tell:FireAllClients("wind", w.id, wind)
end

local function stir(h: Heap, p: People.Person, prodded: boolean)
	local look = h.look
	if not look then
		return
	end
	local dir = unit(p.pos - h.at, Vector3.zAxis)
	local worn = { name = h.name, size = h.size, at = h.part.CFrame }
	local hp, at, long = h.hp, h.at, h.part.Size
	take(h)
	local w = Brain.spawn("wrack", look, at + dir * 0.3, dir, "attack", nil, nil, worn)
	w.hp, w.face = hp, dir
	local s: Out = {
		w = w, name = h.name, size = h.size, long = long, prey = p, bed = at, from = w.pos, most = Wrack.OUT, strike = 0.3, prodded = prodded,
		held = false, at = rest, pull = 0, wrenched = -9, bite = 0, warned = false, far = 0, cried = 0, since = clock, lost = 0, ebb = h.ebb,
	}
	Strand.out[w.id] = s
	lunge(s, p, if prodded then 0.4 else 0.3, Wrack.OUT)
	Noise.emit(at, 66, 0.4, nil, "hit")
	Recorder.note(p.player, "wrack", string.format("%s at %.0f,%.0f, %.1f away, going %.0f", if prodded then "prodded" else "came up", at.X, at.Z, ((p.pos - at) * FLAT).Magnitude, (p.vel * FLAT).Magnitude))
end

-- Somebody's put something long into one. It comes up either way; but what it finds in front of it is a pole
function Strand.prod(part: BasePart, p: People.Person): boolean
	for _, h in Strand.heaps do
		if h.part == part and h.look then
			stir(h, p, true)
			return true
		end
	end
	return false
end

-- Or their hands. True if they wish they hadn't
function Strand.search(part: BasePart, p: People.Person): boolean
	for _, h in Strand.heaps do
		if h.part == part and h.look then
			stir(h, p, false)
			return true
		end
	end
	return false
end

-- Something's come down on the sand here: whatever's under it wants to know what
function Strand.disturb(at: Vector3, p: People.Person)
	for _, h in table.clone(Strand.heaps) do
		if h.look and ((h.at - at) * FLAT).Magnitude < 3.4 then
			stir(h, p, true)
		end
	end
end

-- Holding on ----------------------------------------------------------------------------------------------------------------

local function seize(s: Out, p: People.Person)
	local w = s.w
	s.held, s.at, s.pull, s.wrenched, s.bite, s.warned, s.far, s.cried, s.since = true, p.pos * FLAT, 0, -9, 1.3, false, 0, 0, clock
	w.state, w.mood, w.t = "hold", "attack", 0
	Net.Tell:FireAllClients("caught", w.id, p.player)
	Recorder.note(p.player, "caught", string.format("at %.0f,%.0f, %.1f of water", p.pos.X, p.pos.Z, math.max(0, p.deep)))
end

local function loose(s: Out, how: string)
	if not s.held then
		return
	end
	local p = s.prey
	s.held, s.since = false, clock
	local w = s.w
	w.cool = 2.3
	if w.state == "hold" then
		w.state, w.mood, w.t, w.burst = "stagger", "hunt", 0, 0.9
	end
	Net.Tell:FireAllClients("loose", w.id, how)
	if p then
		Recorder.note(p.player, "loose", string.format("%s, %.0f hp left", how, p.hp))
	end
end

-- Pulling for all they're worth, or not (0..1)
function Strand.wrench(p: People.Person, k: number)
	for _, s in Strand.out do
		if s.held and s.prey == p then
			s.pull += math.clamp(clock - s.wrenched, 0, 0.25) * (0.35 + 0.65 * k)
			s.wrenched = clock
			if clock > s.cried then
				s.cried = clock + 0.9
				Noise.emit(p.pos, 58 + 5 * k, 0.4, p.player, "struggle")
			end
			if s.pull > Wrack.PULL then
				loose(s, "pulled")
			end
			return
		end
	end
end

-- which way is further out, from here
local function seaward(p: Vector3): Vector3
	local low, way = 1e9, Vector3.zAxis
	for i = 0, 7 do
		local d = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4))
		local y = Land.height(p.X + d.X * 7, p.Z + d.Z * 7) - d.Z * 0.35
		if y < low then
			low, way = y, d
		end
	end
	return way
end

-- One of them, for one frame ------------------------------------------------------------------------------------------------

-- On its elbows. False if there's something in the way
local function crawl(w: Brain.Infected, dir: Vector3, speed: number, dt: number): boolean
	local p = Footing.clear(w.pos + dir * speed * dt, dir, 0, 1.1)
	local y = Footing.height(Vector3.new(p.X, w.pos.Y, p.Z))
	if y > 4.6 or y < -6.5 or math.abs(y - w.pos.Y) > 0.9 or math.abs(y - Land.height(p.X, p.Z)) > 0.1 then
		return false
	end
	w.pos = Vector3.new(p.X, w.pos.Y, p.Z)
	return true
end

local function under(s: Out)
	local w = s.w
	w.state, w.mood, w.t = "still", "idle", 0
	w.prey, s.prey = nil, nil
end

local function own(w: Brain.Infected, dt: number)
	local s = Strand.out[w.id]
	if not s then
		Brain.remove(w)
		return
	end
	w.t += dt
	w.cool = math.max(0, w.cool - dt)
	w.shock = math.max(0, w.shock - dt * 22)
	local began = w.pos
	local faceTo: Vector3? = nil
	if s.held and w.state ~= "hold" then
		loose(s, "hit") -- somebody's seen to that
	end
	local p = s.prey
	local d = if p then (p.pos - w.pos) * FLAT else rest
	local state = w.state
	if state == "attack" then
		if p and p.alive then
			faceTo = unit(d, w.face)
			if w.t > s.strike - 0.2 and d.Magnitude > Wrack.HOLD then
				local to = w.pos + unit(d, w.face) * math.min(d.Magnitude - Wrack.HOLD, 15 * dt)
				if (to - s.from).Magnitude < s.most then
					w.pos = to
				end
			end
		end
		if w.t >= s.strike and p and afoot(p) and not p.caught and d.Magnitude < Wrack.HOLD + 0.8 and math.abs(p.pos.Y - w.pos.Y) < 2.8 then
			p.caught = w.id
			seize(s, p)
		elseif w.t > s.strike + 0.14 then
			-- nothing in its hand but sand
			w.cool = rng:NextNumber(1.7, 2.4)
			w.t, w.burst = 0, if s.prodded then 1.3 else 0.5
			w.state, w.mood = "stagger", "hunt"
			s.prodded = false
		end
	elseif state == "hold" then
		s.far = if d.Magnitude > 5.5 then s.far + dt else 0
		if not p or not p.alive or p.down or p.deep > 3.4 or s.far > 0.5 then
			loose(s, "gone")
		else
			if clock - s.wrenched < 0.35 then
				-- it's coming with you, a bit at a time
				local strain = (p.pos - s.at) * FLAT
				s.at += strain * math.min(1, 1.1 * dt)
			elseif w.t > 0.8 and Sea.now() - Land.height(s.at.X, s.at.Z) < 2.2 then
				s.at += seaward(s.at) * 0.7 * dt -- or you with it
			end
			local face = unit(s.at - w.pos, w.face)
			local to = s.at - face * Wrack.HOLD
			w.pos += (Vector3.new(to.X, w.pos.Y, to.Z) - w.pos) * math.min(1, dt * 9)
			faceTo = face
			s.bite -= dt
			if s.bite < 0.38 and not s.warned then
				s.warned = true
				Net.Tell:FireAllClients("windbash", w.id, s.bite)
			elseif s.bite <= 0 then
				s.bite, s.warned = rng:NextNumber(1.6, 1.9), false
				Brain.hurt(p.player, w, w.k.damage * Brain.aggression * Brain.harm, w.pos)
			end
		end
	elseif state == "stagger" then
		if w.t > w.burst then
			w.state, w.mood, w.t, s.lost = "hunt", "hunt", 0, 0
		end
	elseif state == "hunt" then
		local best: People.Person?, near = nil, 26
		for _, q in People.list do
			local far = ((q.pos - w.pos) * FLAT).Magnitude
			if afoot(q) and far < near and math.abs(q.pos.Y - w.pos.Y) < 3.4 then
				best, near = q, far
			end
		end
		s.prey = best
		w.prey = if best then best.player else nil
		s.lost = if best then 0 else s.lost + dt
		if best then
			d = (best.pos - w.pos) * FLAT
			faceTo = unit(d, w.face)
			if near < Wrack.HOLD + 2 and w.cool <= 0 and not best.caught and w.face:Dot(faceTo :: Vector3) > 0.7 then
				lunge(s, best, 0.36, 1.9)
			elseif near > Wrack.HOLD + 0.3 then
				if not crawl(w, faceTo :: Vector3, w.k.run * Brain.aggression * (if w.wet > 0.6 then 1.25 else 1), dt) then
					s.lost += 2 * dt -- up on something, are you
				end
			end
		end
		if s.lost > 3.5 or clock - s.since > 27 then
			w.state, w.mood, w.t = "wander", "idle", 0
			s.prey, w.prey = nil, nil
		end
	elseif state == "wander" then
		-- back to where it was, or near enough, and under
		local home = (s.bed - w.pos) * FLAT
		faceTo = unit(home, w.face)
		if home.Magnitude < 1 or w.t > 24 or not crawl(w, faceTo :: Vector3, w.k.walk, dt) then
			under(s)
		end
	elseif state == "still" then
		if w.t > Wrack.UNDER then
			Strand.out[w.id] = nil
			local mid = w.pos - w.face * Wrack.back(s.long)
			local h = heap(s.name, s.size, Vector3.new(mid.X, Land.height(mid.X, mid.Z), mid.Z), w.face, w.look, 0)
			h.hp, h.ebb = w.hp, s.ebb
			Brain.remove(w)
			return
		end
	end
	-- the ground, and the water on it
	local y = Land.height(w.pos.X, w.pos.Z)
	w.pos = Vector3.new(w.pos.X, w.pos.Y + (y - w.pos.Y) * math.min(1, dt * 9), w.pos.Z)
	w.wet = Footing.deep(w.pos, y)
	local aim = faceTo or w.face
	local a, b = math.atan2(w.face.X, w.face.Z), math.atan2(aim.X, aim.Z)
	a += math.clamp((b - a + math.pi) % (2 * math.pi) - math.pi, -w.k.turn * dt, w.k.turn * dt)
	w.face = Vector3.new(math.sin(a), 0, math.cos(a))
	local went = (w.pos - began) * FLAT / math.max(dt, 1 / 240)
	w.real = w.real:Lerp(if went.Magnitude > 20 then went.Unit * 20 else went, math.min(1, dt * 14))
end

-- It's all over with one of them, or somebody's gone off an edge
local function ended(id: number, where: string)
	local w = Brain.all[id]
	if not w then
		return
	end
	local s = Strand.out[id]
	if s then
		loose(s, "dead")
		Strand.out[id] = nil
		-- it had pockets, once
		local at = if w.wet > 1.4 then Land.ashore(w.pos) else w.pos
		for i, f in Loot.roll("wrack", w.seed) do
			local a = w.seed + i * 2.4
			local x, z = at.X + math.cos(a) * 1.7, at.Z + math.sin(a) * 1.7
			Home.lay(f.name, Vector3.new(x, Land.height(x, z) + 0.03, z), f.count, 1)
		end
	elseif where == "sea" and w.kind ~= "doorman" and #drowned < 3 then
		table.insert(drowned, 1, w.look)
	end
end

function Strand.start()
	Brain.own.wrack = own;
	(Brain.killed :: BindableEvent).Event:Connect(ended)
end

function Strand.step(dt: number)
	clock += dt
	tick += dt
	slow += dt
	if slow > 1 then
		slow = 0
		sweep()
	end
	if tick < 0.08 then
		return
	end
	tick = 0
	-- nobody's anybody's who isn't
	for _, p in People.list do
		local id = p.caught
		local by = if id then Brain.all[id] else nil
		if id and not (by and by.kind ~= "wrack") and not (Strand.out[id] and Strand.out[id].held and Strand.out[id].prey == p) then
			p.caught = nil
		end
	end
	-- has anybody put their foot where they shouldn't?
	for i = #Strand.heaps, 1, -1 do
		local h = Strand.heaps[i]
		if h.look and clock > h.quiet then
			for _, p in People.list do
				local d = (p.pos - h.at) * FLAT
				if d.Magnitude < 12 and afoot(p) and math.abs(p.pos.Y - h.at.Y) < 2.6 and math.min(d.Magnitude, (d + p.vel * FLAT * 0.3).Magnitude) < Wrack.NEAR then
					stir(h, p, false)
					break
				end
			end
		end
	end
end

return Strand
