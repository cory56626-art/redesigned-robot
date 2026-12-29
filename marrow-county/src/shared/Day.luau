--!strict
-- The clock. Everyone works out the same time from when the server started, so nothing has to be sent.
local Day = {}

-- {from hour, hours long, seconds it takes}: a short evening to get indoors, a night, a longer day
local USUAL = { { 17, 2, 300 }, { 19, 10.5, 480 }, { 29.5, 11.5, 600 } }
local PARTS = USUAL
local CYCLE = 1380
Day.CYCLE, Day.long = CYCLE, 1

-- However many times as long as that they'd like it to be (Terms). It has to be settled before the clock starts
function Day.stretch(k: number)
	PARTS, CYCLE = {}, 0
	for i, p in USUAL do
		PARTS[i] = { p[1], p[2], p[3] * k }
		CYCLE += PARTS[i][3]
	end
	Day.CYCLE, Day.long = CYCLE, k
end

-- seconds since the beginning -> the hour (0..24) and which day it is (the first evening is day 1)
function Day.at(t: number): (number, number)
	t = math.max(0, t)
	local n = math.floor(t / CYCLE)
	local r = t - n * CYCLE
	for _, p in PARTS do
		if r < p[3] then
			local h = p[1] + p[2] * r / p[3]
			return h % 24, n + 1 + (if h >= 24 then 1 else 0)
		end
		r -= p[3]
	end
	return 17, n + 2
end

-- the other way about: how many seconds in it is, at this hour of this day
function Day.when(day: number, hour: number): number
	local late = hour < 17 -- still the turn of the clock that began the evening before
	local h = if late then hour + 24 else hour
	local t = math.max(0, day - 1 - (if late then 1 else 0)) * CYCLE
	for _, p in PARTS do
		if h < p[1] + p[2] then
			return t + math.max(0, h - p[1]) / p[2] * p[3]
		end
		t += p[3]
	end
	return t
end

-- What time it is, the way it's said out loud
local ONES = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve" }
local PAST = { [0] = "o'clock", "oh five", "ten", "fifteen", "twenty", "twenty-five", "thirty", "thirty-five", "forty", "forty-five", "fifty", "fifty-five" }
function Day.said(hour: number): string
	local m = math.floor(hour * 12 + 0.5)
	local h = m // 12 % 24
	return ONES[(h + 11) % 12 + 1] .. " " .. PAST[m % 12] .. (if h < 4 or h >= 21 then " at night" elseif h < 12 then " in the morning" elseif h < 17 then " in the afternoon" else " in the evening")
end

-- and the way it's written
function Day.written(hour: number): string
	local m = math.floor(hour * 12 + 0.5) * 5
	local h = m // 60 % 24
	return string.format("%d:%02d ", (h + 11) % 12 + 1, m % 60) .. (if h < 5 or h >= 20 then "at night" elseif h < 12 then "in the morning" elseif h < 17 then "in the afternoon" else "in the evening")
end

-- for skipping ahead: how many seconds from now until the clock next says this
function Day.untilHour(t: number, hour: number): number
	local step = 1
	local last = Day.at(t)
	for i = step, CYCLE, step do
		local h = Day.at(t + i)
		if (last <= hour and h >= hour) or (last > h and (hour >= last or hour <= h)) then
			return i
		end
		last = h
	end
	return 0
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- 0 in daylight, 1 in full dark
function Day.dark(hour: number): number
	if hour > 12 then
		return smooth((hour - 17.7) / 1.7)
	end
	return 1 - smooth((hour - 4.9) / 1.6)
end

-- How thick the Hum is by itself. It gathers at dusk and is worst in the small hours.
function Day.hum(hour: number): number
	local h = if hour > 12 then hour - 24 else hour
	return 0.12 + 0.88 * smooth((h + 6.3) / 4) * (1 - smooth((h - 3.8) / 2.4))
end

return Day
