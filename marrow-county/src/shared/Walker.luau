--!strict
--!optimize 2
-- A body that walks by falling and catching itself. Nothing here is played back.
--
-- The weight is an upside-down pendulum over the standing foot. Left alone it would topple; the other foot goes where
-- the topple will be caught at the speed the body wants. A shove changes where that is, so staggering, stumbling,
-- stairs, slopes and going down all come out of the same sums. Arms are loose weights on strings with some muscle left.
local Hash = require(script.Parent.Hash)
local Rig = require(script.Parent.Rig)
local Rods = require(script.Parent.Rods)
local Spring = require(script.Parent.Spring)
local Traits = require(script.Parent.Traits)

export type Ground = (from: Vector3, down: number) -> (Vector3?, Vector3?)
-- u: which arm's out (0..1, round again); go: how hard it's trying. low: a Wrack, flat to the ground with its elbows up.
-- grab: what it's got its hand round (the wrist goes here); side: in which, 1 left, 2 right. bite: its head's down at it, 0..1.
-- fling: throwing itself, 0..1
export type Crawl = { u: number, go: number, low: boolean?, grab: Vector3?, side: number?, bite: number?, fling: number? }
export type Goal = {
	pos: Vector3, -- where the server says its feet are
	vel: Vector3,
	face: Vector3, -- flat, unit: which way it wants to face
	look: Vector3?, -- what it's looking at
	gaze: number?, -- how far round (or up) its head goes for that, if not the usual: 0 to 1
	mood: string, -- idle, curious, hunt, attack, bash, charge, work, root, stalk
	sway: Vector3?, -- a Stander, rooted: which way it's leaning as if there were a wind, and how far, in radians
	since: number, -- seconds in this mood
	hit: number?, -- for attack and bash: seconds until it lands (negative after)
	-- people only: where the hands are (left, right), how much each is holding on, and how far its fingers are closed
	grip: { CFrame }?, much: { number }?, curl: { number }?,
	jaw: number,
	still: boolean?,
	boot: { t: number, at: Vector3 }?, -- the right foot, on its way down onto something
	rungs: number?, -- on a ladder, with its soles this far below the top of it
	sit: number?, -- sat down: how high what it's on is, off the floor its feet are on
	kick: number?, -- swimming: how many strokes so far
	air: boolean?, -- nothing under it: dropping off something, or on its way over it
	crawl: Crawl?, -- down, and dragging itself along on its front
	beat: { at: number, secs: number }?, -- in step with some others: how many feet have come down since whenever that began, and how far apart they are
	help: number?, -- down, and somebody has hold of it: how far up they've got it, 0..1
	numb: boolean?, -- can't feel its arms
	maim: { boolean }?, -- and which of them it'll never use again: left, right
}
type Foot = { at: Vector3, normal: Vector3, yaw: number, from: Vector3, fromYaw: number, to: Vector3, toNormal: Vector3, down: boolean, left: number, lift: number, checked: number, roll: number, rung: number?,
	set: boolean?, seen: Vector3?, tipped: number?, late: Vector3?, lateTip: number?, t: number?, drag: Vector3?, hop: number?, hopAt: number?, off: Vector3?, up: Vector3?, tip: number? } -- which it was, down or not, last time it was drawn, and where; how far that is from where it's meant to be now
type Arm = { e: Vector3, w: Vector3, pe: Vector3, pw: Vector3, limp: number, off: Vector3? } -- off: how far from where it belongs your hand was hanging, when it went for something

export type Walker = {
	rig: Rig.Rig, t: Traits.Traits, seed: number, ground: Ground, clock: number,
	x: Vector3, v: Vector3, r: Vector3, rv: Vector3, d: Vector3, dv: Vector3, q: Vector3, yaw: number, turn: number, side: number, st: number, T: number, walking: boolean, first: boolean,
	feet: { Foot }, z: number, vz: number, lastv: Vector3,
	back: Vector3, backv: Vector3, head: Vector3, headv: Vector3, glitch: Vector3, nextGlitch: number,
	arms: { Arm }, lastdt: number, weak: { number }, upset: number, sway: Vector3,
	-- lying, falling, getting up: loose points
	limp: number, pts: { Vector3 }?, old: { Vector3 }?, floor: { number }, rest: number, asleep: boolean, rise: number, supine: boolean,
	steps: { { at: Vector3, side: number, weight: number, drag: boolean } }, -- footfalls this frame, for sound and dust
	pose: { [string]: CFrame }, near: boolean, hipw: number, legA: number, legB: number, ankle: number, armA: number, armB: number, scale: number,
	fell: boolean,
	hung: number?, under: number?, -- on a ladder: 0..1, how long it's been stopped there, and how far down it was
	aloft: number?, over: number?, lead: number?, -- in the air: 0..1 as its legs let go, how far its hips are from where they should be, and which foot's in front
	swims: boolean?, laid: number?, change: number?, -- in the water, how flat it's lying in it, and 0..1 how far its legs have got with going from the one to the other
	at: Vector3, -- where it's supposed to be
	sink: number?, -- how fast that's going down a hill (less than nothing) or up one
	sea: number, -- how high the water stands where it is, for a loose body to sink in
	tow: { i: number, at: Vector3 }?, -- something's got it by one of its loose points, and that's where it is
	sunk: number, mired: number, -- how far down in the sand the front half of it is, and its legs
	plunging: boolean, -- it's gone off an edge: there's no floor till it finds one, and it goes where it's supposed to be going
	splash: { at: Vector3, power: number }?, -- it's just gone in
	rods: { Rods.Rod }?, -- a Dowser's fingers, and what they've touched this frame
	taps: { Rods.Tap },
	wall: ((from: Vector3, to: Vector3) -> (Vector3?, Vector3?))?,
}

local Walker = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local GRAV = 32.7
local exp, sin, cos, sqrt, min, max, clamp, abs, pi = math.exp, math.sin, math.cos, math.sqrt, math.min, math.max, math.clamp, math.abs, math.pi

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function heading(yaw: number): Vector3
	return Vector3.new(-sin(yaw), 0, -cos(yaw))
end
local function yawOf(d: Vector3): number
	return math.atan2(-d.X, -d.Z)
end
local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end
local function cap(v: Vector3, m: number): Vector3
	local l = v.Magnitude
	return if l > m then v * (m / l) else v
end

-- point names, in order, for the loose body
local P = { pelvis = 1, hipL = 2, hipR = 3, chest = 4, shL = 5, shR = 6, head = 7, elL = 8, elR = 9, wrL = 10, wrR = 11, knL = 12, knR = 13, anL = 14, anR = 15 }

function Walker.new(rig: Rig.Rig, kind: string, seed: number, at: Vector3, face: Vector3, ground: Ground, known: { [string]: boolean }?): Walker
	local h = rig.home
	local ix = rig.index
	local floor = -rig.floor
	local function len(n: string): number
		return rig.joints[ix[n]].rest.Position.Magnitude
	end
	local yaw = yawOf(face)
	local t = Traits.of(kind, seed, known)
	local right = Vector3.new(cos(yaw), 0, -sin(yaw))
	local function foot(s: number): Foot
		local p = at + right * (t.width / 2 * s)
		local g = ground(p + UP * 3, 8)
		p = if g and g.Y > at.Y - 2.2 then g else p
		return { at = p, normal = UP, yaw = yaw - s * t.toe, from = p, fromYaw = yaw, to = p, toNormal = UP, down = true, left = 0, lift = 0, checked = 0, roll = 0 }
	end
	local hip = h[ix.ThighR].Position
	local w: Walker = {
		rig = rig, t = t, seed = seed, ground = ground, clock = Hash.at(seed, 40) * 100,
		x = at * FLAT, v = Vector3.zero, r = at * FLAT, rv = Vector3.zero, d = Vector3.zero, dv = Vector3.zero, q = Vector3.zero, yaw = yaw, turn = 0, side = 1, st = 0, T = 0.6, walking = false, first = false,
		feet = { foot(-1), foot(1) }, z = 0, vz = 0, lastv = Vector3.zero,
		back = Vector3.zero, backv = Vector3.zero, head = Vector3.zero, headv = Vector3.zero, glitch = Vector3.zero, nextGlitch = 0,
		arms = {}, lastdt = 1 / 60, weak = { 0, 0, 0, 0 }, upset = 0, sway = Vector3.zero,
		limp = 0, pts = nil, old = nil, floor = {}, rest = 0, asleep = false, rise = 0, supine = false,
		steps = {}, pose = {}, near = true, hipw = hip.X, legA = len("CalfR"), legB = len("FootR"), ankle = h[ix.FootR].Position.Y - floor, armA = len("LoArmR"), armB = len("HandR"), scale = (hip.Y - floor) / 3.29,
		fell = false, at = at, sea = -1e3, sunk = 0, mired = 0, plunging = false, splash = nil, rods = if kind == "dowser" then { Rods.new(at), Rods.new(at) } else nil, taps = {}, wall = nil,
	}
	w.z = w.feet[1].at.Y + (w.legA + w.legB + w.ankle) * t.crouch
	for k = 1, 2 do
		local s = if k == 1 then -1 else 1
		local sh = at + UP * 4.6 * w.scale + right * (0.65 * s)
		local e = sh - UP * w.armA
		w.arms[k] = { e = e, w = e - UP * w.armB, pe = e, pw = e - UP * w.armB, limp = 0 }
	end
	return w
end

-- Something hits it. Where: "head", "chest", "belly", "armL", "legR"... push is studs a second for a body of mass 1.
function Walker.shove(w: Walker, where: string, push: Vector3, loosen: number)
	local m = w.t.mass
	if w.t.kind == "stander" then
		loosen = 0 -- there's nothing in it to go loose
	end
	local flat = push * FLAT / m
	w.dv += flat * (if where == "head" then 0.5 elseif string.sub(where, 1, 3) == "arm" then 0.35 else 0.8)
	w.upset = min(1.5, w.upset + flat.Magnitude * 0.06)
	local f, r = heading(w.yaw), Vector3.new(cos(w.yaw), 0, -sin(w.yaw))
	local fwd, side = push:Dot(f) / m, push:Dot(r) / m
	if where == "head" then
		w.headv += Vector3.new(-fwd * 1.5, side * 0.9, -side * 1.3)
		w.backv += Vector3.new(-fwd * 0.28, side * 0.12, -side * 0.25)
	else
		w.backv += Vector3.new(-fwd * 0.5, side * 0.4, -side * 0.45)
		w.headv += Vector3.new(fwd * 0.6, 0, side * 0.5)
	end
	local legL, legR = where == "legL", where == "legR"
	if legL or legR then
		w.weak[if legL then 1 else 2] = min(1, w.weak[if legL then 1 else 2] + loosen)
	end
	for k, a in w.arms do
		local mine = where == (if k == 1 then "armL" else "armR")
		a.limp = min(1, a.limp + (if mine then loosen else loosen * 0.35))
		local kick = push * (if mine then 0.022 else 0.006) / m
		a.pe -= kick
		a.pw -= kick * 1.4
	end
	if w.pts and w.old then
		local i = P[(if where == "legL" then "knL" elseif where == "legR" then "knR" elseif where == "armL" then "elL" elseif where == "armR" then "elR" elseif where == "belly" then "pelvis" else where)]
		if i then
			w.old[i] -= push * 0.016
			w.asleep, w.rest = false, 0
		end
	end
