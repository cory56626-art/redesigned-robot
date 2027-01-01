--!strict
-- Guns, as far as the county's concerned: what's in them, what comes out, whoever's in the way of it, and everything for
-- half a mile that heard. Your own hands have already seen it happen (client/Gun); the sums here are the same ones, so
-- unless somebody's cheating the two agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Items = require(game:GetService("ReplicatedStorage").Shared.Items)
local Grades = require(Shared.Grades)
local Guns = require(Shared.Guns)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Plates = require(Shared.Plates)
local Archery = require(script.Parent.Archery)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Fires = require(script.Parent.Fires)
local Flares = require(script.Parent.Flares)
local Hollows = require(script.Parent.Hollows)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

local Gunfire = {}

local HEAD = { head = 2.3, chest = 1, belly = 0.9, armL = 0.45, armR = 0.45, legL = 0.55, legR = 0.55 } :: { [string]: number }
local MOST = 12 -- people one shot can be about

-- left: the one in the other hand
local function inHand(p: People.Person, left: any): (People.Tool?, Guns.Gun?)
	local t = if left == true then People.left(p) else p.slots[p.hand]
	local g = if t then Grades.gun(t.name, t.kit) else nil
	if g and g.fault then return nil, nil end
	return t, g
end

-- One more thing done to it. Sending it straight back puts right anything their hands had wrong
local function did(p: People.Person, t: People.Tool, load: number)
	t.load, t.rev = load, (t.rev or 0) + 1
	People.sendBag(p)
end

