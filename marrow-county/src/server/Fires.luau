--!strict
-- What's left when a jar of lamp oil comes down on something hard: a patch of ground that burns for a while, and whatever
-- walks through it, which goes on burning after. And a tin of nails, going off. Neither of them cares whose side you're on.
local Shared = game:GetService("ReplicatedStorage").Shared
local Acoustics = require(Shared.Acoustics)
local Land = require(Shared.Land)
local Net = require(Shared.Net)
local Sea = require(Shared.Sea)
local Brain = require(script.Parent.Brain)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

export type Patch = { id: number, at: Vector3, left: number, by: Player, lit: number, mine: boolean? } -- mine: it won't touch anybody but whoever set it
type Alight = { w: Brain.Infected, left: number, by: Player }

local Fires = {
	all = {} :: { [number]: Patch }, burning = {} :: { [number]: Alight },
	BURN = 9, WIDE = 4.3, -- how long a patch burns, and how far across it gets, from the middle
	AFTER = 2.6, HOT = 24, -- how long something goes on burning once it's out of it; and what that takes out of it, a second
	SINGE = 9, -- and out of you, while you're stood in it
	BLAST = 15, NAILS = 160, YOURS = 58, -- how far the nails get; what they do to them, close to; and to you
	MOST = 6, -- patches at once
}

local FLAT, UP = Vector3.new(1, 0, 1), Vector3.yAxis
local EVERY = 0.25
-- some go up better than others
local TAKES: { [string]: number } = { stander = 2.4, wrack = 0.3, doorman = 0.6, wendigo = 0.5, dowser = 1.1, crusted = 0.9 }
local nextId, due, clock = 0, 0, 0
local rng = Random.new()

local function wet(at: Vector3): boolean
	return at.Y < Land.water(at.X, at.Z, Sea.now()) + 0.2
end

local function alight(w: Brain.Infected, by: Player, secs: number?)
	local a = Fires.burning[w.id]
	if a then
		a.left = math.max(a.left, secs or Fires.AFTER)
		return
	end
	Fires.burning[w.id] = { w = w, left = secs or Fires.AFTER, by = by }
	Net.Tell:FireAllClients("alight", w.id, true)
	if not (w.k.heavy or w.k.low or w.k.firm or w.kind == "wendigo" or w.kind == "doorman") then
		Brain.reel(w, 0.7)
	end
end

local function out(id: number)
	if Fires.burning[id] then
		Fires.burning[id] = nil
		Net.Tell:FireAllClients("alight", id, false)
	end
end

-- Something's set one of them going that wasn't a patch of it on the floor. secs: how long it's alight for, on a dry day
function Fires.light(w: Brain.Infected, by: Player, secs: number)
	if w.dead or w.companion or w.wet > 1.6 then
		return
	end
	local rained = if Acoustics.houseAt(w.pos + UP * 2) == nil then Noise.drops else 0
	alight(w, by, secs * (1 - 0.4 * rained))
end

-- Something hot, lying there: it catches anything that treads on it. wide: how near that is; hurts: what it takes out of you, a second
function Fires.near(at: Vector3, wide: number, by: Player, secs: number, hurts: number)
	if wet(at) then
		return
	end
	for _, w in Brain.all do
		if not w.dead and not w.companion and ((w.pos - at) * FLAT).Magnitude < wide and math.abs(w.pos.Y - at.Y) < 4 then
			Fires.light(w, by, secs)
		end
	end
	for _, p in table.clone(People.list) do
		if p.alive and ((p.pos - at) * FLAT).Magnitude < wide and math.abs(p.pos.Y - at.Y) < 4 then
			People.hurt(p, hurts, at, "fire")
		end
	end
end

-- Down it comes, and up it goes. False if it's landed in the water
function Fires.start(at: Vector3, by: Player, mine: boolean?): boolean
	if wet(at) then
		return false
	end
	local n, old = 0, nil :: Patch?
	for _, f in Fires.all do
		if f.left > 0 then
			n += 1
			if not old or f.left < old.left then
				old = f
			end
		end
	end
	if old and n >= Fires.MOST then
		old.left = 0
	end
	nextId += 1
	local floor = Footing.height(at + UP * 1.5)
	-- rain gets at it, unless there's a roof over it
	local rained = if Acoustics.houseAt(at + UP * 2) == nil then Noise.drops else 0
	local f: Patch = { id = nextId, at = Vector3.new(at.X, floor, at.Z), left = Fires.BURN * (1 - 0.5 * rained), by = by, lit = 0, mine = mine }
	Fires.all[f.id] = f
	Net.Tell:FireAllClients("blaze", f.id, f.at, f.left)
	Noise.emit(f.at + UP, 70, 0.3, nil, "item")
	return true
