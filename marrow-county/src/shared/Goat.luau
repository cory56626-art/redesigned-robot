--!strict
--!optimize 2
-- How a goat holds itself: with its head down in the grass, or up, because it's heard something, or flat out with its ears
-- back; and then what it does once something's had its teeth in it. What its feet do about any of that is Beast's business.
--   Every number that's an angle is in radians and is how far it's turned from how it was made, which is standing with its
-- head up.
local Beast = require(script.Parent.Beast)
local Hash = require(script.Parent.Hash)
local Heap = require(script.Parent.Heap)
local Rig = require(script.Parent.Rig)

local Goat = {}

Goat.TALL = 4.1 -- studs, to the tops of its horns
Goat.REACH = 1.2 -- how far off a tree it stands to get up against it

local V = Vector3.new
local FLAT = Vector3.new(1, 0, 1)
local ZERO = Vector3.zero
local TAU = 2 * math.pi
local sin, cos, atan2, exp, floor, clamp, min, max, abs = math.sin, math.cos, math.atan2, math.exp, math.floor, math.clamp, math.min, math.max, math.abs
local smooth, round = Beast.smooth, Beast.round

local BITE = V(-0.257, 0.293, -0.143) -- where it gets it: the left side of its neck. From where its neck starts
type Shard = { i: number, at: number, away: Vector3, u: number, v: number, up: boolean }
type Keep = { shards: { Shard }, ears: { { i: number, rest: CFrame, s: number } }, tail: { i: number, rest: CFrame } }

local function mix(a: number, b: number, w: number): number
	return a + (b - a) * w
end

-- 0 and up to 1 and back again: up over the first of `u`, and down over the second
local function pulse(x: number, u: number, d: number): number
	return smooth(x / u) * (1 - smooth((x - u) / d))
end

local function begin(b: Beast.Body): Keep
	local rig = b.rig
	local ix, home = rig.index, rig.home
	local bite = home[ix.Neck].Position + BITE
	local shards: { Shard }, far = {}, 0.01
	for i, j in rig.joints do
		if string.sub(j.name, 1, 6) == "Sprout" then
			local d = (home[i].Position - bite).Magnitude
			far = max(far, d)
			table.insert(shards, { i = i, at = d, away = (j.bone:GetAttribute("Away") :: Vector3?) or V(0, -0.5, 0), u = 0, v = 0, up = false })
		end
	end
	for _, s in shards do
		s.at = 0.05 + 0.8 * (s.at / far) + 0.06 * Hash.at(b.seed, s.i, 9)
	end
	local ears = {}
	for k, side in { "L", "R" } do
		local i = ix["Ear" .. side]
		table.insert(ears, { i = i, rest = home[i].Rotation, s = if k == 1 then -1 else 1 })
	end
	return { shards = shards, ears = ears, tail = { i = ix.Tail, rest = home[ix.Tail].Rotation } }
end

-- What's coming up through it. much: 0 for none of it, and 1 for all there's going to be. It doesn't creep out: each piece
-- of it goes when it goes, and the rest of the goat finds out about it then
local function stone(b: Beast.Body, dt: number, much: number)
	local keep = b.keep :: Keep?
	local fresh = keep == nil
	local k: Keep = keep or begin(b)
	b.keep = k
	local rig = b.rig
	for _, s in k.shards do
		local up = much >= s.at
		if fresh then
			s.up, s.u = up, if up then 1 else 0
			Rig.carry(rig, s.i, CFrame.new(s.away * (1 - s.u)))
			continue
		end
		if up and not s.up then
			s.up, s.v = true, 9
			table.insert(b.pops, (rig.world[s.i]).Position)
			local side = Hash.at(b.seed, s.i, 3) - 0.5
			b.cv += V(1.6 * (Hash.at(b.seed, s.i, 4) - 0.3), 2.4 * side, 3 * side)
			b.nv += V(-2.6, 3.4 * side, -4 * side)
			b.jv += 7
		end
		if s.up and (s.u < 0.999 or abs(s.v) > 0.01) then
			-- too far, and then back into where it's going to stay
			s.v += ((1 - s.u) * 520 - s.v * 21) * min(dt, 1 / 30)
			s.u += s.v * min(dt, 1 / 30)
			Rig.carry(rig, s.i, CFrame.new(s.away * (1 - s.u)))
		end
	end
