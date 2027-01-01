--!strict
--!optimize 2
-- How anything on hooves gets about. There isn't an animation in here, and there isn't one anywhere else for what's made
-- with it: every foot's put down on the ground that's really there, stays where it was put while the rest of the animal goes
-- over the top of it, and is picked up again when its turn comes round or it's been stretched as far as it'll go. Its back,
-- its neck, and everything that hangs off it, follow on from that.
--   What kind of animal it is, and how it holds itself, is its own business (Wendigo, Goat). plan.pose says where it wants
-- its hips and its back and its head this frame and which of its limbs it's walking on, and this does the rest.
local Hash = require(script.Parent.Hash)
local Heap = require(script.Parent.Heap)
local Rig = require(script.Parent.Rig)
local Spring = require(script.Parent.Spring)

export type Ground = (from: Vector3, down: number) -> (Vector3?, Vector3?)
export type Leg = {
	hind: boolean, s: number, k: number, -- s: -1 on its left; k: 1 to 4: hind left, hind right, fore left, fore right
	clav: number, root: number, mid: number, low: number, tip: number, -- which joints they are (0: hasn't got one)
	a: number, b: number, c: number, skew: number, reach: number, -- its three bones; how the third lies to the one before; as far as it stretches
	sole: Vector3, -- from its last joint to the ground under its toe, the way it was drawn
	off: number, count: number, -- when in the stride it goes, and how many it's done
	idle: boolean, down: boolean, since: number, -- idle: it isn't walking on this one
	plant: Vector3, up: Vector3, way: number, -- where it's put, which way up the ground is there, and which way it's pointing
	from: Vector3, to: Vector3, up2: Vector3, way1: number, way2: number, u: number, secs: number, high: number, roll0: number, -- the step it's taking
	at: Vector3, roll: number, load: number, -- where its toe is, how far it's rolled over it, and how much is standing on it
	hip: Vector3, ankle: Vector3, -- the top and the bottom of it, last time it was looked at
	free: number, hand: Vector3, hv: Vector3, turn: CFrame, -- how far it's off doing something else, and where that's got to (from b.at)
	shut: number, wide: number, -- its fingers
	bad: number, -- how much of a mess it's in, 0 to 1
	looked: boolean, early: number, late: number, -- it's had a look at what there is between it and where it's going; and so when it's got to be right up by, and till when
}
type Loose = { i: number, parent: number, long: number, tip: Vector3, v: Vector3, freq: number, hang: number, stiff: number, reach: number } -- reach: how long it really is
type Finger = { k: number, i: number, f: number, n: number, seed: number } -- which hand, which joint, which finger, how far along
export type Pose = { -- everything's from where it stands: x to its right, y up, z behind it; and how things are turned is (forward, round, over)
	hips: Vector3, pelvis: Vector3, chest: Vector3, neck: Vector3, head: Vector3,
	bob: Vector3, pelvis2: Vector3, chest2: Vector3, neck2: Vector3, head2: Vector3, -- on top of that, and at once: what goes with its stride
	quick: number, snap: number, -- how quickly its back gets there, and its head, in goes a second
	planted: boolean?, going: boolean, fore: boolean, -- it's walking by the stride; and on its front ones too
	rate: number, share: number, off: { number }, -- strides a second, how much of one each foot's down for, when each goes
	high: number, foreHigh: number, stand: { Vector3 }, peel: number, slack: number, -- how high it picks them up; where they'd be if it stood still
	step: number, -- how far up it'll look for somewhere to put one
	jaw: number, grind: number, level: number, -- grind: how far round to one side its jaw's gone. level: how much its back goes with the slope of the ground
	want: { Vector3? }, how: { CFrame? }, crook: { number }, haste: { number }, shut: { number }, wide: { number }, -- arms that aren't walking. crook: how far out its elbows go
	shrug: { Vector3 }, prop: Vector3, -- prop: which way its elbows go when it's leaning on them (out, up, back)
	hang: number, gust: Vector3,
	drag: { number }, -- a hind leg it can't get under it, 0 to 1: it trails out behind at `stand`
	sink: number, -- how far the whole of it's still under the ground (its hands aren't)
	extra: { [string]: CFrame }, -- anything else it's got that turns: ears, a tail
	limp: boolean, -- that's it: there's nobody holding it up from here on
}
export type Goal = {
	pos: Vector3, vel: Vector3, face: Vector3, mode: string,
	look: Vector3?, -- what it's looking at
	room: number?, tight: number?, -- how much height there is over it; and 1 if there's a wall either side
	hit: number?, -- how long till it lands
	side: number?, -- which arm with
	jaw: number, near: number?, -- near: 1 up close to 4 a long way off
	floored: boolean?, -- it hasn't a leg to stand on, whatever else it's doing
	stone: number?, -- how far it's gone to stone, 0 to 1
	-- a hole in a wall that it's at: the middle of the bottom of it, which way's outside, and how high and how wide it is
	sill: Vector3?, out: Vector3?, high: number?, broad: number?,
	hand: Vector3?, -- where whoever it's got hold of is
	beat: number?, rock: number?, tongue: number?, -- whose feet it's in time with; and how far over a bell's gone, and what's hung in it (Bellwether)
}
export type Plan = {
	name: string, hands: boolean, turn: number, knuckle: number, pose: (b: Body, dt: number, g: Goal, o: Pose) -> (),
	ends: Heap.Ends, slack: number, topple: number, -- slack: how long before it's all let go. topple: how quickly it goes over, if it's on two feet
	groundedStride: boolean?,
	span: number?, small: number?, -- from its front feet to its back ones; and how long what hangs off it is, next to the Wendigo's
	splay: number?, -- which way its back knees go: 0 in front of it, and round to the side from there
	afterFeet: ((b: Body) -> ())?,
	still: ((b: Body, dt: number, g: Goal, o: Pose) -> ())?, -- what still goes on when there's nobody holding it up
}
export type Body = {
	rig: Rig.Rig, plan: Plan, seed: number, ground: Ground, clock: number, mode: string, since: number, was: string,
	at: Vector3, v: Vector3, speed: number, push: Vector3, yaw: number, yv: number, phase: number,
	going: boolean, four: number, run: boolean, low: number, -- how far it's down on all fours; whether it's running on them
	hip: Vector3, hipv: Vector3, p: Vector3, pv: Vector3, c: Vector3, cv: Vector3, n: Vector3, nv: Vector3, h: Vector3, hv: Vector3,
	knock: Vector3, kv: Vector3, drop: number, rear: number, fore: number, -- rear, fore: the height of the ground under each end of it
	jaw: number, jv: number,
	legs: { Leg }, loose: { Loose }, fingers: { Finger }, pose: Pose,
	eye: Vector3, mark: { [string]: number }, keep: any, -- mark, keep: whatever its plan wants to remember
	pops: { Vector3 }, -- where something's come up through it, this frame
	taps: { { at: Vector3, hind: boolean, s: number, hard: number, thud: boolean? } }, -- what came down this frame. thud: all of it, and not a foot
	heap: Heap.Heap?, up: { t: number, secs: number, mesh: CFrame, turns: { CFrame } }?, -- it's let go; and it's getting up out of that
	goal: Goal?, quiet: number, letting: boolean, -- letting: it's going, this very moment
	air: { t: number, secs: number, high: number }?, -- all four of them are off the ground
	way: Vector3, -- which way the last thing that hit it was going
	tilt: { at: Vector3, axis: Vector3, a: number, w: number }?, -- it's going over, all of a piece
}

