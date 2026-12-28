--!strict
--!optimize 2
-- Dog breeds, coat colours, stat scaling (with trust and scarring), and procedural quadruped pose/gait solver built on Beast.
local Beast = require(script.Parent.Beast)
local Hash = require(script.Parent.Hash)

export type Breed = {
	id: string, label: string, mesh: string,
	hp: number, speed: number, bite: number, nerve: number, nose: number, quiet: number,
	tall: number,
}

export type Stats = {
	maxHp: number, hpCap: number,
	walkSpeed: number, runSpeed: number,
	bite: number, nerve: number, nose: number, quiet: number,
}

local Dog = {}
-- Companion-only meanings of the four-bit moods. Wild dogs still nose
-- around in "root", so the client also checks ownership before folding up.
Dog.SIT = "froze"
Dog.SLEEP = "root"

Dog.BREEDS = {
	hound = { id = "hound", label = "HOUND", mesh = "dog_hound", hp = 75, speed = 1.18, bite = 0.85, nerve = 0.90, nose = 1.25, quiet = 1.0, tall = 2.4 },
	shepherd = { id = "shepherd", label = "SHEPHERD", mesh = "dog_shepherd", hp = 95, speed = 1.05, bite = 1.05, nerve = 1.15, nose = 1.05, quiet = 1.0, tall = 2.5 },
	mastiff = { id = "mastiff", label = "MASTIFF", mesh = "dog_mastiff", hp = 130, speed = 0.88, bite = 1.30, nerve = 1.20, nose = 0.85, quiet = 1.15, tall = 2.7 },
	cur = { id = "cur", label = "CUR", mesh = "dog_cur", hp = 70, speed = 1.12, bite = 0.90, nerve = 1.05, nose = 1.0, quiet = 0.70, tall = 1.8 },
} :: { [string]: Breed }

Dog.BREED_LIST = { "hound", "shepherd", "mastiff", "cur" }
Dog.COATS = { "black", "tan", "red", "brindle", "merle", "grey", "white", "bicolor" }

function Dog.look(breed: string, coat: string): string
	return "dog_" .. breed .. "_" .. coat
end

function Dog.parseLook(look: string): (string, string)
	local b, c = string.match(look, "^dog_(%a+)_(%a+)$")
	if b and Dog.BREEDS[b] and c then
		return b, c
	end
	return "shepherd", "tan"
end

function Dog.stats(breedId: string, seed: number, trust: number, scar: number): Stats
	local b = Dog.BREEDS[breedId] or Dog.BREEDS.shepherd
	local function vary(k: number): number
		return 0.92 + 0.16 * Hash.at(seed, k, 17)
	end
	local trustScale = 1 + 0.18 * math.clamp(trust, 0, 1)
	local sc = math.clamp(scar, 0, 0.35)
	local scarPen = 1 - 0.6 * sc
	local maxHp = math.round(b.hp * vary(1) * trustScale)
	return {
		maxHp = maxHp,
		hpCap = math.max(10, math.round(maxHp * (1 - sc))),
		walkSpeed = 7.5 * b.speed * vary(2) * trustScale * scarPen,
		runSpeed = 18.5 * b.speed * vary(3) * trustScale * scarPen,
		bite = 18 * b.bite * vary(4) * trustScale * scarPen,
		nerve = b.nerve * vary(5) * trustScale,
		nose = b.nose * vary(6),
		quiet = b.quiet,
	}
end

-- How big a dog it is: 0 a cur, 1 a mastiff. A big one hits harder and is likelier to put something over. It also takes
-- longer about it, and it's longer getting its breath back
function Dog.heft(breedId: string): number
	local b = Dog.BREEDS[breedId] or Dog.BREEDS.shepherd
	return math.clamp((b.hp - 70) / 60, 0, 1)
end
-- how much harder one bite is, for its size; and how long till the next, in seconds
function Dog.bites(heft: number): (number, number)
	return 1 + 0.35 * heft, 0.8 + 0.5 * heft
end
-- how long before it'll take another run at anything
function Dog.breather(heft: number, roll: number): number
	return 10 + 6 * heft + 2.5 * roll
