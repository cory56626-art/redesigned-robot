--!strict
-- A gun in your hands: bringing it up, letting it off, getting the next one round to the barrel, feeding it, and talking
-- it round when it won't. What it does is worked out here, at once, from the same sums the server has (shared/Guns); all
-- the server's told is what you did.
--
-- Whatever your hands are busy with is a little piece of script that takes as long as it takes (`job`). It moves the
-- parts of the gun (open, slide, lift...) and sends each hand from one place on it to another (`send`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Look = require(Shared.EquipmentLook)
local Guns = require(Shared:WaitForChild("Guns"))
local Hash = require(Shared:WaitForChild("Hash"))
local Net = require(Shared:WaitForChild("Net"))
local Rig = require(Shared:WaitForChild("Rig"))
local Spring = require(Shared:WaitForChild("Spring"))
local Body = require(script.Parent.Body)
local Diagnostics = require(script.Parent.Diagnostics)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)
local Shots = require(script.Parent.Shots)
local Sky = require(script.Parent.Sky)

type Place = (at: CFrame) -> (CFrame, string) -- given where the gun is: where the wrist goes, and what the fingers do
type Arm = {
	side: string, from: Place, to: Place, k: number, rate: number, -- on its way from one to the other
	want: number, lent: number, fade: number, -- whether it's the gun's at all just now, and how far it's come over to that
	rel: CFrame, pose: string, -- where it is now, from the gun
}
type Poses = { carry: CFrame, run: CFrame, hip: CFrame, load: CFrame, dump: CFrame?, clear: CFrame }

local suppressed = false
local Gun = {
	g = nil :: Guns.Gun?, -- the one you've got out
	live = 0, spent = 0, jam = 0, pocket = 0, -- in it; in it and no use; how many good heaves off going again; and on you
	busy = "", -- what your hands are in the middle of: cycle, late, clear, load
	aimed = 0, up = false, -- how far it's come up to your eye, and whether that's where you want it
	known = false, -- you know it's empty
	said = Instance.new("BindableEvent"), -- (what), for whoever's got something to say about it
}

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, clamp, min, max, abs = math.sin, math.cos, math.clamp, math.min, math.max, math.abs
local random = math.random

-- In the camera's axes, from your eye to the middle of the grip
local POSES: { [string]: Poses } = {
	gun38 = {
		carry = CF(0.42, -0.62, -1.1) * A(-0.28, 0.12, 0), run = CF(0.44, -0.66, -0.9) * A(0.8, 0.12, 0.1), hip = CF(0.25, -0.4, -1.2) * A(0.03, 0.05, 0),
		load = CF(0.17, -0.45, -1.0) * A(-0.5, 0.12, 0.2), dump = CF(0.1, -0.34, -1.0) * A(0.95, 0.35, 0.2), clear = CF(0.14, -0.4, -1.05) * A(0.12, 0.4, 0.3),
	},
	gun12 = {
		carry = CF(0.34, -0.66, -0.6) * A(-0.1, 0.24, 0.04), run = CF(0.3, -0.8, -0.6) * A(0.5, 0.75, 0.25), hip = CF(0.27, -0.52, -0.92) * A(0.04, 0.05, 0),
		load = CF(0.22, -0.52, -0.7) * A(0.3, 0.5, -0.95), clear = CF(0.24, -0.52, -0.82) * A(0.12, 0.3, 0.2),
	},
	rifle = {
		carry = CF(0.34, -0.68, -0.6) * A(-0.1, 0.24, 0.04), run = CF(0.3, -0.8, -0.6) * A(0.5, 0.75, 0.25), hip = CF(0.27, -0.55, -0.92) * A(0.04, 0.05, 0),
		load = CF(0.14, -0.6, -0.86) * A(0.16, 0.24, 0.12), clear = CF(0.2, -0.56, -0.86) * A(0.12, 0.26, 0.2),
	},
}
-- How much a thumb's forgiven, looking down the sights and not (radians)
local Aim = require(script.Parent.Aim)
local ELBOW, LEAN = V(0.8, -0.6, 0), 0.15
local RAISE, TAP = 0.2, 0.18 -- how long the big button's held before that means you're aiming; and how short a pull on the other one is a shove
local STAY = 0.75 -- how long it stays up after a shot from the glass

local clock = 0
local load, seed, rev, wear = 0, 1, 0, 1
local truth: { load: number, rev: number, wear: number }? = nil -- the last the server said, if it's not what your hands think
local acted = -1e3
local fed: { number } = {} -- rounds that have gone in and haven't been answered for
local wheel: { string } = { "", "", "", "", "", "" } -- what's in each chamber

local job: thread?, stop = nil, false
local open, spin, ham, slide, lift, push = 0, 0, 0, 0, 0, 0
local work, workTo, workAt, workGoal = 0, 0, CFrame.identity, CFrame.identity
local level, levelTill = 0, -1e3
local held, pressed, pending, lowerAt = false, -1e3, nil :: number?, nil :: number?
local due, idle = false, 0 -- it's been fired since it was last seen to; and how long your hands have had nothing to do
local stuckAt = -1e3 -- when it stopped going
local raised, raisedAt, fired = false, -1e3, false -- the other button
local rec, recv = Vector3.zero, Vector3.zero -- the kick: up, round, back
local squeeze = 0 -- the finger on the trigger
local dudIn = false -- what's in the way of the next one is a live-looking round, and not an empty
local inFingers: string? = nil
local hipSway = Vector3.zero
local hadG: Guns.Gun? = nil
local upAt = -1e3 -- when it came up to your eye

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- Your two hands --------------------------------------------------------------------------------------------------------

local function nowhere(at: CFrame): (CFrame, string)
	return at, "relax"
end
local function newArm(side: string): Arm
	return { side = side, from = nowhere, to = nowhere, k = 1, rate = 1, want = 0, lent = 0, fade = 5, rel = CFrame.identity, pose = "relax" }
end
local left, right = newArm("L"), newArm("R")

-- to: somewhere on the gun, or nothing, and it goes back to what it'd be doing without one
local function send(a: Arm, to: Place?, secs: number)
	local rate = 1 / max(secs, 0.03)
	a.fade = rate
	if not to then
		a.want = 0
		return
	end
	if a.lent > 0.02 then
		local rel, pose = a.rel, a.pose
		a.from = function(at: CFrame): (CFrame, string)
			return at * rel, pose
		end
	else
		a.from = to
	end
	a.to, a.k, a.rate, a.want = to, 0, rate, 1
