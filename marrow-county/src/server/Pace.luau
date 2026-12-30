--!strict
-- Count nights already survived. The first evening starts at zero.
local Pace = {}
local COOP = { pair = 1, group = 2, wave = 1, total = 2 }
local SOLO = {
	base = 2, every = 2, most = 6, rest = 40, breath = 60, hurt = 40,
	recovered = 60, pair = 45, recent = 20, nearby = 70, doorman = 3, gunWakes = 1.5,
	wakeFloor = 3, lostAfter = 5, wendigoRest = 240,
}
Pace.SOLO = SOLO

function Pace.want(crew: number, since: number, dark: number): number
	if crew == 1 then
		local top = math.min(SOLO.most, SOLO.base + since // SOLO.every)
		return math.floor(1 + dark * (top - 1) + 1e-6)
	end
	local extra = if crew == 2 then COOP.pair else COOP.group
	return math.floor(1.2 + 0.8 * (crew - 1) + dark * (2 + 0.7 * (crew - 1) + 1.4 * since)) + math.floor(dark * extra + 1e-6)
end

function Pace.shot(crew: number, dark: number): number
	if crew == 1 then return 0 end
	return if dark > 0.5 then 2 else 1
end

-- Limits on nearby awake infected, for ordinary noise and for gunfire.
function Pace.wakes(crew: number, since: number, localCrowd: number): (number, number)
	if crew == 1 then
		local most = math.max(localCrowd, SOLO.wakeFloor + since // SOLO.every)
		return most, math.floor(most * SOLO.gunWakes)
	end
	local most = 3 + crew + since
	return most, most * 2
end

function Pace.crowd(crew: number, since: number): (number, number)
	if crew == 1 then return Pace.want(crew, since, 1), 4 + since end
	return 2 + crew + since + COOP.wave, 3 + 3 * crew + since + COOP.total
end

-- It goes on for as long as anybody likes, so it can't go on getting worse for ever. The first week's as it always was. After
-- that it's like a tide: a breather when the Swell's been, and up again to the next, each week a little higher, to a point
function Pace.tide(since: number): number
	local week = since // 7
	if week < 1 then
		return since
	end
	return math.floor(math.min(9, 1.5 + week + 0.85 * (since % 7 + 1)))
end

-- and how much quicker and harder they are. A little every day, and then less and less
function Pace.quick(day: number): number
	return if day <= 4 then 1 + 0.12 * (day - 1) else 1.36 + 0.2 * (1 - math.exp(-0.6 * (day - 4)))
end

-- However many of them they've asked for, out of what there'd have been. If there'd have been any there's still one
function Pace.times(n: number, many: number): number
	return if n <= 0 or many == 1 then n else math.max(1, math.floor(n * many + 0.5))
end

return Pace
