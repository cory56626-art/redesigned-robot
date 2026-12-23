--!strict
--!optimize 2
-- Standers, from where you are. On your screen one never does anything but stand there: whatever way it's come, it came
-- while you were looking somewhere else. What you get instead is its feet, coming down just after yours; and when you stop,
-- one more of them than there should have been.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Stander = require(Shared:WaitForChild("Stander"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Trees = require(script.Parent.Trees)

-- Coming down. foot: what it turns about; most: how far over that is from upright, the way it's going
type Fell = { foot: Vector3, axis: Vector3, way: Vector3, base: CFrame, a: number, v: number, most: number, hit: boolean, done: boolean }
-- at, yaw: where you've been let see it; held: it's on your screen, so that's where it stays; went: when it last got about,
-- and gone: how far it's come since you last looked; owed: its footfalls that you haven't heard, and spot, where the last
-- of them was; rock: when it was last let go of; loom: since when it's been stood over somebody, and mine: that's you
export type Timber = {
	at: Vector3, yaw: number, held: boolean, went: number, gone: number, owed: number, spot: Vector3, rock: number, loom: number?, mine: boolean, creak: number, flake: number,
	fell: Fell?, seed: number, shown: number, near: number,
}
-- as much of one of Herd's as there's any call for here
type One = { pos: Vector3, vel: Vector3, yaw: number, mood: string, dist: number, down: boolean, w: Walker.Walker, mesh: MeshPart }

local Copse = { all = {} :: { [Timber]: boolean }, over = -99, crept = -99, fought = -99 } -- when one was last stood over you, was found nearer than it had been, and had given up pretending

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BARK, HEART = Color3.fromRGB(74, 66, 55), Color3.fromRGB(150, 112, 74)
local clamp, min, max, sin, exp, pi = math.clamp, math.min, math.max, math.sin, math.exp, math.pi
local random = math.random

local clock = 0
local lastStep, extra = -99, true -- your own last footfall; and whether you've had the one that shouldn't be there
local me = Players.LocalPlayer

local function heading(yaw: number): Vector3
	return Vector3.new(sin(yaw), 0, math.cos(yaw))
end

-- A heavy thing with roots on it, put down on the ground
local function tread(at: Vector3, vol: number, delay: number)
	Ear.play("Stump", at, { vol = vol, delay = delay })
	local d = (at - Body.feet).Magnitude
	if d < 15 then
		Haptics.play("tap", clamp(0.65 - d / 30, 0.2, 0.6), 0.1)
	end
end

function Copse.start()
	(Body.stepped :: BindableEvent).Event:Connect(function()
		lastStep, extra = clock, false
		for t in Copse.all do
			if t.owed > 0 then
				-- under cover of yours, or nearly
				t.owed -= 1
				tread(t.spot, 0.55, 0.06 + 0.06 * random())
			end
		end
	end)
end

function Copse.new(at: Vector3, yaw: number, seed: number): Timber
	local t: Timber = {
		at = at, yaw = yaw, held = false, went = -9, gone = 0, owed = 0, spot = at, rock = -9, loom = nil, mine = false, creak = 0, flake = 0, fell = nil, seed = seed % 97, shown = 0, near = 1e9,
	}
	Copse.all[t] = true
	return t
end

function Copse.gone(t: Timber)
	Copse.all[t] = nil
end

-- Any of it on your screen, or about to be? through: with nothing solid in the way
local function visible(at: Vector3, through: boolean): boolean
	local cf = Body.cf
	local size = workspace.CurrentCamera.ViewportSize
	local high = math.tan(math.rad(Body.fov) / 2)
	local wide = high * (if size.Y > 1 then size.X / size.Y else 1.8)
	if not Stander.within(cf.Position, cf.LookVector, at, wide * 1.05 + 0.16, high + 0.14, 0.4) then
		return false
	end
	for _, h in { 7.4, 4.4, 1.5 } do
		if not through or Body.cast(cf.Position, (at + UP * h - cf.Position) * 0.97) == nil then
			return true
		end
	end
	return false
end

-- Stood the way it stands, all at once, before there's anything of it to be seen
local function settle(o: One, at: Vector3, yaw: number)
	local w = o.w
	w.yaw, w.turn, w.r = yaw % (2 * pi) - pi, 0, at + UP:Cross(heading(yaw)) * 99 -- (a Walker counts its yaw from the other way round)
	for _ = 1, 12 do
		Walker.step(w, 0.05, { pos = at, vel = Vector3.zero, face = heading(yaw), mood = "root", since = 9, jaw = 0 }, false)
	end
end
Copse.settle = settle

-- Where it is on your screen, which needn't be where the server's got it
function Copse.place(t: Timber, o: One, dt: number)
	t.near = o.dist
	if o.down then
		return
	elseif o.mood == "hunt" or o.mood == "attack" or o.mood == "curious" then
		-- in the open. From wherever you had it to wherever it really is, and it's no distance
		Copse.fought = clock
		t.held, t.owed, t.loom, t.gone = false, 0, nil, 0
		local gap = (o.pos - t.at) * FLAT
		local far = gap.Magnitude
		local go = min(far, (3.5 + far * 3.5) * dt)
		if go > 0.001 then
			t.at += gap.Unit * go
			o.vel += gap.Unit * (go / max(dt, 1 / 240))
		end
		t.at = Vector3.new(t.at.X, o.pos.Y, t.at.Z)
		t.yaw = o.yaw
		o.pos = t.at
		return
	end
	local moved = ((o.pos - t.at) * FLAT).Magnitude
	local shown = visible(t.at, moved > 0.05 or not t.held)
	if shown then
		if not t.held then
			t.held = true
			if clock - t.went < 1 then
				-- caught, near enough
				settle(o, t.at, t.yaw)
				t.rock = clock
				if o.dist < 45 then
					Ear.play("Creak", t.at + UP * 6, { vol = 0.5, pitch = 1.1 })
				end
				if t.gone > 5 and o.dist < 50 then
					Copse.crept = clock
				end
			end
			t.gone = 0
		end
	else
		t.held = false
		-- (nor does it turn up anywhere you'd see it do it)
		if moved < 0.02 then
			t.yaw = o.yaw
		elseif not visible(o.pos, true) then
			t.went = clock
			t.gone += moved
			t.at, t.yaw = o.pos, o.yaw
		end
	end
	t.shown = if shown then t.shown + dt else 0
	if t.held then
		o.vel = Vector3.zero
	end
	o.pos, o.yaw = t.at, t.yaw
end

-- What it does instead of standing still. The rest of the wood leans when it blows; this does it in between
function Copse.sway(t: Timber, o: One): Vector3?
	if o.mood ~= "root" and o.mood ~= "stalk" then
		return nil
	end
	local lull = 1 - clamp(Trees.gust(o.pos), 0, 1)
	local much = 0.005 + 0.032 * lull * lull
	local out = Trees.WAY * (much * sin(clock * 1.2 + t.seed)) + Trees.OVER * (0.4 * much * sin(clock * 0.83 + t.seed * 2))
	local since = clock - t.rock
	if since < 3 then
		-- it hasn't quite come to rest
		out += heading(t.yaw) * (0.05 * exp(-since * 1.5) * sin(since * 5.4))
	end
	return out
end

function Copse.steps(t: Timber, o: One, dt: number)
	for _, s in o.w.steps do
		if o.mood == "stalk" then
			if o.dist < 80 then
				t.owed, t.spot = min(t.owed + 1, 2), s.at
			end
		elseif o.dist < 110 and o.mood ~= "root" then
			tread(s.at, 0.9 + 0.4 * s.weight, 0)
			Fx.dust(s.at, UP, BARK, 0.15, 0.4)
		end
	end
	if o.mood ~= "stalk" then
		t.loom = nil
		return
	end
	local still = clock - lastStep
	if t.owed > 0 and not extra and still > 0.6 and Body.speed < 1.5 then
		-- you've stopped
		extra = true
		t.owed = 0
		tread(t.spot, 1, 0)
	end
	if clock > t.creak and o.dist < 30 and not t.held then
		t.creak = clock + 2 + random() * 1.6
		Ear.play("Creak", t.at + UP * 6, { vol = 0.3, pitch = 0.9 + 0.2 * random() })
	end
	local from = t.loom
	if from and t.mine and not t.held then
		Copse.over = clock
		-- bits of it coming down past you
		if clock > t.flake then
			t.flake = clock + 0.16 + 0.2 * random()
			local cf = Body.cf
			local at = cf * Vector3.new((random() - 0.5) * 2.4, 1.6 + random() * 0.5, -1.3 - random() * 1.1)
			Fx.bits(at, -UP, 1, 1.4, 0.7, Vector3.new(0.2, 0.03, 0.14), BARK, Enum.Material.Wood)
		end
		if clock - from > Stander.WAIT * 0.52 then
			t.loom = clock + 1e6 -- (that's both of them)
			Ear.play("Creak", t.at + UP * 7, { vol = 1.1, pitch = 0.8 })
			Haptics.play("creak", 1)
		end
	end
end

-- It's got to somebody, and it's standing over them
function Copse.loom(t: Timber, o: One, who: Player)
	t.loom, t.mine, t.flake = clock, who == me, clock + 0.5
	Ear.play("Creak", t.at + UP * 7, { vol = if t.mine then 0.95 else 0.7, pitch = 0.95 })
	if t.mine then
		Haptics.play("creak", 0.7)
		Ear.play("BarkFall", Body.cf.Position + UP * 2, { vol = 0.7 })
	end
end

-- Something's going on in there. much: 1, and that's the end of the pretending
function Copse.stir(t: Timber, o: One, much: number)
	t.rock = clock
	Ear.play("Creak", t.at + UP * 5, { vol = 0.6 + 0.7 * much, pitch = if much < 1 then 0.8 else 1.25 })
	if much >= 1 then
		Ear.play("TreeBreak", t.at + UP * 4, { vol = 0.8 })
		Fx.bits(t.at + UP * 5, UP, 10, 9, 1, Vector3.new(0.3, 0.05, 0.2), BARK, Enum.Material.Wood)
		Fx.dust(t.at + UP * 4, UP, BARK, 1.2, 0.8)
	end
	if o.dist < 26 then
		Haptics.play("creak", 0.4 + 0.6 * much)
	end
end

-- It's never had a voice
function Copse.speak(t: Timber, what: string)
	if what == "Attack" then
		Ear.play("Creak", t.at + UP * 7, { vol = 1.3, pitch = 1.3 })
		Ear.play("TwigSnap", t.at + UP * 8, { vol = 0.8 })
	end
end

-- A blow
function Copse.chopped(_t: Timber, power: number, blade: boolean, at: Vector3, dir: Vector3)
	if blade then
		Ear.play("Chop", at, { vol = 0.6 + 0.6 * power })
	else
		Ear.play("HitWood", at, { vol = 0.5 + 0.6 * power, pitch = 0.8 })
	end
	Fx.dust(at, -dir, BARK, 0.6 * power, 0.7 * power)
	Fx.bits(at, -dir, (if blade then 10 else 5) * power, 14, 0.6, Vector3.new(0.13, 0.06, 0.36), if blade then HEART else BARK, Enum.Material.Wood)
	Fx.blood(at, dir, (if blade then 0.8 else 0.4) * power, "stander")
end

-- And over it goes
function Copse.fell(t: Timber, o: One, push: Vector3, down: boolean)
	local flat = push * FLAT
	local way = if flat.Magnitude > 0.5 then flat.Unit else -heading(t.yaw)
	local foot = t.at
	-- it lies along whatever's there for it to lie along
	local rise = 0.5
	local hit = Body.cast(foot + way * 5 + UP * 5, -UP * 12)
	if hit then
		rise += hit.Position.Y - foot.Y
	end
	local f: Fell = { foot = foot, axis = UP:Cross(way), way = way, base = o.w.rig.mesh.CFrame, a = 0.02, v = 0.22, most = clamp(pi / 2 - math.atan2(rise, 5), 0.7, 2.1), hit = down, done = false }
	t.fell, t.loom, t.owed = f, nil, 0
	if down then
		f.a, f.v = f.most, 0
	else
		Ear.play("TreeBreak", foot + UP * 3, { vol = 1.2 })
		Fx.bits(foot + UP * 2, way, 12, 12, 0.8, Vector3.new(0.16, 0.07, 0.5), HEART, Enum.Material.Wood)
	end
end

function Copse.falling(t: Timber, o: One, dt: number)
	local f = t.fell
	if not f or f.done then
		return
	end
	f.v += 9.2 * sin(max(f.a, 0.06)) * dt
	f.a += f.v * dt
	if f.a >= f.most then
		f.a = f.most
		if not f.hit then
			f.hit = true
			local mid = f.foot + f.way * 4
			Ear.play("TreeFall", mid, { vol = 1.2 })
			for i = 1, 4 do
				local at = f.foot + f.way * (i * 2.1)
				Fx.dust(at, UP, BARK, 1.1, 0.8)
				Fx.bits(at + UP * 0.6, UP, 4, 9, 1, Vector3.new(0.24, 0.04, 0.16), BARK, Enum.Material.Wood)
			end
			local k = clamp(1 - (mid - Body.feet).Magnitude / 45, 0, 1)
			if k > 0 then
				Body.jolt((random() - 0.5) * 1.8 * k, 0, (random() - 0.5) * 1.2 * k)
				Haptics.play("land", 0.3 + 0.7 * k)
			end
		end
		if f.v < 0.5 then
			f.done = true
		end
		f.v *= -0.2
	end
	o.w.rig.mesh.CFrame = CFrame.new(f.foot) * CFrame.fromAxisAngle(f.axis, f.a) * CFrame.new(-f.foot) * f.base
end

-- Worth a word? They're never pointed out till they've given themselves away
function Copse.tips(axe: boolean): { string }
	local out = {}
	if clock - Copse.over < 0.5 then
		table.insert(out, "behind")
	end
	if clock - Copse.crept < 4 then
		for t in Copse.all do
			if t.held and t.shown > 0.7 and t.near < 50 then
				table.insert(out, "stander")
				break
			end
		end
	end
	if clock - Copse.fought < 0.5 then
		table.insert(out, if axe then "timber" else "unmarked")
	end
	return out
end

function Copse.step(dt: number)
	clock += dt
end

return Copse
