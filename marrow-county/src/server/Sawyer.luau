--!strict
-- What the Sawyer does (shared/Sawyer has the numbers, server/Paths who he is). His own hands have already seen it happen;
-- the sums here are the same ones. A cut's asked for with which way he was pointing and who was in the way of it, and it's
-- let through if it could have been so.
local Shared = game:GetService("ReplicatedStorage").Shared
local Lessons = require(Shared.Lessons)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Plates = require(Shared.Plates)
local Rules = require(Shared.Sawyer)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Fires = require(script.Parent.Fires)
local Hollows = require(script.Parent.Hollows)
local Logging = require(script.Parent.Logging)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local Paths = require(script.Parent.Paths)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

local Sawyer = { kerfs = {} :: { [number]: { n: number, till: number } } }

local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
local RIP, CROSS, BURN = Rules.RIP, Rules.CROSS, Rules.BURN

local function unit(x: any): Vector3?
	return if typeof(x) == "Vector3" and x == x and x.Magnitude > 0.5 and x.Magnitude < 2 then x.Unit else nil
end
local function able(p: People.Person, s: Paths.State): boolean
	return p.alive and not p.down and not p.bed and not p.caught and os.clock() >= s.till
end

-- It's hotter for that. Past the top of it and it seizes
local function heat(p: People.Person, s: Paths.State, much: number)
	local now = os.clock()
	s.hot, s.last = s.hot + much, now
	if s.hot >= 1 then
		s.hot, s.till = Rules.AFTER, now + Rules.SEIZED
		Noise.emit(p.pos + UP * 3, 82, 0.4, p.player, "item")
		Net.Tell:FireAllClients("saw", p.player, "seized", Rules.SEIZED)
		Recorder.note(p.player, "saw", "seized")
	end
	Net.Tell:FireClient(p.player, "sawheat", s.hot, math.max(0, s.till - now))
end

-- How many there are in it, just now; and one more, or none
function Sawyer.kerf(w: Brain.Infected): number
	local k = Sawyer.kerfs[w.id]
	return if k and os.clock() < k.till then k.n else 0
end
local function score(w: Brain.Infected, where: string, n: number, tilt: number)
	if w.dead or n <= 0 then
		if Sawyer.kerfs[w.id] then
			Sawyer.kerfs[w.id] = nil
			Net.Tell:FireAllClients("kerf", w.id, 0)
		end
		return
	end
	Sawyer.kerfs[w.id] = { n = n, till = os.clock() + Rules.KEEP }
	Net.Tell:FireAllClients("kerf", w.id, n, where, tilt)
end

-- One cut, in one of them. cross: the wide one. tilt: which way it lay, for whoever's drawing it
local function cut(p: People.Person, s: Paths.State, w: Brain.Infected, where: string, way: Vector3, share: number, cross: boolean, tilt: number)
	local need = Rules.need(s.sum, w.kind)
	local had = Sawyer.kerf(w)
	local fell = cross and had >= need
	local floored = w.state == "down" or w.state == "rise"
	local unaware = w.state == "still" or w.state == "root" or w.state == "stalk" or ((w.state == "wander" or w.state == "curious") and w.sure < 0.25)
	local wide = Brain.wide(w, true)
	local damage = (if cross then CROSS.damage + math.max(0, w.hp) * CROSS.share else RIP.damage) * s.sum.hurt * share * Rules.HEAD[where] * (w.k.blade ^ Rules.THROUGH)
	damage *= if floored then Rules.FLOORED elseif unaware then Rules.UNAWARE elseif wide then Moves.OPEN else 1
	damage += if fell then Rules.FELL * s.sum.hurt else 0
	local plate: string?, broke = nil, false
	if w.plates then
		plate = Plates.met(w.plates, where, way, w.face, floored)
		if plate then
			broke = if Plates.scab(plate) then Brain.crack(w, plate, 99) else Brain.crack(w, plate, Plates.weight(plate, damage * 0.7, 0, false))
			damage *= Rules.PLATE
		end
	end
	if Rules.BIG[w.kind] then
		damage = math.min(damage, CROSS.cap)
	end
	local knock = (if cross then CROSS.knock else RIP.knock) * share
	if fell and Moves.ordinary(w.kind) and not w.k.low and not w.k.firm then
		knock = math.max(knock, w.k.poise * 1.6 + 1) -- down it comes
	end
	local push = way * (if cross then 11 else 5) * share
	local fate = Brain.struck(w, where, damage, push, knock, p.player, "cut")
	if fell and fate ~= "dead" and not w.k.low and not w.aloft then
		Brain.topple(w, (way * FLAT).Unit)
		fate = if w.kind == "wendigo" then "stagger" else "down"
	end
	Net.Tell:FireAllClients("struck", w.id, where, push * (if fell then 1.5 else 1), if fell then 1.1 elseif cross then 0.9 else 0.5, fate, true, p.player, plate, broke)
	score(w, where, if fate == "dead" or fell then 0 else math.min(need, had + 1), tilt)
	Paths.learn(p, 0.25)
	People.learn(p, "fight", 1)
	Recorder.note(p.player, "cut", string.format("%s in the %s, %s: %.0f, %s", Lessons.called(w.kind, w.known), where, if fell then "felled" elseif cross then "crosscut" else "rip", damage, fate))
	if fell then
		-- and whatever was in the way of it
		local f = (way * FLAT).Unit
		local from = w.pos
		Noise.emit(from + UP, 84, 0.6, p.player, "item")
		Net.Tell:FireAllClients("felled", w.id, f, p.player)
		for _, o in table.clone(Brain.all) do
			local d = (o.pos - from) * FLAT
			local along = d:Dot(f)
			if o ~= w and not o.dead and not o.companion and not o.k.tame and not o.k.low and not o.aloft and along > 0 and along < Rules.ACROSS and (d - f * along).Magnitude < 2.2 and math.abs(o.pos.Y - from.Y) < 4 then
				local firm = not Moves.ordinary(o.kind) or o.k.firm
				local got = Brain.struck(o, "chest", Rules.UNDER, f * 9, if firm then 30 else o.k.poise + 1, p.player, "struck")
				Net.Tell:FireAllClients("struck", o.id, "chest", f * 9, 0.8, got, false, p.player, nil, nil)
			end
		end
	end
