--!strict
-- Where something goes once it's left your hand. It's all worked out at the moment it's thrown, and handed round, so that
-- everyone sees it land in the same place: a few arcs end to end, with a bounce between each and the next.
local Flight = {}

export type Arc = { t: number, at: Vector3, vel: Vector3, sinks: boolean } -- sinks: it's under water, and only going down
export type Path = { arcs: { Arc }, till: number, rest: Vector3 } -- till: when it lies still, and where that is

type Cast = (from: Vector3, d: Vector3) -> (Vector3?, Vector3?)

local UP = Vector3.yAxis
local PULL = 52
Flight.PULL = PULL

-- How it leaves a hand: the way you're looking, and up a bit
function Flight.away(look: Vector3, going: Vector3): Vector3
	return (look + UP * 0.26).Unit * 54 + going * 0.6
end

local function along(a: Arc, s: number): Vector3
	return if a.sinks then a.at + a.vel * s else a.at + a.vel * s - UP * (0.5 * PULL * s * s)
end

-- keeps: how much of its bounce it keeps, 1 being all of it. One out of a pistol digs in where it hits
function Flight.path(from: Vector3, vel: Vector3, cast: Cast, water: (x: number, z: number) -> number, keeps: number?): Path
	local a: Arc = { t = 0, at = from, vel = vel, sinks = from.Y < water(from.X, from.Z) }
	local arcs = { a }
	local t, s, h = 0, 0, 1 / 40
	while t < 9 do
		local was = along(a, s)
		local d = along(a, s + h) - was
		local hit, normal = cast(was, d)
		if hit and normal then
			local f = if d.Magnitude > 1e-4 then math.clamp((hit - was).Magnitude / d.Magnitude, 0, 1) else 0
			t += h * f
			local v = if a.sinks then a.vel else a.vel - UP * (PULL * (s + h * f))
			local into = v:Dot(normal)
			local off = (v - normal * into) * 0.6 - normal * into * 0.34
			off *= keeps or 1
			local at = hit + normal * 0.09
			if a.sinks and normal.Y > 0.3 or off.Magnitude < 5 and normal.Y > 0.5 or #arcs > 8 then
				return { arcs = arcs, till = t, rest = at }
			end
			a = { t = t, at = at, vel = off, sinks = a.sinks }
			table.insert(arcs, a)
			s = 0
		else
			t += h
			s += h
			local at = was + d
			if not a.sinks and at.Y < water(at.X, at.Z) then
				-- it goes in, and most of what it had goes with it
				local v = a.vel - UP * (PULL * s)
				a = { t = t, at = at, vel = Vector3.new(v.X * 0.14, -6, v.Z * 0.14), sinks = true }
				table.insert(arcs, a)
				s = 0
			end
		end
	end
	return { arcs = arcs, till = t, rest = along(a, s) }
end

-- Where it's got to by now, how fast it's going, and which arc that is
function Flight.at(p: Path, t: number): (Vector3, Vector3, number)
	if t >= p.till then
		return p.rest, Vector3.zero, #p.arcs + 1
	end
	local n = 1
	for i, a in p.arcs do
		if a.t <= t then
			n = i
		end
	end
	local a = p.arcs[n]
	local s = math.max(0, t - a.t)
	return along(a, s), if a.sinks then a.vel else a.vel - UP * (PULL * s), n
end

return Flight
