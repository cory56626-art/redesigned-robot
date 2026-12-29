--!strict
-- Red light. Yours is in your left hand and a friend's in theirs, until somebody throws it. The fire, the smoke, the hiss
-- and what it does to everything round it belong to the stick, wherever that's got to.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Flight = require(Shared:WaitForChild("Flight"))
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Sea = require(Shared:WaitForChild("Sea"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Interact = require(script.Parent.Interact)
local Others = require(script.Parent.Others)
local Quality = require(script.Parent.Quality)
local Tide = require(script.Parent.Tide)
local Worn = require(script.Parent.Worn)

type One = {
	id: number, by: Player, left: number, age: number, -- seconds it's still got, and since the cap came off
	stick: BasePart, tip: Part, light: PointLight, smoke: ParticleEmitter, spark: ParticleEmitter, glow: ParticleEmitter,
	hiss: any?, path: Flight.Path?, t: number, arc: number, at: CFrame, off: Vector3, spin: number, wet: boolean, gone: number,
}

local Flares = { mine = nil :: One?, all = {} :: { [number]: One }, count = 0 }

local TAKES = 0.4 -- how long the cap takes to catch
local UP = Vector3.yAxis
local RED = Color3.fromRGB(255, 62, 40)
local max, min, clamp, sin = math.max, math.min, math.clamp, math.sin
local clock = 0
local folder: Folder
local LOCAL = Players.LocalPlayer
local throwIn: number? = nil
local lightWas = false

local function still(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
end

local function make(id: number, by: Player, left: number, age: number): One
	local kit = (ReplicatedStorage :: any).Kit.Props
	local stick = kit.flare:Clone() :: BasePart
	still(stick)
	stick.Parent = folder
	local tip = Instance.new("Part")
	tip.Name = "Flare"
	tip.Shape = Enum.PartType.Ball
	tip.Size = Vector3.one * 0.23
	tip.Material = Enum.Material.Neon
	tip.Color = Color3.fromRGB(255, 176, 150)
	tip.Transparency = 1
	still(tip)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = RED, 34, 0
	light.Shadows = Quality.level.shadows
	light.Parent = tip
	local k = Quality.level.grit
	local smoke = Fx.emitter(tip, { Texture = Fx.DUST, Rate = 15 * k, Size = Fx.seq(0, 0.35, 0.25, 1.1, 1, 4.2), Transparency = Fx.seq(0, 1, 0.06, 0.62, 0.45, 0.84, 1, 1), Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(2.2, 4.4), Drag = 1.1, SpreadAngle = Vector2.new(16, 16), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Acceleration = Vector3.new(1.1, 2, 0.5), LightInfluence = 0.55, LightEmission = 0.12, Color = ColorSequence.new(Color3.fromRGB(214, 92, 74), Color3.fromRGB(110, 92, 92)) })
	local spark = Fx.emitter(tip, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 46 * k, Size = Fx.seq(0, 0.13, 1, 0.02), Transparency = Fx.seq(0, 0, 1, 1), Lifetime = NumberRange.new(0.12, 0.5), Speed = NumberRange.new(5, 14), Drag = 1.6, SpreadAngle = Vector2.new(38, 38), Acceleration = Vector3.new(0, -34, 0), LightInfluence = 0, LightEmission = 1, Brightness = 5, Color = ColorSequence.new(Color3.fromRGB(255, 208, 170), Color3.fromRGB(255, 66, 30)) })
	-- what it does to the air: that's all there is to see of one a long way off
	local glow = Fx.emitter(tip, { Texture = Fx.DUST, Rate = 7, Size = Fx.seq(0, 7, 1, 8.5), Transparency = Fx.seq(0, 1, 0.3, 0.9, 0.7, 0.9, 1, 1), Lifetime = NumberRange.new(0.5, 0.7), Speed = NumberRange.new(0, 0), Rotation = NumberRange.new(0, 360), LockedToPart = true, LightInfluence = 0, LightEmission = 1, Brightness = 1.6, Color = ColorSequence.new(RED), ZOffset = 0.4 })
	tip.Parent = folder
	local o: One = {
		id = id, by = by, left = left, age = age, stick = stick, tip = tip, light = light, smoke = smoke, spark = spark, glow = glow,
		hiss = nil, path = nil, t = 0, arc = 1, at = CFrame.new(0, -200, 0), off = Vector3.zero, spin = math.random() * 6.28, wet = false, gone = 0,
	}
	Flares.count += 1
	return o
end

local function douse(o: One)
	if o.hiss then
		(o.hiss :: any):stop(0.7)
		o.hiss = nil
	end
	o.smoke.Enabled, o.spark.Enabled, o.glow.Enabled = false, false, false
	o.light.Brightness, o.light.Enabled = 0, false
	o.tip.Transparency = 1
end

local function drop(o: One)
	douse(o)
	o.stick:Destroy()
	o.tip:Destroy()
	Flares.count -= 1
end

local function water(x: number, z: number): number
	return Land.water(x, z, Sea.now())
end

local function cast(from: Vector3, d: Vector3): (Vector3?, Vector3?)
	local hit = Body.cast(from, d)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- Where anything goes, let go of there and like that
function Flares.flight(from: Vector3, vel: Vector3): Flight.Path
	return Flight.path(from, vel, cast, water)
end

function Flares.has(): boolean
	return ((Interact.bag.counts.flare or 0) :: number) > 0
end

-- Off with the cap, and across the end of it
function Flares.strike()
	if Flares.mine or Hands.flare or not Flares.has() or Body.swimming or Body.ladder or not Body.alive then
		return
	end
	lightWas = Hands.light
	Hands.light = lightWas and Worn.lamp -- (that one's not in your way)
	Hands.flare = { t = 0, fling = nil }
	Flares.mine = make(-1, LOCAL, 46.4, 0)
	Ear.play("FlareStrike", nil, { vol = 0.9 })
	Haptics.play("press", 0.8)
	Body.noise("item", 52, 0)
	Net.Act:FireServer("flare")
end

-- Away with it, the way you're looking
function Flares.throw()
	local o, h = Flares.mine, Hands.flare
	if o and h and o.age > TAKES + 0.12 and not h.fling then
		h.fling = 0
		throwIn = 0.17
		Ear.play("Cloth", nil, { vol = 0.7 })
	end
end

local function away(o: One, path: Flight.Path, t: number)
	local was = o.at.Position
	o.path, o.t, o.arc = path, t, 1
	local at, _, n = Flight.at(path, t)
	o.arc = n
	o.off = if (was - at).Magnitude < 9 then was - at else Vector3.zero
end

-- The server's word on any of them: whose, how long it's got, and where it's gone if it's been let go
function Flares.told(id: number, by: Player, left: number, path: Flight.Path?, flown: number)
	local o = Flares.all[id]
	local mine = Flares.mine
	if not o and by == LOCAL and mine and mine.id == -1 then
		o = mine
		mine.id = id
		Flares.all[id] = mine
	elseif not o then
		o = make(id, by, left, max(0, 46.4 - left))
		Flares.all[id] = o :: One
		if by ~= LOCAL and left > 45.5 and not path then
			local m = Others.all[by]
			Ear.play("FlareStrike", if m then m.pos + UP * 3 else nil, { vol = 0.9, hush = true })
		end
	end
	local f = o :: One
	f.left = left
	if path then
		if f == Flares.mine then
			-- it's left your hand whether you meant it to or not
			Flares.mine, throwIn = nil, nil
			local h = Hands.flare
			if h and not h.fling then
				Hands.flare = nil
			end
			Hands.light = lightWas
		end
		away(f, path, if f.path then f.t else flown)
	end
end

local function fire(o: One, dt: number)
	local lit = o.age - TAKES
	if lit < 0 or o.left <= 0 then
		if o.left <= 0 and o.gone == 0 then
			douse(o)
		end
		return
	end
	if not o.hiss then
		o.hiss = Ear.loop("FlareBurn", o.tip, { vol = if o.by == LOCAL and not o.path then 0.55 else 1, fade = 0.25 })
		o.smoke.Enabled, o.spark.Enabled, o.glow.Enabled = true, true, true
		o.tip.Transparency = 0
		o.spark:Emit(14)
	end
	-- it goes up with a rush, burns like something alive, and starves at the end of it
	local k = min(1, lit / 0.06) * (1 + 0.9 * math.exp(-lit * 5))
	if o.left < 5 then
		k *= 0.35 + 0.65 * clamp(o.left / 5 + 0.5 * (Hash.wander(clock * 5, o.spin * 100) - 0.5), 0, 1)
	end
	k *= 0.88 + 0.12 * sin(clock * 31 + o.spin) * Hash.wander(clock * 9, o.spin * 60) + 0.16 * (Hash.wander(clock * 14, o.spin * 30) - 0.5)
	local at = o.tip.Position
	local under = at.Y < water(at.X, at.Z)
	if under ~= o.wet then
		o.wet = under
		o.spark.Enabled = not under
		if under then
			Tide.splash(at, 0.5)
			Ear.play("Splash", at, { vol = 0.35, pitch = 1.5 })
		end
	end
	o.light.Brightness = (if under then 1.5 else 2.7) * k
	o.light.Range = 30 + 6 * k
end

function Flares.start()
	folder = workspace:WaitForChild("Fx") :: Folder
	Quality.changed.Event:Connect(function()
		for _, o in Flares.all do
			o.light.Shadows = Quality.level.shadows
		end
	end)
end

local function place(o: One, dt: number)
	local path = o.path
	if path then
		o.t += dt
		local at, vel, n = Flight.at(path, o.t)
		o.off *= math.exp(-dt * 9)
		if n ~= o.arc then
			o.arc = n
			if not o.wet then
				local hard = clamp((path.arcs[min(n, #path.arcs)].vel).Magnitude / 26, 0.15, 1)
				Ear.play("HitWood", at, { vol = 0.3 * hard, pitch = 1.8 })
				o.spark:Emit(math.ceil(8 * hard))
			end
		end
		if o.t < path.till then
			local w = clamp(vel.Magnitude / 4, 0, 13)
			o.at = CFrame.new(at + o.off) * CFrame.Angles(0, o.spin, 0) * CFrame.Angles(o.t * w, 0, 0) * CFrame.new(0, -0.5, 0)
		else
			o.at = o.at:Lerp(CFrame.new(path.rest) * CFrame.Angles(0, o.spin, 0) * CFrame.Angles(math.pi / 2 - 0.12, 0, 0) * CFrame.new(0, -0.5, 0), min(1, dt * 18))
		end
	elseif o == Flares.mine then
		o.at = Hands.flareAt
	else
		local m = Others.all[o.by]
		if m then
			o.at = m.grip * CFrame.new(0, -0.2, 0)
		end
	end
	o.stick.CFrame = o.at * CFrame.new(0, 0.5, 0)
	o.tip.CFrame = o.at * CFrame.new(0, 0.98, 0)
end

function Flares.step(dt: number)
	clock += dt
	local mine = Flares.mine
	if mine then
		if not Body.alive then
			Hands.flare = nil
		end
		if mine.id == -1 then
			mine.age += dt
			place(mine, dt)
			fire(mine, dt)
			if mine.age > 3 then
				-- nobody ever heard about it
				Flares.mine, Hands.flare = nil, nil
				drop(mine)
			end
		end
		if throwIn then
			throwIn -= dt
			if (throwIn :: number) <= 0 then
				throwIn = nil
				local cam = Body.cf
				Net.Act:FireServer("flare", cam.LookVector)
				Flares.mine = nil
				Hands.light = lightWas
				Ear.play("WhooshLight", nil, { vol = 0.5 })
				Haptics.play("press", 0.6)
				away(mine, Flares.flight(Hands.flareAt.Position, Flight.away(cam.LookVector, Body.vel)), 0)
			end
		end
	end
	for id, o in table.clone(Flares.all) do
		o.age += dt
		o.left -= dt
		place(o, dt)
		fire(o, dt)
		if o.left <= 0 then
			if o == Flares.mine then
				-- burnt right down. What's left isn't worth throwing at anything
				Flares.mine, Hands.flare, throwIn = nil, nil, nil
				Hands.light = lightWas
			end
			o.gone += dt
			local far = if o.path then 26 else 0
			if o.gone > far then
				o.stick.Transparency = min(1, (o.gone - far) / 1.5)
			end
			if o.gone > far + 1.6 then
				Flares.all[id] = nil
				drop(o)
			end
		end
	end
end

return Flares
