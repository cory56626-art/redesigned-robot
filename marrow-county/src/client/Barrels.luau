--!strict
-- Water you don't have to carry: the barrels under the eaves, with a tin dipper on the rim, and the creek, out of your
-- hand. And the sound of a barrel filling, which is worth following on a wet night.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Held = require(script.Parent.Held)
local Sky = require(script.Parent.Sky)

local Barrels = { near = nil :: BasePart?, far = 1e9 } -- the nearest one, and how far off

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local THIRST = 0.85 -- there's no room for any more after that
local TALL = 3.03 -- a barrel
local clamp, sin = math.clamp, math.sin

local all: { [BasePart]: boolean } = {}
local loop: any = nil
local dripIn, lookIn = 0, 0
local drops: ParticleEmitter? = nil

function Barrels.start()
	local function add(p: Instance)
		if p:IsA("BasePart") then
			all[p] = true
		end
	end
	for _, p in CollectionService:GetTagged("Barrel") do
		add(p)
	end
	CollectionService:GetInstanceAddedSignal("Barrel"):Connect(add)
	local spot = Instance.new("Part")
	spot.Name = "Drops"
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.Transparency = true, false, false, false, 1
	spot.Size = Vector3.new(0.3, 0.05, 0.3)
	spot.Parent = workspace:WaitForChild("Fx")
	drops = Fx.emitter(spot, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Enabled = false, Size = Fx.seq(0, 0.07, 1, 0.05), Transparency = Fx.seq(0, 0.25, 1, 0.6), Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(0, 0.8), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, -30, 0), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(196, 208, 214)) })
end

local function shed(at: Vector3, n: number)
	local e = drops
	if e then
		(e.Parent :: BasePart).CFrame = CFrame.new(at);
		(e :: ParticleEmitter):Emit(n)
	end
end

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Two of whatever it is: down for it, and up to your mouth. How far down it is at each moment
local function dipping(t: number): number
	return if t < 0.6 then 1 elseif t < 1.0 then 1 - smooth((t - 0.6) / 0.4) elseif t < 1.45 then 0 elseif t < 1.75 then smooth((t - 1.45) / 0.3) elseif t < 1.95 then 1 else 1 - smooth((t - 1.95) / 0.38)
end
local SIPS = { { 0.32, "Dip" }, { 0.98, "Drink" }, { 1.72, "Dip" }, { 2.3, "Drink" } }
local LONG = 2.75

-- what's heard and felt along the way, from one moment to the next
local function along(was: number, t: number, at: Vector3, mouth: Vector3)
	for _, s in SIPS do
		local when, what = s[1] :: number, s[2] :: string
		if was < when and t >= when then
			Ear.play(what, if what == "Dip" then at else nil, { vol = if what == "Dip" then 0.8 else 0.9 })
			if what == "Dip" then
				Body.noise("item", 40, 0)
				Haptics.play("press", 0.5)
			else
				shed(mouth, 3)
			end
		end
		-- and what runs off it on the way up
		if t > when + 0.32 and t < when + 0.7 and what == "Dip" and math.floor(t * 14) > math.floor(was * 14) then
			shed(at:Lerp(mouth, (t - when - 0.32) / 0.38), 1)
		end
	end
end

-- the dipper: from where its cup is and which way its handle goes back from it, how steeply. Then the hand on the end of that
local CUP, GRIP, SHAFT = Vector3.new(0, -0.16, -0.515), Vector3.new(0, 0.2, 0.44), Vector3.new(0, 0.31, 0.95)
local function ladle(cup: Vector3, back: Vector3, steep: number): (CFrame, CFrame)
	local z = back * FLAT
	z = if z.Magnitude > 0.05 then z.Unit else -Body.heading(Body.yaw)
	local r = CFrame.fromMatrix(cup, UP:Cross(z), UP, z) * CFrame.Angles(-steep, 0, 0)
	local thing = r * CFrame.new(-CUP)
	local bar = r:VectorToWorldSpace(SHAFT)
	local cam = Body.cf
	return thing, Hands.grasp("L", thing * GRIP, -bar, cam.RightVector * -0.75 + cam.UpVector * 0.5 + cam.LookVector * 0.35, 0.03)
end

local function level(p: BasePart): number
	return (p:GetAttribute("Water") or 0) :: number
end

-- the top of what's in it
local function surface(p: BasePart): Vector3
	return p.Position + UP * (0.3 + 2.4 * level(p) / 8 - TALL / 2)
end

