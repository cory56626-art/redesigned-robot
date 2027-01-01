--!strict
-- What becomes of the things that only get thrown once: glass going everywhere, a string of firecrackers jumping about, a tin
-- of nails, and a patch of ground on fire with whatever's walking through it. Only what there is to see and hear of it: the
-- server says who it hurts (Fires, Toss).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Quality = require(script.Parent.Quality)

type Patch = { spot: Part, flames: ParticleEmitter, tongues: ParticleEmitter, smoke: ParticleEmitter, embers: ParticleEmitter, light: PointLight, hiss: any, char: Part, left: number, t: number, seed: number, out: number }
type Lit = { spot: Part, flames: ParticleEmitter, smoke: ParticleEmitter, light: PointLight?, hiss: any, t: number, out: number? }
type Wick = { flame: ParticleEmitter, spark: ParticleEmitter }

local Blaze = { all = {} :: { [number]: Patch }, lit = {} :: { [number]: Lit } }

local WIDE = 4.3
local UP = Vector3.yAxis
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local AMBER = Color3.fromRGB(255, 148, 60)
local HOT = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 130)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 132, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 40, 14)) })
local SOOT = ColorSequence.new(Color3.fromRGB(38, 35, 33), Color3.fromRGB(82, 80, 78))
local random, clamp, min, max, exp = math.random, math.clamp, math.min, math.max, math.exp
local folder: Folder
local clock = 0
local flashes: { { light: PointLight, spot: Part, t: number, much: number, long: number } } = {}

