--!strict
--!optimize 2
-- The shape of the ground, as sums: how high it is, what it's made of, what grows where. The server fills the terrain
-- from this once; nothing else has to remember the land.
--
-- Harlan Road runs from the washed-out bridge approach in the south, over the creek, up to the farmhouse yard. Short of
-- the yard the county road turns off it, east through the cutting, down into Tallow. North is -Z. The farmhouse stands
-- on a level pad round the origin, and the town on another round its crossroads.
local Hash = require(script.Parent.Hash)

local Land = {}

export type Plant = { kind: string, at: Vector3, yaw: number, scale: number }

-- One of the roads: where it goes, how high it runs, how wide the wheels have worn it, and the box it all fits in
export type Road = { line: { Vector3 }, high: { number }, paved: boolean, x0: number, z0: number, x1: number, z1: number }

local abs, min, max, clamp, sqrt, noise, exp = math.abs, math.min, math.max, math.clamp, math.sqrt, math.noise, math.exp

Land.MIN = Vector3.new(-232, 0, -212)
Land.MAX = Vector3.new(664, 0, 404)
Land.PAD = 12 -- height of the farmyard
Land.PAVE = 19 -- and of the streets
Land.TOWN = Vector3.new(452, 19, -20) -- where they cross
Land.WATER = 3.1 -- height of the creek

-- the parts of the county anybody can get to: the farm's valley, and the bowl the town sits in. Each is a middle and half a size
local VALLEY, BOWL = { 0, 104, 186, 254 }, { 456, -22, 152, 142 }
-- the level ground the town stands on, and the rise at the top of Mill Street with the church on it
local STREETS = { 452, -20, 136, 116 }
local KNOLL, RISE = { 452, -133, 22, 27 }, 25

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
Land.creek = curve({ V(-240, 128), V(-170, 160), V(-110, 176), V(-60, 206), V(-10, 214), V(50, 204), V(96, 226), V(150, 268), V(240, 280), V(310, 296) }, 7)
-- the county road, from where it leaves Harlan Road to where it turns into Main Street
Land.tallow = curve({ V(13, 97), V(46, 86), V(96, 84), V(146, 70), V(196, 38), V(244, 6), V(290, -14), V(330, -20), V(364, -20) }, 6)
-- the way round behind, trodden by something
Land.path = curve({ V(40, 40), V(66, 10), V(62, -34), V(30, -62), V(-10, -70), V(-52, -46), V(-70, -4), V(-52, 38), V(-14, 52) }, 6)

-- how far a point is from a line of points, and how far along it that is (in points)
local function near(line: { Vector3 }, x: number, z: number): (number, number)
	local best, at = 1e9, 1
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local t = clamp(((x - a.X) * dx + (z - a.Z) * dz) / (dx * dx + dz * dz), 0, 1)
		local ex, ez = x - a.X - dx * t, z - a.Z - dz * t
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

-- how far a place is from the nearest line of the two roads, and which of them it is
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
function Land.outside(x: number, z: number): number
	local d = box(x, z, VALLEY)
	if x > 110 then
		d = min(d, box(x, z, BOWL))
		if d > 0 and x < 330 then
			d = min(d, max(near(Land.tallow, x, z) - 30, 0))
		end
	end
	return d
end

-- The three stretches of country: 1 south of the creek, 2 the farm, 3 the town
function Land.side(p: Vector3): number
	return if p.X > 236 then 3 elseif Land.bank(p) > 0 then 1 else 2
end

-- the cutting between the last two, and the line through it
function Land.passing(p: Vector3): boolean
	return p.X > 186 and p.X < 310 and box(p.X, p.Z, VALLEY) > 0 and box(p.X, p.Z, BOWL) > 0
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

function Land.height(x: number, z: number): number
	local h = 11 + roll(x, z)
	if x > 110 then
		h += saddle(x)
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
	-- the creek has cut its own bed, straight through the road
	local c = if x < 340 and z > 90 then near(Land.creek, x, z) else 99
	if c < 26 then
		local bed = 0.6 + noise(x * 0.12, z * 0.12, 6) * 0.9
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

-- What the ground is made of here. Green is quiet, brown is loud: something to learn with your feet.
function Land.material(x: number, z: number): Enum.Material
	if x > 270 and streets(x, z) < 0.6 then
		return pavement(x, z)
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
local TREES: { { any } } = { { 0.24, "pine1", "pine1" }, { 0.45, "pine2", "pine2" }, { 0.62, "pine3", "pine3" }, { 0.74, "spruce1", "snag1" }, { 0.86, "spruce2", "pine1" }, { 0.92, "snag2", "snag2" } }
local LOW: { [string]: { { any } } } = {
	yard = { { 0.2, "tuft" } },
	damp = { { 0.5, "fern" }, { 0.62, "tuft" } },
	dry = { { 0.42, "thicket" }, { 0.6, "tuft" } },
	lot = { { 0.09, "thicket" }, { 0.36, "tuft" }, { 0.41, "fern" } },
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
	return out
end

return Land
