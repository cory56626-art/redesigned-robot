--!strict
-- One gun, as far as it goes without a hand on it: what's in it, how its parts lie, and what it does when it goes off. The
-- one in your right hand and the one in your left are each one of these (Gun has the hands).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Grades = require(Shared:WaitForChild("Grades"))
local Guns = require(Shared:WaitForChild("Guns"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Herd = require(script.Parent.Herd)
local Shots = require(script.Parent.Shots)
local Sky = require(script.Parent.Sky)

export type One = {
	g: Guns.Gun?,
	live: number, spent: number, jam: number, pocket: number, -- in it; in it and no use; how many good heaves off going again; and on you
	known: boolean, -- you know it's empty
	load: number, seed: number, rev: number, wear: number, suppressed: boolean,
	truth: { load: number, rev: number, wear: number }?, -- the last the server said, if it's not what your hands think
	acted: number, -- when you last did anything to it
	fed: { { rev: number, n: number } }, -- rounds that have gone in and haven't been answered for
	wheel: { string }, -- what's in each chamber
	open: number, -- (or how far back the string is)
	spin: number, ham: number, slide: number, lift: number, push: number, -- the parts of it (push: the next one, on its way in)
	rec: Vector3, recv: Vector3, -- the kick: up, round, back
	squeeze: number, -- the finger on the trigger
	dudIn: boolean, -- what's in the way of the next one is a live-looking round, and not an empty
	stuckAt: number, -- when it stopped going
	doing: string, turn: thread?, -- with one in each hand: what it's in the middle of by itself
	frame: CFrame, -- where it is
	sleeve: Part?,
}

local Barrel = { clock = 0 }

function Barrel.new(): One
	return {
		g = nil, live = 0, spent = 0, jam = 0, pocket = 0, known = false, load = 0, seed = 1, rev = 0, wear = 1, suppressed = false, truth = nil, acted = -1e3, fed = {},
		wheel = { "", "", "", "", "", "" }, open = 0, spin = 0, ham = 0, slide = 0, lift = 0, push = 0, rec = Vector3.zero, recv = Vector3.zero, squeeze = 0, dudIn = false,
		stuckAt = -1e3, doing = "", turn = nil, frame = CFrame.identity, sleeve = nil,
	}
end

-- What's in it, from the one number
function Barrel.read(o: One)
	local g = o.g
	local live, spent, jam = Guns.read(o.load)
	if jam > 0 and o.jam == 0 then
		o.stuckAt = Barrel.clock
	end
	o.live, o.spent, o.jam = live, spent, jam
	if live > 0 or not g then
		o.known = false
	end
	if g and g.works == "wheel" then
		local a, b = 0, 0
		for _, x in o.wheel do
			a += if x == "live" then 1 else 0
			b += if x == "spent" then 1 else 0
		end
		if a ~= live or b ~= spent then
			-- the next to go is the one under the hammer, and they go round the one way
			local under = -o.spin
			for i = 0, 5 do
				o.wheel[(under - i) % 6 + 1] = if i < live then "live" elseif i >= 6 - spent then "spent" else ""
			end
		end
	end
end

-- That's what you've done to it, and here's how that leaves it. shot: which way it went, and who and what it met; kind: which
-- sort went in, if there's more than one
function Barrel.did(o: One, left: boolean, what: string, after: number, shot: { any }?, kind: string?)
	o.load, o.rev, o.acted = after, o.rev + 1, Barrel.clock
	Barrel.read(o)
	local other = if left then true else nil
	if shot then
		Net.Act:FireServer(what, shot[1], shot[2], shot[3], shot[4], other)
	else
		Net.Act:FireServer(what, other, kind)
	end
end

function Barrel.believe(o: One)
	local t = o.truth
	if t and (t.rev >= o.rev or Barrel.clock - o.acted > 1.2) then
		o.load, o.rev, o.wear, o.truth = t.load, t.rev, t.wear, nil
		Barrel.read(o)
	end
end

-- What the server says is in that hand. True if it isn't what was there before
function Barrel.take(o: One, t: any): boolean
	o.suppressed = t ~= nil and t.suppressed == true
	local g = if t then Grades.gun(t.name, t.kit) else nil
	if g == o.g and (not g or (t.seed or 1) == o.seed) then
		if g then
			o.truth = { load = t.load or 0, rev = t.rev or 0, wear = t.wear or 1 }
			Barrel.believe(o)
			for i = #o.fed, 1, -1 do
				if o.fed[i].rev <= (t.rev or 0) then
					table.remove(o.fed, i)
				end
			end
		end
		return false
	end
	o.g, o.truth, o.fed, o.open = g, nil, {}, 0
	if g then
		o.load, o.seed, o.rev, o.wear = t.load or 0, t.seed or 1, t.rev or 0, t.wear or 1
		o.spin = 0
		for i = 1, 6 do
			o.wheel[i] = ""
		end
	else
		o.load = 0
	end
	Barrel.read(o)
	o.known, o.dudIn, o.squeeze = false, false, 0
	o.rec, o.recv = Vector3.zero, Vector3.zero
	return true
end

-- One's gone in, or a strip of them
function Barrel.fed(o: One): number
	local n = 0
	for _, f in o.fed do
		n += f.n
	end
	return n
end

-- However it's been left, its parts are where they'd be with nobody working them
function Barrel.shut(o: One)
	o.push, o.lift = 0, 0
	o.open = if o.g and (o.g :: Guns.Gun).works == "cross" then math.floor(o.open + 0.1) else 0 -- (a string that's back stays back)
	o.slide = if o.jam > 0 and o.g and (o.g :: Guns.Gun).works ~= "wheel" then 0.3 else 0
end

-- Letting it off ----------------------------------------------------------------------------------------------------------

type Mark = { on: BasePart, at: Vector3, n: number }
type Met = { id: number, where: string, at: Vector3, n: number, k: number }

-- One of them, all the way to wherever it stops
local function trace(g: Guns.Gun, from: Vector3, way: Vector3, met: { [string]: Met }, marks: { Mark }, ends: { Vector3 }, loud: boolean)
	local at, far, k, through = from, g.most or 420, 1, g.through
	local seen: { [number]: boolean } = {}
	for _ = 1, 8 do
		local wall = Body.cast(at, way * far)
		local clear = if wall then wall.Distance else far
		for _, s in Herd.shot(at, way, clear) do
			if not seen[s.id] then
				seen[s.id] = true
				local key = s.id .. s.where
				local m = met[key]
				if m then
					m.n += 1
				else
					met[key] = { id = s.id, where = s.where, at = s.at, n = 1, k = k }
				end
				through -= 1
				k *= 0.75
				if through <= 0 then
					table.insert(ends, s.at)
					return
				end
			end
		end
		if not wall then
			local to = at + way * far
			Shots.splash(at, to, 0.14)
			table.insert(ends, to)
			return
		end
		local on = wall.Instance :: BasePart
		if Shots.splash(at, wall.Position, 0.14) then
			table.insert(ends, wall.Position)
			return -- (under the water it's only wet)
		end
		if not g.fire then
			Shots.met(wall.Position, wall.Normal, on, wall.Material, if g.shot > 1 or g.lames then 0.07 else 0.09, if g.shot > 1 or g.lames then 0.35 else 0.75, loud and #marks == 0)
		end
		local mark: Mark?
		for _, m in marks do
			if m.on == on then
				mark = m
			end
		end
		if mark then
			mark.n += 1
		else
			table.insert(marks, { on = on, at = wall.Position, n = 1 })
		end
		-- glass doesn't stop anything, and a door or a board doesn't stop a bullet
		local model = on.Parent
		local thin = on.Name == "Glass" or (g.shot == 1 and not g.most and model ~= nil and model:IsA("Model") and model:GetAttribute("Id") ~= nil)
		if not thin then
			table.insert(ends, wall.Position)
			return
		end
		k *= if on.Name == "Glass" then 0.92 else 0.78
		at = wall.Position + way * 0.04 -- (which is inside it, and what you're inside doesn't stop you)
		far -= clear + 0.04
		if far < 1 then
			table.insert(ends, wall.Position)
			return
		end
	end
	table.insert(ends, at)
end

-- Off it goes, from your eye. at: where the gun itself is; way: where that's to; loose: how far round that it might be; help:
-- how much of it was yours. How loud that was
function Barrel.fire(o: One, g: Guns.Gun, left: boolean, what: string, at: CFrame, way: Vector3, loose: number): number
	local eye = Body.cf.Position
	local random = math.random
	local met: { [string]: Met }, marks: { Mark }, ends: { Vector3 } = {}, {}, {}
	local face = CFrame.lookAlong(eye, way)
	local turn = random() * 6.283
	for i = 1, g.shot do
		local a = turn + i * 2.4
		local r = loose * (if g.shot > 1 then math.sqrt((i - 0.5) / g.shot) * (0.75 + 0.5 * random()) else math.sqrt(random()))
		trace(g, eye, (face * CFrame.Angles(r * math.sin(a), r * math.cos(a), 0)).LookVector, met, marks, ends, i <= 2)
	end
	local hits, list = {}, {}
	for _, m in met do
		local push = way * (g.push * m.n * m.k)
		Herd.bullet(m.id, m.where, push, math.clamp(0.65 + g.damage * m.n * m.k / 110, 0.7, 1.5), m.at)
		table.insert(hits, { m.id, m.where, m.n, m.k })
	end
	table.sort(marks, function(a: Mark, b: Mark): boolean
		return a.n > b.n
	end)
	for i, m in marks do
		if i <= 5 then
			table.insert(list, { m.on, m.at, m.n })
		end
	end
	local before = o.rev
	o.wear = math.max(0.02, o.wear - 1 / g.life)
	if g.works == "wheel" then
		o.wheel[-math.floor(o.spin + 0.5) % 6 + 1] = "spent"
	end
	Barrel.did(o, left, "shoot", Guns.after(g, o.load, what, o.seed, before), { way, hits, list, ends })
	-- and what that's like
	Shots.bang(g.name, CFrame.lookAlong(at * g.muzzle, way), true, Sky.inside > 0.5, o.suppressed)
	local two = g.fore ~= nil
	local side = if random() < 0.5 then -1 else 1
	o.recv += Vector3.new(g.kick.Y * (if two then 1.35 else 2.4) * (0.9 + 0.2 * random()), g.kick.Z * side * (0.5 + 0.8 * random()), g.kick.X * 1.35)
	local much = if g.works == "strip" then 0.25 else 1
	Body.jolt((if two then 1.7 else much) * (0.9 + 0.2 * random()), side * 0.35 * much, side * (if two then 0.7 else 0.35 * much))
	local loud = Guns.report(g, o.suppressed)
	if loud > 95 then
		Ear.ring = math.max(Ear.ring, math.clamp((loud - 119) * 0.03 + (if Sky.inside > 0.5 then 0.72 else 0.42), 0, 0.85))
	end
	o.squeeze, o.ham = 0.16, 0
	return loud
end

return Barrel
