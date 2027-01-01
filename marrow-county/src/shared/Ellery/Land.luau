--!strict
--!optimize 2
--!native
-- Ellery's ground. It answers to everything the Coast's does (Land), so nobody who asks needs to know which of the two they're
-- standing in.
--
-- You come up the river out of the fog, north between steep woods, for the better part of a quarter of a mile. Then the valley
-- opens on your left: a jetty, a road going away from it into the trees, and a path along the bank to the lock. An iron gate's
-- shut across the river there, and that's as far as anybody goes yet. North is -Z, and the jetty's at the middle of it all.
local Hash = require(script.Parent.Parent.Hash)

local Land = {}

export type Plant = { kind: string, at: Vector3, yaw: number, scale: number }
export type Road = { line: { Vector3 }, high: { number }, paved: boolean, x0: number, z0: number, x1: number, z1: number }

local abs, min, max, clamp, sqrt, noise, exp = math.abs, math.min, math.max, math.clamp, math.sqrt, math.noise, math.exp

Land.MIN = Vector3.new(-400, 0, -296)
Land.MAX = Vector3.new(208, 0, 1240)
Land.PAD = 6
Land.PAVE = 6
Land.WATER = 0 -- there's no tide gets this far up
Land.QUAY = 2.6 -- the top of the jetty
Land.GATE = -182 -- where the iron gate stands across the river
-- (what the Coast has and this hasn't. Somewhere nobody'll ever be near)
local NOWHERE = Vector3.new(-6000, 0, -6000)
Land.TOWN, Land.SLIP, Land.POINT = NOWHERE, NOWHERE, NOWHERE
local function none(): { Vector3 }
	return { NOWHERE, NOWHERE + Vector3.xAxis }
end
Land.tallow = none()
Land.down = none()
Land.bar = none()
Land.climb = none()
Land.shore = {} :: { Vector3 }
Land.pass = {} :: { Vector3 }
Land.drop = {} :: { Vector3 }
Land.gorge = {} :: { Vector3 }
Land.SEA = { x0 = -200, z0 = -296, x1 = 200, z1 = 1400 }

