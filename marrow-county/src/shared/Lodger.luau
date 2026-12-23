--!strict
--!optimize 2
-- How a Lodger holds itself. There's no walk in this: it's a trunk and four long limbs, and every one of them is only ever
-- on its way to somewhere. Folded flat in a wall with its palms on the plaster; poured out from under the paper, head first;
-- along a floor on its hands and feet; up on its hind legs behind somebody. It goes from any of those to any other the
-- shortest way there is.
local Hash = require(script.Parent.Hash)
local Hollow = require(script.Parent.Hollow)
local Rig = require(script.Parent.Rig)

export type Ground = (from: Vector3, down: number) -> (Vector3?, Vector3?)
type Limb = {
	arm: boolean, s: number, a: number, b: number, off: number, -- s: -1 on its left; a, b: how long each half of it is; off: when in the stride it goes
	clav: number, root: number, mid: number, tip: number, -- which joints they are
	at: Vector3, turn: CFrame, fold: Vector3, -- the wrist or the ankle, how what's on the end of it's turned, and which way the middle of it's pushed out
	plant: Vector3, from: Vector3, to: Vector3, u: number, secs: number, down: boolean, high: number, -- where it's put down, and the step it's taking
	free: number, count: number, -- 1: it isn't on the ground at all; count: how many strides it's taken
}
export type Goal = {
	pos: Vector3, vel: Vector3, face: Vector3,
	mode: string, -- fold, out, in, crawl, still, rear, clutch, swipe, over
	look: Vector3?, -- what it's looking at
	hole: CFrame?, -- the hollow it's in, or going in at, or coming out of (Hollow.at)
	u: number?, -- how far it's got with that, 0 to 1
	head: CFrame?, -- the head it's got its hands round, looking the way that does; or that's on a pillow, looking at its own feet
	pull: number?, -- how nearly they've got it off them
	hit: number?, -- how long till its hand lands
	jaw: number,
}
export type Body = {
	rig: Rig.Rig, seed: number, ground: Ground, clock: number,
	at: Vector3, v: Vector3, yaw: number, phase: number, mode: string, since: number,
	hips: Vector3, rp: CFrame, rc: CFrame, rh: CFrame, -- the pelvis; and how that, the chest and the head are turned, from standing upright
	knock: Vector3, kv: Vector3, twist: number, tv: number, -- what's been done to it, wearing off
	limbs: { Limb },
	taps: { { at: Vector3, hand: boolean, hard: number } }, -- what came down on what, this frame
}

local Lodger = {
	HANDS = 5.2, -- how high up its hands go to be over somebody's eyes
	BEHIND = 1.55, -- how far behind them it stands
	LEAD = 1.55, -- how far its hips are behind where it's said to be
}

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

function Lodger.new(rig: Rig.Rig, seed: number, at: Vector3, face: Vector3, ground: Ground): Body
	local ix = rig.index
	local limbs: { Limb } = {}
	for k, n in { "UpArmL", "UpArmR", "ThighL", "ThighR" } do
		local arm = k < 3
		local s = if k % 2 == 1 then -1 else 1
		local side = if s < 0 then "L" else "R"
		local mid, tip = ix[(if arm then "LoArm" else "Calf") .. side], ix[(if arm then "Hand" else "Foot") .. side]
		limbs[k] = {
			arm = arm, s = s, a = rig.joints[mid].rest.Position.Magnitude, b = rig.joints[tip].rest.Position.Magnitude, off = ({ 0, 0.5, 0.58, 0.08 })[k],
			clav = if arm then ix["Clav" .. side] else 0, root = ix[n], mid = mid, tip = tip,
			at = at, turn = CFrame.identity, fold = UP, plant = at, from = at, to = at, u = 1, secs = 0.2, down = true, high = 0, free = 0, count = 0,
		}
	end
	local yaw = math.atan2(-face.X, -face.Z)
	local b: Body = {
		rig = rig, seed = seed, ground = ground, clock = Hash.at(seed, 3) * 50, at = at, v = Vector3.zero, yaw = yaw, phase = Hash.at(seed, 4), mode = "", since = 0,
		hips = at + UP * 1.7, rp = CFrame.Angles(0, yaw, 0), rc = CFrame.Angles(0, yaw, 0), rh = CFrame.Angles(0, yaw, 0), knock = Vector3.zero, kv = Vector3.zero, twist = 0, tv = 0, limbs = limbs, taps = {},
	}
	return b
