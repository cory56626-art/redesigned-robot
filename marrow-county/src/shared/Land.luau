--!strict
--!optimize 2
--!native
-- The shape of the ground, as sums: how high it is, what it's made of, what grows where. The server fills the terrain
-- from this once; nothing else has to remember the land.
--
-- Harlan Road runs from the washed-out bridge approach in the south, over the creek, up to the farmhouse yard. Short of
-- the yard the county road turns off it, east through the cutting, down into Tallow. Out of the bottom of Tallow the old
-- road goes on over the bluff and down to the harbour they call the Slip, on a bay between two headlands. North is -Z.
-- The farmhouse stands on a level pad round the origin, the town on another round its crossroads, the harbour on a third.
local County = require(script.Parent.County)
local Hash = require(script.Parent.Hash)

local Land = {}

export type Plant = { kind: string, at: Vector3, yaw: number, scale: number }

-- One of the roads: where it goes, how high it runs, how wide the wheels have worn it, and the box it all fits in
export type Road = { line: { Vector3 }, high: { number }, paved: boolean, x0: number, z0: number, x1: number, z1: number }

local abs, min, max, clamp, sqrt, noise, exp = math.abs, math.min, math.max, math.clamp, math.sqrt, math.noise, math.exp

Land.MIN = Vector3.new(-232, 0, -212)
Land.MAX = Vector3.new(784, 0, 668)
Land.PAD = 12 -- height of the farmyard
Land.PAVE = 19 -- and of the streets
Land.TOWN = Vector3.new(452, 19, -20) -- where they cross
Land.WATER = 3.1 -- height of the creek
Land.QUAY = 6.6 -- and of the harbour
Land.SLIP = Vector3.new(470, 6.6, 262) -- where the road down to it comes out
Land.POINT = Vector3.new(372, 15, 540) -- the middle of Gannet Point

-- the parts of the county anybody can get to: the farm's valley, and the bowl the town sits in. Each is a middle and half a size
local VALLEY, BOWL = { 0, 104, 186, 254 }, { 456, -22, 152, 142 }
-- the level ground the town stands on, and the rise at the top of Mill Street with the church on it
local STREETS = { 452, -20, 136, 116 }
local KNOLL, RISE = { 452, -133, 22, 27 }, 25
-- the coast: the strip of country under the bluff, and the level ground the harbour stands on
local COAST, HARBOUR = { 470, 262, 186, 56 }, { 508, 254, 124, 44 }

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- a gentle curve through a list of points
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

