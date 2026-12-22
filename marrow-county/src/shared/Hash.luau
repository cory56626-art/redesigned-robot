--!strict
-- Repeatable randomness: the same seed always gives the same body, the same limp, the same house.
local Hash = {}

local bxor, rshift, band = bit32.bxor, bit32.rshift, bit32.band

local function mix(a: number): number
	a = band(a, 0xffffffff)
	a = bxor(a, rshift(a, 16))
	a = band(a * 0x45d9f3b % 4294967296, 0xffffffff)
	a = bxor(a, rshift(a, 16))
	a = band(a * 0x45d9f3b % 4294967296, 0xffffffff)
	return bxor(a, rshift(a, 16))
end

-- 0..1 from a seed and up to two more whole numbers
function Hash.at(seed: number, a: number?, b: number?): number
	return mix(mix(mix(seed * 31 + 17) + (a or 0) * 7919) + (b or 0) * 104729) / 4294967296
end

function Hash.range(seed: number, a: number, lo: number, hi: number): number
	return lo + (hi - lo) * Hash.at(seed, a)
end

function Hash.pick<T>(seed: number, a: number, list: { T }): T
	return list[1 + math.floor(Hash.at(seed, a) * #list) % #list]
end

-- Smooth wandering between -1 and 1; t in seconds times however fast you want it to wander
function Hash.wander(t: number, seed: number): number
	return math.clamp(math.noise(t, seed * 0.731 + 0.5, 0.25) * 1.9, -1, 1)
end

return Hash