end

-- It's been hit, or shoved. push: studs a second, to something that weighs next to nothing
function Lodger.shove(b: Body, push: Vector3, side: number)
	b.kv += cap(push, 26) * 0.8
	b.tv += side * push.Magnitude * 0.25
end

-- It was lying in a heap, and it's had enough of that: carries on from however it fell
function Lodger.take(b: Body, at: Vector3)
	local rig = b.rig
	local ix, home, world = rig.index, rig.home, rig.world
	b.hips = world[ix.Pelvis].Position
	b.rp = world[ix.Pelvis].Rotation * home[ix.Pelvis].Rotation:Inverse()
	b.rc = world[ix.Chest].Rotation * home[ix.Chest].Rotation:Inverse()
	b.rh = world[ix.Head].Rotation * home[ix.Head].Rotation:Inverse()
	b.at, b.v, b.knock, b.kv = at, Vector3.zero, Vector3.zero, Vector3.zero
	for _, l in b.limbs do
		local cf = world[l.tip]
		l.at, l.turn = cf.Position, cf.Rotation
		l.plant = Vector3.new(cf.Position.X, at.Y, cf.Position.Z)
		l.free, l.down, l.u = 1, true, 1
	end
end

-- The way in: along the floor, round, and up the inside of the wall. 0 is where it starts to turn, and it's above that inside
local RISE, IN, BEND = 1.02, 0.62, 0.6
local TURNED = pi / 2 * BEND
local function way(s: number): Vector3
	if s <= 0 then
		return Vector3.new(0, RISE, s - IN - BEND)
	elseif s < TURNED then
		local a = s / BEND
		return Vector3.new(0, RISE + BEND - BEND * cos(a), BEND * sin(a) - IN - BEND)
	end
	return Vector3.new(0, RISE + BEND + s - TURNED, -IN)
end

-- How far out along the floor in front of it somewhere is, for a body that's stood at `at`
Lodger.way = way

local function home(l: Limb, at: Vector3, fwd: Vector3, right: Vector3, fast: number, tall: number): Vector3
	if tall > 0.5 then -- up on its hind legs
		return at + right * (l.s * 0.5) + fwd * (if l.arm then 1 else 0.24 * l.s - 0.1)
	elseif l.arm then
		return at + fwd * (0.72 - 0.1 * fast) + right * (l.s * (0.92 - 0.14 * fast))
	end
	return at - fwd * (Lodger.LEAD - 0.12) + right * (l.s * (1.02 - 0.12 * fast))
end

local function under(b: Body, p: Vector3, level: number): Vector3
	local hit = b.ground(Vector3.new(p.X, level + 1.3, p.Z), 2.8)
	return Vector3.new(p.X, if hit then hit.Y else level, p.Z)
end

