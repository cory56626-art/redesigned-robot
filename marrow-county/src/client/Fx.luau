--!strict
--!optimize 2
-- What flies off things: blood, plaster, splinters, sparks, dust, glass, breath in the cold.
--
-- Blood is kept to what a Moderate game allows, and kept there on purpose: small splats, few of them, gone in seconds,
-- and a drop that lands on a fresh one adds nothing, so it can never build up into a pool.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Quality = require(script.Parent.Quality)
local Settings = require(script.Parent.Settings)

local MAX_SPLATS, SPLAT_MAX, SPLAT_LIFE, SPLAT_FADE = 50, 1.2, 7, 2.5
local SPLATS = { "rbxassetid://101174950483436", "rbxassetid://140331299272264", "rbxassetid://115577756523523", "rbxassetid://124200734144100" }
local DUST = "rbxassetid://72921498661930"

local RED, DARK, THICK = Color3.fromRGB(112, 6, 10), Color3.fromRGB(70, 2, 6), Color3.fromRGB(38, 8, 9)
local CHALK = Color3.fromRGB(196, 190, 176)

type Drop = { part: BasePart, p: Vector3, v: Vector3, t: number, size: number, color: Color3, live: boolean }
type Bit = { edge: boolean, part: BasePart, p: Vector3, v: Vector3, r: CFrame, spin: Vector3, t: number, live: boolean, rest: boolean, half: number }
type Splat = { part: BasePart, decal: Decal, t: number, life: number, size: number, live: boolean, at: Vector3 }
type Puff = { spot: Attachment, soft: ParticleEmitter, grit: ParticleEmitter, spark: ParticleEmitter }

local Fx = {
	wet = 0, -- how bloodied your own hands are, 0..1; washes off and dries
	wash = nil :: ((Vector3) -> number)?, -- how hard it's raining on a place, 0..1. Rain says
	knock = nil :: ((Vector3, Vector3, number) -> ())?, -- something's been hit there, on that side, that hard. Loose wants to know
}

local folder: Folder
local drops: { Drop }, bits: { Bit }, splats: { Splat }, puffs: { Puff } = {}, {}, {}, {}
local nextPuff, nextSplat = 1, 1
local breath: { ParticleEmitter } = {}
local mouth: Attachment
local GRAV = 52

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
Fx.params = params

local random, min, max = math.random, math.min, math.max

local function ghost(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.AudioCanCollide = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
end

local AWAY = CFrame.new(0, -240, 0)

local function emitter(spot: Instance, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	for k, v in set do
		(e :: any)[k] = v
	end
	e.Parent = spot
	return e
end

local function seq(...: number): NumberSequence
	local a = { ... }
	local keys = {}
	for i = 1, #a, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(keys)
end

Fx.emitter, Fx.seq, Fx.DUST = emitter, seq, DUST

local function puff(): Puff
	local spot = Instance.new("Attachment")
	spot.Name = "Puff"
	spot.Parent = workspace.Terrain
	return {
		spot = spot,
		soft = emitter(spot, { Texture = DUST, Size = seq(0, 0.4, 0.3, 1.3, 1, 2.6), Transparency = seq(0, 1, 0.08, 0.72, 0.5, 0.86, 1, 1), Lifetime = NumberRange.new(0.7, 1.7), Speed = NumberRange.new(1.2, 4), Drag = 4, SpreadAngle = Vector2.new(55, 55), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Acceleration = Vector3.new(0.6, -0.5, 0.3), LightInfluence = 1 }),
		grit = emitter(spot, { Texture = "rbxasset://textures/particles/smoke_main.dds", Size = seq(0, 0.09, 1, 0.05), Transparency = seq(0, 0.1, 0.7, 0.3, 1, 1), Lifetime = NumberRange.new(0.35, 0.9), Speed = NumberRange.new(5, 15), Drag = 1.2, SpreadAngle = Vector2.new(48, 48), Acceleration = Vector3.new(0, -46, 0), LightInfluence = 1 }),
		spark = emitter(spot, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Size = seq(0, 0.11, 1, 0.02), Transparency = seq(0, 0, 1, 1), Lifetime = NumberRange.new(0.12, 0.4), Speed = NumberRange.new(10, 26), Drag = 1.5, SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -40, 0), LightInfluence = 0, LightEmission = 1, Brightness = 5, Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 110, 40)) }),
	}