-- Whoever it went through, and whatever it ended up in
local function strike(p: People.Person, g: Guns.Gun, way: Vector3, w: Brain.Infected, parts: { [string]: number })
	local far = (w.pos + Vector3.new(0, 3, 0) - p.eye).Magnitude
	local floored = w.state == "down" or w.state == "rise"
	local reach = Guns.reach(g, far)
	local total, impact, best, most, plate, broke = 0, 0, "chest", -1, nil :: string?, false
	for where, n in parts do
		local d = g.damage * n * reach * HEAD[where] * (w.k.shot or 1)
		local set = w.plates
		local on = if set then Plates.met(set, where, way, w.face, floored) else nil
		if on and Plates.scab(on) then
			Brain.crack(w, on, 99)
			plate, broke = on, true
		elseif on then
			broke = Brain.crack(w, on, Plates.shot(on, g.plate) * n * (if where == "head" then 1.25 else 1)) or broke
			d *= g.past
			plate = on
		elseif set and where == "head" then
			d *= 1.25 -- what's under there never sees daylight
		end
		total += d
		impact += g.impact * n * reach * (if where == "head" then 1.35 else 1)
		if d > most then
			best, most = where, d
		end
	end
	local n = 0
	for _, k in parts do
		n += k
	end
	local push = way * (g.push * n * reach)
	if g.lames and (best == "legL" or best == "legR") and Moves.ordinary(w.kind) then
		w.limp = math.min(0.99, w.limp + g.lames) -- (it's still in there)
	end
	local fate = Brain.struck(w, best, total, push, impact, p.player, "shot")
	if g.fire and fate ~= "dead" then
		Fires.light(w, p.player, g.fire)
	end
	Net.Tell:FireAllClients("struck", w.id, best, push, math.clamp(0.55 + total / 110, 0.6, 1.5), fate, false, p.player, plate, broke)
	Recorder.note(p.player, "shot", string.format("%s in the %s with %s at %.0f, %.0f damage%s: %s", w.kind, best, g.name, far, total, if broke then ", plate off" elseif plate then ", plated" else "", fate))
end

local function mark(p: People.Person, g: Guns.Gun, way: Vector3, on: BasePart, at: Vector3, n: number)
	local hard = g.damage * n
	if on.Name == "KnotCore" then
		Director.strike(on:GetAttribute("House") :: number, math.min(60, hard * 0.45), at)
		return
	elseif on:HasTag("Heap") then
		Strand.prod(on, p)
		return
	end
	local hollow = Hollows.hit(on, at)
	if hollow then
		Hollows.strike(hollow, at, math.min(34, hard * 0.4), p.player)
		return
	end
	local m = on.Parent
	local s = if m and m:IsA("Model") then Openings.by[(m:GetAttribute("Id") or 0) :: number] else nil
	if s then
		if s.glass and on.Name == "Glass" then
			Openings.smash(s, way)
		else
			Openings.bash(s, math.min(16, hard * 0.12), p.pos)
		end
	end
end

-- way: which way it was pointing. hits: { who, where, how many of them, how much was left }. marks: { what, where on it,
-- how many }. ends: where they stopped, for the others to see
function Gunfire.shoot(p: People.Person, way: any, hits: any, marks: any, ends: any, other: any)
	local t, g = inHand(p, other)
	if not t or not g or g.power or typeof(way) ~= "Vector3" or way ~= way or way.Magnitude < 0.5 or way.Magnitude > 2 then
		return
	end
	-- A tame can finish between aiming and the shot reaching the server.
	-- Reject a stale dog-only hit before spending a round. Mixed hits keep
	-- the full pellet budget for what was behind the dog.
	if type(hits) == "table" and #hits > 0 and (type(marks) ~= "table" or #marks == 0) then
		local onlyDogs = true
		for i = 1, math.min(#hits,MOST) do
			local h = hits[i]
			local w = if type(h) == "table" then Brain.all[h[1]] else nil
			if not w or not w.companion then onlyDogs = false break end
		end
		if onlyDogs then People.sendBag(p) return end
	end
	way = way.Unit
	local load, seed, rev = t.load or 0, t.seed or 1, t.rev or 0
	local live, _, jam = Guns.read(load)
	local what = Guns.pull(g, t.wear, seed, rev, load)
	local due = Moves.due(t.due or 0, os.clock(), g.every * 0.8)
	if live < 1 or jam > 0 or what == "dud" or what == "bind" or not due then
		People.sendBag(p) -- they'd got ahead of themselves
		return
	end
	t.due = due
	t.wear = math.max(0.02, t.wear - 1 / g.life)
	local gone = g.breaks == true and t.wear <= 0.021
	if gone then
		-- (one of two, and there's still the other)
		local mine = p.slots[p.hand]
		if mine == t then
			People.lose(p, p.hand)
		elseif mine then
			mine.mate = nil
		end
	end
	did(p, t, Guns.after(g, load, what, seed, rev))
	if gone then
		Net.Tell:FireClient(p.player, "broke", t.name)
		Recorder.note(p.player, "broke", t.name)
	end
	Noise.with = if t.suppressed then nil else g.name
	Noise.emit(p.eye + way * 2, Guns.report(g, t.suppressed), 0.4, p.player, "gun")
	Noise.with = nil
	Director.shot(p.pos)
	-- everyone else sees it leave the end of the barrel
	local seen = {}
	if type(ends) == "table" then
		for i = 1, math.min(#ends, 9) do
			if typeof(ends[i]) == "Vector3" and ends[i] == ends[i] then
				table.insert(seen, ends[i])
			end
		end
	end
	for _, q in People.list do
		if q ~= p then
			Net.Tell:FireClient(q.player, "shot", p.seat, g.name, way, seen, t.suppressed, other == true)
		end
	end
	Recorder.note(p.player, "fired", string.format("%s, %s, wear %.2f, %d left", g.name, what, t.wear, live - 1))
	local met: { [Brain.Infected]: { [string]: number } } = {}
	local left = g.shot * g.through
	local most = g.most or 420
	local stopped: Brain.Infected? = nil
	if type(hits) == "table" then
		for i = 1, math.min(#hits, MOST) do
			local h = hits[i]
			local w = if type(h) == "table" then Brain.all[h[1]] else nil
			if w and not w.companion and not w.dead and HEAD[h[2]] and type(h[3]) == "number" and h[3] == h[3] and type(h[4]) == "number" and h[4] == h[4] then
				local d = w.pos + Vector3.new(0, 3, 0) - p.eye
				if d.Magnitude < most + 6 and (d.Magnitude < (if w.k.tall then 26 else 9) or d.Unit:Dot(way) > 0.9) then
					local n = math.clamp(h[3] // 1, 0, left)
					left -= n
					local parts = met[w] or {}
					parts[h[2]] = (parts[h[2]] or 0) + n * math.clamp(h[4], 0.2, 1)
					met[w] = parts
					stopped = stopped or w
				end
			end
		end
	end
	if g.fire then
		-- and it goes on burning, wherever that's got to: at the feet of whoever stopped it, or as far as it'll fly
		local w = stopped
		if w then
			Flares.loose(p, w.pos + Vector3.new(0, 3, 0) - way * 1.3, way * -5 + Vector3.new(0, 5, 0), t.name)
		else
			Flares.loose(p, p.eye + way * 1.1, way * Flares.SPEED + Vector3.new(0, 6, 0), t.name)
		end
	end
	for w, parts in met do
		strike(p, g, way, w, parts)
	end
	if type(marks) == "table" then
		for i = 1, math.min(#marks, 5) do
			local m = marks[i]
			if type(m) == "table" and typeof(m[1]) == "Instance" and (m[1] :: Instance):IsA("BasePart") and typeof(m[2]) == "Vector3" and m[2] == m[2] and type(m[3]) == "number" then
				if (m[2] - p.eye).Magnitude < most + 6 then
					mark(p, g, way, m[1], m[2], math.clamp(m[3], 0, g.shot))
				end
			end
		end
	end
end

-- What's on the string, gone. The rest of it's what any arrow does (Archery). It's one kind or the other by what was put on
-- it, and not by what they say now
function Gunfire.loose(p: People.Person, from: any, way: any, who: any, where: any, at: any)
	local t, g = inHand(p, nil)
	if not t or not g or not g.power then
		return
	end
	local live, _, _, blunt = Guns.read(t.load)
	if live < 1 then
		People.sendBag(p)
		return
	end
	local before = Archery.flown
	Archery.shoot(p, from, way, nil, who, where, at, if blunt > 0 then "blunts" else "arrows", g)
	if Archery.flown == before then
		People.sendBag(p)
		return
	end
	t.wear = math.max(0.02, t.wear - p.sk.wear / g.life)
	local gone = g.breaks == true and t.wear <= 0.021
	if gone and p.slots[p.hand] == t then
		People.lose(p, p.hand)
	end
	did(p, t, 0)
	if gone then
		Net.Tell:FireClient(p.player, "broke", t.name)
		Recorder.note(p.player, "broke", t.name)
	end
end

-- A click
function Gunfire.snap(p: People.Person, left: any)
	local t, g = inHand(p, left)
	if not t or not g then
		return
	end
	local load, seed, rev = t.load or 0, t.seed or 1, t.rev or 0
	local live, _, jam = Guns.read(load)
	if live < 1 or jam > 0 then
		return -- there was nothing in it to go wrong
	end
	local what = Guns.pull(g, t.wear, seed, rev, load)
	if what ~= "dud" and what ~= "bind" then
		People.sendBag(p)
		return
	end
	did(p, t, Guns.after(g, load, what, seed, rev))
	Recorder.note(p.player, "jam", string.format("%s: %s, wear %.2f", g.name, what, t.wear))
end

-- One good heave at whatever's stuck
function Gunfire.rack(p: People.Person, left: any)
	local t, g = inHand(p, left)
	if not t or not g then
		return
	end
	local live, spent, jam, rest = Guns.read(t.load)
	did(p, t, Guns.load(live, spent, math.max(0, jam - 1), rest))
end

-- Out with the empties
function Gunfire.tip(p: People.Person, left: any)
	local t, g = inHand(p, left)
	if not t or not g then
		return
	end
	local live, _, jam, rest = Guns.read(t.load)
	did(p, t, Guns.load(live, 0, jam, rest))
end

-- And one more in; or a strip of them. kind: which sort of arrow, if that's what it takes
function Gunfire.feed(p: People.Person, left: any, kind: any)
	local t, g = inHand(p, left)
	if not t or not g then
		return
	end
	local live, spent, jam, rest = Guns.read(t.load)
	local ammo = if g.power and kind == "blunts" then "blunts" else g.ammo
	local n = math.min(g.fed or 1, g.holds - live - spent, p.counts[ammo] or 0)
	if jam > 0 or n < 1 then
		People.sendBag(p)
		return
	end
	p.counts[ammo] -= n
	if g.power then
		rest = if ammo == "blunts" then 1 else 0
	end
	did(p, t, Guns.load(live + n, spent, 0, rest))
end

-- How many nails there are to put a board up with: what's in your pocket, and what's in the thing you'd do it with. And one
-- of them's been used
local function nailer(p: People.Person): (People.Tool?, number)
	local t = p.slots[p.hand]
	local live, _, jam = Guns.read(if t then t.load else 0)
	return if t and Guns.all[t.name] and Guns.all[t.name].ammo == "nails" and jam == 0 and live > 0 then t else nil, live
end
function Gunfire.nails(p: People.Person): number
	local t, live = nailer(p)
	return Items.have(p.counts, "nails") + (if t then live else 0)
end
function Gunfire.nail(p: People.Person)
	local t, live = nailer(p)
	if t then
		local _, spent, _, rest = Guns.read(t.load)
		did(p, t, Guns.load(live - 1, spent, 0, rest))
	else
		People.use(p, "nails", 1, true)
	end
end

return Gunfire
