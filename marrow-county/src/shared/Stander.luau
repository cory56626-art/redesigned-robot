--!strict
-- What the server and everybody's screens have to agree on about a Stander: whether it's in somebody's sight. It only ever
-- moves when it isn't.
local Stander = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

Stander.TALL = 9 -- to the ends of its fingers, near enough
Stander.LOOM = 6.4 -- how near it comes to stand over you
Stander.WAIT = 2.8 -- and for how long, before it does anything about it
Stander.WIND = 0.95 -- then from its arms going back to their coming down

-- Is something its size, standing there, anywhere on a screen that wide and that high (tangents of half of each)? slack is
-- how far past the edge counts as well
function Stander.within(eye: Vector3, ahead: Vector3, at: Vector3, wide: number, high: number, slack: number): boolean
	local d = at + UP * (Stander.TALL / 2) - eye
	local z = d:Dot(ahead)
	if (d * FLAT).Magnitude < 2.2 then
		return z > -1
	elseif z <= 0 then
		return false
	end
	local right = ahead:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	local x, y = math.abs(d:Dot(right)), math.abs(d:Dot(right:Cross(ahead)))
	return x < z * wide + 1.7 + slack and y < z * high + Stander.TALL / 2 + slack
end

-- How far off anybody could tell it from the dark. dark: 0 by day to 1; torch: they've a light on it; flash: there's lightning
function Stander.far(dark: number, torch: boolean, flash: number): number
	local far = 170 - 124 * dark
	return math.max(far, if torch then 74 else 0, if flash > 0.15 then 170 else 0)
end

return Stander
