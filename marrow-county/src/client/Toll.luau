--!strict
-- The Bellwether's bell, and everybody's feet behind it. As he walks it rings once in so many steps, and there's no word from
-- the server about that: it goes by the same clock the feet do, so for everybody it's the same stroke on the same foot.
-- Anything else it does, he does on purpose, and that comes as word.
--   Every time it rings there's a ring goes out along the ground from it, and that's him looking for you. Whatever's moving
-- when it gets there, he feels. So you'll want to see it coming.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bells = require(Shared:WaitForChild("Bells"))
local His = require(Shared:WaitForChild("Bellwether"))
local Land = require(Shared:WaitForChild("Land"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Quality = require(script.Parent.Quality)
local Tide = require(script.Parent.Tide)

-- a: how far it's gone over, side to side (radians), v: how fast; b and u: the same for what's inside it. left: how many more
-- strokes there are to come, next: when the next is. last: which foot it last rang on. on: is there still a bell
-- what: "rear", or "stuck", or "ring", or "listen", or nothing in particular; till: until when
type Bell = { a: number, v: number, b: number, u: number, left: number, next: number, last: number, on: boolean, side: number, what: string?, till: number }
-- One of those rings: where from, when by the server's clock, and whether it's been to you yet
type Wave = { at: Vector3, t: number, loud: number, been: boolean, step: number }

local Toll = {
	bells = {} :: { [number]: Bell },
	-- where the feet have got to: nobody's; his; and whoever's behind one of you
	beats = { { at = 0, secs = Bells.BEAT[1] }, { at = 0, secs = Bells.BEAT[2] } },
	heard = 0, -- how many times you've heard him walking (Hints)
	rang = 0, -- and how many times he's rung for somebody
	felt = -99, -- when he last felt you move
	reared = false, -- he's been up in front of you
	left = -99, -- when he last left it behind
	passed = 0, -- how many of those rings have gone by you
	near = 1e9, -- how far off he is
	trod = 0, -- the last lot of feet: how many
	waves = {} :: { Wave },
}

local clock = 0
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local sin, cos, pi, clamp, min, max = math.sin, math.cos, math.pi, math.clamp, math.min, math.max
local treads = { -1, -1 }
local PALE = Color3.fromRGB(176, 214, 192) -- (what comes off old bronze)

local function hour(): number
	return workspace:GetServerTimeNow() % 86400
end

function Toll.of(id: number): Bell
	local had = Toll.bells[id]
	if had then
		return had
	end
	local b: Bell = { a = 0, v = 0, b = 0, u = 0, left = 0, next = 0, last = -1, on = true, side = 1, what = nil, till = 0 }
	Toll.bells[id] = b
	return b
end
local of = Toll.of

local function mouth(o: any): any
	return if o.level < 4 and o.mesh.Parent then o.mesh else o.pos + UP * 4
end

local function wave(o: any, t: number?, loud: number)
	table.insert(Toll.waves, { at = o.pos, t = t or hour(), loud = loud, been = false, step = 0 })
end

local function ring(o: any, b: Bell, name: string, much: number)
	Ear.play(name, mouth(o), { vol = 1 })
	b.side = -b.side
	b.v += b.side * much
	b.u -= b.side * much * 4.5
	if o.level < 3 then
		-- forty years of dirt comes off it
		Fx.dust(o.pos + UP * 6, UP, Fx.CHALK, 0.25 + 0.3 * much, 0.4)
	end
end

local function be(b: Bell, what: string?, secs: number)
	b.what, b.till = what, clock + secs
end

-- All of it, coming down
local function slam(o: any)
	local at = o.pos + Vector3.new(sin(o.yaw), 0, cos(o.yaw)) * 1.6
	Ear.play("TollSlam", at + UP, { vol = 1 })
	Fx.dust(at + UP * 0.2, UP, Fx.CHALK, 3, 2)
	Fx.bits(at + UP * 0.3, UP * 1.1, 22, 21, 1, Vector3.new(0.3, 0.16, 0.26), Fx.CHALK, Enum.Material.Slate)
	for k = 1, 9 do
		local a = k / 9 * 2 * pi
		local way = Vector3.new(cos(a), 0, sin(a))
		Fx.dust(at + way * 4.5 + UP * 0.2, way + UP * 0.4, Fx.CHALK, 1.1, 0.8)
	end
	if o.dist < 90 then
		local n = (1 - o.dist / 90) ^ 1.4
		Body.jolt(2.6 * n, (math.random() - 0.5) * 1.6 * n, (math.random() - 0.5) * 2.4 * n)
		Body.dip(2.6 * n)
		Haptics.play("stomp", 0.25 + 0.75 * n)
	end
end

-- how: "slow", one of them; "fast", he's got somebody; "call", he's telling them where; "struck", somebody's hit it; "crack",
-- that's the end of it; "still", it's stopped; "drop", it's gone over with him; "listen", he's stopped to see; "rear" and "slam",
-- he's up on his back legs, and he's not; "felt", that was you. t: when that was, by the server's clock, if that matters
function Toll.told(o: any, how: string, t: number?)
	local b = of(o.id)
	if how == "slow" then
		ring(o, b, "TollWalk", 1.3)
		wave(o, t, 0.8)
	elseif how == "listen" then
		be(b, "listen", 9)
	elseif how == "fast" then
		b.left, b.next = 6, clock
		be(b, "ring", 2.9)
		Toll.rang += 1
		wave(o, t, 1.3)
		if o.dist < 110 then
			Haptics.play("hurt", 0.3 + 0.5 * (1 - o.dist / 110))
		end
	elseif how == "call" then
		be(b, "ring", 1.1)
		ring(o, b, "TollCall", 2.6)
		wave(o, t, 1.15)
	elseif how == "struck" then
		b.left = 0
		ring(o, b, "TollHit", 1.9)
	elseif how == "rear" then
		b.left = 0
		be(b, "rear", His.UP + 0.4)
		b.next = clock + His.UP
		Toll.reared = Toll.reared or o.dist < 26
		Ear.play("TollRear", mouth(o), { vol = 1 })
	elseif how == "slam" then
		slam(o)
		b.a, b.v, b.b, b.u = 0, 0, 0, 0
		be(b, "stuck", Bells.STUCK)
	elseif how == "felt" then
		Toll.felt = os.clock()
		Haptics.play("hurt", 0.55)
		Ear.play("TollFelt", nil, { vol = 1 })
	elseif how == "trip" then
		-- he was on his way up, and now he isn't
		be(b, "stuck", Bells.STUCK * 0.75)
		Fx.dust(o.pos + UP * 0.3, UP, Fx.CHALK, 1.4, 1)
	elseif how == "crack" then
		b.on, b.left, b.what = false, 0, nil
		Ear.play("TollCrack", mouth(o), { vol = 1 })
	elseif how == "still" then
		b.on, b.left = false, 0
		Ear.play("TollStill", mouth(o), { vol = 1 })
	elseif how == "drop" then
		b.on, b.left = false, 0
		Ear.play("TollHit", mouth(o), { vol = 0.8, pitch = 0.8 })
	end
end

-- Somebody's got the one he left behind going. left: how many more times it'll do that
function Toll.fallen(at: Vector3, left: number)
	Ear.play(if left > 0 then "TollCall" else "TollCrack", at + UP * 3, { vol = if left > 0 then 0.9 else 0.7, pitch = 1.04 })
	Fx.dust(at + UP * 4.5, UP, Fx.CHALK, 1, 1)
	local d = (Body.feet - at).Magnitude
	if d < 40 then
		Haptics.play("knock", clamp(1.1 - d / 40, 0.2, 1))
	end
end

-- What he's about, if that's anything but what it looks like (Hooves)
function Toll.mode(id: number): string?
	local b = Toll.bells[id]
	return if not b then nil elseif not b.on then "broken" else b.what
end

-- How long till it comes down; how far over it's gone, and how far what's inside it has
function Toll.how(id: number): (number, number, number)
	local b = Toll.bells[id]
	if not b then
		return 0, 0, 0
	end
	return if b.what == "rear" then b.next - clock else -1, b.a, b.b
end

function Toll.gone(id: number)
	Toll.bells[id] = nil
end

function Toll.tips(): { string }
	local out = {}
	if os.clock() - Toll.felt < 3 then
		table.insert(out, "felt")
	end
	if Toll.heard > 0 and Toll.near < 200 then
		table.insert(out, "bellwether")
	end
	if Toll.reared then
		table.insert(out, "rearing")
	end
	if os.clock() - Toll.left < 3 then
		table.insert(out, "leftbell")
	end
	if Toll.rang > 0 then
		table.insert(out, "tolling")
	end
	return out
end

-- The ring, on the ground -------------------------------------------------------------------------------------------------------

local PIECES = 44
local lot: { { BasePart } } = {} -- as many hoops as there've ever been at once
local folder: Instance? = nil

local function hoop(n: number): { BasePart }
	local h = lot[n]
	if h then
		return h
	end
	local where: Instance = folder or Instance.new("Folder")
	if not folder then
		where.Name = "Rings"
		where.Parent = workspace
		folder = where
	end
	local new: { BasePart } = {}
	for i = 1, PIECES * 2 do -- (the edge of it, and then what's behind that)
		local p = Instance.new("Part")
		p.Name = "ring"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = true, false, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = PALE
		p.Transparency = 1
		p.Parent = where
		new[i] = p
	end
	lot[n] = new
	return new
end

local function level(x: number, z: number): number
	return max(Land.height(x, z), Tide.level)
end

local function corner(at: Vector3, far: number, k: number, high: number): Vector3
	local a = k / PIECES * 2 * pi
	local x, z = at.X + cos(a) * far, at.Z + sin(a) * far
	return Vector3.new(x, level(x, z) + 0.3 * high, z)
end

local function rings()
	local now = hour()
	local feet = Body.feet
	local n = 0
	for i = #Toll.waves, 1, -1 do
		local w = Toll.waves[i]
		local far = (now - w.t) * Bells.SPEED
		if far > Bells.SPREAD or far < -20 then
			table.remove(Toll.waves, i)
			continue
		end
		local off = (feet - w.at) * FLAT
		local d = off.Magnitude
		if not w.been and far >= d then
			w.been = true
			if d < Bells.SPREAD and d > 3 and Body.alive then
				-- it comes up through your boots
				local k = 1 - d / (Bells.SPREAD * 1.15)
				Toll.passed += 1
				Body.jolt((math.random() - 0.5) * 0.7 * k, 0, (math.random() - 0.5) * 0.7 * k)
				Haptics.play("tap", 0.35 + 0.65 * k)
				Ear.play("TollPass", nil, { vol = 0.35 + 0.65 * k })
				Fx.dust(feet + UP * 0.1, UP, Fx.CHALK, 0.3 * k, 0.2)
			end
		end
		if d > 230 then
			continue
		end
		n += 1
		local h = hoop(n)
		local fade = clamp(far / 7, 0, 1) * (1 - (far / Bells.SPREAD) ^ 2)
		local every = if Quality.level.grit < 0.6 then 2 else 1
		local high = 0.34 + 0.004 * far -- (stood on edge, so that you can see it coming over the ground at you)
		local deep = min(far * 0.6, 3.2)
		-- (from one corner of it to the next: so the ground wants asking once for each, and not twice)
		local p0 = corner(w.at, far, PIECES - every / 2, high)
		for k = 1, PIECES do
			local p, wash = h[k], h[PIECES + k]
			if k % every ~= 0 or fade < 0.02 then
				if p.Transparency < 1 then
					p.Transparency, wash.Transparency = 1, 1
				end
				continue
			end
			local p1 = corner(w.at, far, k + every / 2, high)
			local was = p0
			p0 = p1
			local long = (p1 - was).Magnitude
			local lies = CFrame.lookAt((was + p1) / 2, p1)
			p.Size = Vector3.new(0.14, high, max(long, 0.1))
			p.CFrame = lies
			p.Transparency = 1 - 0.62 * fade * min(1.15, w.loud)
			-- (it's flat, and it's hardly there: only so that there's a front to it and a back)
			wash.Size = Vector3.new(deep, 0.04, max(long * (1 - 0.5 * deep / max(far, 1)), 0.1))
			wash.CFrame = lies * CFrame.new(deep * 0.5, -0.3 * high + 0.07, 0)
			wash.Transparency = 1 - 0.13 * fade * min(1.15, w.loud)
		end
		-- and a bit of dust gets up as it goes
		local step = far // 9
		if step > w.step and d < 150 then
			w.step = step
			for k = 1, 7 do
				local a = (k + math.random()) / 7 * 2 * pi
				local x, z = w.at.X + cos(a) * far, w.at.Z + sin(a) * far
				Fx.dust(Vector3.new(x, level(x, z) + 0.1, z), UP, Fx.CHALK, 0.55 * fade, 0.15)
			end
		end
	end
	for i = n + 1, #lot do
		local h = lot[i]
		if h[1].Transparency < 1 or h[2].Transparency < 1 then
			for _, p in h do
				p.Transparency = 1
			end
		end
	end
end

-- order: all of them there are, nearest first (Herd)
function Toll.step(dt: number, order: { any })
	clock += dt
	local now = hour()
	for how, beat in Toll.beats do
		beat.at = now / beat.secs
	end
	local foot = math.floor(Toll.beats[1].at)
	local near = 1e9
	local sum, count = { Vector3.zero, Vector3.zero }, { 0, 0 }
	for _, o in order do
		if o.beat > 0 and not o.dead and not o.down and o.vel.Magnitude > 1 and o.dist < 230 then
			sum[o.beat] += o.pos
			count[o.beat] += 1
		end
		if o.kind == "bellwether" then
			local b = of(o.id)
			local walks = o.vel.Magnitude > 1 and not o.dead and not o.down
			if b.on and not o.dead then
				near = min(near, o.dist)
			end
			if b.what and (clock > b.till or (b.what == "listen" and walks)) then
				b.what = nil
			end
			if walks and b.on and o.beat > 0 and b.left == 0 and not b.what and foot % Bells.EVERY == 0 and foot ~= b.last then
				b.last = foot
				ring(o, b, "TollWalk", 0.9)
				wave(o, foot * Bells.BEAT[1], 0.8)
				if o.dist < 150 then
					Toll.heard += 1
				end
			end
			if b.left > 0 and clock >= b.next then
				b.left -= 1
				b.next = clock + 0.42
				if o.dead then
					b.left = 0
				else
					ring(o, b, "TollFast", 2.8)
				end
			end
			-- it goes over to one side and back, and what's in it comes after
			local h = min(dt, 0.05)
			b.v += (-b.a * 46 - b.v * 2.6) * h
			b.a = clamp(b.a + b.v * h, -0.3, 0.3)
			local want = if walks and o.beat > 0 then 0.16 * sin(pi * Toll.beats[1].at) else 0
			b.u += ((want - b.b) * 24 - b.u * 1.3 - b.v * 4) * h
			b.b = clamp(b.b + b.u * h, -0.62, 0.62)
		end
	end
	Toll.near = near
	rings()
	for how, beat in Toll.beats do
		local n = math.floor(beat.at)
		if n ~= treads[how] then
			treads[how] = n
			if count[how] >= 3 then
				-- every one of them at once
				local at = sum[how] / count[how]
				Toll.trod = count[how]
				Ear.play("Tread", at, { vol = 0.4 + 0.085 * min(count[how], 8), pitch = 0.96 + 0.08 * (n % 2) })
			end
		end
	end
end

return Toll