local function put(p: BasePart?, seen: boolean)
	local d = if p then p:FindFirstChild("Dipper") :: BasePart? else nil
	if d then
		d.LocalTransparencyModifier = if seen then 0 else 1
	end
end

-- How you've to stand over it: leaning in as far as it takes to reach, and further down the less there is
local function over(p: BasePart?, top: Vector3, down: number): { deep: number, at: Vector3?, out: number? }
	local eye = Body.cf.Position
	if not p then
		return { deep = 2.95, at = top, out = 0.35 }
	end
	local rim = p.Position + UP * (TALL / 2)
	local far = ((p.Position - Body.feet) * FLAT).Magnitude
	return { deep = 0.5 + 0.35 * clamp(rim.Y - top.Y - down, 0, 1) + clamp(eye.Y - rim.Y - 2.6, 0, 0.8), at = rim, out = clamp(far - 2.15, 0, 1.45) }
end

local function toward(at: Vector3): Vector3
	local d = (Body.feet - at) * FLAT
	return if d.Magnitude > 0.1 then d.Unit else -Body.heading(Body.yaw)
end

-- A drink. Out of a barrel with what's hanging on it, or out of the creek with your hand
local function drinkIt(p: BasePart?, at: Vector3, score: number): any
	local t = 0
	local function finish(ok: boolean)
		Held.hide()
		Hands.letGo("drink")
		Hands.bend = nil
		put(p, true)
		if ok then
			Net.Act:FireServer("drink", p or at)
		end
	end
	return {
		key = "drink", verb = "DRINK", label = if p then "RAIN BARREL" else "THE CREEK", at = at, score = score, hold = LONG,
		start = function()
			t = 0
			put(p, false)
			local top = if p then surface(p) else at
			local rim = if p then p.Position + UP * (TALL / 2) else at
			local toYou = toward(rim)
			Hands.bend = over(p, top, 0.8)
			if p then
				-- no further down than the length of the handle, or your arm'd be through the side of it
				local low = math.max(top.Y - 0.1, rim.Y - 0.95)
				Held.show("dipper", function()
					local cam = Body.cf
					local k = dipping(t)
					local down = Vector3.new(rim.X, low, rim.Z) + toYou * 0.3 + UP * (0.06 * sin(t * 9))
					local sip = 0.05 * sin(t * 11) * (1 - k)
					local up = cam * Vector3.new(-0.05, -0.4 + sip, -0.62)
					-- (up over the rim, and then across)
					local e = k * k
					local cup = Vector3.new(up.X, 0, up.Z):Lerp(Vector3.new(down.X, 0, down.Z), e) + UP * (up.Y + (down.Y - up.Y) * k)
					local back = (-cam.RightVector * 0.75 + cam.LookVector * 0.65):Lerp(toYou * 0.8 - cam.RightVector * 0.4, k)
					return ladle(cup, back, 1.15 * k - 0.2 * (1 - k) * (0.5 + 0.5 * sin(t * 5.5)))
				end, "grip", 0.3, 9)
			else
				Hands.reach("L", "drink", function()
					local cam = Body.cf
					local k = dipping(t)
					local down = top - UP * 0.1
					local up = cam * Vector3.new(-0.1, -0.4 + 0.03 * sin(t * 11), -0.6)
					-- a palm turned up, with its edges raised
					local fwd = cam.LookVector * FLAT
					return Hands.palm("L", up:Lerp(down, k), (-UP - cam.RightVector * 0.45).Unit, fwd * 0.8 + cam.RightVector * (0.3 + 0.35 * (1 - k)) - UP * 0.3 * k)
				end, "hook", 0.3, 9)
			end
		end,
		keep = function(dt: number)
			local was = t
			t += dt
			local k = dipping(t)
			local b = Hands.bend
			if b then
				-- your head comes up again to meet it
				b.at = if k > 0.5 then (if p then p.Position + UP * (TALL / 2) else at) else nil
			end
			along(was, t, if p then surface(p) else at, Body.cf * Vector3.new(-0.05, -0.5, -0.6))
			return Body.speed < 3
		end,
		done = function()
			finish(true)
		end,
		stop = function()
			finish(false)
		end,
	}
end

