--!strict
--!optimize 2
-- How a Climber holds itself up a tree: flat against the bark with its elbows out, a hand and the other foot at a time. It
-- goes up like that and it comes down like that, head first, and it can look at you the whole way with its chest to the
-- wood. Off the tree there's only the jump, and what it lands like. After that it's on its feet, and Walker's.
--
-- Also where the bark is, which both sides have to agree about: they none of them grow straight.
local Hash = require(script.Parent.Hash)
local Rig = require(script.Parent.Rig)

local Climber = {
	MID = 2.9, -- its middle's this far over where it's said to be
	OUT = 0.86, -- and this far off the bark
	CROUCH = 0.42, -- how long it takes to get its feet under it, before it jumps
	BEAT = 0.4, -- and how long it's down on all fours after it
	BLEND = 0.22, -- from that onto its feet, or off them
}

-- Each tree a body could get up: how high, and there the middle of the trunk, and how thick it is out to the corners, all
-- before it's scaled. (tools/woods.py draws them; these were measured off that)
local BOLES: { [string]: { { number } } } = {
	pine1 = { { 0, 1.91, -0.22, 2.37 }, { 2.09, 1.8, -0.14, 1.74 }, { 9.83, 1.39, 0.23, 1.43 }, { 19.5, 1.05, 0.61, 1.21 }, { 29.16, 0.88, 0.98, 0.93 }, { 38.83, 1.03, 1.18, 0.65 } },
	pine2 = { { 0, 1.33, 0.85, 2.45 }, { 2.26, 1.32, 0.85, 1.82 }, { 11.06, 1.21, 0.67, 1.53 }, { 22.06, 0.76, 0.31, 1.25 }, { 33.06, 0.23, -0.11, 0.98 }, { 44.06, -0.29, -0.53, 0.7 } },
	pine3 = { { 0, 0.11, -0.13, 2.23 }, { 1.78, 0.04, -0.06, 1.58 }, { 8.45, -0.18, 0.21, 1.41 }, { 16.78, -0.23, 0.7, 1.11 }, { 25.11, 0.04, 1.1, 0.85 }, { 33.44, 0.48, 1.42, 0.63 } },
	snag1 = { { 0, -0.12, 2.17, 1.36 }, { 1.21, -0.23, 2.12, 1.03 }, { 5.34, -0.73, 1.78, 0.9 }, { 10.51, -1.09, 1.26, 0.85 }, { 15.67, -1.15, 0.72, 0.77 }, { 20.84, -0.87, 0.2, 0.69 }, { 26.01, -0.32, -0.18, 0.6 }, { 31.17, 0.36, -0.38, 0.53 } },
	snag2 = { { 0, -1.95, 1.37, 1.36 }, { 0.93, -1.8, 1.35, 1.01 }, { 3.73, -1.34, 1.15, 0.93 }, { 7.23, -0.66, 0.72, 0.86 }, { 10.73, -0.03, 0.19, 0.75 }, { 14.23, 0.39, -0.34, 0.69 }, { 17.73, 0.49, -0.85, 0.6 }, { 21.23, 0.23, -1.22, 0.52 } },
}
-- how far up the first green boughs are. Below that there's nothing between you and whatever's on it
local BARE: { [string]: number } = { pine1 = 21.5, pine2 = 27.7, pine3 = 15.4, snag1 = 27, snag2 = 17.5 }
Climber.BOLES = BOLES

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local sin, cos, exp, min, max, clamp, abs, pi = math.sin, math.cos, math.exp, math.min, math.max, math.clamp, math.abs, math.pi

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function cap(v: Vector3, m: number): Vector3
	local l = v.Magnitude
	return if l > m then v * (m / l) else v
end

-- Whether that's a tree it could get up
function Climber.climbs(kind: string): boolean
	return BOLES[kind] ~= nil
end