local Beast = {}

local UP = Vector3.yAxis
local ZERO = Vector3.zero
local FLAT = Vector3.new(1, 0, 1)
local sin, cos, asin, acos, atan2, sqrt, floor, ceil = math.sin, math.cos, math.asin, math.acos, math.atan2, math.sqrt, math.floor, math.ceil
local min, max, clamp, abs, pi = math.min, math.max, math.clamp, math.abs, math.pi

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
Beast.smooth = smooth

local function cap(v: Vector3, m: number): Vector3
	local l = v.Magnitude
	return if l > m then v * (m / l) else v
end

local function round(a: number): number -- the short way
	return (a + pi) % (2 * pi) - pi
end
Beast.round = round

-- How something's turned from how it was drawn. a: tipped forward, round to its left, and over to its left
local function turned(yaw: number, a: Vector3): CFrame
	return CFrame.Angles(0, yaw + a.Y, 0) * CFrame.Angles(0, 0, a.Z) * CFrame.Angles(-a.X, 0, 0)
end
Beast.turned = turned

-- Stood on a slope, pointing `yaw`
local function stood(up: Vector3, yaw: number): CFrame
	local f = Vector3.new(-sin(yaw), 0, -cos(yaw))
	local r = f:Cross(up)
	r = if r.Magnitude > 1e-3 then r.Unit else Vector3.xAxis
	return CFrame.fromMatrix(ZERO, r, up, r:Cross(up))
end

-- A frame with y down a bone, hinged as near as can be about x
local function along(at: Vector3, y: Vector3, x: Vector3): CFrame
	x = x - y * x:Dot(y)
	x = if x.Magnitude > 1e-4 then x.Unit else y:Cross(Vector3.new(0.3, 0.2, 0.9)).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

-- A hand with its fingers going along y and its palm to z
function Beast.palm(y: Vector3, z: Vector3): CFrame
	y = y.Unit
	z = z - y * z:Dot(y)
	z = if z.Magnitude > 1e-3 then z.Unit else y:Cross(Vector3.new(0.9, 0.2, 0.3)).Unit
	return CFrame.fromMatrix(ZERO, y:Cross(z), y, z)
end

-- Which way an elbow goes on an arm that's in the air. It's got to go round smoothly wherever the arm goes, or it flips over,
-- so it's taken from how it is with the arm out in front and carried round from there. (The one place that can't be done
-- for is behind its own back, across, and nothing's arm goes there.)
local function elbow(body: CFrame, d: Vector3, s: number, crook: number): Vector3
	local l = body:VectorToObjectSpace(d)
	local from = Vector3.new(0.45 * s, -0.2, -0.87)
	local a = from:Cross(l)
	local much = a.Magnitude
	local pole = Vector3.new(0.416 * s, -0.818, 0.405)
	if much > 1e-4 then
		pole = CFrame.fromAxisAngle(a / much, atan2(much, from:Dot(l))):VectorToWorldSpace(pole)
	end
	return (body:VectorToWorldSpace((CFrame.fromAxisAngle(l, -s * crook):VectorToWorldSpace(pole))))
end

local FINGERS = { "Index", "Middle", "Ring", "Pinky" }