end

local function pose(b: Beast.Body, dt: number, g: Beast.Goal, o: Beast.Pose)
	local m, s, t, legs, mode, seed, since = b.mark, b.speed, b.clock, b.legs, g.mode, b.seed, b.since
	local hard = g.stone or 0
	stone(b, dt, hard)
	local facing = CFrame.Angles(0, b.yaw, 0)
	local forward = facing.LookVector
	local calm = mode == "still"
	b.four, b.low = 1, 0

	-- Which of its three ways of going it's going
	local gait = m.gait or 1
	gait = if s > (if gait == 3 then 9.8 else 12) then 3 elseif s > (if gait >= 2 then 4.2 else 5.4) then 2 else 1
	m.gait = gait
	m.trot = clamp((m.trot or 0) + (if gait == 2 then dt / 0.24 else -dt / 0.24), 0, 1)
	m.run = clamp((m.run or 0) + (if gait == 3 then dt / 0.24 else -dt / 0.24), 0, 1)
	b.run = gait == 3
	local run = smooth(m.run)
	local trot = smooth(m.trot) * (1 - run)
	local walk = 1 - run - trot
	local go = clamp(s / 1.6, 0, 1)
	o.going, o.fore = s > 0.35, true
	o.rate = walk * (0.62 + 0.17 * s) + trot * (1.5 + 0.08 * s) + run * (2.1 + 0.045 * s)
	o.share = walk * (0.69 - 0.022 * s) + trot * (0.5 - 0.009 * s) + run * (0.36 - 0.0045 * s)
	local off = o.off
	if gait == 3 then
		off[1], off[2], off[3], off[4] = 0, 0.1, 0.52, 0.64
	elseif gait == 2 then
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.5, 0
	else
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.25, 0.75
	end
	o.high = walk * 0.24 + trot * 0.4 + run * 0.6
	o.foreHigh = walk * 0.3 + trot * 0.5 + run * 0.65
	o.peel = 0.5 + 0.015 * s
	o.slack, o.level, o.sink, o.limp = 0.32, 1, 0, false
	o.hang, o.gust = 1, -forward * clamp(s * 0.03, 0, 0.6)

	-- What it's looking at. With one eye: they're on the sides of its head
	local yaw, pitch, lie = 0, 0, 0
	local look = g.look
	if look then
		local d = look - b.eye
		yaw = round(atan2(-d.X, -d.Z) - b.yaw)
		pitch = clamp(atan2(-d.Y, max(0.8, (d * FLAT).Magnitude)), -0.6, 0.6)
		if calm and s < 1 then
			m.eye = if (m.eye or 0) == 0 then (if yaw > 0 then 1 else -1) elseif abs(yaw) > 0.4 then (if yaw > 0 then 1 else -1) else m.eye
			yaw -= 0.95 * m.eye
		else
			m.eye = 0
		end
		yaw = clamp(yaw, -1.5, 1.5)
	elseif calm then
		local slot = floor(t * 0.27 + seed)
		yaw = if Hash.at(seed, slot, 1) < 0.55 then (Hash.at(seed, slot, 2) - 0.5) * 1.7 else 0
		pitch = 0.12 * Hash.at(seed, slot, 3)
	end

	-- Standing about
	local sway = Hash.wander(t * 0.21, seed + 1) * (1 - go)
	local breath = sin(t * mix(2.4, 9, clamp(m.wind or 0, 0, 1)))
	m.wind = clamp((m.wind or 0) + (if s > 9 then dt / 4 else -dt / 8), 0, 1)
	local hips = V(0.05 * sway, 2.2 - 0.02 * abs(sway) - 0.05 * trot - 0.1 * run, 1.03)
	local pelvis = V(0, 0.03 * sway, 0.03 * sway)
	local chest = V(0.012 * breath, 0, -0.025 * sway)
	local neck = V(0.16 + 0.06 * Hash.wander(t * 0.17, seed + 3), 0, 0)
	local jaw, grind = 0.02, 0
	local quick, snap = 2.8, 2.2
	local ear, droop = 0.15, 0.1 -- how far back they are, and how far down
	local tail, wag = 0, 0
	local wide, long = 1, 0
	local want, how, crook, haste, shrug = o.want, o.how, o.crook, o.haste, o.shrug
	want[3], want[4], how[3], how[4] = nil, nil, nil, nil

	local chew = sin(TAU * 1.55 * t)
	if calm or mode == "graze" then
		-- it never stops chewing for long
		if Hash.at(seed, floor(t / 7), 4) < 0.65 or mode == "graze" then
			jaw, grind = 0.07 + 0.05 * chew, 0.15 * cos(TAU * 1.55 * t)
		end
		local slot = floor(t * 1.1)
		wag = if Hash.at(seed, slot, 11) < 0.22 then 0.55 * sin(TAU * 4.5 * t) * pulse((t * 1.1) % 1, 0.2, 0.6) else 0
	end
	-- on the move, its head goes forward, and the faster it's going the further
	neck += V(0.1 * walk * go + 0.2 * trot + 0.44 * run, 0, 0)
	pitch += -0.06 * trot - 0.26 * run
	ear += 0.3 * trot + 0.85 * run

	if mode == "graze" then
		-- not all of the time: every so often it has a look round
		local up = Hash.at(seed, floor(t / 4.5), 21) < 0.2
		if not up or since < 1.5 then
			local tug = pulse((t * 0.62 + seed * 0.37) % 1, 0.1, 0.16)
			local nose = Hash.wander(t * 0.35, seed + 6)
			hips += V(0, -0.1, 0)
			pelvis += V(0.09, 0, 0)
			chest += V(0.22, 0.05 * nose, 0)
			neck = V(2.02 - 0.1 * tug, 0.35 * nose, 0)
			pitch, yaw = 1.0 - 0.25 * tug + 0.06 * chew, 0.5 * nose
			lie = 0.18 * tug * (if Hash.at(seed, floor(t * 0.62 + seed * 0.37), 8) < 0.5 then -1 else 1)
			quick, snap = 1.5, 1.7
			ear = 0.35 + 0.25 * Hash.wander(t * 0.5, seed + 7)
			long = 0.34
		else
			neck -= V(0.2, 0, 0)
			ear = -0.4
		end
	elseif mode == "alert" then
		-- it's stopped chewing
		neck = V(-0.3, 0, 0)
		pitch -= 0.04
		ear, droop, snap, quick = -0.75, -0.18, 4, 3.2
		tail = -0.5
		local slot = floor(t / 1.4)
		if since > 0.5 and slot ~= (m.stamped or -1) and s < 0.3 then
			m.stamped = slot
			if Hash.at(seed, slot, 31) < 0.42 then
				Beast.stamp(b, if Hash.at(seed, slot, 32) < 0.5 then 3 else 4, 0.42, 0.24)
			end
		end
	elseif mode == "rear" then
		-- up on its hind legs, for what the rest of them can't reach
		local u = smooth(since / 0.75)
		local nose = Hash.wander(t * 0.5, seed + 6)
		hips = hips:Lerp(V(0.04 * sway, 2.08, 0.18), u)
		pelvis = V(-1.0 * u, 0, 0.03 * sway)
		chest = V(-1.14 * u, 0.05 * nose, 0.03 * sway)
		neck = V(mix(0.1, -0.72 + 0.12 * nose, u), 0.3 * nose, 0)
		pitch, yaw = mix(0, -0.62 + 0.2 * chew * 0.3, u), 0.4 * nose
		jaw, grind = 0.09 + 0.06 * chew, 0.15 * cos(TAU * 1.55 * t)
		quick, snap = 1.7, 1.9
		tail = -0.3
		for k = 3, 4 do
			local l = legs[k]
			local high = 3.3 + (if k == 3 then 0.32 else 0) + 0.05 * Hash.wander(t * 0.4, seed + k)
			want[k] = b.at + facing * V(l.s * 0.24, mix(1.2, high, smooth(since / 0.5)), -Goat.REACH)
			how[k] = facing * CFrame.Angles(1.15 * u, 0, 0)
			crook[k], haste[k] = 0.3, 3
		end
	elseif mode == "strike" then
		-- there's a good deal of bone in there, and it's behind all of it
		local hit = g.hit or 0.4
		local back, come, gone = smooth((0.62 - hit) / 0.34), smooth((0.12 - hit) / 0.13), smooth((-0.1 - hit) / 0.35)
		local w = come * (1 - gone)
		hips += V(0, -0.12 * back, 0.32 * back * (1 - come) - 0.6 * w)
		pelvis += V(-0.16 * back * (1 - come) + 0.12 * w, 0, 0)
		chest += V(-0.22 * back * (1 - come) + 0.3 * w, 0, 0)
		neck = V(mix(-0.25 * back, 0.62, w), 0, 0)
		pitch, yaw = mix(0.75 * back, 1.05, w), 0
		quick, snap, ear = mix(2.8, 6, come), mix(3, 7, come), 0.9
	elseif mode == "clutch" then
		-- something's got hold of it
		local u = smooth(since / 0.2)
		local a, c, e = Hash.wander(t * 3.1, seed + 1), Hash.wander(t * 4.3, seed + 2), Hash.wander(t * 5.7, seed + 3)
		hips = V(0.22 * a, 1.72 + 0.16 * c, 1.12 + 0.2 * e)
		pelvis = V(0.16 * c, 0.4 * a, 0.34 * e)
		chest = V(-0.12 + 0.2 * e, 0.22 * c, 0.26 * a)
		neck = V(-0.42 + 0.25 * a, 0.5 * c, 0.3 * e)
		pitch, yaw, lie = -0.75 + 0.3 * c, 0.5 * e, 0.4 * a
		jaw = 0.75 + 0.25 * c
		ear, droop, quick, snap = 1.2, 0.4, 4.2, 4.4
		tail, wag = 1.6 * u, 0
		o.going, o.rate, o.share, o.high, o.foreHigh = true, 3.1, 0.52, 0.42, 0.5
		wide = 1.35
	elseif mode == "loom" then
		-- it got away. It won't have made any difference
		local fit = 0.35 + 0.65 * smooth(Hash.wander(t * 0.55, seed + 5) * 0.9 + 0.4)
		local shake = (0.022 + 0.06 * hard) * fit
		local c = (t * (0.24 + 0.2 * hard) + seed * 0.13) % 1
		local heave = pulse(c, 0.09, 0.2) -- it's trying to bring something up
		local slot = floor(t * 2.3)
		local tic = if Hash.at(seed, slot, 5) < 0.2 + 0.35 * hard then exp(-((t * 2.3) % 1) * 7) * (if Hash.at(seed, slot, 6) < 0.5 then -1 else 1) else 0
		hips += V(shake * 1.3 * Hash.wander(t * 9, seed + 1), -0.1 - 0.42 * hard - 0.12 * heave, 0.05 * heave)
		pelvis += V(0.02 - 0.12 * hard, 0, shake * 2.2 * Hash.wander(t * 11, seed + 2) + 0.1 * tic)
		chest += V(0.1 + 0.24 * hard - 0.16 * heave + shake * Hash.wander(t * 12, seed + 3), 0.1 * tic, shake * 2.6 * Hash.wander(t * 10, seed + 4) - 0.16 * tic)
		neck = V(0.62 + 0.55 * hard - 0.75 * heave, 0.28 + 0.2 * tic, 0.12 * tic)
		pitch = 0.28 + 0.3 * hard - 0.5 * heave + shake * 2 * Hash.wander(t * 14, seed + 7)
		yaw = 0.45 * (1 - hard) + 0.5 * tic + 0.2 * Hash.wander(t * 0.6, seed + 8) -- it keeps going round to where it was bitten
		lie = 0.3 * hard + 0.45 * tic
		jaw = 0.12 + 0.2 * hard + 0.7 * heave + 0.12 * abs(tic)
		grind = 0.22 * hard * Hash.wander(t * 3, seed + 9)
		ear, droop = 0.5, 0.55 + 0.3 * hard
		tail = 1.9
		quick, snap = 3.4, 4
		wide, long = 1.35 + 0.35 * hard, 0.16
	elseif mode == "dead" or mode == "down" then
		local u = smooth(since / 0.2)
		hips += V(0.25 * u, -0.75 * u, 0)
		chest += V(0.1, 0, -0.2) * u
		neck += V(-0.3 * u, 0, 0)
		pitch, jaw, quick, snap = -0.5 * u, 0.7, 3.5, 3.5
		o.limp = since > 0.16
	end
	if g.jaw > 0.42 and (calm or mode == "graze" or mode == "alert") then
		-- it's got something to say
		local w = smooth((g.jaw - 0.42) / 0.3)
		neck = neck:Lerp(V(-0.22, neck.Y, 0), 0.8 * w)
		pitch = mix(pitch, -0.34, w)
		grind *= 1 - w
	end

	-- Into a turn, and into getting going
	local along = b.push:Dot(forward)
	local bank = clamp(b.yv * s * 0.012, -0.34, 0.34)
	pelvis += V(clamp(along * 0.004, -0.14, 0.14), 0, bank)
	chest += V(clamp(along * 0.005, -0.18, 0.18), clamp(b.yv * 0.09, -0.3, 0.3), bank)
	hips -= V(bank * 0.5, 0, 0)
	neck += V(pitch * 0.25, yaw * 0.52, -bank * 0.5)
	local head = V(pitch, yaw, lie)

	-- What goes with its stride, and has to be in time with it
	local q = b.phase - legs[1].off
	local mid = q - o.share / 2 -- 0 when its left hind foot's right under it
	local w1 = walk * go
	local bob = V(-0.05 * cos(TAU * mid), 0.022 * cos(2 * TAU * mid), 0) * w1
	local pelvis2 = V(0, -0.07 * cos(TAU * q), -0.05 * cos(TAU * mid)) * w1
	local chest2 = V(0.012 * cos(2 * TAU * mid), -0.05 * cos(TAU * (q - 0.25)), -0.045 * cos(TAU * (mid - 0.25))) * w1
	local neck2 = V(0.07 * cos(2 * TAU * (mid - 0.32)), 0, 0) * w1
	local head2 = V(-0.03 * cos(2 * TAU * (mid - 0.32)), 0, 0) * w1
	if trot > 0 then
		bob += V(0, -0.085 * cos(2 * TAU * mid), 0) * trot
		pelvis2 += V(0.02 * cos(2 * TAU * mid), -0.05 * cos(TAU * q), -0.03 * cos(TAU * mid)) * trot
		chest2 += V(-0.02 * cos(2 * TAU * mid), 0.04 * cos(TAU * q), 0.03 * cos(TAU * mid)) * trot
		neck2 += V(0.05 * cos(2 * TAU * (mid - 0.1)), 0, 0) * trot
	end
	if run > 0 then
		-- it shuts up and opens out, and there's a moment in the middle of each when there's none of it on the ground
		local h = b.phase - off[1]
		local gather = cos(TAU * (h + 0.05))
		local over = cos(TAU * (h - 0.715)) -- 1 when it's over its front feet
		bob += V(0, -0.1 * cos(2 * TAU * (h - 0.19)) + 0.11 * over, -0.12 * gather) * run
		pelvis2 += V(-0.27 * gather + 0.1 * over, 0.03 * sin(TAU * h), 0.03 * sin(TAU * h)) * run
		chest2 += V(0.2 * gather + 0.12 * over, -0.03 * sin(TAU * h), -0.03 * sin(TAU * h)) * run
		neck2 += V(-0.16 * over + 0.08 * gather, 0, 0) * run
		head2 += V(0.07 * over, 0, 0) * run
		jaw = max(jaw, 0.22 * run * (0.6 + 0.4 * gather))
	end

	-- Where its feet would be, if it stopped
	local stand = o.stand
	for k = 1, 2 do
		local l = legs[k]
		stand[k] = V(l.s * 0.3 * wide + 0.03 * sway, 0, (if mode == "rear" then 0.42 else 0.96) + (if s < 0.4 then 0.09 * l.s else 0))
		o.drag[k] = 0
	end
	for k = 3, 4 do
		local l = legs[k]
		stand[k] = V(l.s * 0.29 * wide, 0, -0.85 - (if s < 0.4 then (0.06 + long) * l.s else 0))
		-- its shoulders go with them, or it wouldn't have the reach
		local d = (l.at - (b.at + facing * stand[k])):Dot(forward)
		if want[k] then
			shrug[k] = V(0.5 * smooth(since / 0.5), 0, 0)
		else
			shrug[k] = shrug[k]:Lerp(V(clamp(d * 0.3, -0.3, 0.32), 0, 0), min(1, dt * 22))
		end
	end

	-- Its ears, which are never both doing the same thing, and its tail
	local keep = b.keep :: Keep
	for n, e in keep.ears do
		local slot = floor(t * 1.9 + n * 0.5)
		local flick = if Hash.at(seed, slot, 40 + n) < (if calm or mode == "graze" then 0.2 else 0.08) then sin(TAU * 2.5 * ((t * 1.9 + n * 0.5) % 1)) * exp(-3 * ((t * 1.9 + n * 0.5) % 1)) else 0
		local back = ear + 0.7 * flick + 0.12 * Hash.wander(t * 0.4, seed + 50 + n)
		local down = droop + 0.35 * abs(flick) + 0.25 * run * sin(TAU * (b.phase * 1 + n * 0.1))
		local key = if n == 1 then "back1" else "back2"
		m[key] = (m[key] or back) + (back - (m[key] or back)) * min(1, dt * 16)
		local round_ = CFrame.Angles(0, -e.s * m[key], 0) * CFrame.Angles(0, 0, -e.s * down)
		o.extra[if n == 1 then "EarL" else "EarR"] = e.rest:Inverse() * round_ * e.rest
	end
	m.tail = (m.tail or 0) + (tail - (m.tail or 0)) * min(1, dt * 6)
	o.extra.Tail = keep.tail.rest:Inverse() * CFrame.Angles(m.tail + 0.1 * sin(TAU * 2 * b.phase) * run, 0, wag) * keep.tail.rest

	o.hips, o.pelvis, o.chest, o.neck, o.head = hips, pelvis, chest, neck, head
	o.bob, o.pelvis2, o.chest2, o.neck2, o.head2 = bob, pelvis2, chest2, neck2, head2
	o.quick, o.snap = quick, snap
	o.jaw, o.grind = max(jaw, g.jaw * 0.7), grind
	if m.begun == nil then
		m.begun = 1
		b.hip, b.p, b.c, b.n, b.h = hips, pelvis, chest, neck, head
	end