-- The middle of the trunk that many studs up it, from the foot of the tree and the way that's turned; and how thick it is
function Climber.bole(kind: string, k: number, high: number): (Vector3, number)
	local list = BOLES[kind]
	local h = high / k
	local a, b = list[1], list[2]
	for i = 2, #list do
		a, b = list[i - 1], list[i]
		if h <= b[1] then
			break
		end
	end
	local u = clamp((h - a[1]) / (b[1] - a[1]), 0, 1)
	-- (it's seven flat faces, and a hand's as likely to be on one as on a corner)
	return Vector3.new((a[2] + (b[2] - a[2]) * u) * k, high, (a[3] + (b[3] - a[3]) * u) * k), (a[4] + (b[4] - a[4]) * u) * k * 0.945
end

-- The most of one there is to be on, and as high as it's still in plain sight: where its feet go, in studs
function Climber.reach(kind: string, k: number): (number, number)
	local list = BOLES[kind]
	local top = list[#list - 1][1] * k - 6
	return top, min(BARE[kind] * k - 5.6, top)
end

-- Somewhere on the bark: that high, that way round, and that far out from it. Then straight out of it from there
function Climber.on(kind: string, k: number, high: number, round: number, out: number): (Vector3, Vector3)
	local mid, r = Climber.bole(kind, k, high)
	local n = Vector3.new(cos(round), 0, sin(round))
	return mid + n * (r + out), n
end

-- And the other way about: how high up it that is, and which way round
function Climber.find(kind: string, k: number, at: Vector3): (number, number)
	local mid = Climber.bole(kind, k, at.Y)
	local d = at - mid
	return at.Y, math.atan2(d.Z, d.X)
end

-- Where something that jumps is, u of the way through it
function Climber.arc(from: Vector3, to: Vector3, high: number, u: number): Vector3
	return from:Lerp(to, u) + UP * (4 * high * u * (1 - u))
end

type Limb = {
	arm: boolean, s: number, a: number, b: number, off: number, -- s: -1 on its left; a, b: how long each half of it is; off: when in the stride it goes
	clav: number, root: number, mid: number, tip: number, -- which joints they are
	at: Vector3, turn: CFrame, fold: Vector3,
	plant: Vector3, from: Vector3, u: number, down: boolean, count: number, -- where it's got hold (how high, which way round), and the reach it's making
}
export type Goal = {
	mode: string, -- up: on a tree; coil: about to jump off it; leap; land: on all fours on the ground
	base: CFrame, -- the foot of the tree, or the ground under it, with -Z the way it's facing
	kind: string, k: number, -- which sort of tree
	high: number, round: number, -- where on it
	way: number, -- which way its head is: 0 up, pi down
	look: Vector3?, jaw: number,
	at: Vector3?, u: number?, vel: Vector3?, -- where it is in the air, and how far through that
}
export type Tap = { at: Vector3, hand: boolean, hard: number }
export type Body = {
	rig: Rig.Rig, seed: number, clock: number, phase: number, mode: string, since: number,
	high: number, round: number, way: number, vh: number, vr: number, -- where on the trunk, and how fast it's going up it and round it
	base: CFrame, hips: Vector3, rp: CFrame, rc: CFrame, rh: CFrame, -- the pelvis, and how that, the chest and the head are turned; all of it from `base`
	knock: Vector3, kv: Vector3, twist: number, tv: number, -- what's been done to it, wearing off
	slip: Vector3, -- how far from where the jump says it was when it went, and that wears off too
	limbs: { Limb }, taps: { Tap },
}

-- Turned so its backbone runs along y and its front's as near as can be to `front`
local function frame(y: Vector3, front: Vector3): CFrame
	y = y.Unit
	local z = y * front:Dot(y) - front
	z = if z.Magnitude > 1e-3 then z.Unit else y:Cross(Vector3.new(0.3, 0.2, 0.9)).Unit
	return CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
end

-- A hand with its fingers going along y and its palm to z
local function palm(y: Vector3, z: Vector3): CFrame
	y = y.Unit
	z = z - y * z:Dot(y)
	z = if z.Magnitude > 1e-3 then z.Unit else y:Cross(Vector3.new(0.9, 0.2, 0.3)).Unit
	return CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
end

function Climber.new(rig: Rig.Rig, seed: number): Body
	local ix = rig.index
	local limbs: { Limb } = {}
	for i, n in { "UpArmL", "UpArmR", "ThighL", "ThighR" } do
		local arm = i < 3
		local s = if i % 2 == 1 then -1 else 1
		local side = if s < 0 then "L" else "R"
		local mid, tip = ix[(if arm then "LoArm" else "Calf") .. side], ix[(if arm then "Hand" else "Foot") .. side]
		limbs[i] = {
			arm = arm, s = s, a = rig.joints[mid].rest.Position.Magnitude, b = rig.joints[tip].rest.Position.Magnitude, off = ({ 0, 0.5, 0.56, 0.06 })[i],
			clav = if arm then ix["Clav" .. side] else 0, root = ix[n], mid = mid, tip = tip,
			at = Vector3.zero, turn = CFrame.identity, fold = UP, plant = Vector3.zero, from = Vector3.zero, u = 1, down = true, count = 0,
		}
	end
	return {
		rig = rig, seed = seed, clock = Hash.at(seed, 3) * 50, phase = Hash.at(seed, 4), mode = "", since = 0, high = 0, round = 0, way = 0, vh = 0, vr = 0,
		base = CFrame.identity, hips = Vector3.zero, rp = CFrame.identity, rc = CFrame.identity, rh = CFrame.identity, knock = Vector3.zero, kv = Vector3.zero, twist = 0, tv = 0, slip = Vector3.zero, limbs = limbs, taps = {},
	}
end

-- It's been hit, up there
function Climber.shove(b: Body, push: Vector3, side: number)
	b.kv += b.base:VectorToObjectSpace(cap(push, 22)) * 0.4
	b.tv += side * push.Magnitude * 0.2
end

-- Where its hand or its foot would like to be, for a body that's there and pointing that way: how high, and which way round
local function home(l: Limb, g: Goal, high: number, round: number, way: number): Vector3
	local u, v
	if l.arm then
		-- one always further on than the other: there's nothing on a tree that comes in pairs
		u, v = 2.62 + 0.42 * l.s, 0.98 * l.s
	else
		u, v = -1.5 - 0.3 * l.s, 1.04 * l.s
	end
	local up = u * cos(way) - v * sin(way)
	local across = u * sin(way) + v * cos(way)
	local mid = high + Climber.MID
	local _, r = Climber.bole(g.kind, g.k, mid + up)
	-- (it can't put its arms further round than round; and its right's the way round that counts down)
	return Vector3.new(max(0.6, mid + up), round - clamp(across / max(r, 0.35), -2.05, 2.05), 0)
end

local function around(a: number, b: number): number
	return (b - a + pi) % (2 * pi) - pi
end

function Climber.step(b: Body, dt: number, g: Goal)
	dt = clamp(dt, 1 / 400, 0.1)
	b.clock += dt
	table.clear(b.taps)
	local rig = b.rig
	local ix, joints, rest, world = rig.index, rig.joints, rig.home, rig.world
	local clock, seed = b.clock, b.seed
	local mode = g.mode
	local new = b.mode == ""
	local off = false -- it's only this moment let go
	if mode ~= b.mode then
		local was = b.mode
		b.mode, b.since = mode, 0
		off = mode == "leap"
		local far = b.base ~= g.base
		if new or far then
			-- the same body, said from somewhere else
			local to = g.base:Inverse() * b.base
			b.hips = to * b.hips
			b.rp, b.rc, b.rh = to.Rotation * b.rp, to.Rotation * b.rc, to.Rotation * b.rh
			b.knock, b.kv = Vector3.zero, Vector3.zero
			for _, l in b.limbs do
				l.at, l.turn, l.fold = to * l.at, to.Rotation * l.turn, to:VectorToWorldSpace(l.fold)
				l.u, l.down = 1, true
			end
		end
		if new or (was ~= "up" and was ~= "coil") then
			b.high, b.round, b.way, b.vh, b.vr = g.high, g.round, g.way, 0, 0
		end
	end
	b.since += dt
	b.base = g.base
	local base = g.base
	local look = if g.look then base:PointToObjectSpace(g.look) else nil

	b.kv += (-b.knock * 70 - b.kv * 9) * dt
	b.knock += b.kv * dt
	b.tv += (-b.twist * 70 - b.tv * 8) * dt
	b.twist = clamp(b.twist + b.tv * dt, -1, 1)

	-- 1. Where the trunk of it ought to be --------------------------------------------------------------------------------
	local hips: Vector3, dp: Vector3, dc: Vector3, dh: Vector3 = b.hips, UP, UP, UP -- the pelvis, and the way that, the chest and the head go on from it
	local fp: Vector3, fc: Vector3, fh: Vector3 = -UP, -UP, -UP -- and what each of them's facing
	local stiff = 18
	local on = mode == "up" or mode == "coil"
	local along, across, out = UP, Vector3.xAxis, Vector3.zAxis -- the way its head is, its right, and away from what it's on
	local speed = 0
	if on then
		local rate = min(1, dt * 14)
		local vh, vr = (g.high - b.high) / dt, around(b.round, g.round) / dt
		if abs(g.high - b.high) > 7 then
			b.high, b.round, vh, vr = g.high, g.round, 0, 0
		end
		b.vh += (vh - b.vh) * rate
		b.vr += (vr - b.vr) * rate
		b.high, b.round = g.high, b.round + around(b.round, g.round)
		-- it swings round about its middle, and lets go of nothing while it does it
		b.way += clamp(around(b.way, g.way) * min(1, dt * 11), -9 * dt, 9 * dt)
		local mid, r = Climber.bole(g.kind, g.k, b.high + Climber.MID)
		speed = math.sqrt(b.vh * b.vh + (b.vr * r) ^ 2)
		out = Vector3.new(cos(b.round), 0, sin(b.round))
		-- (a tree leans, and it lies along it)
		local lean = Climber.bole(g.kind, g.k, b.high + Climber.MID + 2) - Climber.bole(g.kind, g.k, b.high + Climber.MID - 2)
		local grain = (lean - out * lean:Dot(out)).Unit
		local side = grain:Cross(out)
		along = grain * cos(b.way) + side * sin(b.way)
		across = out:Cross(along) * -1
		local going = clamp(speed / 5, 0, 1)
		local ph = 2 * pi * b.phase
		local breath = sin(clock * (if mode == "coil" then 5 else 1.7) + seed)
		local middle = mid + out * (r + Climber.OUT + 0.05 * breath)
		-- its back goes from side to side as it reaches, like anything's that climbs with its belly to the wall
		local bend = 0.3 * going * sin(ph + 0.5)
		if mode == "coil" then
			-- drawn up against it with its feet high, and its chest coming away
			local u = smooth(b.since / Climber.CROUCH)
			hips = middle - along * (1.25 - 0.45 * u) + out * (0.1 + 0.75 * u)
			dp = along + out * (0.35 * u)
			dc = along + out * (0.55 * u)
			stiff = 24
		else
			hips = middle - along * 1.25 + across * (0.2 * going * sin(ph)) + out * 0.12
			dp = along - out * 0.12 + across * bend
			dc = along + out * (0.1 + 0.03 * breath) - across * bend
		end
		fp, fc = -out, -out
		-- its head's up off the wood, and it goes where it's going unless there's something to look at
		dh = along * 0.75 + out * 0.6
		fh = along * 0.8 - out * 0.35
	elseif mode == "leap" and g.at then
		local vel = base:VectorToObjectSpace(g.vel or Vector3.zero)
		local u = g.u or 0
		local ahead = vel * FLAT
		along = if ahead.Magnitude > 0.2 then ahead.Unit else -Vector3.zAxis
		out = UP
		across = along:Cross(UP)
		-- flat out to begin with, and it's got its feet under it again by the end
		local pitch = clamp(math.atan2(vel.Y, max(ahead.Magnitude, 4)), -1.1, 0.9) * (1 - 0.5 * u)
		local d = along * cos(pitch) + UP * sin(pitch)
		local belly = along * sin(pitch) - UP * cos(pitch)
		-- (and by then it's as low as it lands)
		hips = base:PointToObjectSpace(g.at) + (UP * Climber.MID - d * 1.25):Lerp(UP * 2.1 - along * 1.15, smooth((u - 0.45) / 0.55))
		dp, dc = d, d - belly * 0.25
		fp, fc = belly, belly
		dh, fh = d * 0.6 - belly * 0.8, d
		stiff = 22
	elseif mode == "land" then
		-- all of it goes down between its hands, and comes up again
		local t = b.since
		local sink = 1.35 * exp(-t * 7) * sin(t * 15)
		along, across, out = -Vector3.zAxis, Vector3.xAxis, UP
		hips = Vector3.new(0, 1.95 - 0.75 * sink, 1.15)
		dp = Vector3.new(0, 0.02 - 0.22 * (1 - sink), -1)
		dc = Vector3.new(0, 0.12 - 0.3 * sink, -1)
		fp, fc = -UP, -UP
		dh, fh = Vector3.new(0, 0.85, -0.5), Vector3.new(0, 0.05, -1)
		stiff = 30
	end
	if look then
		-- it'll turn its head right round to keep you in front of it, and it holds it quite still
		local d = look - (hips + dc.Unit * 2.7)
		if d.Magnitude > 0.5 then
			d = d.Unit
			-- (not through the tree)
			local into = d:Dot(out)
			if on and into < -0.25 then
				d = (d - out * (into + 0.25)).Unit
			end
			fh = d
			local tilt = 0.5 * (if Hash.at(seed, 5) > 0.5 then 1 else -1) + 0.3 * Hash.wander(clock * 0.3, seed + 9)
			local side = d:Cross(UP)
			side = if side.Magnitude > 0.05 then side.Unit else across
			dh = (if mode == "leap" then UP else UP * cos(tilt) + side * sin(tilt)) + (if on then out * 0.3 + along * 0.25 else Vector3.zero)
		end
	end
	if b.twist ~= 0 then
		dc += across * b.twist * 0.7
		dh += across * b.twist
	end

	-- 2. Where it is ------------------------------------------------------------------------------------------------------
	local soon = if new then 1 else 1 - exp(-stiff * dt)
	-- (it's carried along whole, and only settles against that)
	if off then
		b.slip = if new then Vector3.zero else b.hips - hips
	end
	b.hips = if mode == "leap" then hips + b.slip * exp(-b.since * 9) else b.hips + (if on then along * (b.vh * cos(b.way)) * dt * (1 - soon) else Vector3.zero)
	b.hips = if mode == "leap" then b.hips else b.hips:Lerp(hips, soon)
	b.rp = b.rp:Lerp(frame(dp, fp), soon)
	b.rc = b.rc:Lerp(frame(dc, fc), soon)
	b.rh = b.rh:Lerp(frame(dh, fh), if new then 1 else 1 - exp(-9 * dt))
	local tremble = 0.01 * Hash.wander(clock * 8, seed)
	-- how it's turned from standing upright, there, in the world
	local rp, rc, rh = base.Rotation * b.rp, base.Rotation * b.rc, base.Rotation * b.rh
	local pelvis = rp + base * (b.hips + b.knock + Vector3.new(tremble, -tremble, tremble))
	rig.mesh.CFrame = pelvis * rest[ix.Pelvis]:Inverse()
	Rig.put(rig, ix.Pelvis, pelvis * rest[ix.Pelvis].Rotation)
	local function bone(name: string, from: string, r: CFrame)
		Rig.put(rig, ix[name], CFrame.new((world[ix[from]] * joints[ix[name]].rest).Position) * r * rest[ix[name]].Rotation)
	end
	bone("Spine", "Pelvis", rp:Lerp(rc, 0.5))
	bone("Chest", "Spine", rc)
	bone("Neck", "Chest", rc:Lerp(rh, 0.5))
	bone("Head", "Neck", rh)
	Rig.carry(rig, ix.Jaw, CFrame.Angles(-clamp(g.jaw, 0, 1.3) * 0.55, 0, 0))

	-- 3. Its hands and feet -------------------------------------------------------------------------------------------------
	local rate = 0.9 + speed * 0.24 -- reaches a second, of each of them
	local swing = 0.4
	if mode == "up" and speed > 0.35 then
		b.phase += rate * dt
	end
	for i, l in b.limbs do
		local s = l.s
		local want: Vector3, how: CFrame, fold: Vector3
		local open = 0.4 -- how far its fingers are shut
		if on then
			local h = home(l, g, b.high, b.round, b.way)
			if new then
				l.plant, l.u, l.down = h, 1, true
			end
			local _, r = Climber.bole(g.kind, g.k, h.X)
			local slack = math.sqrt((l.plant.X - h.X) ^ 2 + ((l.plant.Y - h.Y) * r) ^ 2)
			local strides = math.floor(b.phase - l.off)
			local mate = b.limbs[if i % 2 == 1 then i + 1 else i - 1]
			if l.down and mode == "up" and ((speed > 0.35 and strides > l.count) or (slack > 0.8 and mate.down and speed <= 0.35) or slack > 2.4) then
				l.down, l.u, l.from = false, 0, l.plant
			end
			l.count = strides
			local p, lift = l.plant, 0
			if not l.down then
				local secs = if speed > 0.35 then swing / rate else 0.2
				l.u += dt / secs
				-- to where it'll want to be half way through hanging from it
				local lead = if speed > 0.35 then max(0, 1 - l.u) * secs + 0.5 * (1 - swing) / rate else 0
				local to = h + Vector3.new(b.vh, b.vr, 0) * lead
				if l.u >= 1 then
					l.down, l.u, l.plant = true, 1, to
					p = to
					local at = Climber.on(g.kind, g.k, to.X, to.Y, 0)
					table.insert(b.taps, { at = base * at, hand = l.arm, hard = clamp(speed / 9, 0.15, 1) })
				else
					p = l.from:Lerp(to, smooth(l.u))
					lift = 0.5 * sin(pi * l.u)
				end
			end
			local at, n = Climber.on(g.kind, g.k, p.X, p.Y, lift)
			local grain = Vector3.new(0, 1, 0)
			local side = grain:Cross(n)
			local d = grain * cos(b.way) + side * sin(b.way) -- the way its head is, over there
			local o = n:Cross(d) * -s -- and away from its own middle
			if l.arm then
				-- hooked over the edge of it, fingers on round the back
				local y = d * 0.72 + o * 0.62 - n * 0.3
				how = palm(y, -n)
				want = at + n * 0.13 - y.Unit * 0.42
				fold = across * (s * 0.95) + out * 0.65 - along * 0.75
				open = 0.42 - 0.6 * min(1, lift * 3)
			else
				-- on the inside of its foot, toes out
				local y = o * 0.62 - d * 0.18 - n * 0.55
				how = Rig.aim(Vector3.zero, y, n * 0.9 + d * 0.5)
				want = at + n * 0.42 - o * 0.1
				fold = across * (s * 1.05) + out * 0.55 + along * 0.55
			end
			if mode == "coil" then
				-- one hand's already off it
				local u = smooth(b.since / Climber.CROUCH)
				if l.arm and s == (if seed % 2 == 0 then 1 else -1) then
					want = want:Lerp(b.hips + along * 2.2 + out * 1.7 + across * (s * 1.1), u)
				end
			end
		elseif mode == "leap" then
			local u = g.u or 0
			local chest = b.hips + b.rc.YVector * 2.4
			if l.arm then
				-- both hands out ahead of it, and then down for the ground
				want = chest + along * (1.9 - 0.5 * u) + across * (s * (0.75 + 0.25 * u)) + UP * (0.55 - 1.7 * u)
				how = palm(along + UP * (0.5 - 0.9 * u) + across * (s * 0.25), -UP + along * 0.4)
				fold = across * (s * 0.8) + UP * 0.5 - along * 0.3
				open = -0.2
			else
				-- its legs come on after, and then up under it
				want = b.hips - b.rp.YVector * (2.55 - 1.7 * smooth(u * 1.25)) + across * (s * (0.5 + 0.35 * u)) - UP * (0.2 + 1.5 * smooth(u * 1.1))
				how = Rig.aim(Vector3.zero, along * (u - 0.45) - UP * 0.9, UP + along * 0.2)
				fold = along * 0.8 + across * (s * 0.6) + UP * 0.3
			end
		else
			if l.arm then
				want = Vector3.new(s * 1.12, 0.2, -1.75 - 0.35 * s * (if seed % 2 == 0 then 1 else -1))
				how = palm(Vector3.new(s * 0.35, -0.5, -1), Vector3.new(0, -1, 0.4))
				fold = Vector3.new(s * 1, 0.75, 0.5)
				open = -0.2
			else
				want = Vector3.new(s * 1.05, 0.36, 1.5 + 0.35 * s * (if seed % 2 == 0 then 1 else -1))
				how = Rig.aim(Vector3.zero, Vector3.new(s * 0.45, -0.45, -1), Vector3.new(0, 1, -0.4))
				fold = Vector3.new(s * 0.9, 0.7, -1)
			end
		end
		local e = if new or (on and l.down and mode == "up" and b.since > 0.4) then 1 elseif on and mode == "up" and b.since > 0.4 then 1 - exp(-45 * dt) else 1 - exp(-(if mode == "land" then 34 elseif mode == "leap" then 15 else 16) * dt)
		if mode == "leap" and g.vel then
			l.at += base:VectorToObjectSpace(g.vel) * dt
		end
		l.at = l.at:Lerp(want, e)
		l.turn = l.turn:Lerp(how, if new then 1 else 1 - exp(-22 * dt))
		l.fold = l.fold:Lerp(fold.Unit, if new then 1 else min(1, dt * 14))

		-- and it reaches for it
		local side = if s < 0 then "L" else "R"
		if l.arm then
			Rig.carry(rig, l.clav, CFrame.Angles(0, 0, s * 0.2))
		end
		local from = (world[joints[l.root].parent] * joints[l.root].rest).Position
		local push = base:VectorToWorldSpace(l.fold)
		local mid, stop = Rig.reach(from, base * l.at, l.a, l.b, push)
		local bent = mid - (from + stop) / 2
		bent = if bent.Magnitude > 0.06 then bent else push
		if l.arm then
			bent = -bent
		end
		Rig.put(rig, l.root, Rig.aim(from, mid, bent))
		Rig.put(rig, l.mid, Rig.aim(mid, stop, bent))
		Rig.put(rig, l.tip, base.Rotation * l.turn + stop)
		if l.arm then
			Rig.carry(rig, ix["Fing" .. side .. "1"], CFrame.Angles(open, 0, 0))
			Rig.carry(rig, ix["Fing" .. side .. "2"], CFrame.Angles(open * 0.8, 0, 0))
			Rig.carry(rig, ix["Thumb" .. side .. "1"], CFrame.Angles(open * 0.5, 0, 0))
			Rig.carry(rig, ix["Thumb" .. side .. "2"], CFrame.Angles(open * 0.6, 0, 0))
		end
	end
end

return Climber