function Beast.new(rig: Rig.Rig, plan: Plan, seed: number, at: Vector3, face: Vector3, ground: Ground): Body
	local ix, joints, home = rig.index, rig.joints, rig.home
	local legs: { Leg } = {}
	for k = 1, 4 do
		local hind = k <= 2
		local s = if k % 2 == 1 then -1 else 1
		local side = if s < 0 then "L" else "R"
		local root, mid, low = ix[(if hind then "Thigh" else "UpArm") .. side], ix[(if hind then "Calf" else "LoArm") .. side], ix[(if hind then "Foot" else "Hand") .. side]
		local tip = ix[(if hind then "Hoof" else "Toe") .. side] or 0
		local a, b = joints[mid].rest.Position.Magnitude, joints[low].rest.Position.Magnitude
		local c, skew, sole = 0, 0, ZERO
		if tip > 0 then
			c = joints[tip].rest.Position.Magnitude
			-- how far round from the bone two up from it (a hind leg) or one up (a foreleg) it's drawn
			local y0, y1 = home[if hind then root else mid].YVector, home[low].YVector
			skew = atan2(-y0.Z, -y0.Y) - atan2(-y1.Z, -y1.Y)
			-- the ground, under the point of the hoof
			local p, y = home[tip].Position, home[tip].YVector
			sole = Vector3.new(0, -(p.Y + rig.floor), y.Z * (p.Y + rig.floor) * 0.86)
		end
		local reach = if hind then sqrt(a * a + c * c + 2 * a * c * cos(skew)) + b else a + b + c
		legs[k] = {
			hind = hind, s = s, k = k, clav = ix["Clav" .. side] or 0, root = root, mid = mid, low = low, tip = tip,
			a = a, b = b, c = c, skew = skew, reach = reach, sole = sole, off = ({ 0, 0.5, 0.25, 0.75 })[k], count = 0,
			idle = false, down = true, since = 0, plant = at, up = UP, way = 0, from = at, to = at, up2 = UP, way1 = 0, way2 = 0, u = 1, secs = 0.3, high = 0.3, roll0 = 0,
			at = at, roll = 0, load = 1, hip = at, ankle = at, free = 0, hand = ZERO, hv = ZERO, turn = CFrame.identity, shut = 0, wide = 0, bad = 0, looked = false, early = 0.36, late = 0.5,
		}
	end
	local loose: { Loose } = {}
	local fingers: { Finger } = {}
	for i, j in joints do
		if string.sub(j.name, 1, 3) == "Rag" then
			local y = home[i].YVector
			local long = (1.6 + 1.2 * Hash.at(seed, i)) * (plan.small or 1) -- (as the wind has it: not all of them swinging together)
			-- what hangs, hangs; what stands up on it only shakes
			table.insert(loose, { i = i, parent = j.parent, long = long, tip = ZERO, v = ZERO, freq = 1.15 + 0.5 * Hash.at(seed, i, 2), hang = if y.Y < -0.5 then 1 else 0, stiff = if y.Y > 0.3 then 1 else 0, reach = (j.bone:GetAttribute("Long") :: number?) or long * 0.8 })
		end
	end
	for k, side in { "L", "R" } do
		for f, name in FINGERS do
			for n = 1, 3 do
				local i = ix[name .. side .. n]
				if i then
					table.insert(fingers, { k = k + 2, i = i, f = f, n = n, seed = f * 7 + k * 31 })
				end
			end
		end
	end
	local yaw = atan2(-face.X, -face.Z)
	local off, stand, crook, haste, shut, wide, shrug = { 0, 0.5, 0.25, 0.75 }, { ZERO, ZERO, ZERO, ZERO }, { 0, 0, 0, 0 }, { 2, 2, 2, 2 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { ZERO, ZERO, ZERO, ZERO }
	local b: Body = {
		rig = rig, plan = plan, seed = seed, ground = ground, clock = Hash.at(seed, 3) * 50, mode = "", since = 0, was = "",
		at = at, v = ZERO, speed = 0, push = ZERO, yaw = yaw, yv = 0, phase = Hash.at(seed, 4), going = false, four = 0, run = false, low = 0,
		hip = Vector3.new(0, home[ix.Pelvis].Y + rig.floor, 0), hipv = ZERO, p = ZERO, pv = ZERO, c = ZERO, cv = ZERO, n = ZERO, nv = ZERO, h = ZERO, hv = ZERO,
		knock = ZERO, kv = ZERO, drop = 0, rear = 0, fore = 0, jaw = 0, jv = 0,
		legs = legs, loose = loose, fingers = fingers, eye = at + UP * 5, mark = {}, keep = nil, pops = {}, taps = {}, heap = nil, up = nil, goal = nil, quiet = 0, letting = false, air = nil, way = ZERO, tilt = nil,
		pose = {
			hips = ZERO, pelvis = ZERO, chest = ZERO, neck = ZERO, head = ZERO, bob = ZERO, pelvis2 = ZERO, chest2 = ZERO, neck2 = ZERO, head2 = ZERO,
			quick = 2, snap = 2, going = false, fore = true, rate = 1, share = 0.6, off = off, high = 0.5, foreHigh = 0.5, stand = stand, peel = 0.6, slack = 0.6, step = 2.4, jaw = 0, grind = 0, level = 1,
			want = {}, how = {}, crook = crook, haste = haste, shut = shut, wide = wide, shrug = shrug, prop = Vector3.new(0.55, 0.35, 0.75), hang = 1, gust = ZERO, drag = { 0, 0 }, sink = 0, extra = {}, limp = false,
		},
	}
	return b
end

-- Picks one up
local function lift(l: Leg, secs: number, high: number)
	l.down, l.u, l.secs, l.high, l.looked, l.early, l.late = false, 0, max(0.1, secs), high, false, 0.36, 0.5
	l.from, l.way1, l.roll0 = l.at, l.way, l.roll
end

-- Straight up, off all four at once, and down again `secs` later
function Beast.hop(b: Body, high: number, secs: number)
	if b.air or b.heap then
		return
	end
	b.air = { t = 0, secs = secs, high = high }
	for _, l in b.legs do
		if not l.idle then
			lift(l, secs, 0.12)
			l.count += 1
		end
	end
end

-- Picks one up and puts it down where it was, hard
function Beast.stamp(b: Body, k: number, high: number, secs: number)
	local l = b.legs[k]
	if l.down and not l.idle and not b.going and not b.heap then
		lift(l, secs, high)
	end
end

-- It's been hit, or shoved. push: studs a second. over: which way it's knocked over to, -1 to 1
function Beast.shove(b: Body, push: Vector3, over: number)
	b.kv += cap(push, 24)
	local flat = push * FLAT
	b.way = if flat.Magnitude > 0.5 then flat.Unit else b.way
	b.cv += Vector3.new(0, over * 1.2, over * 1.6) * min(1, push.Magnitude / 10)
	b.pv += Vector3.new(0, over * 0.5, over * 0.7) * min(1, push.Magnitude / 10)
end

-- It's been hit, there. where: which part of it; push: which way that was going, studs a second; hard: 0 to 1 and a bit. It
-- isn't going anywhere for it, not that size, but that part of it knows
local LIMB: { [string]: number } = { legL = 1, legR = 2, armL = 3, armR = 4 }
local JOINT: { [string]: string } = { head = "Head", chest = "Chest", belly = "Pelvis", armL = "LoArmL", armR = "LoArmR", legL = "CalfL", legR = "CalfR" }
function Beast.hurt(b: Body, where: string, push: Vector3, hard: number)
	local flat = push * FLAT
	b.way = if flat.Magnitude > 0.5 then flat.Unit else b.way
	local heap = b.heap
	if heap then
		Heap.push(heap, b.rig.index[JOINT[where] or "Chest"], cap(push, 24) * (0.35 + 0.4 * hard))
		return
	end
	local d = CFrame.Angles(0, b.yaw, 0):VectorToObjectSpace(if push.Magnitude > 0.1 then push.Unit else ZERO)
	local x, z = d.X * hard, d.Z * hard
	local k = LIMB[where]
	if where == "head" then
		b.hv += Vector3.new(-9 * z, -8 * x, -9 * x)
		b.nv += Vector3.new(-5 * z, -3.5 * x, -4 * x)
		b.cv += Vector3.new(-1.6 * z, -1.4 * x, -1.6 * x)
		b.jv += 9 * hard
	elseif k and k <= 2 then
		-- it goes at the knee, and comes up off it if there's anything else to stand on
		local l, mate = b.legs[k], b.legs[3 - k]
		b.hipv += Vector3.new(1.5 * x, -5.5 * hard, 1.5 * z)
		b.pv += Vector3.new(0.6 * hard, -l.s * 1.2 * z, -l.s * 1.7 * hard)
		b.cv += Vector3.new(1.9 * hard, 0, l.s * 0.9 * hard)
		b.nv += Vector3.new(-1.5 * hard, 0, 0)
		if l.down and mate.down and l.since > 0.1 and not b.going then
			lift(l, 0.26, 0.55 + 0.4 * hard)
		end
	elseif k then
		local l = b.legs[k]
		l.hv += push * (0.7 * hard)
		b.cv += Vector3.new(-1.1 * z, -l.s * 2.6 * z - 1.2 * x, -1.6 * x)
		b.nv += Vector3.new(-1.2 * z, 0, -1.2 * x)
	elseif where == "belly" then
		b.hipv += Vector3.new(2.2 * x, -1.5 * hard, 2.2 * z)
		b.pv += Vector3.new(1.4 * z, -1.2 * x, -1.4 * x)
		b.cv += Vector3.new(1.8 * z, 0, -1.2 * x)
	else
		b.cv += Vector3.new(-2.6 * z, -1.6 * x, -2.6 * x)
		b.nv += Vector3.new(2.2 * z, 0, 1.6 * x)
		b.hipv += Vector3.new(0.9 * x, 0, 0.9 * z)
	end
end

-- One leg's gone from under it
function Beast.buckle(b: Body, s: number, how: number)
	b.hipv -= UP * (7 * how)
	b.pv += Vector3.new(0.6, 0, -s * 2.6) * how
	b.cv += Vector3.new(1.4, 0, -s * 1.5) * how
end

---------------------------------------------------------------------------------------------------------------------------
-- Its feet

local function under(b: Body, p: Vector3, level: number): (Vector3, Vector3)
	local step = b.pose.step
	local hit, up = b.ground(Vector3.new(p.X, level + step, p.Z), step + 4.1)
	if hit then
		return Vector3.new(p.X, hit.Y, p.Z), if up and up.Y > 0.5 then up else UP
	end
	return Vector3.new(p.X, level, p.Z), UP
end

local function feet(b: Body, dt: number, o: Pose)
	local yaw, at, v = b.yaw, b.at, b.v
	local level = at.Y
	local going = o.going
	if going then
		if not b.going then
			-- setting off: whichever's furthest behind goes first
			local first, most = b.legs[1], -1e9
			for k = 1, 2 do
				local l = b.legs[k]
				local behind = -((l.at - (at + CFrame.Angles(0, yaw, 0) * o.stand[k])):Dot(v)) + (if l.down then 0 else 1e3 * (1 - l.u))
				if behind > most then
					first, most = l, behind
				end
			end
			b.phase = first.off + o.share + (if first.down then 0.001 else (1 - o.share) * first.u)
			for _, l in b.legs do
				l.count = floor(b.phase - 0.002 - l.off - o.share)
			end
		end
		b.phase += o.rate * dt
	end
	b.going = going
	local fast = clamp(b.speed / 14, 0, 1)
	local facing = CFrame.Angles(0, yaw, 0)
	for k, l in b.legs do
		local used = l.hind or (o.fore and o.want[k] == nil)
		local away = (o.off[k] - l.off + 0.5) % 1 - 0.5
		l.off += clamp(away, -0.9 * dt, 0.9 * dt)
		local q = b.phase - l.off
		local p = q - floor(q)
		local n = floor(q - o.share)
		local stand = o.stand[k]
		local home = at + facing * stand
		if o.planted then
			-- A folding leg slips along the floor instead of taking a step.
			-- Sample each sole separately: a stair can be between any two.
			local spot, up = under(b,home,level)
			l.at, l.plant, l.up, l.way = spot, spot, up, yaw
			l.down, l.idle, l.load, l.roll, l.count = true, false, 1, 0, n
			continue
		end
		local drag = if l.hind then o.drag[k] else 0
		if drag > 0 then
			-- there's nothing it can do with this one. It comes along behind, on the end of the rest of it
			local d = (l.at - home) * FLAT
			local spot, up = under(b, if d.Magnitude > 0.7 then l.at:Lerp(home + d.Unit * 0.7, min(1, dt * 7)) else l.at, level)
			l.at = spot + UP * (0.22 * drag)
			l.plant, l.up, l.count = l.at, up, n
			l.idle, l.down, l.since = false, false, 0
			l.from, l.to, l.up2, l.u, l.secs, l.high, l.roll0 = l.at, l.at, up, 0, 0.5, 0.4, l.roll
			l.way += round(yaw + l.s * 0.3 - l.way) * min(1, dt * 4)
			l.way1, l.way2 = l.way, l.way
			l.roll += (2.3 * drag - l.roll) * min(1, dt * 5)
			l.load = max(0, l.load - dt * 6)
			continue
		end
		if not used then
			l.idle, l.down = true, false
			l.count = n
			l.load = max(0, l.load - dt * 6)
			continue
		elseif l.idle then
			-- back down on it: from wherever it was
			l.idle = false
			local w = b.at + l.hand
			l.at, l.way, l.roll = Vector3.new(w.X, max(level, w.Y - 1.2), w.Z), yaw, 0.6
			lift(l, 0.3, 0.2)
		end
		if l.down then
			l.since += dt
			local go = false
			local far = (l.plant - home) * FLAT
			if going then
				go = n > l.count and l.since > 0.05
				if b.plan.groundedStride and l.hind and far:Dot(v) < 0 and far.Magnitude > l.reach * .48 then
					go = true
				end
			else
				-- standing about: only if it's got to, and only if there's something else to stand on
				local mate = b.legs[if k % 2 == 1 then k + 1 else k - 1]
				local other = b.legs[if k <= 2 then k + 2 else k - 2]
				local steady = (mate.down or mate.idle) and (other.down or other.idle)
				go = steady and l.since > 0.14 and (far.Magnitude > o.slack or abs(round(l.way - yaw)) > 0.6)
				go = go or far.Magnitude > o.slack * 3.2
			end
			local stretched = (l.hip - l.ankle).Magnitude > l.reach * 0.996 and (l.plant - l.hip):Dot(v) < 0
			if go or (stretched and l.since > 0.09) then
				local secs = if going then (1 - o.share) / o.rate else 0.3 + 0.12 * Hash.at(b.seed, k, floor(b.clock))
				lift(l, secs, (if l.hind then o.high else o.foreHigh) * (if going then 1 else clamp(far.Magnitude / 1.5, 0.35, 1)))
			end
		end
		if not (going and l.down and n > l.count) then
			l.count = n -- (if it's only just come down, it's still got that one to do)
		end
		local want: number -- how far it's rolled over its toe
		if l.down then
			want = if going then o.peel * smooth((p / o.share - 0.56) / 0.44) * (if p < o.share then 1 else 0) else 0
			l.at = l.plant
			l.roll += (want - l.roll) * min(1, dt * 24)
			l.load = min(1, l.load + dt * 9)
		else
			if going and not b.air then
				l.secs = min(l.secs, (1 - o.share) / o.rate * 1.2)
			end
			l.u = min(1, l.u + dt / l.secs)
			local e = l.u
			local left = (1 - e) * l.secs
			if e < 0.82 or l.u >= 1 then
				-- where it's going to want to be by then: under the middle of what's coming
				local by = clamp(b.yv * left, -0.7, 0.7)
				local to = at + v * left + (CFrame.Angles(0, yaw + by, 0) * stand)
				if going then
					to += v * (0.5 * o.share / o.rate)
				end
				local spot, up = under(b, to, level)
				-- never up on top of something it couldn't have seen itself onto
				if abs(spot.Y - level) > 3.4 then
					spot = Vector3.new(spot.X, level, spot.Z)
				end
				if e < 0.82 then
					l.to, l.up2 = spot, up
				end
				l.way2 = yaw + by - l.s * 0.14
			end
			if not l.looked and o.step > 3 then
				-- and it's got to clear whatever there is on the way
				l.looked = true
				local n = clamp(ceil((l.to - l.from).Magnitude / 1.4), 3, 12)
				for i = 1, n - 1 do
					local over = l.from:Lerp(l.to, i / n)
					local need = under(b, over, level).Y - over.Y
					if need > 0.5 then
						local when = (0.86 + 0.08 * fast) * (0.5 - sin(asin(1 - 2 * i / n) / 3)) -- (smooth, backwards)
						l.high = max(l.high, need + 0.5)
						l.early, l.late = clamp(when, 0.16, l.early), clamp(when, l.late, 0.84)
					end
				end
			end
			local t = smooth(e / (0.86 + 0.08 * fast))
			local path = l.from:Lerp(l.to, t)
			local rise = l.high * smooth(e / l.early) * (1 - smooth((e - l.late) / (1 - l.late))) + max(0, l.to.Y - l.from.Y) * 0.6 * sin(pi * e)
			l.at = path + UP * rise
			l.way = l.way1 + round(l.way2 - l.way1) * t
			l.up = l.up:Lerp(l.up2, t).Unit
			-- it hangs, then it reaches
			local tuck = if l.hind then 1.15 else 1.3
			l.roll = if e < 0.34 then l.roll0 + (tuck * o.peel * 1.5 - l.roll0) * smooth(e / 0.34)
				elseif e < 0.84 then tuck * o.peel * 1.5 + (-0.28 - tuck * o.peel * 1.5) * smooth((e - 0.34) / 0.5)
				else -0.28 * (1 - smooth((e - 0.84) / 0.16))
			l.load = max(0, l.load - dt * 9)
			if e >= 1 then
				l.down, l.since, l.plant, l.at, l.up, l.roll = true, 0, l.to, l.to, l.up2, 0
				table.insert(b.taps, { at = l.to, hind = l.hind, s = l.s, hard = 0.3 + 0.7 * clamp(b.speed / 16, 0, 1) })
			end
		end
	end
	-- the height of the ground under each end of it
	local legs = b.legs
	local function support(l: Leg): number
		-- On a bounding gait both back paws swing together. Only the
		-- terrain below that arc should pitch or raise the pelvis.
		if b.plan.groundedStride and not l.down then
			return l.from.Y + (l.to.Y - l.from.Y) * l.u
		end
		return l.at.Y
	end
	local function levelAt(a: Leg, c: Leg): number
		return (support(a) * (.3 + a.load) + support(c) * (.3 + c.load)) / (.6 + a.load + c.load) - level
	end
	local rear = levelAt(legs[1], legs[2])
	-- On a cross slope leave room for the folded knee on the uphill side.
	if o.planted then rear = max(legs[1].at.Y, legs[2].at.Y) - level end
	b.rear += (clamp(rear, -2.5, 2.5) - b.rear) * min(1, dt * 9)
	local fore = if o.fore then levelAt(legs[3], legs[4]) else b.rear
	b.fore += (clamp(fore, -2.5, 2.5) - b.fore) * min(1, dt * 9)
end

---------------------------------------------------------------------------------------------------------------------------
-- What's hung on them

-- A hind leg. Its thigh and its long foot bone fold and unfold together, the way they do on anything with hocks, so the three
-- of them come out as two: the first and the third, laid end to end, and the one in between
local function hind(b: Body, l: Leg, foot: Vector3, turn: CFrame, pole: Vector3)
	local rig = b.rig
	local from = (rig.world[rig.joints[l.root].parent] * rig.joints[l.root].rest).Position
	local fold = l.skew + (1 - l.load) * 0.16
	local a, c = l.a, l.c
	local one, lag = sqrt(a * a + c * c + 2 * a * c * cos(fold)), atan2(c * sin(fold), a + c * cos(fold))
	local two = l.b
	local d = foot - from
	if b.plan.groundedStride then
		-- The dog may cross most of a leg length in a single frame.
		-- Shorten an overextended step horizontally, preserving floor contact.
		local horizontal = d * FLAT
		local reach = (one + two) * .998
		local limit = sqrt(max(0, reach * reach - d.Y * d.Y))
		if horizontal.Magnitude > limit then
			d = UP * d.Y + horizontal.Unit * limit
		end
	end
	local len = d.Magnitude
	local e = if len > 1e-3 then d / len else -UP
	len = clamp(len, abs(one - two) + 0.08, (one + two) * 0.999)
	local k = pole - e * pole:Dot(e)
	k = if k.Magnitude > 1e-3 then k.Unit else e:Cross(Vector3.xAxis).Unit
	local x = e:Cross(k)
	local alpha = acos(clamp((one * one + len * len - two * two) / (2 * one * len), -1, 1))
	local beta = acos(clamp((two * two + len * len - one * one) / (2 * two * len), -1, 1))
	local t1, t2, t3 = alpha + lag, -beta, alpha + lag - fold
	local y1, y2, y3 = e * cos(t1) + k * sin(t1), e * cos(t2) + k * sin(t2), e * cos(t3) + k * sin(t3)
	local knee = from + y1 * a
	local hock = knee + y2 * two
	local ankle = hock + y3 * c
	Rig.put(rig, l.root, along(from, y1, x))
	Rig.put(rig, l.mid, along(knee, y2, x))
	Rig.put(rig, l.low, along(hock, y3, x))
	Rig.put(rig, l.tip, CFrame.new(ankle) * turn * rig.home[l.tip].Rotation)
	l.hip, l.ankle = from, ankle
end

-- A foreleg with a hoof on it. Its wrist is locked straight while there's any weight on it, and folds up behind when there isn't
local function front(b: Body, l: Leg, foot: Vector3, turn: CFrame, pole: Vector3, fold: number)
	local rig = b.rig
	local from = (rig.world[rig.joints[l.root].parent] * rig.joints[l.root].rest).Position
	local bb, c = l.b, l.c
	fold += l.skew
	local two, lag = sqrt(bb * bb + c * c + 2 * bb * c * cos(fold)), atan2(c * sin(fold), bb + c * cos(fold))
	local one = l.a
	local d = foot - from
	local len = d.Magnitude
	local e = if len > 1e-3 then d / len else -UP
	len = clamp(len, abs(one - two) + 0.05, (one + two) * 0.999)
	local k = pole - e * pole:Dot(e)
	k = if k.Magnitude > 1e-3 then k.Unit else e:Cross(Vector3.xAxis).Unit
	local x = e:Cross(k)
	local alpha = acos(clamp((one * one + len * len - two * two) / (2 * one * len), -1, 1))
	local beta = acos(clamp((two * two + len * len - one * one) / (2 * two * len), -1, 1))
	local t1, t2 = -alpha, beta + lag
	local t3 = t2 - fold
	local y1, y2, y3 = e * cos(t1) + k * sin(t1), e * cos(t2) + k * sin(t2), e * cos(t3) + k * sin(t3)
	local elbow = from + y1 * one
	local wrist = elbow + y2 * bb
	local ankle = wrist + y3 * c
	Rig.put(rig, l.root, along(from, y1, x))
	Rig.put(rig, l.mid, along(elbow, y2, x))
	Rig.put(rig, l.low, along(wrist, y3, x))
	Rig.put(rig, l.tip, CFrame.new(ankle) * turn * rig.home[l.tip].Rotation)
	l.hip, l.ankle = from, ankle
end

-- An arm, with a hand on it
local function arm(b: Body, l: Leg, wrist: Vector3, turn: CFrame, pole: Vector3)
	local rig = b.rig
	local from = (rig.world[rig.joints[l.root].parent] * rig.joints[l.root].rest).Position
	local elbow, stop = Rig.reach(from, wrist, l.a, l.b, pole)
	local d = stop - from
	local out = elbow - (from + stop) / 2
	out = if out.Magnitude > 0.08 then out else pole
	local x = out:Cross(d) -- (its hinge: it folds the other way from a knee)
	local y1, y2 = (elbow - from).Unit, (stop - elbow).Unit
	Rig.put(rig, l.root, along(from, y1, x))
	Rig.put(rig, l.mid, along(elbow, y2, x))
	Rig.put(rig, l.low, turn + stop)
	l.hip, l.ankle = from, stop
end

-- How it's got its fingers. slack: there's nobody using them
local function fingers(b: Body, near: number, slack: boolean)
	if near > 3 then
		return
	end
	local rig = b.rig
	for _, f in b.fingers do
		local l = b.legs[f.k]
		if slack then
			Rig.carry(rig, f.i, CFrame.Angles(0.3 + 0.2 * Hash.at(b.seed, f.seed, f.n), 0, if f.n == 1 then (2.5 - f.f) * 0.1 * -l.s else 0))
			continue
		end
		local w = smooth(l.free)
		local stir = if near <= 2 then 0.14 * Hash.wander(b.clock * 0.8, f.seed + b.seed) * w else 0
		-- on the ground the knuckles are up and the claws are down
		local press = (if f.n == 1 then -0.45 elseif f.n == 2 then 0.3 else 0.35) * (1 - w) * l.load
		local splay = if f.n == 1 then (2.5 - f.f) * l.wide * -l.s else 0
		Rig.carry(rig, f.i, CFrame.Angles(press + l.shut * (if f.n == 1 then 0.75 else 1) + stir, 0, splay))
	end
end

-- Whatever else is hanging off it. low: it doesn't hang through the floor
local function hair(b: Body, dt: number, near: number, hang: number, gust: Vector3, low: number)
	local rig = b.rig
	local world, joints = rig.world, rig.joints
	for _, r in b.loose do
		local cf = world[r.parent] * joints[r.i].rest
		if near > 2 then
			Rig.carry(rig, r.i)
			r.tip, r.v = cf.Position + cf.YVector * r.long, ZERO
			continue
		end
		local root = cf.Position
		local way = cf.YVector
		if r.hang > 0 then
			way = (way * 0.55 - UP * hang).Unit
		end
		local goal = root + (way + gust * (0.6 + 0.4 * sin(b.clock * 2.1 + r.i))) * r.long
		if (r.tip - goal).Magnitude > r.long * 4 then
			r.tip, r.v = goal, ZERO
		end
		r.tip, r.v = Spring.vec(r.tip, r.v, goal, r.freq * (1 + 1.6 * r.stiff), 0.3 + 0.1 * r.stiff, dt)
		local d = r.tip - root
		local y = if d.Magnitude > 0.05 then d.Unit else way
		-- (not back through the leg it's on)
		local lean = y:Dot(way)
		local most = if r.stiff > 0 then 0.9 else 0.2
		if lean < most then
			local side = y - way * lean
			side = if side.Magnitude > 1e-3 then side.Unit else cf.XVector
			y = way * most + side * sqrt(1 - most * most)
			r.tip = root + y * r.long
			r.v *= 0.6
		end
		if root.Y + y.Y * r.reach < low then
			-- it's reached the ground, so it lies along it
			local down = clamp((low - root.Y) / r.reach, -1, 0.6)
			local flat = y * FLAT
			flat = if flat.Magnitude > 0.05 then flat.Unit else (cf.XVector * FLAT + Vector3.new(0.01, 0, 0)).Unit
			y = flat * sqrt(1 - down * down) + UP * down
		end
		Rig.put(rig, r.i, along(root, y, cf.XVector))
	end
end

-- What it's standing on has moved, and it's gone with it
function Beast.carried(b: Body, by: CFrame)
	b.at = by * b.at
	b.yaw += atan2(-by.LookVector.X, -by.LookVector.Z)
	b.v = by:VectorToWorldSpace(b.v)
	b.eye = by * b.eye
	for _, l in b.legs do
		l.plant, l.from, l.to, l.at, l.hip, l.ankle = by * l.plant, by * l.from, by * l.to, by * l.at, by * l.hip, by * l.ankle
		local turn = atan2(-by.LookVector.X, -by.LookVector.Z)
		l.way += turn
		l.way1 += turn
		l.way2 += turn
	end
	for _, r in b.loose do
		r.tip = by * r.tip
	end
end

-- Lets go of it. It goes on the way it was going, and `push` (studs a second) on top of that. stiff: how long it keeps its shape
function Beast.drop(b: Body, push: Vector3?, stiff: number?)
	if b.heap then
		return
	end
	local rig, plan = b.rig, b.plan
	-- how fast each bit of it's going is however far it goes in the next little while
	local before = table.clone(rig.world)
	local g = b.goal
	local v0 = b.v
	if g and b.clock > 0 then
		b.letting = true
		Beast.stir(b, 1 / 90, g)
		b.letting = false
	end
	local shove = push or ZERO
	local base = b.at.Y
	b.up, b.tilt = nil, nil
	b.heap = Heap.new(rig, plan.ends, b.seed, b.ground, function(i: number, off: Vector3, p: Vector3): Vector3
		local v = if g then (p - before[i] * off) * 90 else ZERO
		local high = clamp((p.Y - base) / max(4, rig.floor * 1.6), 0, 1)
		local jig = Vector3.new(Hash.at(b.seed, i, 1) - 0.5, 0, Hash.at(b.seed, i, 2) - 0.5) * 1.6
		return cap(v, 44) + v0 * (0.3 * high) + shove * (0.1 + 0.9 * high) + jig
	end, stiff or plan.slack)
	b.quiet = 0
end

-- It never was on its feet: it's lying there already, and has been for a while
function Beast.lie(b: Body)
	Beast.drop(b)
	local h = b.heap :: Heap.Heap
	h.hold = 0.05
	for _ = 1, 170 do
		Heap.step(h, 1 / 60)
	end
	table.clear(h.thuds)
	h.age = 7
	Heap.pose(h)
end

-- Up out of the heap it's in, over `secs`
function Beast.rise(b: Body, secs: number)
	if not b.heap then
		return
	end
	local rig = b.rig
	local turns = {}
	for i, j in rig.joints do
		turns[i] = j.bone.Transform
	end
	b.up = { t = 0, secs = secs, mesh = rig.mesh.CFrame, turns = turns }
	b.heap = nil
	-- its feet are wherever they were left, and so's the rest of it
	local facing = CFrame.Angles(0, b.yaw, 0)
	b.hip = facing:VectorToObjectSpace(rig.world[rig.index.Pelvis].Position - b.at)
	b.hipv, b.pv, b.cv, b.nv, b.hv, b.knock, b.kv, b.drop = ZERO, ZERO, ZERO, ZERO, ZERO, ZERO, ZERO, 0
	for _, l in b.legs do
		local p = rig.world[if l.tip > 0 then l.tip else l.low].Position
		l.at = Vector3.new(p.X, max(p.Y, b.at.Y), p.Z)
		l.plant, l.down, l.since, l.idle, l.load, l.roll = l.at, true, 0, false, 0, 0
		l.way = b.yaw
	end
end

---------------------------------------------------------------------------------------------------------------------------

function Beast.step(b: Body, dt: number, g: Goal)
	dt = clamp(dt, 1 / 400, 0.1)
	table.clear(b.taps)
	table.clear(b.pops)
	b.goal = g
	Beast.stir(b, dt, g)
end

function Beast.stir(b: Body, dt: number, g: Goal)
	b.clock += dt
	if g.mode ~= b.mode then
		b.was, b.mode, b.since = b.mode, g.mode, 0
	end
	b.since += dt
	local rig, plan, o = b.rig, b.plan, b.pose
	local ix, joints, rest, world = rig.index, rig.joints, rig.home, rig.world
	local near = g.near or 1

	-- 1. Where it is over the ground -----------------------------------------------------------------------------------
	local away = g.pos - b.at
	if away.Magnitude > 14 then
		b.at, b.v = g.pos, g.vel * FLAT
		for _, l in b.legs do
			l.plant += away
			l.from += away
			l.to += away
			l.at += away
			l.hip += away
			l.ankle += away
		end
		for _, r in b.loose do
			r.tip += away
		end
		b.eye += away
	end
	local v0 = b.v
	b.v = b.v:Lerp((g.vel + cap(away * 6, 8)) * FLAT, min(1, dt * 14))
	b.at += b.v * dt
	b.at = Vector3.new(b.at.X, b.at.Y + (g.pos.Y - b.at.Y) * min(1, dt * 10), b.at.Z)
	b.speed += (b.v.Magnitude - b.speed) * min(1, dt * 12)
	b.push = b.push:Lerp(cap((b.v - v0) / dt, 60), min(1, dt * 9))
	local turn = round(atan2(-g.face.X, -g.face.Z) - b.yaw)
	b.yv += (clamp(turn * 9, -plan.turn, plan.turn) - b.yv) * min(1, dt * 11)
	b.yaw += b.yv * dt

	local heap = b.heap
	if heap then
		-- there's nobody holding it up
		Heap.step(heap, dt)
		if heap.asleep then
			b.quiet += dt
			if b.quiet > 1.5 then
				return
			end
		else
			b.quiet = 0
		end
		Heap.pose(heap)
		for _, t in heap.thuds do
			table.insert(b.taps, { at = t.at, hind = false, s = 0, hard = t.hard, thud = true })
		end
		b.eye = world[ix.Head].Position
		local under = Heap.level(heap)
		-- its jaw goes as far down as the floor lets it
		local open = 0.35
		for _ = 1, 6 do
			local tip = Rig.carry(rig, ix.Jaw, CFrame.Angles(open, 0, 0)) * Vector3.new(0, plan.ends.jaw, 0)
			if tip.Y > under + 0.1 then
				break
			end
			open -= 0.24
		end
		if plan.still then
			plan.still(b, dt, g, o)
		end
		for name, turn in o.extra do
			Rig.carry(rig, ix[name], turn)
		end
		fingers(b, near, true)
		hair(b, dt, near, 1, ZERO, under + 0.06)
		return
	end

	-- 2. How it means to hold itself, and its feet under that ----------------------------------------------------------
	plan.pose(b, dt, g, o)
	feet(b, dt, o)
	if plan.afterFeet then plan.afterFeet(b) end

	-- 3. Its back ------------------------------------------------------------------------------------------------------
	b.hip, b.hipv = Spring.vec(b.hip, b.hipv, o.hips, o.quick, 0.8, dt)
	b.p, b.pv = Spring.vec(b.p, b.pv, o.pelvis, o.quick, 0.8, dt)
	b.c, b.cv = Spring.vec(b.c, b.cv, o.chest, o.quick * 0.92, 0.72, dt)
	b.n, b.nv = Spring.vec(b.n, b.nv, o.neck, o.snap, 0.75, dt)
	b.h, b.hv = Spring.vec(b.h, b.hv, o.head, o.snap, 0.7, dt)
	b.knock, b.kv = Spring.vec(b.knock, b.kv, ZERO, 1.5, 0.6, dt)
	b.jaw, b.jv = Spring.num(b.jaw, b.jv, o.jaw, 4.5, 0.42, dt)
	local yaw = b.yaw
	local facing = CFrame.Angles(0, yaw, 0)
	local slope = math.atan((b.fore - b.rear) / (plan.span or max(1, rig.floor * 0.7))) * o.level
	local tip = Vector3.new(-slope, 0, 0)
	local rp, rc = turned(yaw, b.p + o.pelvis2 + tip), turned(yaw, b.c + o.chest2 + tip)
	local loft = 0
	local air = b.air
	if air then
		air.t += dt / air.secs
		loft = 4 * air.high * air.t * (1 - air.t)
		if air.t >= 1 then
			b.air, loft = nil, 0
			b.hipv -= UP * (3.2 * air.high)
		end
	end
	local hips = b.at + facing * (b.hip + o.bob) + UP * (b.rear - o.sink + loft) + b.knock
	-- no higher than the legs that are holding it up will go
	local least = 0
	for k = 1, 2 do
		local l = b.legs[k]
		if l.load > 0.4 and (l.down or plan.hands) then
			local top = hips + rp * ((joints[l.root].rest.Position))
			local ankle = if plan.groundedStride then l.at - stood(l.up, l.way) * l.sole else l.ankle
			local d = (ankle - top) * FLAT
			local r = l.reach * 0.992
			local most = ankle.Y + sqrt(max(0.5, r * r - d:Dot(d)))
			if plan.groundedStride then most = max(most, top.Y - .12) end
			least = max(least, (top.Y - most) * min(1, l.load * 1.4))
		end
	end
	b.drop += (min(least, 2.6) - b.drop) * min(1, dt * (if least > b.drop then 26 else 9))
	hips -= UP * b.drop
	local pelvis = rp + hips
	rig.mesh.CFrame = pelvis * rest[ix.Pelvis]:Inverse()
	Rig.put(rig, ix.Pelvis, pelvis * rest[ix.Pelvis].Rotation)
	local function on(i: number, r: CFrame)
		local j = joints[i]
		Rig.put(rig, i, CFrame.new((world[j.parent] * j.rest).Position) * r * rest[i].Rotation)
	end
	on(ix.Spine, rp:Lerp(rc, 0.5))
	on(ix.Chest, rc)
	local rn = turned(yaw, b.n + o.neck2)
	local rh = turned(yaw, b.h + o.head2)
	if ix.Neck2 then
		on(ix.Neck, rc:Lerp(rn, 0.62))
		on(ix.Neck2, rn)
	else
		on(ix.Neck, rn)
	end
	on(ix.Head, rh)
	Rig.carry(rig, ix.Jaw, CFrame.Angles(b.jaw, 0, o.grind))
	for name, turn in o.extra do
		Rig.carry(rig, ix[name], turn)
	end
	b.eye = world[ix.Head].Position

	-- 4. Its limbs -----------------------------------------------------------------------------------------------------
	local forward, right = facing.LookVector, facing.RightVector
	local splay = plan.splay or 0.2
	for k, l in b.legs do
		if l.hind then
			local how = stood(l.up, l.way) * CFrame.Angles(-l.roll, 0, 0)
			local pole = (forward * cos(splay) + right * (l.s * sin(splay))) + UP * 0.12
			if o.drag[k] > 0 then
				pole = pole:Lerp(right * (l.s * 0.8) - UP * 0.35, o.drag[k])
			end
			hind(b, l, l.at - how * l.sole - UP * (o.sink - loft), how, pole)
		elseif l.tip > 0 then
			local shrug = o.shrug[k]
			Rig.carry(rig, l.clav, CFrame.Angles(shrug.X, shrug.Y, shrug.Z))
			local how = stood(l.up, l.way) * CFrame.Angles(-l.roll, 0, 0)
			local tuck = (if l.down then 0 else sin(pi * clamp(l.u * 1.12, 0, 1)) ^ 0.8) * (0.5 + min(1.1, l.high))
			local foot = l.at - how * l.sole + UP * loft
			local want = o.want[k]
			l.free = clamp(l.free + (if l.idle and want then dt / 0.3 else -dt / 0.22), 0, 1)
			if want then
				-- off the ground, and up against something, or only waving about
				l.hand, l.hv = Spring.vec(l.hand, l.hv, want - b.at, o.haste[k], 0.62, dt)
			else
				l.hand, l.hv = l.at - b.at, ZERO
			end
			if l.free > 0 then
				local w = smooth(l.free)
				foot = foot:Lerp(b.at + l.hand, w)
				how = how:Lerp(o.how[k] or how, w)
				tuck += (o.crook[k] - tuck) * w
			end
			front(b, l, foot, how, forward - UP * 0.1, tuck)
		else
			-- a hand. On the ground it's up on its fingers, with its wrist off the floor
			local shrug = o.shrug[k]
			Rig.carry(rig, l.clav, CFrame.Angles(shrug.X, shrug.Y, shrug.Z * l.s))
			local base = stood(l.up, l.way - l.s * 0.25)
			local tilt = 0.5 + l.roll * 1.25
			local f, u = base.LookVector, base.UpVector
			local y = f * cos(tilt) - u * sin(tilt)
			local z = -u * cos(tilt) - f * sin(tilt)
			local how = CFrame.fromMatrix(ZERO, y:Cross(z), y, z)
			local wrist = l.at + u * (plan.knuckle + 0.85 * max(0, l.roll) + 0.9 * max(0, l.shut)) - y * 0.81
			l.free = clamp(l.free + (if l.idle then dt / 0.32 else -dt / 0.22), 0, 1)
			local pole = right * (l.s * o.prop.X) + UP * o.prop.Y - forward * o.prop.Z
			local want = o.want[k]
			if want then
				-- somewhere for it to be that isn't the floor: it's heavy, and it's on the end of a long arm
				local goal = want - b.at
				l.hv -= (b.v - v0) * 0.55
				l.hand, l.hv = Spring.vec(l.hand, l.hv, goal, o.haste[k], 0.62, dt)
			else
				l.hand, l.hv = wrist - b.at, ZERO
			end
			local hold = o.how[k] or how
			l.turn = l.turn:Lerp(hold, min(1, dt * 14))
			local w = smooth(l.free)
			if w > 0 then
				wrist = wrist:Lerp(b.at + l.hand, w)
				how = how:Lerp(l.turn, w)
				local d = wrist - (world[l.clav] * joints[l.root].rest).Position
				if d.Magnitude > 0.05 then
					pole = pole:Lerp(elbow(rc, d.Unit, l.s, o.crook[k]), w)
				end
			end
			arm(b, l, wrist, how, pole)
			-- spread on the floor, shut behind it on the way through, open again to come down
			local shut = if l.down then -0.05 elseif l.u < 0.6 then 0.55 * smooth(l.u / 0.3) else 0.55 * (1 - smooth((l.u - 0.6) / 0.3))
			l.shut += (shut + (o.shut[k] - shut) * w - l.shut) * min(1, dt * 14)
			l.wide += (0.16 + (o.wide[k] - 0.16) * w - l.wide) * min(1, dt * 14)
		end
	end
	fingers(b, near, false)
	hair(b, dt, near, o.hang, o.gust, b.at.Y + min(b.rear, b.fore, 0) + 0.06)

	-- 5. If it's dead, it goes over the way it was hit, all the length of it ----------------------------------------------
	if g.mode == "dead" then
		local tilt = b.tilt
		if not tilt and plan.topple > 0 and b.four < 0.5 then
			local way = if b.way.Magnitude > 0 then b.way else forward
			local on = (b.legs[1].at + b.legs[2].at) / 2 + way * 0.4
			tilt = { at = on, axis = UP:Cross(way), a = 0, w = 0.35 }
			b.tilt = tilt
		end
		if tilt then
			tilt.w += plan.topple * sin(tilt.a + 0.04) * dt
			tilt.a += tilt.w * dt
			local over = CFrame.new(tilt.at) * CFrame.fromAxisAngle(tilt.axis, tilt.a) * CFrame.new(-tilt.at)
			rig.mesh.CFrame = over * rig.mesh.CFrame
			for i in joints do
				world[i] = over * world[i]
			end
		end
		if not b.letting and (o.limp or (tilt and tilt.a > 0.8)) then
			Beast.drop(b)
		end
	else
		b.tilt = nil
	end

	-- 6. If it was in a heap, it's not all the way out of it yet --------------------------------------------------------
	local up = b.up
	if up then
		up.t += dt / up.secs
		local mesh = up.mesh:Lerp(rig.mesh.CFrame, smooth(up.t * 1.2))
		rig.mesh.CFrame = mesh
		for i, j in joints do
			-- its middle first, and its head last
			local late = if i == ix.Head or i == ix.Neck then 0.25 else 0.08
			local turn = up.turns[i]:Lerp(j.bone.Transform, smooth((up.t - late) / (1 - late)))
			j.bone.Transform = turn
			world[i] = (if j.parent > 0 then world[j.parent] else mesh) * j.rest * turn
		end
		b.eye = world[ix.Head].Position
		if up.t >= 1 then
			b.up = nil
		end
	end
end

return Beast
