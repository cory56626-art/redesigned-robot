--!strict
--!optimize 2
--!native
-- Where the water's edge has got to, all along the coast, and how much of a noise it's making from wherever you are. The
-- picture of the waves, the sound of them, and what the infected can and can't hear over them all come from here.
local Hash = require(script.Parent.Hash)
local Land = require(script.Parent.Land)

-- One place on the shore: which way the sea is, how the ground goes down into it, and how far out it's dry
export type Post = {
	at: Vector3, out: Vector3, wall: boolean, high: { number }, need: number, lag: number, long: number, joined: boolean, edge: number, level: number,
	line: number, last: number, d: number, -- (these three are for whoever's drawing it)
}

local Shore = { posts = {} :: { Post }, ready = false, point = 1 }

local STEP, BACK = 4, 16 -- studs between one height and the next, and how far up the beach they start
local posts = Shore.posts
local max, min, clamp, floor, sqrt, log10 = math.max, math.min, math.clamp, math.floor, math.sqrt, math.log10

local function post(at: Vector3, out: Vector3, wall: boolean)
	local p: Post = {
		at = at, out = out, wall = wall, high = {}, need = if at.X > 330 and at.Z > 480 then 14 else 49, lag = 1.5 * Hash.wander(#posts * 0.23, 9), long = 0, joined = false, edge = 0, level = 1e3,
		line = 0, last = -1, d = 1e3,
	}
	table.insert(posts, p)
end

do
	-- along it, every so often
	local line = Land.shore
	local left = 0
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local d = b - a
		local long = d.Magnitude
		local out = Vector3.new(-d.Z, 0, d.X) / long
		local at = left
		while at < long do
			local p = a + d * (at / long)
			if p.Z < 610 then
				post(p, out, p.X > 412 and p.X < 632 and p.Z < 304)
			end
			at += 11
		end
		left = at - long
	end
	Shore.point = #posts + 1 -- the first of them that's on Gannet Point
	local n = 28
	for i = 0, n do
		local a = -i / n * 6.2832
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		post(Land.POINT * Vector3.new(1, 0, 1) + Vector3.new(out.X * 52, 0, out.Z * 43), out, false)
	end
	for i, p in posts do
		local q = posts[i + 1]
		if q then
			p.long = (q.at - p.at).Magnitude
			p.joined = p.long < 20
		end
	end
end

-- Works out how the ground goes at this many more of them; true once it's all done
function Shore.fill(count: number): boolean
	if Shore.ready then
		return true
	end
	for _, p in posts do
		if #p.high < p.need then
			if count <= 0 then
				return false
			end
			for k = #p.high + 1, p.need do
				local o = (k - 1) * STEP - BACK
				p.high[k] = Land.height(p.at.X + p.out.X * o, p.at.Z + p.out.Z * o)
			end
			count -= 1
		end
	end
	Shore.ready = true
	return true
end

-- how high the ground is this far out from a post
function Shore.ground(p: Post, o: number): number
	local u = clamp((o + BACK) / STEP + 1, 1, #p.high - 0.001)
	local i = floor(u)
	return p.high[i] + (p.high[i + 1] - p.high[i]) * (u - i)
end

-- how far out from its post the water's edge is, at this level
local function edge(p: Post, level: number): number
	local first = if p.wall then 5 else 1
	for k = first, #p.high do
		if p.high[k] < level then
			if k == first then
				return if p.wall then 0.5 else -BACK
			end
			local a, b = p.high[k - 1], p.high[k]
			return (k - 2 + (a - level) / max(a - b, 0.01)) * STEP - BACK
		end
	end
	return 1e3
end

function Shore.settle(p: Post, level: number)
	if #p.high >= p.need and math.abs(p.level - level) > 0.025 then
		p.level = level
		p.edge = edge(p, level)
	end
end

-- How far it is to the nearest of the water, for something on the coast; remembered a few strides at a time
local known: { [number]: number } = {}
local at = 1e3
function Shore.far(x: number, z: number, level: number): number
	if math.abs(level - at) > 0.12 then
		at = level
		table.clear(known)
		for _, p in posts do
			Shore.settle(p, level)
		end
	end
	local key = floor(x / 8) * 4096 + floor(z / 8)
	local d = known[key]
	if not d then
		local best = 1e6
		for _, p in posts do
			if p.edge < 900 then
				local dx, dz = p.at.X + p.out.X * p.edge - x, p.at.Z + p.out.Z * p.edge - z
				best = min(best, dx * dx + dz * dz)
			end
		end
		d = sqrt(best)
		known[key] = d
	end
	return d
end

-- How loud it is that far off, in the same decibels as everything else (Acoustics). surf: how much of a wave there is just
-- now, 0 to 1. Between one wave and the next it covers next to nothing; as a big one goes over you could run along the
-- edge of it and not be heard. From the town it's only there at all when it's one of those.
function Shore.loud(far: number, surf: number): number
	return 40 + 24 * surf - 10 * log10(1 + far / 10) - 0.045 * far
end

return Shore
