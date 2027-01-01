--!strict
--!optimize 2
-- Rain you can see. There's never more of it than there needs to be: what's in front of you and near enough to tell one
-- drop from another, and a few sheets of it going by beyond that. Every handful's told what it'll land on before it sets
-- off, so it stops at a roof, and under a porch it's dry, with a curtain along the edge.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Land = require(Shared:WaitForChild("Land"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Quality = require(script.Parent.Quality)
local Sky = require(script.Parent.Sky)
local Tide = require(script.Parent.Tide)

local STREAK, SHEET, CROWN, RING = "rbxassetid://75674662888218", "rbxassetid://137811441551044", "rbxassetid://74982940886070", "rbxassetid://102954186101725"
local BEADS, RUNS = "rbxassetid://111352409696084", "rbxassetid://83481630023622" -- what's on a window: what stays put, and what doesn't
local FALL, DRIP, PULL = 62, 5, 52 -- studs a second: a drop on its way down, and one letting go of the eaves, which has it all still to come
local CELL, SEA = 2, 1e4
-- How many a second, at its heaviest, for each step of Quality: single drops, sheets of it, and landings
local MANY = { { 380, 5, 48 }, { 640, 7, 104 }, { 920, 9, 175 }, { 1300, 12, 250 }, { 1750, 15, 330 } }
-- How far off each size of drop is used: its share of them, how big and how clear it's drawn (one further off is drawn wider
-- than it is, or it wouldn't be drawn at all), how wide a patch a handful comes down over, and how many are in one
type Band = { from: number, to: number, share: number, size: number, clear: number, over: number, drops: number, n: number }
-- A real one's as thin as a hair and gone before you've looked at it. Mostly what you see is what it does: to a light, to
-- the ground, and to whatever's a long way off
local BANDS: { Band } = {
	{ from = 2.6, to = 7, share = 0.04, size = 0.3, clear = 0.8, over = 1.6, drops = 1, n = 4 },
	{ from = 6, to = 16, share = 0.26, size = 0.46, clear = 0.76, over = 3.4, drops = 3, n = 4 },
	{ from = 15, to = 34, share = 0.7, size = 0.76, clear = 0.78, over = 6, drops = 5, n = 5 },
}
local THIN = 2.3 -- how much longer than it's wide
local COLD = ColorSequence.new(Color3.fromRGB(176, 186, 198)) -- (it's only as bright as whatever's shining on it)
local UP = Vector3.yAxis
local rad, tan, sin, cos, atan, sqrt, min, max, floor, random = math.rad, math.tan, math.sin, math.cos, math.atan, math.sqrt, math.min, math.max, math.floor, math.random

type Pane = { glass: BasePart, beads: Texture, runs: Texture, seed: number, shown: number }
type Spout = { part: BasePart, e: ParticleEmitter }
type Pool = { list: { Spout }, at: number, left: number } -- each is only good for one handful a frame

local Rain = { over = 0 } -- how far up it is to whatever's keeping it off you; 0 if nothing is

local wide: { Pool }, narrow: { Pool }, all: { Pool } = {}, {}, {}
local sheets: Pool, crowns: Pool, rings: Pool, drips: Pool
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true
-- what a drop would come to, for each bit of ground: how high up it is, which way it faces, and how high the water is
local tops: { [number]: number }, faces: { [number]: Vector3 }, waters: { [number]: number } = {}, {}, {}
local kept = 0
local owed, owedSheet, owedLand, owedDrip, plip = { 0, 0, 0 }, 0, 0, 0, 0
local lean = 0
local panes: { [BasePart]: Pane }, near: { Pane } = {}, {}
local lookIn, clock = 0, 0

local function pool(n: number, size: Vector3, set: { [string]: any }): Pool
	local p: Pool = { list = {}, at = 1, left = n }
	set.Drag, set.SpreadAngle, set.LightInfluence, set.Color = 0, Vector2.zero, 1, COLD
	for _ = 1, n do
		local part = Instance.new("Part")
		part.Name = "Rain"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.AudioCanCollide = true, false, false, false, false, false
		part.Transparency = 1
		part.Size = size
		part.Parent = workspace:WaitForChild("Fx")
		table.insert(p.list, { part = part, e = Fx.emitter(part, set) })
	end
	table.insert(all, p)
	return p
end

-- the next one that hasn't been used yet this frame
local function take(p: Pool): Spout?
	if p.left <= 0 then
		return nil
	end
	local s = p.list[p.at]
	p.at = p.at % #p.list + 1
	p.left -= 1
	return s
end

