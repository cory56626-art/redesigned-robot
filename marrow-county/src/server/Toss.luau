--!strict
-- A tin over the fence, or a pebble down the road. Nobody sees who threw it; it's only where it comes down that counts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Flight)
local Land = require(Shared.Land)
local Net = require(Shared.Net)
local Sea = require(Shared.Sea)
local Surfaces = require(Shared.Surfaces)
local Kinds = require(Shared.Toss)
local Flares = require(script.Parent.Flares)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

type One = { k: Kinds.Kind, by: Player, path: Flight.Path, flown: number, arc: number }

local Toss = { all = {} :: { [number]: One } }

local nextId, clock = 0, 0
local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

function Toss.throw(p: People.Person, id: any, look: Vector3)
	local k = if type(id) == "string" then Kinds.by[id] else nil
	if not k or not p.alive or p.down or p.caught or p.bed or p.flare or p.deep > 4.2 or clock - (last[p.player] or -9) < Kinds.REST then
		return
	end
	if not People.use(p, k.id, 1) then
		return
	end
	last[p.player] = clock
	nextId += 1
	local o: One = { k = k, by = p.player, path = Flares.flight(p.eye + look * 0.8, Flight.away(look, p.vel)), flown = 0, arc = 1 }
	Toss.all[nextId] = o
	Net.Tell:FireAllClients("toss", nextId, p.player, k.id, o.path)
	Recorder.note(p.player, "throw", string.format("%s %.0f away", k.id, ((o.path.rest - p.pos) * Vector3.new(1, 0, 1)).Magnitude))
end

-- It's come down on something, and not for the first time perhaps
local function landed(o: One, at: Vector3, speed: number)
	if at.Y < Land.water(at.X, at.Z, Sea.now()) - 0.1 then
		Noise.emit(at, 42, 0, nil, "item") -- (a splash, and that's the last of it)
		return
	end
	local s = Flares.under(at)
	Noise.emit(at, Kinds.sounds(o.k, s.loud, s.soft, speed), o.k.carry * s.carry, nil, "item")
	local p = People.all[o.by]
	if p then
		Strand.disturb(at, p)
	end
end

function Toss.step(dt: number)
	clock += dt
	for id, o in table.clone(Toss.all) do
		o.flown += dt
		local _, _, n = Flight.at(o.path, o.flown)
		while o.arc < n do
			local a = o.path.arcs[o.arc]
			local till = o.path.arcs[o.arc + 1]
			local at, t = if till then till.at else o.path.rest, if till then till.t else o.path.till
			o.arc += 1
			landed(o, at, if a.sinks then 0 else (a.vel - Vector3.yAxis * (Flight.PULL * (t - a.t))).Magnitude)
		end
		if o.flown >= o.path.till then
			Toss.all[id] = nil
			local at = o.path.rest
			if o.k.keeps and at.Y > Land.water(at.X, at.Z, Sea.now()) then
				Home.lay(o.k.id, at - Vector3.yAxis * 0.07, 1)
			end
		end
	end
end

return Toss