end

local function where(a: Arm, at: CFrame): (CFrame, string)
	local k = smooth(a.k)
	local w1, p1 = a.from(at)
	local w2, p2 = a.to(at)
	local w = w1:Lerp(w2, k)
	-- hands travel in a curve, not a line
	local far = (w2.Position - w1.Position).Magnitude
	w += Body.cf:VectorToWorldSpace(V(0, -0.1, 0.06)) * (min(1, far) * sin(k * math.pi))
	a.rel, a.pose = at:ToObjectSpace(w), if k > 0.55 then p2 else p1
	return w, a.pose
end

-- A hand closed round something. In the gun's own axes: which part of it; which way the thumb points; which way the hand
-- lies across it; and half how thick it is
local function bar(side: string, at: () -> Vector3, along: Vector3, way: Vector3, thick: number, pose: string): Place
	return function(gun: CFrame): (CFrame, string)
		return Rig.grasp(side, gun * at(), gun:VectorToWorldSpace(along.Unit), gun:VectorToWorldSpace(way.Unit), thick), pose
	end
end
-- And one laid flat against it. out: which way that side of it faces; fingers: which way they point
local function flat(side: string, at: () -> Vector3, out: Vector3, fingers: Vector3): Place
	return function(gun: CFrame): (CFrame, string)
		return Hands.palm(side, gun * at(), gun:VectorToWorldSpace(out.Unit), gun:VectorToWorldSpace(fingers.Unit)), "flat"
	end
end
-- Down beside your hip, where the pocket is
local function pocket(side: string): Place
	local s = if side == "L" then -1 else 1
	return function(_gun: CFrame): (CFrame, string)
		local you = CF(Body.cf.Position) * A(0, Body.yaw, 0)
		return Hands.palm(side, you * V(0.5 * s, -1.62, -0.42), you:VectorToWorldSpace(V(0.9 * s, 0.1, -0.4).Unit), you:VectorToWorldSpace(V(-0.1 * s, -0.9, -0.42).Unit)), "hook"
	end
end

-- The revolver's cylinder, and what it's hung on, wherever that's got to
local AXLE = V(0, 0.1833, 0)
local function crane(): CFrame
	return CF(-0.02 * open, 0.11, 0) * A(0, 0, 1.47 * open) * CF(0, -0.11, 0)
end
local function chamber(i: number): CFrame
	-- the middle of a round that's all the way in
	local a = math.pi / 2 + (i + spin) * math.pi / 3
	return crane() * CF(0.044 * cos(a), AXLE.Y + 0.044 * sin(a), -0.2063)
end
-- The rifle's bolt handle
local function knob(): Vector3
	local a = 1.3 * lift
	return V(0.131 * cos(a) + 0.091 * sin(a), 0.231 + 0.131 * sin(a) - 0.091 * cos(a), -0.497 + 0.33 * slide)
end

-- A round between finger and thumb, on its way in. fingers, palm: which way they point, and which way it faces, as you look at
-- it while you're loading: turned to you, so you see what you're doing. by: where along the round they have it
type Feed = { side: string, hand: CFrame }
local function between(gun: string, side: string, fingers: Vector3, palm: Vector3, by: number): Feed
	local y = fingers.Unit
	local z = (palm - y * palm:Dot(y)).Unit
	local turn = POSES[gun].load.Rotation:Inverse() * CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
	return { side = side, hand = CF(V(0, 0, by) - turn * V(if side == "L" then -0.07 else 0.07, 0.361, 0.234)) * turn }
end
local FEED: { [string]: Feed } = {
	gun38 = between("gun38", "L", V(0.74, 0.12, -0.66), V(0.42, 0.34, 0.84), 0.045),
	gun12 = between("gun12", "L", V(0.7, 0.42, -0.58), V(0.6, 0.1, 0.8), 0.06),
	rifle = between("rifle", "R", V(-0.78, -0.12, -0.6), V(-0.5, 0.05, 0.86), 0.07),
}
-- where it is, in the gun's axes, its nose toward -Z
local function feedAt(g: Guns.Gun): CFrame
	if g.works == "wheel" then
		return CF((chamber(0) * CF(0, 0, 0.24 * (1 - push))).Position)
	elseif g.works == "pump" then
		return CF(0, -0.05 + 0.1 * push, -0.5 - 0.17 * push) * A(0.22 * (1 - push), 0, 0)
	end
	return CF(0.01, 0.4 - 0.17 * push, -0.57) * A(-0.1 * (1 - push), 0, 0)
end
local function feeding(g: Guns.Gun): Place
	local f = FEED[g.pattern or g.name]
	return function(gun: CFrame): (CFrame, string)
		return gun * feedAt(g) * f.hand, "round"
	end
end

local FORE: { [string]: Place } = {
	gun12 = bar("L", function(): Vector3
		return V(0, 0.077, -1.2 + 0.348 * slide)
	end, V(-0.35, 0, -0.94), V(0.9, 0.18, -0.34), 0.085, "fat"),
	rifle = bar("L", function(): Vector3
		return V(0, 0.075, -1.1)
	end, V(-0.35, 0, -0.94), V(0.9, 0.18, -0.34), 0.085, "fat"),
}
local CUP = bar("L", function(): Vector3
	return V(-0.02, -0.035, -0.05)
end, V(0, 0.95, -0.3), V(0.35, -0.25, -0.9), 0.12, "fat")
local WHEEL = bar("L", function(): Vector3
	return (crane() * CF(0, AXLE.Y, -0.3)).Position
end, V(0.05, 0.4, -0.9), V(0.75, -0.6, -0.25), 0.075, "fat") -- round the cylinder, from the left and over the top
local ROD = flat("L", function(): Vector3
	return (crane() * CF(0, AXLE.Y, -0.47)).Position
end, V(0, 0, -1), V(0.4, 0.9, 0))
local SHUT = flat("L", function(): Vector3
	return (crane() * CF(-0.07, AXLE.Y, -0.3)).Position
end, V(-1, 0, 0), V(0, 0.75, -0.66))
local KNOB = bar("R", knob, V(-0.1, 0.9, 0.42), V(-0.5, -0.05, -0.86), 0.03, "knob")
local POCKET = { L = pocket("L"), R = pocket("R") } :: { [string]: Place }

-- What's in it --------------------------------------------------------------------------------------------------------------