end

-- What blood and debris fall straight past: other debris, bodies, you, and the knot, which is mostly gaps
function Fx.ignore(you: Instance?)
	local world = workspace:WaitForChild("World")
	local list: { Instance } = { folder, world:WaitForChild("Bodies") }
	for _, x in world:WaitForChild("Dress"):GetChildren() do
		if x.Name == "KnotCore" then
			table.insert(list, x)
		end
	end
	if you then
		table.insert(list, you)
	end
	params.FilterDescendantsInstances = list
end

function Fx.start()
	folder = Instance.new("Folder")
	folder.Name = "Fx"
	folder.Parent = workspace
	Fx.ignore(nil)
	for _ = 1, 8 do
		table.insert(puffs, puff())
	end
	mouth = Instance.new("Attachment")
	mouth.Name = "Mouth"
	mouth.Parent = workspace.Terrain
	for i = 1, 2 do
		breath[i] = emitter(mouth, { Texture = DUST, Size = seq(0, 0.12, 0.4, 0.55, 1, 1.15), Transparency = seq(0, 1, 0.15, 0.9 - 0.03 * i, 0.6, 0.955, 1, 1), Lifetime = NumberRange.new(0.8, 1.7), Speed = NumberRange.new(1.4, 2.6), Drag = 2.2, SpreadAngle = Vector2.new(9, 9), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-24, 24), Acceleration = Vector3.new(0.35, 0.45, 0.2), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(214, 220, 226)), ZOffset = 0.2 })
	end
end

local function face(normal: Vector3): CFrame
	-- a frame whose Y is the normal, turned at random
	local n = if normal.Magnitude > 0.1 then normal.Unit else Vector3.yAxis
	local x = if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis:Cross(n)
	x = (x - n * x:Dot(n)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, n) * CFrame.Angles(0, random() * 6.283, 0)
end

local function puffAt(at: Vector3, normal: Vector3): Puff
	local p = puffs[nextPuff]
	nextPuff = nextPuff % #puffs + 1
	p.spot.WorldCFrame = CFrame.new(at) * face(normal)
	return p
end

-- A soft cloud and a spray of grit. much: 0..1 and a bit
function Fx.dust(at: Vector3, normal: Vector3, color: Color3, much: number, grit: number?)
	local p = puffAt(at, normal)
	local k = Quality.level.grit
	p.soft.Color = ColorSequence.new(color:Lerp(Color3.fromRGB(168, 164, 156), 0.35))
	p.soft:Emit(math.ceil(much * 7 * k))
	p.grit.Color = ColorSequence.new(color)
	p.grit:Emit(math.ceil((grit or much) * 14 * k))
end

function Fx.sparks(at: Vector3, normal: Vector3, much: number)
	puffAt(at, normal).spark:Emit(math.ceil(much * 16 * Quality.level.grit))
end

-- edge: a sharp one, with three corners
local function bit(edge: boolean): Bit
	local worst: Bit?, age, many = nil, -1, 0
	for _, b in bits do
		if b.edge ~= edge then
			continue
		end
		many += 1
		if not b.live then
			return b
		end
		if b.t > age then
			worst, age = b, b.t
		end
	end
	if many < math.floor(if edge then 12 + 40 * Quality.level.grit else 20 + 50 * Quality.level.grit) then
		local p: BasePart = if edge then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = "Bit"
		ghost(p)
		p.CFrame = AWAY
		p.Parent = folder
		local b: Bit = { edge = edge, part = p, p = Vector3.zero, v = Vector3.zero, r = CFrame.identity, spin = Vector3.zero, t = 0, live = false, rest = false, half = 0.05 }
		table.insert(bits, b)
		return b
	end
	return worst :: Bit
end