end

-- A boot, t seconds after it leaves the floor: up, straight down onto something at `at`, and back. Returns where the sole
-- is and how far the toe's tipped up. Yours and your friends' go the same way.
Walker.STAMP = 0.3 -- it lands
Walker.STAMPED = 0.68 -- it's back
-- How far round each hand is in what it does at the line, 0 to 1. No two of them keep the same time
function Walker.beat(w: Walker, k: number): number
	return (w.clock * (0.34 + 0.14 * Hash.at(w.seed, 88)) + (if k == 1 then 0 else 0.5)) % 1
end

function Walker.boot(t: number, from: Vector3, at: Vector3, fwd: Vector3, back: Vector3): (Vector3, number)
	local high = at + UP * 2.2 - fwd * 0.5
	local on = at + UP * 0.12 - fwd * 0.25
	if t < 0.2 then
		local u = smooth(t / 0.2)
		return from:Lerp(high, u) + UP * (0.25 * sin(pi * u)), 0.4 * u
	elseif t < Walker.STAMP then
		local u = (t - 0.2) / (Walker.STAMP - 0.2)
		return high:Lerp(on, u * u), 0.4 * (1 - u)
	elseif t < 0.44 then
		return on, 0
	end
	local u = smooth((t - 0.44) / (Walker.STAMPED - 0.44))
	return on:Lerp(back, u) + UP * (0.5 * sin(pi * u)), -0.35 * sin(pi * u)
end

-- Something heavy comes down on it where it lies: what's underneath gives, and everything round about jumps
function Walker.thump(w: Walker, at: Vector3, power: number)
	local pts, old = w.pts, w.old
	if not pts or not old then
		return
	end
	for i = 1, 15 do
		local d = pts[i] - at
		local k = sin(pi * clamp(d.Magnitude / 3.6, 0, 1)) * power
		local out = d * FLAT
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.zero
		old[i] -= UP * (0.075 * k) + out * (0.035 * k)
	end
	w.asleep, w.rest = false, 0
end

-- Lets go of everything: it falls where it stands. rise brings it back up.
function Walker.drop(w: Walker, push: Vector3?)
	if w.pts then
		w.rise = 0
		w.asleep = false
		return
	end
	local p = w.pose
	if not p.Pelvis then
		return
	end
	local pts, old = {}, {}
	local wr = w.rig.world
	local ix = w.rig.index
	local names = { "Pelvis", "ThighL", "ThighR", "Neck", "UpArmL", "UpArmR", "Head", "LoArmL", "LoArmR", "HandL", "HandR", "CalfL", "CalfR", "FootL", "FootR" }
	local kick = (push or Vector3.zero) / w.t.mass
	for i, n in names do
		local at = wr[ix[n]].Position
		if n == "Head" then
			at += wr[ix[n]].YVector * 0.3
		end
		pts[i] = at
		local high = clamp((at.Y - w.feet[1].at.Y) / 5, 0, 1)
		local jig = Vector3.new(Hash.at(w.seed, i, 1) - 0.5, 0, Hash.at(w.seed, i, 2) - 0.5) * 1.2
		old[i] = at - (w.v * (0.5 + 0.7 * high) + kick * (0.2 + high) + jig) / 60
	end
	w.pts, w.old = pts, old
	w.floor = {}
	w.rest, w.asleep, w.rise = 0, false, 0
	w.limp = 1
end