end
-- The chance of it going down when a dog lands on its chest, from 0 to 1. over: how easily that sort goes over at all.
-- fit: how whole the dog is. reeling: it was off its balance already
function Dog.topples(over: number, heft: number, trust: number, fit: number, reeling: boolean): number
	return over * (0.1 + 0.46 * heft + 0.14 * math.clamp(trust, 0, 1)) * (0.6 + 0.4 * fit) + (if reeling then 0.15 else 0)
end

-- Procedural quadruped pose/gait solver ---------------------------------------------------------------------------------------

local V = Vector3.new
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
local sin, cos, atan2, clamp, min, max, abs, floor = math.sin, math.cos, math.atan2, math.clamp, math.min, math.max, math.abs, math.floor
local smooth, round = Beast.smooth, Beast.round

type Keep = {
	ears: { { i: number, rest: CFrame, s: number } },
	tail: { i: number, rest: CFrame },
	hipRest: Vector3,
	standRest: { Vector3 },
	span: number,
	scale: number,
}

local function footRest(home: { CFrame }, ix: { [string]: number }, tipName: string, fallName: string, fallback: Vector3): Vector3
	local i = ix[tipName] or ix[fallName]
	if i then
		local p = home[i].Position
		return V(p.X, 0, p.Z)
	end
	return fallback
end

local function begin(b: Beast.Body): Keep
	local ix, home = b.rig.index, b.rig.home
	local ears = {}
	for k, side in { "L", "R" } do
		local i = ix["Ear" .. side]
		if i then
			table.insert(ears, { i = i, rest = home[i].Rotation, s = if k == 1 then -1 else 1 })
		end
	end
	local ti = ix.Tail
	local pHome = home[ix.Pelvis].Position
	local hipRest = V(0, pHome.Y + b.rig.floor, pHome.Z)
	local standRest = {
		footRest(home, ix, "HoofL", "FootL", V(-0.30, 0, 1.35)),
		footRest(home, ix, "HoofR", "FootR", V(0.30, 0, 1.35)),
		footRest(home, ix, "ToeL", "HandL", V(-0.30, 0, -1.25)),
		footRest(home, ix, "ToeR", "HandR", V(0.30, 0, -1.25)),
	}
	-- The imported mesh is centered on the whole animal (including the
	-- tail). Place the feet around the centre of support instead.
	local center = (standRest[1].Z + standRest[3].Z)*.5
	hipRest -= V(0,0,center)
	for i, foot in standRest do
		standRest[i] = V(foot.X,0,foot.Z-center + (if i<=2 then .08 else -.08))
	end
	local span = max(1.0, abs(standRest[1].Z - standRest[3].Z))
	local scale = clamp(hipRest.Y / 1.9, 0.72, 1.28)
	return {
		ears = ears,
		tail = { i = ti, rest = if ti then home[ti].Rotation else CFrame.identity },
		hipRest = hipRest,
		standRest = standRest,
		span = span,
		scale = scale,
	}
end