end

-- On the ground, and it isn't over
local JERKS = { "Chest", "Pelvis", "Head", "CalfL", "CalfR", "LoArmL", "LoArmR", "Neck" }
local function still(b: Beast.Body, dt: number, g: Beast.Goal, o: Beast.Pose)
	local much, m, heap = g.stone or 0, b.mark, b.heap
	stone(b, dt, much)
	o.grind = 0
	if heap and much > 0.97 and g.mode == "down" then
		-- all the stone there's going to be, and something in there with it. It comes in fits, and each is worse than the last
		m.fit = (m.fit or 0) + dt
		m.jerk = (m.jerk or 0.25) - dt
		if m.jerk <= 0 then
			local n = floor(m.fit * 100)
			local worse = clamp(m.fit / 3.2, 0, 1)
			local gap = if sin(m.fit * 4.2) > 0.75 - worse then 0.05 else 0.3
			m.jerk = gap * (0.6 + 0.8 * Hash.at(b.seed, n, 1))
			local i = b.rig.index[JERKS[1 + floor(Hash.at(b.seed, n, 2) * #JERKS)]]
			Heap.push(heap, i, V((Hash.at(b.seed, n, 3) - 0.5) * 9, 2.5 + (3 + 4 * worse) * Hash.at(b.seed, n, 4), (Hash.at(b.seed, n, 5) - 0.5) * 9) * (0.5 + 0.7 * worse))
		end
	end
end

Goat.plan = {
	name = "goat", hands = false, turn = 7, knuckle = 0, pose = pose, still = still,
	slack = 0.3, topple = 0, span = 1.81, small = 0.42,
	ends = {
		back = V(0, 0.55, 0.38), breast = V(0, 0.75, -0.8), left = V(-0.28, -0.05, 0.5), right = V(0.28, -0.05, 0.5), chin = V(0, 0.7, -0.14), tip = 0.6, jaw = 0.5,
		-- hip, small of the back, shoulder, back, breast, neck, skull, horns, knee, hock, hoof, elbow, wrist, fetlock, chin
		thick = { 0.22, 0.36, 0.22, 0.08, 0.16, 0.2, 0.2, 0.05, 0.14, 0.09, 0.1, 0.14, 0.09, 0.08, 0.08 },
	},
} :: Beast.Plan

return Goat