-- How it gets off the floor, in stages: up onto its hands and knees (or sat up, if it's on its back), then folded over
-- its feet with the head still hanging, then however it stands. Across, up, and along the way it's facing.
local ALL_FOURS = {
	0, 1.7, -0.5, -0.39, 1.62, -0.5, 0.39, 1.62, -0.5, 0, 1.95, 1.25, -0.63, 1.8, 1.08, 0.63, 1.8, 1.08, 0, 1.62, 1.8, -0.82, 1.05, 0.9, 0.82, 1.05, 0.9, -0.74, 0.2, 1.15, 0.74, 0.2, 1.15,
	-0.45, 0.3, -0.3, 0.45, 0.3, -0.3, -0.42, 0.24, -1.8, 0.42, 0.24, -1.8,
}
local SAT_UP = {
	0, 0.48, -0.9, -0.39, 0.45, -0.85, 0.39, 0.45, -0.85, 0, 2.2, -1.5, -0.63, 2.02, -1.5, 0.63, 2.02, -1.5, 0, 2.6, -1.05, -0.9, 1.25, -1.85, 0.9, 1.25, -1.85, -0.85, 0.2, -2.1, 0.85, 0.2, -2.1,
	-0.5, 1.45, 0, 0.5, 1.45, 0, -0.4, 0.25, 0.3, 0.4, 0.25, 0.3,
}
local FOLDED = {
	0, 1.85, -0.6, -0.39, 1.78, -0.55, 0.39, 1.78, -0.55, 0, 2.55, 1.1, -0.63, 2.35, 1, 0.63, 2.35, 1, 0, 2.1, 1.5, -0.78, 1.5, 1.05, 0.78, 1.5, 1.05, -0.7, 0.65, 1.2, 0.7, 0.65, 1.2,
	-0.52, 1.5, 0.75, 0.52, 1.5, 0.75, -0.4, 0.25, 0, 0.4, 0.25, 0,
}
-- when each point goes from one stage to the next, later than the hips: the back unrolls, and the head comes up last
local LATE = { 0, 0, 0, 0.07, 0.07, 0.07, 0.2, 0.1, 0.1, 0.14, 0.14, 0, 0, 0, 0 }

-- What's underfoot at a place, for a body that's supposed to be standing at `level` some way off. Where planks are
-- missing from a bridge there's nothing to stand on for a long way down: it goes over the gap, not through it
-- Flat on its front with its arms out ahead: across, up and along, from under its neck
local PRONE = {
	0, 0.44, -1.92, -0.39, 0.42, -1.98, 0.39, 0.42, -1.98, 0, 0.47, 0, -0.62, 0.42, -0.36, 0.62, 0.42, -0.36, 0, 0.52, 0.62, -1.08, 0.3, 0.25, 1.08, 0.3, 0.25, -0.82, 0.2, 1.05, 0.82, 0.2, 1.05,
	-0.46, 0.28, -3.44, 0.46, 0.28, -3.44, -0.42, 0.24, -4.95, 0.42, 0.24, -4.95,
}

-- It never was on its feet: it's lying there, this far down in whatever it's lying in
function Walker.lie(w: Walker, at: Vector3, face: Vector3, depth: number)
	local right = Vector3.new(-face.Z, 0, face.X)
	local pts, floor = {}, {}
	for i = 1, 15 do
		local k = i * 3 - 2
		pts[i] = at + (right * PRONE[k] + UP * PRONE[k + 1] + face * PRONE[k + 2]) * w.scale - UP * depth
		floor[i] = at.Y
	end
	w.pts, w.old, w.floor = pts, table.clone(pts), floor
	w.rest, w.asleep, w.rise, w.limp = 0, false, 0, 1
	w.sunk, w.mired, w.at, w.yaw = depth, depth, at, yawOf(face)
	w.r, w.x = at * FLAT, at * FLAT
end

local function footing(w: Walker, p: Vector3, level: number, slack: number): (Vector3, Vector3)
	local g, n = w.ground(p, 7)
	if g and g.Y > level - slack then
		return g, n or UP
	end
	return Vector3.new(p.X, level, p.Z), UP
end

function Walker.getUp(w: Walker, home: Vector3?)
	if w.pts and w.rise == 0 then
		w.rise = 0.001
		w.asleep = false
		-- which way up is it? It rises facing the way its own body says, and turns to you afterwards
		local pts = w.pts :: { Vector3 }
		local spine = pts[4] - pts[1]
		local front = spine:Cross(pts[3] - pts[2])
		front = if front.Magnitude > 1e-3 then front.Unit else -UP
		w.supine = front.Y > 0.35
		local f = (if abs(front.Y) < 0.35 then front elseif w.supine then -spine else spine) * FLAT
		f = if f.Magnitude > 0.05 then f.Unit else heading(w.yaw)
		w.yaw, w.turn = yawOf(f), 0
		local at = pts[1] + f * (if w.supine then 0.9 else 0.6) * w.scale
		if home then
			at += cap((home - at) * FLAT, 1.1) -- and toward where it's supposed to be
		end
		w.x, w.v, w.r, w.rv, w.d, w.dv, w.q = at * FLAT, Vector3.zero, at * FLAT, Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
		local level = if home then home.Y else at.Y - 0.4
		local y = footing(w, at + UP * 1.2, level, 2.4).Y
		local right = Vector3.new(cos(w.yaw), 0, -sin(w.yaw))
		for k, f in w.feet do
			local p = at * FLAT + right * (w.t.width / 2 * (if k == 1 then -1 else 1)) + UP * y
			f.at = footing(w, p + UP * 1.5, y, 1.6)
			f.normal, f.down, f.left, f.roll = UP, true, 0, 0
		end
		w.z, w.vz = y + (w.legA + w.legB + w.ankle) * w.t.crouch, 0
		w.walking = false
	end
end

local LINKS = { -- pairs held at their standing distance; the last number is how rigid
	{ 1, 2, 1 }, { 1, 3, 1 }, { 2, 3, 1 }, { 1, 4, 1 }, { 4, 5, 1 }, { 4, 6, 1 }, { 5, 6, 1 }, { 5, 2, 0.7 }, { 6, 3, 0.7 }, { 5, 3, 0.7 }, { 6, 2, 0.7 }, { 4, 7, 1 }, { 7, 5, 0.25 }, { 7, 6, 0.25 },
	{ 5, 8, 1 }, { 8, 10, 1 }, { 6, 9, 1 }, { 9, 11, 1 }, { 2, 12, 1 }, { 12, 14, 1 }, { 3, 13, 1 }, { 13, 15, 1 },
}
local THICK = { 0.42, 0.4, 0.4, 0.45, 0.35, 0.35, 0.38, 0.2, 0.2, 0.16, 0.16, 0.26, 0.26, 0.2, 0.2 }

local function length(w: Walker, i: number, j: number): number
	local h, ix = w.rig.home, w.rig.index
	local names = { "Pelvis", "ThighL", "ThighR", "Neck", "UpArmL", "UpArmR", "Head", "LoArmL", "LoArmR", "HandL", "HandR", "CalfL", "CalfR", "FootL", "FootR" }
	local function at(k: number): Vector3
		local c = h[ix[names[k]]]
		return if k == 7 then c.Position + c.YVector * 0.3 else c.Position
	end
	return (at(i) - at(j)).Magnitude
end

-- The loose body: points on sticks, with whatever muscle is left pulling them toward standing (or, with `pull`, toward
-- wherever some of them are wanted)
local function tumble(w: Walker, dt: number, want: { [number]: Vector3 }?, pull: number?)
	local pts, old = w.pts :: { Vector3 }, w.old :: { Vector3 }
	local n = clamp(math.round(dt * 60), 1, 3)
	local h = 1 / 60
	local fwd = heading(w.yaw)
	local lens = (w :: any).lens
	if not lens then
		lens = {}
		for i, l in LINKS do
			lens[i] = length(w, l[1], l[2])
		end;
		(w :: any).lens = lens
	end
	-- where the floor is under a few of the points each frame
	local tick = ((w :: any).tick or 0) + 1;
	(w :: any).tick = tick
	local over = Vector3.zero
	if w.plunging then
		for i = 1 + tick % 2, 15, 2 do
			local g = w.ground(pts[i] + UP * 0.6, 50)
			w.floor[i] = if g then g.Y else -1e4
		end
		over = (w.at - pts[1]) * FLAT
	else
		for i = 1 + tick % 4, 15, 4 do
			w.floor[i] = footing(w, pts[i] + UP * (1.2 + max(w.sunk, w.mired)), w.at.Y, 1.6 + 0.9 * ((pts[i] - w.at) * FLAT).Magnitude).Y
		end
	end
	local sea = w.sea
	if pts[1].Y > sea and pts[1].Y + (pts[1].Y - old[1].Y) * (n + 0.5) <= sea and old[1].Y - pts[1].Y > 0.1 then
		w.splash = { at = Vector3.new(pts[1].X, sea, pts[1].Z), power = clamp((old[1].Y - pts[1].Y) * 60 / 26, 0.3, 1) }
	end
	local moving = 0
	local tow = w.tow
	-- weak to begin with, and some of them give way on the first try
	local r = w.rise
	local effort = smooth(r / 0.12) * (0.075 + 0.34 * smooth((r - 0.55) / 0.45))
	if w.t.kind ~= "person" and Hash.at(w.seed, 71) < 0.45 then
		effort *= 1 - 0.9 * sin(pi * clamp((r - 0.15) / 0.15, 0, 1))
	end
	effort = pull or effort
	for _ = 1, n do
		for i = 1, 15 do
			local p = pts[i]
			local wet = p.Y < sea
			local v = (p - old[i]) * (if wet then 0.9 else 0.985)
			old[i] = p
			if v.Magnitude > 1.2 then
				v = v.Unit * 1.2
			end
			-- in the water it goes down slowly, whatever it weighs, and its arms come up after it
			p += v + over * 0.05 - UP * (GRAV * 1.25 * h * h * (if wet then (if i >= 8 and i <= 11 then 0.09 else 0.2) else 1))
			local to = if want then want[i] else nil
			if to then
				p += (to - p) * effort
				old[i] = old[i]:Lerp(p, 0.3)
			end
			pts[i] = p
		end
		for _ = 1, 4 do
			for i, l in LINKS do
				local a, b = pts[l[1]], pts[l[2]]
				local d = b - a
				local m = d.Magnitude
				if m > 1e-4 then
					local e = d * ((m - lens[i]) / m * 0.5 * l[3])
					pts[l[1]] = a + e
					pts[l[2]] = b - e
				end
			end
			if tow then
				local d = tow.at - pts[tow.i]
				pts[tow.i] += if d.Magnitude > 0.5 then d.Unit * 0.5 else d
				old[tow.i] = pts[tow.i]
			end
			for i = 1, 15 do
				local f = (w.floor[i] or w.floor[1] or -1e4) - (if i >= 12 then w.mired else w.sunk)
				local p = pts[i]
				local y = f + THICK[i]
				if p.Y < y then
					local o = old[i]
					pts[i] = Vector3.new(p.X, y, p.Z)
					-- the ground holds on
					old[i] = Vector3.new(o.X + (p.X - o.X) * 0.55, y - (y - o.Y) * 0.1, o.Z + (p.Z - o.Z) * 0.55)
				end
			end
		end
		-- knees fold forward, elbows back, and neither goes the other way
		local across = pts[3] - pts[2]
		local f = (pts[4] - pts[1]):Cross(across)
		f = if f.Magnitude > 1e-3 then f.Unit else fwd
		for k = 0, 1 do
			local mid = (pts[2 + k] + pts[14 + k]) / 2
			local o = (pts[12 + k] - mid):Dot(f)
			if o < 0.05 then
				pts[12 + k] += f * min(0.12, 0.05 - o)
			end
			local arm = (pts[5 + k] + pts[10 + k]) / 2
			local q = (pts[8 + k] - arm):Dot(f)
			if q > -0.03 then
				pts[8 + k] -= f * min(0.1, q + 0.03)
			end
		end
		for i = 1, 15, 3 do
			moving = max(moving, (pts[i] - old[i]).Magnitude)
		end
	end
	w.rest = if tow then 0 elseif moving < 0.012 then w.rest + dt else 0
	if w.rest > 0.8 and not want then
		w.asleep = true
	end
end

-- Dragging itself along: one arm out ahead while the other hauls, its head up to see where it's going, and everything from
-- the ribs down left to follow
local function hauled(w: Walker, goal: Goal, c: Crawl): { [number]: Vector3 }
	local f, s = goal.face, w.scale
	local r = Vector3.new(-f.Z, 0, f.X)
	local at = footing(w, goal.pos + UP * 1.2, goal.pos.Y, 1.6)
	local to: { [number]: Vector3 } = {}
	local neck = at + (f * -0.3 + r * (0.1 * sin(c.u * 2 * pi)) + UP * 0.95) * s
	to[4] = neck
	to[7] = at + (f * 0.25 + UP * 1.35) * s
	for k = 0, 1 do
		local side = if k == 0 then -1 else 1
		local q = (c.u + 0.5 * k) % 1
		local out, lift
		if q < 0.4 then
			out = 0.3 + 1.6 * smooth(q / 0.4)
			lift = 0.32 * sin(pi * q / 0.4)
		else
			out, lift = 1.9 - 1.6 * (q - 0.4) / 0.6, 0
		end
		local shoulder = neck + (r * (0.6 * side) + f * (0.12 * (out - 1.1)) - UP * 0.1) * s
		local hand = at + (f * out + r * (0.62 * side) + UP * (0.17 + lift)) * s
		to[5 + k] = shoulder
		to[10 + k] = hand
		to[8 + k] = (shoulder + hand) / 2 + (r * (0.45 * side) + UP * 0.12) * s
	end
	return to
end

-- The same thing by something that's never going to get up again and doesn't need to: flat as it can lie, elbows higher
-- than its back, and one arm a long way out ahead of it before it brings itself up to that
local function creeping(w: Walker, goal: Goal, c: Crawl): { [number]: Vector3 }
	local f, s = goal.face, w.scale
	local r = Vector3.new(-f.Z, 0, f.X)
	local at = footing(w, goal.pos + UP * (1.2 + w.sunk), goal.pos.Y, 1.6) - UP * w.sunk
	local bite, fling = c.bite or 0, c.fling or 0
	local grab, side = c.grab, c.side or 2
	local to: { [number]: Vector3 } = {}
	local wag = sin(c.u * 2 * pi)
	local neck = at + (f * (0.12 * abs(wag)) + r * (0.17 * wag) + UP * (0.7 + 0.16 * fling)) * s
	-- chin up: it's after you, not the sand
	local head = neck + (f * 0.1 + UP * 0.6 + r * (0.14 * wag)) * s
	if grab then
		-- up at whoever's on the other end of that, and then down at the leg
		neck = at + (f * (0.02 + 0.55 * bite) + UP * (0.95 + 0.2 * bite)) * s
		head = neck + (f * (0.02 + 0.55 * bite) + UP * (0.6 - 0.42 * bite) + r * (0.13 * sin(w.clock * 4.3) * (1 - bite))) * s
	end
	to[4], to[7] = neck, head
	for k = 0, 1 do
		local sd = if k == 0 then -1 else 1
		local q = (c.u + 0.5 * k) % 1
		local out, lift
		if q < 0.36 then
			out = 0.35 + 1.75 * smooth(q / 0.36)
			lift = 0.62 * sin(pi * q / 0.36)
		else
			out, lift = 2.1 - 1.75 * (q - 0.36) / 0.64, 0
		end
		local wide = 0.72 - 0.16 * abs(out - 1.2)
		if fling > 0 and not grab then
			-- both hands, as far as they'll go
			out, lift = out + (2.15 - out) * fling, lift + (0.55 - lift) * fling * (1 - 0.6 * fling)
			wide += (0.3 - wide) * fling
		end
		local shoulder = neck + (r * (0.6 * sd) + f * (0.16 * (out - 1.2)) - UP * 0.06) * s
		local hand = at + (f * out + r * (wide * sd) + UP * (0.17 + lift)) * s
		if grab then
			if k + 1 == side then
				hand = grab
				shoulder = neck + (r * (0.55 * sd) + f * 0.3 - UP * 0.02) * s
			else
				-- the other's after more of you than that
				local claw = 0.5 + 0.5 * sin(w.clock * 6.5)
				hand = grab + r * (0.52 * sd) + UP * (0.25 + 0.75 * claw) - f * (0.25 - 0.2 * claw)
			end
		end
		to[5 + k] = shoulder
		to[10 + k] = hand
		to[8 + k] = (shoulder + hand) / 2 + (r * (0.5 * sd) + UP * (if grab and k + 1 == side then 0.16 else 0.5)) * s
	end
	return to
end

-- Hangs the skeleton on the loose points
local function hang(w: Walker, fist: { number }?, grip: number?)
	local p = w.pts :: { Vector3 }
	local rig, ix = w.rig, w.rig.index
	local across = p[3] - p[2]
	local up = p[4] - p[1]
	local x = across.Unit
	local z = x:Cross(up)
	z = if z.Magnitude > 1e-3 then z.Unit else Vector3.zAxis
	local pelvis = CFrame.fromMatrix(p[1], x, z:Cross(x), z)
	rig.mesh.CFrame = pelvis * rig.home[ix.Pelvis]:Inverse()
	-- the pelvis's own rest frame leans; keep that lean
	local tip = rig.home[ix.Pelvis].Rotation
	Rig.put(rig, ix.Pelvis, pelvis * tip)
	local sx = (p[6] - p[5])
	sx = if sx.Magnitude > 1e-3 then sx.Unit else x
	local sz = sx:Cross(up)
	sz = if sz.Magnitude > 1e-3 then sz.Unit else z
	local chest = CFrame.fromMatrix(Vector3.zero, sx, sz:Cross(sx), sz)
	local mid = pelvis.Rotation:Lerp(chest, 0.5)
	local spineAt = (rig.world[ix.Pelvis] * rig.joints[ix.Spine].rest).Position
	Rig.put(rig, ix.Spine, CFrame.new(spineAt) * mid * rig.home[ix.Spine].Rotation)
	local chestAt = (rig.world[ix.Spine] * rig.joints[ix.Chest].rest).Position
	Rig.put(rig, ix.Chest, CFrame.new(chestAt) * chest * rig.home[ix.Chest].Rotation)
	Rig.carry(rig, ix.Neck)
	local n = rig.world[ix.Neck].Position
	local hy = (p[7] - n)
	hy = if hy.Magnitude > 1e-3 then hy.Unit else UP
	local hx = (sx - hy * sx:Dot(hy)).Unit
	local headAt = (rig.world[ix.Neck] * rig.joints[ix.Head].rest).Position
	Rig.put(rig, ix.Head, CFrame.fromMatrix(headAt, hx, hy, hx:Cross(hy)))
	Rig.carry(rig, ix.Jaw, CFrame.Angles(-0.35, 0, 0))
	for k = 0, 1 do
		local s = if k == 0 then "L" else "R"
		Rig.carry(rig, ix["Clav" .. s])
		local a, e, h = p[5 + k], p[8 + k], p[10 + k]
		local fold = -((e - (a + h) / 2) - UP * 0.001)
		fold = if fold.Magnitude > 0.05 then fold else -sz
		Rig.put(rig, ix["UpArm" .. s], Rig.aim(a, e, fold))
		Rig.put(rig, ix["LoArm" .. s], Rig.aim(e, h, fold))
		if grip == k + 1 then
			-- thumb up, and all the way round it
			Rig.carry(rig, ix["Hand" .. s], CFrame.Angles(0.1, if k == 1 then 1.45 else -1.45, 0))
		else
			Rig.carry(rig, ix["Hand" .. s], CFrame.Angles(if fist then -0.3 else 0.35, 0, 0))
		end
		local shut = if fist then fist[k + 1] else 0.5
		Rig.carry(rig, ix["Fing" .. s .. "1"], CFrame.Angles(shut, 0, 0))
		Rig.carry(rig, ix["Fing" .. s .. "2"], CFrame.Angles(shut * 1.2, 0, 0))
		Rig.carry(rig, ix["Thumb" .. s .. "1"], if grip == k + 1 then CFrame.Angles(0.5, 0, 0) else nil)
		Rig.carry(rig, ix["Thumb" .. s .. "2"], if grip == k + 1 then CFrame.Angles(0.7, 0, 0) else nil)
		local hp, kn, an = p[2 + k], p[12 + k], p[14 + k]
		local f = (kn - (hp + an) / 2)
		f = if f.Magnitude > 0.05 then f else -z
		Rig.put(rig, ix["Thigh" .. s], Rig.aim(hp, kn, f))
		Rig.put(rig, ix["Calf" .. s], Rig.aim(kn, an, f))
		Rig.carry(rig, ix["Foot" .. s], CFrame.Angles(-0.35, 0, 0))
	end
	w.pose.Pelvis = pelvis
	w.pose.Chest = rig.world[ix.Chest]
	w.pose.Head = rig.world[ix.Head]
end

-- Something it still has hold of, once it's down: whatever way the hand has fallen, the thing lies along the ground
function Walker.lay(at: CFrame, much: number): CFrame
	local y = at.YVector
	local flat = y * FLAT
	flat = if flat.Magnitude > 0.05 then flat.Unit else at.ZVector * FLAT
	if much <= 0 or flat.Magnitude < 0.05 then
		return at
	end
	return at:Lerp(CFrame.fromMatrix(at.Position, flat:Cross(UP), flat, flat:Cross(UP):Cross(flat)), much)
end

local function land(w: Walker, k: number, weight: number)
	local f = w.feet[k]
	f.at, f.normal, f.down, f.roll = f.to, f.toNormal, true, 0
	f.set = nil -- (it can be off again before anybody's seen it land)
	table.insert(w.steps, { at = f.at, side = k, weight = weight, drag = k == w.t.bad and w.t.drag > 0.45 })
end

function Walker.step(w: Walker, dt: number, goal: Goal, near: boolean)
	table.clear(w.steps)
	table.clear(w.taps)
	w.near = near
	local sink = w.sink or 0
	sink += ((goal.pos.Y - w.at.Y) / max(dt, 1 / 240) - sink) * min(1, dt * 25)
	w.sink, w.at = sink, goal.pos
	w.clock += dt
	local t = w.t
	local pushed = dt
	local crawl = goal.crawl
	if crawl then
		w.asleep, w.rest = false, 0
	end
	if w.asleep then
		return
	end
	local mood = goal.mood
	local goalAt, goalVel = goal.pos, goal.vel
	if w.pts and w.rise > 0 and w.rise < 0.95 then
		-- one thing at a time: up first, then off
		goalAt, goalVel = Vector3.new(w.r.X, goal.pos.Y, w.r.Z), Vector3.zero
	end
	local clock = w.clock
	local scale = w.scale

	-- 1. The weight ------------------------------------------------------------------------------------
	-- An undisturbed walk rides exactly over where the server has it, swaying onto each foot and hurrying off it the
	-- way an upside-down pendulum does. Anything that upsets it lives in `d`, which really does topple: each new foot
	-- goes where that topple will be caught, and if it can't reach, the next one has to be quicker.
	local full = w.legA + w.legB + w.ankle
	local away = (goalAt - w.r) * FLAT
	if away.Magnitude > 14 or abs(w.z - goalAt.Y - full * t.crouch) > 4.5 then -- lost it entirely; start again where the server has it
		w.r, w.rv, w.d, w.dv, w.q = goalAt * FLAT, goalVel * FLAT, Vector3.zero, Vector3.zero, Vector3.zero
		for k, f in w.feet do
			local p = goalAt + Vector3.new(cos(w.yaw), 0, -sin(w.yaw)) * (t.width / 2 * (if k == 1 then -1 else 1))
			f.at = footing(w, p + UP * 1.5, goalAt.Y, 2.2)
			f.down = true
		end
		w.z, w.vz = goalAt.Y + full * t.crouch, 0
		w.walking = false
	end
	local target = goalAt * FLAT + goalVel * FLAT * 0.08
	-- never let it get away from where it really is, however fast it's said to be going
	w.rv += (goalVel * FLAT + cap((target - w.r) * 3.2, 5 + goalVel.Magnitude) - w.rv) * min(1, dt * 9)
	w.r += w.rv * dt
	local want = w.rv
	local speed = want.Magnitude
	w.upset = max(0, w.upset - dt * 0.9)
	for k = 1, 2 do
		w.weak[k] = max(0, w.weak[k] - dt * 0.8)
	end

	-- facing: turns with the feet, not on the spot
	local turnTo = wrap(yawOf(goal.face) - w.yaw)
	if w.pts and w.rise > 0 then
		turnTo *= smooth((w.rise - 0.7) / 0.4)
	end
	local living = t.kind == "person"
	local wooden = t.kind == "stander"
	local rooted = mood == "root"
	local turnCap = (if t.kind == "doorman" then 1.3 elseif t.kind == "resident" then 2.6 elseif t.kind == "crusted" then 2 elseif living then 14 elseif wooden then 3.2 else 5.5) * (if w.walking then 1 else 0.7)
	w.turn += (clamp(turnTo * (if living then 11 else 5), -turnCap, turnCap) - w.turn) * min(1, dt * (if living then 16 else 7))
	w.yaw = wrap(w.yaw + w.turn * dt)
	local fwd = heading(w.yaw)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local along = if speed > 0.4 then want.Unit else fwd

	local a, b = w.feet[1], w.feet[2]
	-- how long a step should take
	local T = (0.22 + 0.68 * exp(-speed / 6.5)) * t.pace
	local beat = goal.beat
	if beat then
		-- a little longer or a little shorter, till its feet come down when everybody else's do. (From one left foot to the next
		-- is 2. The one it stands on's the one that's just come down)
		local out = (beat.at - (w.side - 1 + w.st) + 1) % 2 - 1
		T = beat.secs / (1 + clamp(out * 1.7, -0.36, 0.5))
	end
	-- how fast it topples. A slow, heavy step is a controlled one: the foot steers the weight and it topples slower
	local w0 = min(sqrt(GRAV / (full * 0.94)), 1.65 / max(T, 0.2))
	if t.bad > 0 and not beat then
		T *= if w.side == t.bad then 1 - t.limp * 0.55 else 1 + t.limp * 0.35
	end
	local tip = w.d + w.dv / w0
	T *= 1 - 0.45 * clamp(tip.Magnitude / (1.6 * scale), 0, 1)
	if w.first then
		-- off from a standstill: its weight's over that foot already, so it only has it for half as long
		T *= 1 - 0.42 * clamp(speed / 1.4, 0, 1)
	end
	if living and speed > 0.4 then
		-- nobody goes sideways in strides as long as they take forwards. It's that or the splits
		T *= 1 - 0.42 * abs(along:Dot(right)) * clamp(speed / 5, 0, 1)
	end
	w.T = T
	local sway = Vector3.zero
	local reach = (1.45 + min(speed, 16) * 0.05) * scale

	if w.aloft and not goal.air then
		-- down: both feet under it, and the knees take what it came down with (its hips are still going)
		for k, f in w.feet do
			local p = (w.x + (f.off or Vector3.zero)) * FLAT
			f.at, f.normal = footing(w, p + UP * (goalAt.Y + 1.2), goalAt.Y, 1.6)
			f.yaw, f.down, f.roll, f.set, f.off = w.yaw, true, 0, nil, nil
		end
		table.insert(w.steps, { at = w.feet[w.lead or 1].at, side = w.lead or 1, weight = clamp(0.5 + abs(w.vz) * 0.05, 0.5, 1.4), drag = false })
		w.aloft, w.over, w.lead = nil, nil, nil
	end
	if w.swims and not goal.kick then
		-- there's a bottom again: it stands up on that, with its feet under it, and not on wherever they'd got to behind it
		for k, f in w.feet do
			local p = w.r + right * ((if k == 1 then -1 else 1) * t.width * scale * 0.5)
			f.at, f.normal = footing(w, p + UP * (goalAt.Y + 1.2), goalAt.Y, 1.6)
			f.yaw, f.down, f.roll = w.yaw, true, 0
		end
		w.swims, w.change = nil, 0
	end
	if not w.walking then
		local mid = (a.at + b.at) / 2 * FLAT
		local slow = clock * (0.23 + 0.2 * t.twitch)
		local drift = right * (Hash.wander(slow, w.seed) * 0.26) + fwd * (Hash.wander(slow * 0.8, w.seed + 7) * 0.2)
		if mood == "attack" and goal.hit then
			-- rock back, then throw everything forward
			drift += fwd * (if goal.hit > 0 then -0.55 * smooth(1 - goal.hit / 0.5) else 1.3 * exp(goal.hit * 4))
		elseif mood == "bash" and goal.hit then
			drift += fwd * (if goal.hit > 0 then -0.35 * smooth(1 - goal.hit / 0.35) else 0.7 * exp(goal.hit * 5))
		end
		if rooted then
			drift = (goal.sway or Vector3.zero) * (full * 0.95)
		end
		-- ankles alone can hold a small upset
		w.d, w.dv = Spring.vec(w.d, w.dv, drift, if rooted then 2.6 else 0.95, 0.7, dt)
		w.sway = w.sway:Lerp(mid - w.r, min(1, dt * 3))
		local twisted = abs(wrap(w.yaw - (a.yaw + b.yaw) / 2))
		if speed > 0.4 or tip.Magnitude > 0.95 * scale or (w.r - mid).Magnitude > 0.8 * scale or (twisted > 0.6 and abs(w.turn) > 0.2) or (rooted and ((a.at - b.at) * FLAT).Magnitude > 1.05 * scale) then
			w.walking = true
			-- stand on the foot that's further the way it's going, unless it's already lifting off
			local dir = if tip.Magnitude > 0.95 * scale then tip.Unit elseif speed > 0.4 then want.Unit else right * (if w.turn > 0 then -1 else 1)
			w.side = if (a.at - b.at):Dot(dir) > 0 then 1 else 2
			w.st, w.q, w.first = 0, cap(tip, 1.2 * scale), true -- both feet were holding it, so it starts out caught
			local f = w.feet[3 - w.side]
			f.down, f.from, f.fromYaw, f.left, f.checked, f.to = false, f.at, f.yaw, 0, 0, f.at
		end
	end

	local swing, stance = w.feet[3 - w.side], w.feet[w.side]
	if w.walking then
		w.st = min(1, w.st + dt / T)
		local u = w.st
		-- the upset topples about the foot that's meant to be catching it
		local wt = w0 * dt
		local e1, e2 = exp(wt), exp(-wt)
		local ch, sh = (e1 + e2) / 2, (e1 - e2) / 2
		local rel = w.d - w.q
		local nd = w.q + rel * ch + w.dv * (sh / w0)
		local calm = exp(-dt * 0.9)
		w.dv = (rel * (w0 * sh) + w.dv * ch) * calm
		w.d = nd * calm
		w.q *= calm
		tip = w.d + w.dv / w0
		-- past this no foot could catch it. Whether it goes down is the server's to say; until then it scrambles
		local most = 1.55 * scale
		if tip.Magnitude > most then
			w.fell = tip.Magnitude > most * 1.6
			local k = most / tip.Magnitude
			w.d *= k
			w.dv *= k
			tip *= k
		end
		local left = (1 - u) * T
		local s = if w.side == 1 then 1 else -1 -- the swinging foot is the right one when standing on the left
		local tipEnd = w.q + (tip - w.q) * exp(w0 * left)
		local E = exp(w0 * T)
		local catch = cap(tipEnd * (1 + 1 / (E - 1)), 1.75 * scale)
		local ahead = want * (T * 0.5)
		if ahead.Magnitude > reach then
			ahead = ahead.Unit * reach
		end
		local spot = w.r + want * left + ahead + right * (s * (if rooted then 0.12 else t.width) * scale * 0.5) + catch
		-- a foot never lands across the other
		local lat = (spot - stance.at):Dot(right) * s
		-- (somebody going sideways with their wits about them puts one over the other, or they'd both be left behind)
		local least = if rooted then 0.12 elseif living then (0.3 - 1.1 * abs(along:Dot(right)) * clamp(speed / 5, 0, 1)) * scale else 0.3 * scale
		if lat < least then
			spot += right * (s * (least - lat))
		end
		if swing.checked == 0 or (swing.checked == 1 and u > 0.55) or (swing.checked == 2 and u > 0.82 and swing.to.Y < goalAt.Y - 1.2) then
			swing.checked += 1
			-- it steps on what it could step on from where the floor really is: slopes, sills and rubble, but not the
			-- furniture, or it would go up a dresser one foot at a time and come out on the roof
			local out = ((spot - goalAt) * FLAT).Magnitude
			local from = max(min(w.z - w.ankle * 0.5, goalAt.Y + 1.5 + 0.9 * out), goalAt.Y + 0.5)
			local thought = swing.to.Y
			-- (running down a bank the ground's a long way below where it is now by the time it's there. Looked for too near, there
			-- wasn't any, and it ran on down through the air)
			local level = goalAt.Y + clamp(sink, -1.2 * speed, 0) * (left + T * 0.5)
			swing.to, swing.toNormal = footing(w, spot * FLAT + UP * from, level, 1.3 + 0.6 * out)
			-- it's a step up from where it thought, or down, and it's got the rest of the way to get there in
			if swing.checked == 1 then
				swing.hop, swing.hopAt = 0, 0
			else
				local was, at = swing.hop or 0, swing.hopAt or 0
				swing.hop, swing.hopAt = thought + was * (1 - smooth((u - at) / max(1e-3, 1 - at))) - swing.to.Y, min(u, 0.999)
			end
		end
		swing.to = Vector3.new(spot.X, swing.to.Y, spot.Z)
		swing.left = u
		-- swaying onto the foot, and hurrying off it
		local half = w0 * T / 2
		local ph = w0 * (u - 0.5) * T
		local ce, se = (exp(half) + exp(-half)) / 2, (exp(half) - exp(-half)) / 2
		local cp, sp = (exp(ph) + exp(-ph)) / 2, (exp(ph) - exp(-ph)) / 2
		local lurch = if w.side == t.bad then 1 + t.limp * 1.6 else 1
		local onto = right * (-s * t.width * scale * 0.62 * lurch * (1 - cp / ce))
		local hurry = want * (T * 0.5 * (sp / se - (2 * u - 1)) * 0.8)
		sway = onto + hurry
		w.sway = w.sway:Lerp(Vector3.zero, min(1, dt * 5))
		if u >= 1 then
			land(w, 3 - w.side, clamp(0.35 + speed * 0.05 + abs(w.vz) * 0.05, 0.2, 1.4))
			swing.yaw = w.yaw + (if w.side == 1 then -t.toe else t.toe)
			w.q, w.first = catch, false
			if speed < 0.4 and goalVel.Magnitude < 0.3 and tip.Magnitude < 0.5 * scale and abs(turnTo) < 0.45 and ((a.at + b.at) / 2 * FLAT - w.r).Magnitude < 0.75 * scale then
				w.walking = false
				w.sway = Vector3.zero
			else
				w.side = 3 - w.side
				w.st = 0
				local f = w.feet[3 - w.side]
				f.from, f.fromYaw, f.down, f.left, f.checked, f.to = f.at, f.yaw, false, 0, 0, f.at
			end
			swing, stance = w.feet[3 - w.side], w.feet[w.side]
		end
	end
	local rungs = goal.rungs
	if rungs then
		-- a foot to a rung, turn about, and its weight straight over them (as Body.rungAt has it for whoever's own they are)
		w.walking = false
		w.d, w.dv, w.q, w.sway, sway = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
		local going = abs(rungs - (w.under or rungs)) / max(dt, 1e-3)
		local hung = w.hung or 1
		hung += ((if going < 0.35 then 1 else 0) - hung) * min(1, dt * 10)
		w.hung, w.under = hung, rungs
		for k, f in w.feet do
			local c = (rungs - 0.35) / 2.2 + (k - 1) / 2
			local n = math.floor(c)
			local e = smooth((c - n - 0.62) / 0.38)
			-- (stopped half way from one to the next, it goes on to the nearer)
			local on = 2 * (n + math.round(e))
			local rung = f.rung or on
			rung += (on - rung) * min(1, dt * 12)
			f.rung = rung
			local depth = 0.35 + (2 * (n + e) + (rung - 2 * (n + e)) * hung - (k - 1)) * 1.1
			f.at = w.r + fwd * 0.72 + right * (if k == 1 then -0.3 else 0.3) + UP * (goalAt.Y + rungs - depth)
			f.yaw, f.normal, f.down, f.roll = w.yaw, UP, true, 0
		end
	elseif w.hung then
		w.hung, w.under = nil, nil
		for _, f in w.feet do
			f.rung = nil
		end
	end
	local sit = goal.sit
	if sit then
		-- on a seat, with its knees up and its feet in front of it
		w.walking = false
		w.d, w.dv, w.q, w.sway, sway = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
		w.r, w.rv = goalAt * FLAT, goalVel * FLAT
		for k, f in w.feet do
			f.at = w.r + fwd * (1.15 * scale) + right * ((if k == 1 then -0.42 else 0.42) * scale) + UP * goalAt.Y
			f.yaw, f.normal, f.down, f.roll = w.yaw, UP, true, 0
		end
	end
	local kick, laid = goal.kick, w.laid or 0
	if kick or w.laid then
		laid += ((if kick then smooth(speed / 4.5) else 0) - laid) * min(1, dt * 7)
		w.laid = if kick or laid > 0.01 then laid else nil
	end
	if kick then
		-- in the water: the faster it goes the flatter it lies, with its legs going behind it
		w.walking = false
		if not w.swims then
			w.swims, w.change = true, 0
		end
		w.d, w.dv, w.q, sway = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
		w.sway = fwd * (-1.1 * laid)
		local hips = w.r + w.sway + UP * w.z
		for k, f in w.feet do
			local s = if k == 1 then -1 else 1
			local c = sin(kick * 4 * pi + k * pi)
			local back = 0.12 + 1.05 * laid + 0.3 * c
			local out = UP * cos(back) + fwd * sin(back)
			f.at = hips + right * (0.34 * s) - out * (full * (0.88 + 0.06 * cos(kick * 4 * pi + k * pi)))
			f.yaw, f.normal, f.down = w.yaw, out, true
		end
	end
	local air = goal.air
	if air then
		-- its feet aren't on anything. They come with it, one a bit ahead of the other, with the toes hanging
		w.walking = false
		w.d, w.dv, w.q, sway = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
		w.sway = w.sway:Lerp(Vector3.zero, min(1, dt * 8))
		local was = Vector3.new(w.x.X, w.z, w.x.Z)
		local want = goalAt.Y + full * t.crouch
		if not w.aloft then
			w.aloft, w.over, w.change = 0, w.z - want, nil
			for _, f in w.feet do
				f.off = (f.seen or f.at) - was
			end
			w.lead = if ((a.off :: Vector3) - (b.off :: Vector3)):Dot(fwd) > 0 then 1 else 2
		end
		local aloft = min(1, w.aloft :: number + dt * 6)
		w.aloft, w.over = aloft, w.over :: number * exp(-dt * 12)
		w.z = want + w.over :: number
		w.vz += (clamp((w.z - was.Y) / max(dt, 1 / 240), -28, 28) - w.vz) * min(1, dt * 20)
		local hips = w.r + w.sway + UP * w.z
		for k, f in w.feet do
			local s = if k == 1 then -1 else 1
			local first = k == w.lead
			local out = right * (s * t.width * scale * 0.5) + fwd * ((if first then 0.5 else -0.45) * scale) - UP * (full * t.crouch * (if first then 0.86 else 0.92))
			f.off = (f.off :: Vector3):Lerp(out, min(1, dt * 11))
			f.at = hips + f.off :: Vector3
			local droop = (if first then 0.3 else 0.7) * aloft
			f.yaw += wrap(w.yaw - f.yaw) * min(1, dt * 11)
			f.normal, f.down, f.roll = UP * cos(droop) + heading(f.yaw) * sin(droop), true, 0
		end
	end
	local whole = w.rv + w.dv
	w.x = w.r + w.d + w.sway + sway
	w.v = whole

	-- Up a steep bank at a run it's five feet higher before the foot it was stood on has moved. Left where it was it had the
	-- hips down after it, and there'd be one of them up to its neck in the hillside, hitting you
	if not crawl and not w.pts then
		for _, f in w.feet do
			local least = goalAt.Y - 1.6 - 0.6 * ((f.at - goalAt) * FLAT).Magnitude
			if f.at.Y < least then
				f.at = Vector3.new(f.at.X, least, f.at.Z)
			end
		end
	end

	-- 2. Hips ---------------------------------------------------------------------------------------------
	local run = clamp((speed - 7) / 7, 0, 1)
	local base = if w.walking then stance.at.Y * (1 - smooth(swing.left) * 0.5) + (if swing.down then swing.at.Y else swing.to.Y) * smooth(swing.left) * 0.5 else (a.at.Y + b.at.Y) / 2
	base = min(base, min(if a.down then a.at.Y else 1e6, if b.down then b.at.Y else 1e6) + 0.75)
	local high = base + full * (t.crouch - 0.035 * run)
	if w.walking then
		-- a run sinks onto the leg and bounces off it; a walk vaults over it
		high += sin(swing.left * pi) * (0.10 * (1 - run) - 0.24 * run) * scale
	end
	local least = high - 0.42 * scale -- further than that and the foot comes off the ground instead
	for k, f in w.feet do
		if f.down then
			-- a leg can't stretch, and a set one won't bend
			local d = ((w.x - f.at) * FLAT).Magnitude
			local legs = (w.legA + w.legB) * 0.995
			local top = f.at.Y + w.ankle + sqrt(max(0.5, legs * legs - d * d)) + f.roll * 0.5
			high = max(least, min(high, top + 0.04))
			if k == t.bad and t.stiff > 0.5 then
				local set = legs * (0.90 + 0.085 * t.stiff)
				high = max(high, f.at.Y + w.ankle + sqrt(max(0.5, set * set - d * d)) - 0.02)
			end
			high -= w.weak[k] * 0.7 * scale
		end
	end
	if w.rods and mood == "curious" and not w.pts then
		high -= 0.95 * scale -- right down, to get its hands on the ground
	elseif mood == "charge" then
		high -= 0.3 * scale
	end
	if sit then
		high = goalAt.Y + sit + 0.35
	end
	if kick then
		high = goalAt.Y + full * 0.93 + 0.8 * laid
	end
	if not air then
		w.z, w.vz = Spring.num(w.z, w.vz, high, 3.6 - 0.9 * min(1, t.mass / 5), 0.62, dt)
	end
	local acc = (w.v - w.lastv) / max(dt, 1 / 240)
	w.lastv = w.v
	acc = cap(acc, 60)

	local sw = if w.walking then (if w.side == 1 then 1 else -1) else 0 -- +1 while the right leg swings
	local cyc = if w.walking then sin((swing.left - 0.5) * pi) else 0
	local hipYaw = sw * cyc * (0.09 + 0.012 * speed)
	local dropSide = sw * sin(swing.left * pi) * (0.055 + (if w.side == t.bad then 0.11 * t.limp + 0.05 else 0)) * (if w.walking then 1 else 0)
	local lean = clamp(acc:Dot(fwd) * 0.005 + speed * 0.012, -0.2, 0.32) + 0.75 * laid
	local pelvis = CFrame.new(w.x.X, w.z, w.x.Z) * CFrame.Angles(0, w.yaw, 0) * CFrame.Angles(-lean * 0.45, hipYaw, -dropSide)
	local blown = goal.sway
	if blown and rooted and blown.Magnitude > 1e-4 then
		pelvis = CFrame.new(pelvis.Position) * CFrame.fromAxisAngle(UP:Cross(blown.Unit), blown.Magnitude) * pelvis.Rotation
	end

	-- 3. Back and head ------------------------------------------------------------------------------------
	local fa, ra = acc:Dot(fwd), acc:Dot(right)
	w.backv += Vector3.new(fa * 0.010, 0, ra * 0.010) * (0.5 + t.loose) * min(dt * 60, 2)
	local bx, by, bz = t.hunch + lean * 0.8, t.twist - hipYaw * 1.7, t.lean - dropSide * -1.1
	if wooden and mood == "attack" and goal.hit then
		-- back as far as it goes, and then the whole of it comes down
		local h = goal.hit
		bx += if h > 0 then -0.42 * smooth(1 - h / 0.8) else 0.62 * exp(h * 2.2)
	elseif mood == "hunt" then
		bx += 0.12
	elseif mood == "curious" then
		bx -= 0.06
	elseif mood == "attack" and goal.hit then
		local h = goal.hit
		bx += if h > 0 then -0.5 * smooth(1 - h / 0.5) else 0.55 * exp(h * 3.5)
		by += if h > 0 then 0.35 * smooth(1 - h / 0.5) * (if w.seed % 2 == 0 then 1 else -1) else 0
	elseif mood == "bash" and goal.hit then
		local h = goal.hit
		bx += if h > 0 then -0.32 * smooth(1 - h / 0.35) else 0.4 * exp(h * 5)
		by += (if h > 0 then 0.3 * smooth(1 - h / 0.35) else -0.25 * exp(h * 5)) * (if math.floor(goal.since / 1.3) % 2 == 0 then 1 else -1)
	elseif mood == "cower" then
		bx += 0.42 + 0.05 * sin(clock * 9 + w.seed)
		by += 0.3 * (if w.seed % 2 == 0 then 1 else -1)
	elseif mood == "charge" then
		bx += 0.5 * smooth(goal.since / 0.45) -- it's going over, and it goes after itself
	elseif mood == "work" then
		bx += 0.2 + 0.05 * sin(2 * pi * Walker.beat(w, 1))
		by += 0.09 * sin(2 * pi * Walker.beat(w, 1))
	end
	if w.rods and mood == "curious" then
		bx += 0.42
	end
	if not wooden then
		bx += sin(clock * 1.7 + w.seed) * 0.018 -- breath, of a kind
	end
	-- somebody with their wits about them holds themselves up
	local kb = if living then 5.5 else 1.9 + (1 - t.loose) * 1.6
	w.back, w.backv = Spring.vec(w.back, w.backv, Vector3.new(bx, by, bz), kb, if living then 0.75 else 0.42, dt)
	w.back = Vector3.new(clamp(w.back.X, -0.8, 1.25), clamp(w.back.Y, -0.9, 0.9), clamp(w.back.Z, -0.7, 0.7))
	local B = w.back
	local rig, ix = w.rig, w.rig.index
	local home, joints = rig.home, rig.joints
	rig.mesh.CFrame = pelvis * home[ix.Pelvis]:Inverse()
	-- rig.home frames are measured from the middle of the mesh; the pelvis frame here is upright, so keep each bone's own lean
	Rig.put(rig, ix.Pelvis, pelvis * home[ix.Pelvis].Rotation)
	local half = CFrame.Angles(-B.X * 0.45, B.Y * 0.45, -B.Z * 0.45)
	local spineAt = (rig.world[ix.Pelvis] * joints[ix.Spine].rest).Position
	local upright = pelvis.Rotation * half
	Rig.put(rig, ix.Spine, CFrame.new(spineAt) * upright * home[ix.Spine].Rotation)
	local chestAt = (rig.world[ix.Spine] * joints[ix.Chest].rest).Position
	local chestR = upright * CFrame.Angles(-B.X * 0.55, B.Y * 0.55, -B.Z * 0.55)
	Rig.put(rig, ix.Chest, CFrame.new(chestAt) * chestR * home[ix.Chest].Rotation)

	if clock > w.nextGlitch then
		w.nextGlitch = clock + (0.5 + Hash.at(w.seed, math.floor(clock * 10)) * 4.5) / max(t.twitch, 0.05)
		local k = math.floor(clock * 7)
		local g = 0.34 * t.twitch
		w.glitch = Vector3.new((Hash.at(w.seed, k, 1) - 0.4) * g, (Hash.at(w.seed, k, 2) - 0.5) * 2.2 * g, (Hash.at(w.seed, k, 3) - 0.5) * 2 * g)
	end
	-- the head goes to what it's interested in first; the shoulders catch up
	local gx, gy, gz = -B.X * 0.55 + w.glitch.X, w.glitch.Y, t.tilt + w.glitch.Z
	local neckAt = (rig.world[ix.Chest] * joints[ix.Neck].rest).Position
	if goal.look then
		local d = chestR:VectorToObjectSpace(goal.look - neckAt)
		local yaw = clamp(math.atan2(-d.X, -d.Z), -1.25, 1.25)
		local pitch = clamp(math.atan2(d.Y, sqrt(d.X * d.X + d.Z * d.Z)), -0.7, 0.7)
		local much = goal.gaze or (if mood == "idle" then 0.3 else 1)
		gy = gy * 0.5 + yaw * much
		gx = gx * (1 - much) - pitch * much + w.glitch.X * 0.4
	end
	if mood == "charge" then
		gx, gy = 0.1, 0 -- crown first
	elseif mood == "cower" then
		-- down behind its arms, and round to the side; and every so often a look to see if it's still there
		local peep = math.max(0, Hash.wander(clock * 1.1, w.seed + 5)) 
		gx, gy = 0.5 - 0.6 * peep, gy * peep + 0.75 * (1 - peep) * (if w.seed % 2 == 0 then -1 else 1)
	elseif mood == "work" then
		gx += 0.42 -- eyes on the belt
	elseif rooted then
		gx, gy, gz = 0.62, 0, t.tilt -- down in its collar, where you'd have to look for it
	end
	w.head, w.headv = Spring.vec(w.head, w.headv, Vector3.new(gx, gy, gz), if mood == "idle" then 1.7 else 2.9, 0.46, dt)
	local H = Vector3.new(clamp(w.head.X, -0.9, 1), clamp(w.head.Y, -1.5, 1.5), clamp(w.head.Z, -0.9, 0.9))
	w.head = H
	Rig.put(rig, ix.Neck, CFrame.new(neckAt) * chestR * CFrame.Angles(-H.X * 0.4, H.Y * 0.4, -H.Z * 0.4) * home[ix.Neck].Rotation)
	local headAt = (rig.world[ix.Neck] * joints[ix.Head].rest).Position
	Rig.put(rig, ix.Head, CFrame.new(headAt) * chestR * CFrame.Angles(-H.X, H.Y, -H.Z) * home[ix.Head].Rotation)
	Rig.carry(rig, ix.Jaw, CFrame.Angles(-clamp(goal.jaw, 0, 1) * 0.55 - 0.06, 0, 0))

	-- 4. Legs ---------------------------------------------------------------------------------------------
	for k = 1, 2 do
		local f = w.feet[k]
		local s = if k == 1 then -1 else 1
		local n = if k == 1 then "L" else "R"
		local hip = pelvis:PointToWorldSpace(Vector3.new(s * w.hipw, home[ix["Thigh" .. n]].Position.Y - home[ix.Pelvis].Position.Y, 0))
		local at, yaw, pitch, normal = f.at, f.yaw, 0, f.normal
		if not f.down then
			local u = f.left
			local bad = k == t.bad
			local e = smooth(u) * 0.75 + u * 0.25
			local to = f.to
			if f.hop and f.hop ~= 0 then
				local since = f.hopAt or 0
				to += UP * (f.hop * (1 - smooth((u - since) / (1 - since))))
			end
			at = f.from:Lerp(to, e)
			local clear = (0.24 + 0.045 * min(speed, 9)) * scale
			if bad then
				clear *= 1 - 0.8 * t.drag
			end
			local rise = max(0, to.Y - f.from.Y)
			at += UP * (sin(pi * u) ^ 0.8 * clear + rise * sin(pi * min(1, u * 1.5)) * 0.35)
			-- a leg can only trail so far before it's dragged along
			local trail = (w.x - at) * FLAT
			local far = 1.35 * scale + run * 0.4
			-- (and which way that is can turn right round in the middle of a step)
			local drag = along * max(0, trail:Dot(along) - far)
			f.drag = (f.drag or drag):Lerp(drag, min(1, dt * 20))
			at += f.drag :: Vector3
			-- a runner's heel comes up behind; a set leg swings out round the side instead of bending
			at += UP * (run * 1.25 * sin(pi * u) * (1 - u) * scale)
			if bad then
				at += right * (s * 0.42 * t.stiff * sin(pi * u) * scale)
			end
			yaw = f.fromYaw + wrap(w.yaw + s * -t.toe - f.fromYaw) * smooth(u)
			pitch = -(0.75 + 0.5 * run) * sin(pi * min(1, u * 1.7)) * (1 - u) + 0.3 * smooth((u - 0.6) / 0.4) * (if bad then 1 - t.drag else 1)
			normal = UP
			f.roll = 0
		else
			f.drag = nil
			-- the heel comes up as the weight goes past it
			local behind = -((f.at - w.x) * FLAT):Dot(if speed > 0.4 then want.Unit else fwd)
			local roll = clamp((behind - 0.75 * scale) / (1.5 * scale), 0, 1) * (if k == t.bad then 1 - 0.7 * t.stiff else 1)
			f.roll += (roll - f.roll) * min(1, dt * 18)
			pitch = -f.roll * 1.05
		end
		-- one that's been left behind is on the end of a leg that won't stretch to it, with the heel up. That's where it's picked up
		-- from, and not from wherever a step would have had it by now
		local change = w.change
		if change == 0 then
			-- into the water, or out of it: from wherever its legs were, and never mind which of them was down
			f.off, f.up, f.set, f.t = if f.seen and (f.seen - at).Magnitude < 5 * scale then f.seen - at else Vector3.zero, f.up or normal, f.down, nil
			f.tip = (f.tipped or 0) - pitch
		end
		if f.set ~= f.down then
			-- (unless all of it's been put down somewhere else since)
			local off = if f.seen and ((f.seen - w.x) * FLAT).Magnitude < 4 * scale then f.seen - at else Vector3.zero
			if off.Magnitude > 0.1 * scale then
				f.late, f.lateTip, f.t = off, (f.tipped or 0) - pitch, 0
			end
			f.set = f.down
		end
		if f.t then
			f.t = min(1, f.t + dt / (if f.down then 0.1 else max(0.12, w.T * 0.55)))
			local e = 1 - smooth(f.t)
			at += (f.late :: Vector3) * e
			pitch += (f.lateTip :: number) * e
			if f.t >= 1 then
				f.t = nil
			end
		end
		if change then
			local e = smooth(change)
			at += (f.off or Vector3.zero) * (1 - e)
			normal = (f.up or normal):Lerp(normal, e).Unit
			pitch += (f.tip or 0) * (1 - e)
		else
			f.up = normal
		end
		if goal.boot and k == 2 then
			at, pitch = Walker.boot(goal.boot.t, f.at, goal.boot.at, fwd, f.at)
			yaw, normal = w.yaw, UP
		end
		local ff = heading(yaw)
		-- lie flat on whatever is under it
		local up = normal
		local flat = ff - up * ff:Dot(up)
		flat = if flat.Magnitude > 0.1 then flat.Unit else ff
		local toeDir = flat * cos(pitch) + up * sin(pitch)
		local ball = at + flat * (0.42 * scale)
		local upF = up * cos(pitch) - flat * sin(pitch)
		local ankle = ball - toeDir * (0.52 * scale) + upF * w.ankle * 0.95
		local fold = (ff * 0.75 + fwd * 0.5 + right * (s * 0.12)).Unit
		local legA, legB = w.legA, w.legB
		local knee, stop = Rig.reach(hip, ankle, legA, legB, fold)
		f.seen, f.tipped = at + (stop - ankle), pitch
		Rig.put(rig, ix["Thigh" .. n], Rig.aim(hip, knee, fold))
		Rig.put(rig, ix["Calf" .. n], Rig.aim(knee, stop, fold))
		-- the foot's own rest frame points down toward the toes a little; aim it along the sole
		local toe = stop + toeDir * 0.7 - upF * 0.21
		Rig.put(rig, ix["Foot" .. n], Rig.aim(stop, toe, upF))
	end

	if w.change then
		w.change = if w.change < 1 then min(1, w.change + dt / 0.45) else nil
	end

	-- 5. Arms ---------------------------------------------------------------------------------------------
	local h = clamp(dt, 1 / 240, 1 / 24)
	local ratio = clamp(h / w.lastdt, 0.5, 2)
	w.lastdt = h
	for k = 1, 2 do
		local s = if k == 1 then -1 else 1
		local n = if k == 1 then "L" else "R"
		local arm, set = w.arms[k], t.arms[k]
		arm.limp = max(0, arm.limp - dt * 0.7)
		-- the dropped shoulder
		local clav = CFrame.Angles(0, 0, 0)
		local dropd = t.drop * (if s > 0 then 1 else -1)
		Rig.carry(rig, ix["Clav" .. n], CFrame.Angles(0, 0, dropd * s) * clav)
		local sh = (rig.world[ix["Clav" .. n]] * joints[ix["UpArm" .. n]].rest).Position
		-- where this arm would like to be
		local swingArm = if w.walking then -s * sw * cyc * (0.2 + 0.05 * min(speed, 12)) * t.loose else 0
		local f, o, bend = set.forward + swingArm, set.out, set.bend + run * 0.9
		local crook = 0 -- how far the lower half of it goes off to the side, besides
		local hold = set.hold
		local much = if goal.grip then (if goal.much then (goal.much :: { number })[k] else 1) else 0
		if wooden then
			-- up, like something the wind's had the top off, whatever else it's doing
			f, bend, crook = set.forward, set.bend, 1.5 * (Hash.at(w.seed, 96 + k) - 0.42)
			if rooted then
				hold = 26
			elseif mood == "hunt" then
				f, o, bend = f - 0.5 + 0.12 * Hash.wander(clock * 0.9, w.seed + k * 9), o + 0.12, bend + 0.2
			elseif mood == "attack" and goal.hit then
				local hh = goal.hit
				if hh > 0 then
					local q = smooth(1 - hh / 0.8)
					f, o, bend = f + 0.12 * q, o + 0.62 * q, bend + 0.35 * q
				else
					-- both of them, down and round whatever's in front of it
					local q = exp(hh * 1.7)
					f, o, bend = 1.12 * q + (f - 0.5) * (1 - q), -0.2 * q + o * (1 - q), 0.42 * q + bend * (1 - q)
					crook *= 1 - q
				end
				hold = 38
			end
		elseif much > 0.01 then
			hold = 60
		elseif mood == "hunt" or mood == "curious" then
			-- it reaches before it arrives, one hand higher than the other
			local up = (if mood == "hunt" then 1 else 0.25) * (if t.clubbed then 0.35 else 1)
			local mine = if (w.seed + k) % 2 == 0 then 1.15 else 0.75
			f = f * (1 - up) + up * mine * (0.95 + 0.25 * Hash.wander(clock * 1.3, w.seed + k * 9)) + swingArm * 0.5
			bend = bend * (1 - up * 0.6) + up * 0.35
			o = o * (1 - up * 0.5)
			hold = max(hold, 9)
		elseif mood == "attack" and goal.hit then
			local hh = goal.hit
			if hh > 0 then
				local q = smooth(1 - hh / 0.5)
				f, o, bend = 0.5 + 1.1 * q, 0.35 + 0.65 * q, 0.6 + 0.9 * q
			else
				local q = exp(hh * 3)
				f, o, bend = 1.35 * q + 0.5 * (1 - q), -0.1, 0.12 + 0.5 * (1 - q)
			end
			hold = 34
		elseif mood == "bash" and goal.hit then
			local mine = math.floor(goal.since / 1.3) % 2 == k - 1
			local hh = goal.hit
			local both = t.kind == "doorman"
			if mine or both then
				if hh > 0 then
					local q = smooth(1 - hh / 0.35)
					f, o, bend = 1.0 + 1.1 * q, 0.25, 1.0 + 0.7 * q
				else
					local q = exp(hh * 5)
					f, o, bend = 1.35 * q + 1.0 * (1 - q), 0.05, 0.35 * q + 0.9 * (1 - q)
				end
				hold = 30
			else
				f, o, bend, hold = 1.35, 0.1, 0.9, 14 -- the other palm flat on the wood
			end
		elseif mood == "cower" then
			-- both of them up in front of its face, as if that would do any good
			f, o, bend, hold = 1.35 + 0.12 * Hash.wander(clock * 2.3, w.seed + k * 9), -0.12, 1.75 - 0.3 * (k - 1), 22
		elseif mood == "charge" then
			f, o, bend, hold = -0.85 + swingArm * 0.3, 0.4, 0.25, 7 -- trailing behind
		elseif mood == "work" then
			-- out for one, back with it, and down. There's nothing there
			local q = 0.5 - 0.5 * cos(2 * pi * Walker.beat(w, k))
			q = q * q * (3 - 2 * q)
			f, o, bend, hold = 0.3 + 0.55 * q, 0.22 - 0.24 * q, 1.12 - 0.62 * q, 11
		end
		if goal.numb then
			arm.limp = max(arm.limp, 0.9)
		end
		if goal.maim and goal.maim[k] then
			arm.limp = 1 -- it's got no say in that one any more
		end
		hold *= 1 - 0.92 * arm.limp
		local cr = chestR
		local ua = (cr * CFrame.Angles(f, 0, 0) * CFrame.Angles(0, 0, o * s)):VectorToWorldSpace(-UP)
		local fa2 = (cr * CFrame.Angles(f + bend, 0, 0) * CFrame.Angles(0, 0, (o * 0.5 - 0.12 + crook) * s)):VectorToWorldSpace(-UP)
		local we = sh + ua * w.armA
		local ww = we + fa2 * w.armB
		local grip = if much > 0.01 then (goal.grip :: { CFrame })[k] else nil
		local tip: Vector3? = nil
		if not grip then
			arm.off = nil
		end
		if w.rods and not w.pts and arm.limp < 0.3 then
			-- the arm goes where the ends of its fingers want it
			local want = Rods.hand(w.rods[k], s, dt, {
				sh = sh, x = Vector3.new(w.x.X, base, w.x.Z), v = w.v * FLAT, fwd = fwd, right = right, mood = mood, hit = goal.hit, seed = w.seed, clock = clock,
				reach = (w.armA + w.armB) * 0.95 + Rods.LONG, ground = w.ground, wall = w.wall, taps = w.taps,
			})
			local wr, stop = Rig.reach(sh, want, (w.armA + w.armB) * 0.95, Rods.LONG, UP * 0.8 + right * (s * 0.6))
			tip = stop
			we, ww = Rig.reach(sh, wr, w.armA, w.armB, right * (s * 0.8) + UP * 0.45 - fwd * 0.35)
			arm.e, arm.w, arm.pe, arm.pw = we, ww, we, ww
		elseif grip then
			-- a hand on its way to something, or on it
			-- (from where it was hanging, wherever that had swung to)
			arm.off = arm.off or arm.w - ww
			local to = if much < 0.99 then (ww + (arm.off :: Vector3) * (1 - much)):Lerp(grip.Position, smooth(much)) else grip.Position
			we, ww = Rig.reach(sh, to, w.armA, w.armB, cr:VectorToWorldSpace(Vector3.new(s * 0.75, -0.62, 0.25)))
			arm.e, arm.w, arm.pe, arm.pw = we, ww, we, ww
		elseif near then
			local pull = 1 - exp(-hold * h)
			local g = -UP * (GRAV * h * h)
			local e, wr = arm.e, arm.w
			local ve, vw = cap((e - arm.pe) * ratio * 0.975, 0.9), cap((wr - arm.pw) * ratio * 0.975, 1.2)
			arm.pe, arm.pw = e, wr
			e += ve + g
			wr += vw + g
			e += (we - e) * pull
			wr += (ww - wr) * pull
			-- strings of the right length, and elbows that only go one way
			for _ = 1, 2 do
				local d = e - sh
				local m = max(d.Magnitude, 1e-3)
				e = sh + d * (w.armA / m)
				local q = wr - e
				local l = max(q.Magnitude, 1e-3)
				local c = q * ((l - w.armB) / l)
				wr -= c * 0.7
				e += c * 0.3
			end
			local back2 = cr:VectorToWorldSpace(Vector3.zAxis)
			local over = (e - (sh + wr) / 2):Dot(back2)
			if over < 0.04 and not wooden then
				wr -= back2 * min(0.2, (0.04 - over))
			end
			-- keep out of its own ribs
			local loc = cr:VectorToObjectSpace(wr - rig.world[ix.Chest].Position)
			if abs(loc.X) < 0.62 and abs(loc.Z) < 0.55 and loc.Y < 1 then
				wr += cr:VectorToWorldSpace(Vector3.new(s * (0.62 - abs(loc.X)) * 0.5, 0, 0))
			end
			arm.e, arm.w = e, wr
			we, ww = e, wr
		else
			arm.e, arm.w, arm.pe, arm.pw = we, ww, we, ww
		end
		local fold = -((we - (sh + ww) / 2))
		local natural = -cr:VectorToWorldSpace(if wooden then CFrame.Angles(f, 0, 0):VectorToWorldSpace(Vector3.new(s * 0.25, 0, 1)) else Vector3.new(s * 0.25, 0, 1))
		fold = if wooden then natural else fold * 2 + natural * 0.35
		Rig.put(rig, ix["UpArm" .. n], Rig.aim(sh, we, fold))
		Rig.put(rig, ix["LoArm" .. n], Rig.aim(we, ww, fold))
		-- fingers: hooked, splayed as it reaches, clenched when it strikes
		local open = if mood == "hunt" then 0.35 elseif mood == "attack" and goal.hit and goal.hit > 0 then 0.05 elseif mood == "attack" then 0.9 else 0.7
		open *= 1 + 0.3 * Hash.wander(clock * 2.1, w.seed + 31 * k)
		if wooden then
			-- twigs. They only close on something
			open = 0.04 + 0.2 * Hash.at(w.seed, 90 + k)
			if mood == "attack" and goal.hit and goal.hit <= 0 then
				open += 0.6 * exp(goal.hit * 1.7)
			end
			Rig.carry(rig, ix["Hand" .. n], CFrame.Angles(0.35 * (Hash.at(w.seed, 92 + k) - 0.5), 0, 0.5 * (Hash.at(w.seed, 94 + k) - 0.5)))
		elseif tip then
			local way = (tip - ww).Unit
			local palm = -fwd * 0.7 - UP * 0.3 - right * (s * 0.25)
			palm -= way * palm:Dot(way)
			palm = if palm.Magnitude > 0.05 then palm.Unit else -fwd
			local y, z = way * cos(Rods.SET) - palm * sin(Rods.SET), palm * cos(Rods.SET) + way * sin(Rods.SET)
			Rig.put(rig, ix["Hand" .. n], CFrame.fromMatrix(ww, y:Cross(z), y, z))
			open = 0.02 + 0.1 * (w.rods :: { Rods.Rod })[k].flex
		elseif w.rods then
			Rig.carry(rig, ix["Hand" .. n], CFrame.Angles(0.1, 0, 0))
			open = 0.05
		elseif grip then
			local turn = grip.Rotation
			if much < 0.99 then
				turn = Rig.carry(rig, ix["Hand" .. n], CFrame.Angles(0.3, 0, 0)).Rotation:Lerp(turn, smooth(much))
			end
			Rig.put(rig, ix["Hand" .. n], CFrame.new(ww) * turn)
			open = if goal.curl then (goal.curl :: { number })[k] else 1.25
		elseif goal.curl and (goal.grip or k == 2) then
			open = (goal.curl :: { number })[k]
			Rig.carry(rig, ix["Hand" .. n], CFrame.Angles(0.15, 0, 0))
		else
			Rig.carry(rig, ix["Hand" .. n], CFrame.Angles((if mood == "hunt" or mood == "attack" then -0.35 else 0.3) + 0.1 * Hash.wander(clock, w.seed + k), 0, 0))
		end
		Rig.carry(rig, ix["Fing" .. n .. "1"], CFrame.Angles(open * 0.8, 0, 0))
		Rig.carry(rig, ix["Fing" .. n .. "2"], CFrame.Angles(open, 0, 0))
		Rig.carry(rig, ix["Thumb" .. n .. "1"], CFrame.Angles(open * 0.35, 0, 0))
		Rig.carry(rig, ix["Thumb" .. n .. "2"], CFrame.Angles(open * 0.5, 0, 0))
	end
	w.pose.Pelvis, w.pose.Chest, w.pose.Head = pelvis, rig.world[ix.Chest], rig.world[ix.Head]

	-- 6. Down, or on the way back up --------------------------------------------------------------------
	if w.pts then
		if w.rise > 0 then
			if goal.help then
				w.rise = max(w.rise, 0.001 + 0.62 * goal.help) -- no further than it's been lifted
			else
				w.rise += pushed / t.quick / (if t.kind == "fresh" or t.kind == "dowser" or t.kind == "searcher" or t.kind == "climber" or t.kind == "repeater" then 1.35 elseif t.kind == "doorman" or t.kind == "bellwether" then 3.2 elseif t.kind == "crusted" then 3 else 2.3)
			end
			local wr = rig.world
			local names = { "Pelvis", "ThighL", "ThighR", "Neck", "UpArmL", "UpArmR", "Head", "LoArmL", "LoArmR", "HandL", "HandR", "CalfL", "CalfR", "FootL", "FootR" }
			local to = {}
			for i, n in names do
				to[i] = wr[ix[n]].Position
			end
			to[7] += wr[ix.Head].YVector * 0.3
			-- the stages, laid out from the feet it's going to stand on
			local r = w.rise
			local mid = (w.feet[1].at + w.feet[2].at) / 2
			local from = if w.supine then SAT_UP else ALL_FOURS
			for i = 1, 15 do
				-- one leg comes under it before the other
				local late = LATE[i] + (if i >= 12 then (if i % 2 == w.seed % 2 then 0 else 0.1) else 0)
				local a, b = smooth((r - 0.27 - late) / 0.27), smooth((r - 0.55 - late) / 0.42)
				local j = i * 3 - 2
				local function put(p: { number }): Vector3
					return mid + (right * p[j] + UP * p[j + 1] + fwd * p[j + 2]) * scale
				end
				local first, second = put(from), if i >= 14 then to[i] else put(FOLDED)
				local p = first:Lerp(second, a)
				if i >= 14 then
					p += UP * (0.3 * sin(pi * a))
				end
				to[i] = p:Lerp(to[i], b)
			end
			tumble(w, dt, to)
			if r > 1.16 then
				w.pts, w.old, w.rise, w.limp = nil, nil, 0, 0
			else
				hang(w)
			end
		else
			-- however far it was thrown, it comes down where the server has it, near enough; never once it's lying still.
			-- One that's crawling is where its head is
			local off = (goal.pos - w.pts[if crawl then 4 else 1]) * FLAT
			local far = off.Magnitude
			local low = crawl and crawl.low
			local slack = if low then 0.12 else 0.5
			if far > slack and far < 14 and (w.rest == 0 or low) and w.old then
				local by = off * (min(far - slack, (if low then 5 + 9 * far else 5.5) * dt) / far)
				for i = 1, 15 do
					w.pts[i] += by
					w.old[i] += by
				end
			end
			if crawl and crawl.low then
				tumble(w, dt, creeping(w, goal, crawl), (if crawl.grab or crawl.fling then 0.3 else 0.17) * crawl.go)
			elseif crawl then
				tumble(w, dt, hauled(w, goal, crawl), 0.14 * crawl.go)
			else
				tumble(w, dt, nil)
			end
			hang(w, if low then goal.curl else nil, if crawl and crawl.grab then crawl.side else nil)
		end
	end
end

Walker.points = P
return Walker