function Rain.start()
	local world = workspace:WaitForChild("World")
	params.FilterDescendantsInstances = { world:WaitForChild("Shell"), world:WaitForChild("Openings"), world:WaitForChild("Dress"), workspace.Terrain } :: { Instance }
	local upright = Enum.ParticleOrientation.FacingCameraWorldUp
	for i, b in BANDS do
		local set = { Texture = STREAK, Size = Fx.seq(0, b.size, 1, b.size), Squash = Fx.seq(0, THIN, 1, THIN), Transparency = Fx.seq(0, b.clear, 1, b.clear), Speed = NumberRange.new(FALL * 0.94, FALL * 1.06), Orientation = upright }
		wide[i] = pool(b.n, Vector3.new(b.over, 0.2, b.over), set)
		narrow[i] = pool(3, Vector3.new(CELL * 0.8, 0.2, CELL * 0.8), set)
	end
	sheets = pool(2, Vector3.new(0.2, 0.2, 0.2), { Texture = SHEET, Size = Fx.seq(0, 10, 1, 10), Transparency = Fx.seq(0, 1, 0.3, 0.86, 0.7, 0.86, 1, 1), Speed = NumberRange.new(FALL * 0.8), Orientation = upright, Lifetime = NumberRange.new(0.3, 0.42) })
	local flat = Vector3.new(CELL * 0.9, 0.05, CELL * 0.9)
	crowns = pool(4, flat, { Texture = CROWN, Size = Fx.seq(0, 0.1, 0.5, 0.28, 1, 0.36), Transparency = Fx.seq(0, 0.35, 0.6, 0.6, 1, 1), Speed = NumberRange.new(0.6), Orientation = upright, Lifetime = NumberRange.new(0.09, 0.16) })
	rings = pool(4, flat, { Texture = RING, Size = Fx.seq(0, 0.08, 1, 0.7), Transparency = Fx.seq(0, 0.45, 0.5, 0.76, 1, 1), Speed = NumberRange.new(0.02), Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Lifetime = NumberRange.new(0.35, 0.6) })
	Fx.wash = function(at: Vector3): number
		return if Sky.rain > 0.05 and Rain.on(at) then min(1, Sky.rain * 1.6) else 0
	end
	drips = pool(4, Vector3.new(CELL * 0.95, 0.1, 0.1), { Texture = STREAK, Size = Fx.seq(0, 0.14, 0.3, 0.24, 1, 0.38), Squash = Fx.seq(0, 0.4, 1, 1.9), Transparency = Fx.seq(0, 0.5, 1, 0.62), Speed = NumberRange.new(DRIP), Acceleration = Vector3.new(0, -PULL, 0), Orientation = upright })
end

local function forget()
	table.clear(tops)
	table.clear(faces)
	table.clear(waters)
	kept = 0
end

-- How high up the first thing is that a drop would come to there, and whether it's water
local function top(x: number, z: number): (number, boolean, number)
	local ix, iz = floor(x / CELL), floor(z / CELL)
	local k = ix * 65536 + iz
	local y = tops[k]
	if not y then
		local cx, cz = (ix + 0.5) * CELL, (iz + 0.5) * CELL
		local hit = workspace:Raycast(Vector3.new(cx, 150, cz), Vector3.new(0, -230, 0), params)
		y = if hit then hit.Position.Y else -80
		local w = Land.water(cx, cz, 0)
		tops[k], faces[k], waters[k] = y, if hit and hit.Normal.Y > 0.5 then hit.Normal else UP, if w == 0 then SEA else w
		kept += 1
	end
	local w = waters[k]
	if w == SEA then
		w = Tide.level
	end
	if w > y then
		return w, true, k
	end
	return y, false, k
end

-- Whether it's falling on somewhere
function Rain.on(at: Vector3): boolean
	return (top(at.X, at.Z)) < at.Y + 1.2
end

-- A handful of them, seen from here: somewhere in front of you, from as high up as you'd notice to whatever they'll fall on
local function handful(i: number, eye: Vector3, yaw: number, span: number, high: number, wind: Vector3, down: CFrame): number
	local b = BANDS[i]
	local a, r = yaw + (random() * 2 - 1) * span, b.from + (b.to - b.from) * random() ^ 0.85
	local x, z = eye.X - sin(a) * r, eye.Z - cos(a) * r
	local land: number = top(x, z)
	local n, from = b.drops, wide[i]
	if b.over > CELL then
		-- the edge of a roof runs through it? Then only as much of it as is all on the one side
		local h = b.over / 2
		local least: number, most: number = land, land
		for k = 0, 3 do
			local y: number = top(x + (if k % 2 == 0 then h else -h), z + (if k < 2 then h else -h))
			least, most = min(least, y), max(most, y)
		end
		if most - least > 3 then
			n, from = if n > 3 then 2 else 1, narrow[i]
			x, z = (floor(x / CELL) + 0.5) * CELL, (floor(z / CELL) + 0.5) * CELL
		else
			land = most
		end
	end
	local y = min(eye.Y + r * high + 1.5, land + 36) + random() * 8
	local deep = y - land - b.size * (1 + THIN) / 2
	if deep > 0.8 then
		local s = take(from)
		if s then
			local life = deep / (FALL * 1.06)
			s.part.CFrame = down + Vector3.new(x - wind.X * life, y, z - wind.Z * life)
			s.e.Lifetime = NumberRange.new(life)
			s.e:Emit(n)
		end
	end
	return n
