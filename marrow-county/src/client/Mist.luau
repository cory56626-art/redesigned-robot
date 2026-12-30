--!strict
-- What's in the air. Mist that lies in the low places and out over the water, thickest at either end of the day and after
-- rain; light that shows on its way down from a street lamp; and the last of the sun coming in between the trees. It's all a
-- handful of see-through pictures, only where you'd see them. It hides nobody: it's never higher than your knees for long.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Finish = require(Shared:WaitForChild("Finish"))
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Diagnostics = require(script.Parent.Diagnostics)
local Quality = require(script.Parent.Quality)
local Settings = require(script.Parent.Settings)
local Sky = require(script.Parent.Sky)
local Tide = require(script.Parent.Tide)

local PATCH, SHAFT = "rbxassetid://89322975026393", "rbxassetid://80972740710466" -- (tools/mist.py)
local UP = Vector3.yAxis
local min, max, clamp, floor, sqrt = math.min, math.max, math.clamp, math.floor, math.sqrt

-- Two sorts of patch: the ones round you, and big ones a long way off. cell: how far apart they lie. many: how many at once,
-- for each step of Quality. thick: how much of it you can see at its thickest
type Sort = { cell: number, reach: number, near: number, size: number, thick: number, many: { number }, lies: { [number]: Lie | false }, sheets: { Sheet }, n: number }
type Lie = { x: number, z: number, y: number, sea: boolean, much: number, size: number, turn: number, tall: number, seed: number } -- how it is there: worked out once
type Sheet = { part: Part, art: Decal, over: Part?, top: Decal?, lie: Lie?, k: number } -- over: another above it, so that it comes up a tree by degrees
local SORTS: { Sort } = {
	{ cell = 24, reach = 110, near = 0, size = 42, thick = 0.62, many = { 0, 5, 9, 14, 20 }, lies = {}, sheets = {}, n = 0 },
	{ cell = 74, reach = 330, near = 95, size = 118, thick = 0.6, many = { 0, 0, 5, 8, 11 }, lies = {}, sheets = {}, n = 0 },
}
local LAMPS, SHAFTS = { 0, 3, 5, 8, 10 }, { 0, 0, 4, 7, 10 }
type Pick = { lie: Lie, k: number }
type Lit = { bulb: BasePart, light: Light, d: number }
type Ray = { a: Attachment, b: Attachment, beam: Beam, of: Instance?, k: number }

local Mist = { new = true, much = 0 } -- much: how thick it is just now, 0 to 1
local folder: Folder
local rays: { Ray }, cones: { Ray } = {}, {}
local anchor: Part
local trees: { { at: Vector3, tall: number, seed: number } } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local clock, due, look = 0, 0, 0

local function layer(): (Part, Decal)
	local p = Instance.new("Part")
	p.Name, p.Transparency, p.Anchored = "Mist", 1, true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = false, false, false, false, false
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Transparency = Enum.NormalId.Front, PATCH, 1
	d.Parent = p
	return p, d
end

local function sheet(s: Sort): Sheet
	local p, d = layer()
	local q: Sheet = { part = p, art = d, over = nil, top = nil, lie = nil, k = 0 }
	if s.near == 0 and not Finish.small then
		q.over, q.top = layer()
	end
	table.insert(s.sheets, q)
	return q
end

local function clear(q: Sheet, much: number)
	q.art.Transparency = 1 - much
	if q.top then
		q.top.Transparency = 1 - much
	end
end

local function ray(list: { Ray }): Ray
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = anchor, anchor
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = SHAFT, Enum.TextureMode.Stretch, 1, 0
	beam.FaceCamera, beam.Segments = true, 8
	beam.LightInfluence, beam.LightEmission = 0, 0.7
	beam.Transparency, beam.Enabled = NumberSequence.new(1), false
	beam.Parent = anchor
	local r: Ray = { a = a, b = b, beam = beam, of = nil, k = 0 }
	table.insert(list, r)
	return r
end