local function pose(b: Beast.Body, dt: number, g: Beast.Goal, o: Beast.Pose)
	local keep = (b.keep :: Keep?) or begin(b)
	b.keep = keep
	local m, s, t, legs, mode, seed, since = b.mark, b.speed, b.clock, b.legs, g.mode, b.seed, b.since
	local facing = CFrame.Angles(0, b.yaw, 0)
	local forward = facing.LookVector
	local calm = mode == "still"
	b.four, b.low = 1, 0

	-- 3 gaits: walk -> trot -> gallop
	local gait = m.gait or 1
	gait = if s > (if gait == 3 then 10.5 else 12.8) then 3 elseif s > (if gait >= 2 then 4.0 else 5.2) then 2 else 1
	m.gait = gait
	m.trot = clamp((m.trot or 0) + (if gait == 2 then dt / 0.22 else -dt / 0.22), 0, 1)
	m.run = clamp((m.run or 0) + (if gait == 3 then dt / 0.22 else -dt / 0.22), 0, 1)
	b.run = gait == 3
	local run = smooth(m.run)
	local trot = smooth(m.trot) * (1 - run)
	local walk = 1 - run - trot
	local go = clamp(s / 1.4, 0, 1)
	local sc = keep.scale
	local cadence = clamp(1 / math.sqrt(sc), 1.0, 1.22)
	o.going, o.fore = s > 0.35, true
	o.rate = (walk * (0.72 + 0.17 * s) + trot * (1.65 + 0.08 * s) + run * (2.25 + 0.048 * s)) * cadence
	o.rate = max(o.rate, s / (1.70*keep.span))
	o.share = walk * (0.68 - 0.02 * s) + trot * (0.48 - 0.008 * s) + run * (0.34 - 0.004 * s)
	local off = o.off
	if gait == 3 then
		off[1], off[2], off[3], off[4] = 0, 0.12, 0.50, 0.62
	elseif gait == 2 then
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.5, 0
	else
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.25, 0.75
	end
	o.high = (walk * 0.22 + trot * 0.36 + run * 0.34) * sc
	o.foreHigh = (walk * 0.26 + trot * 0.42 + run * 0.42) * sc
	o.peel = 0.28 + 0.005 * s
	o.slack, o.level, o.sink, o.limp = 0.16, 1, 0, false
	o.hang, o.gust = 1, -forward * clamp(s * 0.03, 0, 0.6)
	o.want[3], o.want[4], o.how[3], o.how[4] = nil, nil, nil, nil

	-- Binocular head tracking (dogs look straight on with both eyes)
	local yaw, pitch, lie = 0, 0, 0
	local look = g.look
	if look then
		local d = look - b.eye
		yaw = clamp(round(atan2(-d.X, -d.Z) - b.yaw), -1.15, 1.15)
		pitch = clamp(atan2(-d.Y, max(0.7, (d * FLAT).Magnitude)), -0.55, 0.55)
	elseif calm then
		local slot = floor(t * 0.32 + seed)
		if Hash.at(seed, slot, 1) < 0.62 then
			yaw = (Hash.at(seed, slot, 2) - 0.5) * 1.15
			pitch = (Hash.at(seed, slot, 3) - 0.4) * 0.28
		end
	end

	-- Windedness for natural panting rhythm after running
	m.wind = clamp((m.wind or 0) + (if s > 8 then dt / 3.5 else -dt / 9), 0, 1)
	local sway = Hash.wander(t * 0.24, seed + 1) * (1 - go)
	local breath = sin(t * (2.2 + 5.2 * m.wind) + seed)
	local hipRest = keep.hipRest
	local hips = V(0.03 * sway, hipRest.Y + 0.018 * breath * (1 - go) - 0.04 * trot - 0.08 * run, hipRest.Z)
	local pelvis = V(0, 0.02 * sway, 0.02 * sway)
	local chest = V(0.014 * breath, 0, -0.02 * sway)
	local neck = V(0.08 * walk * go + 0.18 * trot + 0.38 * run, 0, 0)
	local earBack, earDroop, tailPitch, wag, jaw = 0.04 + 0.18 * trot + 0.52 * run, 0.0, 0.08, 0.0, 0.0
	local wide, long = 1.0, 0.0
	local quick, snap = if run > 0.5 then 3.2 else 2.4, 2.2

	-- Panting when warm/winded and not holding a mouth pose
	if m.wind > 0.22 and (calm or mode == "heel" or mode == "happy") then
		jaw = 0.14 + 0.16 * max(0, sin(t * (5.2 + 3.8 * m.wind))) * m.wind
	end

	if mode == "scent" then
		-- Quarter across a scent trail, nose dipping in short pairs.
		local sniff = math.max(0, sin(t*3.2 + seed))
		neck = V(.72 + .09*sniff*sin(t*14), .32*sin(t*2.4+seed), 0)
		chest += V(.16, 0, 0)
		yaw, pitch = .16*sin(t*3), .32
		tailPitch, wag = .26, .13*sin(t*4+seed)
		earBack, snap = .24, 2.7
	elseif mode == "guard" or mode == "listen" then
		local listen = mode == "listen"
		neck = V(-.1,0,0)
		lie = if listen then .22*sin(t*2+seed) else .045*sin(t*1.2)
		earBack, tailPitch = -.16, if listen then -.15 else .06
		wide = if listen then .93 else 1.08
		wag = if listen then .04*sin(t*4) else 0
	elseif mode == "pursue" then
		neck += V(.16,0,0)
		earBack, jaw, tailPitch = .5, .18, .12
	elseif mode == "happy" or mode == "heel" then
		neck += V(-0.08, 0, 0)
		pitch += 0.05
		earBack, earDroop = -0.10, -0.04
		tailPitch = if mode == "happy" then 0.32 else 0.16
		wag = sin(t * (if mode == "happy" then 9.5 else 5.2)) * (if mode == "happy" then 0.55 else 0.26)
	elseif mode == "warn" or mode == "growl" then
		hips += V(0, -0.16 * sc, 0)
		chest += V(0.14, 0, 0)
		neck = V(0.32, 0, 0)
		pitch -= 0.16
		earBack, earDroop = 0.55, 0.26
		tailPitch = 0.14
		jaw = 0.22 + 0.05 * sin(t * 14)
		wide, snap = 1.12, 3.4
	elseif mode == "strike" or mode == "attack" then
		hips += V(0, -0.12 * sc, -0.06 * sc)
		chest += V(0.18, 0, 0)
		neck = V(0.38, 0, 0)
		pitch -= 0.14
		earBack, earDroop = 0.65, 0.32
		tailPitch = 0.08
		jaw = .18 + .46 * sin(math.pi * clamp(since/.28,0,1))
		wide, snap = 1.10, 3.8
	elseif mode == "lunge" then
		-- off the ground, and all of it going the one way
		local u = smooth(since / 0.13)
		hips += V(0, 0.22 * sc, 0.1 * sc) * u
		pelvis = V(-0.4, 0, 0) * u
		chest = V(-0.24, 0, 0) * u
		neck = V(0.2, 0, 0) * u
		pitch, yaw = -0.05, yaw * 0.4
		earBack, earDroop, tailPitch = 0.7, 0.2, -0.1
		jaw = 0.62 * u
		quick, snap = 6, 5
	elseif mode == "hang" then
		-- up on its hind legs with its feet against it, and its teeth in an arm, and it isn't letting go of that
		local u = smooth(since / 0.2)
		local tug = max(0, sin(t * 5.2))
		hips = hips:Lerp(V(0.03 * sin(t * 11), hipRest.Y * 0.94 - 0.1 * tug * sc, 0.34 * sc + 0.12 * tug), u)
		pelvis = V(-0.5, 0.05 * sin(t * 11), 0.04 * sin(t * 9)) * u
		chest = V(-0.2 + 0.1 * tug, 0.1 * sin(t * 13), 0) * u
		neck = V(0.3 + 0.16 * tug, 0.2 * sin(t * 13), 0) * u
		pitch, yaw = 0.35 + 0.1 * tug, 0.16 * sin(t * 13)
		lie = 0.22 * sin(t * 13 + 0.6)
		earBack, earDroop, tailPitch, wag = 0.6, 0.25, 0.1, 0.12 * sin(t * 13)
		jaw = 0.16
		quick, snap = 4.4, 4.2
	elseif mode == "haul" then
		-- it's got the thing by the wrist, and it's going backwards with it a pull at a time
		local tug = max(0, sin(t * 6.5))
		hips += V(0, (-0.2 - 0.08 * tug) * sc, 0.12 * sc)
		pelvis += V(0.1, 0.06 * sin(t * 6.5), 0)
		chest = V(0.3 + 0.08 * tug, 0.08 * sin(t * 13), 0)
		neck = V(0.62 - 0.22 * tug, 0.16 * sin(t * 6.5), 0)
		pitch, yaw = 0.42, 0.14 * sin(t * 6.5)
		lie = 0.14 * sin(t * 13)
		earBack, earDroop, tailPitch, wag = 0.5, 0.2, 0.16, 0.1 * sin(t * 6.5)
		jaw, wide = 0.14, 1.16
		quick, snap = 4, 4
	elseif mode == "bark" or mode == "draw" then
		neck = V(-0.20, 0, 0)
		pitch += 0.10 + 0.11 * sin(t * 8.5)
		earBack = -0.14
		tailPitch = 0.34
		wag = sin(t * 6.5) * 0.24
		jaw = max(0, 0.16 + 0.54 * sin(t * 8.5))
		snap = 3.6
	elseif mode == "lick" or mode == "hurt" then
		-- Dog stands low/crouched and curls its head round to lick its flank — NO ragdoll collapse!
		hips += V(0, -0.22 * sc, 0)
		chest += V(0.16, 0.14, 0)
		neck = V(0.42, 0.48 + 0.14 * sin(t * 3.8), 0.08)
		pitch, yaw = 0.26, 0.32
		earBack, earDroop = 0.46, 0.36
		tailPitch = -0.38
		jaw = 0.16 + 0.12 * sin(t * 3.8)
		o.limp = false
		quick, snap = 1.9, 2.0
		wide = 1.08
	elseif mode == "flee" then
		hips += V(0, -0.08 * sc, 0)
		neck += V(0.24, 0, 0)
		pitch -= 0.10
		earBack, earDroop = 0.60, 0.30
		tailPitch = -0.50
		quick, snap = 3.0, 2.8
	elseif mode == "dead" or mode == "down" then
		local u = smooth(since / 0.2)
		hips += V(0.18 * u, -0.62 * sc * u, 0)
		chest += V(0.08, 0, -0.16) * u
		neck += V(-0.26 * u, 0, 0)
		pitch, jaw, quick, snap = -0.45 * u, 0.55, 3.5, 3.5
		o.limp = since > 0.16
	else -- idle / still
		neck += V(0.03 + 0.04 * Hash.wander(t * 0.35, seed + 11), 0.06 * Hash.wander(t * 0.25, seed + 19), 0)
		wag = 0.10 * sin(t * 2.1 + seed)
	end

	-- Hindquarters fold first. A sleepy dog then lowers the shoulders and
	-- curls its nose back to a forepaw. On rising, lift the head first.
	local resting = (mode == "sit" or mode == "sleep") and s < .8
	local asleep = mode == "sleep" and resting
	m.seat = clamp((m.seat or 0) + (if resting then dt/.55 else -dt/.32),0,1)
	m.curl = clamp((m.curl or 0) + (if asleep and m.seat > .65 then dt/.72 else -dt/.24),0,1)
	local seat, curl = smooth(m.seat), smooth(m.curl)
	local upright = seat*(1-curl)
	local side = if seed%2 == 0 then 1 else -1
	o.planted = (resting or seat>0 or not m.begun) and s < .35
	if seat > 0 then
		local rise = sin(t*1.72+seed)
		hips = hips:Lerp(V(.1*side*curl,hipRest.Y*(.39-.045*curl)+.012*rise,hipRest.Z-.13*sc),seat)
		pelvis = pelvis:Lerp(V(-.56*(1-curl),.18*side*curl,-.12*side*curl),seat)
		chest = chest:Lerp(V(-.21*(1-curl)+.018*rise,.52*side*curl,.14*side*curl),seat)
		neck = neck:Lerp(V(-.2+1.26*curl,side*.98*curl,0),seat)
		pitch = pitch*(1-curl)+.67*curl
		yaw = yaw*(1-curl) + side*1.37*curl
		lie = side*.23*curl + .04*upright*sin(t*1.3)
		earBack, earDroop = -.12 + .7*curl, .32*curl
		tailPitch, wag = -.16*seat, side*(.56*seat+.8*curl)+.065*upright*sin(t*3)
		jaw *= 1-curl
	end

	-- Turn bank & acceleration lean
	local along = b.push:Dot(forward)
	local bank = clamp(b.yv * s * 0.011, -0.30, 0.30)
	pelvis += V(clamp(along * 0.004, -0.12, 0.12), 0, bank)
	chest += V(clamp(along * 0.005, -0.16, 0.16), clamp(b.yv * 0.08, -0.26, 0.26), bank)
	hips -= V(bank * 0.4, 0, 0)
	neck += V(pitch * 0.28, yaw * 0.50, -bank * 0.45)
	local head = V(pitch * 0.72, yaw * 0.50, lie)

	-- Stride-synced body bounce & gallop spine flex/extend
	local q = b.phase - legs[1].off
	local mid = q - o.share / 2
	local w1 = walk * go
	local bob = V(-0.04 * cos(TAU * mid), 0.02 * cos(2 * TAU * mid), 0) * (w1 * sc)
	local pelvis2 = V(0, -0.06 * cos(TAU * q), -0.04 * cos(TAU * mid)) * w1
	local chest2 = V(0.01 * cos(2 * TAU * mid), -0.04 * cos(TAU * (q - 0.25)), -0.035 * cos(TAU * (mid - 0.25))) * w1
	local neck2 = V(0.05 * cos(2 * TAU * (mid - 0.3)), 0, 0) * w1
	local head2 = V(-0.025 * cos(2 * TAU * (mid - 0.3)), 0, 0) * w1
	if trot > 0 then
		bob += V(0, -0.075 * cos(2 * TAU * mid), 0) * (trot * sc)
		pelvis2 += V(0.02 * cos(2 * TAU * mid), -0.04 * cos(TAU * q), -0.025 * cos(TAU * mid)) * trot
		chest2 += V(-0.02 * cos(2 * TAU * mid), 0.035 * cos(TAU * q), 0.025 * cos(TAU * mid)) * trot
		neck2 += V(0.04 * cos(2 * TAU * (mid - 0.1)), 0, 0) * trot
	end
	if run > 0 then
		local h = b.phase - off[1]
		local gather = cos(TAU * (h + 0.05))
		local over = cos(TAU * (h - 0.715))
		bob += V(0, -0.09 * cos(2 * TAU * (h - 0.19)) + 0.10 * over, -0.10 * gather) * (run * sc)
		pelvis2 += V(-0.24 * gather + 0.09 * over, 0.025 * sin(TAU * h), 0.025 * sin(TAU * h)) * run
		chest2 += V(0.18 * gather + 0.10 * over, -0.025 * sin(TAU * h), -0.025 * sin(TAU * h)) * run
		neck2 += V(-0.14 * over + 0.07 * gather, 0, 0) * run
		head2 += V(0.06 * over, 0, 0) * run
		jaw = max(jaw, 0.24 * run * (0.6 + 0.4 * gather))
	end

	-- Anatomical foot targets from ACTUAL rest skeleton (prevents front legs ever collapsing under the torso!)
	local stand, shrug, standRest = o.stand, o.shrug, keep.standRest
	for k = 1, 2 do
		local l, sr = legs[k], standRest[k]
		stand[k] = V(sr.X * wide + 0.02 * sway, 0, sr.Z + (if s < 0.4 then 0.06 * l.s else 0))
		o.drag[k] = 0
	end
	for k = 3, 4 do
		local l, sr = legs[k], standRest[k]
		stand[k] = V(sr.X * wide, 0, sr.Z - (if s < 0.4 then (0.05 + long) * l.s else 0))
		local d = (l.at - (b.at + facing * stand[k])):Dot(forward)
		shrug[k] = shrug[k]:Lerp(V(clamp(d * 0.28, -0.26, 0.28), 0, 0), min(1, dt * 20))
	end

	if seat > 0 then
		for k,l in legs do
			local sr = standRest[k]
			if l.hind then
				stand[k] = stand[k]:Lerp(V(sr.X*1.4,0,sr.Z*(.39-.05*curl)),seat)
			else
				-- Stretch forward, then draw the inside paw up under the chin.
				stand[k] = stand[k]:Lerp(V(sr.X*1.12-side*.42*curl*sc,0,sr.Z-(.62+.07*l.s*side)*curl*sc),seat)
			end
		end
	end

	if mode == "lunge" or mode == "hang" then
		-- forefeet out in front of it, and then on whatever it's got hold of
		local u = smooth(since / 0.16)
		for k = 3, 4 do
			local l = legs[k]
			local high = if mode == "hang" then 2.75 + (if l.s > 0 then 0.2 else 0) + 0.12 * max(0, sin(t * 5.2 + k)) else 2.35
			local out = if mode == "hang" then 1.35 else 2.3
			o.want[k] = b.at + facing * V(standRest[k].X * (if mode == "hang" then 1.5 else 1.15), (0.5 + (high - 0.5) * u) * sc, -(0.9 + (out - 0.9) * u) * sc)
			o.how[k] = facing * CFrame.Angles((if mode == "hang" then 1.2 else 0.5) * u, 0, 0)
			o.crook[k], o.haste[k] = 0.3, 7
			shrug[k] = V(0.45 * u, 0, 0)
		end
	end

	-- Independent subtle ear flicks & smooth tail motion
	for n, e in keep.ears do
		local slot = floor(t * 1.7 + n * 0.5)
		local flick = if Hash.at(seed, slot, 44 + n) < (if calm then 0.14 else 0.06) then 0.22 else 0
		local back = earBack + flick
		local key = if n == 1 then "eb1" else "eb2"
		m[key] = (m[key] or back) + (back - (m[key] or back)) * min(1, dt * 14)
		local r = CFrame.Angles(0, -e.s * m[key], 0) * CFrame.Angles(0, 0, -e.s * earDroop)
		o.extra[if n == 1 then "EarL" else "EarR"] = e.rest:Inverse() * r * e.rest
	end
	if keep.tail.i then
		m.tail = (m.tail or tailPitch) + (tailPitch - (m.tail or tailPitch)) * min(1, dt * 7)
		o.extra.Tail = keep.tail.rest:Inverse() * CFrame.Angles(-m.tail + 0.08 * sin(TAU * 2 * b.phase) * run, wag, 0) * keep.tail.rest
	end

	o.hips, o.pelvis, o.chest, o.neck, o.head = hips, pelvis, chest, neck, head
	o.bob, o.pelvis2, o.chest2, o.neck2, o.head2 = bob, pelvis2, chest2, neck2, head2
	o.quick, o.snap = quick, snap
	o.jaw = -max(jaw, g.jaw * 0.7)
	o.step = 1.35 * sc
	if m.begun == nil then
		m.begun = 1
		for k, leg in legs do
			local at = b.at + facing * stand[k]
			leg.at, leg.plant, leg.from, leg.to = at, at, at, at
		end
		b.hip, b.p, b.c, b.n, b.h = hips, pelvis, chest, neck, head
		b.plan = table.clone(b.plan)
		b.plan.span = keep.span
	end
