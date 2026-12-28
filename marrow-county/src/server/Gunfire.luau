--!strict
-- Guns, as far as the county's concerned: what's in them, what comes out, whoever's in the way of it, and everything for
-- half a mile that heard. Your own hands have already seen it happen (client/Gun); the sums here are the same ones, so
-- unless somebody's cheating the two agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Guns = require(Shared.Guns)
local Net = require(Shared.Net)
local Plates = require(Shared.Plates)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Hollows = require(script.Parent.Hollows)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

local Gunfire = {}

local HEAD = { head = 2.3, chest = 1, belly = 0.9, armL = 0.45, armR = 0.45, legL = 0.55, legR = 0.55 } :: { [string]: number }
local MOST = 12 -- people one shot can be about

local function inHand(p: People.Person): (People.Tool?, Guns.Gun?)
	local t = p.slots[p.hand]
	local g = if t then Guns.all[t.name] else nil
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
			broke = Brain.crack(w, on, g.plate * n * (if where == "head" then 1.25 else 1)) or broke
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
	local fate = Brain.struck(w, best, total, push, impact, p.player, "shot")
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
function Gunfire.shoot(p: People.Person, way: any, hits: any, marks: any, ends: any)
	local t, g = inHand(p)
	if not t or not g or typeof(way) ~= "Vector3" or way ~= way or way.Magnitude < 0.5 or way.Magnitude > 2 then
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
	local now = os.clock()
	if live < 1 or jam > 0 or what == "dud" or what == "bind" or (t.shot and now - t.shot < g.every * 0.7) then
		People.sendBag(p) -- they'd got ahead of themselves
		return
	end
	t.shot = now
	t.wear = math.max(0.02, t.wear - 1 / g.life)
	did(p, t, Guns.after(g, load, what, seed, rev))
	Noise.emit(p.eye + way * 2, Guns.report(g, t.suppressed), 0.4, p.player, "gun")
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
			Net.Tell:FireClient(q.player, "shot", p.seat, g.name, way, seen, t.suppressed)
		end
	end
	Recorder.note(p.player, "fired", string.format("%s, %s, wear %.2f, %d left", g.name, what, t.wear, live - 1))
	local met: { [Brain.Infected]: { [string]: number } } = {}
	local left = g.shot * g.through
	if type(hits) == "table" then
		for i = 1, math.min(#hits, MOST) do
			local h = hits[i]
			local w = if type(h) == "table" then Brain.all[h[1]] else nil
			if w and not w.companion and not w.dead and HEAD[h[2]] and type(h[3]) == "number" and h[3] == h[3] and type(h[4]) == "number" and h[4] == h[4] then
				local d = w.pos + Vector3.new(0, 3, 0) - p.eye
				if d.Magnitude < 420 and (d.Magnitude < (if w.k.tall then 26 else 9) or d.Unit:Dot(way) > 0.9) then
					local n = math.clamp(h[3] // 1, 0, left)
					left -= n
					local parts = met[w] or {}
					parts[h[2]] = (parts[h[2]] or 0) + n * math.clamp(h[4], 0.2, 1)
					met[w] = parts
				end
			end
		end
	end
	for w, parts in met do
		strike(p, g, way, w, parts)
	end
	if type(marks) == "table" then
		for i = 1, math.min(#marks, 5) do
			local m = marks[i]
			if type(m) == "table" and typeof(m[1]) == "Instance" and (m[1] :: Instance):IsA("BasePart") and typeof(m[2]) == "Vector3" and m[2] == m[2] and type(m[3]) == "number" then
				if (m[2] - p.eye).Magnitude < 420 then
					mark(p, g, way, m[1], m[2], math.clamp(m[3], 0, g.shot))
				end
			end
		end
	end
end

-- A click
function Gunfire.snap(p: People.Person)
	local t, g = inHand(p)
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
function Gunfire.rack(p: People.Person)
	local t, g = inHand(p)
	if not t or not g then
		return
	end
	local live, spent, jam, rest = Guns.read(t.load)
	did(p, t, Guns.load(live, spent, math.max(0, jam - 1), rest))
end

-- Out with the empties
function Gunfire.tip(p: People.Person)
	local t, g = inHand(p)
	if not t or not g then
		return
	end
	local live, _, jam, rest = Guns.read(t.load)
	did(p, t, Guns.load(live, 0, jam, rest))
end

-- And one more in
function Gunfire.feed(p: People.Person)
	local t, g = inHand(p)
	if not t or not g then
		return
	end
	local live, spent, jam, rest = Guns.read(t.load)
	if jam > 0 or live + spent >= g.holds or not p.counts[g.ammo] or p.counts[g.ammo] < 1 then
		People.sendBag(p)
		return
	end
	p.counts[g.ammo] -= 1
	did(p, t, Guns.load(live + 1, spent, 0, rest))
end

return Gunfire
