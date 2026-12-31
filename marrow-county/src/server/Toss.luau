--!strict
-- A tin over the fence, or a pebble down the road. Nobody sees who threw it; it's only where it comes down that counts;
-- and with some of it, what it comes down on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Flight)
local Land = require(Shared.Land)
local Rules = require(Shared.Repeater)
local Net = require(Shared.Net)
local Sea = require(Shared.Sea)
local Surfaces = require(Shared.Surfaces)
local Kinds = require(Shared.Toss)
local Brain = require(script.Parent.Brain)
local Echo = require(script.Parent.Echo)
local Fires = require(script.Parent.Fires)
local Flares = require(script.Parent.Flares)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Strand = require(script.Parent.Strand)

type One = { k: Kinds.Kind, by: Player, path: Flight.Path, flown: number, arc: number, was: Vector3, popped: number, due: number, light: Brain.Light?, says: string?, rang: boolean? }

local Toss = { all = {} :: { [number]: One } }

local nextId, clock = 0, 0
local FLAT = Vector3.new(1, 0, 1)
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
	local o: One = { k = k, by = p.player, path = Kinds.cut(k, Flares.flight(p.eye + look * 0.8, Flight.away(look, p.vel))), flown = 0, arc = 1, was = p.eye, popped = 0, due = Kinds.FUSE, light = nil, says = nil }
	Toss.all[nextId] = o
	if k.ends == "calls" then
		-- (nobody's done anything worth the name? Then all it's ever heard is itself, landing)
		o.says = Echo.last[p.player] or "tins"
	end
	Net.Tell:FireAllClients("toss", nextId, p.player, k.id, o.path, o.says)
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

-- Anybody in the way of it? Somewhere between where it was and where it is
local function met(o: One, at: Vector3): Brain.Infected?
	local d = at - o.was
	for _, w in Brain.all do
		if not w.dead and not w.companion and ((w.pos - at) * FLAT).Magnitude < 9 then
			local tall = if w.k.low then 1.6 elseif w.state == "down" then 1.8 elseif w.kind == "doorman" or w.kind == "wendigo" or w.kind == "bellwether" then 8.5 else 6.2
			local wide = 1.15 + 0.5 * w.k.radius
			for i = 0, 3 do
				local q = o.was + d * (i / 3)
				if ((w.pos - q) * FLAT).Magnitude < wide and q.Y > w.pos.Y - 0.3 and q.Y < w.pos.Y + tall then
					return w
				end
			end
		end
	end
	return nil
end

-- That's the end of it. w: and that's who it met
local function over(id: number, o: One, at: Vector3, w: Brain.Infected?)
	Toss.all[id] = nil
	local ends = o.k.ends
	Net.Tell:FireAllClients("smash", id, at, o.k.id)
	if ends == "smash" or ends == "fire" then
		local s = if w then nil else Flares.under(at)
		Noise.emit(at, o.k.loud - (if s then s.soft * 5 else 3), o.k.carry, nil, "glass")
		if w and ends == "smash" then
			local way = (at - o.was) * FLAT
			way = if way.Magnitude > 0.01 then way.Unit else -w.face
			local fate = Brain.struck(w, "head", 11, way * 9, 8, nil, "struck")
			if fate ~= "dead" and fate ~= "down" and not (w.kind == "doorman" or w.kind == "wendigo" or w.kind == "stander") then
				Brain.open(w, Kinds.DAZED * (if w.k.heavy then 0.6 else 1), way)
			end
			Net.Tell:FireAllClients("struck", w.id, "head", way * 9, 0.6, if fate == "hurt" then "stagger" else fate, false, nil, nil, nil)
			Recorder.note(o.by, "bottle", w.kind .. ": " .. fate)
		end
		if ends == "fire" then
			Fires.start(if w then w.pos else at, o.by)
		end
	elseif ends == "bang" then
		Fires.blast(at, o.by)
	end
	local p = People.all[o.by]
	if p then
		Strand.disturb(at, p)
	end
end

function Toss.step(dt: number)
	clock += dt
	for id, o in table.clone(Toss.all) do
		o.flown += dt
		local now, _, n = Flight.at(o.path, o.flown)
		local wetted = now.Y < Land.water(now.X, now.Z, Sea.now()) - 0.1
		if not o.rang and o.flown > 0.04 and not wetted then
			local w = met(o, now)
			local knock = if w then Brain.knocks[w.kind] else nil
			if w and knock then
				o.rang = true
				knock(w, o.by)
			end
		end
		if Kinds.brittle(o.k) and o.flown > 0.04 and not wetted then
			local w = met(o, now)
			if w then
				over(id, o, now, w)
				continue
			end
		elseif o.k.ends == "bang" and o.flown > 0.04 and met(o, now) then
			o.due = math.min(o.due, o.flown + 0.1) -- (it knocks against somebody)
		elseif o.k.ends == "bang" and n > 1 and o.arc == 1 then
			o.due = math.min(o.due, o.flown + Kinds.SETTLE)
		end
		o.was = now
		if o.k.ends == "bang" and o.flown > o.due then
			if wetted then
				Toss.all[id] = nil -- (nothing. It's gone out)
				Net.Tell:FireAllClients("smash", id, now, "")
			else
				over(id, o, now)
			end
			continue
		end
		while o.arc < n do
			local a = o.path.arcs[o.arc]
			local till = o.path.arcs[o.arc + 1]
			local at, t = if till then till.at else o.path.rest, if till then till.t else o.path.till
			o.arc += 1
			landed(o, at, if a.sinks then 0 else (a.vel - Vector3.yAxis * (Flight.PULL * (t - a.t))).Magnitude)
		end
		if o.flown >= o.path.till then
			local at = o.path.rest
			local ends = if at.Y > Land.water(at.X, at.Z, Sea.now()) then o.k.ends else nil
			if ends == "smash" or ends == "fire" then
				over(id, o, at)
				continue
			elseif ends == "bang" then
				continue
			elseif ends == "pops" and o.flown < o.path.till + Kinds.POPS then
				if o.flown > o.path.till + 0.3 + o.popped * Kinds.POP then
					o.popped += 1
					if o.popped % 9 == 1 then
						Noise.emit(at, 80, 0.5, nil, "item") -- (any oftener than that, and they'd do nothing but stand there with their heads up)
					end
					local l: Brain.Light = o.light or { at = at, by = nil, held = false, out = false }
					o.light = l
					if o.popped % 3 == 1 then
						for _, w in Brain.all do
							Brain.show(w, l)
						end
					end
				end
				continue
			end
			if ends == "calls" then
				-- three times over. It's a while between one and the next: they've to be let get there
				if o.popped < Kinds.CALLS then
					if o.flown > o.path.till + Kinds.AFTER + Rules.BREATH + o.popped * Kinds.CALL then
						o.popped += 1
						Echo.copy(at + Vector3.yAxis, o.says or "tins")
						if o.popped == 1 then
							Recorder.note(o.by, "echotin", "said " .. (o.says or "tins"))
						end
					end
					continue
				elseif o.flown < o.path.till + Kinds.AFTER + Rules.BREATH + (Kinds.CALLS - 1) * Kinds.CALL + 1.4 then
					continue
				end
			end
			if o.light then
				o.light.out = true
			end
			Toss.all[id] = nil
			if o.k.keeps and at.Y > Land.water(at.X, at.Z, Sea.now()) then
				Home.lay(o.k.id, at - Vector3.yAxis * 0.07, 1)
			end
		end
	end
end

return Toss
