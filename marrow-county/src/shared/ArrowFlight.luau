--!strict
-- The nock, moving shaft and impact all follow the same parabola.
local GRAVITY = 38
local Flight = { step = 1/30, steps = 54 }

function Flight.launch(dir: Vector3, draw: number): Vector3
	return dir.Unit * (92 + 98 * math.sqrt(draw))
end

function Flight.advance(vel: Vector3, dt: number): (Vector3, Vector3)
	local v = vel - Vector3.yAxis * (GRAVITY*dt)
	return (vel+v)*(.5*dt), v
end

-- Shorter of the two flight times to a point under gravity. Reject
-- unreachable points instead of pulling a weak shot above the target.
function Flight.aim(delta: Vector3, draw: number): Vector3?
	local speed = Flight.launch(Vector3.zAxis,draw).Magnitude
	local r2 = delta:Dot(delta)
	local k = speed*speed - GRAVITY*delta.Y
	local disc = k*k - GRAVITY*GRAVITY*r2
	if disc < 0 or k <= 0 or r2 < .001 then return nil end
	local t2 = 2*r2/(k+math.sqrt(disc))
	if t2 > (Flight.steps*Flight.step)^2 then return nil end
	return (delta + Vector3.yAxis*(.5*GRAVITY*t2)).Unit
end

return Flight