end

-- Along the edge of a roof it comes off in strings, and goes on coming long after
local function edge(x: number, z: number, near: number, n: number)
	local land, water = top(x, z)
	local ix, iz = floor(x / CELL), floor(z / CELL)
	for k = 0, 3 do
		local nx, nz = if k == 0 then 1 elseif k == 1 then -1 else 0, if k == 2 then 1 elseif k == 3 then -1 else 0
		local y = top((ix + nx + 0.5) * CELL, (iz + nz + 0.5) * CELL)
		if y > land + 5 and y < land + 42 then
			local s = take(drips)
			if not s then
				return
			end
			local at = Vector3.new((ix + 0.5 + nx * 0.42) * CELL, y - 0.35, (iz + 0.5 + nz * 0.42) * CELL)
			local h = y - 0.35 - land
			local life = (sqrt(DRIP * DRIP + 2 * PULL * h) - DRIP) / PULL
			-- (along the edge, with its top facing the ground)
			local along = Vector3.new(math.abs(nz), 0, math.abs(nx))
			s.part.CFrame = CFrame.fromMatrix(at, along, -UP, along:Cross(-UP))
			s.e.Lifetime = NumberRange.new(life)
			s.e:Emit(n)
			if near < 18 and plip <= 0 and Sky.rain < 0.35 then
				plip = 0.09 + random() * 0.3
				Ear.play("Plip", Vector3.new(at.X, land, at.Z), { vol = 0.5 + 0.4 * random(), delay = life, pitch = if water then 0.8 else nil })
			end
			return
		end
	end
end

-- What's running down the windows. Only the ones near you, and only on the side of the glass you're looking at
local TILE = 1.7
local function windows(dt: number, eye: Vector3)
	lookIn -= dt
	if lookIn <= 0 then
		lookIn = 0.4
		table.clear(near)
		local here = {}
		for _, g in CollectionService:GetTagged("Pane") do
			local glass = g :: BasePart
			if (glass.Position - eye).Magnitude < 14 + 8 * Quality.index and Sky.wet > 0.05 then
				here[glass] = true
				local p = panes[glass]
				if not p then
					local function layer(id: string): Texture
						local t = Instance.new("Texture")
						t.Texture = id
						t.StudsPerTileU, t.StudsPerTileV = TILE, TILE
						t.Transparency = 1
						t.OffsetStudsU = glass.Position.X % TILE
						t.Parent = glass
						return t
					end
					p = { glass = glass, beads = layer(BEADS), runs = layer(RUNS), seed = glass.Position.Z % 7, shown = -1 }
					panes[glass] = p
				end
				local side = if glass.CFrame:PointToObjectSpace(eye).Z < 0 then Enum.NormalId.Front else Enum.NormalId.Back
				if p.beads.Face ~= side then
					p.beads.Face, p.runs.Face = side, side
				end
				table.insert(near, p)
			end
		end
		for glass, p in panes do
			if not here[glass] then
				p.beads:Destroy()
				p.runs:Destroy()
				panes[glass] = nil
			end
		end
	end
	for _, p in near do
		if math.abs(p.shown - Sky.wet) > 0.02 then
			p.shown = Sky.wet
			p.beads.Transparency = 1 - 0.5 * Sky.wet
		end
		-- (down is less)
		p.runs.OffsetStudsV = TILE - (clock * (0.45 + 0.07 * p.seed)) % TILE
		p.runs.Transparency = 1 - 0.5 * min(1, Sky.rain * 2)
	end
end

local function landing(eye: Vector3, yaw: number, span: number)
	local a, r = yaw + (random() * 2 - 1) * span, 1.6 + 16 * random() ^ 0.8
	local x, z = eye.X - sin(a) * r, eye.Z - cos(a) * r
	local y, water, k = top(x, z)
	if y > eye.Y - 0.4 or y < eye.Y - 18 then
		return
	end
	local mid = Vector3.new((floor(x / CELL) + 0.5) * CELL, y + 0.05, (floor(z / CELL) + 0.5) * CELL)
	local cf = CFrame.new(mid)
	if not water and faces[k] ~= UP then
		local n = faces[k]
		local side = n:Cross(Vector3.zAxis).Unit
		cf = CFrame.fromMatrix(mid, side, n, side:Cross(n))
	end
	if water or random() < 0.2 then
		local s = take(rings)
		if s then
			s.part.CFrame = cf
			s.e:Emit(if water then 2 else 1)
		end
	end
	if not water or random() < 0.4 then
		local s = take(crowns)
		if s then
			s.part.CFrame = cf + UP * 0.08
			s.e:Emit(2)
		end
	end
