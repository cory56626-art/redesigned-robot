--!strict
--!optimize 2
-- Anything on hooves, once there's nobody holding it up. It's points on sticks: its hips, the small of its back, its
-- shoulders, and so on down to the ends of it. They fall, and they lie on the ground that's really there.
--   It doesn't go slack all at once. It keeps the shape it was in for as long as there's anything left in it, so what's
-- tall comes down like something tall; and for a while after it's down, some of it still twitches.
local Hash = require(script.Parent.Hash)
local Rig = require(script.Parent.Rig)

export type Ground = (from: Vector3, down: number) -> (Vector3?, Vector3?)
export type Ends = { -- the corners of it that no joint is at. The first two from its chest, the others from its head
	back: Vector3, breast: Vector3, left: Vector3, right: Vector3, chin: Vector3,
	tip: number, -- how far it is from its wrists to the ends of its fingers
	jaw: number, -- and how long its jaw is
	thick: { number }, -- how thick it is at each: hip, small of the back, shoulder, back, breast, neck, skull, the sides of that, knee, hock, hoof, elbow, wrist, tip, chin
}
type Link = { i: number, j: number, lo: number, hi: number, soft: number, rest: number, now: number }
export type Heap = {
	rig: Rig.Rig, ground: Ground, seed: number, size: number,
	pts: { Vector3 }, old: { Vector3 }, was: { Vector3 }, now: { Vector3 }, floor: { number }, thick: { number }, last: { number },
	links: { Link }, spots: { { i: number, off: Vector3 } }, restP: CFrame, restC: CFrame, restH: CFrame,
	owed: number, age: number, hold: number, still: number, asleep: boolean, tick: number, kick: number,
	thuds: { { at: Vector3, hard: number } }, -- what came down this frame
}

local Heap = {}

