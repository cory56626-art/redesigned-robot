--!strict
-- Damped springs, solved exactly, so they feel the same at 20 frames a second and at 120.
local Spring = {}

local exp, sin, cos, sqrt = math.exp, math.sin, math.cos, math.sqrt

-- One step's coefficients: x' = goal + (x - goal) * a + v * b;  v' = (x - goal) * c + v * d
function Spring.coef(freq: number, damp: number, dt: number): (number, number, number, number)
	local w = freq * 6.283185
	if damp < 0.999 then
		local e = exp(-damp * w * dt)
		local wd = w * sqrt(1 - damp * damp)
		local s, c = sin(wd * dt), cos(wd * dt)
		local k = damp * w / wd
		return e * (c + k * s), e * s / wd, -e * w * w / wd * s, e * (c - k * s)
	end
	local e = exp(-w * dt)
	return e * (1 + w * dt), e * dt, -e * w * w * dt, e * (1 - w * dt)
end

function Spring.num(x: number, v: number, goal: number, freq: number, damp: number, dt: number): (number, number)
	local a, b, c, d = Spring.coef(freq, damp, dt)
	local o = x - goal
	return goal + o * a + v * b, o * c + v * d
end

function Spring.vec(x: Vector3, v: Vector3, goal: Vector3, freq: number, damp: number, dt: number): (Vector3, Vector3)
	local a, b, c, d = Spring.coef(freq, damp, dt)
	local o = x - goal
	return goal + o * a + v * b, o * c + v * d
end

-- How far to move toward a goal this frame so it closes `rate` of the gap per second, whatever the frame rate
function Spring.ease(rate: number, dt: number): number
	return 1 - exp(-rate * dt)
end

return Spring