end

-- Whatever it met that isn't one of them
local function mark(p: People.Person, met: any, at: any, way: Vector3, cross: boolean, far: number)
	if typeof(met) ~= "Instance" or not (met :: Instance):IsA("BasePart") or typeof(at) ~= "Vector3" or at ~= at or (at - p.eye).Magnitude > far + 4 or (at - p.eye).Unit:Dot(way) < 0.8 then
		return
	end
	local on = (met :: any) :: BasePart
	local hard = if cross then CROSS.damage else RIP.damage
	if on:GetAttribute("Resource") == "wood" and on:GetAttribute("Cuts") then
		if Brain.clear(p.eye, at - (at - p.eye).Unit * 0.25, on) then
			Logging.chop(p, on, if cross then 3 else 1, at)
		end
		return
	elseif on.Name == "KnotCore" then
		Director.strike(on:GetAttribute("House") :: number, hard * 0.6, at)
		return
	elseif on:HasTag("Heap") then
		Strand.prod(on, p)
		return
	end
	local hollow = Hollows.hit(on, at)
	if hollow then
		Hollows.strike(hollow, at, hard * 0.8, p.player)
		return
	end
	local m = on.Parent
	local o = if m and m:IsA("Model") then Openings.by[(m:GetAttribute("Id") or 0) :: number] else nil
	if o then
		if o.glass and on.Name == "Glass" then
			Openings.smash(o, way)
		else
			Openings.bash(o, hard * 0.35, p.pos)
		end
	end
end

-- Could he have had that one, from there?
local function had(p: People.Person, way: Vector3, id: any, where: any, far: number, wide: number): Brain.Infected?
	local w = if type(id) == "number" then Brain.all[id] else nil
	if not w or w.dead or w.companion or type(where) ~= "string" or not Rules.HEAD[where] then
		return nil
	end
	local d = w.pos + UP * 3 - p.eye
	local near = if w.k.tall then 26 else 8
	return if d.Magnitude < far + near and (d.Magnitude < (if w.k.tall then near else 4) or d.Unit:Dot(way) > wide) then w else nil
end

local function told(p: People.Person, kind: string, way: Vector3, far: any, tilt: number)
	for _, q in People.list do
		if q ~= p then
			Net.Tell:FireClient(q.player, "saw", p.player, kind, way, if type(far) == "number" and far == far then math.clamp(far, 1, 100) else 30, tilt)
		end
	end
end

local ACTS = {} :: { [string]: (People.Person, Paths.State, ...any) -> () }