local function V(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

Land.road = curve({ V(30, 372), V(16, 330), V(-10, 286), V(-16, 244), V(-4, 208), V(10, 172), V(20, 132), V(12, 92), V(0, 60), V(0, 38) }, 7)
Land.creek = curve({ V(-240, 128), V(-170, 160), V(-110, 176), V(-60, 206), V(-10, 214), V(50, 204), V(96, 226), V(150, 268), V(196, 284), V(240, 280), V(284, 296), V(316, 316), V(322, 352), V(304, 396), V(300, 450), V(318, 500) }, 7)
-- the county road, from where it leaves Harlan Road to where it turns into Main Street
Land.tallow = curve({ V(13, 97), V(46, 86), V(96, 84), V(146, 70), V(196, 38), V(244, 6), V(290, -14), V(330, -20), V(364, -20) }, 6)
-- the way round behind, trodden by something
Land.path = curve({ V(40, 40), V(66, 10), V(62, -34), V(30, -62), V(-10, -70), V(-52, -46), V(-70, -4), V(-52, 38), V(-14, 52) }, 6)
-- the road down to the harbour, from the bottom of Mill Street
Land.down = curve({ V(452, 90), V(452, 112), V(445, 134), V(433, 156), V(434, 180), V(450, 202), V(465, 222), V(470, 242), V(470, 262) }, 5)
-- where the water comes to at half tide, west to east: down one headland, along the beach and the front of the quay, and
-- out along the other
Land.shore = { V(60, 690), V(120, 668), V(176, 640), V(214, 604), V(236, 552), V(250, 474), V(262, 404), V(276, 354), V(298, 326), V(322, 312), V(346, 314), V(368, 321), V(386, 314), V(394, 301), V(636, 301), V(646, 309), V(666, 332), V(684, 374), V(696, 432), V(708, 502), V(720, 566), V(746, 616), V(790, 656) }
-- and all the water there is to see out there, on the terrain's own grid
Land.SEA = { x0 = 60, z0 = 268, x1 = 924, z1 = 868 }
-- the bar: the high ridge of stones that runs out to Gannet Point, how high it is all the way along, and the path up from it.
-- The middle goes under first, while both ends still look dry
Land.bar = curve({ V(362, 312), V(357, 346), V(366, 390), V(360, 430), V(368, 462), V(370, 490) }, 5)
Land.climb = curve({ V(370, 488), V(352, 502), V(344, 520), V(352, 534), V(364, 540) }, 5)

-- how far a point is from a line of points, and how far along it that is (in points). It's asked for every bit of ground
-- there is, so each line's kept as plain numbers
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

-- which side of the creek: 1 is the side you come in on, -1 the farm's
function Land.bank(p: Vector3): number
	local line = Land.creek
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		if p.X < b.X or i == #line - 1 then
			local t = clamp((p.X - a.X) / max(b.X - a.X, 0.01), 0, 1)
			return if p.Z > a.Z + (b.Z - a.Z) * t then 1 else -1
		end
	end
	return 1
end

local function box(x: number, z: number, b: { number }): number
	local dx, dz = max(abs(x - b[1]) - b[3], 0), max(abs(z - b[2]) - b[4], 0)
	return sqrt(dx * dx + dz * dz)
end

-- How far in from the water's edge at half tide; less than nothing out at sea
local inX: number, inZ: number, inS: number = 0, 0, 0 -- the last answer: the same place is asked about several times running
function Land.inland(x: number, z: number): number
	if x == inX and z == inZ then
		return inS
	end
	local d = near(Land.shore, x, z)
	local f = flats[Land.shore]
	local n = f.n
	if x > f.x[1] and x < f.x[n] + f.dx[n] then
		for i = 1, n do
			if x < f.x[i] + f.dx[i] then
				if z > f.z[i] + f.dz[i] * (x - f.x[i]) / f.dx[i] then
					d = -d
				end
				break
			end
		end
	end
	inX, inZ, inS = x, z, d
	return d
end

-- how far a place is from the nearest line of the three roads, and which of them it is
function Land.toRoad(x: number, z: number): (number, Road)
	local best, which = 1e9, Land.roads[1]
	for _, r in Land.roads do
		if x > r.x0 - best and x < r.x1 + best and z > r.z0 - best and z < r.z1 + best then
			local d = near(r.line, x, z)
			if d < best then
				best, which = d, r
			end
		end
	end
	return best, which
end

-- how far it is outside everywhere you can go
local outX: number, outZ: number, outD: number = 0, 0, 0
local function outside(x: number, z: number): number
	local d = box(x, z, VALLEY)
	if z > 420 then
		return min(d, max(Land.inland(x, z) - 5, 0))
	elseif x > 110 then
		d = min(d, box(x, z, BOWL))
		if d > 0 and x < 330 then
			d = min(d, max(near(Land.tallow, x, z) - 30, 0))
		end
		if z > 84 and d > 0 then
			-- the road down, the gorge the creek goes out by, and everything on the shore side of the bluff
			if x > 380 and x < 510 and z < 270 then
				d = min(d, max(near(Land.down, x, z) - 26, 0))
			end
			if x < 330 and z > 230 then
				d = min(d, max(near(Land.creek, x, z) - 11 - 9 * smooth((x - 262) / 34), 0))
			end
			if x > 200 then
				d = min(d, box(x, z, COAST), max(Land.inland(x, z) - 5, 0))
			end
		end
	end
	return d
end
function Land.outside(x: number, z: number): number
	if x ~= outX or z ~= outZ then
		outX, outZ = x, z
		outD = outside(x, z)
	end
	return outD
end

-- The stretches of country: 1 south of the creek, 2 the farm, 3 the town, 4 the Slip, 5 Gannet Point
function Land.side(p: Vector3): number
	if p.X > 236 then
		if p.Z < 152 then
			return 3
		end
		local dx, dz = p.X - Land.POINT.X, p.Z - Land.POINT.Z
		return if (dx / 1.25) ^ 2 + dz * dz < 53 * 53 then 5 else 4
	end
	return if Land.bank(p) > 0 then 1 else 2
end

-- the cutting between the farm and the town, and the line through it
-- The four stretches of country that keep themselves to themselves: what's roused in one of them isn't in the next
function Land.country(p: Vector3): string
	local side = Land.side(p)
	return if side == 3 then "town" elseif side == 4 then "slip" elseif side == 5 then "point" else "woods"
end

function Land.passing(p: Vector3): boolean
	return p.X > 186 and p.X < 310 and p.Z < 150 and box(p.X, p.Z, VALLEY) > 0 and box(p.X, p.Z, BOWL) > 0
end
Land.pass = {} :: { Vector3 }
do
	local last = -1e9
	for _, p in Land.tallow do
		if p.X > 172 and p.X < 326 and p.X - last > 16 then
			table.insert(Land.pass, p)
			last = p.X
		end
	end
end

-- the same for the road down to the harbour, and for the gorge
Land.drop, Land.gorge = {} :: { Vector3 }, {} :: { Vector3 }
do
	local last = -1e9
	for _, p in Land.down do
		if p.Z > 108 and p.Z < 218 and p.Z - last > 13 then
			table.insert(Land.drop, p)
			last = p.Z
		end
	end
	last = -1e9
	for _, p in Land.creek do
		if p.X > 178 and p.X < 304 and p.X - last > 14 then
			table.insert(Land.gorge, p)
			last = p.X
		end
	end
end
function Land.dropping(p: Vector3): boolean
	return p.X > 380 and p.X < 510 and p.Z > 114 and p.Z < 212 and box(p.X, p.Z, BOWL) > 0 and box(p.X, p.Z, COAST) > 0
end
function Land.gorging(p: Vector3): boolean
	return p.X > 184 and p.X < 290 and p.Z > 230 and box(p.X, p.Z, VALLEY) > 0 and box(p.X, p.Z, COAST) > 0
end

-- 0 in the streets, 1 well outside them
local function streets(x: number, z: number): number
	return smooth((box(x, z, STREETS) - 3) / 30)
end
Land.streets = streets

-- 0 in the farmyard, 1 outside it
local function yard(x: number, z: number): number
	local d = sqrt((x / 1.25) ^ 2 + (z - 2) ^ 2)
	return smooth((d - 36) / 34)
end
Land.yard = yard

local function roll(x: number, z: number): number
	return noise(x * 0.011, z * 0.011, 1.7) * 11 + noise(x * 0.034, z * 0.034, 4.2) * 3.4
end

-- how the ground climbs to the cutting and comes down again on the other side
local function saddle(x: number): number
	return 17 * exp(-(((x - 236) / 52) ^ 2)) + 8 * smooth((x - 250) / 60)
end

-- the height each road runs at, eased along its length
local function grade(line: { Vector3 }, paved: boolean, first: number?, last: number?): Road
	local high: { number } = {}
	for i, p in line do
		high[i] = 11 + roll(p.X, p.Z) * 0.55 + (if paved then saddle(p.X) * 0.85 else 0)
	end
	for _ = 1, 10 do
		local was = table.clone(high)
		if first then
			was[1] = first
		end
		if last then
			was[#was] = last
		end
		for i = 2, #was - 1 do
			high[i] = (was[i - 1] + was[i] * 2 + was[i + 1]) / 4
		end
		high[1], high[#high] = first or high[1], last or high[#high]
	end
	local r: Road = { line = line, high = high, paved = paved, x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9 }
	for i, p in line do
		local y = yard(p.X, p.Z)
		high[i] = Land.PAD + (high[i] - Land.PAD) * y
		if paved then
			high[i] = Land.PAVE + (high[i] - Land.PAVE) * streets(p.X, p.Z)
		end
		r.x0, r.z0, r.x1, r.z1 = min(r.x0, p.X), min(r.z0, p.Z), max(r.x1, p.X), max(r.z1, p.Z)
	end
	return r
end

local function heightOn(r: Road, at: number): number
	local i = math.floor(at)
	return r.high[i] + ((r.high[i + 1] or r.high[i]) - r.high[i]) * (at - i)
end

Land.roads = { grade(Land.road, false) }
do
	local _, at = near(Land.road, Land.tallow[1].X, Land.tallow[1].Z)
	table.insert(Land.roads, grade(Land.tallow, true, heightOn(Land.roads[1], at), Land.PAVE))
end

do
	-- down the hill at an even rate
	local line = Land.down
	local r = grade(line, true, Land.PAVE, Land.QUAY)
	for i, p in line do
		local t = clamp((p.Z - 104) / (246 - 104), 0, 1)
		r.high[i] = Land.PAVE + (Land.QUAY - Land.PAVE) * t + noise(i * 0.3, 7.7, 2) * 0.5 * (4 * t * (1 - t))
	end
	table.insert(Land.roads, r)
end

-- The ground by the sea ---------------------------------------------------------------------------------------------------

-- from the top of the shingle down over the sand, across the flats, and off the edge of them
local function beach(s: number): number
	if s > 0 then
		return 1.2 + 5.6 * smooth(s / 30)
	elseif s > -40 then
		return 1.2 - 3.1 * (1 - (1 + s / 40) ^ 1.6)
	elseif s > -168 then
		return -1.9 - 0.62 * (-s - 40) / 128
	end
	return -2.52 - 7.5 * smooth((-s - 168) / 44)
end

-- how much of a quay there is along here, rather than a beach: 0 to 1
local function quayed(x: number): number
	return smooth((x - 404) / 8) * (1 - smooth((x - 632) / 10))
end

-- Gannet Point: how far out from its middle, as if it were round
local function point(x: number, z: number): number
	local dx, dz = (x - Land.POINT.X) / 1.25, z - Land.POINT.Z
	return sqrt(dx * dx + dz * dz)
end
Land.point = point

local BAR = { 1.4, 0.3, -0.9, -1.55, -1.0, -0.2 } -- at each of the places it was drawn through
local function on(list: { number }, at: number, steps: number): number
	local u = clamp((at - 1) / steps, 0, #list - 1.001)
	local i = math.floor(u)
	local t = u - i
	return list[i + 1] + (list[i + 2] - list[i + 1]) * (t * t * (3 - 2 * t))
end

local function strand(x: number, z: number, s: number): number
	-- the flats come to an end at the mouth of the bay, wherever the shore's got to
	local h = beach(if s < -8 then min(s, 330 - z + 14 * noise(x * 0.021, 5.5, 60)) else s)
	local q = quayed(x)
	if s > -4 then
		h += noise(x * 0.06, z * 0.06, 61) * 0.9 * smooth((s - 6) / 14)
	else
		-- ripples, and the gullies the water runs out by
		h += noise(x * 0.11, z * 0.035, 62) * 0.22
		local g = abs(noise(x * 0.013, z * 0.017, 63) + noise(x * 0.05, z * 0.05, 64) * 0.18)
		if g < 0.05 and s < -26 and z < 505 then
			h -= 1.5 * (1 - smooth(g / 0.05)) * smooth((-s - 26) / 16)
		end
	end
	if q > 0 then
		-- the wall stands where this drops; the harbour dries to mud in front of it
		local wall = -1.7 - 0.8 * clamp(-s / 150, 0, 1) + noise(x * 0.09, z * 0.09, 65) * 0.3
		local k = if s > -44 then 1 - smooth((-s - 30) / 60) else 1 - smooth((-s - 30) / 60)
		local w = Land.QUAY + (wall - Land.QUAY) * smooth((5 - s) / 7)
		h += (w - h) * q * (if s > 0 then 1 else k)
	end
	-- level under the harbour
	local pad = 1 - smooth((box(x, z, HARBOUR) - 1) / 22)
	if pad > 0 and s > 3 then
		h += (Land.QUAY - h) * pad
	end
	-- the slipway itself, between the quay and the sand
	if x > 388 and x < 416 and z > 290 and z < 362 then
		local ramp = Land.QUAY - 8.7 * clamp((z - 296) / 52, 0, 1)
		h += (ramp - h) * (1 - smooth((abs(x - 402) - 7) / 5)) * (1 - smooth((z - 348) / 12))
	end
	-- the bar
	if x > 330 and x < 400 and z > 306 and z < 504 then
		local d, at = near(Land.bar, x, z)
		if d < 16 then
			local top = on(BAR, at, 5) + noise(x * 0.2, z * 0.2, 66) * 0.16
			h = max(h, top - 1.4 * smooth((d - 4) / 9) - max(0, d - 10) * 0.3)
		end
	end
	-- and the point at the end of it: cliffs all round, and grass on top
	local r = point(x, z)
	if r < 56 then
		local top = 14.6 + noise(x * 0.05, z * 0.05, 67) * 1.4 * smooth((r - 12) / 14)
		local rough = noise(x * 0.09, z * 0.09, 68) * 5
		local k = 1 - smooth((r + rough - 34) / 10)
		h += (top - h) * k
		if x < 384 and z > 482 and z < 552 then
			local d, at = near(Land.climb, x, z)
			if d < 13 then
				local up = -0.2 + 14.8 * clamp((at - 1) / (#Land.climb - 1), 0, 1)
				h += (up - h) * (1 - smooth((d - 2.6) / 8))
			end
		end
	end
	return h
end

function Land.height(x: number, z: number): number
	local h = 11 + roll(x, z)
	if x > 110 then
		h += saddle(x)
	end
	if z > 140 and x > 196 or z > 420 then
		h += (strand(x, z, Land.inland(x, z)) - h) * smooth((z - 140) / 58) * smooth((x - 196 + max(0, z - 420) * 3) / 60)
	end
	-- hills shut the place in
	local e = min(1, Land.outside(x, z) / 46)
	if e > 0 then
		h += e * e * 74 + e * noise(x * 0.05, z * 0.05, 9) * 8
	end
	-- the farm stands on a pad
	local y = yard(x, z)
	h = Land.PAD + noise(x * 0.09, z * 0.09, 2.2) * 0.5 * min(1, y * 4) + (h - Land.PAD) * y
	-- and the town on another
	if x > 270 then
		h = Land.PAVE + (h - Land.PAVE) * streets(x, z)
		if z < -84 then
			h += (RISE - h) * (1 - smooth(box(x, z, KNOLL) / 20))
		end
	end
	-- the roads are cut and filled
	for i = #Land.roads, 1, -1 do
		local r = Land.roads[i]
		if x > r.x0 - 26 and x < r.x1 + 26 and z > r.z0 - 26 and z < r.z1 + 26 then
			local d, at = near(r.line, x, z)
			if d < 26 then
				h += (heightOn(r, at) - h) * (1 - smooth((d - 6) / 18))
				-- ruts, and a crown between them
				if d < 6.5 and not r.paved then
					h -= 0.28 * exp(-((d - 2.6) ^ 2) * 1.6)
				end
			end
		end
	end
	-- the creek has cut its own bed, straight through the road, and goes on out across the flats
	local c = if x < 350 and z > 90 then near(Land.creek, x, z) else 99
	if c < 26 then
		local bed = 0.6 + noise(x * 0.12, z * 0.12, 6) * 0.9
		if x > 250 and z > 270 then
			bed -= 4.4 * smooth((x + z - 545) / 60) -- (down with the beach)
		end
		local k = 1 - smooth((c - 5) / 15)
		h += (min(h, bed) - h) * k
	end
	return h
end

-- Main Street runs east and west through the crossroads, Mill Street north and south. How far off the blacktop a place is
function Land.toStreet(x: number, z: number): number
	local u, v = x - Land.TOWN.X, z - Land.TOWN.Z
	return min(max(abs(v) - 9, abs(u) - 138, 0), max(abs(u) - 8, v - 118, -82 - v, 0))
end

local function pavement(x: number, z: number): Enum.Material
	local d = Land.toStreet(x, z)
	if d < 1 then
		return Enum.Material.Asphalt
	end
	local n = noise(x * 0.06, z * 0.06, 14)
	if n > 0.22 then
		return Enum.Material.Grass
	end
	return if n < -0.24 then Enum.Material.Limestone else Enum.Material.Ground
end

-- How high the water stands here with the sea at such a height; -1e3 where there isn't any. The creek keeps its own level
-- as far as the bottom of the gorge, then runs down to whatever the tide's left it
function Land.water(x: number, z: number, sea: number): number
	if x < 250 and z < 420 then
		return if z < 372 then Land.WATER else -1e3
	elseif z < 230 then
		return -1e3
	end
	local top = if Land.inland(x, z) < 46 then sea else -1e3
	if x < 350 and z < 420 then
		local c = near(Land.creek, x, z)
		if c < 15 then
			top = max(top, Land.WATER - 5.6 * smooth((x + z - 536) / 76))
		end
	end
	return top
end

-- Water you could drink, if there's any there: the creek, as far down as the sea gets up it
function Land.fresh(x: number, z: number): boolean
	return x < 250 and z < 372
end

-- Where something the sea's had hold of would fetch up: the nearest bit of beach that the top of the tide doesn't reach
function Land.ashore(p: Vector3): Vector3
	local line = Land.shore
	local best, at, inward = 1e9, p, Vector3.zero
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		if (a.X < 400 or a.X > 634) and a.Z < 520 and b.Z < 520 then
			local d = b - a
			local t = clamp((p - a):Dot(d) / d:Dot(d), 0.05, 0.95)
			local q = a + d * t
			local far = ((q - p) * Vector3.new(1, 0, 1)).Magnitude
			if far < best then
				local n = Vector3.new(d.Z, 0, -d.X).Unit -- inland
				best, at, inward = far, q + n * 5, n
			end
		end
	end
	for _ = 1, 12 do
		if Land.height(at.X, at.Z) > Land.WATER + 0.5 then
			break
		end
		at += inward * 2.5
	end
	return Vector3.new(at.X, Land.height(at.X, at.Z), at.Z)
end

-- By the sea: stones you can't help making a noise on, sand you can, and mud
local function shingle(x: number, z: number): Enum.Material?
	local s = Land.inland(x, z)
	local n = noise(x * 0.07, z * 0.07, 71)
	local r = point(x, z)
	if r < 50 then
		local h = Land.height(x, z)
		if x < 384 and z > 482 and z < 552 and near(Land.climb, x, z) < 3 then
			return if h < 2 then Enum.Material.Cobblestone else Enum.Material.Ground
		end
		if h > 12.4 then
			return if n > 0.3 then Enum.Material.Ground else Enum.Material.Grass
		elseif h > -1.6 then
			return if n > 0.1 then Enum.Material.Basalt else Enum.Material.Rock
		end
	end
	if x > 330 and x < 400 and z > 306 and z < 504 and near(Land.bar, x, z) < 5 + n * 3 then
		return Enum.Material.Cobblestone
	end
	if s < -3 then
		if x > 404 and x < 640 and s > -60 then
			return Enum.Material.Mud
		end
		return if n + s * 0.004 + 0.12 > 0 then Enum.Material.Sand else Enum.Material.Mud
	end
	if box(x, z, HARBOUR) < 2 then
		local d, way = Land.toRoad(x, z)
		if way.paved and d < 7 or (z > 254 and z < 270) then
			return if n > 0.3 then Enum.Material.Ground else Enum.Material.Asphalt
		end
		return if n > 0.24 then Enum.Material.Grass elseif n < -0.1 then Enum.Material.Limestone else Enum.Material.Ground
	end
	if Land.outside(x, z) > 7 then
		return if s < 26 or Land.height(x, z) > 60 then Enum.Material.Rock else nil
	end
	if s < 15 + n * 8 then
		return if n > 0.25 then Enum.Material.Sand else Enum.Material.Cobblestone
	elseif s < 30 + n * 10 then
		return Enum.Material.Sand
	end
	return nil
end

-- What the ground is made of here. Green is quiet, brown is loud: something to learn with your feet.
function Land.material(x: number, z: number): Enum.Material
	if x > 270 and streets(x, z) < 0.6 then
		return pavement(x, z)
	end
	if z > 206 and x > 236 then
		local m = shingle(x, z)
		if m then
			return m
		end
	end
	local c = if z > 90 then near(Land.creek, x, z) else 99
	if c < 6.5 then
		return if noise(x * 0.2, z * 0.2, 3) > 0.05 then Enum.Material.Limestone else Enum.Material.Mud
	elseif c < 10 then
		return Enum.Material.Mud
	end
	local d, way = Land.toRoad(x, z)
	local n = noise(x * 0.07, z * 0.07, 11)
	if way.paved and d < 7.5 then
		-- what's left of the blacktop, and the verge coming in over it
		return if d < 6.4 + n * 2 and noise(x * 0.11, z * 0.11, 8) < 0.34 then Enum.Material.Asphalt else (if n > 0 then Enum.Material.Ground else Enum.Material.Limestone)
	elseif d < 5.2 + n * 1.6 and z > 34 then
		return if noise(x * 0.16, z * 0.16, 5) > 0.12 then Enum.Material.Mud else Enum.Material.Ground
	end
	if x < 90 and near(Land.path, x, z) < 3 then
		return Enum.Material.Ground
	end
	local y = yard(x, z)
	if y < 0.5 then
		return if n > 0.12 then Enum.Material.Ground else Enum.Material.Grass
	end
	-- moss gathers in the low and the damp
	local low = Land.height(x, z) - 11
	local m = noise(x * 0.026, z * 0.026, 21) + noise(x * 0.09, z * 0.09, 22) * 0.45 - low * 0.02
	if m > 0.16 then
		return Enum.Material.Grass
	end
	if n > 0.42 then
		return Enum.Material.Rock
	end
	return Enum.Material.LeafyGrass
end

-- What to plant for a roll of the dice: each {below this, kind, kind instead where the wood is thin}
local TREES: { { any } } = { { 0.24, "pine1", "pine1" }, { 0.45, "pine2", "pine2" }, { 0.62, "pine3", "pine3" }, { 0.74, "spruce1", "snag1" }, { 0.86, "spruce2", "pine1" }, { 0.92, "snag2", "snag2" }, { 0.945, "snag3", "snag3" }, { 0.97, "snag4", "snag4" }, { 0.995, "snag5", "snag5" } }
local LOW: { [string]: { { any } } } = {
	yard = { { 0.2, "tuft" } },
	damp = { { 0.5, "fern" }, { 0.62, "tuft" } },
	dry = { { 0.42, "thicket" }, { 0.6, "tuft" } },
	lot = { { 0.09, "thicket" }, { 0.36, "tuft" }, { 0.41, "fern" } },
	shore = { { 0.05, "thicket" }, { 0.52, "tuft" }, { 0.56, "fern" } },
	plain = { { 0.13, "tuft" }, { 0.2, "fern" }, { 0.225, "thicket" }, { 0.985, "" }, { 1, "rock1" } },
}
local function pick(list: { { any } }, r: number, column: number): string
	for _, e in list do
		if r < e[1] then
			return e[column]
		end
	end
	return ""
end

local function tree(x: number, z: number, seed: number): string
	local y = yard(x, z)
	if abs(x - 47) < 14 and abs(z + 12) < 13 then
		return ""
	end
	local d, way = Land.toRoad(x, z)
	local reach = min(d, if y < 1 then 0 else sqrt(x * x + z * z) - 46)
	if x > 250 then
		reach = min(reach, box(x, z, STREETS) + 24)
		if streets(x, z) < 0.62 then
			return ""
		end
	end
	if y <= 0.55 or reach >= 118 or d <= (if way.paved then 12 else 9) or near(Land.creek, x, z) <= 8 or near(Land.path, x, z) <= 4 or Land.outside(x, z) > 44 then
		return ""
	end
	local r = Hash.at(seed, 3)
	-- further from anywhere you'd stand, only the big ones, and fewer
	if reach >= 70 and r >= 0.62 then
		return ""
	end
	return pick(TREES, r, if noise(x * 0.018, z * 0.018, 31) > -0.05 then 2 else 3)
end

local function low(x: number, z: number, seed: number): string
	local away = sqrt(x * x + z * z)
	local d, way = Land.toRoad(x, z)
	if x > 270 and streets(x, z) < 0.95 then
		-- what's come up in the empty lots
		local street = Land.toStreet(x, z)
		if street < 6 then
			return ""
		end
		local lot = noise(x * 0.045, z * 0.045, 51)
		return if lot > 0.05 then pick(LOW.lot, Hash.at(seed, 3), 2) else ""
	end
	if d <= (if way.paved then 9 else 6.5) or min(d, away - 40) >= 34 or near(Land.path, x, z) <= 2.6 or near(Land.creek, x, z) <= 7 then
		return ""
	end
	if abs(x - 47) < 10.5 and abs(z + 12) < 9.5 then
		return "" -- the shed
	end
	if yard(x, z) < 0.45 then
		return if away > 30 then pick(LOW.yard, Hash.at(seed, 3), 2) else ""
	end
	local patch = noise(x * 0.05, z * 0.05, 41)
	return pick(if patch > 0.18 then LOW.damp elseif patch < -0.22 then LOW.dry else LOW.plain, Hash.at(seed, 3), 2)
end

-- What the wind leaves along the coast: coarse grass above the tide, and not much else
local function coastal(x: number, z: number, seed: number): string
	local h = Land.height(x, z)
	if h < 4.9 or h > 30 or Land.toRoad(x, z) < 9 or (x > 394 and x < 642 and z > 226) then
		return ""
	end
	local thick = noise(x * 0.06, z * 0.06, 61) + (if h > 12 then 0.1 else 0)
	return if thick > -0.08 then pick(LOW.shore, Hash.at(seed, 3), 2) else ""
end

-- Where things grow. Deterministic, so every server grows the same wood. built says where there's a building instead.
function Land.plants(built: ((number, number) -> boolean)?): { Plant }
	local out: { Plant } = {}
	local taken = built or function(_x: number, _z: number): boolean
		return false
	end
	local seed = 0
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
	sow(tree, -224, -188, 224, 396, 13.5, 0.35, 0.82, 0.4)
	-- low growth, thickest beside the ways you walk
	sow(low, -120, -100, 120, 372, 6.5, 0.12, 0.75, 0.6)
	-- and the same again through the cutting and round the town
	sow(tree, 235, -204, 656, 190, 13.5, 0.35, 0.82, 0.4)
	sow(low, 120.5, -160, 610, 130, 6.5, 0.12, 0.75, 0.6)
	-- behind the harbour and along the top of the beach, and out on the point
	sow(tree, 262, 204, 420, 262, 13.5, 0.35, 0.7, 0.4)
	sow(coastal, 300, 204, 668, 300, 7, 0.12, 0.8, 0.7)
	sow(coastal, 326, 506, 416, 574, 6, 0.12, 0.8, 0.7)
	for i, p in { { 344, 552, "snag1" }, { 408, 530, "snag2" }, { 652, 268, "snag2" }, { 322, 278, "snag1" } } do
		local x, z = p[1] :: number, p[2] :: number
		table.insert(out, { kind = p[3] :: string, at = Vector3.new(x, Land.height(x, z) - 0.4, z), yaw = Hash.at(i, 71) * 6.283, scale = 0.44 + 0.14 * Hash.at(i, 72) })
	end
	-- dead ones no taller than somebody with their arms up, for anything that wants to be taken for one
	for i, p in { { 336, 536, "snag3" }, { 356, 561, "snag5" }, { 372, 526, "snag4" }, { 398, 549, "snag3" } } do
		local x, z = p[1] :: number, p[2] :: number
		table.insert(out, { kind = p[3] :: string, at = Vector3.new(x, Land.height(x, z) - 0.3, z), yaw = Hash.at(i, 73) * 6.283, scale = 0.85 + 0.25 * Hash.at(i, 74) })
	end
	return out
end

-- Up the river it's another county, with ground of its own (Ellery/Land). Whoever asks for the land has whichever they're in
if County.land() == "ellery" then
	return (require(script.Parent.Ellery.Land) :: any) :: typeof(Land)
end
return Land