local UP = Vector3.yAxis
local H = 1 / 60
local PULL = 60 -- (a bit more than the county's own: something that size ought to look as if it weighs what it weighs)
local min, max, clamp, sqrt, floor = math.min, math.max, math.clamp, math.sqrt, math.floor

-- which point's which. The ones that come in twos are left, then right
local HIP, WAIST, SHO, BACK, BREAST, NECK, SKULL, END, KNEE, HOCK, HOOF, ELBOW, WRIST, TIP, CHIN = 1, 3, 4, 6, 7, 8, 9, 10, 12, 14, 16, 18, 20, 22, 24
local COUNT = 24
-- how easily each is moved: the middle of it hardly, the ends of it always
local LIGHT = { 0.5, 0.5, 0.4, 0.5, 0.5, 0.6, 0.6, 0.5, 0.7, 1, 1, 0.9, 0.9, 1.1, 1.1, 1.3, 1.3, 1, 1, 1.2, 1.2, 1.5, 1.5, 0.9 }
local THICK = { 1, 1, 2, 3, 3, 4, 5, 6, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15 }

-- across from a to b, and on toward c
local function frame(a: Vector3, b: Vector3, c: Vector3): CFrame
	local x = b - a
	x = if x.Magnitude > 1e-4 then x.Unit else Vector3.xAxis
	local mid = (a + b) / 2
	local y = c - mid
	y -= x * y:Dot(x)
	y = if y.Magnitude > 1e-4 then y.Unit else x:Cross(Vector3.new(0.3, 0.2, 0.9)).Unit
	return CFrame.fromMatrix(mid, x, y, x:Cross(y))
end

local function along(at: Vector3, y: Vector3, x: Vector3): CFrame
	x = x - y * x:Dot(y)
	x = if x.Magnitude > 1e-4 then x.Unit else y:Cross(Vector3.new(0.3, 0.2, 0.9)).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

-- Turned as little as it can be for its y to go along `y`
local function swung(cf: CFrame, y: Vector3): CFrame
	local a = cf.YVector
	local x = a:Cross(y)
	local s, c = x.Magnitude, a:Dot(y)
	if s < 1e-4 then
		return cf
	end
	return CFrame.new(cf.Position) * CFrame.fromAxisAngle(x / s, math.atan2(s, c)) * cf.Rotation
end

-- Lets go of it, from however it's standing. moving: how fast it's going at p, which is `off` from joint i. hold: how long
-- before all of it's let go
function Heap.new(rig: Rig.Rig, ends: Ends, seed: number, ground: Ground, moving: (i: number, off: Vector3, p: Vector3) -> Vector3, hold: number): Heap
	local ix, joints, home, world = rig.index, rig.joints, rig.home, rig.world
	local spots: { { i: number, off: Vector3 } } = {}
	local function spot(n: number, name: string, off: Vector3?)
		spots[n] = { i = ix[name], off = off or Vector3.zero }
	end
	for k, s in { "L", "R" } do
		spot(HIP + k - 1, "Thigh" .. s)
		spot(SHO + k - 1, "UpArm" .. s)
		spot(KNEE + k - 1, "Calf" .. s)
		spot(HOCK + k - 1, "Foot" .. s)
		spot(HOOF + k - 1, "Hoof" .. s)
		spot(ELBOW + k - 1, "LoArm" .. s)
		spot(WRIST + k - 1, "Hand" .. s)
		if ix["Toe" .. s] then
			spot(TIP + k - 1, "Toe" .. s)
		else
			spot(TIP + k - 1, "Hand" .. s, Vector3.new(0, ends.tip, 0))
		end
	end
	spot(WAIST, "Chest")
	spot(BACK, "Chest", ends.back)
	spot(BREAST, "Chest", ends.breast)
	spot(NECK, "Neck")
	spot(SKULL, "Head")
	spot(END, "Head", ends.left)
	spot(END + 1, "Head", ends.right)
	spot(CHIN, "Head", ends.chin)

	local drawn, pts, old, ground0, thick, last = {}, {}, {}, {}, {}, {}
	for i = 1, COUNT do
		local q = spots[i]
		drawn[i] = home[q.i] * q.off
		local p = world[q.i] * q.off
		pts[i] = p
		old[i] = p - moving(q.i, q.off, p) * H
		local hit = ground(p + UP * 1.6, 60)
		ground0[i] = if hit then hit.Y else -1e4
		thick[i] = ends.thick[THICK[i]]
		last[i] = 9
	end
	local links: { Link } = {}
	-- between lo and hi of how far apart they were drawn (or lo to hi studs, if it says so)
	local function tie(i: number, j: number, lo: number?, hi: number?, soft: number?, studs: boolean?)
		local d = (drawn[i] - drawn[j]).Magnitude
		local a, b = lo or 1, hi or lo or 1
		table.insert(links, { i = i, j = j, lo = if studs then a else d * a, hi = if studs then b else d * b, soft = soft or 0, rest = d, now = (pts[i] - pts[j]).Magnitude })
	end
	local function long(i: number, j: number): number
		return (drawn[i] - drawn[j]).Magnitude
	end
	local size = long(HIP, SHO) / 5
	tie(HIP, HIP + 1)
	for k = 0, 1 do
		tie(HIP + k, WAIST)
		tie(SHO + k, WAIST)
		tie(SHO + k, NECK)
		tie(SHO + k, BACK)
		tie(SHO + k, BREAST)
		-- its back bends, but not far, and it would sooner not
		tie(HIP + k, SHO + k, 0.76, 1.03, 0.1)
		tie(HIP + k, SHO + 1 - k, 0.78, 1.04, 0.05)
		tie(SKULL, END + k)
		tie(NECK, END + k, 0.72, 1.32, 0.03)
		tie(SHO + k, SKULL, 0.62, 1.42, 0.02)
		local a, b, c = long(HIP + k, KNEE + k), long(KNEE + k, HOCK + k), long(HOCK + k, HOOF + k)
		tie(HIP + k, KNEE + k)
		tie(KNEE + k, HOCK + k)
		tie(HOCK + k, HOOF + k)
		tie(HIP + k, HOCK + k, 0.36 * (a + b), 0.96 * (a + b), 0, true)
		tie(KNEE + k, HOOF + k, 0.42 * (b + c), 0.97 * (b + c), 0, true)
		local d, e, f = long(SHO + k, ELBOW + k), long(ELBOW + k, WRIST + k), long(WRIST + k, TIP + k)
		tie(SHO + k, ELBOW + k)
		tie(ELBOW + k, WRIST + k)
		tie(WRIST + k, TIP + k)
		tie(SHO + k, WRIST + k, 0.32 * (d + e), 0.98 * (d + e), 0, true)
		tie(ELBOW + k, TIP + k, 0.62 * (e + f), e + f, 0, true)
		-- and none of it goes through the rest of it
		tie(KNEE + k, BREAST, 1.1 * size, 1e4, 0, true)
		tie(ELBOW + k, WAIST, 1.0 * size, 1e4, 0, true)
		tie(WRIST + k, WAIST, 0.9 * size, 1e4, 0, true)
		tie(HOCK + k, WAIST, 1.2 * size, 1e4, 0, true)
	end
	tie(SHO, SHO + 1)
	tie(WAIST, NECK)
	tie(WAIST, BACK)
	tie(WAIST, BREAST)
	tie(BACK, BREAST)
	tie(NECK, SKULL)
	tie(END, END + 1)
	tie(END, CHIN)
	tie(END + 1, CHIN)
	tie(SKULL, CHIN)
	tie(NECK, CHIN, 0.68, 1.3, 0.04) -- it only nods so far
	tie(BREAST, CHIN, 1.1 * size, 1e4, 0, true)
	tie(BACK, SKULL, 0.7, 9)
	tie(WAIST, SKULL, 0.62, 1.2)
	tie(KNEE, KNEE + 1, 0.55 * size, 1e4, 0, true)
	tie(HOCK, HOCK + 1, 0.4 * size, 1e4, 0, true)
	tie(HOOF, HOOF + 1, 0.45 * size, 1e4, 0, true)
	return {
		rig = rig, ground = ground, seed = seed, size = size,
		pts = pts, old = old, was = table.clone(pts), now = table.clone(pts), floor = ground0, thick = thick, last = last, links = links, spots = spots,
		restP = frame(drawn[HIP], drawn[HIP + 1], drawn[WAIST]):Inverse(), restC = frame(drawn[SHO], drawn[SHO + 1], drawn[WAIST]):Inverse(), restH = frame(drawn[END], drawn[END + 1], drawn[CHIN]):Inverse(),
		owed = 0, age = 0, hold = hold, still = 0, asleep = false, tick = 0, kick = 0.9 + 0.8 * Hash.at(seed, 41), thuds = {},
	}
end

-- Knees go forward and hocks go back, elbows go back, and none of them goes the other way
local function fold(pts: { Vector3 }, a: number, m: number, b: number, f: Vector3, least: number)
	local o = (pts[m] - (pts[a] + pts[b]) / 2):Dot(f)
	if o < least then
		local e = f * min(0.1, (least - o) * 0.5)
		pts[m] += e
		pts[a] -= e * 0.35
		pts[b] -= e * 0.35
	end
end

local function once(h: Heap)
	local pts, old, was, under, thick, last = h.pts, h.old, h.was, h.floor, h.thick, h.last
	h.age += H
	local grip = clamp(1 - h.age / max(h.hold, 0.01), 0, 1) -- what's left of its muscles
	grip = grip * grip * 0.5
	for i = 1, COUNT do
		local p = pts[i]
		local v = (p - old[i]) * 0.995
		if v.Magnitude > 1.1 then
			v = v.Unit * 1.1
		end
		was[i], old[i] = p, p
		pts[i] = p + v - UP * (PULL * H * H)
		last[i] += H
	end
	-- a twitch. Fewer of them, and smaller, till there aren't any
	if h.age > h.kick and h.age < 6 then
		h.kick = h.age + 0.25 + 1.3 * Hash.at(h.seed, floor(h.age * 20), 3) * (1 + h.age * 0.4)
		local w = Hash.at(h.seed, floor(h.age * 20), 4)
		local i = if w < 0.3 then HOOF elseif w < 0.6 then TIP elseif w < 0.75 then ELBOW elseif w < 0.9 then KNEE else SKULL
		if i ~= SKULL and Hash.at(h.seed, floor(h.age * 20), 5) < 0.5 then
			i += 1
		end
		local much = 0.1 * sqrt(h.size) * (1 - h.age / 6)
		old[i] -= Vector3.new(Hash.at(h.seed, floor(h.age * 20), 6) - 0.5, 0.35 + 0.5 * Hash.at(h.seed, floor(h.age * 20), 7), Hash.at(h.seed, floor(h.age * 20), 8) - 0.5) * much
	end
	for _ = 1, 6 do
		for _, l in h.links do
			local i, j = l.i, l.j
			local d = pts[j] - pts[i]
			local m = d.Magnitude
			if m > 1e-4 then
				local want = m
				if m < l.lo then
					want = l.lo
				elseif m > l.hi then
					want = l.hi
				elseif l.hi > l.lo then
					if grip > 0.01 and l.hi < 1e3 then
						want += (l.now - m) * grip
					end
					want += (l.rest - m) * l.soft
				end
				if want ~= m then
					local a, b = LIGHT[i], LIGHT[j]
					local e = d * ((m - want) / (m * (a + b)))
					pts[i] += e * a
					pts[j] -= e * b
				end
			end
		end
		for i = 1, COUNT do
			local p = pts[i]
			local y = under[i] + thick[i]
			if p.Y < y then
				local o = old[i]
				local fell = (o.Y - p.Y) / H
				if fell > 9 and last[i] > 0.3 and (i <= END + 1 or i == CHIN) then
					table.insert(h.thuds, { at = Vector3.new(p.X, under[i], p.Z), hard = clamp(fell / 34, 0.2, 1) })
				end
				last[i] = 0
				pts[i] = Vector3.new(p.X, y, p.Z)
				-- the ground holds on
				old[i] = Vector3.new(o.X + (p.X - o.X) * 0.5, y - (y - o.Y) * 0.08, o.Z + (p.Z - o.Z) * 0.5)
			end
		end
	end
	local front = -(frame(pts[HIP], pts[HIP + 1], pts[WAIST]) * h.restP).ZVector
	local breast = -(frame(pts[SHO], pts[SHO + 1], pts[WAIST]) * h.restC).ZVector
	for k = 0, 1 do
		fold(pts, HIP + k, KNEE + k, HOCK + k, front, 0.12 * h.size)
		fold(pts, KNEE + k, HOCK + k, HOOF + k, -front, 0.05 * h.size)
		fold(pts, SHO + k, ELBOW + k, WRIST + k, -breast, 0.05 * h.size)
	end
end

function Heap.step(h: Heap, dt: number)
	table.clear(h.thuds)
	if h.asleep then
		return
	end
	h.tick += 1
	for i = 1 + h.tick % 4, COUNT, 4 do
		local hit = h.ground(h.pts[i] + UP * 1.6, 60)
		h.floor[i] = if hit then hit.Y else -1e4
	end
	h.owed = min(h.owed + dt, 0.07)
	while h.owed >= H do
		h.owed -= H
		once(h)
	end
	local most = 0
	for i = 1, COUNT, 2 do
		most = max(most, (h.pts[i] - h.was[i]).Magnitude)
	end
	h.still = if most < 0.01 then h.still + dt else 0
	if h.still > 0.8 and h.age > 6.5 then
		h.asleep = true
	end
end

-- Something hits it where it lies. joint: which one's nearest
function Heap.push(h: Heap, joint: number, push: Vector3)
	local p = h.rig.world[joint].Position
	for i = 1, COUNT do
		local d = (h.pts[i] - p).Magnitude
		h.old[i] -= push * (H * math.exp(-d * d / (2 * h.size * h.size)))
	end
	h.asleep, h.still = false, 0
end

-- Something comes up through the middle of it
function Heap.burst(h: Heap, at: Vector3, power: number)
	for i = 1, COUNT do
		local d = (h.pts[i] - at) * Vector3.new(1, 0, 1)
		local m = d.Magnitude
		local out = if m > 0.05 then d / m else Vector3.xAxis
		h.old[i] -= (out + UP * 0.8) * (power * H * math.exp(-m * 0.35))
	end
	h.asleep, h.still, h.hold = false, 0, 0
end

-- Puts its bones where all that's got to
function Heap.pose(h: Heap)
	local rig = h.rig
	local ix, joints, home, world = rig.index, rig.joints, rig.home, rig.world
	local p = h.now
	local u = clamp(h.owed / H, 0, 1)
	for i = 1, COUNT do
		p[i] = h.was[i]:Lerp(h.pts[i], u)
	end
	local tp = frame(p[HIP], p[HIP + 1], p[WAIST]) * h.restP
	local tc = frame(p[SHO], p[SHO + 1], p[WAIST]) * h.restC
	local th = frame(p[END], p[END + 1], p[CHIN]) * h.restH
	rig.mesh.CFrame = tp
	Rig.put(rig, ix.Pelvis, tp * home[ix.Pelvis])
	Rig.put(rig, ix.Spine, CFrame.new((tp * home[ix.Spine]).Position) * tp.Rotation:Lerp(tc.Rotation, 0.5) * home[ix.Spine].Rotation)
	Rig.put(rig, ix.Chest, CFrame.new(p[WAIST]) * tc.Rotation * home[ix.Chest].Rotation)
	local skull = p[SKULL]
	local neck = world[ix.Chest] * joints[ix.Neck].rest
	local reach = skull - neck.Position
	if reach.Magnitude > 1e-3 then
		local first = swung(neck, reach.Unit)
		if ix.Neck2 then
			Rig.put(rig, ix.Neck, neck:Lerp(first, 0.6))
			local on = world[ix.Neck] * joints[ix.Neck2].rest
			local d = skull - on.Position
			Rig.put(rig, ix.Neck2, if d.Magnitude > 1e-3 then swung(on, d.Unit) else on)
		else
			Rig.put(rig, ix.Neck, first)
		end
	end
	Rig.put(rig, ix.Head, CFrame.new((world[joints[ix.Head].parent] * joints[ix.Head].rest).Position) * th.Rotation * home[ix.Head].Rotation)
	for k = 0, 1 do
		local s = if k == 0 then "L" else "R"
		-- a leg: its knee says which way it's hinged, and if it's straight its hips do
		local hip, knee, hock, hoof = p[HIP + k], p[KNEE + k], p[HOCK + k], p[HOOF + k]
		local out = knee - (hip + hock) / 2 - tp.ZVector * (0.12 * h.size)
		local x = (hoof - hip):Cross(out)
		Rig.put(rig, ix["Thigh" .. s], along(hip, (knee - hip).Unit, x))
		Rig.put(rig, ix["Calf" .. s], along(knee, (hock - knee).Unit, x))
		Rig.put(rig, ix["Foot" .. s], along(hock, (hoof - hock).Unit, x))
		Rig.carry(rig, ix["Hoof" .. s])
		-- an arm
		Rig.carry(rig, ix["Clav" .. s])
		local sho, elbow, wrist, tip = p[SHO + k], p[ELBOW + k], p[WRIST + k], p[TIP + k]
		local back = elbow - (sho + wrist) / 2 + tc.ZVector * (0.1 * h.size)
		local y = back:Cross(wrist - sho)
		Rig.put(rig, ix["UpArm" .. s], along(sho, (elbow - sho).Unit, y))
		Rig.put(rig, ix["LoArm" .. s], along(elbow, (wrist - elbow).Unit, y))
		if ix["Toe" .. s] then
			Rig.put(rig, ix["Hand" .. s], along(wrist, (tip - wrist).Unit, y))
			Rig.carry(rig, ix["Toe" .. s])
		else
			local hand = world[ix["LoArm" .. s]] * joints[ix["Hand" .. s]].rest
			Rig.put(rig, ix["Hand" .. s], swung(hand, (tip - wrist).Unit))
		end
	end
end

-- About how high the ground is round the middle of it
function Heap.level(h: Heap): number
	return min(h.floor[HIP], h.floor[WAIST], h.floor[SHO])
end

return Heap
