--!strict
-- What a gun going off looks and sounds like, whoever's holding it: the flash, the smoke, what's thrown out of it, and
-- the mark on whatever it ended up in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Guns = require(Shared:WaitForChild("Guns"))
local Land = require(Shared:WaitForChild("Land"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Quality = require(script.Parent.Quality)
local Tide = require(script.Parent.Tide)

local Shots = {}

type Case = { part: BasePart, p: Vector3, v: Vector3, r: CFrame, spin: Vector3, t: number, half: number, rest: boolean, hull: boolean, rung: boolean }
type Hole = { part: BasePart, t: number }

-- how big the flash is, how bright, how far off it lights things, how much smoke
local LOOKS: { [string]: { number } } = { gun38 = { 1.05, 5, 26, 1 }, gun12 = { 1.9, 8, 36, 2.2 }, rifle = { 1.5, 7, 34, 1.5 }, pipe38 = { 1.35, 6, 28, 2.6 }, flaregun = { 1.2, 6, 30, 1.6 }, nailgun = { 0.05, 0.2, 4, 0.12 }, lever = { 1.25, 6, 30, 1.2 } }
local FLASHES = { "rbxassetid://91776647415725", "rbxassetid://140425466728128" }
local HOLES, HOLE_LIFE, CASE_LIFE = 24, 45, 7
local GRAV = 52
local UP = Vector3.yAxis
local random, min, max = math.random, math.min, math.max

type Muzzle = { spot: Attachment, light: PointLight, flames: { ParticleEmitter }, smoke: ParticleEmitter, drift: ParticleEmitter, t: number, bright: number }
local muzzles: { Muzzle } = {}
local nextOne = 1
local cases: { Case } = {}
local spare: { [string]: { BasePart } } = {}
local holes: { Hole } = {}
local nextHole = 1
local folder: Instance
local kit: any

local function quiet(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.AudioCanCollide = false
end

function Shots.start()
	folder = workspace:WaitForChild("Fx")
	kit = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
	for i = 1, 3 do
		local spot = Instance.new("Attachment")
		spot.Name = "Muzzle"
		spot.Parent = workspace.Terrain
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Enabled, light.Shadows = Color3.fromRGB(255, 186, 112), 0, false, false
		light.Parent = spot
		local flames = {}
		for _, picture in FLASHES do
			table.insert(flames, Fx.emitter(spot, { Texture = picture, Size = Fx.seq(0, 0.7, 0.35, 1, 1, 0.8), Transparency = Fx.seq(0, 0, 0.5, 0.1, 1, 1), Lifetime = NumberRange.new(0.05, 0.065), Speed = NumberRange.new(0, 0), Rotation = NumberRange.new(0, 360), LightEmission = 1, LightInfluence = 0, Brightness = 2.4, ZOffset = 0.3, LockedToPart = true }))
		end
		muzzles[i] = {
			spot = spot, light = light, flames = flames, t = 1, bright = 0,
			smoke = Fx.emitter(spot, { Texture = Fx.DUST, Size = Fx.seq(0, 0.3, 0.25, 1.1, 1, 2.8), Transparency = Fx.seq(0, 0.76, 0.2, 0.84, 0.6, 0.94, 1, 1), Lifetime = NumberRange.new(0.5, 1.2), Speed = NumberRange.new(6, 16), Drag = 6, SpreadAngle = Vector2.new(9, 9), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Acceleration = Vector3.new(2.4, 1.6, 0.8), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(196, 194, 188)), EmissionDirection = Enum.NormalId.Front }),
			drift = Fx.emitter(spot, { Texture = Fx.DUST, Size = Fx.seq(0, 0.08, 1, 0.75), Transparency = Fx.seq(0, 1, 0.12, 0.84, 0.6, 0.93, 1, 1), Lifetime = NumberRange.new(0.9, 1.9), Speed = NumberRange.new(0.2, 0.7), Drag = 1.5, SpreadAngle = Vector2.new(30, 30), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), Acceleration = Vector3.new(0.4, 1.3, 0.2), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(190, 190, 186)) }),
		}
	end
	for i = 1, HOLES do
		local p = Instance.new("Part")
		p.Name = "Hole"
		p.Shape = Enum.PartType.Cylinder
		quiet(p)
		p.Material, p.Color, p.Transparency = Enum.Material.SmoothPlastic, Color3.fromRGB(17, 15, 13), 1
		p.Size = Vector3.new(0.02, 0.1, 0.1)
		p.CFrame = CFrame.new(0, -240, 0)
		p.Parent = folder
		holes[i] = { part = p, t = 1e9 }
	end
end

