--!strict
-- Count nights already survived. The first evening starts at zero.
local Pace = {}
local SOLO = {
	base = 2, every = 2, most = 6, rest = 40, breath = 60, hurt = 40,
	recovered = 60, pair = 45, recent = 20, nearby = 70, doorman = 3, gunWakes = 1.5,
}
Pace.SOLO = SOLO

function Pace.want(crew: number, since: number, dark: number): number
	if crew == 1 then
		local top = math.min(SOLO.most, SOLO.base + since // SOLO.every)
		return math.floor(1 + dark * (top - 1) + 1e-6)
	end
	return math.floor(1.2 + 0.8 * (crew - 1) + dark * (2 + 0.7 * (crew - 1) + 1.4 * since))
end

function Pace.shot(crew: number, dark: number): number
	if crew == 1 then return 0 end
	return if dark > 0.5 then 2 else 1
end

-- Limits on nearby awake infected, for ordinary noise and for gunfire.
function Pace.wakes(crew: number, since: number, localCrowd: number): (number, number)
	if crew == 1 then
		return localCrowd, math.floor(localCrowd * SOLO.gunWakes)
	end
	local most = 3 + crew + since
	return most, most * 2
end

function Pace.crowd(crew: number, since: number): (number, number)
	if crew == 1 then return Pace.want(crew, since, 1), 4 + since end
	return 2 + crew + since, 3 + 3 * crew + since
end

return Pace