-- What it's like there: whether the ground's low, or it's water, and level enough for it to lie on. Not near a house: it'd be
-- in the front room
local function lie(s: Sort, ix: number, iz: number): Lie | false
	local seed = Hash.at(ix, iz, 3)
	local x, z = (ix + 0.2 + 0.6 * Hash.at(ix, iz, 1)) * s.cell, (iz + 0.2 + 0.6 * Hash.at(ix, iz, 2)) * s.cell
	local big = s.near > 0
	local size = s.size * (0.75 + 0.5 * seed)
	local ground, wide = Land.height(x, z), size * 0.36
	local water = Land.water(x, z, 0)
	local high, low, round = ground, ground, 0
	for i = 0, 3 do
		local a = i * math.pi / 2 + seed
		local h = Land.height(x + math.cos(a) * wide, z + math.sin(a) * wide)
		high, low, round = max(high, h), min(low, h), round + Land.height(x + math.cos(a) * 48, z + math.sin(a) * 48) / 4
	end
	local much: number, y: number, sea: boolean = 0, 0, false
	if water > low then
		much, y, sea = 0.8, water, x > 250 or z > 420
		if high > water + (if big then 5 else 2.5) then
			return false
		end
	else
		much = clamp(0.42 + (round - ground) / 9, 0, 1) * clamp(1.8 - (high - low) / (if big then 9 else 4), 0, 1)
		y, sea = ground + (high - ground) * 0.5, false
	end
	if much < 0.08 then
		return false
	end
	if not big then
		local function open(): boolean
			for i = 0, 4 do
				local a = i * math.pi / 2 + 0.7
				local r: number = if i == 4 then 0 else size * 0.42
				if workspace:Raycast(Vector3.new(x + math.cos(a) * r, 150, z + math.sin(a) * r), Vector3.new(0, -(148 - y), 0), params) then
					return false
				end
			end
			return true
		end
		if not open() then
			size *= 0.45 -- (there's room in a street for a small one)
			if not open() then
				return false
			end
		end
	end
	return { x = x, z = z, y = y, sea = sea, much = much, size = size, turn = seed * 6.28, tall = (if big then 2 else 0.7) + (if size < 24 then 0.9 else 2.1) * Hash.at(ix, iz, 4), seed = seed * 97 }
end

-- The thickest of what's about, for as many as there are to be had. Whatever's out already stays out unless something's a good
-- deal better
local function choose(s: Sort, eye: Vector3, budget: number)
	local limit = if Mist.new and Mist.much > 0.03 then s.many[Quality.index] else 0
	if Finish.small then -- (it's what you see through that a phone finds hard)
		limit = math.ceil(limit / 2)
	end
	local best: { Pick } = {}
	if limit > 0 then
		local r = floor(s.reach / s.cell)
		local cx, cz = floor(eye.X / s.cell), floor(eye.Z / s.cell)
		for ix = cx - r, cx + r do
			for iz = cz - r, cz + r do
				local key = ix * 4096 + iz
				local l = s.lies[key]
				if l == nil then
					if budget <= 0 then
						continue
					end
					budget -= 1
					l = lie(s, ix, iz)
					s.lies[key] = l
				end
				if l then
					local d = sqrt((l.x - eye.X) ^ 2 + (l.z - eye.Z) ^ 2)
					if d < s.reach and d > s.near then
						table.insert(best, { lie = l, k = l.much * (1.4 - d / s.reach) })
					end
				end
			end
		end
	end
	for _, q in s.sheets do
		for _, b in best do
			if b.lie == q.lie then
				b.k *= 1.35
			end
		end
	end
	table.sort(best, function(a: Pick, b: Pick)
		return a.k > b.k
	end)
	local wanted: { [Lie]: boolean } = {}
	for i = 1, min(limit, #best) do
		wanted[best[i].lie] = true
	end
	for _, q in s.sheets do
		if q.lie and wanted[q.lie] then
			wanted[q.lie] = nil
		elseif q.lie then
			q.k = -1 -- it goes, and then it's free
		end
	end
	local at = 1
	for l in wanted do
		while s.sheets[at] and s.sheets[at].lie do
			at += 1
		end
		if at > limit + 6 then
			break
		end
		local q = s.sheets[at] or sheet(s)
		q.lie, q.k = l, 0
		clear(q, 0)
		q.part.Size = Vector3.new(l.size, l.size, 0.05)
		q.part.Parent = folder
		if q.over then
			q.over.Size = q.part.Size * Vector3.new(0.86, 0.86, 1)
			q.over.Parent = folder
		end
	end
end

local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- (its picture's on the front, and that's to face up)
local WAY = Vector3.new(0.894, 0, 0.447)

local function drift(s: Sort, eye: Vector3, dt: number)
	for _, q in s.sheets do
		local l = q.lie
		if not l then
			continue
		end
		local dx, dz = l.x - eye.X, l.z - eye.Z
		local d = sqrt(dx * dx + dz * dz)
		local want = if q.k < 0 then 0 else Mist.much * l.much * s.thick * clamp((s.reach - d) / (s.reach * 0.3), 0, 1) * (if s.near > 0 then clamp((d - s.near) / 60, 0, 1) else clamp((d + 4) / 34, 0.2, 1) * (if q.over then 0.62 else 0.85)) -- (you'd see the edge of it on whatever's next to you)
		local now = 1 - q.art.Transparency
		now += (want - now) * min(1, dt * (if q.k < 0 then 1.8 else 0.8))
		if q.k < 0 and now < 0.012 then
			q.lie, q.k = nil, 0
			q.part.Parent = nil
			if q.over then
				q.over.Parent = nil
			end
			continue
		end
		clear(q, now)
		-- it goes to and fro, and mostly the way the wind does, and breathes
		local move = if Settings.motion > 0 then 1 else 0
		local along, over = 7 * Hash.wander(clock * 0.035, l.seed) * move, 4 * Hash.wander(clock * 0.028, l.seed + 9) * move
		local y = (if l.sea then Tide.level else l.y) + l.tall + 0.5 * Hash.wander(clock * 0.05, l.seed + 4) * move
		-- one that's level with your eyes is a line drawn across the world
		local gap = eye.Y - y
		if s.near == 0 and gap < 2.4 and gap > -1.2 and d < l.size then
			y -= 2.4 - gap
		end
		local at = CFrame.new(l.x + WAY.X * along - WAY.Z * over, y, l.z + WAY.Z * along + WAY.X * over) * CFrame.Angles(0, l.turn, 0) * FLAT
		q.part.CFrame = at
		if q.over then
			q.over.CFrame = CFrame.new(0, 1.1, 0) * at * CFrame.Angles(0, 0, 2)
		end
	end
end

local function shade()
	local c = Lighting:FindFirstChildOfClass("Atmosphere")
	local tone = Color3.fromRGB(205, 214, 222)
	if c then
		tone = tone:Lerp(c.Color, 0.35)
	end
	for _, s in SORTS do
		for _, q in s.sheets do
			q.art.Color3 = tone
			if q.top then
				q.top.Color3 = tone
			end
		end
	end
end

local function set(r: Ray, clear: number, width0: number, width1: number, colour: Color3)
	local was = r.beam.Enabled
	r.beam.Enabled = clear < 0.995
	if r.beam.Enabled or was then
		r.beam.Transparency = NumberSequence.new(clear)
		r.beam.Width0, r.beam.Width1 = width0, width1
		r.beam.Color = ColorSequence.new(colour)
	end
end

-- Under a street lamp, on a night when there's something in the air for it to light up
local function lamps(eye: Vector3)
	local limit = if Mist.new then LAMPS[Quality.index] else 0
	local thick = 0.3 + 0.7 * max(Mist.much, Sky.rain)
	local list: { Lit } = {}
	if limit > 0 and Sky.dark > 0.15 then
		for _, bulb in CollectionService:GetTagged("Lamp") do
			if bulb:IsA("BasePart") and bulb.Name == "Bulb" then
				local d = (bulb.Position - eye).Magnitude
				local light = bulb:FindFirstChildOfClass("PointLight")
				if d < 130 and light and light.Enabled and light.Brightness > 0.05 then
					table.insert(list, { bulb = bulb, light = light, d = d })
				end
			end
		end
		table.sort(list, function(a: Lit, b: Lit)
			return a.d < b.d
		end)
	end
	for i = 1, max(#cones, min(limit, #list)) do
		local r = cones[i] or ray(cones)
		local x = if i <= limit then list[i] else nil
		if not x then
			set(r, 1, 1, 1, Color3.new())
			continue
		end
		if r.of ~= x.bulb then
			r.of = x.bulb
			local p = x.bulb.Position
			r.a.WorldPosition, r.b.WorldPosition = p + UP * 1.1, p - UP * 11.6
		end
		-- (close to, you're in it, and there's nothing to see)
		local flat = ((x.bulb.Position - eye) * Vector3.new(1, 0, 1)).Magnitude
		local k = 0.36 * thick * min(1, x.light.Brightness) * Sky.dark * clamp((130 - x.d) / 50, 0, 1) * clamp((flat - 3) / 9, 0, 1)
		set(r, 1 - k, 2.4, 13, x.light.Color)
	end
end

local LOW, HIGH = Color3.fromRGB(255, 190, 122), Color3.fromRGB(255, 236, 205)

-- And between the trees, when the sun's out and it's not high
local function shafts(view: CFrame)
	local sun = Lighting:GetSunDirection()
	local eye = view.Position
	local limit = if Mist.new then SHAFTS[Quality.index] else 0
	local clear = (1 - Sky.cloud) * (1 - Sky.dark) * clamp((sun.Y - 0.05) * 9, 0, 1) * (1 - Sky.inside) * (1 - Sky.shut)
	local much = clear * (0.35 + 0.65 * clamp((0.62 - sun.Y) / 0.4, 0, 1)) * (0.55 + 0.45 * Mist.much)
	-- looking into it is when you see it
	much *= 0.4 + 0.6 * max(0, view.LookVector:Dot(sun))
	local wanted: { [number]: boolean } = {}
	if limit > 0 and much > 0.02 then
		local list: { { i: number, d: number } } = {}
		for i, t in trees do
			local d = (t.at - eye).Magnitude
			if d > 9 and d < 85 and t.seed > 0.45 then
				table.insert(list, { i = i, d = d })
			end
		end
		table.sort(list, function(a: { i: number, d: number }, b: { i: number, d: number })
			return a.d < b.d
		end)
		for i = 1, min(limit, #list) do
			wanted[list[i].i] = true
		end
	end
	for _, r in rays do
		if r.of and wanted[r.k] then
			wanted[r.k] = nil
		elseif r.beam.Transparency.Keypoints[1].Value > 0.99 then
			r.of = nil
		end
	end
	local across = sun:Cross(UP)
	across = if across.Magnitude > 0.05 then across.Unit else Vector3.xAxis
	for i in wanted do
		local free: Ray? = nil
		for _, q in rays do
			if not q.of then
				free = q
				break
			end
		end
		if not free and #rays >= limit + 4 then
			break
		end
		local r = free or ray(rays)
		local t = trees[i]
		r.of, r.k = anchor, i
		local foot = t.at + across * (if t.seed > 0.72 then 1 else -1) * (3.5 + 3 * t.seed) - UP * 1.5
		local long = min(62, t.tall * 0.72 / max(sun.Y, 0.25))
		r.a.WorldPosition, r.b.WorldPosition = foot, foot + sun * long
	end
	for _, r in rays do
		local t = if r.of then trees[r.k] else nil
		local want = 0
		if t and limit > 0 then
			local d = (t.at - eye).Magnitude
			want = 0.32 * much * (0.6 + 0.4 * t.seed) * clamp((85 - d) / 25, 0, 1) * clamp((d - 8) / 10, 0, 1)
		end
		local now = 1 - r.beam.Transparency.Keypoints[1].Value
		now += (want - now) * 0.12
		if want == 0 and now < 0.01 then
			now = 0
		end
		set(r, 1 - now, 3.4 + 3 * (if t then t.seed else 0), 5 + 3 * (if t then t.seed else 0), LOW:Lerp(HIGH, clamp((sun.Y - 0.25) / 0.35, 0, 1)))
	end
end

local function hump(h: number, peak: number, width: number): number
	local k = max(0, 1 - math.abs(h - peak) / width)
	return k * k * (3 - 2 * k)
end

-- How thick it is at that hour, with the weather there's been
function Mist.thick(hour: number, dark: number, cloud: number, rain: number, wet: number): number
	local much = 0.14 + max(hump(hour, 6.6, 2.4), 0.85 * hump(hour, 18.7, 2), 0.55 * dark)
	much += 0.5 * wet * (1 - rain) -- the ground steams when it's stopped
	return clamp(much * (1 - 0.6 * rain) * (1 - 0.25 * cloud), 0, 1)
end

function Mist.wear(new: boolean)
	Mist.new = new
	due = 0
end

function Mist.start()
	folder = Instance.new("Folder")
	folder.Name = "Mist"
	folder.Parent = workspace
	anchor = Instance.new("Part")
	anchor.Name, anchor.Transparency, anchor.Anchored, anchor.Size = "Light in it", 1, true, Vector3.one
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow, anchor.AudioCanCollide = false, false, false, false, false
	anchor.Parent = folder
	local world = workspace:WaitForChild("World")
	params.FilterDescendantsInstances = { world:WaitForChild("Shell") }
	for _, p in world:WaitForChild("Plants"):GetChildren() do
		if p:IsA("BasePart") and p.Size.Y > 24 then
			table.insert(trees, { at = p.Position - UP * (p.Size.Y / 2 - 1), tall = p.Size.Y, seed = Hash.at(floor(p.Position.X), floor(p.Position.Z), 6) })
		end
	end
	Quality.changed.Event:Connect(function(i: number)
		due = 0
		if i == 1 then
			Diagnostics.note("mist", "none")
		end
	end)
end

function Mist.step(dt: number, view: CFrame)
	if not folder then
		return
	end
	clock += dt
	due -= dt
	if due > 0 then
		return
	end
	local gone = 1 / 15 - due
	due = 1 / 15
	local eye = view.Position
	Mist.much = Mist.thick(Sky.hour, Sky.dark, Sky.cloud, Sky.rain, Sky.wet)
	look -= 1
	if look <= 0 then
		look = 5
		for _, s in SORTS do
			choose(s, eye, 14)
		end
		shade()
		lamps(eye)
		Finish.wet(if Mist.new then Sky.wet else 0)
	end
	for _, s in SORTS do
		drift(s, eye, gone)
	end
	shafts(view)
end

return Mist