local function part(size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = "Blaze"
	p.Anchored, p.Transparency, p.Size = true, 1, size
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = folder
	return p
end

local function lamp(on: Instance, range: number): PointLight
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = AMBER, range, 0
	l.Shadows = Quality.level.shadows
	l.Parent = on
	return l
end

-- Light, and then not
local function flash(at: Vector3, range: number, much: number, long: number)
	local s = part(Vector3.one * 0.2)
	s.CFrame = CFrame.new(at)
	local l = lamp(s, range)
	l.Shadows = false
	l.Brightness = much
	table.insert(flashes, { light = l, spot = s, t = 0, much = much, long = long })
end

-- The rag in the neck of it, or the fuse: something to see it by on the way over
function Blaze.wick(on: BasePart, rag: boolean): Wick
	local top = Instance.new("Attachment")
	top.Position = UP * on.Size.Y * 0.5
	top.Parent = on
	local k = Quality.level.grit
	return {
		flame = Fx.emitter(top, { Texture = FIRE, Enabled = rag, Rate = 34 * k, Size = Fx.seq(0, 0.34, 0.4, 0.5, 1, 0.1), Transparency = Fx.seq(0, 0.4, 0.6, 0.55, 1, 1), Lifetime = NumberRange.new(0.16, 0.36), Speed = NumberRange.new(1, 2.4), Rotation = NumberRange.new(0, 360), SpreadAngle = Vector2.new(20, 20), Acceleration = UP * 6, LightInfluence = 0, LightEmission = 0.9, Brightness = 2.4, Color = HOT }),
		spark = Fx.emitter(top, { Texture = SPARK, Enabled = not rag, Rate = 50 * k, Size = Fx.seq(0, 0.12, 1, 0.02), Transparency = Fx.seq(0, 0, 1, 1), Lifetime = NumberRange.new(0.1, 0.35), Speed = NumberRange.new(3, 9), Drag = 2, SpreadAngle = Vector2.new(60, 60), Acceleration = UP * -20, LightInfluence = 0, LightEmission = 1, Brightness = 5, Color = ColorSequence.new(Color3.fromRGB(255, 220, 160), Color3.fromRGB(255, 120, 40)) }),
	}
end

-- Glass, all over the place
function Blaze.smash(at: Vector3, kind: string)
	local green = kind == "bottle"
	Ear.play("HitGlass", at, { vol = if green then 1 else 0.8, pitch = if green then 1.12 else 1 })
	Fx.bits(at, UP, 16, 13, 0.9, Vector3.new(0.17, 0.03, 0.13), if green then Color3.fromRGB(96, 142, 104) else Color3.fromRGB(196, 206, 198), Enum.Material.Glass, 0.35)
	Fx.dust(at, UP, Color3.fromRGB(170, 176, 170), 0.35, 0.7)
	if not green then
		Fx.bits(at, UP, 3, 8, 0.8, Vector3.new(0.2, 0.05, 0.2), Color3.fromRGB(120, 116, 108), Enum.Material.Metal)
	end
	local d = (at - Body.feet).Magnitude
	if d < 22 then
		Haptics.play("tap", clamp(1.1 - d / 24, 0.2, 1))
	end
end

-- One firecracker, or two or three of them close together
function Blaze.pop(at: Vector3)
	for i = 1, random(1, 3) do
		local off = Vector3.new(random() - 0.5, 0.3 + random() * 0.8, random() - 0.5) * 1.3
		task.delay((i - 1) * (0.05 + random() * 0.06), function()
			Ear.play("Shot38", at + off, { vol = 0.3 + 0.14 * random(), pitch = 1.75 + 0.5 * random(), hush = true, far = 260 })
			Fx.sparks(at + off, UP, 0.7)
			flash(at + off, 13, 3.4, 0.08)
			if i == 1 then
				Fx.dust(at + off, UP, Color3.fromRGB(186, 180, 172), 0.45, 0.1)
				Fx.bits(at + off, UP, 2, 9, 0.9, Vector3.new(0.09, 0.03, 0.06), Color3.fromRGB(150, 34, 26), Enum.Material.Fabric)
			end
		end)
	end
	local d = (at - Body.feet).Magnitude
	if d < 16 then
		Haptics.play("press", clamp(1.2 - d / 16, 0.2, 1))
	end
end

-- And the tin of nails
function Blaze.blast(at: Vector3)
	local eye = Body.cf.Position
	local d = (at - eye).Magnitude
	Ear.play("Shot12", at, { vol = 1, pitch = 0.62, hush = true })
	Ear.play("Shot12", at, { vol = 0.7, pitch = 0.44, delay = 0.02, hush = true })
	Ear.play("Thunder", at, { vol = 0.35, pitch = 1.5, delay = 0.05, hush = true, near = 40, far = 900 })
	Ear.play("BoardBreak", at, { vol = 0.6, pitch = 0.8, delay = 0.06, hush = true })
	flash(at + UP * 1.5, 46, 9, 0.22)
	for i = 1, 3 do
		local a = i * 2.1 + random()
		Fx.dust(at + Vector3.new(math.cos(a) * 1.4, 0.4 + 0.5 * i, math.sin(a) * 1.4), UP, Color3.fromRGB(74, 68, 62), 2.4, 1.6)
	end
	Fx.sparks(at + UP * 0.5, UP, 3)
	Fx.sparks(at + UP * 1.2, UP, 3)
	Fx.bits(at + UP * 0.4, UP, 20, 34, 0.95, Vector3.new(0.05, 0.05, 0.3), Color3.fromRGB(126, 122, 116), Enum.Material.Metal)
	Fx.bits(at + UP * 0.4, UP, 6, 20, 0.9, Vector3.new(0.3, 0.04, 0.24), Color3.fromRGB(140, 140, 134), Enum.Material.Metal)
	-- nails, in whatever's round it
	for _ = 1, math.ceil(9 * Quality.level.grit) do
		local a, up = random() * 6.283, random() * 0.7 - 0.12
		local dir = Vector3.new(math.cos(a), up, math.sin(a)) * 16
		local hit = workspace:Raycast(at + UP * 0.8, dir, Fx.params)
		if hit then
			Fx.dust(hit.Position, hit.Normal, hit.Instance.Color, 0.3, 0.5)
			if random() < 0.4 then
				Ear.play("BulletWood", hit.Position, { vol = 0.25, pitch = 1.3, hush = true })
			end
		end
	end
	local k = clamp(1.25 - d / 60, 0, 1)
	if k > 0 then
		Body.jolt((0.8 + random()) * 2.4 * k, (random() - 0.5) * 3 * k, (random() - 0.5) * 3 * k)
		Haptics.play("shot", max(0.25, k))
	end
	if d < 26 then
		Ear.ring = max(Ear.ring, 1.1 - d / 34)
	end
end

-- White-hot steel, coming down and going everywhere. wide: how far it got
function Blaze.burst(at: Vector3, wide: number)
	local d = (at - Body.cf.Position).Magnitude
	Ear.play("Shot12", at, { vol = 0.9, pitch = 0.55, hush = true })
	Ear.play("WhooshHeavy", at, { vol = 1, pitch = 0.5, hush = true })
	Ear.play("FlareStrike", at, { vol = 1, pitch = 0.5, delay = 0.03, hush = true })
	flash(at + UP * 1.5, 44, 8, 0.45)
	local k = Quality.level.grit
	local spot = part(Vector3.new(wide * 0.9, 1, wide * 0.9))
	spot.CFrame = CFrame.new(at + UP * 0.6)
	local flames = Fx.emitter(spot, { Texture = FIRE, Rate = 0, Enabled = false, Size = Fx.seq(0, 1.6, 0.2, 4.6, 1, 1.2), Transparency = Fx.seq(0, 0.5, 0.15, 0.25, 0.6, 0.6, 1, 1), Lifetime = NumberRange.new(0.25, 0.65),
		Speed = NumberRange.new(wide * 0.5, wide * 1.1), SpreadAngle = Vector2.new(80, 80), Drag = 4, Rotation = NumberRange.new(-180, 180), LightEmission = 0.9, LightInfluence = 0, Color = HOT })
	local embers = Fx.emitter(spot, { Texture = SPARK, Rate = 0, Enabled = false, Size = Fx.seq(0, 0.22, 1, 0.03), Transparency = Fx.seq(0, 0, 0.7, 0.2, 1, 1), Lifetime = NumberRange.new(0.5, 1.4),
		Speed = NumberRange.new(12, 34), SpreadAngle = Vector2.new(75, 75), Acceleration = Vector3.new(0, -26, 0), Drag = 1.2, LightEmission = 1, LightInfluence = 0, Color = HOT })
	local smoke = Fx.emitter(spot, { Texture = Fx.DUST, Rate = 0, Enabled = false, Size = Fx.seq(0, 2, 1, 7), Transparency = Fx.seq(0, 1, 0.1, 0.6, 1, 1), Lifetime = NumberRange.new(1.2, 2.4),
		Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(70, 70), Drag = 2, Color = SOOT })
	flames:Emit(math.ceil(34 * k))
	embers:Emit(math.ceil(60 * k))
	smoke:Emit(math.ceil(12 * k))
	task.delay(2.6, function()
		spot:Destroy()
	end)
	local near = clamp(1.2 - d / 55, 0, 1)
	if near > 0 then
		Body.jolt((0.6 + random()) * 1.8 * near, (random() - 0.5) * 2 * near, (random() - 0.5) * 2 * near)
		Haptics.play("shot", max(0.25, near))
	end
end

-- at: where; nothing, and it's gone out. left: how long it'll burn
function Blaze.told(id: number, at: Vector3?, left: number)
	local old = Blaze.all[id]
	if not at then
		if old then
			old.left = 0
		end
		return
	elseif old then
		return
	end
	local k = Quality.level.grit
	local spot = part(Vector3.new(WIDE * 1.5, 0.3, WIDE * 1.5))
	spot.CFrame = CFrame.new(at + UP * 0.2)
	local still: { [string]: any } = { Rotation = NumberRange.new(-14, 14), LightInfluence = 0, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, EmissionDirection = Enum.NormalId.Top }
	local function with(x: { [string]: any }): { [string]: any }
		for n, v in still do
			if x[n] == nil then
				x[n] = v
			end
		end
		return x
	end
	local flames = Fx.emitter(spot, with({ Texture = FIRE, Rate = 62 * k, Size = Fx.seq(0, 0.7, 0.25, 1.9, 1, 0.35), Transparency = Fx.seq(0, 1, 0.1, 0.3, 0.6, 0.5, 1, 1), Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(1.6, 4.2), SpreadAngle = Vector2.new(9, 9), Acceleration = Vector3.new(0.5, 5, 0.3), LightEmission = 0.75, Brightness = 2.2, Color = HOT }))
	local tongues = Fx.emitter(spot, with({ Texture = FIRE, Rate = 15 * k, Size = Fx.seq(0, 1.2, 0.3, 3.1, 1, 0.5), Squash = Fx.seq(0, 0.2, 1, 1.1), Transparency = Fx.seq(0, 1, 0.12, 0.42, 0.6, 0.62, 1, 1), Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(6, 6), Acceleration = Vector3.new(0.8, 6, 0.4), LightEmission = 0.8, Brightness = 1.9, Color = HOT }))
	local smoke = Fx.emitter(spot, with({ Texture = Fx.DUST, Rate = 9 * k, Size = Fx.seq(0, 1.2, 0.4, 3.4, 1, 6.5), Transparency = Fx.seq(0, 1, 0.12, 0.6, 0.6, 0.82, 1, 1), Lifetime = NumberRange.new(1.8, 3.4), Speed = NumberRange.new(4, 7), Drag = 0.6, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35), SpreadAngle = Vector2.new(12, 12), Acceleration = Vector3.new(1.2, 2.4, 0.6), LightInfluence = 0.8, LightEmission = 0, Color = SOOT, ZOffset = -0.6 }))
	local embers = Fx.emitter(spot, with({ Texture = SPARK, Rate = 16 * k, Size = Fx.seq(0, 0.1, 1, 0.03), Transparency = Fx.seq(0, 0, 0.8, 0.2, 1, 1), Lifetime = NumberRange.new(0.6, 1.6), Speed = NumberRange.new(5, 11), Drag = 1.1, SpreadAngle = Vector2.new(24, 24), Acceleration = Vector3.new(1.5, 3, 0.8), LightEmission = 1, Brightness = 5, Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), Color3.fromRGB(255, 84, 26)) }))
	-- what it leaves on the ground
	local char = part(Vector3.new(WIDE * 2.3, 0.05, WIDE * 2.3))
	char.CFrame = CFrame.new(at + UP * 0.05) * CFrame.Angles(0, random() * 6.28, 0)
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Color3, d.Transparency = Enum.NormalId.Top, Fx.DUST, Color3.fromRGB(14, 12, 11), 1
	d.Parent = char
	-- up it goes
	flames:Emit(math.ceil(34 * k))
	tongues:Emit(math.ceil(16 * k))
	embers:Emit(math.ceil(20 * k))
	flash(at + UP * 2, 34, 4.5, 0.35)
	Ear.play("WhooshHeavy", at, { vol = 1, pitch = 0.55 })
	Ear.play("FlareStrike", at, { vol = 0.7, pitch = 0.6 })
	local far = (at - Body.feet).Magnitude
	if far < 24 then
		Haptics.play("knock", clamp(1.1 - far / 26, 0.2, 1))
	end
	Blaze.all[id] = {
		spot = spot, flames = flames, tongues = tongues, smoke = smoke, embers = embers, light = lamp(spot, 30), char = char,
		hiss = Ear.loop("FlareBurn", at + UP, { vol = 0.85, pitch = 0.5, fade = 0.2, near = 9, far = 130 }), left = left, t = 0, seed = random() * 100, out = 0,
	}