-- hits: { who, where }, nearest first. on, at: and what it ended in. far: how far off that was
function ACTS.rip(p: People.Person, s: Paths.State, way: any, hits: any, on: any, at: any, far: any, tilt: any)
	local d = unit(way)
	local due = Moves.due(s.due, os.clock(), Rules.every(s.sum) * 0.85)
	if not d or not due or not able(p, s) then
		return
	end
	s.due = due
	local t = if type(tilt) == "number" and tilt == tilt then tilt % math.pi else 0
	local reach = Rules.reach(s.sum)
	heat(p, s, Rules.ripHeat(s.sum))
	Noise.emit(p.eye + d * 3, Rules.loud(RIP.loud, s.hot), 0.35, p.player, "swing")
	told(p, "rip", d, far, t)
	local n, most = 0, 1 + s.sum.through
	for i = 1, if type(hits) == "table" then math.min(#hits, most) else 0 do
		local h = hits[i]
		local w = if type(h) == "table" then had(p, d, h[1], h[2], reach, 0.93) else nil
		if w then
			n += 1
			cut(p, s, w, h[2], d, if n == 1 then 1 else 0.7, false, t)
		end
	end
	if n < most then
		mark(p, on, at, d, false, reach)
	end
end

function ACTS.cross(p: People.Person, s: Paths.State, way: any, hits: any, on: any, at: any, tilt: any)
	local d = unit(way)
	local due = Moves.due(s.due, os.clock(), CROSS.every * 0.85)
	if not d or not due or not able(p, s) then
		return
	end
	s.due = due
	local t = if type(tilt) == "number" and tilt == tilt then tilt % math.pi else 0
	heat(p, s, Rules.crossHeat(s.sum))
	Noise.emit(p.eye + d * 3, Rules.loud(CROSS.loud, s.hot), 0.45, p.player, "swing")
	told(p, "cross", d, CROSS.reach, t)
	local n, seen = 0, {}
	for i = 1, if type(hits) == "table" then math.min(#hits, CROSS.most) else 0 do
		local h = hits[i]
		local w = if type(h) == "table" then had(p, d, h[1], h[2], CROSS.reach, 0.2) else nil
		if w and not seen[w] then
			seen[w] = true
			n += 1
			cut(p, s, w, h[2], d, CROSS.carry ^ (n - 1), true, t)
		end
	end
	if n == 0 then
		mark(p, on, at, d, true, CROSS.reach)
	end
end

-- Drawing it out: he's stood still for this, and everybody can see him
function ACTS.draw(p: People.Person, s: Paths.State)
	if not able(p, s) or s.it.drawn or os.clock() < (s.ready.burn or 0) - 0.25 or s.known.nodes.burn == nil then
		Net.Tell:FireClient(p.player, "saw", p.player, "no")
		return
	end
	s.it.drawn = os.clock()
	Noise.emit(p.pos + UP * 3, 70, 0.2, p.player, "item")
	for _, q in People.list do
		if q ~= p then
			Net.Tell:FireClient(q.player, "saw", p.player, "draw", BURN.wind)
		end
	end
end

local function drop(p: People.Person, s: Paths.State)
	if s.it.drawn then
		s.it.drawn = nil
		for _, q in People.list do
			if q ~= p then
				Net.Tell:FireClient(q.player, "saw", p.player, "drop")
			end
		end
	end
end
function ACTS.drop(p: People.Person, s: Paths.State)
	drop(p, s)
end

-- Where it came down
local function burst(p: People.Person, s: Paths.State, at: Vector3, way: Vector3)
	local wide, eye = Rules.wide(s.sum), at + UP * 1.2
	Net.Tell:FireAllClients("sawburst", at, wide, p.player)
	Noise.emit(at, BURN.loud, 1, p.player, "gun")
	local n, lit, dead = 0, 0, 0
	for id, w in table.clone(Brain.all) do
		if w.dead or w.companion or w.k.tame then
			continue
		end
		local d = w.pos + UP * 2.5 - at
		local far = d.Magnitude
		local kerfs = Sawyer.kerf(w)
		local near = far < wide and (far < 4 or Brain.clear(eye, w.pos + UP * 3) or Brain.clear(eye, w.pos + UP * 5))
		if near then
			n += 1
			local away = if (d * FLAT).Magnitude > 0.1 then (d * FLAT).Unit else way
			local k = math.clamp(1 - far / wide, 0, 1)
			local much = Rules.burst(s.sum, far) * (if Rules.BIG[w.kind] then 0.7 else 1)
			local fate = Brain.struck(w, if far < 5 then "chest" else "belly", much, away * (8 + 20 * k), 110 * k + 20, p.player, "fire")
			Net.Tell:FireAllClients("struck", id, "chest", away * (8 + 20 * k), 0.4 + 0.4 * k, fate, false, p.player, nil, nil)
			if fate == "dead" then
				dead += 1
				score(w, "chest", 0, 0)
				continue
			end
		end
		if near or (kerfs > 0 and far < BURN.catch) then
			-- (it gets in where he's cut them)
			lit += 1
			Fires.light(w, p.player, (BURN.lit + BURN.kerf * kerfs) * s.sum.dry)
			score(w, "chest", 0, 0)
		end
	end
	-- He's no better off for standing next to it than they are. His friends are: it knows whose side they're on
	local mine = (p.pos + UP * 2.5 - at).Magnitude
	if p.alive and mine < wide * 0.9 and Brain.clear(eye, p.pos + UP * 3) then
		People.hurt(p, BURN.yours * (1 - mine / (wide * 0.9)) ^ 0.7, at, "fire")
	end
	if s.sum.line > 0 then
		local side = (way * FLAT).Unit:Cross(UP)
		for i = -1, 1 do
			local q = at + side * i * 6.5
			if i == 0 or Brain.clear(eye, q + UP * 1.2) then
				Fires.start(q, p.player, true)
			end
		end
	end
	local who = People.all[p.player]
	if who then
		Strand.disturb(at, who)
	end
	Recorder.note(p.player, "burn", string.format("%d in it, %d alight, %d dead", n, lit, dead))
end

-- And away it goes. at: where it'll come down, if nothing's moved
function ACTS.throw(p: People.Person, s: Paths.State, way: any, at: any)
	local d, since = unit(way), s.it.drawn
	if not d or not since or typeof(at) ~= "Vector3" or at ~= at or os.clock() - since < BURN.wind * 0.8 or not able(p, s) then
		drop(p, s)
		Net.Tell:FireClient(p.player, "saw", p.player, "no")
		return
	end
	s.it.drawn = nil
	local to = at - p.eye
	if to.Magnitude > BURN.far + 8 or (to.Magnitude > 4 and to.Unit:Dot(d) < 0.9) or not Paths.take(s, "burn", Rules.wait(s.sum, "burn")) then
		Net.Tell:FireClient(p.player, "saw", p.player, "no")
		return
	end
	-- (a little short of it, so it isn't inside whatever it met)
	local stop = if to.Magnitude > 1 then p.eye + to - to.Unit * 0.6 else at
	heat(p, s, BURN.heat * s.sum.heat)
	Net.Tell:FireClient(p.player, "pathwait", "burn", Rules.wait(s.sum, "burn"))
	for _, q in People.list do
		if q ~= p then
			Net.Tell:FireClient(q.player, "saw", p.player, "throw", d, stop)
		end
	end
	task.delay(to.Magnitude / BURN.speed, burst, p, s, stop, d)
end

-- Hooked up -------------------------------------------------------------------------------------------------------------------

Paths.does.sawyer = {
	worth = Rules.WORTH,
	act = function(p: People.Person, s: Paths.State, what: string, ...: any)
		local f = ACTS[what]
		if f then
			f(p, s, ...)
		end
	end,
	off = function(p: People.Person, s: Paths.State)
		drop(p, s)
	end,
	step = function(p: People.Person, s: Paths.State, dt: number)
		local now = os.clock()
		s.hot = Rules.cool(s.hot, now - s.last, dt)
		if s.it.drawn and (now - s.it.drawn > 9 or p.down or p.caught) then
			drop(p, s)
		end
	end,
	-- A blow caught just as it came, and he's learnt what to do about it: it's a Crosscut, and it costs him nothing
	caught = function(p: People.Person, s: Paths.State, ids: { any }, way: Vector3)
		if s.sum.kick <= 0 or not able(p, s) then
			return
		end
		for i = 1, math.min(3, #ids) do
			local w = Brain.all[ids[i]]
			if w and not w.dead and not w.companion and ((w.pos - p.pos) * FLAT).Magnitude < CROSS.reach then
				cut(p, s, w, "chest", way, 1, true, 0.3)
				Net.Tell:FireAllClients("saw", p.player, "cross", way, CROSS.reach, 0.3)
				return
			end
		end
	end,
}

local due = 0
function Sawyer.step(dt: number)
	due -= dt
	if due > 0 then
		return
	end
	due = 0.5
	local now = os.clock()
	for id, k in Sawyer.kerfs do
		if now >= k.till or not Brain.all[id] then
			Sawyer.kerfs[id] = nil
			Net.Tell:FireAllClients("kerf", id, 0)
		end
	end
end

return Sawyer
