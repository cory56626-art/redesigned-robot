--!strict
-- Standers. There are two or three of them in the woods from the second day on, stood among the dead trees with their arms
-- up, and there's nothing to tell you which. They leave you alone till you've gone by. After that they come after you, but
-- only for as long as nobody's looking: turn round, and it's a tree, a little nearer than it was. One that gets to you
-- stands over you for a moment first. It'll break off for an axe, or a roof, or for being looked at till it loses patience.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Stander = require(Shared.Stander)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Flares = require(script.Parent.Flares)
local Footing = require(script.Parent.Footing)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local World = require(script.Parent.World)

-- prey: who it's going after. passed: how long they've had their back to it, near by; alone: how long since anybody had
-- their eyes on it; wait: how long that has to be before it'll stir; loom: how long it's been stood over them, and told: they've been let know; stare: how
-- long it's been looked at from close to; lost: how long since it had any idea where they were; yard: the house it's gone
-- to stand outside of; open: it's given up pretending, and for how long
type Mind = {
	w: Brain.Infected, prey: People.Person?, passed: number, alone: number, wait: number, loom: number, told: boolean, stare: number, stirred: boolean, lost: number,
	yard: number?, open: number, hp: number, began: number, stops: number, was: Vector3,
}

local Copse = { all = {} :: { [number]: Mind }, most = nil :: number? } -- most: how many there ought to be, if it isn't to go by the day

local FLAT = Vector3.new(1, 0, 1)
local LOOKS = { "stander_hunter" }
local WIDE, HIGH = 1.62, 0.76 -- as much as anybody's screen takes in, and something over for the news taking its time
local TOP, MID = Vector3.new(0, 7.4, 0), Vector3.new(0, 4.4, 0)
local HOUSES = { 1, 20 } -- with trees round them, and a yard
local rng = Random.new()
local slow, sown, left = 0, -1, 0

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Days there have been before this one. Nobody's met one on the first
local function days(): number
	return if Director.hour >= 5.5 then Director.day - 1 else math.max(0, Director.day - 2)
end

-- Who has their eyes on something that size standing there, if anybody has
local function watcher(at: Vector3): People.Person?
	for _, p in People.list do
		if p.alive and (p.eye - at).Magnitude < Stander.far(People.dark, p.light, Noise.lit) and Stander.within(p.eye, p.gaze, at, WIDE, HIGH, 0) then
			if Brain.clear(p.eye, at + TOP) or Brain.clear(p.eye, at + MID) then
				return p
			end
		end
	end
	return nil
end
Copse.watcher = watcher

-- With one of those burning by it, it's as good as looked at from every side
local function lit(at: Vector3): boolean
	for _, f in Flares.all do
		if f.age > Flares.TAKES and (f.light.at - at).Magnitude < 19 then
			return true
		end
	end
	return false
end

-- on their feet, on dry land, and here long enough to have got their bearings
local function fair(p: People.Person): boolean
	return p.alive and not p.down and not p.ghost and p.deep < 2.4 and People.all[p.player] == p and os.clock() - p.bornAt > 8
end

-- It doesn't go into the town, or down to the water
local function trees(p: Vector3): boolean
	local where = Land.country(p)
	return where == "woods" or where == "point"
end

-- How many are after somebody already
local function after(p: People.Person): number
	local n = 0
	for _, m in Copse.all do
		if m.prey == p then
			n += 1
		end
	end
	return n
end

-- A tree
local function plant(w: Brain.Infected)
	if w.state ~= "root" then
		Brain.become(w, "root", "root")
	end
	w.vel, w.pace = Vector3.zero, 0
	w.legs, w.leg, w.target, w.passing = {}, 1, nil, false
	w.look_ = nil
end

local function forget(m: Mind)
	m.prey, m.passed, m.loom, m.lost, m.open, m.stare, m.stirred, m.told = nil, 0, 0, 0, 0, 0, false, false
	m.w.prey = nil
	m.wait = rng:NextNumber(1, 2.5)
end

-- Enough of that
local function break_(m: Mind, p: People.Person, why: string)
	local w = m.w
	m.prey, m.open, m.alone, m.loom, m.stare, m.stirred, m.lost, m.told = p, 0.01, 0, 0, 0, false, 0, false
	w.prey, w.look_, w.repath = p.player, p.eye, 9
	w.cool = math.max(w.cool, 0.5)
	Brain.become(w, "hunt", "hunt")
	Net.Tell:FireAllClients("stir", w.id, 1)
	Recorder.note(p.player, "stander", why)
