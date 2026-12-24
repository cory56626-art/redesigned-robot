--!strict
--!optimize 2
-- How the Wendigo holds itself. It walks on two feet, because there's nobody to mind how tall it is, and it gets down on
-- four to run, or to come indoors. What its feet and its hands do about that is Beast's business.
--   Every number that's an angle is in radians and is how far it's turned from how it was made, which is standing, a bit
-- stooped, with its arms hanging.
local Beast = require(script.Parent.Beast)
local Hash = require(script.Parent.Hash)

local Wendigo = {}

Wendigo.TALL = 14.1 -- studs, to the tips of its horns
Wendigo.FITS = 13 -- it'll stand up in anything higher than this

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local V = Vector3.new
local TAU = 2 * math.pi
local sin, cos, atan2, exp, clamp, min, max, abs = math.sin, math.cos, math.atan2, math.exp, math.clamp, math.min, math.max, math.abs
local smooth, round, palm = Beast.smooth, Beast.round, Beast.palm

local function mix(a: number, b: number, w: number): number
	return a + (b - a) * w
end

local function pose(b: Beast.Body, dt: number, g: Beast.Goal, o: Beast.Pose)
	local m, s, t, legs, mode, seed = b.mark, b.speed, b.clock, b.legs, g.mode, b.seed
	local facing = CFrame.Angles(0, b.yaw, 0)
	local forward = facing.LookVector
	local room = g.room or 99
	local cramped = room < Wendigo.FITS
	local lame = max(legs[1].bad, legs[2].bad)

	-- On two, or on four
	local since = b.since
	local floored = mode == "down" or g.floored == true or (mode == "dead" and m.floored == 1)
	m.floored = if floored then 1 else 0
	local first = mode == "born" and since <= dt * 1.01
	local down = cramped or floored
	if mode == "born" or mode == "rise" then
		down = down or since < (if mode == "born" then 2.75 else 0.7) -- its legs under it first, and then up
	elseif mode == "dead" then
		down = m.down == 1
	elseif not down and mode ~= "rear" and mode ~= "strike" and mode ~= "bash" then
		down = s > (if m.down == 1 then 9.4 else 12)
	end
	m.down = if down then 1 else 0
	b.four = if first then 1 else clamp(b.four + (if down then dt / 0.42 else -dt / (if mode == "rise" then 0.9 else 0.6)), 0, 1)
	b.low += ((if cramped then clamp((11.4 - room) / 2.6, 0, 1) else 0) - b.low) * min(1, dt * 7)
	local four, low = smooth(b.four), b.low
	local two = 1 - four
	b.run = down and not cramped and s > (if b.run then 8 else 10)
	m.lope = clamp((m.lope or 0) + (if b.run then dt / 0.3 else -dt / 0.3), 0, 1) -- (how much it's running and not creeping)
	local lope = smooth(m.lope) * four
	local creep = four - lope

	-- Its stride
	o.going = s > 0.8
	o.fore = b.four > 0.62
	local go = clamp(s / 3.5, 0, 1)
	local flat = max(0, s - 20) -- (past that its legs are as long as they're going to be. It's got to get them round quicker)
	o.rate = two * (0.4 + 0.048 * s) + creep * (0.44 + 0.085 * s) + lope * (0.98 + 0.021 * s + 0.016 * flat)
	o.share = two * (0.67 - 0.0145 * s) + creep * (0.69 - 0.012 * s) + lope * (0.385 - 0.0042 * s - 0.0024 * flat)
	local off = o.off
	if b.run then
		off[1], off[2], off[3], off[4] = 0, 0.11, 0.5, 0.6
	else
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.25, 0.75
	end
	o.high = two * (0.7 + 0.045 * s) + creep * 0.7 + lope * 1.15
	o.foreHigh = creep * 0.8 + lope * 0.95 + two * 0.7
	o.step = if b.run and room > 40 then 3.4 else 2.4 -- (over the top of the low things, when it's running, and there's nothing over its head)
	o.peel = 0.5 + 0.02 * min(s, 20)
	o.slack = mix(0.75, 0.95, four)

	-- Where it wants to be looking
	local look = g.look
	local yaw, pitch = 0, 0.1
	if look then
		local d = look - b.eye
		yaw = clamp(round(atan2(-d.X, -d.Z) - b.yaw), -1.3, 1.3)
		pitch = clamp(atan2(-d.Y, max(0.8, (d * FLAT).Magnitude)), -0.55, 1.15)
	end
	-- a tic. They come when they come
	local slot = math.floor(t * 1.7)
	local tic = if Hash.at(seed, slot, 5) < 0.16 then exp(-((t * 1.7) % 1) * 9) * (if Hash.at(seed, slot, 6) < 0.5 then -1 else 1) else 0
	local breath = sin(t * mix(1.5, 5.2, clamp(m.wind or 0, 0, 1)))
	m.wind = clamp((m.wind or 0) + (if s > 10 then dt / 5 else -dt / 9), 0, 1)

	-- What it does with its back. Standing first
	local hips = V(0, 7.15 - 0.022 * s - 0.5 * lame, 0.75 - 0.05 * min(s, 8))
	local pelvis = V(0.03 + 0.022 * s, 0, 0)
	local chest = V(0.04 + 0.03 * s, 0, 0)
	local neck: Vector3 = V(0.06, 0, 0)
	local lie = 0 -- how far its head's on one side
	local jaw = 0.12 + 0.05 * breath
	local quick, snap = 1.7, 2.2
	local arms = 0.16 -- how curled its fingers are
	o.hang, o.gust = 1, Vector3.zero
	local want, how, crook, haste, shut, wide, shrug = o.want, o.how, o.crook, o.haste, o.shut, o.wide, o.shrug

	-- (all of it's worked out from its feet up, so it's its own weight it's shifting)
	local sway = Hash.wander(t * 0.23, seed + 1) * two * (1 - go)
	hips += V(0.42 * sway, -0.12 * abs(sway), 0.1 * Hash.wander(t * 0.3, seed + 2) * two)
	pelvis += V(0, 0.08 * sway, -0.05 * sway)
	chest += V(0.02 * breath + 0.03 * Hash.wander(t * 0.31, seed + 3), 0.1 * Hash.wander(t * 0.19, seed + 4) * two, 0.05 * sway)

	if mode == "stalk" then
		-- low, and nothing moving that doesn't have to
		hips += V(0, -0.75, 0.25) * two
		pelvis += V(0.16, 0, 0) * two
		chest += V(0.42, 0, 0) * two
		neck += V(-0.18, 0, 0) * two
		jaw = 0.05
	elseif mode == "listen" then
		-- it stops, all of it, and its head goes over on one side. Then the other
		local side = if Hash.at(seed, math.floor(since / 1.9), 8) < 0.5 then -1 else 1
		lie = side * 0.62 * smooth((since % 1.9) / 0.3)
		hips += V(0, 0.12, 0) * two
		chest += V(-0.1, 0, 0) * two
		yaw += 0.12 * side
		jaw, snap = 0.02, 3.4
	elseif mode == "rear" then
		-- all of it, and as loud as it goes
		local u = smooth(b.since / 0.55)
		local shake = Hash.wander(t * 9, seed) * 0.05 * u
		hips = V(0, 7.45, 0.55)
		pelvis = V(-0.12, 0, 0)
		chest = V(mix(0.35, -0.42, u) + shake, shake, 0)
		neck = V(mix(0.4, -0.5, u), 0, shake)
		pitch, yaw = mix(0.7, -0.62, u) + shake, yaw * 0.4
		jaw, quick, snap = 0.95 * u + 0.05 * sin(t * 31) * u, 2.1, 3
		o.gust = forward * 0.25 * u
	elseif mode == "dead" then
		-- its legs go, and the rest of it hasn't been told yet
		local u = smooth(since / 0.4)
		local side = if Hash.at(seed, 77) < 0.5 then -1 else 1
		hips += V(0.5 * side, -1.3 * smooth(since / 0.8), 0.4) * u
		pelvis += V(-0.16, 0, -0.1 * side) * u
		chest += V(-0.4, 0.3 * side, -0.2 * side) * u
		neck += V(-0.45, 0, -0.2 * side) * u
		pitch, yaw = mix(pitch, -0.7, u), yaw * (1 - u)
		jaw, quick, snap, arms = 0.95, 2.8, 3.2, 0.4
	end

	-- On all fours
	if four > 0 then
		local h, p, c, n = V(0, 5.75, 2.05), V(0.98, 0, 0), V(1.0, 0, 0), V(-0.3, 0, 0)
		if creep > 0 then
			local w = creep / max(four, 1e-3)
			h = h:Lerp(V(0, 5.3, 1.95), w * 0.6)
			c = c:Lerp(V(1.06, 0, 0), w)
		end
		if low > 0 then
			-- under a door, spines and all
			h = h:Lerp(V(0, 4.0, 1.9), low)
			p = p:Lerp(V(1.14, 0, 0), low)
			c = c:Lerp(V(1.4, 0, 0), low)
			n = n:Lerp(V(0.1, 0, 0), low)
		end
		if mode == "stalk" or mode == "strike" then
			h += V(0, -0.35, 0)
		elseif mode == "dead" and not floored then
			local u = smooth(since / 0.4)
			h, p, c, n = h + V(0, -1.6, -0.5) * u, p + V(-0.1, 0, 0) * u, c + V(0.2, 0.2, 0.2) * u, n + V(0.3, 0, 0) * u
			pitch, jaw = mix(pitch, 0.9, u), 0.9
		end
		if floored or mode == "born" then
			-- off its legs. It's still got the rest of it
			local heave = sin(t * 2.6)
			local w = if mode == "born" then 1 - smooth((since - 2.15) / 0.5) else 1
			h = h:Lerp(V(0, 2.55 + 0.08 * heave, 2.3), w)
			p = p:Lerp(V(0.72, 0, 0), w)
			c = c:Lerp(V(0.86 + 0.05 * heave, 0.06 * Hash.wander(t * 0.7, seed), 0), w)
			n = n:Lerp(V(0.18, 0, 0), w)
			if look and floored then
				-- up it looks, at whoever that was
				local d = look - b.eye
				pitch = mix(pitch, clamp(atan2(-d.Y, max(1.2, (d * FLAT).Magnitude)), -0.85, 0.6), w)
				n += V(-0.22, 0, 0) * w
			else
				pitch += 0.25 * w
			end
			jaw = mix(jaw, 0.35 + 0.2 * heave, w)
			if floored then
				o.rate, quick = 0.55 + 0.1 * s, 1.5
				-- it hauls itself along, first by the one arm and then by the other
				local pull = sin(TAU * (b.phase - legs[3].off)) * go
				c += V(0, 0.16 * pull, 0.1 * pull)
				p += V(0, -0.1 * pull, 0)
			end
		end
		hips, pelvis, chest, neck = hips:Lerp(h, four), pelvis:Lerp(p, four), chest:Lerp(c, four), (neck:Lerp(n :: Vector3, four) :: Vector3)
		quick = mix(quick, 2.2, four)
		snap = mix(snap, 3.2, four)
	end
	local tight = clamp(g.tight or 0, 0, 1)
	m.tight = (m.tight or 0) + (tight - (m.tight or 0)) * min(1, dt * 6)
	tight = m.tight
	o.prop = V(mix(mix(0.62, 0.3, low), 0.02, tight), mix(0.3, 0.45, low), 0.75)

	-- Coming up out of what it was
	o.sink = 0
	if mode == "born" then
		o.sink = 7.4 * (1 - smooth((since - 0.85) / 1.5))
		o.prop = V(0.9, 0.7, 0.3)
		local up = smooth((since - 1.0) / 1.1)
		chest += V(mix(0.5, 0, up) + 0.1 * sin(TAU * since * 1.1) * up, 0, 0.12 * sin(TAU * since * 1.4) * up)
		neck += V(mix(0.6, -0.35 * (1 - smooth((since - 2.4) / 0.5)), up), 0, 0)
		pitch = mix(1.1, mix(-0.5, pitch, smooth((since - 2.7) / 0.5)), up)
		-- the last of the goat comes off it
		local shake = smooth((since - 1.95) / 0.12) * (1 - smooth((since - 2.75) / 0.3))
		yaw = yaw * up + 0.55 * shake * sin(TAU * since * 3.1)
		lie = 0.4 * shake * sin(TAU * since * 3.1 + 0.9)
		jaw, quick, snap = 0.15 + 0.6 * smooth((since - 1.5) / 0.3), 3, 4.6
	end

	-- Lean: into a turn, and into getting going
	local along = b.push:Dot(forward)
	local bank = clamp(b.yv * s * 0.011, -0.3, 0.3)
	pelvis += V(clamp(along * 0.006, -0.2, 0.2), 0, bank)
	chest += V(clamp(along * 0.009, -0.3, 0.3), clamp(b.yv * 0.13, -0.3, 0.3), bank * 1.15)
	hips += V(-bank * 1.6 * two, 0, 0)
	neck += V(pitch * 0.3, yaw * 0.45, 0)
	local head = V(pitch, yaw, lie)
	head += V(0.1 * tic, 0.22 * tic, 0.3 * tic)

	-- What goes with its stride, and has to be in time with it
	local share = o.share
	local q = b.phase - legs[1].off
	local mid = q - share / 2 -- 0 when its left foot's right under it
	local w2, w4, wr = two * go, creep * go, lope
	local dip = 0.09 + 0.013 * s
	local bob = V(-0.34 * cos(TAU * mid), dip * cos(2 * TAU * mid), 0) * w2
	local pelvis2 = V(0.03 * cos(2 * TAU * q), -0.16 * cos(TAU * q), -0.07 * cos(TAU * mid)) * w2
	local chest2 = V(0.04 * cos(2 * TAU * mid + 0.7), 0.17 * cos(TAU * q - 0.35), 0.05 * cos(TAU * mid)) * w2
	local head2 = V(-0.03 * cos(2 * TAU * mid), 0, 0) * w2
	if w4 > 0 then
		-- creeping: its hips go one way and its shoulders go the other
		bob += V(-0.2 * (1 - tight) * cos(TAU * mid), 0.07 * cos(2 * TAU * mid), 0) * w4
		pelvis2 += V(0, -0.13 * cos(TAU * q), -0.09 * cos(TAU * mid)) * w4
		chest2 += V(0.02 * cos(2 * TAU * (mid - 0.25)), -0.12 * cos(TAU * (q - 0.25)), -0.09 * cos(TAU * (mid - 0.25))) * w4
	end
	if wr > 0 then
		-- running: it shuts up and opens out like a knife
		local h = b.phase - off[1]
		local hind = h - 0.055 - share / 2 -- 0 when it's over its back feet
		local gather = cos(TAU * (h + 0.04))
		local over = cos(TAU * (hind - 0.5)) -- and over its hands
		bob += V(0, -0.2 * cos(2 * TAU * hind) + 0.24 * over, -0.42 * gather) * wr
		pelvis2 += V(-0.3 * gather + 0.12 * over, 0.05 * sin(TAU * h), 0.05 * sin(TAU * h)) * wr
		chest2 += V(0.21 * gather + 0.13 * over, -0.05 * sin(TAU * h), -0.06 * sin(TAU * h)) * wr
		neck += V(-0.12 * over, 0, 0) * wr
		head2 += V(0.05 * over, 0, 0) * wr
		jaw += (0.25 + 0.12 * gather) * wr
	end
	-- a leg that won't hold it: down on that side while it's on it, and quickly off
	if lame > 0.05 then
		local l = if legs[1].bad > legs[2].bad then legs[1] else legs[2]
		bob += V(0, -0.55, 0) * (l.load * lame * go)
		pelvis2 += V(0, 0, -l.s * 0.16) * (l.load * lame)
		chest2 += V(0.12, 0, -l.s * 0.14) * (l.load * lame * go)
	end

	-- Where its feet would be, if it stopped
	local apart = mix(mix(0.68, 0.86, four), 0.55, tight)
	local stand = o.stand
	for k = 1, 2 do
		local l = legs[k]
		stand[k] = V(l.s * apart + 0.2 * sway, 0, mix(hips.Z - 0.95 + 0.05 * min(s, 8), 1.35 - 0.05 * flat, four) + (if floored then 0.9 * l.s else 0))
		if s < 0.8 then
			stand[k] += V(0, 0, 0.28 * l.s * two) -- (one a bit behind the other)
		end
		o.drag[k] = 0
	end
	for k = 3, 4 do
		local l = legs[k]
		stand[k] = V(l.s * mix(mix(1.02, 0.8, low), 0.5, tight), 0, -3.05 + (if s < 0.8 then 0.3 * l.s else 0))
	end
	if floored then
		-- the one that's worst off comes along behind, and it shoves with the other
		local k = if legs[1].bad > legs[2].bad or (legs[1].bad == legs[2].bad and Hash.at(seed, 12) < 0.5) then 1 else 2
		o.drag[k] = if mode == "down" then smooth(since / 0.3) else 1
		stand[k] = V(legs[k].s * 0.8, 0, 2.3 + 5.6)
		stand[3 - k] = V(legs[3 - k].s * 2.05, 0, 2.3)
		if legs[3 - k].bad > 0.95 then
			o.drag[3 - k], stand[3 - k] = o.drag[k], V(legs[3 - k].s * 1.1, 0, 2.3 + 5.0)
		end
		for j = 3, 4 do
			stand[j] = V(legs[j].s * 1.45, 0, -3.6 + 0.35 * legs[j].s)
		end
		o.prop = V(0.9, 0.5, 0.4)
	elseif mode == "born" then
		stand[3], stand[4] = V(-2.1, 0, -2.5), V(2.0, 0, -3.3)
	end

	-- What its arms are up to
	local world = b.rig.world
	for k = 3, 4 do
		local l = legs[k]
		local from = world[l.root].Position + b.v * dt
		local other = legs[if l.s < 0 then 2 else 1]
		if o.fore then
			want[k], how[k] = nil, nil
			local up = 0.22 * l.load * (1 - wr * 0.5)
			shrug[k] = V(0, 0, -up)
		else
			-- hanging, and going with whatever the leg on the other side does
			local swing = cos(TAU * (b.phase - other.off + 0.04)) * clamp(s * 0.05, 0, 0.42) * two
			local bend = 0.1 + 0.16 * four
			local a = swing + 0.1
			want[k] = from + facing * V(l.s * (0.42 + 0.1 * Hash.wander(t * 0.4, seed + k)), -6.25 * cos(a) + bend, -6.25 * sin(a) - four * 2.2)
			how[k] = facing * palm(V(0, -0.95, -0.28 - swing * 0.5), V(-l.s * 0.75, -0.1, 0.62))
			crook[k] = 0.25
			haste[k] = mix(1.55, 3.4, four)
			shut[k], wide[k] = arms + 0.12 * Hash.wander(t * 0.5, seed + 9 * k), 0.12
			shrug[k] = V(0, 0, -0.03 * breath)
			if mode == "stalk" then
				-- held up in front of it, ready
				want[k] = from + facing * V(l.s * 0.75, -4.7 + 0.5 * swing, -2.6 - 1.3 * swing)
				how[k] = facing * palm(V(-l.s * 0.1, -0.62, -0.75), V(-l.s * 0.35, -0.7, 0.55))
				shut[k], wide[k], crook[k] = 0.3, 0.3, 0.5
			elseif mode == "rear" then
				local u = smooth(b.since / 0.6)
				want[k] = from + facing * V(l.s * mix(1, 4.3, u), mix(-5, -2.6, u), mix(-1.5, 1.1, u))
				how[k] = facing * palm(V(l.s * 0.75, -0.45, -0.2), V(0, -0.45, -1))
				shut[k], wide[k], haste[k], crook[k] = -0.1, 0.42, 2.4, 0.5
				shrug[k] = V(0, 0, -0.25 * u)
			end
		end
	end

	if mode == "born" and since < 1.1 then
		-- one hand, as far up as it goes. Then down with it, and the other one after
		local up = smooth(since / 0.3)
		for k = 3, 4 do
			local l = legs[k]
			local late = if k == 4 then 0 else 0.62
			if since < late + 0.5 then
				local u = if k == 4 then up else smooth((since - late) / 0.25)
				want[k] = b.at + facing * V(l.s * mix(0.5, 1.3, u), mix(-4, 5.6 - (if k == 3 then 1.6 else 0), u) + 0.25 * sin(t * 23) * u, -0.9)
				how[k] = facing * palm(V(l.s * 0.18, 1, -0.12 - 0.5 * u), V(0, 0.25, -1))
				haste[k], shut[k], wide[k], crook[k] = 4.6, mix(0.9, -0.15, smooth((since - late - 0.12) / 0.2)), 0.45, 0.3
				if first then
					l.free, l.hand, l.hv, l.idle, l.down = 1, V(0, -6, 0), V(0, 0, 0), true, false
					l.turn = how[k] :: CFrame
				end
			else
				want[k], how[k] = nil, nil
			end
		end
	end

	-- Hitting things
	if mode == "strike" or mode == "bash" then
		local hit = g.hit or 0.4
		if hit > (m.hit or 9) + 0.12 then
			m.side = -(m.side or 1) -- the other one this time
		end
		m.hit = hit
		local side = g.side or m.side or 1
		local k = if side < 0 then 3 else 4
		local l = legs[k]
		local from = world[l.root].Position + b.v * dt
		local at = look or (b.at + forward * 5 + UP * 4)
		local back = smooth((0.62 - hit) / 0.3) -- going back
		local come = smooth((0.13 - hit) / 0.17) -- coming down
		local gone = smooth((-0.12 - hit) / 0.42) -- and it's over
		local cock, through
		if o.fore or cramped then
			-- it hasn't the height, so it comes round from the side, along the floor
			cock = from + facing * V(side * 3.1, 0.5 - 0.6 * low, 1.6)
			through = V(at.X, b.at.Y + 1.6, at.Z) + facing * V(-side * 1.7, 0, 0.9)
			chest += V(-0.12 * back + 0.2 * come * (1 - gone), side * (-0.42 * back + 0.8 * come) * (1 - gone), -side * 0.14 * back * (1 - come))
			hips += V(0, -0.3, -0.7 * come * (1 - gone))
		else
			cock = from + facing * V(side * 1.7, 4.4, 1.9)
			through = at + facing * V(-side * 2.2, -3.2, 1.4)
			chest += V(-0.2 * back + (if mode == "bash" then 0.62 else 0.95) * come * (1 - gone * 0.7), side * (-0.5 * back + 0.95 * come) * (1 - gone), side * 0.12 * back * (1 - come))
			pelvis += V(0.3 * come * (1 - gone), side * (-0.15 * back + 0.35 * come) * (1 - gone), 0)
			hips += V(0, 0.15 * back - 1.15 * come * (1 - gone * 0.6), -0.9 * come * (1 - gone))
			-- the other one's out in front, keeping its balance or keeping hold of you
			local n = 7 - k
			local r = legs[n]
			local that = world[r.root].Position + b.v * dt
			want[n] = that + facing * V(r.s * 1.5, -3.3, -3.4 * back + 2.6 * come)
			how[n] = facing * palm(V(0, -0.35, -0.9), V(-r.s * 0.4, -0.8, 0))
			haste[n], shut[n], wide[n] = 2.6, 0.05, 0.34
		end
		quick, snap = mix(2.6, 4.6, come * (1 - gone)), 4
		local mark = at - (at - from).Unit * 2.1
		local goal = cock:Lerp(mark, come):Lerp(through, smooth((0.02 - hit) / 0.2))
		if gone > 0.95 and o.fore then
			want[k], how[k] = nil, nil -- and that hand goes back on the floor
		else
			want[k] = goal
			how[k] = facing * palm(V(side * 0.35, 0.75, 0.35):Lerp(V(-side * 0.25, -0.62, -0.85), come), V(-side * 0.3, 0.1, -1):Lerp(V(-side * 0.55, -0.72, 0.35), come))
			crook[k] = mix(0.35, 0.7, back)
			haste[k] = mix(3, 9, come * (1 - gone))
			shut[k], wide[k] = mix(0.35, -0.12, back) + 0.5 * smooth((-0.03 - hit) / 0.12), 0.4
			shrug[k] = V(0, 0, -0.35 * back * (1 - come))
		end
		jaw = 0.25 + 0.6 * back * (1 - gone)
	end

	o.hips, o.pelvis, o.chest, o.neck, o.head = hips, pelvis, chest, neck, head
	o.bob, o.pelvis2, o.chest2, o.neck2, o.head2 = bob, pelvis2, chest2, Vector3.zero, head2
	o.quick, o.snap = quick, snap
	o.jaw = max(jaw, g.jaw)
	o.limp = mode == "dead" and since > (if floored then 0.12 elseif down then 0.3 else 1.6)
	o.level = mix(0.15, 0.85, four)
	if first then
		b.hip, b.p, b.c, b.n, b.h = hips, pelvis, chest, neck, head
	end
end

Wendigo.plan = {
	name = "wendigo", hands = true, turn = 5.5, knuckle = 0.98, pose = pose,
	slack = 0.55, topple = 7,
	ends = {
		back = V(0, 2.6, 2.3), breast = V(0, 1.1, -0.75), left = V(-1, 0.2, 0.2), right = V(1, 0.2, 0.2), chin = V(0, -0.5, -1.1), tip = 2, jaw = 2.1,
		thick = { 0.5, 0.5, 0.45, 0.15, 0.12, 0.45, 0.6, 0.28, 0.35, 0.2, 0.24, 0.24, 0.18, 0.1, 0.3 },
	},
} :: Beast.Plan

return Wendigo