end

-- One of them's caught, or it's burnt itself out
function Blaze.caught(id: number, on: boolean)
	local l = Blaze.lit[id]
	if not on then
		if l and not l.out then
			l.out = 0
		end
		return
	elseif l then
		l.out = nil
		return
	end
	local at = Herd.chest(id)
	if not at then
		return
	end
	local n = 0
	for _ in Blaze.lit do
		n += 1
	end
	local k = Quality.level.grit
	local spot = part(Vector3.new(1.5, 3.4, 1.2))
	spot.CFrame = CFrame.new(at)
	Blaze.lit[id] = {
		spot = spot, t = 0, out = nil,
		flames = Fx.emitter(spot, { Texture = FIRE, Rate = 48 * k, Size = Fx.seq(0, 0.6, 0.3, 1.35, 1, 0.25), Transparency = Fx.seq(0, 1, 0.1, 0.36, 0.6, 0.56, 1, 1), Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(1, 3), Rotation = NumberRange.new(-20, 20), SpreadAngle = Vector2.new(16, 16), Acceleration = UP * 8, LightInfluence = 0, LightEmission = 0.75, Brightness = 2.2, Color = HOT }),
		smoke = Fx.emitter(spot, { Texture = Fx.DUST, Rate = 7 * k, Size = Fx.seq(0, 0.8, 1, 3.6), Transparency = Fx.seq(0, 1, 0.15, 0.66, 1, 1), Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 4), Rotation = NumberRange.new(0, 360), SpreadAngle = Vector2.new(14, 14), Acceleration = Vector3.new(0.8, 3, 0.4), LightInfluence = 0.8, Color = SOOT, ZOffset = -0.4 }),
		light = if n < 3 then lamp(spot, 17) else nil, -- (no more than three of them throwing light about)
		hiss = Ear.loop("FlareBurn", at, { vol = 0.4, pitch = 0.62, fade = 0.15 }),
	}