end

-- An abrupt start or turn can leave a planted paw on the wrong side of
-- the belly. Roll off early and keep the two pairs clear during recovery.
local function paws(b: Beast.Body)
	local forward = CFrame.Angles(0, b.yaw, 0).LookVector
	local gap = (b.plan.span or 2.6) * .16
	for _, leg in b.legs do
		local axis = if leg.hind then -forward else forward
		local reach = (leg.at - b.at):Dot(axis)
		if reach < gap then
			leg.at += axis * (gap - reach)
			if leg.down then
				leg.plant = leg.at
				leg.count -= 1
			end
		end
	end
end

Dog.plan = {
	afterFeet = paws, groundedStride = true,
	name = "dog", hands = false, turn = 8.5, knuckle = 0, pose = pose,
	slack = 0.28, topple = 0, span = 2.6, small = 0.38,
	ends = {
		back = V(0, 0.5, 0.35), breast = V(0, 0.65, -0.75), left = V(-0.26, -0.05, 0.45), right = V(0.26, -0.05, 0.45), chin = V(0, 0.55, -0.15), tip = 0.55, jaw = 0.45,
		thick = { 0.20, 0.30, 0.20, 0.08, 0.14, 0.18, 0.18, 0.04, 0.12, 0.08, 0.09, 0.12, 0.08, 0.07, 0.07 },
	},
} :: Beast.Plan

return Dog
