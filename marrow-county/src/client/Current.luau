--!strict
-- Broken threads of foam on the freshwater reach. They move with the bend
-- in the creek. Out past the last bend the tide takes over.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Ear = require(script.Parent.Ear)
local Quality = require(script.Parent.Quality)

local Current = {}
local line, up = Land.creek, Vector3.yAxis
local clock, waitFor, showing = 0, 0, 0
local water: Ear.Loop? = nil
local pool: { { part: Part, edge: Decal } } = {}

local function thread(n: number)
	local s = pool[n]
	if not s then
		local p = Instance.new("Part")
		p.Name, p.Transparency, p.Anchored = "Current", 1, true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = false, false, false, false, false
		local d = Instance.new("Decal")
		d.Face, d.Texture = Enum.NormalId.Front, "rbxassetid://106345795777180"
		d.Color3 = Color3.fromRGB(214, 226, 207)
		d.Parent = p
		s = { part = p, edge = d }
		pool[n] = s
	end
	return s
end

local function murmur(source: Vector3, distance: number, rain: number)
	-- Keep one voice on the nearest stretch, even when passing a bend.
	-- A slightly higher burble carries above the wind on phone speakers.
	local pitch = 1.06 + 0.09 * rain
	local volume = (0.48 + 0.12 * rain) * math.clamp((258 - source.X) / 38, 0, 1)
	if distance > 52 or volume <= 0 then
		if water then water:stop(1.2) water = nil end
	elseif water then
		water:set(volume, pitch, source)
	elseif distance < 46 then
		local sound = Ear.loop("Trickle", source, { vol = volume, pitch = pitch, near = 10, far = 50, fade = 1.8, prio = 3 })
		if sound.alive then water = sound end
	end
end

function Current.step(dt: number, pos: Vector3, rain: number)
	clock += dt * (1 + 0.35 * rain)
	waitFor -= dt
	if waitFor > 0 then return end
	local low = Quality.index <= 2
	local radius = if low then 36 else 60
	local distance, at = Land.near(line, pos.X, pos.Z)
	local i = math.min(math.floor(at), #line - 1)
	local source = line[i]:Lerp(line[i+1], at - i) + up * Land.WATER
	murmur(source, (source - pos).Magnitude, rain)
	local n = 0
	waitFor = 0.22
	if distance < radius and pos.Y > Land.WATER and pos.X < 250 + radius then
		waitFor = if low then 1/16 else 1/24
		local reach = if low then 6 else 11
		for j = math.max(1, i - reach), math.min(#line - 1, i + reach) do
			local a, span = line[j], line[j+1] - line[j]
			if a.X >= 250 then break end
			-- The middle five studs on either side are below water along this entire reach (Land.height).
			local across = span.Unit:Cross(up)
			local lane = Hash.range(j, 21, -3.7, 3.7)
			local progress = (clock * (3.2 - 0.36 * math.abs(lane)) / span.Magnitude + Hash.at(j, 22)) % 1
			local point = a + span * progress + across * (lane + 0.27 * math.sin(progress * 5 + j)) + up * (Land.WATER + 0.085)
			local fade = math.clamp((radius - (point - pos).Magnitude) / 12, 0, 1) * math.clamp((250 - point.X) / 28, 0, 1)
			if fade <= 0 then continue end
			n += 1
			local s = thread(n)
			local crest = math.sin(progress * math.pi) ^ 2
			s.edge.Transparency = 1 - fade * crest * (0.24 + 0.1 * rain)
			s.part.Size = Vector3.new(Hash.range(j, 23, 1.8, 4.1), Hash.range(j, 24, 0.4, 1.15), 0.05)
			s.part.CFrame = CFrame.fromMatrix(point, span.Unit, across, -up)
			if not s.part.Parent then s.part.Parent = workspace.Terrain end
		end
	end
	for j = n + 1, showing do pool[j].part.Parent = nil end
	showing = n
end

return Current
