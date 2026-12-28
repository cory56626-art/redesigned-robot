--!strict
-- "In distress show red. Someone will come." Whatever's left of them remembers that much. Anything with eyes will go to a
-- flare and stand round it for as long as it burns, so it matters a good deal who's holding it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Flight)
local Land = require(Shared.Land)
local Net = require(Shared.Net)
local Sea = require(Shared.Sea)
local Surfaces = require(Shared.Surfaces)
local Brain = require(script.Parent.Brain)
local Fires = require(script.Parent.Fires)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

export type Flare = {
	id: number, by: Player, light: Brain.Light, holder: People.Person?, left: number, age: number,
	path: Flight.Path?, flown: number, arc: number, look: number, hiss: number, drew: number,
	hot: number?, -- it came out of a pistol, and for this much longer it'll set light to whatever treads on it
}

local Flares = { all = {} :: { [number]: Flare }, BURN = 46, TAKES = 0.4, -- how long it burns, and how long the cap takes to catch
	SPEED = 165, HOT = 3.5, DIGS = 0.22, WIDE = 3, SINGE = 9 } -- out of a pistol: how fast it goes; how long it's spitting, once it's down; how far; and what that takes out of you a second

local nextId = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.RespectCanCollide = true

local function water(x: number, z: number): number
	return Land.water(x, z, Sea.now())
end

local function cast(from: Vector3, d: Vector3): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, d, params)
	if hit then
		return hit.Position, hit.Normal
	end
	-- the ground's always there, whatever else isn't
	local to = from + d
	local floor = Land.height(to.X, to.Z)
	if to.Y < floor - 1 then
		return Vector3.new(to.X, floor, to.Z), Vector3.yAxis
	end
	return nil, nil
end

local function of(p: People.Person): Flare?
	for _, f in Flares.all do
		if f.holder == p then
			return f
		end
	end
	return nil
end
Flares.of = of

-- False if they've nothing to strike, or no hand to do it with
function Flares.strike(p: People.Person): boolean
	if of(p) or p.deep > 4.1 or not People.use(p, "flare", 1) then
		return false
	end
	nextId += 1
	local f: Flare = {
		id = nextId, by = p.player, light = { at = p.pos, by = p.player, held = true, out = false }, holder = p, left = Flares.BURN + Flares.TAKES, age = 0,
		path = nil, flown = 0, arc = 1, look = Flares.TAKES, hiss = 0, drew = 0,
	}
	Flares.all[f.id] = f
	p.flare = true
	Net.Tell:FireAllClients("flare", f.id, p.player, f.left, nil, 0)
	Recorder.note(p.player, "flare", string.format("struck at %.0f,%.0f", p.pos.X, p.pos.Z))
	return true
end

-- Where anything goes, let go of there and like that
function Flares.flight(from: Vector3, vel: Vector3, keeps: number?): Flight.Path
	local skip: { Instance } = {}
	for _, q in People.all do
		table.insert(skip, q.model)
	end
	local world = workspace:FindFirstChild("World")
	local items = world and world:FindFirstChild("Items")
	if items then
		table.insert(skip, items)
	end
	params.FilterDescendantsInstances = skip
	return Flight.path(from, vel, cast, water, keeps)
end

-- and what it's come down on
function Flares.under(at: Vector3): Surfaces.Surface
	local hit = workspace:Raycast(at + Vector3.new(0, 0.4, 0), Vector3.new(0, -1.6, 0), params)
	return if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
end

local function let(f: Flare, from: Vector3, vel: Vector3)
	local p = f.holder
	if not p then
		return
	end
	f.holder, p.flare = nil, false
	f.path, f.flown, f.arc = Flares.flight(from, vel), 0, 1
	f.light.held = false
	Net.Tell:FireAllClients("flare", f.id, f.by, f.left, f.path, 0)
end

function Flares.throw(p: People.Person, look: Vector3)
	local f = of(p)
	if f and f.age > Flares.TAKES then
		let(f, p.eye + look * 0.8, Flight.away(look, p.vel))
		f.drew = 0
		Recorder.note(p.player, "flare", string.format("thrown to %.0f,%.0f", (f.path :: Flight.Path).rest.X, (f.path :: Flight.Path).rest.Z))
	end
end

-- One out of a pistol, burning already
function Flares.loose(p: People.Person, from: Vector3, vel: Vector3, out: string)
	nextId += 1
	local f: Flare = {
		id = nextId, by = p.player, light = { at = from, by = p.player, held = false, out = false }, holder = nil, left = Flares.BURN, age = Flares.TAKES,
		path = Flares.flight(from, vel, Flares.DIGS), flown = 0, arc = 1, look = 0.2, hiss = 0, drew = 0, hot = Flares.HOT,
	}
	Flares.all[f.id] = f
	Net.Tell:FireAllClients("flare", f.id, f.by, f.left, f.path, 0)
	Recorder.note(p.player, "flare", string.format("%s, to %.0f,%.0f", out, (f.path :: Flight.Path).rest.X, (f.path :: Flight.Path).rest.Z))
end

-- somebody new, and there's one burning
function Flares.describe(to: Player)
	for _, f in Flares.all do
		Net.Tell:FireClient(to, "flare", f.id, f.by, f.left, f.path, f.flown)
	end
end

local function landed(f: Flare, at: Vector3)
	Noise.emit(at, 50, 0.3, nil, "item")
	local p = People.all[f.by]
	if p then
		Strand.disturb(at, p)
	end
end

function Flares.step(dt: number)
	for id, f in table.clone(Flares.all) do
		f.age += dt
		f.left -= dt
		local p = f.holder
		if p and (not p.alive or p.down or p.deep > 4.2 or p.player.Parent ~= Players) then
			-- it goes where they go
			let(f, p.pos + Vector3.new(0, 2.2, 0), p.vel * 0.5 + Vector3.new(0, 6, 0))
		end
		if f.holder then
			f.light.at = f.holder.pos + Vector3.new(0, 3, 0)
		elseif f.path then
			f.flown += dt
			local at, _, n = Flight.at(f.path, f.flown)
			f.light.at = at
			if n ~= f.arc then
				f.arc = n
				landed(f, at)
			end
		end
		local hot = f.hot
		if hot and f.path and (f.arc > 1 or f.flown >= f.path.till) then
			f.hot = if hot > dt then hot - dt else nil
			if hot // 0.25 ~= (hot - dt) // 0.25 then
				Fires.near(f.light.at, Flares.WIDE, f.by, Fires.AFTER, Flares.SINGE * 0.25)
			end
		end
		f.look -= dt
		if f.look <= 0 then
			f.look = 1.1
			for _, w in Brain.all do
				if Brain.show(w, f.light) then
					f.drew += 1
				end
			end
		end
		f.hiss -= dt
		if f.hiss <= 0 and f.age > Flares.TAKES then
			f.hiss = 2.3
			Noise.emit(f.light.at, 52, 0.1, nil, "flare")
		end
		if f.left <= 0 then
			f.light.out = true
			Flares.all[id] = nil
			if f.holder then
				f.holder.flare = false
			end
			Recorder.note(f.by, "flare", string.format("out; %d came to it", f.drew))
		end
	end
end

return Flares