end

-- In the open, and there's no more pretending: till they're away, or till they turn their back
local function fight(m: Mind, dt: number)
	local w = m.w
	local p = m.prey
	m.open += dt
	if not p or not fair(p) or p.cell ~= 0 or not trees(p.pos) or flat(p.pos, w.pos) > 48 then
		plant(w)
		forget(m)
		return
	end
	local d = flat(p.pos, w.pos)
	local sees = Brain.clear(w.pos + MID, p.eye)
	w.prey, w.look_ = p.player, p.eye
	w.seen = if sees then 0 else w.seen + dt
	w.repath += dt
	m.alone = if watcher(w.pos) or lit(w.pos) then 0 else m.alone + dt
	if w.seen > 7 then
		plant(w)
		forget(m)
	elseif d < w.k.reach and math.abs(p.pos.Y - w.pos.Y) < 5.4 and sees then
		if w.cool <= 0 and Brain.turn(w, p.player) then
			Brain.wind(w)
		end
	elseif m.alone > 1.4 and d > 9 and m.open > 3 then
		-- they've turned their back on it. It goes quiet again
		m.open, m.wait, m.loom = 0, 0.2, 0
		Brain.become(w, "stalk", "stalk")
	elseif w.repath > 0.25 then
		Brain.go(w, p.pos)
	end
end

-- Whoever's in there will look out sooner or later. It goes and stands where they'll see it
local function haunt(m: Mind, id: number)
	local w = m.w
	local middle = World.houses[id].Position
	if m.alone < m.wait or Nav.close(w.pos.X, w.pos.Z, 21) then
		plant(w)
		w.face = (middle - w.pos).Unit
	else
		Brain.become(w, "stalk", "stalk")
		w.pace, w.look_ = 6.5, middle + Vector3.new(0, 5, 0)
		w.repath += 0.07
		if not w.target or w.repath > 3 then
			local out = (w.pos - middle) * FLAT
			Brain.go(w, middle + out.Unit * math.max(30, out.Magnitude - 30))
		end
	end
end