end

-- A tin of nails. Everything that can see it gets some
function Fires.blast(at: Vector3, by: Player)
	local eye = at + UP * 1.2
	Net.Tell:FireAllClients("blast", at)
	Noise.emit(at, 116, 1, nil, "gun")
	local n, dead = 0, 0
	for id, w in table.clone(Brain.all) do
		local d = (w.pos + UP * 2.5 - at)
		if not w.dead and not w.companion and d.Magnitude < Fires.BLAST and (d.Magnitude < 3 or Brain.clear(eye, w.pos + UP * 3) or Brain.clear(eye, w.pos + UP * 5)) then
			local k = 1 - d.Magnitude / Fires.BLAST
			local away = if (d * FLAT).Magnitude > 0.1 then (d * FLAT).Unit else UP
			local where = if d.Magnitude < 5 then "chest" else ({ "legL", "legR", "chest", "belly" })[rng:NextInteger(1, 4)]
			local much = Fires.NAILS * k ^ 0.8 * (if w.kind == "crusted" or w.kind == "doorman" then 0.75 else 1)
			local push = away * (10 + 26 * k)
			local fate = Brain.struck(w, where, much, push, 150 * k, nil, "fire")
			Net.Tell:FireAllClients("struck", id, where, push, 0.5 + 0.5 * k, fate, false, nil, nil, nil)
			n += 1
			dead += if fate == "dead" then 1 else 0
		end
	end
	for _, p in table.clone(People.list) do
		local d = (p.pos + UP * 2.5 - at).Magnitude
		if p.alive and d < Fires.BLAST * 0.8 and Brain.clear(eye, p.pos + UP * 3) then
			People.hurt(p, Fires.YOURS * (1 - d / (Fires.BLAST * 0.8)) ^ 0.8, at, "blast")
		end
	end
	local p = People.all[by]
	if p then
		Strand.disturb(at, p)
	end
	Recorder.note(by, "blast", string.format("%d caught in it, %d dead", n, dead))
end

function Fires.step(dt: number)
	clock += dt
	due -= dt
	if due > 0 then
		return
	end
	due = EVERY
	for id, f in table.clone(Fires.all) do
		f.left -= EVERY
		f.lit += EVERY
		if f.left <= 0 or wet(f.at) then
			Fires.all[id] = nil
			Net.Tell:FireAllClients("blaze", id, nil, 0)
			continue
		end
		local wide = Fires.WIDE * math.min(1, 0.6 + f.lit)
		for _, w in Brain.all do
			if not w.dead and not w.companion and ((w.pos - f.at) * FLAT).Magnitude < wide + 0.4 and math.abs(w.pos.Y - f.at.Y) < 4 then
				alight(w, f.by)
			end
		end
		for _, p in table.clone(People.list) do
			if p.alive and (not f.mine or p.player == f.by) and ((p.pos - f.at) * FLAT).Magnitude < wide * 0.85 and math.abs(p.pos.Y - f.at.Y) < 4 then
				People.hurt(p, Fires.SINGE * EVERY, f.at, "fire")
			end
		end
	end
	for id, a in table.clone(Fires.burning) do
		local w = a.w
		a.left -= EVERY
		if w.dead or Brain.all[id] ~= w or a.left <= 0 or w.wet > 1.6 then
			out(id)
			continue
		end
		if Brain.scorch(w, Fires.HOT * EVERY * (TAKES[w.kind] or 1), a.by) then
			Net.Tell:FireAllClients("struck", id, "chest", Vector3.zero, 0.15, "dead", false, nil, nil, nil)
			Recorder.note(a.by, "burnt", w.kind)
			-- (it burns a little longer, where it's lying)
			Fires.burning[id] = nil
			task.delay(2.5, function()
				Net.Tell:FireAllClients("alight", id, false)
			end)
		end
	end
end

-- somebody new, and there's one burning
function Fires.describe(to: Player)
	for _, f in Fires.all do
		Net.Tell:FireClient(to, "blaze", f.id, f.at, f.left)
	end
end

return Fires