local function read()
	local g = Gun.g
	local live, spent, jam = Guns.read(load)
	if jam > 0 and Gun.jam == 0 then
		stuckAt = clock
	end
	Gun.live, Gun.spent, Gun.jam = live, spent, jam
	if live > 0 or not g then
		Gun.known = false
	end
	if g and g.works == "wheel" then
		local a, b = 0, 0
		for _, x in wheel do
			a += if x == "live" then 1 else 0
			b += if x == "spent" then 1 else 0
		end
		if a ~= live or b ~= spent then
			-- the next to go is the one under the hammer, and they go round the one way
			local under = -spin
			for i = 0, 5 do
				wheel[(under - i) % 6 + 1] = if i < live then "live" elseif i >= 6 - spent then "spent" else ""
			end
		end
	end
end

local function did(what: string, after: number, ...: any)
	load, rev, acted = after, rev + 1, clock
	read()
	Net.Act:FireServer(what, ...)
end

local function noise(level: number)
	Body.noise("item", level, 0)
end

-- What your hands are doing about it -------------------------------------------------------------------------------------

local function pause(secs: number)
	local t = 0
	while t < secs do
		t += coroutine.yield() :: number
	end
end
local function over(secs: number, f: (k: number) -> ())
	local t = 0
	while t < secs do
		t = min(secs, t + (coroutine.yield() :: number))
		f(smooth(t / secs))
	end
end
local function start(name: string, f: () -> ())
	Gun.busy, stop = name, false
	job = coroutine.create(f)
end

-- Where it's held meanwhile
local function pose(at: CFrame)
	if work < 0.02 then
		workAt = at
	end
	workGoal, workTo = at, 1
end

-- Both hands back where they live
local function settle(secs: number)
	local g = Gun.g
	send(right, nil, secs)
	send(left, if g then FORE[g.pattern or g.name] else nil, secs)
	workTo = 0
end

-- Whatever that was, it's over, and the gun's as it would be
local function abandon()
	job, Gun.busy, pending, inFingers = nil, "", nil, nil
	due = true
	open, push, lift = 0, 0, 0
	slide = if Gun.jam > 0 and Gun.g and (Gun.g :: Guns.Gun).works ~= "wheel" then 0.3 else 0
	settle(0.15)
end

local function hull(g: Guns.Gun, mesh: string)
	-- out to the right, up, and back over your shoulder
	local at = Hands.frame * CF(g.port)
	Shots.throw(mesh, at, at:VectorToWorldSpace(V(7 + 3 * random(), 7 + 3 * random(), 1 + 2 * random())) + Body.vel)
end

-- The pump, or the bolt, there and back. what: whatever's thrown out on the way
local function rack(g: Guns.Gun, what: string?, quick: number)
	if g.works == "pump" then
		Ear.play("PumpBack", nil, {})
		noise(56)
		over(0.13 * quick, function(k: number)
			slide = max(slide, k)
		end)
		Haptics.play("rack", 0.8)
		if what then
			hull(g, what)
		end
		pause(0.05 * quick)
		Ear.play("PumpOn", nil, {})
		over(0.14 * quick, function(k: number)
			slide = 1 - k
		end)
		recv += V(-0.7, 0, 0.8)
		return
	end
	send(right, KNOB, 0.15 * quick)
	pause(0.14 * quick)
	Ear.play("BoltUp", nil, {})
	noise(54)
	over(0.1 * quick, function(k: number)
		lift = max(lift, k)
	end)
	Ear.play("BoltBack", nil, {})
	over(0.13 * quick, function(k: number)
		slide = max(slide, k)
	end)
	Haptics.play("rack", 0.8)
	if what then
		hull(g, what)
	end
	pause(0.05 * quick)
	Ear.play("BoltOn", nil, {})
	over(0.14 * quick, function(k: number)
		slide = 1 - k
	end)
	Ear.play("BoltDown", nil, {})
	over(0.09 * quick, function(k: number)
		lift = 1 - k
	end)
	Haptics.play("tap", 0.8)
	send(right, nil, 0.13 * quick)
	pause(0.12 * quick)
end

-- After one's gone off: what's between you and the next
local function cycle(g: Guns.Gun, what: string)
	if g.works == "wheel" then
		over(0.11, function(k: number)
			spin = math.floor(spin + 0.001) + k * 0.999
		end)
		spin = math.floor(spin + 0.5)
		Ear.play("CylTick", nil, { vol = 0.6 })
		pause(max(0, g.every - 0.13))
		return
	end
	pause(0.16)
	if what == "stick" then
		-- it starts back, and that's as far as it goes
		if g.works == "bolt" then
			send(right, KNOB, 0.15)
			pause(0.15)
			over(0.08, function(k: number)
				lift = k
			end)
		end
		Ear.play("GunStrain", nil, {})
		noise(52)
		over(0.09, function(k: number)
			slide = 0.3 * k
		end)
		Haptics.play("clang", 0.6)
		Gun.said:Fire("stick")
		pause(0.1)
		if g.works == "bolt" then
			send(right, nil, 0.14)
		end
		return
	end
	rack(g, if g.works == "pump" then "shell12" else "case762", 1)
end

-- Letting it off ----------------------------------------------------------------------------------------------------------

type Mark = { on: BasePart, at: Vector3, n: number }
type Met = { id: number, where: string, at: Vector3, n: number, k: number }