end

function Rain.step(dt: number)
	local much, wet = Sky.rain, Sky.wet
	plip -= dt
	clock += dt
	if much < 0.01 and wet < 0.02 then
		if kept > 0 then
			forget()
			Rain.over, Body.puddle, lookIn = 0, 0, 0
			windows(0, Body.cf.Position)
		end
		return
	end
	if kept > 9000 then
		forget()
	end
	for _, p in all do
		p.left = #p.list
	end
	local eye = Body.cf.Position
	local above = top(eye.X, eye.Z)
	Rain.over = if above > eye.Y + 0.8 then above - eye.Y else 0
	windows(dt, eye)
	-- there's water lying, out there; and it takes the blood off you
	Body.puddle = if Rain.over == 0 then wet else 0
	Fx.wet = max(0, Fx.wet - (if Rain.over == 0 then much * dt / 9 else 0))
	local look = Body.cf.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local view = workspace.CurrentCamera.ViewportSize
	local half = rad(Body.fov) / 2
	-- looking up or down, there's more in the picture than what's in front of you
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local span = min(math.pi, (atan(tan(half) * view.X / max(view.Y, 1)) + 0.07) / max(0.3, cos(pitch)))
	local high = if pitch + half > 1.35 then 4.4 else tan(pitch + half)
	-- it leans the way it's going: clockwise is to the right at the top
	local wind = Sky.wind * 9
	local fall = Vector3.new(wind.X, -FALL, wind.Z).Unit
	local side = fall:Cross(Vector3.zAxis).Unit
	local down = CFrame.fromMatrix(Vector3.zero, side, fall, side:Cross(fall))
	local slant = -floor(math.deg(atan(wind:Dot(Body.cf.RightVector) / FALL)) + 0.5)
	if slant ~= lean then
		lean = slant
		local turned = NumberRange.new(slant)
		for i in BANDS do
			for _, s in wide[i].list do
				s.e.Rotation = turned
			end
			for _, s in narrow[i].list do
				s.e.Rotation = turned
			end
		end
		for _, s in sheets.list do
			s.e.Rotation = turned
		end
	end
	local many = MANY[Quality.index]
	if much >= 0.01 then
		local now = many[1] * much ^ 0.75 * dt
		for i, b in BANDS do
			owed[i] = min(owed[i] + now * b.share, b.drops * b.n)
			while owed[i] >= b.drops do
				owed[i] -= handful(i, eye, yaw, span, high, wind, down)
			end
		end
		owedSheet = min(owedSheet + many[2] * max(0, much - 0.2) * dt, 2)
		while owedSheet >= 1 do
			owedSheet -= 1
			local a, r = yaw + (random() * 2 - 1) * span, 34 + 32 * random()
			local x, z = eye.X - sin(a) * r, eye.Z - cos(a) * r
			local at = Vector3.new(x, max((top(x, z)), eye.Y - 14) + 9 + random() * 16, z)
			local s = if Acoustics.houseAt(at) then nil else take(sheets)
			if s then
				s.part.CFrame = down + at
				s.e:Emit(1)
			end
		end
		owedLand = min(owedLand + many[3] * much * dt / 2, 5)
		while owedLand >= 1 do
			owedLand -= 1
			landing(eye, yaw, span)
		end
	end
	-- off the eaves; and out of the trees, long after it's stopped
	owedDrip = min(owedDrip + (10 + many[3] * 1.4) * max(much, wet * 0.3) * dt, 8)
	while owedDrip >= 1 do
		owedDrip -= 1
		local a, r = yaw + (random() * 2 - 1) * span, 2 + 24 * random()
		edge(eye.X - sin(a) * r, eye.Z - cos(a) * r, r, if much > 0.4 then 2 else 1)
	end
	local on = if plip <= 0 and much < 0.35 and Rain.over == 0 then Land.country(eye) else ""
	if on == "woods" or on == "landing" then
		plip = (0.12 + random() * 0.7) / max(wet, 0.2)
		local a, r = random() * 6.283, 3 + 13 * random()
		local x, z = eye.X + cos(a) * r, eye.Z + sin(a) * r
		Ear.play("Plip", Vector3.new(x, (top(x, z)), z), { vol = 0.35 + 0.4 * random(), pitch = 0.75 + 0.35 * random() })
	end
end

return Rain
