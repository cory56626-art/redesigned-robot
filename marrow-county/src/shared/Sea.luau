--!strict
-- The sea: how high it stands, and when each wave breaks. All of it's worked out from the clock, so it's the same shore
-- for everyone on it, and nothing has to be sent.
--
-- Two high waters a day and two low, each a little later than the day before's. At low water the bay's dry almost to its
-- mouth and you can walk to Gannet Point; but the surf's a long way out then, and there's nothing to cover the noise you
-- make doing it. High water's the other way about.
local County = require(script.Parent.County)
local Day = require(script.Parent.Day)
local Hash = require(script.Parent.Hash)

local Sea = { HIGH = 3.1, LOW = -2.9, DRY = -1.4 } -- dry: when there's nothing over the bar, all the way out to the Point

local TURN = 12.42 -- hours from one low water to the next
local FIRST = 34.5 -- the first that matters: half past ten on the second morning
local EVERY = 9.6 -- seconds between waves, more or less
local cos, exp, min, max, clamp, pi = math.cos, math.exp, math.min, math.max, math.clamp, math.pi

local function hours(day: number, hour: number): number
	return (day - 1) * 24 + hour
end

function Sea.tide(day: number, hour: number): number
	if County.land() ~= "coast" then
		return 0 -- (up the river it's always the same, and there's only the one way it goes)
	end
	return 0.1 - 3 * cos(2 * pi * (hours(day, hour) - FIRST) / TURN)
end

-- How high it is so many seconds after the county's clock started
function Sea.level(t: number): number
	local hour, day = Day.at(t)
	return Sea.tide(day, hour)
end

-- How high it is now
function Sea.now(): number
	local now = workspace:GetServerTimeNow()
	return Sea.level(now - ((workspace:GetAttribute("Began") or now) :: number))
end

-- When it turns, on a given day: low and high water in the order they come
export type Turn = { hour: number, low: boolean }
function Sea.turns(day: number): { Turn }
	local out: { Turn } = {}
	if County.land() ~= "coast" then
		return out
	end
	local from = hours(day, 0)
	for n = math.floor((from - FIRST) / (TURN / 2)), math.ceil((from + 24 - FIRST) / (TURN / 2)) do
		local h = FIRST + n * TURN / 2 - from
		if h >= 0 and h < 24 then
			table.insert(out, { hour = h, low = n % 2 == 0 })
		end
	end
	return out
end

-- How many hours from now until it's next below (or above) this
function Sea.when(day: number, hour: number, level: number, below: boolean): number
	for i = 0, 130 do
		local h = Sea.tide(day, hour + i * 0.1)
		if (h < level) == below then
			return i * 0.1
		end
	end
	return 13
end

-- Which ebb this is: it's the next one from the moment it's high water
function Sea.ebb(): number
	local now = workspace:GetServerTimeNow()
	local hour, day = Day.at(now - ((workspace:GetAttribute("Began") or now) :: number))
	return math.floor((hours(day, hour) - FIRST) / TURN + 0.5)
end

-- Wave number n: when it breaks, and how big it is. They come in sets, and there's a lull between one set and the next
function Sea.wave(n: number): (number, number)
	local k = n % 100003
	local set = 0.5 + 0.5 * math.sin(k * 1.12 + 1.3 * Hash.wander(k * 0.11, 4))
	return (n + (Hash.at(k, 61) - 0.5) * 0.5) * EVERY, clamp(0.24 + 0.72 * set * set + (Hash.at(k, 62) - 0.5) * 0.22, 0.15, 1)
end

-- The number of the last one to break before a time
function Sea.last(t: number): number
	local n = math.ceil(t / EVERY) + 1
	while (Sea.wave(n)) > t do
		n -= 1
	end
	return n
end

-- How much of a noise the surf's making, 0 to 1. It gathers, goes over, and drags back down the stones
function Sea.surf(t: number): number
	local n = Sea.last(t)
	local loud = 0
	for i = n - 1, n + 1 do
		local at, big = Sea.wave(i)
		local d = t - at
		loud = max(loud, big * (if d < 0 then exp(d * 2.1) else exp(-max(0, d - 1.1) * 0.46)))
	end
	return min(1, loud)
end

return Sea