end

function Blaze.near(at: Vector3): number
	local best = 999
	for _, b in Blaze.all do
		if b.left > 0 then
			best = min(best, ((b.spot.Position - at) * Vector3.new(1, 0, 1)).Magnitude)
		end
	end
	return best
end

function Blaze.start()
	folder = workspace:WaitForChild("Fx") :: Folder
end

function Blaze.step(dt: number)
	clock += dt
	for i = #flashes, 1, -1 do
		local f = flashes[i]
		f.t += dt
		if f.t > f.long then
			f.spot:Destroy()
			table.remove(flashes, i)
		else
			f.light.Brightness = f.much * (1 - f.t / f.long)
		end
	end
	for id, b in Blaze.all do
		b.t += dt
		b.left -= dt
		local on = b.left > 0
		-- it spreads, and then towards the end there's less and less of it
		local k = min(1, 0.45 + b.t * 1.4) * clamp(b.left / 2 + 0.15, 0, 1)
		b.flames.Enabled, b.tongues.Enabled, b.smoke.Enabled, b.embers.Enabled = on, on and b.left > 1, on, on
		local g = Quality.level.grit
		b.flames.Rate, b.tongues.Rate, b.embers.Rate = 62 * k * g, 15 * k * g, 16 * k * g
		b.light.Brightness = 2.9 * k * (0.8 + 0.4 * Hash.wander(clock * 9, b.seed))
		b.light.Range = 24 + 8 * k
		local mark = b.char:FindFirstChildOfClass("Decal")
		if on then
			b.hiss:set(0.35 + 0.5 * k)
			if mark then
				mark.Transparency = max(0.3, 1 - b.t * 0.35)
			end
		else
			if b.out == 0 then
				b.hiss:stop(0.6)
				b.light.Enabled = false
			end
			b.out += dt
			if mark and b.out > 25 then
				mark.Transparency = min(1, 0.3 + (b.out - 25) / 8)
			end
			if b.out > 34 then
				b.spot:Destroy()
				b.char:Destroy()
				Blaze.all[id] = nil
			end
		end
	end
	for id, l in Blaze.lit do
		l.t += dt
		local at = Herd.chest(id)
		if at then
			l.spot.CFrame = CFrame.new(at - UP * 0.7)
			l.hiss:set(nil, nil, at)
		elseif not l.out then
			l.out = 0
		end
		if l.light then
			l.light.Brightness = (if l.out then 0 else 1.7) * (0.8 + 0.4 * Hash.wander(clock * 11, id * 7.3))
		end
		local on = l.out == nil
		l.flames.Enabled, l.smoke.Enabled = on, on
		if l.out then
			if l.out == 0 then
				l.hiss:stop(0.4)
			end
			l.out = (l.out :: number) + dt
			if (l.out :: number) > 2 then
				l.spot:Destroy()
				Blaze.lit[id] = nil
			end
		end
	end
end

return Blaze
