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

-- Procedural quadruped pose/gait solver ---------------------------------------------------------------------------------------

local V = Vector3.new
local TAU = 2 * math.pi
local sin, cos, clamp, min, max, abs, floor = math.sin, math.cos, math.clamp, math.min, math.max, math.abs, math.floor
local smooth = Beast.smooth

type Keep = { ears: { { i: number, rest: CFrame, s: number } }, tail: { i: number, rest: CFrame } }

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
	return { ears = ears, tail = { i = ti, rest = if ti then home[ti].Rotation else CFrame.identity } }
end

local function pose(b: Beast.Body, dt: number, g: Beast.Goal, o: Beast.Pose)
	local keep = (b.keep :: Keep?) or begin(b)
	b.keep = keep
	local m, s, t, mode, seed = b.mark, b.speed, b.clock, g.mode, b.seed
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
	o.going, o.fore = s > 0.35, true
	o.rate = walk * (0.72 + 0.18 * s) + trot * (1.7 + 0.08 * s) + run * (2.3 + 0.05 * s)
	o.share = walk * (0.68 - 0.02 * s) + trot * (0.48 - 0.008 * s) + run * (0.34 - 0.004 * s)
	local off = o.off
	if gait == 3 then
		off[1], off[2], off[3], off[4] = 0, 0.12, 0.50, 0.62
	elseif gait == 2 then
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.5, 0
	else
		off[1], off[2], off[3], off[4] = 0, 0.5, 0.25, 0.75
	end

	-- Expressive body language
	local breath = sin(t * 2.1 + seed) * 0.03
	local hipY = b.rig.home[b.rig.index.Pelvis].Y + b.rig.floor
	local hips = V(0, hipY + breath * 0.5, 0)
	local pelvis, chest, neck, head = V(0, 0, 0), V(0, 0, 0), V(0, 0, 0), V(0, 0, 0)
	local earBack, earDroop, tailPitch, wag, jaw = 0.05, 0.0, 0.05, 0.0, 0.0
	o.limp = false

	if mode == "happy" or mode == "heel" then
		neck = V(-0.08, 0, 0)
		head = V(0.06, 0, 0)
		earBack, earDroop = -0.10, -0.05
		tailPitch = 0.28
		wag = sin(t * (if mode == "happy" then 9.5 else 5.5)) * (if mode == "happy" then 0.55 else 0.28)
	elseif mode == "warn" or mode == "growl" then
		hips = V(0, hipY - 0.18, 0)
		chest = V(0.14, 0, 0)
		neck = V(0.32, 0, 0)
		head = V(-0.18, 0, 0)
		earBack, earDroop = 0.55, 0.28
		tailPitch = 0.12
		jaw = 0.24 + 0.05 * sin(t * 14)
	elseif mode == "strike" or mode == "attack" then
		hips = V(0, hipY - 0.12, -0.08)
		chest = V(0.18, 0, 0)
		neck = V(0.38, 0, 0)
		head = V(-0.15, 0, 0)
		earBack, earDroop = 0.65, 0.35
		tailPitch = 0.05
		jaw = 0.62
	elseif mode == "bark" or mode == "draw" then
		neck = V(-0.22, 0, 0)
		head = V(0.12 + 0.12 * sin(t * 8.5), 0, 0)
		earBack = -0.12
		tailPitch = 0.35
		wag = sin(t * 6.5) * 0.25
		jaw = max(0, 0.15 + 0.55 * sin(t * 8.5))
	elseif mode == "lick" or mode == "hurt" then
		hips = V(0, hipY - 0.28, 0)
		chest = V(0.18, 0.16, 0)
		neck = V(0.45, 0.52 + 0.14 * sin(t * 3.8), 0.10)
		head = V(0.28, 0.32, 0)
		earBack, earDroop = 0.48, 0.40
		tailPitch = -0.45
		o.limp = true
		jaw = 0.18 + 0.14 * sin(t * 3.8)
	elseif mode == "flee" then
		hips = V(0, hipY - 0.10, 0)
		neck = V(0.28, 0, 0)
		head = V(-0.10, 0, 0)
		earBack, earDroop = 0.62, 0.32
		tailPitch = -0.52
	else -- idle / still
		neck = V(0.04 + 0.04 * Hash.wander(t * 0.35, seed + 11), 0.08 * Hash.wander(t * 0.25, seed + 19), 0)
		wag = 0.12 * sin(t * 2.2 + seed)
	end

	-- Locomotion bounce
	local bob = V(0, (walk * 0.06 + trot * 0.11 + run * 0.19) * sin(TAU * 2 * b.phase) * clamp(s / 2, 0, 1), 0)
	local pelvis2 = V(run * 0.14 * sin(TAU * b.phase), 0, 0)
	local chest2 = V(-run * 0.14 * sin(TAU * b.phase), 0, 0)
	local neck2 = V(0, 0, 0)
	local head2 = V(0, 0, 0)

	for n, e in keep.ears do
		local flick = if Hash.at(seed, floor(t * 1.5 + n), 44) < 0.08 then 0.22 else 0
		local back = earBack + flick
		local key = if n == 1 then "eb1" else "eb2"
		m[key] = (m[key] or back) + (back - (m[key] or back)) * min(1, dt * 14)
		local r = CFrame.Angles(0, -e.s * m[key], 0) * CFrame.Angles(0, 0, -e.s * earDroop)
		o.extra[if n == 1 then "EarL" else "EarR"] = e.rest:Inverse() * r * e.rest
	end
	if keep.tail.i then
		m.tail = (m.tail or tailPitch) + (tailPitch - (m.tail or tailPitch)) * min(1, dt * 7)
		o.extra.Tail = keep.tail.rest:Inverse() * CFrame.Angles(m.tail, 0, wag) * keep.tail.rest
	end

	o.hips, o.pelvis, o.chest, o.neck, o.head = hips, pelvis, chest, neck, head
	o.bob, o.pelvis2, o.chest2, o.neck2, o.head2 = bob, pelvis2, chest2, neck2, head2
	o.quick, o.snap = if run > 0.5 then 3.2 else 2.2, if mode == "strike" or mode == "warn" then 3.5 else 2.0
	o.jaw = max(jaw, g.jaw * 0.7)
	o.high = 0.35 + 0.18 * run
	o.foreHigh = 0.38 + 0.20 * run
	o.step = 1.9 + 1.1 * run
	if m.begun == nil then
		m.begun = 1
		b.hip, b.p, b.c, b.n, b.h = hips, pelvis, chest, neck, head
	end
end

Dog.plan = {
	name = "dog", hands = false, turn = 8, knuckle = 0, pose = pose,
	slack = 0.3, topple = 0, span = 1.75, small = 0.38,
	ends = {
		back = V(0, 0.5, 0.35), breast = V(0, 0.65, -0.75), left = V(-0.26, -0.05, 0.45), right = V(0.26, -0.05, 0.45), chin = V(0, 0.55, -0.15), tip = 0.55, jaw = 0.45,
		thick = { 0.20, 0.30, 0.20, 0.08, 0.14, 0.18, 0.18, 0.04, 0.12, 0.08, 0.09, 0.12, 0.08, 0.07, 0.07 },
	},
} :: Beast.Plan

return Dog