-- One of them, all the way to wherever it stops
local function trace(g: Guns.Gun, from: Vector3, way: Vector3, met: { [string]: Met }, marks: { Mark }, ends: { Vector3 }, loud: boolean)
	local at, far, k, through = from, 420, 1, g.through
	local seen: { [number]: boolean } = {}
	for _ = 1, 8 do
		local wall = Body.cast(at, way * far)
		local clear = if wall then wall.Distance else far
		for _, s in Herd.shot(at, way, clear) do
			if not seen[s.id] then
				seen[s.id] = true
				local key = s.id .. s.where
				local m = met[key]
				if m then
					m.n += 1
				else
					met[key] = { id = s.id, where = s.where, at = s.at, n = 1, k = k }
				end
				through -= 1
				k *= 0.75
				if through <= 0 then
					table.insert(ends, s.at)
					return
				end
			end
		end
		if not wall then
			local to = at + way * far
			Shots.splash(at, to, 0.14)
			table.insert(ends, to)
			return
		end
		local on = wall.Instance :: BasePart
		if Shots.splash(at, wall.Position, 0.14) then
			table.insert(ends, wall.Position)
			return -- (under the water it's only wet)
		end
		Shots.met(wall.Position, wall.Normal, on, wall.Material, if g.shot > 1 then 0.07 else 0.09, if g.shot > 1 then 0.35 else 0.75, loud and #marks == 0)
		local mark: Mark?
		for _, m in marks do
			if m.on == on then
				mark = m
			end
		end
		if mark then
			mark.n += 1
		else
			table.insert(marks, { on = on, at = wall.Position, n = 1 })
		end
		-- glass doesn't stop anything, and a door or a board doesn't stop a bullet
		local model = on.Parent
		local thin = on.Name == "Glass" or (g.shot == 1 and model ~= nil and model:IsA("Model") and model:GetAttribute("Id") ~= nil)
		if not thin then
			table.insert(ends, wall.Position)
			return
		end
		k *= if on.Name == "Glass" then 0.92 else 0.78
		at = wall.Position + way * 0.04 -- (which is inside it, and what you're inside doesn't stop you)
		far -= clear + 0.04
		if far < 1 then
			table.insert(ends, wall.Position)
			return
		end
	end
	table.insert(ends, at)
end

-- Both the crosshair and the shot follow the iron sights as they settle.
function Gun.sight(g: Guns.Gun): Vector3
	local bore = (Hands.cf * V(0,g.sight,g.muzzle.Z)).Unit
	return V(0,0,-1):Lerp(bore,smooth(Gun.aimed)).Unit
end

local function letOff(g: Guns.Gun, what: string)
	local cam = Body.cf
	local k = smooth(Gun.aimed)
	local way, help = Aim.shot(cam.Position,cam:VectorToWorldSpace(Gun.sight(g)),k)
	local loose = g.spread + g.loose * (1-k) * (1-.4*help)
	Diagnostics.note("aim", string.format("%s %s, helped %.0f%%", g.name, if k > 0.5 then "sights up" else "from the hip", 100 * help))
	local met: { [string]: Met }, marks: { Mark }, ends: { Vector3 } = {}, {}, {}
	local face = CFrame.lookAlong(cam.Position, way)
	local turn = random() * 6.283
	for i = 1, g.shot do
		local a = turn + i * 2.4
		local r = loose * (if g.shot > 1 then math.sqrt((i - 0.5) / g.shot) * (0.75 + 0.5 * random()) else math.sqrt(random()))
		trace(g, cam.Position, (face * A(r * sin(a), r * cos(a), 0)).LookVector, met, marks, ends, i <= 2)
	end
	local hits, list = {}, {}
	for _, m in met do
		local push = way * (g.push * m.n * m.k)
		Herd.bullet(m.id, m.where, push, clamp(0.65 + g.damage * m.n * m.k / 110, 0.7, 1.5), m.at)
		table.insert(hits, { m.id, m.where, m.n, m.k })
	end
	table.sort(marks, function(a: Mark, b: Mark): boolean
		return a.n > b.n
	end)
	for i, m in marks do
		if i <= 5 then
			table.insert(list, { m.on, m.at, m.n })
		end
	end
	local before = rev
	wear = max(0.02, wear - 1 / g.life)
	if g.works == "wheel" then
		wheel[-math.floor(spin + 0.5) % 6 + 1] = "spent"
	end
	did("shoot", Guns.after(g, load, what, seed, before), way, hits, list, ends)
	-- and what that's like
	local from = Hands.frame * g.muzzle
	Shots.bang(g.name, CFrame.lookAlong(from, way), true, Sky.inside > 0.5, suppressed)
	local two = g.fore ~= nil
	local side = if random() < 0.5 then -1 else 1
	recv += V(g.kick.Y * (if two then 1.35 else 2.4) * (0.9 + 0.2 * random()), g.kick.Z * side * (0.5 + 0.8 * random()), g.kick.X * 1.35)
	Body.jolt((if two then 1.7 else 1) * (0.9 + 0.2 * random()), side * 0.35, side * (if two then 0.7 else 0.35))
	Ear.ring = max(Ear.ring, clamp((Guns.report(g, suppressed) - 119) * 0.03 + (if Sky.inside > 0.5 then 0.72 else 0.42), 0, 0.85))
	Haptics.play("shot", if g.name == "gun38" then 0.75 else 1)
	Body.heard(Guns.report(g, suppressed))
	squeeze, ham = 0.16, 0
	levelTill = clock + 0.9
	fired = true
	Gun.said:Fire("fired")
end

local function able(): boolean
	return Body.alive and not Body.fallen and not Body.bed and Body.gripped <= 0 and Body.afloat < 0.3 and not Body.swimming and not Body.ladder and not Body.climb and not Body.aloft
		and Hands.item.gun ~= nil and Hands.item.gun == Gun.g and Hands.up > 0.6 and Hands.shoving <= 0 and Hands.stomping == nil and Hands.flail <= 0.3 and not Hands.wanted("R", "")
end

local function click(g: Guns.Gun)
	Ear.play("GunClick", nil, {})
	noise(40)
	Haptics.play("tap", 0.8)
	squeeze, ham = 0.16, 0
	recv += V(-0.5, 0, 0)
	levelTill = clock + 0.6
	if g.works == "wheel" and Gun.busy == "" then
		start("cycle", function()
			cycle(g, "click")
		end)
	end
end

-- The trigger, all the way back
local function pull(g: Guns.Gun)
	if g.fault then return end
	due = true
	if Gun.live < 1 then
		click(g)
		Gun.known = true
		Gun.said:Fire(if Gun.pocket > 0 then "empty" else "out")
		return
	end
	local what = Guns.pull(g, wear, seed, rev, load)
	if what == "dud" then
		dudIn = true
		if g.works == "wheel" then
			wheel[-math.floor(spin + 0.5) % 6 + 1] = "spent"
		end
		did("snap", Guns.after(g, load, what, seed, rev))
		click(g)
		Gun.said:Fire(if g.works == "wheel" then "dudwheel" else "dud")
	elseif what == "bind" then
		did("snap", Guns.after(g, load, what, seed, rev))
		Ear.play("GunStrain", nil, {})
		noise(46)
		Haptics.play("creak", 0.7)
		squeeze = 0.3
		recv += V(-0.9, 0.5, 0)
		levelTill = clock + 0.6
		Gun.said:Fire("bind")
	elseif what == "late" then
		-- a click; and then, while you're looking at it
		local wait = Guns.late(seed, rev)
		click(g)
		start("late", function()
			pause(wait)
			letOff(g, "late")
			Gun.said:Fire("late")
			cycle(g, "late")
		end)
	else
		dudIn = false
		letOff(g, what)
		start("cycle", function()
			cycle(g, what)
		end)
	end
end

-- Clearing it ---------------------------------------------------------------------------------------------------------------

local function clearing(g: Guns.Gun)
	start("clear", function()
		pose(POSES[g.pattern or g.name].clear)
		if g.works == "wheel" then
			send(left, WHEEL, 0.2)
		elseif g.works == "bolt" then
			send(right, KNOB, 0.16)
		end
		pause(0.2)
		while Gun.jam > 0 and not stop do
			local last = Gun.jam == 1
			if last and g.works ~= "wheel" then
				Ear.play("GunFree", nil, {})
				did("rack", Guns.load(Gun.live, Gun.spent, 0, 1))
				if g.works == "bolt" then
					right.k, right.to = 1, KNOB
				end
				rack(g, if dudIn then g.ammo elseif g.works == "pump" then "shell12" else "case762", 1.15)
				dudIn = false
				Gun.said:Fire("clear")
				break
			end
			-- a heave, and it gives a little
			Ear.play("GunStrain", nil, { pitch = 0.92 + 0.16 * random() })
			noise(50)
			Haptics.play("clang", 0.55)
			Body.effort = min(1.2, Body.effort + 0.02)
			did("rack", Guns.load(Gun.live, Gun.spent, Gun.jam - 1, 1))
			recv += V(1.6, 1.2 * (random() - 0.5), 1.8)
			if g.works == "wheel" then
				local base = spin
				over(0.12, function(k: number)
					spin = base + (if last then math.ceil(base + 0.01) - base else 0.14) * k
				end)
				if last then
					spin = math.floor(spin + 0.5)
					Ear.play("GunFree", nil, {})
					Ear.play("CylTick", nil, {})
					Gun.said:Fire("clear")
					pause(0.08)
					break
				end
			else
				local base = slide
				over(0.07, function(k: number)
					slide = base + 0.16 * k
				end)
				over(0.1, function(k: number)
					slide = base + 0.16 - 0.1 * k
				end)
			end
			pause(0.12) -- (and again, till it lets go. You've only to ask the once)
		end
		settle(0.2)
		pause(0.12)
	end)
end

-- Feeding it ------------------------------------------------------------------------------------------------------------------

local function wanting(g: Guns.Gun): boolean
	return not stop and Gun.pocket > 0 and Gun.live + Gun.spent < g.holds
end

-- To the pocket and back, for as many as there's room for: three at a time is what your fingers will hold
local function rounds(g: Guns.Gun, a: Arm)
	while wanting(g) do
		send(a, POCKET[a.side], 0.26)
		pause(0.25)
		Ear.play("RoundsPick", nil, {})
		pause(0.08)
		inFingers, push = g.ammo, 0
		send(a, feeding(g), 0.27)
		pause(0.25)
		for i = 1, 3 do
			if not wanting(g) then
				break
			elseif i > 1 then
				-- the next one, up from under your other fingers
				over(0.1, function(k: number)
					push = 1 - k
				end)
				inFingers = g.ammo
				pause(0.03)
			end
			over(0.13, function(k: number)
				push = k
			end)
			Ear.play(if g.works == "pump" then "ShellIn" else "RoundIn", nil, {})
			noise(42)
			Haptics.play("press", 1)
			inFingers = nil
			if g.works == "wheel" then
				wheel[-math.floor(spin + 0.5) % 6 + 1] = "live"
			end
			did("feed", Guns.load(Gun.live + 1, Gun.spent, 0, select(4, Guns.read(load))))
			Gun.pocket -= 1
			table.insert(fed, rev)
			if g.works == "wheel" and wanting(g) then
				local base = math.floor(spin + 0.5)
				over(0.07, function(k: number)
					spin = base + k
				end)
			end
		end
		inFingers = nil
	end
end

local function loading(g: Guns.Gun)
	local P = POSES[g.pattern or g.name]
	start("load", function()
		Ear.play("Cloth", nil, { vol = 0.5 })
		pose(P.load)
		if g.works == "wheel" then
			spin = math.floor(spin + 0.5)
			send(left, WHEEL, 0.18)
			pause(0.15)
			Ear.play("CylOpen", nil, {})
			noise(46)
			over(0.15, function(k: number)
				open = k
			end)
			if Gun.spent > 0 then
				pose(P.dump or P.load)
				send(left, ROD, 0.2)
				pause(0.27)
				Ear.play("CasesFall", nil, {})
				noise(48)
				Haptics.play("tap", 0.9)
				recv += V(1.2, 0, 0.6)
				for i, x in wheel do
					if x == "spent" then
						local at = Hands.frame * chamber(i - 1)
						Shots.throw("case38", at * CF(0, 0, 0.16), at:VectorToWorldSpace(V(random() - 0.5, random() - 0.5, 3.5 + random())) + Body.vel)
						wheel[i] = ""
					end
				end
				did("tip", Guns.load(Gun.live, 0, 0, select(4, Guns.read(load))))
				pause(0.2)
				pose(P.load)
				pause(0.06)
			end
			-- round to the first one with nothing in it
			for _ = 1, 6 do
				if wheel[-math.floor(spin + 0.5) % 6 + 1] == "" then
					break
				end
				spin += 1
			end
			rounds(g, left)
			send(left, SHUT, 0.17)
			pause(0.14)
			-- and round to one that's worth firing
			for _ = 1, 6 do
				if Gun.live == 0 or wheel[-math.floor(spin + 0.5) % 6 + 1] == "live" then
					break
				end
				spin -= 1
			end
			over(0.11, function(k: number)
				open = 1 - k
			end)
			Ear.play("CylClose", nil, {})
			noise(50)
			Haptics.play("tap", 1)
			recv += V(0.4, -1.1, 0)
		elseif g.works == "pump" then
			local dry = Gun.live == 0
			pause(0.18)
			rounds(g, left)
			send(left, FORE[g.pattern or g.name], 0.2)
			workTo = 0
			pause(0.2)
			if dry and Gun.live > 0 then
				rack(g, nil, 1)
			end
		else
			send(right, KNOB, 0.16)
			pause(0.15)
			Ear.play("BoltUp", nil, {})
			noise(52)
			over(0.1, function(k: number)
				lift = k
			end)
			Ear.play("BoltBack", nil, {})
			over(0.13, function(k: number)
				slide = k
			end)
			rounds(g, right)
			send(right, KNOB, 0.2)
			pause(0.18)
			Ear.play("BoltOn", nil, {})
			noise(52)
			over(0.14, function(k: number)
				slide = 1 - k
			end)
			Ear.play("BoltDown", nil, {})
			over(0.09, function(k: number)
				lift = 1 - k
			end)
			Haptics.play("tap", 0.8)
		end
		settle(0.2)
		pause(0.14)
		Gun.said:Fire("loaded")
	end)
end

-- What you want of it ---------------------------------------------------------------------------------------------------------

-- Is there anything your hands could usefully do to it? jam: it won't go; empty: it can't; short: it's not full
function Gun.need(): string?
	local g = Gun.g
	if not g or g.fault or Gun.busy == "load" or Gun.busy == "clear" then
		return nil
	elseif Gun.jam > 0 then
		return "jam"
	elseif Gun.pocket < 1 then
		return nil
	elseif Gun.live == 0 then
		return "empty"
	end
	return if Gun.live < g.holds then "short" else nil
end

-- See to it, whichever of those it is
function Gun.see(): boolean
	local g = Gun.g
	local need = Gun.need()
	if not g or not need or not able() or (Gun.busy ~= "") then
		return false
	end
	Gun.lower()
	if need == "jam" then
		clearing(g)
	else
		loading(g)
	end
	return true
end

-- What the big button says
function Gun.word(): string?
	if Gun.g and Gun.g.fault then return "INSPECT" end
	if not Gun.g then
		return nil
	elseif Gun.busy == "load" then
		return if Gun.live > 0 then "STOP" else "LOAD"
	elseif Gun.jam > 0 then
		return "CLEAR"
	elseif Gun.live == 0 and Gun.known then
		return if Gun.pocket > 0 then "LOAD" else "EMPTY"
	end
	return "FIRE"
end

function Gun.press()
	local g = Gun.g
	if g and g.fault then
		Gun.said:Fire(g.fault)
		return
	end
	if not g then
		return
	end
	held, pressed = true, clock
	if Gun.busy == "load" then
		if Gun.live > 0 then
			stop, due = true, false -- that'll do
		end
		return -- (nothing in it yet: they want it to go off, and this is the quickest way there is)
	elseif Gun.busy == "clear" then
		return
	elseif Gun.jam > 0 and Gun.busy == "" then
		if able() then
			clearing(g)
		end
		return
	elseif Gun.live == 0 and Gun.known and Gun.pocket > 0 then
		Gun.see()
		return
	end
	if Input.device ~= "touch" then
		pending = clock
	end
end

function Gun.release()
	if not held then
		return
	end
	held = false
	if Input.device == "touch" and Gun.g and Gun.busy ~= "load" and Gun.busy ~= "clear" and clock - pressed < 30 and lowerAt ~= -1 then
		pending = clock
		if Gun.up then
			lowerAt = clock + STAY
		end
	end
	if lowerAt == -1 then
		lowerAt = nil
	end
end

-- The other button: up to your eye for as long as it's down
function Gun.raise()
	raised, raisedAt, fired = true, clock, false
	if Gun.busy == "load" then
		stop = true
	end
end
-- true if that was only a tap, and what you wanted was to get somebody off you
function Gun.drop(): boolean
	raised = false
	return Gun.g ~= nil and clock - raisedAt < TAP and not fired and Gun.busy ~= "load"
end

-- Down from your eye, whoever wanted it there
function Gun.lower()
	Gun.up, raised, pending = false, false, nil
	lowerAt = if held then -1 else nil -- (and letting go of the button now doesn't mean anything)
end

-- Something's happened that your hands have to stop for
function Gun.shaken()
	if Gun.busy == "load" or Gun.busy == "clear" then
		stop, due = true, true
	end
end

type Bag = { tools: { any }, hand: number, counts: { [string]: number } }

local function believe()
	local t = truth
	if t and (t.rev >= rev or clock - acted > 1.2) then
		load, rev, wear, truth = t.load, t.rev, t.wear, nil
		read()
	end
end

-- What the server says you've got, or your own hand's just gone to something else
function Gun.bag(bag: Bag)
	local t = bag.tools[bag.hand]
	suppressed = t ~= nil and t.suppressed == true
	local g = if t then Guns.all[t.name] else nil
	if g ~= Gun.g or (g and (t.seed or 1) ~= seed) then
		if Gun.busy == "late" and Gun.g then
			letOff(Gun.g :: Guns.Gun, "late") -- it was never going to wait for you to put it away
		end
		Gun.g = g
		truth, fed = nil, {}
		if g then
			load, seed, rev, wear = t.load or 0, t.seed or 1, t.rev or 0, t.wear or 1
			spin = 0
			table.clear(wheel)
			for i = 1, 6 do
				wheel[i] = ""
			end
		end
		read()
		abandon()
		Gun.lower()
		Gun.known, dudIn = false, false
		level, levelTill = 0, -1e3
		if g and not g.fault then
			Gun.said:Fire("hold")
		end
	elseif g then
		truth = { load = t.load or 0, rev = t.rev or 0, wear = t.wear or 1 }
		believe()
	end
	if g then
		for i = #fed, 1, -1 do
			if fed[i] <= (t.rev or 0) then
				table.remove(fed, i)
			end
		end
		Gun.pocket = max(0, (bag.counts[g.ammo] or 0) - #fed)
	end
end

-- Every frame, before your hands ----------------------------------------------------------------------------------------------

local wished = false
function Gun.step(dt: number)
	clock += dt
	local g = Gun.g
	if not g or Hands.item.gun ~= g then
		-- put away, or not out yet
		Body.aiming = false
		Gun.aimed = max(0, Gun.aimed - dt * 6)
		Input.calm, Input.pace = 1, 1
		hadG = nil
		if not Hands.item.gun then
			Hands.hold = nil
		end
		return
	end
	local two = g.fore ~= nil
	local P = POSES[g.pattern or g.name]
	if hadG ~= g then
		hadG = g
		due = false
		left.lent, right.lent = 0, 0
		settle(0.2)
		left.lent = if two then 1 else 0
		rec, recv = Vector3.zero, Vector3.zero
	end
	believe()
	local ok = able()
	if not ok and Gun.busy ~= "" and Gun.busy ~= "cycle" and Gun.busy ~= "late" then
		if Hands.shoving > 0 or Hands.stomping or Hands.flail > 0.3 or not Body.alive or Body.fallen or Body.afloat >= 0.3 or Body.ladder or Body.climb or Body.aloft or Body.gripped > 0 then
			abandon()
		end
	end
	-- wanting to run, afresh, is wanting to be done with it
	if Input.wish and not wished and (Gun.busy == "load" or Gun.busy == "clear") then
		stop, due = true, true
	end
	wished = Input.wish

	-- up, or down
	local want = raised
	if Input.device == "touch" then
		if held and lowerAt ~= -1 and clock - pressed > RAISE and Gun.jam == 0 and Gun.busy ~= "load" and Gun.busy ~= "clear" then
			want, lowerAt = true, nil
		elseif lowerAt and (lowerAt :: number) > clock then
			want = true
		end
	end
	if not ok or g.fault or Gun.busy == "load" or Gun.busy == "clear" or Hands.flare or Hands.reaching("watch") or Hands.wanted("L", "") then
		want = false
	end
	if want and not Gun.up then
		upAt = clock
		Ear.play("GunUp", nil, { vol = 0.7 })
		if not two and not Hands.light and not Hands.flare then
			send(left, CUP, 0.2)
		end
	elseif Gun.up and not want and not two and Gun.busy ~= "load" and Gun.busy ~= "clear" then
		send(left, nil, 0.22)
	end
	Gun.up = want
	if not two and want and Hands.light and left.want > 0 then
		send(left, nil, 0.15) -- that hand's got the torch in it
	end
	Gun.aimed = clamp(Gun.aimed + (if want then dt / g.up else -dt / (g.up * 0.8)), 0, 1)
	if want and g.works == "wheel" and Gun.aimed > 0.7 and ham == 0 and Gun.busy == "" and Gun.live + Gun.spent > 0 and squeeze <= 0 then
		ham = 0.001
		Ear.play("HamBack", nil, {})
		noise(36)
		Haptics.play("press", 0.8)
	elseif not want and ham > 0 and Gun.busy == "" then
		ham = max(0, ham - dt * 8)
	elseif ham > 0 then
		ham = min(1, ham + dt * 11)
	end

	-- whatever they're in the middle of
	local j = job
	if j then
		local fine, err = coroutine.resume(j, dt * Body.deft)
		if not fine then
			abandon()
			error(err)
		elseif coroutine.status(j) == "dead" and job == j then
			job, Gun.busy = nil, ""
		end
	end
	if held and Gun.jam > 0 and Gun.busy == "" and pressed > stuckAt and ok then
		clearing(g) -- (you'd started in on it before your hands were free)
	end
	-- down, and nothing left in it: your hands see to that by themselves, unless you've told them to leave it
	if want or held or raised or Gun.busy ~= "" or not ok or Input.wish or Hands.guard > 0 or Hands.wanted("L", "") then
		idle = 0
	else
		idle += dt
	end
	if due and idle > 0.35 then
		due = false
		if Gun.need() == "empty" then
			Gun.see()
		end
	end
	-- and the trigger
	local p = pending
	if p then
		if Gun.busy == "" and ok and Gun.jam == 0 then
			levelTill = max(levelTill, clock + 0.3)
			if level > 0.8 or Gun.aimed > 0.85 then
				pending = nil
				pull(g)
			elseif clock - p > 0.7 then
				pending = nil
			end
		elseif clock - p > 0.32 then
			pending = nil
		end
	end
	squeeze = max(0, squeeze - dt)

	-- where that puts it
	level = clamp(level + (if clock < levelTill and ok then dt / 0.075 else -dt / 0.3), 0, 1)
	work += (workTo - work) * Spring.ease(if workTo > work then 13 else 10, dt)
	if workTo == 0 and work < 0.01 then
		work = 0
	end
	workAt = workAt:Lerp(workGoal, Spring.ease(11, dt))
	rec, recv = Spring.vec(rec, recv, Vector3.zero, if two then 3.6 else 4.6, 0.6, dt)
	rec = V(clamp(rec.X, -0.3, 0.7), clamp(rec.Y, -0.3, 0.3), clamp(rec.Z, -0.2, 0.5))
	local aim = smooth(Gun.aimed)
	local at = P.carry:Lerp(P.run, smooth(clamp(Hands.running, 0, 1)))
	at = at:Lerp(P.hip, smooth(level))
	at = at:Lerp(workAt, clamp(work, 0, 1))
	-- it's never still. It goes with your breath, and your arms, and how cold they are; and holding your breath helps, for a bit
	local sway = 0.0042 + 0.013 * min(1, Body.effort) + 0.012 * Body.arm + 0.012 * max(0, Body.cold - 0.3) + 0.006 * Body.fear + 0.006 * clamp(Body.speed / 6, 0, 1.5)
	sway *= (if Body.held then 0.35 else 1) * (1 - 0.3 * Body.crouch) * (if two then 1 else 1.25) * (if not two and left.lent < 0.5 then 1.4 else 1)
	local sx = sway * (1.5 * Hash.wander(clock * 0.55, 31) + 0.5 * Hash.wander(clock * 1.7, 32))
	local sy = sway * (1.2 * Hash.wander(clock * 0.5, 33) + 0.4 * Hash.wander(clock * 1.9, 34) + 0.9 * sin(Body.breath - 0.4) * (if Body.held then 0 else 1))
	hipSway = V(sx, sy, 0)
	local sights = A(sy, sx, 0) * CF(0, -g.sight, -g.eye)
	at = at:Lerp(sights, aim)
	-- the kick: back into you, and round the end of whatever's holding it
	local butt = if two then 0.55 else 0.1
	at = at * CF(0, 0, butt + rec.Z) * A(rec.X, rec.Y, rec.Y * 0.4) * CF(0, 0, -butt)

	left.k, right.k = min(1, left.k + dt * left.rate), min(1, right.k + dt * right.rate)
	left.lent += clamp(left.want - left.lent, -dt * left.fade, dt * left.fade)
	right.lent += clamp(right.want - right.lent, -dt * right.fade, dt * right.fade)
	Hands.hold = {
		rest = at, slack = (1 - 0.86 * aim) * (1 - 0.45 * clamp(work, 0, 1)) * (1 - 0.3 * level * (1 - aim)),
		elbow = (if two then ELBOW else V(0.75, -0.62, 0.25)):Lerp(V(0.3, -1, -0.1), if two then 0 else 0.7 * aim), lean = if two then LEAN * max(aim, level) else 0,
		turn = if two then 0.34 + 0.12 * max(aim, level) else 0.12 * aim,
		finger = if squeeze > 0.04 then "pull" else "trigger",
		left = function(gun: CFrame): (CFrame, string)
			return where(left, gun)
		end,
		right = function(gun: CFrame): (CFrame, string)
			return where(right, gun)
		end,
		leftK = if Hands.flare then 0 else smooth(left.lent), rightK = smooth(right.lent),
	}

	-- your head turns slower with it up, and slower again across somebody; and your feet mind what your hands are doing
	local calm = 1 + (g.narrow / 68 - 1) * aim
	if aim > 0.5 and Input.device ~= "keys" and Aim.strength() > 0 then
		local _, off = Herd.lead(Body.cf.Position, Body.cf.LookVector, 0.1, true)
		if off < 0.1 then
			calm *= 1 - .5*Aim.strength()
		end
	end
	local turn, tilt = Aim.follow(Body.cf.Position, Body.cf.LookVector, if Gun.up then aim else 0, clock - upAt, Input.look, dt)
	Body.yaw += turn
	Body.pitch = clamp(Body.pitch + tilt, -1.38, 1.35)
	Input.calm = calm
	Input.pace = if Gun.up then 0.55 elseif Gun.busy == "load" or Gun.busy == "clear" or level > 0.5 then 0.62 else 1
end

-- And after them: the thing itself ---------------------------------------------------------------------------------------------

type Set = { trim: {Look.Trim}, parts: { [string]: BasePart }, all: { BasePart }, there: boolean }
local sets: { [string]: Set } = {}
local props: any
local sleeve: Part?
local folder: Instance

local function piece(name: string): BasePart
	local p = props:WaitForChild(name):Clone() :: BasePart
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	return p
end

local function make(g: Guns.Gun): Set
	local s: Set = { trim = {}, parts = {}, all = {}, there = false }
	local function add(key: string, name: string)
		local p = piece(name)
		s.parts[key] = p
		table.insert(s.all, p)
	end
	for _, x in g.pieces do
		add(x.name, x.name)
		Look.finish(s.parts[x.name],g.name)
		if x.name=="gun12_frame" then s.trim=Look.trim(s.parts[x.name],g.name,x.at) end
	end
	add("held", g.ammo)
	if g.works == "wheel" then
		for i = 1, 6 do
			add("live" .. i, "round38")
			add("spent" .. i, "case38")
		end
	end
	sets[g.name] = s
	return s
end

function Gun.start()
	props = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
	folder = workspace:WaitForChild("World"):WaitForChild("Bodies")
end

local NOWHERE = CF(0, -260, 0)

local function showSleeve(g: Guns.Gun?)
	if not g or not suppressed or g.name ~= "gun38" or not Hands.visible or Hands.benched then
		if sleeve then sleeve.Parent = nil end
		return
	end
	local part = sleeve or Instance.new("Part")
	if not sleeve then
		sleeve = part
		part.Name, part.Shape = "Sleeve", Enum.PartType.Cylinder
		part.Size, part.Color = V(.46,.139,.139), Color3.fromRGB(58,55,48)
		part.Material = Enum.Material.Metal
		part.Anchored, part.CanTouch, part.CanQuery, part.CanCollide = true, false, false, false
	end
	part.CFrame = Hands.frame * CF(g.muzzle) * CF(0,0,-.18) * A(0,math.pi/2,0)
	part.Parent = folder
end

function Gun.show()
	showSleeve(Hands.item.gun)
	local g = Hands.item.gun
	for name, s in sets do
		if s.there and (not g or g.name ~= name) then
			s.there = false
			for _, p in s.all do
				p.Parent = nil
			end
		end
	end
	if not g then
		return
	end
	local s = sets[g.name] or make(g)
	if not s.there then
		s.there = true
		for _, p in s.all do
			p.Parent = folder
		end
	end
	local away = not Hands.visible or Hands.benched or Body.afloat > 0.5 or Body.ladder ~= nil or (Body.climb ~= nil and Body.climb.ladder ~= nil)
	for _, p in s.all do
		p.LocalTransparencyModifier = if away then 1 else 0
	end
	local gun = Hands.frame
	for _, x in g.pieces do
		local at = CF(x.at)
		if x.name == "gun38_cyl" then
			at = crane() * CF(AXLE) * A(0, 0, spin * math.pi / 3) * CF(-AXLE) * at
		elseif x.name == "gun38_arm" then
			at = crane() * at
		elseif x.name == "gun38_ham" then
			at = CF(0, 0.1613, -0.0862) * A(0.75 * (if squeeze > 0.12 then 0 else ham), 0, 0) * CF(0, -0.1613, 0.0862) * at
		elseif x.name == "gun12_pump" then
			at = CF(0, 0, 0.348 * slide) * at
		elseif x.name == "gun12_bolt" then
			at = CF(0, 0, 0.26 * slide) * at
		elseif x.name == "rifle_bolt" then
			at = CF(0, 0.231, 0.33 * slide) * A(0, 0, 1.3 * lift) * CF(0, -0.231, 0) * at
		elseif x.name == "rifle_cock" then
			at = CF(0, 0, 0.33 * slide) * at
		end
		s.parts[x.name].CFrame = gun * at
	end
	for _,x in s.trim do
		x.part.CFrame=s.parts.gun12_frame.CFrame*x.at
		x.part.LocalTransparencyModifier=if away then 1 else 0
	end
	if g.works == "wheel" then
		for i = 1, 6 do
			local on = if open > 0.05 then wheel[i] else ""
			local at = gun * chamber(i - 1)
			s.parts["live" .. i].CFrame = if on == "live" then at else NOWHERE
			s.parts["spent" .. i].CFrame = if on == "spent" then at * CF(0, 0, 0.0187) else NOWHERE
		end
	end
	local f = FEED[g.pattern or g.name]
	s.parts.held.CFrame = if inFingers then Hands.bone("Hand" .. f.side) * f.hand:Inverse() else NOWHERE
	-- and the world narrows to what's at the other end of it
	local aim = smooth(Gun.aimed)
	Body.aiming = Gun.aimed > 0.5
	if aim > Body.narrow then
		Body.narrow, Body.narrowed = aim, g.narrow
	end
end

-- For anybody looking in from outside (the tests do)
function Gun.how(): { [string]: any }
	return { open = open, spin = spin, ham = ham, slide = slide, lift = lift, work = work, level = level, rec = rec, load = load, rev = rev, wear = wear, seed = seed, pending = pending ~= nil, fingers = inFingers, wheel = table.concat(wheel, ","), left = left.lent, right = right.lent, sway = hipSway, motion = Settings.motion, up = abs(rec.X) }
end

return Gun
