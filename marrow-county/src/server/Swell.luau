--!strict
-- Runs the seventh night (shared/Swell says what's in one). The Hum stops, and everything stops with it. Then it comes in,
-- and they know where you are: not because they heard you. One lot after another, with time between to see to the boards;
-- and when it goes out again every one of them stops where it is, and turns round, and goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Day = require(Shared.Day)
local Land = require(Shared.Land)
local Rules = require(Shared.Swell)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Packs = require(script.Parent.Packs)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local World = require(script.Parent.World)

-- phase: eve (it's tonight), hush, in (they're on their way, or there's another lot to come), wave, out; "" on any other night
local Swell = {
	phase = "", n = 0, night = 0, wave = 0, waves = {} :: { Rules.Wave }, sent = 0, all = 0, most = 0, fell = 0, killed = 0,
}

local FLAT = Vector3.new(1, 0, 1)
local QUIET = 9 -- how long there's nothing at all
local ROOM = 44 -- how many there can be in the whole county before no more are sent
local rng = Random.new()
local tick, aimed = 0, 0
local till, due, hold = 0, 0, 0
local slack = 1 -- it's had what it came for: there are fewer after that
local side = 0 -- which way this lot's coming from
local done = 0 -- the last night it's been and gone
local turns = 0
local back, lure = 0, nil :: Player? -- the horn's called this lot off: how many of them there'll be when they come back; and who's to blame
local owed: number? = nil -- there's a box each to come, once there's nobody looking
local members: { [Brain.Infected]: boolean } = {}

local function tell()
	workspace:SetAttribute("SwellWave", Swell.wave)
	workspace:SetAttribute("SwellOf", #Swell.waves)
	workspace:SetAttribute("SwellSide", side)
	local x = Swell.waves[Swell.wave + 1]
	-- (not before it says, and not till they've got over the horn)
	local wait = if hold > os.clock() then Rules.late(Director.hour) + (hold - os.clock()) / Day.long * 10.5 / 480 else 0
	workspace:SetAttribute("SwellNext", if back > 0 then wait elseif x then math.max(x.hour, wait) else 0)
	workspace:SetAttribute("Swell", Swell.phase)
	turns += 1
	workspace:SetAttribute("SwellTurn", turns) -- (last: whoever's listening looks at the others when this changes)
end

local function phase(to: string)
	Swell.phase = to
	tell()
	Recorder.note(nil, "swell", string.format("%s, number %d, wave %d of %d, %d in it", to, Swell.n, Swell.wave, #Swell.waves, Swell.all))
end

-- Who's still in it
local function living(): number
	local n = 0
	for w in members do
		if w.dead or w.leave or not Brain.all[w.id] then
			members[w] = nil
		else
			n += 1
		end
	end
	return n
end

local function standing(): { People.Person }
	local out = {}
	for _, p in People.list do
		if p.alive and not p.down and not p.ghost then
			table.insert(out, p)
		end
	end
	return out
end

-- Where to go for somebody: the house they're in, or where they're stood if they're daft enough to be out in it
local function where(p: People.Person): Vector3
	local h = if p.cell > 0 then World.houses[p.cell // 100] else nil
	return if h then h.Position else p.pos
end

local function aim(w: Brain.Infected, list: { People.Person })
	local best: People.Person?, far = nil, 1e9
	for _, p in list do
		local d = ((p.pos - w.pos) * FLAT).Magnitude
		if d < far then
			best, far = p, d
		end
	end
	if not best then
		return
	end
	local to = where(best)
	if not w.siege or ((w.home - to) * FLAT).Magnitude > 9 then
		w.siege, w.home, w.drift = true, to, to
		if w.state == "wander" or w.state == "curious" or w.state == "still" then
			Brain.become(w, "hunt", "hunt")
		end
		if w.state == "hunt" and not w.prey then
			Brain.go(w, to)
		end
	end
end

-- Somewhere out of sight, on the side this lot's coming from as near as may be
local function spot(p: People.Person): Vector3?
	local way = Vector3.new(math.cos(side), 0, math.sin(side))
	local best: Vector3?, most = nil, -2
	for _ = 1, 4 do
		local at = Director.treeline(p.pos, 74, 116)
		if at then
			local k = ((at - p.pos) * FLAT).Unit:Dot(way)
			if k > most then
				best, most = at, k
			end
			if k > 0.5 then
				break
			end
		end
	end
	return best
end

local function one(list: { People.Person }): boolean
	local p = list[rng:NextInteger(1, #list)]
	local at = spot(p)
	if not at then
		return false
	end
	local hard = 0
	for w in members do
		if w.kind == "crusted" or w.kind == "dowser" then
			hard += 1
		end
	end
	local kind = Rules.draw(Swell.n, Swell.wave, hard, rng:NextNumber())
	local w = Brain.spawn(kind, Director.lookOf(kind, at), at, p.pos - at, "wander")
	w.swell = true
	members[w] = true
	aim(w, { p })
	return true
end

-- He comes with the last of them, to the front, like he always does
local function leader(list: { People.Person })
	if Swell.n < 2 and #People.list < 2 then
		return
	end
	for _, p in list do
		local id = p.cell // 100
		if id > 0 and Director.admits(id) then
			local at = spot(p)
			if at then
				local w = Director.visitor(id, at)
				w.swell = true
				members[w] = true
				return
			end
		end
	end
end

-- Not one of them's to be sent any more, and any that are here stop, and go
local function drop()
	for w in members do
		if not w.dead and Brain.all[w.id] then
			Director.enough(w)
		end
	end
	table.clear(members)
end

local function start(i: number)
	local x = Swell.waves[i]
	Swell.wave, Swell.sent = i, 0
	Swell.all = math.max(1, math.floor(x.all * slack + 0.5)) + back
	back = 0
	Swell.most = x.most
	side = rng:NextNumber(-math.pi, math.pi)
	due = os.clock() + 2.5
	phase("wave")
	if x.last then
		leader(standing())
	end
end

local function out()
	drop()
	back, lure = 0, nil
	done = Swell.night
	Director.restless = false
	owed = os.clock() + 25
	phase("out")
end

-- As if it had never been: the clock's been moved, or it's morning
local function clear()
	Brain.swell, Director.restless = false, false
	table.clear(members)
	owed, back, lure = nil, 0, nil
	Swell.wave, Swell.waves, Swell.all, Swell.sent, slack = 0, {}, 0, 0, 1
	if Swell.phase ~= "" then
		phase("")
	end
end

-- (for the test panel) the next lot, now
function Swell.hurry(): boolean
	if (Swell.phase == "in" or Swell.phase == "wave") and Swell.waves[Swell.wave + 1] then
		start(Swell.wave + 1)
		return true
	end
	return false
end

function Swell.stop(): boolean
	if Swell.phase ~= "" and Swell.phase ~= "out" then
		out()
		return true
	end
	return false
end

-- Somebody's sounded the horn. There's nothing for them in here while that's going, nor for a bit after it. Half of this lot
-- never do find their way back; and the rest know very well where it came from
function Swell.horn(who: Player?, secs: number)
	if Swell.phase == "" or Swell.phase == "out" then
		return
	end
	hold, lure = os.clock() + secs, who
	if Swell.phase == "wave" then
		back = math.ceil((living() + math.max(0, Swell.all - Swell.sent)) / 2)
		for w in members do
			w.siege, w.swell = false, nil
		end
		table.clear(members)
		Swell.all, Swell.sent = 0, 0
		phase("in")
	elseif Swell.phase == "in" then
		tell()
	end
end

-- Somebody's died of it
local function lost()
	if Swell.phase ~= "wave" and Swell.phase ~= "in" then
		return
	end
	Swell.fell += 1
	if #standing() > 0 then
		return
	end
	-- there's nobody left to come for. They lose the thread, and by the time anybody's up again there's another lot
	slack = math.max(0.4, slack * 0.6)
	hold = os.clock() + 50
	drop()
	if Swell.phase == "wave" then
		if Swell.wave >= #Swell.waves then
			out()
		else
			phase("in")
		end
	end
end

-- Somebody leaves it on the step before it's light: one each, whoever's still here. Nobody's ever seen who
local left: { [Player]: { x: Packs.Pack, night: number } } = {}
local function box(n: number, fell: boolean)
	local put: { [number]: number } = {}
	for _, p in People.list do
		if not p.alive then
			continue
		end
		local id, far = p.cell // 100, 1e9
		if not Director.houses[id] then
			for other in Director.houses do
				local d = ((World.houses[other].Position - p.pos) * FLAT).Magnitude
				if d < far then
					id, far = other, d
				end
			end
		end
		local before = put[id] or 0
		put[id] = before + 1
		local door, way = Director.frontOf(id)
		local along = Vector3.new(-way.Z, 0, way.X)
		local at = Footing.clear(door + way * 3.4 + along * ((before + 1) // 2 * (if before % 2 == 0 then 2.6 else -2.6)), Vector3.zero, 0, 1.3)
		local counts, best = Rules.box(n, fell, rng:NextNumber())
		left[p.player] = { x = Packs.box(p.player, { slots = if best then { [1] = People.tool(best, 1, nil, "3") } else {}, counts = counts }, at), night = Swell.night }
	end
	Recorder.note(nil, "swell", string.format("a box each after number %d, %d died", n, Swell.fell))
end

-- and in the morning there it is
local function morning(day: number)
	for player, l in left do
		if l.night == day - 1 and player.Parent and table.find(Packs.all, l.x) then
			Net.Tell:FireClient(player, "swell", "box", l.x.at)
		end
	end
	table.clear(left)
end

function Swell.start()
	(Director.dawn :: BindableEvent).Event:Connect(morning);
	(People.died :: BindableEvent).Event:Connect(lost)
	tell()
end

function Swell.step(dt: number)
	tick += dt
	if tick < 0.5 then
		return
	end
	tick = 0
	if Director.began == 0 or #People.list == 0 then
		return
	end
	local night, hour, now = Director.night(), Rules.late(Director.hour), os.clock()
	if Swell.phase ~= "" and night ~= Swell.night then
		clear()
	end
	if Swell.phase == "" then
		local n = Rules.number(night)
		if not n or done == night or hour < Rules.EVE or hour > Rules.LAST + 0.5 then
			return
		end
		Swell.n, Swell.night, Swell.fell, Swell.wave = n, night, 0, 0
		Swell.waves = Rules.waves(n, #People.list)
		-- (they've come in on the middle of it: whatever's gone by has gone by)
		while Swell.waves[Swell.wave + 2] and Swell.waves[Swell.wave + 1].hour < hour - 0.4 do
			Swell.wave += 1
		end
		Director.restless = true
		phase("eve")
	end
	if Swell.phase == "eve" then
		if hour >= Rules.HUSH then
			Brain.swell = true
			Director.tonight()
			for _, w in Brain.all do
				if not w.siege and not w.k.apart and not w.post then
					Brain.lull(w)
				end
			end
			till = now + QUIET
			phase("hush")
		end
		return
	elseif Swell.phase == "hush" then
		if now > till then
			-- whoever was standing about is in it too
			for _, w in Brain.all do
				if not w.dead and not w.siege and not w.leave and not w.k.apart and not w.post and w.cell == 0 and People.clear(w.pos) < 170 then
					w.swell = true
					members[w] = true
				end
			end
			phase("in")
		end
		return
	elseif Swell.phase == "out" then
		if owed and now > owed and (hour > 28.4 or Director.unseen()) then
			owed = nil
			box(Swell.n, Swell.fell > 0)
		end
		return
	end

	-- it's in
	local list = standing()
	local alive = living()
	if now > aimed then
		aimed = now + 2
		for w in members do
			if not w.post then
				aim(w, list)
			end
		end
	end
	if hour >= Rules.OVER then
		out()
		return
	end
	-- they've come back, to whoever it was
	if back > 0 and now > hold then
		Swell.all, Swell.sent, due = back, 0, now
		back = 0
		side = rng:NextNumber(-math.pi, math.pi)
		phase("wave")
		return
	end
	local x = Swell.waves[Swell.wave + 1]
	if x and now > hold and hour >= x.hour then
		if Swell.phase == "wave" then
			Swell.all, Swell.sent = 0, 0 -- (any of the last lot who hadn't got here by now aren't going to)
		end
		start(Swell.wave + 1)
		return
	elseif Swell.phase ~= "wave" then
		return
	end
	if Swell.sent < Swell.all then
		if now > due and alive < Swell.most and Brain.count < ROOM and #list > 0 and not Director.calm then
			local by = lure and People.all[lure]
			if one(if by and table.find(list, by) and Land.country(by.pos) == "point" then { by } else list) then
				Swell.sent += 1
				due = now + rng:NextNumber(1.2, 3)
			else
				due = now + 0.6
			end
		end
	elseif alive == 0 then
		if x then
			phase("in")
		else
			out()
		end
	end
end

return Swell