-- Loose pieces: splinters, flakes, shards, clods
function Fx.bits(at: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: Vector3, color: Color3, material: Enum.Material, clear: number?, edge: boolean?)
	for _ = 1, math.ceil(n * Quality.level.grit) do
		local b = bit(edge == true)
		local k = 0.45 + random() * 0.9
		local s = Vector3.new(size.X * (0.6 + random() * 0.8), size.Y, size.Z * (0.6 + random() * 0.8)) * k
		b.part.Size = if edge then Vector3.new(max(0.03, s.Y), max(0.05, s.X), max(0.05, s.Z)) else Vector3.new(max(0.05, s.X), max(0.03, s.Y), max(0.05, s.Z)) -- (a wedge is thin the other way)
		b.part.Color = color:Lerp(Color3.new(), random() * 0.25)
		b.part.Material = material
		b.part.Transparency = clear or 0
		local d = dir + Vector3.new(random() - 0.5, random() - 0.35, random() - 0.5) * (2 * spread)
		b.p, b.v = at, (if d.Magnitude > 0.01 then d.Unit else Vector3.yAxis) * speed * (0.4 + random() * 0.8)
		b.r = CFrame.Angles(random() * 6, random() * 6, random() * 6)
		b.spin = Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 34
		b.half = max(0.03, (if edge then b.part.Size.X else b.part.Size.Y) / 2)
		b.t, b.live, b.rest = 0, true, false
	end
end

