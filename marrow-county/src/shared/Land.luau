--!strict
--!optimize 2
-- The shape of the ground, as sums: how high it is, what it's made of, what grows where. The server fills the terrain
-- from this once; nothing else has to remember the land.
--
-- Harlan Road runs from the washed-out bridge approach in the south, over the creek, up to the farmhouse yard.
-- North is -Z. The house stands on a level pad round the origin.
local Hash = require(script.Parent.Hash)

local Land = {}

export type Plant = { kind: string, at: Vector3, yaw: number, scale: number }

local abs, min, max, clamp, sqrt, noise, exp = math.abs, math.min, math.max, math.clamp, math.sqrt, math.noise, math.exp

Land.MIN = Vector3.new(-232, 0, -196)
Land.MAX = Vector3.new(232, 0, 404)
Land.PAD = 12 -- height of the farmyard
Land.WATER = 3.1 -- height of the creek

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
Land.creek = curve({ V(-240, 128), V(-170, 160), V(-110, 176), V(-60, 206), V(-10, 214), V(50, 204), V(96, 226), V(150, 268), V(240, 280) }, 7)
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

function Land.toRoad(x: number, z: number): (number, number)
	return near(Land.road, x, z)
end

-- 0 in the farmyard, 1 outside it
local function yard(x: number, z: number): number
	local d = sqrt((x / 1.25) ^ 2 + (z - 2) ^ 2)
	return smooth((d - 36) / 34)
end
Land.yard = yard

local function roll(x: number, z: number): number
	return noise(x * 0.011, z * 0.011, 1.7) * 11 + noise(x * 0.034, z * 0.034, 4.2) * 3.4
end

-- the height the road runs at, eased along its length
local roadHeight: { number } = {}
do
	for i, p in Land.road do
		roadHeight[i] = 11 + roll(p.X, p.Z) * 0.55
	end
	for _ = 1, 10 do
		local was = table.clone(roadHeight)
		for i = 2, #was - 1 do
			roadHeight[i] = (was[i - 1] + was[i] * 2 + was[i + 1]) / 4
		end
	end
	for i, p in Land.road do
		local y = yard(p.X, p.Z)
		roadHeight[i] = Land.PAD + (roadHeight[i] - Land.PAD) * y
	end
end

function Land.height(x: number, z: number): number
	local h = 11 + roll(x, z)
	-- the sides of the valley shut the place in
	local ex = max(Land.MIN.X + 46 - x, x - (Land.MAX.X - 46), 0) / 46
	local ez = max(Land.MIN.Z + 46 - z, z - (Land.MAX.Z - 46), 0) / 46
	local e = min(1, sqrt(ex * ex + ez * ez))
	if e > 0 then
		h += e * e * 74 + e * noise(x * 0.05, z * 0.05, 9) * 8
	end
	-- the farm stands on a pad
	local y = yard(x, z)
	h = Land.PAD + noise(x * 0.09, z * 0.09, 2.2) * 0.5 * min(1, y * 4) + (h - Land.PAD) * y
	-- the road is cut and filled
	local d, at = near(Land.road, x, z)
	if d < 26 then
		local i = math.floor(at)
		local f = at - i
		local rh = roadHeight[i] + ((roadHeight[i + 1] or roadHeight[i]) - roadHeight[i]) * f
		local k = 1 - smooth((d - 6) / 18)
		h += (rh - h) * k
		-- ruts, and a crown between them
		if d < 6.5 then
			h -= 0.28 * exp(-((abs(d) - 2.6) ^ 2) * 1.6)
		end
	end
	-- the creek has cut its own bed, straight through the road
	local c = near(Land.creek, x, z)
	if c < 26 then
		local bed = 0.6 + noise(x * 0.12, z * 0.12, 6) * 0.9
		local k = 1 - smooth((c - 5) / 15)
		h += (min(h, bed) - h) * k
	end
	return h
end

-- What the ground is made of here. Green is quiet, brown is loud: something to learn with your feet.
function Land.material(x: number, z: number): Enum.Material
	local c = near(Land.creek, x, z)
	if c < 6.5 then
		return if noise(x * 0.2, z * 0.2, 3) > 0.05 then Enum.Material.Limestone else Enum.Material.Mud
	elseif c < 10 then
		return Enum.Material.Mud
	end
	local d = near(Land.road, x, z)
	local n = noise(x * 0.07, z * 0.07, 11)
	if d < 5.2 + n * 1.6 and z > 34 then
		return if noise(x * 0.16, z * 0.16, 5) > 0.12 then Enum.Material.Mud else Enum.Material.Ground
	end
	if near(Land.path, x, z) < 3 then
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
	local reach = min(near(Land.road, x, z), if y < 1 then 0 else sqrt(x * x + z * z) - 46)
	if y <= 0.55 or reach >= 118 or near(Land.road, x, z) <= 9 or near(Land.creek, x, z) <= 8 or near(Land.path, x, z) <= 4 then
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
	local d = near(Land.road, x, z)
	if d <= 6.5 or min(d, away - 40) >= 34 or near(Land.path, x, z) <= 2.6 or near(Land.creek, x, z) <= 7 then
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

-- Where things grow. Deterministic, so every server grows the same wood.
function Land.plants(): { Plant }
	local out: { Plant } = {}
	local seed = 0
	local function sow(choose: (number, number, number) -> string, x0: number, z0: number, x1: number, z1: number, step: number, sink: number, least: number, range: number)
		for gx = x0, x1, step do
			for gz = z0, z1, step do
				seed += 1
				local x = gx + (Hash.at(seed, 1) - 0.5) * step * 0.9
				local z = gz + (Hash.at(seed, 2) - 0.5) * step * 0.9
				local kind = choose(x, z, seed)
				if kind ~= "" then
					table.insert(out, { kind = kind, at = Vector3.new(x, Land.height(x, z) - sink, z), yaw = Hash.at(seed, 4) * 6.283, scale = least + Hash.at(seed, 5) * range })
				end
			end
		end
	end
	sow(tree, Land.MIN.X + 8, Land.MIN.Z + 8, Land.MAX.X - 8, Land.MAX.Z - 8, 13.5, 0.35, 0.82, 0.4)
	-- low growth, thickest beside the ways you walk
	sow(low, -120, -100, 120, 372, 6.5, 0.12, 0.75, 0.6)
	return out
end

return Land