-- What answers it: the trees, the street, the water, or the four walls
local function answer(at: Vector3, inside: boolean, far: number, big: number)
	local name = if inside then "TailRoom" else ({ woods = "TailWoods", town = "TailTown", slip = "TailOpen", point = "TailOpen" } :: { [string]: string })[Land.country(at)] or "TailWoods"
	Ear.play(name, if far < 12 then nil else at, { vol = big * (if inside then 0.9 else 1), delay = if inside then 0.01 else 0.06, hush = true })
end

-- at: the end of the barrel, pointing the way it went. mine: it's in your own hands
function Shots.bang(what: string, at: CFrame, mine: boolean, inside: boolean, suppressed: boolean?)
	if what=="hedger" then what="gun12" end
	local g = Guns.all[what]
	local look = LOOKS[what]
	if not g or not look then
		return
	end
	local m = muzzles[nextOne]
	nextOne = nextOne % #muzzles + 1
	m.spot.WorldCFrame = at * CFrame.new(0, 0, -0.12 * look[1])
	local far = (at.Position - Body.cf.Position).Magnitude
	if far < 500 then
		local f = m.flames[random(#m.flames)]
		local s = (if suppressed then .25 else 1) * look[1] * (0.85 + 0.3 * random())
		f.Size = Fx.seq(0, 0.75 * s, 0.35, 1.15 * s, 1, 0.8 * s)
		f:Emit(1)
		m.light.Range, m.bright, m.t = look[3], look[2] * (0.85 + 0.3 * random()), 0
		m.light.Brightness, m.light.Enabled = m.bright, true
		-- (not so much of your own that you can't see what you've done)
		m.smoke:Emit(math.ceil((if mine then 1.6 else 5) * look[4] * Quality.level.grit))
		if mine then
			m.drift:Emit(math.ceil(1.4 * look[4] * Quality.level.grit))
		end
	end
	local name = ({ gun38 = "Shot38", gun12 = "Shot12", rifle = "ShotRifle", pipe38 = "ShotPipe", flaregun = "ShotFlare", nailgun = "ShotNail", lever = "Shot38" } :: { [string]: string })[what]
	if suppressed then
		if far < 150 then Ear.play(name, if mine then nil else at.Position, { dry = mine, vol = .32, pitch = .82 }) end
	elseif what == "nailgun" then
		-- (it's a cough and a clack, and nothing answers it)
		if far < 160 then Ear.play(name, if mine then nil else at.Position, { dry = mine }) end
	elseif mine then
		Ear.play(name, nil, { dry = true, pitch = if what == "lever" then 0.93 else nil }) -- (it's a longer barrel)
		answer(at.Position, inside, 0, 1)
	elseif far < 190 then
		Ear.play(name, at.Position, { pitch = if what == "lever" then 0.93 else nil })
		answer(at.Position, inside, far, 0.8)
	else
		Ear.play("ShotFar", at.Position, { pitch = if g.fore == nil then 1.08 elseif what == "gun12" then 0.96 else 0.9 })
	end
end

-- Whatever's come out of it, and where it's off to
function Shots.throw(mesh: string, at: CFrame, v: Vector3)
	local list = spare[mesh] or {}
	spare[mesh] = list
	local p = table.remove(list)
	if not p then
		local from = kit:FindFirstChild(mesh)
		if not from then
			return
		end
		p = from:Clone() :: BasePart
		quiet(p :: BasePart)
	end
	local part = p :: BasePart
	part.Name = mesh
	part.Parent = folder
	table.insert(cases, { part = part, p = at.Position, v = v, r = at.Rotation, spin = Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 30, t = 0, half = min(part.Size.X, part.Size.Y) / 2, rest = false, hull = mesh == "shell12", rung = false })
	if #cases > 14 then
		local old = table.remove(cases, 1) :: Case
		old.part.Parent = nil
		table.insert(spare[old.part.Name], old.part)
	end
end

function Shots.hole(at: Vector3, normal: Vector3, size: number)
	local h = holes[nextHole]
	nextHole = nextHole % HOLES + 1
	h.t = 0
	h.part.Size = Vector3.new(0.02, size, size)
	h.part.CFrame = CFrame.lookAlong(at + normal * 0.004, normal) * CFrame.Angles(0, math.pi / 2, 0)
	h.part.Transparency = 0.12
end

-- What it did to whatever wasn't alive. wide: how big a hole it makes; much: how hard it hit
function Shots.met(at: Vector3, normal: Vector3, on: BasePart, material: Enum.Material, wide: number, much: number, loud: boolean)
	local surface = Surfaces.of(material, on)
	Fx.impact(at, normal, surface, much)
	if on.Name ~= "Terrain" and on.Name ~= "KnotCore" and surface.name ~= "glass" and surface.soft < 0.6 then
		Shots.hole(at, normal, wide)
	end
	if loud then
		local name = surface.name
		Ear.play(if name == "wood" then "BulletWood" elseif name == "metal" then "BulletMetal" elseif surface.soft > 0.4 then "BulletDirt" elseif name == "glass" then "HitGlass" else "BulletStone", at, {})
		if (name == "metal" or name == "stone" or name == "asphalt" or name == "tile") and random() < 0.4 then
			Ear.play("Ricochet", at, { delay = 0.03 })
		end
	end
end

-- Into the water: somewhere along there it went under
function Shots.splash(from: Vector3, to: Vector3, much: number): boolean
	if Tide.over(to) <= 0 or Tide.over(from) > 0 then
		return false
	end
	local a, b = 0, 1
	for _ = 1, 9 do
		local m = (a + b) / 2
		if Tide.over(from:Lerp(to, m)) > 0 then
			b = m
		else
			a = m
		end
	end
	local at = from:Lerp(to, b)
	if (at - Body.cf.Position).Magnitude < 220 then
		Tide.splash(at, much)
		Ear.play("Splash", at, { vol = 0.5, pitch = 1.3 })
	end
	return true
end

-- Somebody else's. hand: their wrist, whichever of them it was; way: which way it went; ends: where it finished up
function Shots.theirs(what: string, hand: CFrame, way: Vector3, ends: { Vector3 }, inside: boolean, suppressed: boolean?, left: boolean?)
	local g = Guns.all[what]
	if not g then
		return
	end
	local at = (hand * Guns.wrist(g, if left then "L" else "R"):Inverse() * CFrame.new(g.muzzle)).Position
	Shots.bang(what, CFrame.lookAlong(at, way), false, inside, suppressed)
	if g.fore then
		local side = way:Cross(UP)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		local pump, lever = g.works == "pump", g.works == "lever"
		task.delay(0.3, function()
			Ear.play(if pump then "PumpBack" elseif lever then "LeverDown" else "BoltBack", at, {})
			Ear.play(if pump then "PumpOn" elseif lever then "LeverUp" else "BoltOn", at, { delay = if pump then 0.2 elseif lever then 0.14 else 0.34 })
			Shots.throw(if what == "gun12" or what=="hedger" then "shell12" elseif lever then "case38" else "case762", CFrame.lookAlong(at - way * 2, way), side * (6 + 3 * random()) + UP * 7)
		end)
	end
	for i, to in ends do
		if i > 6 then
			break
		end
		if not Shots.splash(at, to, 0.12) and (to - Body.cf.Position).Magnitude < 160 then
			local hit = if g.fire then nil else Body.cast(to - way * 0.8, way * 1.6)
			if hit then
				Shots.met(hit.Position, hit.Normal, hit.Instance, hit.Material, 0.09, if #ends > 1 then 0.35 else 0.7, i == 1)
			end
		end
	end
end

function Shots.step(dt: number)
	for _, m in muzzles do
		if m.light.Enabled then
			m.t += dt
			local k = max(0, 1 - m.t / 0.085)
			m.light.Brightness = m.bright * k
			m.light.Enabled = k > 0
		end
	end
	for i = #cases, 1, -1 do
		local c = cases[i]
		c.t += dt
		if c.t > CASE_LIFE then
			c.part.Parent = nil
			table.insert(spare[c.part.Name], c.part)
			table.remove(cases, i)
		elseif not c.rest then
			c.v -= UP * GRAV * dt
			local d = c.v * dt
			local hit = workspace:Raycast(c.p, d + d.Unit * c.half, Fx.params)
			if hit then
				local n = hit.Normal
				local into = -c.v:Dot(n)
				c.p = hit.Position + n * c.half
				if into > 3 and not c.rung then
					-- (once: the bouncing and the rolling that come after are in it)
					c.rung = true
					local surface = Surfaces.of(hit.Material, hit.Instance)
					Ear.play((if c.hull then "Hull" else "Case") .. (if surface.soft > 0.4 then "Soft" else "Drop"), c.p, { vol = min(1, into / 16) })
				end
				c.v = (c.v + n * into) * 0.62 + n * into * (if c.hull then 0.22 else 0.38)
				c.spin *= 0.6
				if into < 2.4 and n.Y > 0.6 then
					-- on its side, and that's where it stays
					c.rest = true
					local along = c.r.LookVector - n * c.r.LookVector:Dot(n)
					c.r = CFrame.lookAlong(Vector3.zero, if along.Magnitude > 0.05 then along.Unit else n:Cross(Vector3.xAxis).Unit, n)
				end
			else
				c.p += d
				c.r = CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt) * c.r
			end
			c.part.CFrame = CFrame.new(c.p) * c.r
		end
	end
	for _, h in holes do
		if h.t < HOLE_LIFE then
			h.t += dt
			if h.t > HOLE_LIFE - 3 then
				h.part.Transparency = min(1, 0.12 + 0.88 * (h.t - HOLE_LIFE + 3) / 3)
			end
		end
	end
end

return Shots
