--!strict
--!optimize 2
-- How the Bellwether holds itself. It's a church bell that's got up, on four legs like something off a beach, and whatever's
-- left of who used to ring it is hung up inside, by the heels, with his head for a clapper. It goes at one pace, and everything
-- behind it goes at that too. What its feet do about it is Beast's business; when it rings, and who hears, is Toll's and
-- Bellwethers'.
--   Every number that's an angle is in radians and is how far it's turned from how it was made, which is standing.
local Beast = require(script.Parent.Beast)
local Hash = require(script.Parent.Hash)

local Bellwether = {}

Bellwether.UP = 1.05 -- how long it's up on its back legs, before it all comes down
Bellwether.LIP = 2.28 -- how far it is from the middle of the bell to the edge of it

local V = Vector3.new
local TAU = 2 * math.pi
local sin, cos, exp, clamp, max, abs = math.sin, math.cos, math.exp, math.clamp, math.max, math.abs
local smooth, palm = Beast.smooth, Beast.palm

local function mix(a: number, b: number, w: number): number
	return a + (b - a) * w
end

-- modes: "still"; "listen", it's stopped, and it's waiting to feel something; "ring", as hard as it can go; "rear", it's on its
-- way up, and then it's on its way down on top of you; "stuck", that's what comes of that; "broken", there's no bell; "dead"
local function pose(b: Beast.Body, dt: number, g: Beast.Goal, o: Beast.Pose)
	local s, t, legs, mode, seed = b.speed, b.clock, b.legs, g.mode, b.seed
	local facing = CFrame.Angles(0, b.yaw, 0)
	local since = b.since
	local broken = mode == "broken"
	local swing = broken and g.hit ~= nil and (g.hit :: number) > -0.9 and (g.hit :: number) < 0.9
	local good = if seed % 2 < 1 then 1 else -1 -- (it's always the same hand)
	local lame = max(legs[1].bad, legs[2].bad)
	local breath = sin(t * 1.15)
	b.four, b.run = 1, false

	-- Its stride. Two feet at a time, corner to corner, on the beat: that's what the rest of them are walking to
	o.going = s > 0.5
	o.fore = true
	o.planted = false
	o.share = 0.66
	local off = o.off
	off[1], off[2], off[3], off[4] = 0, 0.5, 0.54, 0.04
	local beat = g.beat
	if beat then
		local out = (beat * 0.5 - b.phase + 0.5) % 1 - 0.5
		o.rate = 0.5 / 0.72 + clamp(out * 2.2, -0.35, 0.5)
	else
		o.rate = 0.4 + 0.055 * s
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.27, 0.77
	end
	local go = clamp(s / 2.4, 0, 1)
	o.high, o.foreHigh = 0.62 + 0.04 * s, 0.72 + 0.04 * s
	o.peel, o.step, o.slack = 0.32, 2.4, 0.85
	o.level = 0.7
	o.limp = false

	-- Where it all is
	local hips = V(0, 3.62 + 0.03 * breath - 0.35 * lame, 1.05)
	local pelvis, chest, neck, head = V(0, 0, 0), V(0.012 * breath, 0, 0), V(0, 0, 0), V(0, 0, 0)
	local quick, snap, jaw = 1.7, 1.5, 0.1 + 0.05 * breath
	local rock, tongue = g.rock or 0, g.tongue or 0
	local sway = Hash.wander(t * 0.21, seed + 1) * (1 - go)
	hips += V(0.16 * sway, -0.05 * abs(sway), 0)
	pelvis += V(0, 0.03 * sway, -0.02 * sway)
	-- him, in there. He's only hanging; it's got his head going round, though, as if there was something to see
	head += V(0.05 * sin(t * 0.7), 0.5 * Hash.wander(t * 0.17, seed + 3), 0)

	if mode == "listen" then
		-- as still as it gets, with one side of it down nearer the ground
		local side = if Hash.at(seed, math.floor(t / 3.1), 8) < 0.5 then -1 else 1
		local u = smooth((t % 3.1) / 0.7)
		hips += V(0.28 * side * u, -0.32, -0.1)
		pelvis += V(0.05, 0.05 * side * u, 0.07 * side * u)
		chest += V(0.10, 0.12 * side * u, 0.05 * side * u)
		head += V(-0.15, 0.8 * side * u, 0)
		jaw = 0.02
	elseif mode == "ring" then
		-- it gets its feet apart and goes over from one side to the other, further than you'd think it could and stay up
		hips += V(-rock * 1.5, -0.22 - 0.5 * abs(rock), 0)
		jaw, quick = 0.7, 3.4
	elseif mode == "rear" then
		-- up: all of it, and as high as its back legs'll hold it. Then there's nothing holding it
		local hit = g.hit or 0
		local up = smooth((Bellwether.UP - hit) / (Bellwether.UP * 0.62))
		local come = smooth((0.17 - hit) / 0.17)
		local shake = 0.03 * sin(t * 34) * up * (1 - come)
		hips = V(shake, mix(3.62, 4.05, up), mix(1.05, 0.55, up)):Lerp(V(0, 2.55, 1.0), come)
		pelvis = V(mix(0, -0.62, up), 0, shake):Lerp(V(0.40, 0, 0), come)
		chest = V(mix(0, -0.74, up), 0, shake):Lerp(V(0.66, 0, 0), come)
		neck = V(mix(0, -0.35, up), 0, 0):Lerp(V(0.5, 0, 0), come)
		quick, snap, jaw = mix(1.9, 6.5, come), mix(1.6, 4, come), 0.25 + 0.7 * up
	elseif mode == "stuck" then
		-- the edge of it's a foot down in whatever that was, and it's a big thing to have to pull out again
		local heave = max(0, sin(t * 4.6)) ^ 2 * smooth(since / 0.5)
		hips = V(0.18 * sin(t * 2.3) * heave, 2.55 + 0.30 * heave, 1.0 + 0.18 * heave)
		pelvis = V(0.40 - 0.07 * heave, 0.05 * sin(t * 2.3) * heave, 0)
		chest = V(0.66 - 0.10 * heave, 0.07 * sin(t * 2.3) * heave, 0.05 * sin(t * 2.3) * heave)
		neck = V(0.3, 0, 0.2 * sin(t * 2.3))
		quick, jaw = 3, 0.5
	elseif broken then
		-- there's nothing to it, without that. It goes along low down, and it keeps stopping
		hips += V(0, -0.75, 0.05)
		pelvis += V(0.10, 0, 0)
		chest += V(0.22 + 0.04 * breath, 0.06 * sin(t * 0.8), 0)
		neck += V(-0.25, 0, 0)
		head += V(-0.55, 0, 0)
		jaw = 0.35 + 0.1 * breath
		local look = g.look
		if look then
			local d = look - b.eye
			head += V(0, clamp(Beast.round(math.atan2(-d.X, -d.Z) - b.yaw), -0.9, 0.9), 0)
		end
		if swing then
			-- one big hand, brought round and down. All its weight goes over onto the other one first
			local hit = g.hit :: number
			local up, come, back = smooth((0.78 - hit) / 0.5), smooth((0.2 - hit) / 0.2), smooth((-0.3 - hit) / 0.5)
			local cock, throw = up * (1 - come), come * (1 - back)
			hips += V(-0.55 * good * cock + 0.25 * good * throw, 0.25 * cock - 0.1 * throw, 0.35 * cock - 0.75 * throw)
			pelvis += V(-0.1 * cock + 0.06 * throw, 0, 0.12 * good * cock)
			chest += V(-0.32 * cock + 0.2 * throw, (-0.55 * cock + 0.6 * throw) * good, 0.26 * good * cock - 0.2 * good * throw)
			quick, snap, jaw = mix(3.2, 8, come * (1 - back)), mix(1.8, 4, come * (1 - back)), 0.8
		end
	elseif mode == "dead" then
		local u = smooth(since / 0.5)
		hips += V(0.25 * u, -1.3 * u, 0)
		pelvis += V(0.1, 0, -0.16) * u
		chest += V(0.25, 0, -0.22) * u
		quick, jaw = 2.6, 0.6
		o.limp = since > 0.42
	end
	if g.look and mode == "still" then
		local d = (g.look :: Vector3) - b.eye
		head += V(0, 0.6 * clamp(Beast.round(math.atan2(-d.X, -d.Z) - b.yaw), -1, 1), 0)
	end

	-- getting going, and going round
	local along = b.push:Dot(facing.LookVector)
	pelvis += V(clamp(along * 0.004, -0.08, 0.08), 0, clamp(b.yv * s * 0.01, -0.08, 0.08))
	chest += V(clamp(along * 0.006, -0.1, 0.1), clamp(b.yv * 0.09, -0.12, 0.12), 0)
	o.hips, o.pelvis, o.chest, o.neck, o.head = hips, pelvis, chest, neck, head

	-- What goes with its stride. It goes over onto whichever side's holding it up, and that's what's ringing it
	local q = b.phase - legs[1].off
	local mid = q - o.share / 2 -- 0 when it's stood on its left back foot and its right front one
	local w = if mode == "rear" or mode == "stuck" then 0 else go
	local down = (q * 2) % 1
	local land = exp(-down * 7) -- (and how much there is of it, when it comes down)
	o.bob = V(-0.20 * cos(TAU * mid), 0.10 * cos(2 * TAU * mid) - 0.13 * land, 0) * w
	o.pelvis2 = V(0.02 * sin(2 * TAU * q), -0.10 * cos(TAU * q), 0.055 * cos(TAU * mid)) * w
	o.chest2 = V(0.03 * land, 0.10 * cos(TAU * q), 0.075 * cos(TAU * mid)) * w
	-- and the bell's own business, over the top of that
	local r = V(0, 0, rock)
	o.pelvis2 += r * 0.55
	o.chest2 += r
	o.neck2 = V(0, 0, tongue * 0.8)
	o.head2 = V(0, 0, tongue)
	if lame > 0.05 then
		local l = if legs[1].bad > legs[2].bad then legs[1] else legs[2]
		o.bob += V(0, -0.4, 0) * (l.load * lame * go)
		o.pelvis2 += V(0, 0, -l.s * 0.12) * (l.load * lame)
	end
	o.quick, o.snap, o.jaw = quick, snap, max(jaw, 0)
	o.hang, o.gust, o.sink = 1, facing * V(-0.5 * rock, 0, 0), 0
	o.prop = V(0.92, 0.12, 0.42)

	-- Where its feet would be, if it stopped
	local wide = if mode == "ring" then 0.3 elseif broken then 0.15 else 0
	for k = 1, 2 do
		o.stand[k] = V(legs[k].s * (2.2 + wide), 0, 1.42)
		o.drag[k] = 0
	end
	for k = 3, 4 do
		local l = legs[k]
		o.stand[k] = V(l.s * (2.25 + wide), 0, -3.06 + (if s < 0.5 then 0.25 * l.s else 0))
		o.want[k], o.how[k] = nil, nil
		o.shrug[k] = V(0, 0, 0)
		o.shut[k], o.wide[k], o.crook[k], o.haste[k] = 0, 0.12, 0.3, 2.4
	end
	if swing then
		local hit = g.hit :: number
		local up, come, back = smooth((0.78 - hit) / 0.5), smooth((0.17 - hit) / 0.17), smooth((-0.3 - hit) / 0.5)
		for k = 3, 4 do
			local l = legs[k]
			if l.s == good and back < 0.9 and up > 0.02 then
				o.want[k] = b.at + facing * V(good * mix(2.3, 3.9, up), mix(0.6, 5.2, up), mix(-2.8, -1.2, up)):Lerp(V(good * 0.3, 1.0, -5.6), come)
				o.how[k] = facing * palm(V(good * 0.3, 0.5, -0.8):Lerp(V(-good * 0.5, -0.4, -0.8), come), V(-good * 0.6, -0.4, -0.6):Lerp(V(-good * 0.4, -0.9, 0), come))
				o.haste[k], o.wide[k], o.shut[k] = mix(3, 9, come), 0.3, 0.35
			end
		end
	end
	if mode == "rear" then
		-- both its hands off the ground, and out; and then down with the rest of it
		local hit = g.hit or 0
		local up = smooth((Bellwether.UP - 0.08 - hit) / (Bellwether.UP * 0.55))
		local come = smooth((0.15 - hit) / 0.15)
		for k = 3, 4 do
			local l = legs[k]
			if come < 0.98 then
				o.want[k] = b.at + facing * V(l.s * mix(2.3, 3.4, up), mix(0.9, 6.1, up), mix(-2.6, -2.9, up)):Lerp(V(l.s * 2.9, 0.75, -3.6), come)
				o.how[k] = facing * palm(V(l.s * 0.25, 0.55, -0.8):Lerp(V(l.s * 0.2, -0.45, -0.9), come), V(-l.s * 0.1, -0.7, -0.7):Lerp(V(0, -0.9, -0.3), come))
				o.haste[k], o.wide[k], o.shut[k] = mix(2.6, 9, come), 0.3, 0.05
			end
		end
	end
end


Bellwether.plan = {
	name = "bellwether", hands = true, turn = 1.7, knuckle = 0.47, splay = 0.92, pose = pose,
	slack = 0.35, topple = 0, span = 4.4, small = 0.5,
	ends = {
		back = V(0, 1.2, 0.9), breast = V(0, 0.6, -0.8), left = V(-1.1, 0.2, 0.2), right = V(1.1, 0.2, 0.2), chin = V(0, -0.3, -0.6), tip = 0.9, jaw = 0.7,
		thick = { 0.9, 1.9, 0.9, 0.6, 0.5, 0.7, 0.6, 0.45, 0.4, 0.3, 0.55, 0.45, 0.4, 0.25, 0.4 },
	},
} :: Beast.Plan

return Bellwether
