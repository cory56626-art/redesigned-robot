--!strict
-- The nock, moving shaft and impact all follow the same parabola.
local Flight = { step = 1/30, steps = 54 }

function Flight.launch(dir: Vector3, draw: number): Vector3
	return dir.Unit * (92 + 98 * math.sqrt(draw))
end

function Flight.advance(vel: Vector3, dt: number): (Vector3, Vector3)
	local v = vel - Vector3.yAxis * (38*dt)
	return (vel+v)*(.5*dt), v
end

return Flight