-- A jug of it to take with you
local function fillIt(p: BasePart?, at: Vector3, score: number, have: number, most: number): any
	return {
		key = "drink", verb = "FILL A JUG", label = string.format("%d OF %d", have, most), at = at, score = score, hold = 2.4,
		start = function()
			local top = if p then surface(p) else at
			local rim = if p then p.Position + UP * (TALL / 2) else at
			local low = if p then math.max(top.Y, rim.Y - 0.6) else top.Y
			local toYou = toward(rim)
			local mid = Vector3.new(rim.X, low, rim.Z) + (if p then toYou * 0.4 else Vector3.zero)
			Hands.bend = over(p, top, 0.1)
			Held.show("jug", function()
				local cam = Body.cf
				-- on its side in the water with its mouth under, gulping
				local g = sin(os.clock() * 13)
				local thing = CFrame.fromMatrix(mid + UP * (0.12 + 0.03 * g), UP, (-toYou * 0.9 - UP * 0.42).Unit) * CFrame.Angles(0, 0, 0.05 * g)
				return thing, Hands.grasp("L", thing * Vector3.new(0.2, 0.12, 0), thing.YVector, UP * 0.8 - cam.RightVector * 0.6, 0.05)
			end, "fat", 0.3, 9)
			Ear.play("JugFill", top, { vol = 1, delay = 0.3 })
			Body.noise("item", 44, 0)
		end,
		keep = function(_dt: number)
			return Body.speed < 3
		end,
		done = function()
			Held.hide()
			Hands.bend = nil
			Net.Act:FireServer("drink", p or at, true)
		end,
		stop = function()
			Held.hide()
			Hands.bend = nil
		end,
	}
end

-- What there is to do about some water: nothing, if you're full of it and so's everything you've got
local function water(p: BasePart?, at: Vector3, score: number, jugs: number, counts: {[string]: number}?): any
	local most = Items.limit("water",counts)
	if Body.water_ < THIRST then
		return drinkIt(p, at, score)
	elseif jugs < most then
		return fillIt(p, at, score, jugs, most)
	end
	return nil
end

function Barrels.offer(p: BasePart, at: Vector3, score: number, jugs: number, counts: {[string]: number}?): any
	if ((p.Position - Body.feet) * FLAT).Magnitude > 4.7 then
		return nil
	elseif level(p) >= 1 then
		return water(p, at, score, jugs, counts)
	end
	return {
		key = "drink", verb = "EMPTY", label = "IT FILLS WHEN IT RAINS", at = at, score = score,
		start = function()
			Hands.reach("L", "drink", function()
				return Hands.palm("L", p.Position + UP * (TALL / 2) + toward(p.Position) * 0.95, UP, Body.heading(Body.yaw))
			end, "flat", 0.14, 0.3)
			Ear.play("HitWood", p.Position, { vol = 0.35, pitch = 0.62, delay = 0.12 })
			Body.noise("item", 46, 0.1)
		end,
	}
end

-- The creek's clean, as far down as the sea gets up it. If you're at the edge of it, or in it, and looking down
function Barrels.creek(look: Vector3, jugs: number, counts: {[string]: number}?): any
	local feet = Body.feet
	if look.Y > -0.34 or Body.speed > 2.5 or Body.swimming or feet.X > 252 or feet.Y > Land.WATER + 2.4 then
		return nil
	end
	local ahead = Body.heading(Body.yaw)
	for d = 0.9, 2.7, 0.3 do
		local x, z = feet.X + ahead.X * d, feet.Z + ahead.Z * d
		if Land.fresh(x, z) and Land.height(x, z) < Land.WATER - 0.12 then
			return water(nil, Vector3.new(x, Land.WATER, z), 0.6, jugs, counts)
		end
	end
	return nil
end

function Barrels.step(dt: number)
	lookIn -= dt
	if lookIn < 0 then
		lookIn = 0.4
		Barrels.near, Barrels.far = nil, 1e9
		for p in all do
			local d = (p.Position - Body.cf.Position).Magnitude
			if d < Barrels.far then
				Barrels.near, Barrels.far = p, d
			end
		end
	end
	local p = Barrels.near
	local wet = if p and Barrels.far < 60 then Sky.rain else 0
	if p and wet > 0.03 then
		-- the fuller it is, the less there is of the drum in it and the more of the splash
		loop = loop or Ear.loop("Trickle", p.Position + UP * 1.4, { vol = 0.1, fade = 1.2 })
		loop:set(0.35 + 0.75 * wet, 0.86 + 0.24 * level(p) / 8 + 0.06 * wet, p.Position + UP * 1.4)
	elseif loop then
		loop:stop(2.5)
		loop = nil
	end
	if p and Barrels.far < 30 and wet < 0.03 and Sky.wet > 0.08 then
		dripIn -= dt * (0.3 + Sky.wet)
		if dripIn < 0 then
			dripIn = 0.6 + math.random() * 1.6
			Ear.play("Drip", p.Position + UP, { vol = 0.5 })
		end
	end
end

return Barrels