local function mind(w: Brain.Infected, dt: number)
	local m = Copse.all[w.id]
	if not m then
		return
	end
	if w.hp < m.hp then
		-- somebody knows
		m.hp = w.hp
		local by = if w.prey then People.all[w.prey] else nil
		if by and m.open == 0 and w.state ~= "attack" then
			break_(m, by, "struck")
			return
		end
	end
	if w.state == "attack" then
		m.loom, m.alone = 0, 0
		return
	elseif w.state == "hunt" or w.state == "curious" then
		if m.open == 0 then
			m.open = 0.01
			Brain.become(w, "hunt", "hunt")
		end
		fight(m, dt)
		return
	end

	-- nobody within a mile of it, and it might as well be one
	local near = People.clear(w.pos)
	local p = m.prey
	if not p and near > 60 and not m.yard then
		m.alone += dt
		if w.state ~= "root" then
			plant(w)
		end
		return
	end
	local by = watcher(w.pos)
	local seen = by ~= nil or lit(w.pos)
	m.alone = if seen then 0 else m.alone + dt

	if p and (not fair(p) or not trees(w.pos)) then
		forget(m)
		p = nil
	end
	if not p then
		if m.yard then
			if People.dark < 0.35 then
				m.yard = nil
			else
				haunt(m, m.yard)
			end
		elseif w.state ~= "root" then
			plant(w)
		end
		-- has anybody gone by?
		local best: People.Person?, far = nil, 1e9
		local many = if days() >= 3 then 2 else 1
		for _, q in People.list do
			if fair(q) and q.cell == 0 and trees(q.pos) then
				local d = flat(q.pos, w.pos)
				-- it goes by what comes up out of the ground, like the rest of them; creep, and you may get by
				local pace = (q.vel * FLAT).Magnitude
				-- (unless it's them it came for, and here they are)
				local reach = if m.yard then 44 elseif q.crouch or pace < 0.5 then 11 elseif pace > 9 then 36 else 27
				if d < reach and d < far and math.abs(q.pos.Y - w.pos.Y) < 14 and after(q) < many then
					best, far = q, d
				end
			end
		end
		if best and not seen then
			m.passed += dt
			if m.passed > 0.8 and m.alone > m.wait then
				m.prey, m.passed, m.loom, m.lost, m.began, m.stops, m.yard = best, 0, 0, 0, os.clock(), 0, nil
				m.wait = 0.35
				Recorder.note(best.player, "stander", string.format("after them, from %.0f", far))
			end
		else
			m.passed = math.max(0, m.passed - dt * 2)
		end
		return
	end

	local d = flat(p.pos, w.pos)
	if p.cell ~= 0 then
		-- indoors. It'll wait, where it can be seen from the window
		local id = p.cell // 100
		m.loom, m.lost = 0, 0
		if table.find(HOUSES, id) and d < 150 then
			haunt(m, id)
		else
			plant(w)
			forget(m)
		end
		return
	end
	m.lost = if d < 42 or Brain.clear(w.pos + TOP, p.eye) then 0 else m.lost + dt
	if m.lost > 8 or d > 95 then
		Recorder.note(p.player, "stander", string.format("lost them after %.0f s, looked at %d times", os.clock() - m.began, m.stops))
		plant(w)
		forget(m)
		return
	end

	if seen then
		if w.state ~= "root" then
			m.stops += 1
			m.wait = rng:NextNumber(0.3, 0.9)
			plant(w)
		end
		m.loom = math.max(0, m.loom - dt * 0.5)
		-- it can't keep that up for ever, with somebody's face that close to it
		if by and flat(by.pos, w.pos) < 9 then
			m.stare += dt
			if m.stare > 4.2 and not m.stirred then
				m.stirred = true
				Net.Tell:FireAllClients("stir", w.id, 0.5)
			elseif m.stare > 6.6 and fair(by) then
				break_(m, by, "stared at")
			end
		else
			m.stare, m.stirred = math.max(0, m.stare - dt), false
		end
		return
	end
	m.stare = math.max(0, m.stare - dt * 0.5)
	if m.alone < m.wait then
		return
	end

	w.look_ = p.eye
	Brain.become(w, "stalk", "stalk")
	local pace = (p.vel * FLAT).Magnitude
	if d < Stander.LOOM + (if m.told then 2.2 else 0) and math.abs(p.pos.Y - w.pos.Y) < 4.5 and Brain.clear(w.pos + MID, p.eye) then
		-- right behind them, and going where they go. It has all the time in the world, unless they stop
		if not m.told then
			m.told = true
			Net.Tell:FireAllClients("loom", w.id, p.player, Stander.WAIT)
			Recorder.note(p.player, "stander", string.format("over them after %.0f s, looked at %d times", os.clock() - m.began, m.stops))
		end
		m.loom += dt * (if pace > 2.5 then 0.45 else 1)
		w.pace = if pace > 0.8 then math.clamp(pace + (d - 5.4) * 1.8, 0, 11) else 0
		if m.loom > Stander.WAIT and Brain.turn(w, p.player) then
			w.prey, m.open = p.player, 0.01
			Brain.wind(w)
			return
		end
	else
		m.loom = math.max(0, m.loom - dt * 0.5)
		m.told = m.told and m.loom > 0
		-- however fast they're going, a bit faster; but it can't keep up with anybody who runs
		w.pace = if d > 16 then math.clamp(pace * 1.25 + 1.5, 3.6, 12.5) else math.clamp(pace + 2.2, 2.8, 11)
	end
	w.repath += dt
	if w.pace > 0 and (w.repath > 0.3 or not w.target) then
		Brain.go(w, p.pos)
	end
end

-- Where they stand ------------------------------------------------------------------------------------------------------------

-- up the forest road and along the creek, round the back of the farm, up to the cutting; and out on the point
local WAYS: { { line: { Vector3 }, much: number } } = { { line = Land.road, much = 4 }, { line = Land.tallow, much = 3 }, { line = Land.path, much = 2 }, { line = Land.creek, much = 1 }, { line = Land.climb, much = 0.7 } }

local function spot(): Vector3?
	local sum = 0
	for _, w in WAYS do
		sum += w.much
	end
	local r = rng:NextNumber(0, sum)
	local line = WAYS[1].line
	for _, w in WAYS do
		r -= w.much
		if r <= 0 then
			line = w.line
			break
		end
	end
	local from = line[rng:NextInteger(1, #line)]
	local a, out = rng:NextNumber(0, 6.283), rng:NextNumber(12, 27)
	local x, z = from.X + math.cos(a) * out, from.Z + math.sin(a) * out
	local y = Land.height(x, z)
	local at = Vector3.new(x, y, z)
	if not trees(at) or Land.outside(x, z) > 0 or y > 40 or Footing.deep(at, y) > 0 or Land.toRoad(x, z) < 9.5 or Land.near(Land.path, x, z) < 6 or Land.near(Land.creek, x, z) < 10 or Land.yard(x, z) < 0.75 or Nav.close(x, z, 16) then
		return nil
	end
	-- somewhere level enough for a tree to have come up straight, and not in one
	for i = 0, 3 do
		if math.abs(Land.height(x + math.cos(i * 1.571) * 1.5, z + math.sin(i * 1.571) * 1.5) - y) > 1 then
			return nil
		end
	end
	if (Footing.clear(at, Vector3.zero, 0, 2.4) - at).Magnitude > 0.05 then
		return nil
	end
	for _, m in Copse.all do
		if flat(m.w.pos, at) < 45 then
			return nil
		end
	end
	return if People.clear(at) > 72 and not watcher(at) then at else nil
end

function Copse.add(at: Vector3, face: Vector3?): Brain.Infected
	local w = Brain.spawn("stander", LOOKS[rng:NextInteger(1, #LOOKS)], at, face, "root")
	w.mood = "root"
	Copse.all[w.id] = {
		w = w, prey = nil, passed = 0, alone = 0, wait = 0.5, loom = 0, told = false, stare = 0, stirred = false, lost = 0, yard = nil, open = 0, hp = w.hp, began = 0, stops = 0, was = w.pos,
	}
	return w
end

local function sow()
	local since = days()
	local living = 0
	for id, m in Copse.all do
		if m.w.dead or not Brain.all[id] then
			Copse.all[id] = nil
		else
			living += 1
		end
	end
	if since ~= sown then
		-- a new morning. None of them's where it was
		sown = since
		left = math.max(0, (Copse.most or (if since < 1 then 0 else math.min(since + 1, 5))) - living)
		for _, m in Copse.all do
			if not m.prey and People.clear(m.w.pos) > 72 and not watcher(m.w.pos) then
				for _ = 1, 30 do
					local to = spot()
					if to then
						Brain.place(m.w, to)
						plant(m.w)
						m.yard = nil
						break
					end
				end
			end
		end
	end
	if left > 0 then
		for _ = 1, 8 do
			local at = spot()
			if at then
				left -= 1
				Copse.add(at)
				break
			end
		end
	end
	-- One more tree in the yard than there was
	if People.dark > 0.6 then
		for _, id in HOUSES do
			local inside, got = false, 0
			for _, p in People.list do
				inside = inside or (p.alive and p.cell // 100 == id)
			end
			local best: Mind?, far = nil, 230
			for _, m in Copse.all do
				local d = flat(m.w.pos, World.houses[id].Position)
				if m.yard == id or (m.prey and d < 60) then
					got += 1
				elseif not m.prey and not m.yard and m.w.state == "root" and d < far and Land.side(m.w.pos) == Land.side(World.houses[id].Position) and People.clear(m.w.pos) > 40 then
					best, far = m, d
				end
			end
			if inside and best and got < (if since >= 3 then 2 else 1) and rng:NextNumber() < 0.05 then
				best.yard = id
			end
		end
	end
end

function Copse.start()
	Brain.minds.stander = mind;
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number)
		local m = Copse.all[id]
		if not m then
			return
		end
		Copse.all[id] = nil
		local w = m.w
		-- it comes down like one, and everything for a good way round knows about it
		task.delay(1.25, function()
			Noise.emit(w.pos + Vector3.new(0, 1, 0), 70, 1.5, nil, "body")
			-- and there's timber in it
			local side = Vector3.new(-w.face.Z, 0, w.face.X)
			for i = -1, 1, 2 do
				local at = w.pos + side * (1.9 * i)
				Home.lay("plank", Vector3.new(at.X, Land.height(at.X, at.Z) + 0.05, at.Z), 1, 1)
			end
		end)
	end)
end

function Copse.step(dt: number)
	slow += dt
	if slow > 0.5 and #People.list > 0 then
		slow = 0
		sow()
	end
end

return Copse
