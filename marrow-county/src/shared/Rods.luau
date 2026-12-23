--!strict
--!optimize 2
-- How a Dowser finds its way: fingers grown as long as canes, and always at it. Where the tips of each hand are, and
-- everything they touch. It taps the way anybody would, two or three together and then a wait; and when it stops
-- tapping, it's listening.
local UP = Vector3.yAxis

export type Tap = { at: Vector3, normal: Vector3, hard: number, wall: boolean }
export type Rod = { at: Vector3, from: Vector3, to: Vector3, normal: Vector3, wall: boolean, u: number, T: number, wait: number, left: number, planted: boolean, flex: number }
export type Give = {
	sh: Vector3, -- the shoulder this hand hangs from
	x: Vector3, v: Vector3, -- the ground between its feet, and how fast that's going by
	fwd: Vector3, right: Vector3, mood: string, hit: number?, seed: number, clock: number, reach: number,
	ground: (from: Vector3, down: number) -> (Vector3?, Vector3?),
	wall: ((from: Vector3, to: Vector3) -> (Vector3?, Vector3?))?,
	taps: { Tap },
}

local Rods = {
	LONG = 3.15, -- wrist to the end of the longest
	SET = 0.175, -- how far they've grown in toward the palm
}

local random, min, max, clamp, exp, sin, cos, sqrt = math.random, math.min, math.max, math.clamp, math.exp, math.sin, math.cos, math.sqrt

local function between(a: number, b: number): number
	return a + (b - a) * random()
end
local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

function Rods.new(at: Vector3): Rod
	return { at = at, from = at, to = at, normal = UP, wall = false, u = 1, T = 0.2, wait = between(0.1, 1), left = 0, planted = false, flex = 0 }
end

-- Somewhere it could put the ends of them: on the floor in front of it, or whatever stands in the way of that
local function pick(r: Rod, s: number, g: Give, near: number, far: number, wide: number, high: number)
	local p = g.x + g.v * r.T + g.fwd * between(near, far) + g.right * (s * between(-0.15, wide))
	local n = UP
	r.wall = false
	if high > 0 then
		p += UP * between(high * 0.45, high) + g.fwd * 1.4
	else
		local at, normal = g.ground(p + UP * 1.6, 4)
		if at then
			p, n = at, normal or UP
		end
	end
	-- no further than it can stretch
	local d = p - g.sh
	local flat = Vector3.new(d.X, 0, d.Z)
	local most = sqrt(max(0.4, g.reach * g.reach * 0.98 - d.Y * d.Y))
	if flat.Magnitude > most then
		p = Vector3.new(g.sh.X, p.Y, g.sh.Z) + flat.Unit * most
	end
	if g.wall then
		local at, normal = g.wall(g.sh, p + n * 0.04)
		if at then
			p, n = at, normal or -g.fwd
			r.wall = math.abs(n.Y) < 0.6
		end
	end
	r.to, r.normal = p, n
end

-- One hand (s: -1 left, 1 right) for one frame. Returns where the tips are
function Rods.hand(r: Rod, s: number, dt: number, g: Give): Vector3
	r.flex *= exp(-dt * 16)
	if g.mood == "curious" then
		-- down on the ground with both of them, and not a sound
		if not r.planted or ((r.to - g.x) * Vector3.new(1, 0, 1)).Magnitude > 3.2 then
			pick(r, s, g, 1.5, 1.9, 1.5, 0)
			r.to += g.right * (s * 0.5)
			r.planted = true
		end
		r.at = r.at:Lerp(r.to, 1 - exp(-dt * 8))
		r.wait, r.left, r.u = 0.12, 0, 1
		-- a shiver in them, all the same
		return r.at + g.right * (0.02 * sin(g.clock * 47 + s)) + UP * (0.015 * sin(g.clock * 61))
	end
	r.planted = false
	if g.mood == "attack" and g.hit then
		-- both hands round in one sweep, low enough to take you off your feet
		local h = g.hit :: number
		local side = if g.seed % 2 == 0 then 1 else -1
		local a, high, out
		local late = if s == side then 0 else 0.05
		if h > 0.12 then
			local q = smooth(1 - (h - 0.12) / 0.34)
			a, high, out = side * (0.35 + 1.5 * q) + s * 0.12, 1.4 + 3.2 * q, 3.1
		else
			local q = smooth((0.12 - h - late) / 0.26)
			a, high, out = side * (1.85 - 3.3 * q) + s * 0.12, 4.6 - 2.1 * q, 3.1 + 1.6 * sin(math.pi * min(1, q * 1.1))
		end
		local p = g.x + (g.fwd * cos(a) + g.right * sin(a)) * out + UP * high
		r.at = r.at:Lerp(p, 1 - exp(-dt * 34))
		r.wait, r.left, r.u = 0.25, 0, 1
		return r.at
	end
	local quick = g.mood == "hunt" or g.mood == "bash"
	-- ("loom": it's come up against a window, and it's finding out how big)
	local high = if g.mood == "bash" then 4.6 elseif g.mood == "loom" then 7.2 else 0
	if r.wait > 0 then
		r.wait -= dt
		-- held off a little way, coming along with the rest of it
		local hover: Vector3
		if r.left > 0 and not quick then
			hover = r.to + r.normal * 0.22
		else
			hover = g.x + g.fwd * (if quick then 3.4 else 3) + g.right * (s * 0.9) + UP * (if high > 0 then high * 0.65 else 0.5)
			if g.wall then
				local at, n = g.wall(g.sh, hover)
				if at then
					hover = at + (n or UP) * 0.25
				end
			end
		end
		r.at = r.at:Lerp(hover, 1 - exp(-dt * (if r.left > 0 then 30 else 7)))
		if r.wait <= 0 then
			r.from, r.u = r.at, 0
			if r.left > 0 and not quick then
				r.left -= 1
				r.to += Vector3.new(between(-0.12, 0.12), 0, between(-0.12, 0.12)) * (if r.wall then 0 else 1)
				r.T = between(0.07, 0.11)
			else
				r.T = if quick then between(0.08, 0.13) else between(0.15, 0.24)
				pick(r, s, g, if quick then 2.8 else 2.3, if quick then 4.2 else 3.8, if quick then 1.1 else 1.7, high)
				r.left = if quick then 0 else ({ 0, 0, 1, 1, 1, 2 })[random(1, 6)]
			end
		end
	else
		r.u += dt / r.T
		local u = min(r.u, 1)
		-- up a little, and then down hard
		local lift = r.normal * (sin(math.pi * min(1, u * 1.25)) * 0.28 * (1 - u))
		r.at = r.from:Lerp(r.to, u * u) + lift
		if r.u >= 1 then
			r.at, r.flex = r.to, 1
			table.insert(g.taps, { at = r.to, normal = r.normal, hard = (if quick then between(0.55, 0.85) else between(0.6, 1)), wall = r.wall })
			r.wait = if r.left > 0 then between(0.05, 0.12) elseif quick then between(0.03, 0.14) else between(0.4, 1.7)
		end
	end
	return r.at
end

return Rods