-- the landing: what you can walk about in, a middle and half a size
local LANDING = { -196, -30, 150, 150 }

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function curve(points: { Vector3 }, steps: number): { Vector3 }
	local out = {}
	for i = 1, #points - 1 do
		local p0, p1, p2, p3 = points[max(1, i - 1)], points[i], points[i + 1], points[min(#points, i + 2)]
		for k = 0, steps - 1 do
			local t = k / steps
			local t2, t3 = t * t, t * t * t
			table.insert(out, (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5)
		end
	end
	table.insert(out, points[#points])
	return out
end

-- The river, from the fog up: where the middle of it is, and how far it is from there to either bank
local RIVER = {
	{ -10, 1420, 84 }, { -10, 1250, 78 }, { 0, 1120, 66 }, { 44, 1010, 58 }, { 56, 910, 52 }, { 6, 810, 50 }, { -52, 710, 54 }, { -58, 610, 48 }, { -8, 510, 46 }, { 52, 420, 50 },
	{ 58, 320, 54 }, { 18, 220, 50 }, { 0, 120, 54 }, { 0, 20, 60 }, { -2, -80, 54 }, { -8, -150, 42 }, { -10, -190, 38 }, { -14, -260, 40 }, { -14, -340, 40 },
}
local STEPS = 5
local middle: { Vector3 } = {}
for i, p in RIVER do
	middle[i] = Vector3.new(p[1], 0, p[2])
end
Land.river = curve(middle, STEPS)
Land.creek = Land.river -- (it does for both: what runs down the middle of it, and what nobody builds on)

-- From the head of the jetty, away into the trees. It used to go on to the rest of Ellery
Land.road = curve({ Vector3.new(-58, 0, 6), Vector3.new(-92, 0, 6), Vector3.new(-132, 0, 0), Vector3.new(-172, 0, 10), Vector3.new(-216, 0, 30), Vector3.new(-262, 0, 30), Vector3.new(-306, 0, 12), Vector3.new(-352, 0, -4) }, 6)
-- and the towpath, along the bank to the lock
Land.path = curve({ Vector3.new(-74, 0, 4), Vector3.new(-80, 0, -26), Vector3.new(-82, 0, -66), Vector3.new(-78, 0, -104), Vector3.new(-72, 0, -134), Vector3.new(-60, 0, -166) }, 6)

type Flat = { n: number, x: { number }, z: { number }, dx: { number }, dz: { number }, k: { number } }
local flats: { [any]: Flat } = {}
local function flatten(line: { Vector3 }): Flat
	local f: Flat = { n = #line - 1, x = {}, z = {}, dx = {}, dz = {}, k = {} }
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		f.x[i], f.z[i], f.dx[i], f.dz[i], f.k[i] = a.X, a.Z, dx, dz, 1 / (dx * dx + dz * dz)
	end
	flats[line] = f
	return f
end
local function near(line: { Vector3 }, x: number, z: number): (number, number)
	local f = flats[line] or flatten(line)
	local fx, fz, fdx, fdz, fk = f.x, f.z, f.dx, f.dz, f.k
	local best, at = 1e18, 1
	for i = 1, f.n do
		local px, pz, dx, dz = x - fx[i], z - fz[i], fdx[i], fdz[i]
		local t = (px * dx + pz * dz) * fk[i]
		t = if t < 0 then 0 elseif t > 1 then 1 else t
		local ex, ez = px - dx * t, pz - dz * t
		local d = ex * ex + ez * ez
		if d < best then
			best, at = d, i + t
		end
	end
	return sqrt(best), at
end
Land.near = near

-- How far in from the water's edge; less than nothing out in the river. And how far along it that is
local bankX, bankZ, bankS, bankAt = 1e9, 1e9, 0, 1
local function bank(x: number, z: number): (number, number)
	if x ~= bankX or z ~= bankZ then
		local d, at = near(Land.river, x, z)
		local u = clamp((at - 1) / STEPS, 0, #RIVER - 1.001)
		local i = math.floor(u)
		local wide = RIVER[i + 1][3] + (RIVER[i + 2][3] - RIVER[i + 1][3]) * (u - i)
		-- (and no two stretches of it have quite the same edge)
		wide += noise(x * 0.035, z * 0.035, 81) * 7 * (1 - exp(-((z - 0) / 70) ^ 2)) * (if z < -140 and z > -220 then 0 else 1)
		bankX, bankZ, bankS, bankAt = x, z, d - wide, at
	end
	return bankS, bankAt
end
function Land.inland(x: number, z: number): number
	return (bank(x, z))
end

-- which side of it: 1 is the landing's
local function across(x: number, z: number): number
	local _, at = bank(x, z)
	local i = min(math.floor(at), #Land.river - 1)
	local a, b = Land.river[i], Land.river[i + 1]
	return if (x - a.X) * (b.Z - a.Z) - (z - a.Z) * (b.X - a.X) > 0 then 1 else -1
end
function Land.bank(p: Vector3): number
	return across(p.X, p.Z)
end
function Land.side(p: Vector3): number
	return if across(p.X, p.Z) > 0 then 1 else 2
end
function Land.country(_p: Vector3): string
	return "landing"
end

local function box(x: number, z: number, b: { number }): number
	local dx, dz = max(abs(x - b[1]) - b[3], 0), max(abs(z - b[2]) - b[4], 0)
	return sqrt(dx * dx + dz * dz)
end

function Land.toRoad(x: number, z: number): (number, Road)
	local d = near(Land.road, x, z)
	return d, Land.roads[1]
end

-- How far it is outside everywhere you can go: the river and the edge of it, and the landing. Above the gate there's nowhere
function Land.outside(x: number, z: number): number
	local d = min(max(0, (bank(x, z)) - 4), box(x, z, LANDING))
	if z < Land.GATE then
		d = max(d, (Land.GATE - z) * 0.5)
	end
	return d
end

function Land.passing(_p: Vector3): boolean
	return false
end
Land.dropping, Land.gorging = Land.passing, Land.passing

function Land.streets(_x: number, _z: number): number
	return 1
end
function Land.yard(_x: number, _z: number): number
	return 1
end
function Land.point(_x: number, _z: number): number
	return 1e3
end
function Land.toStreet(_x: number, _z: number): number
	return 1e3
end

local function roll(x: number, z: number): number
	return noise(x * 0.012, z * 0.012, 31.7) * 8 + noise(x * 0.034, z * 0.034, 34.2) * 3
end

-- where it's been made level for something to stand on: a middle, half a size, how high, and how far out it eases off
local PADS = { { -104, -32, 17, 15, 6.4, 14 }, { -104, -138, 17, 15, 7.2, 14 }, { -150, 46, 12, 10, 6.6, 12 }, { -226, 84, 9, 9, 9, 14 } }

-- The ground before anything was cut into it. s: how far in from the edge of the water
local function slope(x: number, z: number, s: number): number
	if s <= 0 then
		-- it shelves quickly, and then it's deep all the way over
		return -7.2 * smooth((-s + 1.5) / 24) + noise(x * 0.07, z * 0.07, 41) * 0.5 * smooth(-s / 14)
	end
	local shelf = 4.6 * smooth((s + 1) / 11)
	return shelf + max(0, roll(x, z) + 2.5) * 0.75 * smooth((s - 10) / 50) + 3.5 * smooth((-x - 200) / 130)
end

-- Gravel banks, where it's shallower than it looks: how far up, how far over from the middle (1's the landing's side), how long
-- and how wide, and how near the top they come. There's always room to go by: the middle of it is the deep water
local SHOALS: { { number } } = {}
for _, b in { { 965, -21, 30, 12, -0.3 }, { 835, 22, 26, 11, -0.2 }, { 668, -22, 32, 12, 0.5 }, { 552, 21, 24, 10, -0.3 }, { 452, -22, 30, 11, 0.4 }, { 352, -22, 30, 12, -0.2 }, { 258, 21, 24, 10, 0.3 }, { 150, -21, 26, 10, -0.3 } } do
	for i = 1, #Land.river - 1 do
		local a, c = Land.river[i], Land.river[i + 1]
		if a.Z >= b[1] and c.Z < b[1] then
			local way = (c - a).Unit
			local at = a:Lerp(c, (a.Z - b[1]) / (a.Z - c.Z)) - way:Cross(Vector3.yAxis) * b[2]
			table.insert(SHOALS, { at.X, at.Z, b[3], b[4], b[5] })
			break
		end
	end
end
Land.shoals = SHOALS

Land.roads = {} :: { Road }
do
	local r: Road = { line = Land.road, high = {}, paved = false, x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9 }
	for i, p in Land.road do
		r.high[i] = 5 + max(0, roll(p.X, p.Z) + 2.5) * 0.5 * smooth((-p.X - 90) / 50) + 3.5 * smooth((-p.X - 200) / 130)
		r.x0, r.z0, r.x1, r.z1 = min(r.x0, p.X), min(r.z0, p.Z), max(r.x1, p.X), max(r.z1, p.Z)
	end
	for _ = 1, 8 do
		local was = table.clone(r.high)
		for i = 2, #was - 1 do
			r.high[i] = (was[i - 1] + was[i] * 2 + was[i + 1]) / 4
		end
	end
	r.high[1], r.high[2], r.high[3] = 2.5, 3.2, 4.2 -- down to the jetty
	Land.roads[1] = r
end
local function heightOn(r: Road, at: number): number
	local i = math.floor(at)
	return r.high[i] + ((r.high[i + 1] or r.high[i]) - r.high[i]) * (at - i)
end

function Land.height(x: number, z: number): number
	local s = bank(x, z)
	local h = slope(x, z, s)
	-- hills shut the place in
	local e = min(1, Land.outside(x, z) / 42)
	if e > 0 and s > 0 then
		h += e * (0.35 + 0.65 * e) * 72 + e * noise(x * 0.05, z * 0.05, 9) * 9
	end
	for _, p in PADS do
		local d = box(x, z, p)
		if d < p[6] then
			h += (p[5] - h) * (1 - smooth((d - 1) / (p[6] - 1)))
		end
	end
	local road = Land.roads[1]
	if s > -4 and x > road.x0 - 24 and x < road.x1 + 24 and z > road.z0 - 24 and z < road.z1 + 24 then
		local d, at = near(road.line, x, z)
		if d < 24 then
			h += (heightOn(road, at) - h) * (1 - smooth((d - 5.5) / 15))
			if d < 6.5 then
				h -= 0.24 * exp(-((d - 2.6) ^ 2) * 1.6)
			end
		end
	end
	if s > 2 and z < 20 and z > -176 and x > -110 then
		-- the towpath's been walked level
		local d = near(Land.path, x, z)
		if d < 9 then
			h += (5.2 - h) * (1 - smooth((d - 2) / 7)) * smooth((s - 2) / 5)
		end
	end
	if s < 6 and z > 100 then
		for _, b in SHOALS do
			local dx, dz = x - b[1], z - b[2]
			if abs(dz) < b[3] and abs(dx) < b[3] then
				-- (each lies along the river)
				local _, at = bank(x, z)
				local i = min(math.floor(at), #Land.river - 1)
				local way = (Land.river[i + 1] - Land.river[i]).Unit
				local u, v = dx * way.X + dz * way.Z, dx * way.Z - dz * way.X
				local r = sqrt((u / b[3]) ^ 2 + (v / b[4]) ^ 2) + noise(x * 0.16, z * 0.16, 47) * 0.22
				if r < 1 then
					h = max(h, h + (b[5] - h) * (1 - smooth((r - 0.45) / 0.55)))
				end
			end
		end
	end
	return h
end

function Land.water(x: number, z: number, sea: number): number
	return if bank(x, z) < 5 then sea else -1e3
end

-- It's all river: you can drink it, if you've nothing better
function Land.fresh(x: number, z: number): boolean
	return bank(x, z) < 5
end

-- Where something that's gone in would fetch up: the landing side, down by the jetty or wherever's nearest to it
function Land.ashore(p: Vector3): Vector3
	local z = clamp(p.Z, -150, 104)
	local x = -60
	for _ = 1, 40 do
		if bank(x, z) > 5 and Land.height(x, z) > 1.2 then
			break
		end
		x -= 2
	end
	return Vector3.new(x, Land.height(x, z), z)
end

-- Ground ----------------------------------------------------------------------------------------------------------------------------

function Land.material(x: number, z: number): Enum.Material
	local s = bank(x, z)
	local n = noise(x * 0.07, z * 0.07, 11)
	if s < -16 then
		return if n > 0.1 then Enum.Material.Mud else Enum.Material.Ground
	elseif s < 2.5 + n * 3 then
		return if n > 0.16 then Enum.Material.Limestone elseif n < -0.2 then Enum.Material.Mud else Enum.Material.Ground
	end
	local out = Land.outside(x, z)
	if out > 9 and noise(x * 0.045, z * 0.045, 23) > 0.12 then
		return Enum.Material.Rock
	end
	local d = near(Land.road, x, z)
	if d < 5.2 + n * 1.6 then
		return if noise(x * 0.16, z * 0.16, 5) > 0.1 then Enum.Material.Mud else Enum.Material.Ground
	elseif near(Land.path, x, z) < 2.6 then
		return Enum.Material.Ground
	end
	for _, p in PADS do
		if box(x, z, p) < 5 + n * 4 then
			return if n > 0.1 then Enum.Material.Ground else Enum.Material.Grass
		end
	end
	local m = noise(x * 0.026, z * 0.026, 21) + noise(x * 0.09, z * 0.09, 22) * 0.45 + (if s < 24 then 0.2 else 0)
	return if m > 0.1 then Enum.Material.Grass elseif n > 0.44 then Enum.Material.Rock else Enum.Material.LeafyGrass
end

-- What grows. It's wetter than the Coast and it's had longer to itself: birch along the water, and a wall of pine behind
local TREES: { { any } } = { { 0.3, "pine1" }, { 0.56, "pine2" }, { 0.74, "pine3" }, { 0.84, "spruce1" }, { 0.93, "spruce2" }, { 0.97, "snag1" }, { 1, "snag2" } }
local LOW: { { any } } = { { 0.3, "fern" }, { 0.55, "tuft" }, { 0.64, "thicket" }, { 0.985, "" }, { 1, "rock1" } }
local function pick(list: { { any } }, r: number): string
	for _, e in list do
		if r < e[1] then
			return e[2]
		end
	end
	return ""
end

local function cleared(x: number, z: number, gap: number): boolean
	if near(Land.road, x, z) < gap + 7 or near(Land.path, x, z) < gap + 2.5 then
		return true
	end
	for _, p in PADS do
		if box(x, z, p) < gap then
			return true
		end
	end
	return false
end

local function tree(x: number, z: number, seed: number): string
	local s = bank(x, z)
	local out = Land.outside(x, z)
	if s < 7 or out > 30 or z < -230 or z > 1210 or cleared(x, z, 4) or (x > -100 and z > -28 and z < 40 and x < 0) then
		return ""
	end
	-- along the river there's only the front of the wood to be seen, and it's all there is
	if out > 0 and s > 30 and z > 130 then
		return ""
	end
	return pick(TREES, Hash.at(seed, 3))
end
local function low(x: number, z: number, seed: number): string
	local s = bank(x, z)
	if s < 3 or Land.outside(x, z) > 3 or cleared(x, z, -1) then
		return ""
	end
	return if noise(x * 0.05, z * 0.05, 41) > -0.12 then pick(LOW, Hash.at(seed, 3)) else ""
end

function Land.plants(built: ((number, number) -> boolean)?): { Plant }
	local out: { Plant } = {}
	local taken = built or function(_x: number, _z: number): boolean
		return false
	end
	local seed = 9000
	local function sow(choose: (number, number, number) -> string, x0: number, z0: number, x1: number, z1: number, step: number, sink: number, least: number, range: number)
		for gx = x0, x1, step do
			for gz = z0, z1, step do
				seed += 1
				local x = gx + (Hash.at(seed, 1) - 0.5) * step * 0.9
				local z = gz + (Hash.at(seed, 2) - 0.5) * step * 0.9
				local kind = choose(x, z, seed)
				if kind ~= "" and not taken(x, z) then
					table.insert(out, { kind = kind, at = Vector3.new(x, Land.height(x, z) - sink, z), yaw = Hash.at(seed, 4) * 6.283, scale = least + Hash.at(seed, 5) * range })
				end
			end
		end
	end
	sow(tree, -372, -214, 60, 128, 13.5, 0.35, 0.82, 0.42)
	sow(tree, -160, 132, 160, 1204, 15, 0.35, 0.86, 0.46)
	sow(low, -340, -176, -62, 118, 6.5, 0.12, 0.75, 0.6)
	return out
end

return Land
