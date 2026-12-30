--!strict
-- The county's own noise: wind, night, the inside of a house, and the Hum under all of it. How much of outside you can
-- hear indoors comes from the real gaps in the room you're in, so every board you nail up takes some of it away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Bank = require(Shared:WaitForChild("SoundBank"))
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Plan = require(Shared:WaitForChild("Plan"))
local Plans = require(Shared:WaitForChild("Plans"))
local Shore = require(Shared:WaitForChild("Shore"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Herd = require(script.Parent.Herd)
local Rain = require(script.Parent.Rain)
local Sky = require(script.Parent.Sky)
local Tide = require(script.Parent.Tide)

local Ambience = { leak = 1, thick = 0, house = 0, siege = 0, gust = 0.7, coast = 0 }

type Bed = { player: AudioPlayer, filter: AudioFilter, vol: number, freq: number, sent: number, sentF: number }
local beds: { [string]: Bed } = {}
local clock = 0
local bird, settle, creak = 14, 20, 24
local measureIn = 0
local inside = 0

local function gather()
	-- the walls and gaps sound has to deal with, read from what the server built
	local world = workspace:WaitForChild("World")
	local shell, openings = world:WaitForChild("Shell"), world:WaitForChild("Openings")
	for _, f in shell:GetChildren() do
		local id, lo, hi = f:GetAttribute("Id"), f:GetAttribute("Min"), f:GetAttribute("Max")
		if type(id) == "number" and typeof(lo) == "Vector3" and typeof(hi) == "Vector3" then
			table.insert(Acoustics.houses, { id = id, min = lo, max = hi, model = f })
		end
	end
	for _, m in openings:GetChildren() do
		local at, normal = m:GetAttribute("At"), m:GetAttribute("Normal")
		if typeof(at) == "CFrame" and typeof(normal) == "Vector3" and (m:GetAttribute("A") == 0 or m:GetAttribute("B") == 0) then
			local mid = ((m:GetAttribute("Sill") or 0) :: number + (m:GetAttribute("Head") or 7) :: number) / 2
			local o: Acoustics.Opening = { pos = at * Vector3.new(0, mid, 0), normal = normal, house = (m:GetAttribute("House") or 1) :: number, loss = (m:GetAttribute("Loss") or 2) :: number, width = (m:GetAttribute("Width") or 3) :: number }
			table.insert(Acoustics.openings, o)
			m:GetAttributeChangedSignal("Loss"):Connect(function()
				o.loss = (m:GetAttribute("Loss") or 2) :: number
			end)
		end
	end
	Acoustics.setShell({ shell, openings })
end

function Ambience.start()
	gather()
	for name, clip in Bank.beds do
		local p, f = Ear.bed(clip, 0)
		beds[name] = { player = p, filter = f, vol = 0, freq = 20000, sent = -1, sentF = 20000 }
	end
end

local function set(name: string, vol: number, freq: number, dt: number, rate: number?)
	local b = beds[name]
	if not b then
		return
	end
	local k = math.min(1, dt * (rate or 1.6))
	b.vol += (vol - b.vol) * k
	b.freq *= (freq / b.freq) ^ k
	if math.abs(b.vol - b.sent) > 0.004 then
		b.player.Volume = b.vol
		b.sent = b.vol
	end
	if math.abs(b.freq - b.sentF) > b.sentF * 0.04 then
		b.filter.Frequency = b.freq
		b.sentF = b.freq
	end
end

-- How a room answers comes from its size and what it's lined with, the way it does in a real one. Rugs and seats swallow
-- a sound; tile, brick and a high ceiling hand it back.
local SOFT: { [string]: number } = { Carpet = 0.42, WoodPlanks = 0.17, Wood = 0.17, CeramicTiles = 0.06, Concrete = 0.07, Brick = 0.06, Cobblestone = 0.08, Plaster = 0.11 }
local stands: { [number]: CFrame } = {}
local function room(id: number, p: Vector3): (number, number, number)
	local plan = Plans[id]
	if not plan then
		return 0.45, -22, 5000
	end
	local cf = stands[id]
	if not cf then
		cf = Plan.stand(plan, Land.height(plan.x, plan.z))
		stands[id] = cf
	end
	local q = cf:PointToObjectSpace(p)
	for _, r in plan.rooms do
		if q.X > r.x0 and q.X < r.x1 and q.Z > r.z0 and q.Z < r.z1 then
			local w, d, h = r.x1 - r.x0, r.z1 - r.z0, r.high or plan.height
			local walls, floor = SOFT[r.wallMaterial or "Plaster"] or 0.12, SOFT[r.floor] or 0.15
			local sabins = w * d * (floor + 0.14) + 2 * (w + d) * h * walls + 34 -- and whatever's standing about in it
			local ring = r.ring or math.clamp(0.049 * w * d * h / sabins, 0.22, 3)
			return ring, math.clamp(-21 + 5.5 * ring, -21, -8), math.clamp(8200 - 9000 * (floor + walls) / 2 - 900 * ring, 2200, 7600)
		end
	end
	return 0.45, -22, 5000
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function around(least: number, most: number, up: number): Vector3
	local a, r = math.random() * 6.283, least + math.random() * (most - least)
	return Ear.pos + Vector3.new(math.cos(a) * r, up, math.sin(a) * r)
end

function Ambience.step(dt: number)
	clock += dt
	measureIn -= dt
	if measureIn <= 0 then
		measureIn = 0.2
		local h = Acoustics.houseAt(Ear.pos)
		Ambience.house = if h then h.id else 0
		if h then
			-- add up what comes in through each gap in the outside walls
			local sum = 0
			for _, o in Acoustics.openings do
				if o.house == h.id then
					local d = (o.pos - Ear.pos).Magnitude
					local g = 10 ^ (-o.loss / 20) * math.clamp(7 / (d + 3), 0, 1) * math.sqrt(o.width / 4)
					sum += g * g
				end
			end
			Ambience.leak = math.clamp(math.sqrt(sum) + 0.035, 0.035, 0.85)
			inside = 1
			Ear.room.ring, Ear.room.wet, Ear.room.top = room(h.id, Ear.pos)
		else
			Ambience.leak = 1
			inside = 0
			-- outdoors: brick on two sides, or a wood that gives a little back from a long way off
			local near = if Land.side(Ear.pos) == 3 then Land.toStreet(Ear.pos.X, Ear.pos.Z) else 99
			if near < 24 then
				Ear.room.ring, Ear.room.wet, Ear.room.top = 0.9, -21 - near * 0.2, 3600
			elseif Ambience.coast > 0.5 then
				-- nothing out here to give anything back
				Ear.room.ring, Ear.room.wet, Ear.room.top = 0.8, -40, 2600
			else
				Ear.room.ring, Ear.room.wet, Ear.room.top = 1.5, -30, 2200
			end
		end
	end
	Sky.inside += (inside - Sky.inside) * math.min(1, dt * 0.8)
	local leak = Ambience.leak
	local dark = Sky.dark
	-- gusts, the same ones that lean on the trees
	local rain = Sky.rain
	local gust = 0.72 + 0.28 * Hash.wander(clock * 0.11, 3) + 0.16 * Hash.wander(clock * 0.37, 8) + 0.42 * Sky.wind.Magnitude
	gust *= 1 - 0.88 * Sky.still -- (when the Hum stops everything does)
	Ambience.gust = gust
	-- over the rise the trees stop and the brick starts
	local street = if Ear.pos.X > 262 then math.clamp((Ear.pos.X - 262) / 70, 0, 1) * math.clamp(1.6 - Land.toStreet(Ear.pos.X, Ear.pos.Z) / 60, 0.25, 1) else 0
	-- and over the bluff there aren't any trees either, only the sea
	local coast = if Ear.pos.X > 262 then math.clamp((Ear.pos.Z - 128) / 90, 0, 1) else 0
	Ambience.coast, Sky.coast = coast, coast
	street *= 1 - coast
	-- closed in, only the bottom of the wind gets through
	local freq = if inside > 0 then 420 + 5200 * leak ^ 1.3 else 20000
	set("BedForest", 0.5 * gust * (0.25 + 0.75 * leak) * leak ^ 0.35 * (1 - 0.82 * street) * (1 - 0.78 * coast), freq, dt)
	set("BedTown", 0.55 * gust * (0.25 + 0.75 * leak) * leak ^ 0.35 * math.max(street, 0.3 * coast), freq, dt)
	set("BedNight", 0.34 * dark * (1 - Sky.still) * (1 - 0.7 * Sky.swell) * leak ^ 0.8 * (1 - 0.6 * street) * (1 - 0.85 * coast) * (1 - smooth(rain * 4)), freq * 1.3, dt)
	-- Rain outside, by the same gaps everything else gets in by; and rain on whatever's over your head, which is loudest
	-- under tin, and least on the ground floor of somewhere with an upstairs
	local hiss = (0.25 + 0.75 * leak) * leak ^ 0.35
	-- (never so loud that you can't hear what's in it)
	set("BedRain", 0.4 * smooth(rain / 0.45) * (1 - 0.5 * smooth((rain - 0.45) / 0.45)) * hiss, freq, dt)
	set("BedPour", 0.5 * smooth((rain - 0.35) / 0.65) * hiss, freq, dt)
	local over = Rain.over
	local roof = if over <= 0 then 0 elseif inside > 0 then math.clamp(1.2 - over / 36, 0.4, 1) else 0.35
	local tin = inside > 0 and Plans[Ambience.house] ~= nil and Plans[Ambience.house].roofMaterial == "CorrodedMetal"
	set("BedRoof", (if tin then 0.6 else 0.44) * smooth(rain / 0.85) * roof, if tin then 11000 elseif inside > 0 then math.clamp(2300 - 60 * over, 700, 2300) else 5000, dt)
	-- the whole bay of it, coming and going, as loud as it is to anything else that's listening. Further off, less of the
	-- top of it gets to you
	local sea = if Ear.pos.X > 262 and Ear.pos.Z > -60 and Tide.near < 900 then Shore.loud(Tide.near, Tide.surf) else 0
	set("BedSurf", (if sea > 12 then 0.62 * 10 ^ ((sea - 64) / 34) else 0) * (0.2 + 0.8 * leak) * leak ^ 0.35, math.min(freq, 20000 / (1 + Tide.near / 55)), dt, 3.5)
	set("BedHouse", 0.42 * inside * (1 - 0.35 * leak), 20000, dt)
	-- the Hum goes through walls as if they weren't there; it's in the ground
	local alert = math.max(Herd.fear * 0.35, Ambience.siege * 0.6)
	local still = Sky.still
	Ambience.thick += (math.clamp(Sky.hum + alert + 0.55 * Sky.swell, 0, 1.2 + 0.25 * Sky.swell) * (1 - still) - Ambience.thick) * math.min(1, dt * (0.35 + 3 * still))
	local t = Ambience.thick * (0.9 + 0.1 * math.sin(clock * 0.21))
	local wall = Body.leaning -- with your head on the wall you hear it properly
	set("HumLow", 0.44 * t * (1 + 0.6 * wall), 20000, dt)
	set("HumMid", 0.3 * t ^ 1.25 * (1 + 0.8 * wall), 20000, dt)
	set("HumHigh", 0.17 * t ^ 1.7 * (1 + wall), 20000, dt)

	-- birds, until something comes near. When they stop, that's worth noticing
	bird -= dt * (if Sky.still > 0.1 or Sky.swell > 0.3 or Herd.near < 75 or Herd.hidden < 44 or Body.speed > 13 or coast > 0.4 or rain > 0.3 then 0 else 1)
	if bird < 0 then
		if dark < 0.35 then
			bird = 16 + math.random() * 42
			Ear.play("Raven", around(70, 190, 26 + math.random() * 20), { vol = 0.75 })
			if math.random() < 0.4 then
				Ear.play("Raven", around(90, 200, 34), { vol = 0.5, delay = 0.9 + math.random() * 1.4 })
			end
		else
			bird = 34 + math.random() * 60
			Ear.play("Owl", around(90, 200, 28), { vol = 0.6 })
		end
	end
	creak -= dt * gust
	if creak < 0 then
		creak = 22 + math.random() * 44
		if inside == 0 and coast < 0.3 then
			Ear.play("GroanBig", around(26, 70, 14), { vol = 0.35 * gust, pitch = 0.8 + 0.3 * math.random() })
		end
	end
	settle -= dt
	if settle < 0 then
		settle = 14 + math.random() * 34
		if inside > 0 then
			Ear.play(if math.random() < 0.6 then "HouseSettle" else "Groan", around(7, 20, 3 + math.random() * 5), { vol = 0.55 })
		end
	end
end

return Ambience