local function splat(at: Vector3, normal: Vector3, size: number, color: Color3)
	if Settings.blood <= 0 then
		return
	end
	size = min(size, SPLAT_MAX)
	for _, s in splats do
		-- a drop on something still wet is just more of the same
		if s.live and s.t < s.life and (s.at - at).Magnitude < s.size * 0.45 + 0.12 then
			return
		end
	end
	local found: Splat? = splats[nextSplat]
	if not found then
		local p = Instance.new("Part")
		p.Name = "Splat"
		ghost(p)
		p.Transparency = 1
		p.Size = Vector3.new(0.05, 0.04, 0.05)
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Parent = p
		p.Parent = folder
		local new: Splat = { part = p, decal = d, t = 0, life = 0, size = 0, live = false, at = Vector3.zero }
		splats[nextSplat] = new
		found = new
	end
	local s = found :: Splat
	nextSplat = nextSplat % math.floor(MAX_SPLATS * (if Settings.blood < 1 then 0.4 else 1)) + 1
	-- (out in the rain it doesn't get to stay)
	s.t, s.life, s.size, s.live, s.at = 0, SPLAT_LIFE * (0.85 + random() * 0.35) * (1 - 0.7 * (if Fx.wash then Fx.wash(at) else 0)), size, true, at
	s.decal.Texture = SPLATS[random(#SPLATS)]
	s.decal.Color3 = color
	s.decal.Transparency = 0.06
	s.part.Size = Vector3.new(0.1, 0.04, 0.1)
	s.part.CFrame = CFrame.new(at + normal * 0.005) * face(normal)
end

local function drop(at: Vector3, v: Vector3, size: number, color: Color3)
	local d: Drop? = nil
	for _, x in drops do
		if not x.live then
			d = x
			break
		end
	end
	if not d then
		if #drops >= Quality.level.drops then
			return
		end
		local p = Instance.new("Part")
		p.Name = "Drop"
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Glass
		ghost(p)
		p.CFrame = AWAY
		p.Parent = folder
		local n: Drop = { part = p, p = at, v = v, t = 0, size = 0, color = color, live = false }
		table.insert(drops, n)
		d = n
	end
	local x = d :: Drop
	x.p, x.v, x.t, x.size, x.color, x.live = at, v, 0, size, color, true
	x.part.Size = Vector3.one * size
	x.part.Color = color
end

-- Blood leaving a body. much: about 0.3 for a cut, 1 for a full blow. what: fresh, resident, doorman or you
function Fx.blood(at: Vector3, dir: Vector3, much: number, what: string)
	local how = Settings.blood
	local hard = what == "resident" or what == "doorman" or what == "crusted"
	if what == "plate" then
		-- nothing but chalk. Put the blade away
		Fx.dust(at, dir, CHALK, 1.1 * much, 1.3 * much)
		Fx.bits(at, dir, 9 * much, 17, 0.6, Vector3.new(0.2, 0.06, 0.17), CHALK, Enum.Material.Plaster)
		return
	elseif what == "lodger" then
		-- years of wallpaper, and what's under that
		Fx.dust(at, dir, CHALK, 0.7 * much, 1.1 * much)
		Fx.bits(at, dir, 6 * much, 9, 0.9, Vector3.new(0.3, 0.02, 0.2), Color3.fromRGB(176, 160, 124), Enum.Material.Cardboard)
	elseif hard then
		-- they're half stone: more plaster comes off than blood
		Fx.dust(at, dir, CHALK, 0.5 * much, 0.9 * much)
		Fx.bits(at, dir, 5 * much, 15, 0.5, Vector3.new(0.16, 0.05, 0.14), CHALK, Enum.Material.Plaster)
	end
	if how <= 0 then
		return
	end
	local n = (if what == "doorman" then 3 elseif what == "stander" then 5 elseif what == "resident" or what == "lodger" then 7 else 13) * much * how
	local a, b = RED, DARK
	if hard or what == "stander" or what == "lodger" then
		a, b = DARK, THICK
	end
	local slow = if hard then 0.65 else 1
	for _ = 1, math.ceil(n) do
		local d = dir + Vector3.new(random() - 0.5, random() - 0.3, random() - 0.5) * 0.85
		local v = d.Unit * (7 + random() * random() * 26 * much) * slow
		drop(at + Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 0.25, v, (0.05 + random() * 0.09) * (if slow < 1 then 1.35 else 1), a:Lerp(b, random()))
	end
end

-- One drip from your own cuts
function Fx.drip(at: Vector3)
	if Settings.blood > 0 then
		drop(at, Vector3.new((random() - 0.5) * 1.5, -1, (random() - 0.5) * 1.5), 0.07 + random() * 0.04, RED:Lerp(DARK, random()))
	end
end

-- A blow landing on part of the world
function Fx.impact(at: Vector3, normal: Vector3, s: Surfaces.Surface, power: number)
	if Fx.knock then
		Fx.knock(at, normal, power)
	end
	local name = s.name
	if name == "metal" then
		Fx.sparks(at, normal, power)
		Fx.dust(at, normal, s.dust, 0.15 * power, 0.3 * power)
	elseif name == "wood" then
		Fx.dust(at, normal, s.dust, 0.5 * power, 0.7 * power)
		Fx.bits(at, normal, 6 * power, 14, 0.55, Vector3.new(0.09, 0.05, 0.34), Color3.fromRGB(176, 146, 104), Enum.Material.Wood)
	elseif name == "stone" or name == "tile" or name == "asphalt" or name == "gravel" then
		Fx.dust(at, normal, s.dust, 0.8 * power, 1.1 * power)
		Fx.bits(at, normal, 4 * power, 15, 0.55, Vector3.new(0.12, 0.08, 0.12), s.dust, Enum.Material.Slate)
		Fx.sparks(at, normal, 0.25 * power)
	elseif name == "set" then
		Fx.dust(at, normal, CHALK, 1.3 * power, 1.6 * power)
		Fx.bits(at, normal, 11 * power, 17, 0.6, Vector3.new(0.3, 0.1, 0.24), CHALK, Enum.Material.Plaster)
	elseif name == "glass" then
		Fx.bits(at, normal, 9 * power, 12, 0.6, Vector3.new(0.22, 0.03, 0.2), Color3.fromRGB(168, 186, 184), Enum.Material.Glass, 0.45)
	elseif name == "water" then
		Fx.bits(at, Vector3.yAxis, 8 * power, 12, 0.5, Vector3.new(0.09, 0.09, 0.09), Color3.fromRGB(150, 164, 170), Enum.Material.Glass, 0.5)
	elseif name == "cloth" or name == "carpet" then
		Fx.dust(at, normal, s.dust, 0.8 * power, 0.1)
	else
		Fx.dust(at, normal, s.dust, 0.35 * power, 1.1 * power)
		Fx.bits(at, normal, 5 * power, 13, 0.55, Vector3.new(0.14, 0.09, 0.14), s.dust, Enum.Material.Ground)
	end
end

-- A pane going, with the push that broke it
function Fx.pane(cf: CFrame, size: Vector3, push: Vector3)
	local way = if push.Magnitude > 0.05 then push.Unit else cf.LookVector
	local n = math.ceil(26 * Quality.level.grit)
	for _ = 1, n do
		local at = cf * Vector3.new((random() - 0.5) * size.X, (random() - 0.5) * size.Y, 0)
		local k = 0.4 + random()
		Fx.bits(at, way + Vector3.new(0, 0.1, 0), 1, 9, 0.4, Vector3.new(0.5 * k, 0.03, 0.4 * k), Color3.fromRGB(172, 190, 188), Enum.Material.Glass, 0.4, true)
	end
	Fx.dust(cf.Position, way, Color3.fromRGB(200, 205, 204), 0.3, 1.5)
end

-- It goes through you, as if you weren't there: it's you that'd be thrown about
function Fx.clear(p: BasePart)
	local me = game:GetService("Players").LocalPlayer.Character
	for _, name in { "HumanoidRootPart", "Crown" } do
		local r = me and me:FindFirstChild(name)
		if r and r:IsA("BasePart") then
			local c = Instance.new("NoCollisionConstraint")
			c.Part0, c.Part1 = p, r
			c.Parent = p
		end
	end
end

-- The end that broke: it comes away in long splinters, no two the same. way: which end of it that is
local function splinter(p: BasePart, way: number)
	local s = p.Size
	local n = math.clamp(math.ceil(s.Y / 0.34), 2, 6)
	if Quality.index == 1 then
		n = 1
	end
	local high = s.Y / n
	for i = 1, n do
		local long = (0.25 + random() * 0.75) * min(1.1, s.X * 0.3)
		local w = Instance.new("WedgePart")
		w.Name = "Splinter"
		w.Material, w.Color = p.Material, p.Color:Lerp(Color3.fromRGB(176, 146, 104), 0.55) -- (it's paler inside)
		w.Size = Vector3.new(max(0.05, s.Z * (0.5 + 0.45 * random())), high * (0.8 + 0.2 * random()), long)
		w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow, w.Massless = false, false, false, false, true
		w.AudioCanCollide = false
		-- (a wedge is tall at its back and runs out to nothing at its front)
		w.CFrame = p.CFrame * CFrame.new(way * (s.X / 2 + long / 2), -s.Y / 2 + high * (i - 0.5), 0) * CFrame.Angles(0, -way * math.pi / 2, 0) * CFrame.Angles(0, 0, if random() < 0.5 then math.pi else 0)
		w.Parent = p
		local c = Instance.new("WeldConstraint")
		c.Part0, c.Part1 = p, w
		c.Parent = w
	end
end

-- A piece of wood let go of: it really falls
function Fx.fall(from: BasePart?, size: Vector3, cf: CFrame, push: Vector3, broken: boolean, color: Color3?)
	local list = {}
	if broken then
		local a = size.X * (0.35 + random() * 0.3)
		list = { { -size.X / 2 + a / 2, a }, { a / 2, size.X - a } }
	else
		list = { { 0, size.X } }
	end
	for _, l in list do
		local p: BasePart
		if from then
			p = from:Clone()
			p:ClearAllChildren()
		else
			local w = Instance.new("Part")
			w.Material = Enum.Material.Wood
			w.Color = color or Color3.fromRGB(104, 92, 78)
			p = w
		end
		p.Name = "Loose"
		p.Size = Vector3.new(l[2], size.Y, size.Z)
		p.CFrame = cf * CFrame.new(l[1], 0, 0)
		p.Anchored = false
		p.CanCollide, p.CanQuery, p.CanTouch = true, false, false
		p.AudioCanCollide = false
		p.CollisionGroup = "Default"
		p.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.6, 0.15)
		p.Parent = folder
		if broken then
			splinter(p, if l[1] < 0 then 1 else -1)
		end
		Fx.clear(p)
		p.AssemblyLinearVelocity = push * (0.6 + random() * 0.6) + Vector3.new(0, 2 + random() * 4, 0)
		p.AssemblyAngularVelocity = Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 9
		task.delay(9, function()
			if p.Parent then
				p.Anchored = true
				task.delay(26, function()
					p:Destroy()
				end)
			end
		end)
	end
end

-- Breath smoking in the cold
function Fx.breathe(cf: CFrame, much: number, cold: number, vel: Vector3)
	if cold < 0.15 then
		return
	end
	local out = cf * CFrame.new(0, -0.42, -0.55)
	mouth.WorldCFrame = CFrame.fromMatrix(out.Position, out.XVector, (cf.LookVector - cf.UpVector * 0.35).Unit)
	for i, e in breath do
		e.Speed = NumberRange.new(1.2 + 1.6 * much, 2.4 + 2.6 * much)
		e.VelocityInheritance = 0
		e.Acceleration = Vector3.new(0.35, 0.45, 0.2) + vel * 0.6
		e:Emit(math.ceil((if i == 1 then 5 else 3) * (0.4 + much) * cold))
	end
end

local movedParts: { BasePart }, movedTo: { CFrame } = {}, {}

function Fx.step(dt: number)
	table.clear(movedParts)
	table.clear(movedTo)
	local n = 0
	local g = Vector3.new(0, -GRAV * dt, 0)
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, d in drops do
		if d.live then
			d.t += dt
			d.v += g
			d.v *= 1 - 0.9 * dt
			local go = d.v * dt
			local hit = workspace:Raycast(d.p, go, params)
			n += 1
			movedParts[n] = d.part
			if hit then
				d.live = false
				movedTo[n] = AWAY
				if hit.Material ~= Enum.Material.Water then
					splat(hit.Position, hit.Normal, d.size * (5 + min(d.v.Magnitude, 40) * 0.13), d.color)
				end
			elseif d.t > 2.4 then
				d.live = false
				movedTo[n] = AWAY
			else
				d.p += go
				movedTo[n] = CFrame.new(d.p)
			end
		end
	end
	for _, b in bits do
		if b.live and not b.rest then
			b.t += dt
			b.v += g
			local go = b.v * dt
			local hit = workspace:Raycast(b.p, go, params)
			if hit then
				local nrm = hit.Normal
				local into = b.v:Dot(nrm)
				b.v = (b.v - nrm * into * 1.28) * 0.55
				b.spin *= 0.5
				b.p = hit.Position + nrm * b.half
				if b.v.Magnitude < 2.6 and nrm.Y > 0.6 then
					b.rest = true
					b.r = if b.edge then face(nrm) * CFrame.Angles(0, random() * 6.28, math.pi / 2) else face(nrm)
				end
			else
				b.p += go
			end
			if b.spin.Magnitude > 0.1 and not b.rest then
				local a = b.spin * dt
				b.r = CFrame.fromAxisAngle(a.Unit, a.Magnitude) * b.r
			end
			if b.t > 5 then
				b.rest = true
			end
			n += 1
			movedParts[n] = b.part
			-- nothing the size of a thumbnail should ever fill the screen
			movedTo[n] = if (b.p - eye).Magnitude < 1.4 then AWAY else CFrame.new(b.p) * b.r
		elseif b.live then
			b.t += dt
			if b.t > (if b.edge then 40 else 14) then
				b.live = false
				n += 1
				movedParts[n] = b.part
				movedTo[n] = AWAY
			end
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, s in splats do
		if s.live then
			local was = s.t
			s.t += dt
			if was < 0.16 then
				local k = min(1, s.t / 0.16)
				local size = s.size * (0.35 + 0.65 * (1 - (1 - k) * (1 - k)))
				s.part.Size = Vector3.new(size, 0.04, size)
			elseif s.t > s.life then
				local k = (s.t - s.life) / SPLAT_FADE
				s.decal.Transparency = 0.06 + 0.94 * min(1, k)
				if k >= 1 then
					s.live = false
					s.part.CFrame = AWAY
				end
			end
		end
	end
	Fx.wet = max(0, Fx.wet - dt / 60)
end

Fx.CHALK = CHALK

return Fx