function Lodger.step(b: Body, dt: number, g: Goal)
	dt = clamp(dt, 1 / 400, 0.1)
	b.clock += dt
	table.clear(b.taps)
	local mode = g.mode
	if mode ~= b.mode then
		b.mode, b.since = mode, 0
	end
	b.since += dt
	local rig = b.rig
	local ix, joints, rest, world = rig.index, rig.joints, rig.home, rig.world
	local clock, seed = b.clock, b.seed

	-- where it is over the ground
	local away = g.pos - b.at
	if away.Magnitude > 9 then
		b.at, b.v, b.hips = g.pos, g.vel * FLAT, b.hips + away
		for _, l in b.limbs do
			l.at += away
			l.plant += away
			l.from += away
			l.to += away
		end
	end
	b.v = b.v:Lerp((g.vel + cap(away * 7, 7)) * FLAT, min(1, dt * 16))
	b.at += b.v * dt
	b.at = Vector3.new(b.at.X, b.at.Y + (g.pos.Y - b.at.Y) * min(1, dt * 12), b.at.Z)
	local turn = (math.atan2(-g.face.X, -g.face.Z) - b.yaw + pi) % (2 * pi) - pi
	b.yaw += clamp(turn * min(1, dt * 12), -13 * dt, 13 * dt)
	local fwd = Vector3.new(-sin(b.yaw), 0, -cos(b.yaw))
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local at, level = b.at, b.at.Y
	local speed = b.v.Magnitude
	local fast = clamp((speed - 5) / 8, 0, 1)

	-- a knock carries it off its line, and it comes back to it
	b.kv += (-b.knock * 60 - b.kv * 9) * dt
	b.knock += b.kv * dt
	b.tv += (-b.twist * 70 - b.tv * 8) * dt
	b.twist = clamp(b.twist + b.tv * dt, -1, 1)

	-- 1. Where the trunk ought to be ----------------------------------------------------------------------------------
	local hips: Vector3, dp: Vector3, dc: Vector3, dh: Vector3 = at, UP, UP, UP -- the pelvis, and the way that, the chest and the head go on from it
	local fp: Vector3, fc: Vector3, fh: Vector3 = fwd, fwd, fwd -- and what each of them's facing
	local stiff = 15 -- how quickly it gets there
	local tall = 0 -- 1: it's on its hind legs
	local tremble = 0.012 * Hash.wander(clock * 9, seed)
	local hole = g.hole
	local u = g.u or 0
	local breath = sin(clock * 1.5 + seed)
	local along, sigma = 0, 1
	if mode == "fold" and hole then
		local r, o = hole.RightVector, hole.LookVector
		hips = hole * Vector3.new(0.02, 0.52 + 0.02 * breath, -0.5)
		dp, dc, dh = UP + r * 0.10, UP - r * 0.20 + o * 0.04, UP * 0.9 + r * 0.45
		fp, fc = o, o
		-- its ear against the inside of it
		fh = o * 0.12 - r
		if g.look then
			fh = g.look - (hips + UP * 2.9)
			dh = UP * 0.55 + r * 0.8
		end
		stiff = 12
	elseif (mode == "out" or mode == "in") and hole then
		sigma = if mode == "in" then 1 else -1
		along = if mode == "in" then -3.35 + 7.3 * u else 4.6 - 4.95 * smooth(u * 0.8) / smooth(0.8)
		local x = hole.RightVector
		local function to(s: number): Vector3
			return hole * way(s)
		end
		hips = to(along)
		dp = to(along + sigma * 0.95) - hips
		dc = to(along + sigma * 2.35) - to(along + sigma * 0.95)
		dh = to(along + sigma * 3.4) - to(along + sigma * 2.75)
		-- side on, in there: it's what's in its back that takes up the room. It comes over onto its front as it comes round
		local function front(d: Vector3, s: number): Vector3
			local k = smooth(s / TURNED + 0.25)
			return x:Cross(d).Unit * (sigma * (1 - k)) + x * k
		end
		fp = front(dp, along + sigma * 0.5)
		fc = front(dc, along + sigma * 1.6)
		local fore = front(dh, along + sigma * 3)
		-- once it's out in the room the head comes up
		local out = clamp((-0.1 - (along + sigma * 2.8)) / 0.9, 0, 1)
		if out > 0 and mode == "out" then
			local o = hole.LookVector
			dh = dh:Lerp(UP * 0.8 + o * 0.45, out)
			fore = fore.Unit:Lerp(o - UP * 0.1, out)
		end
		fh = fore
		stiff = 34
	elseif mode == "rear" or mode == "clutch" or mode == "swipe" then
		tall = 1
		local high = if mode == "swipe" then 3.05 else 3.72
		local lean = if mode == "swipe" then 0.42 else 0.2
		if mode == "swipe" and g.hit then
			lean += if g.hit > 0 then -0.35 * smooth(1 - g.hit / 0.4) else 0.55 * exp(g.hit * 5)
		end
		hips = at + UP * (high + 0.03 * breath) - fwd * 0.25
		dp, dc = UP + fwd * lean * 0.5, UP + fwd * lean
		-- its head hangs over, beside theirs
		dh = UP * 0.5 + fwd * 0.75 + right * (0.75 * (if seed % 2 == 0 then 1 else -1))
		fh = fwd - UP * 0.5
		if g.look then
			fh = g.look - (hips + UP * 2.9)
		end
		local pull = g.pull or 0
		if pull > 0 then
			-- being shaken about by somebody
			hips += right * (0.16 * pull * Hash.wander(clock * 5, seed + 3)) + UP * (0.1 * pull * Hash.wander(clock * 4, seed + 4))
			dc += right * (0.35 * pull * Hash.wander(clock * 4.4, seed + 5))
		end
		stiff = if mode == "swipe" then 17 else 11
	elseif mode == "over" and g.head then
		-- on its hind legs beside a bed, and bent double over it, with its face where they'll see it if they open their eyes
		tall = 1
		local e = g.head.Position
		local to = e + g.head.LookVector * 1.45 + UP * 0.66
		local d = (to - at) * FLAT
		local toward = if d.Magnitude > 0.1 then d.Unit else fwd
		-- (or it's a top bunk, and it only has to stand up straight)
		local k = clamp((to.Y - level - 4.6) / 1.6, 0, 1)
		dp = toward * (0.62 - 0.5 * k) + UP * (0.8 + 0.2 * k)
		dc = toward * (1 - 0.6 * k) + UP * (0.02 + 0.9 * k)
		dh = toward * 0.95 - UP * (0.35 - 0.6 * k)
		hips = at + toward * (d.Magnitude - 2.75 + 1.35 * k) + UP * min(3.75, to.Y - level - 0.62 + 0.05 * breath)
		fp, fc = toward - UP * (0.6 * (1 - k)), toward * (0.1 + k) - UP * (1 - k)
		fh = e - to
		stiff = 9
	else
		-- on its hands and feet
		local ph = 2 * pi * b.phase
		local going = clamp(speed / 2, 0, 1)
		local low = 1.86 - 0.42 * fast
		hips = at - fwd * Lodger.LEAD + right * (0.13 * going * sin(ph)) + UP * (low + 0.05 * going * cos(2 * ph) + 0.015 * breath)
		local bend = (0.13 + 0.16 * fast) * going * sin(ph + 0.6)
		-- lower at the shoulders than it is behind
		dp = fwd - UP * (0.06 - 0.02 * fast) + right * bend
		dc = fwd + UP * (0.02 - 0.1 * (1 - fast)) - right * bend
		fp, fc = -UP + right * (0.16 * going * sin(ph)), -UP - right * (0.16 * going * sin(ph))
		dh = UP * 0.8 + fwd * 0.55
		fh = fwd - UP * 0.1
		stiff = 16
	end
	if g.look and mode ~= "fold" and mode ~= "in" and mode ~= "out" and mode ~= "swipe" and tall == 0 then
		-- it holds its head quite still, on its side, and the rest of it goes about underneath
		local d = g.look - (hips + dc.Unit * 2.4 + UP * 0.4)
		if d.Magnitude > 0.5 then
			d = d.Unit
			local ahead = d:Dot(fwd)
			if ahead < -0.2 then -- as far round as it'll go
				d = (d + fwd * (-0.2 - ahead) * 1.2).Unit
			end
			fh = d
			local side = d:Cross(UP)
			local tilt = 0.55 * (if Hash.at(seed, 5) > 0.5 then 1 else -1) + 0.35 * Hash.wander(clock * 0.35, seed + 9)
			dh = UP * cos(tilt) + side * sin(tilt) + fwd * 0.12
		end
	end
	if b.twist ~= 0 then
		dc += right * b.twist * 0.8
		dh += right * b.twist * 1.1
	end

	-- 2. Where it is ----------------------------------------------------------------------------------------------------
	local soon = 1 - exp(-stiff * dt)
	b.hips += b.v * dt
	b.hips = b.hips:Lerp(hips, soon)
	b.rp = b.rp:Lerp(frame(dp, fp), soon)
	b.rc = b.rc:Lerp(frame(dc, fc), soon)
	b.rh = b.rh:Lerp(frame(dh, fh), 1 - exp(-(if mode == "still" then 26 elseif mode == "in" or mode == "out" then 34 else 10) * dt))
	local pelvis = b.rp + b.hips + b.knock + Vector3.new(tremble, -tremble, tremble) * (if mode == "still" then 1.6 else 0.6)
	rig.mesh.CFrame = pelvis * rest[ix.Pelvis]:Inverse()
	Rig.put(rig, ix.Pelvis, pelvis * rest[ix.Pelvis].Rotation)
	local function on(name: string, from: string, r: CFrame)
		Rig.put(rig, ix[name], CFrame.new((world[ix[from]] * joints[ix[name]].rest).Position) * r * rest[ix[name]].Rotation)
	end
	on("Spine", "Pelvis", b.rp:Lerp(b.rc, 0.5))
	on("Chest", "Spine", b.rc)
	on("Neck", "Chest", b.rc:Lerp(b.rh, 0.5))
	on("Head", "Neck", b.rh)
	Rig.carry(rig, ix.Jaw, CFrame.Angles(-clamp(g.jaw, 0, 1.3) * 0.55, 0, 0))

	-- 3. Its hands and feet ---------------------------------------------------------------------------------------------
	local rate = 0.8 + speed * 0.2 -- strides a second
	local swing = 0.42 + 0.06 * fast
	local still = mode == "still"
	if speed > 0.3 and not still then
		b.phase += rate * dt
	end
	for k, l in b.limbs do
		local s = l.s
		-- somewhere for it to be that isn't the floor
		local want: Vector3?, how: CFrame?, fold: Vector3 = nil, nil, UP
		local quick = 13
		local open = 0.35 -- how far its fingers are shut
		if mode == "fold" and hole then
			local r, o = hole.RightVector, hole.LookVector
			if l.arm then
				want = hole * Vector3.new(0.74 * s, (if s < 0 then 3.2 else 3.8) + 0.03 * breath, -(Hollow.DEEP - Hollow.THICK - 0.09))
				how, fold = palm(UP + r * (0.12 * s), o), r * (0.22 * s) - UP - o * 0.25
				open = -0.05
			else
				-- its feet up against the sides, and its knees up past its elbows
				want = hole * Vector3.new(0.97 * s, 0.62, -0.5)
				how, fold = Rig.aim(Vector3.zero, UP * 0.7 + o * 0.7 + r * (0.2 * s), -r * s), UP + o * 0.16
			end
		elseif (mode == "out" or mode == "in") and hole then
			quick = 26
			local r, o = hole.RightVector, hole.LookVector
			local from = along + sigma * (if l.arm then 2.0 else 0)
			-- arms go on ahead, legs come on after, one a bit before the other
			-- (its legs go nearly straight in there, where there's no room for its knees, and it draws them out after it)
			local stretch = if l.arm then 1.55 + 0.2 * s * (if seed % 2 == 0 then 1 else -1) else -((if mode == "in" then 2.6 + smooth(along + 0.8) else 1.15 + 2.5 * smooth((along + 0.4) / 2.6)) - 0.12 * s)
			local to = from + sigma * stretch
			local p = way(to)
			local wide = if l.arm then 0.62 else 0.55
			if to < 0 then
				-- that's the floor
				p = Vector3.new(0, if l.arm then 0.3 else 0.36, p.Z)
				wide = if l.arm then 0.8 else 0.72
			end
			want = hole * Vector3.new(wide * s, p.Y, p.Z)
			local d = hole:VectorToWorldSpace((way(to + 0.1 * sigma) - way(to)).Unit)
			if l.arm then
				how = if to < 0 then palm(d - UP * 0.7, -UP - d * 0.6) else palm(d, -o)
				fold = r * (s * 0.7) + (if to < 0 then UP * 0.7 else -d * 0.4) - d * 0.3
			else
				how = if to < 0 then Rig.aim(Vector3.zero, d - UP * 0.4, UP) else Rig.aim(Vector3.zero, -d + r * (s * 0.3), o)
				fold = r * (s * 0.4) + (if along < 0 then UP * 0.9 + o * 0.3 else -o * 0.5)
			end
			open = 0.15
		elseif tall > 0 and l.arm then
			local head = g.head
			if mode == "over" and head then
				-- propped on what they're lying on, a hand either side of them
				local foot = head.LookVector
				local across = head.RightVector * (if head.RightVector:Dot(fwd) < 0 then -1 else 1)
				local near_ = (s > 0) == (right:Dot(foot) < 0) -- the one that's by their shoulder goes over to the far side of them
				want = head.Position + foot * (if near_ then 1.15 else 1.75) + across * (if near_ then 0.95 else -0.9) - UP * 1.12
				how = palm(across + foot * (if near_ then -0.25 else 0.35), -UP)
				fold = right * (s * 0.8) + UP * 0.8
				quick, open = 9, -0.1 + 0.12 * Hash.wander(clock * 1.7, seed + 7 * k)
			elseif mode == "swipe" then
				-- one arm's length of it, from up behind its own head
				local mine = s == (if seed % 2 == 0 then 1 else -1)
				local h = g.hit or 0.4
				local chest = world[ix.Chest].Position
				local aim = g.look or chest + fwd * 3
				if mine then
					local back = chest + right * (s * 1.35) + UP * 2.1 - fwd * 0.6
					local on_ = aim + right * (s * 0.35) - fwd * 0.3
					local past = chest + fwd * 1.5 - right * (s * 1.0) + UP * 0.1
					if h > 0.09 then
						want = back
					elseif h > 0 then
						want = back:Lerp(on_, 1 - h / 0.09)
						quick = 60
					else
						want = on_:Lerp(past, smooth(-h / 0.16))
						quick = 40
					end
					how = palm(fwd * (if h > 0 then 0.3 else 1) + UP * (if h > 0 then 0.8 else -0.2) - right * (s * 0.3), -right * s + fwd * 0.3)
					open = if h > 0 then -0.1 else 0.45
				else
					want = chest + right * (s * 0.95) + fwd * 1.15 - UP * 0.25
					how = palm(fwd + UP * 0.4, -right * s - UP * 0.2)
				end
				fold = right * s - UP * 0.35 - fwd * 0.3
			else
				local eyes = if head then head else CFrame.lookAlong(at + fwd * Lodger.BEHIND + UP * Lodger.HANDS, fwd)
				local r, o, up = eyes.RightVector, eyes.LookVector, eyes.UpVector
				if mode == "clutch" then
					-- across them, from both sides, and the fingers going through one another
					local slip = 0.22 * (g.pull or 0) * (0.6 + 0.4 * sin(clock * 13 + s))
					want = eyes.Position + r * (s * (0.47 + slip)) + o * (0.2 - 0.1 * slip) - up * (0.1 + 0.04 * s)
					how = palm(-r * (s * 0.92) + up * (0.28 + 0.1 * s) + o * 0.16, -o - r * (s * 0.25))
					quick, open = 24, 0.14
				else
					-- either side of them, not touching: up past its own shoulders, and then round
					local late = exp(-b.since * 4.5)
					want = eyes.Position + r * (s * (0.95 + 0.7 * late + 0.06 * Hash.wander(clock * 1.3, seed + k))) + o * (0.35 - 1.5 * late) + up * (0.12 - 0.5 * late)
					how = palm(up * 0.55 + o * 0.6 - r * (s * 0.35), -r * s)
					quick, open = 7, 0.05 + 0.25 * abs(Hash.wander(clock * 2.3, seed + 7 * k))
				end
				fold = right * (s * 0.9) - UP * 0.1 - fwd * 0.55
			end
		end

		-- and the floor, if that's where it's going
		l.free += clamp((if want then 1 else 0) - l.free, -dt * 5.5, dt * 11)
		local plantAt, plantTurn = l.at, l.turn
		if not want or l.free < 1 then
			local h = home(l, at, fwd, right, fast, tall)
			local strides = math.floor(b.phase - l.off)
			local far = ((l.plant - h) * FLAT).Magnitude
			local mate = b.limbs[if k % 2 == 1 then k + 1 else k - 1]
			if l.down and not still and ((speed > 0.3 and strides > l.count) or (far > (if tall > 0 then 0.55 else 0.7) and mate.down and speed <= 0.3) or far > 2.6) then
				l.down, l.u, l.from = false, 0, l.plant
				l.secs = if speed > 0.3 then swing / rate else 0.24
				l.high = if speed > 0.3 then 0.62 - 0.3 * fast else 0.4
			end
			l.count = strides
			if not l.down then
				if not still then
					l.u += dt / l.secs
				end
				-- to where it'll want to be, half way through standing on it
				local lead = if speed > 0.3 then (1 - l.u) * l.secs + 0.5 * (1 - swing) / rate else 0
				local to = h + b.v * lead
				l.to = under(b, to, level)
				if l.u >= 1 then
					l.down, l.u, l.plant = true, 1, l.to
					table.insert(b.taps, { at = l.to, hand = l.arm, hard = 0.35 + 0.65 * fast })
				end
			end
			local p, lift = l.plant, 0
			if not l.down then
				-- up quickly, held there while it thinks about it, and down
				local e = l.u
				p = l.from:Lerp(l.to, smooth(e / (0.72 + 0.2 * fast)))
				lift = l.high * smooth(e / 0.28) * (1 - smooth((e - 0.76) / 0.24))
			end
			local out = fwd + right * (s * (if l.arm then 0.28 else 0.55))
			out = out.Unit
			if l.arm then
				-- up on its fingertips
				local a = 0.72 - 0.5 * clamp(lift * 2, 0, 1)
				local y = out * cos(a) - UP * sin(a)
				plantTurn = palm(y, -UP * cos(a) - out * sin(a))
				plantAt = p + UP * (0.07 + lift) - y * 0.5
				open = -0.3 + 0.5 * clamp(lift * 2, 0, 1)
			else
				local a = (if tall > 0 then 0.12 else 0.62) + 0.4 * clamp(lift * 2, 0, 1)
				local y = out * cos(a) - UP * sin(a)
				plantTurn = palm(y, UP * cos(a) + out * sin(a))
				plantAt = p + UP * (0.16 + lift) - y * 0.55
			end
			if not want then
				fold = if l.arm then right * (s * 0.9) + UP * 0.6 - fwd * 0.45 elseif tall > 0 then fwd + right * (s * 0.3) else UP * 0.85 + right * (s * 0.42) + fwd * 0.45
			end
		else
			l.count, l.down, l.u = math.floor(b.phase - l.off), true, 1
			l.plant = Vector3.new(l.at.X, level, l.at.Z)
		end
		local e = 1 - exp(-quick * dt)
		l.at += b.v * dt * (if want then 1 else 0)
		if want and how then
			local t, r = want :: Vector3, how :: CFrame
			local free = smooth(l.free)
			l.at = l.at:Lerp(plantAt:Lerp(t, free), if l.free < 1 then max(e, 1 - free) else e)
			l.turn = l.turn:Lerp(plantTurn:Lerp(r, free), e)
		else
			l.at = plantAt:Lerp(l.at, smooth(l.free))
			l.turn = plantTurn:Lerp(l.turn, smooth(l.free))
		end
		l.fold = l.fold:Lerp(fold.Unit, min(1, dt * 14))

		-- and it reaches for it
		local side = if s < 0 then "L" else "R"
		if l.arm then
			-- its shoulder blades stand up as it leans on them
			Rig.carry(rig, l.clav, CFrame.Angles(0, 0, s * (if tall > 0 or mode == "fold" then 0.1 else -0.18)))
		end
		local from = (world[joints[l.root].parent] * joints[l.root].rest).Position
		local mid, stop = Rig.reach(from, l.at, l.a, l.b, l.fold)
		local out = mid - (from + stop) / 2
		out = if out.Magnitude > 0.06 then out else l.fold
		if l.arm then
			out = -out
		end
		Rig.put(rig, l.root, Rig.aim(from, mid, out))
		Rig.put(rig, l.mid, Rig.aim(mid, stop, out))
		Rig.put(rig, l.tip, l.turn + stop)
		if l.arm then
			Rig.carry(rig, ix["Fing" .. side .. "1"], CFrame.Angles(open, 0, 0))
			Rig.carry(rig, ix["Fing" .. side .. "2"], CFrame.Angles(open * 0.8, 0, 0))
			Rig.carry(rig, ix["Thumb" .. side .. "1"], CFrame.Angles(open * 0.5, 0, 0))
			Rig.carry(rig, ix["Thumb" .. side .. "2"], CFrame.Angles(open * 0.6, 0, 0))
		end
	end
end

return Lodger
