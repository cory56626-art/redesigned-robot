--!strict
--!optimize 2
-- How the infected find their way. Every room is a cell; doorways, doors and windows are the ways between; everything
-- outdoors is one more cell. Going through a closed or boarded way costs what it would take to break it, so without
-- being told to, they look for the gap you left. The county itself is a few stretches of country (south of the creek, the
-- farm, the town, the harbour, the point) with a way through here and there from one to another.
local Land = require(script.Parent.Land)
local Plan = require(script.Parent.Plan)

export type Way = {
	id: number, house: number, kind: string, pos: Vector3, normal: Vector3, a: number, b: number, width: number, sill: number,
	cost: number, -- of getting through as things stand, in studs of walking
	shut: boolean, -- something solid is in the way right now
}
export type Leg = { at: Vector3, way: Way? }
type House = { plan: Plan.Blueprint, built: Plan.Built, cf: CFrame, inv: CFrame, id: number, at: Vector3, wide: number, side: number, edge: boolean? }
-- A stretch of country with nothing but buildings in the way: their corners, which of them see each other, and how far
-- it is from any one to any other
type Country = { houses: { House }, nodes: { Vector3 }, dist: { number }, from: { number } }
-- A way between two of them, and how far along it each of its points is
type Link = { a: number, b: number?, line: { Vector3 }, gone: { number }, on: (Vector3) -> boolean, shut: (() -> boolean)? }

local Nav = {}

Nav.ways = {} :: { Way }
Nav.houses = {} :: { House }

local FLAT = Vector3.new(1, 0, 1)
local huge = math.huge

Nav.side = Land.side -- which stretch of country a place is in

local countries: { [number]: Country } = {}
local links: { Link } = {}
local spans: { [number]: number } = {}

function Nav.addHouse(id: number, plan: Plan.Blueprint, built: Plan.Built, cf: CFrame)
	local mid = cf * Vector3.new((built.x0 + built.x1) / 2, 0, (built.z0 + built.z1) / 2)
	local h: House = { plan = plan, built = built, cf = cf, inv = cf:Inverse(), id = id, at = mid * FLAT, wide = Vector3.new(built.x1 - built.x0, 0, built.z1 - built.z0).Magnitude / 2, side = Nav.side(mid) }
	table.insert(Nav.houses, h)
	countries[h.side] = nil
	table.clear(spans)
end

-- Something big that has no inside: a building nobody can get into, a bus across the road
function Nav.addBlock(cf: CFrame, size: Vector3)
	local x, z = size.X / 2, size.Z / 2
	Nav.addHouse(0, { name = "", x = 0, z = 0, turn = 0, base = 0, height = size.Y, rooms = {}, gaps = {}, dress = {}, siding = {}, trim = {}, roof = {}, roofPitch = 0 }, { walls = {}, portals = {}, x0 = -x, z0 = -z, x1 = x, z1 = z }, cf)
end

-- A drop. They'll go round by the steps sooner than walk off it, but nothing stops them going over
function Nav.addEdge(cf: CFrame, size: Vector3)
	Nav.addBlock(cf, size)
	Nav.houses[#Nav.houses].edge = true
end

-- Which cell a point is in: 0 outdoors, otherwise house * 100 + room
function Nav.cell(p: Vector3): number
	for _, h in Nav.houses do
		local dx, dz = p.X - h.at.X, p.Z - h.at.Z
		if h.id > 0 and dx * dx + dz * dz < h.wide * h.wide then
			local l = h.inv * p
			if l.X > h.built.x0 and l.X < h.built.x1 and l.Z > h.built.z0 and l.Z < h.built.z1 then
				local r = Plan.roomAt(h.plan, l.X, l.Z)
				if r > 0 then
					return h.id * 100 + r
				end
			end
		end
	end
	return 0
end

-- The same, but standing in the thickness of a wall counts as being in the nearest room
function Nav.near(p: Vector3): number
	for _, h in Nav.houses do
		local dx, dz = p.X - h.at.X, p.Z - h.at.Z
		if h.id > 0 and dx * dx + dz * dz < h.wide * h.wide then
			local l = h.inv * p
			if l.X > h.built.x0 and l.X < h.built.x1 and l.Z > h.built.z0 and l.Z < h.built.z1 then
				local best, d = 0, huge
				for i, r in h.plan.rooms do
					local ex, ez = math.max(r.x0 - l.X, 0, l.X - r.x1), math.max(r.z0 - l.Z, 0, l.Z - r.z1)
					if ex + ez < d then
						best, d = i, ex + ez
					end
				end
				return h.id * 100 + best
			end
		end
	end
	return 0
end

-- Is this inside a building, or this near the outside of one?
function Nav.close(x: number, z: number, gap: number): boolean
	for _, h in Nav.houses do
		local l = h.inv * Vector3.new(x, 0, z)
		if l.X > h.built.x0 - gap and l.X < h.built.x1 + gap and l.Z > h.built.z0 - gap and l.Z < h.built.z1 + gap then
			return true
		end
	end
	return false
end

-- does the line between two outdoor points cut through one of these buildings?
local function crosses(a: Vector3, b: Vector3, houses: { House }): boolean
	local abx, abz = b.X - a.X, b.Z - a.Z
	local long = abx * abx + abz * abz
	for _, h in houses do
		-- nowhere near it?
		local hx, hz = h.at.X - a.X, h.at.Z - a.Z
		local t = if long > 1e-6 then math.clamp((hx * abx + hz * abz) / long, 0, 1) else 0
		local ex, ez = hx - abx * t, hz - abz * t
		local r = h.wide + 2
		if ex * ex + ez * ez < r * r then
			local p, q = h.inv * a, h.inv * b
			local x0, x1, z0, z1 = h.built.x0 - 1.4, h.built.x1 + 1.4, h.built.z0 - 1.4, h.built.z1 + 1.4
			local dx, dz = q.X - p.X, q.Z - p.Z
			local t0: number, t1: number = 0, 1
			local miss = false
			-- one pair of walls, then the other
			if math.abs(dx) < 1e-6 then
				miss = p.X < x0 or p.X > x1
			else
				local u: number, v: number = (x0 - p.X) / dx, (x1 - p.X) / dx
				if u > v then
					u, v = v, u
				end
				t0 = if u > t0 then u else t0
				t1 = if v < t1 then v else t1
			end
			if math.abs(dz) < 1e-6 then
				miss = miss or p.Z < z0 or p.Z > z1
			else
				local u: number, v: number = (z0 - p.Z) / dz, (z1 - p.Z) / dz
				if u > v then
					u, v = v, u
				end
				t0 = if u > t0 then u else t0
				t1 = if v < t1 then v else t1
			end
			if not miss and t1 - t0 > 0.004 then
				return true
			end
		end
	end
	return false
end

local function country(side: number): Country
	local c = countries[side]
	if c then
		return c
	end
	local houses: { House } = {}
	for _, h in Nav.houses do
		if h.side == side then
			table.insert(houses, h)
		end
	end
	local g = 2.4
	local nodes: { Vector3 } = {}
	for _, h in houses do
		local b = h.built
		for _, k in { { b.x0 - g, b.z0 - g }, { b.x1 + g, b.z0 - g }, { b.x1 + g, b.z1 + g }, { b.x0 - g, b.z1 + g } } do
			local p = (h.cf * Vector3.new(k[1], 0, k[2])) * FLAT
			-- a corner that's up against the building next door is no use to anyone
			if not crosses(p, p + Vector3.new(0.01, 0, 0), houses) then
				table.insert(nodes, p)
			end
		end
	end
	local n = #nodes
	local dist, from = table.create(n * n, huge), table.create(n * n, 0)
	for i = 1, n do
		dist[(i - 1) * n + i] = 0
		for j = i + 1, n do
			if not crosses(nodes[i], nodes[j], houses) then
				local d = (nodes[i] - nodes[j]).Magnitude
				dist[(i - 1) * n + j], dist[(j - 1) * n + i] = d, d
				from[(i - 1) * n + j], from[(j - 1) * n + i] = i, j
			end
		end
	end
	for k = 1, n do
		local kr = (k - 1) * n
		for i = 1, n do
			local ir = (i - 1) * n
			local ik = dist[ir + k]
			if ik < huge and i ~= k then
				for j = 1, n do
					local d = ik + dist[kr + j]
					if d < dist[ir + j] then
						dist[ir + j] = d
						from[ir + j] = from[kr + j]
					end
				end
			end
		end
	end
	local made: Country = { houses = houses, nodes = nodes, dist = dist, from = from }
	countries[side] = made
	return made
end

-- the corners that can be seen from somewhere
local function sees(p: Vector3, c: Country): { number }
	local out = {}
	for i, q in c.nodes do
		if not crosses(p, q, c.houses) then
			table.insert(out, i)
		end
	end
	return out
end

-- the best way between two places that can't see each other: the first corner, the last, and how far it is
local function through(a: Vector3, sa: { number }, b: Vector3, sb: { number }, c: Country): (number, number, number)
	local best, first, last = huge, 0, 0
	local n = #c.nodes
	for _, i in sa do
		local d0 = (c.nodes[i] - a).Magnitude
		if d0 < best then
			for _, j in sb do
				local d = d0 + c.dist[(i - 1) * n + j] + (c.nodes[j] - b).Magnitude
				if d < best then
					best, first, last = d, i, j
				end
			end
		end
	end
	return best, first, last
end

-- The way round the buildings between two places in the same country
local function round(a: Vector3, b: Vector3, side: number): ({ Vector3 }, number)
	a *= FLAT
	b *= FLAT
	local c = country(side)
	if not crosses(a, b, c.houses) then
		return {}, (b - a).Magnitude
	end
	local d, first, last = through(a, sees(a, c), b, sees(b, c), c)
	if first == 0 then
		return {}, (b - a).Magnitude * 1.5
	end
	local out = {}
	local n = #c.nodes
	local k = last
	while k ~= first and k ~= 0 do
		table.insert(out, 1, c.nodes[k])
		k = c.from[(first - 1) * n + k]
	end
	table.insert(out, 1, c.nodes[first])
	return out, d
end

-- The way between two stretches of country: a line that starts in the one and ends in the other, or that doesn't go
-- anywhere, like a pier. on says whether somebody's part of the way along it already; shut, whether nobody can cross
function Nav.addLink(a: number, b: number?, line: { Vector3 }, on: (Vector3) -> boolean, shut: (() -> boolean)?)
	local flat: { Vector3 }, gone: { number } = {}, { 0 }
	for i, p in line do
		table.insert(flat, p * FLAT)
		if i > 1 then
			table.insert(gone, gone[i - 1] + (flat[i] - flat[i - 1]).Magnitude)
		end
	end
	table.insert(links, { a = a, b = b, line = flat, gone = gone, on = on, shut = shut })
	table.clear(spans)
end

-- The creek, and the one way over it. The deck runs along Z in its own frame
function Nav.addBridge(a: number, b: number, cf: CFrame, wide: number, long: number)
	local inv, top = cf:Inverse(), cf.Position.Y
	local p, q = cf * Vector3.new(0, 0, long / 2 + 1.5), cf * Vector3.new(0, 0, -long / 2 - 1.5)
	if Nav.side(p) ~= a then
		p, q = q, p
	end
	Nav.addLink(a, b, { p, q }, function(at: Vector3): boolean
		local l = inv * Vector3.new(at.X, top, at.Z)
		return math.abs(l.X) < wide / 2 + 0.3 and math.abs(l.Z) < long / 2 and at.Y > top - 3
	end)
end

-- how far along a link somebody is: the number of the last point behind them, and how far off the line
local function along(l: Link, p: Vector3): number
	local best, at = huge, 1
	for i = 1, #l.line - 1 do
		local a, d = l.line[i], l.line[i + 1] - l.line[i]
		local t = math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
		local m = (a + d * t - p).Magnitude
		if m < best then
			best, at = m, i + t
		end
	end
	return at
end

-- the link somebody's on, if they're on one
local function crossing(p: Vector3): number
	for k, l in links do
		if l.on(p) then
			return k
		end
	end
	return 0
end

-- Each link has two ends, and every end's a place to make for: end 1 of link 3 is number 5, end 2 is number 6
local function port(k: number): (Vector3, number?)
	local l = links[(k + 1) // 2]
	if k % 2 == 1 then
		return l.line[1], l.a
	end
	return l.line[#l.line], l.b
end
-- how far it is across country from one end to another
local function span(i: number, j: number): number
	local key = if i < j then i * 64 + j else j * 64 + i
	local d = spans[key]
	if not d then
		local p, side = port(math.min(i, j))
		local q = port(math.max(i, j))
		local _, far = round(p, q, side :: number)
		d = far
		spans[key] = d
	end
	return d
end

-- The way between two outdoor places, round buildings, over the bridge and through the cuttings if it has to be: the
-- points to pass, how far it is, and whether it's cut off, in which case it goes as far as it can. ever: as if nothing were
function Nav.around(from: Vector3, to: Vector3, ever: boolean?): ({ Vector3 }, number, boolean)
	local k0, k1 = crossing(from), crossing(to)
	local a, b = from * FLAT, to * FLAT
	local s0, s1 = if k0 == 0 then Nav.side(from) else 0, if k1 == 0 then Nav.side(to) else 0
	if k0 == 0 and k1 == 0 and s0 == s1 then
		local list, d = round(a, b, s0)
		return list, d, false
	end
	local out: { Vector3 } = {}
	local total = 0
	local at = a
	local function go(p: Vector3)
		total += (p - at).Magnitude
		table.insert(out, p)
		at = p
	end
	-- along a link, from so far along it to so far along it; both ends counted unless they're where we are, or where we're going
	local function follow(l: Link, t0: number, t1: number, last: boolean)
		if t1 > t0 then
			for i = math.floor(t0) + 1, math.ceil(t1) - (if last then 1 else 0) do
				go(l.line[i])
			end
		else
			for i = math.ceil(t0) - 1, math.floor(t1) + (if last then 1 else 0), -1 do
				go(l.line[i])
			end
		end
	end
	if k0 == k1 and k0 ~= 0 then
		local l = links[k0]
		follow(l, along(l, a), along(l, b), true)
		total += (b - at).Magnitude
		return out, total, false
	end

	-- which ends to go by, worked out roughly, as if there were nothing in the way at this end or that
	local n = #links * 2
	local best, prev, done, ends = table.create(n, huge), table.create(n, 0), table.create(n, false), table.create(n, huge)
	for k = 1, n do
		local p, side = port(k)
		if (k + 1) // 2 == k0 then
			local l = links[k0]
			local t = along(l, a)
			local i = math.floor(t)
			local here = l.gone[i] + ((l.gone[i + 1] or l.gone[i]) - l.gone[i]) * (t - i)
			best[k] = if k % 2 == 1 then here else l.gone[#l.gone] - here
		elseif k0 == 0 and side == s0 then
			best[k] = (p - a).Magnitude
		end
		if (k + 1) // 2 == k1 then
			local l = links[k1]
			local t = along(l, b)
			local i = math.floor(t)
			local there = l.gone[i] + ((l.gone[i + 1] or l.gone[i]) - l.gone[i]) * (t - i)
			ends[k] = if k % 2 == 1 then there else l.gone[#l.gone] - there
		elseif k1 == 0 and side == s1 then
			ends[k] = (p - b).Magnitude
		end
	end
	local low, last = huge, 0
	for _ = 1, n do
		local k, d = 0, huge
		for i = 1, n do
			if not done[i] and best[i] < d then
				k, d = i, best[i]
			end
		end
		if k == 0 or d >= low then
			break
		end
		done[k] = true
		if d + ends[k] < low then
			low, last = d + ends[k], k
		end
		local other = if k % 2 == 1 then k + 1 else k - 1
		local long = links[(k + 1) // 2].gone
		if d + long[#long] < best[other] then
			best[other], prev[other] = d + long[#long], k
		end
		local _, side = port(k)
		if side then
			for j = 1, n do
				if not done[j] and (j + 1) // 2 ~= (k + 1) // 2 then
					local _, its = port(j)
					if its == side then
						local m = d + span(k, j)
						if m < best[j] then
							best[j], prev[j] = m, k
						end
					end
				end
			end
		end
	end
	if last == 0 then
		return out, (b - a).Magnitude * 2, false
	end
	local way: { number } = {}
	while last ~= 0 do
		table.insert(way, 1, last)
		last = prev[last]
	end

	-- and now properly
	local cut = false
	local on = k0 -- the link we're on
	for i, k in way do
		local p, side = port(k)
		local which = (k + 1) // 2
		local l = links[which]
		local far = if k % 2 == 1 then 1 else #l.line
		if on == which then
			-- (the last stretch of a link, or the whole of one)
			local t0 = if i == 1 then along(l, a) else (if far == 1 then #l.line else 1)
			follow(l, t0, far, false)
			on = 0
		else
			local list, d = round(at, p, side :: number)
			for _, q in list do
				table.insert(out, q)
			end
			total += d
			at = p
			table.insert(out, p)
			-- over the link next, or on from this end of it?
			local nxt = way[i + 1]
			on = if (nxt and (nxt + 1) // 2 == which) or (not nxt and which == k1) then which else 0
			if on ~= 0 and l.shut and not ever and l.shut() then
				cut = true
				break
			end
		end
	end
	if cut then
		return out, total + 1e4, true
	end
	if k1 ~= 0 then
		local l = links[k1]
		local k = way[#way]
		follow(l, if k % 2 == 1 then 1 else #l.line, along(l, b), true)
		total += (b - at).Magnitude
	else
		local list, d = round(at, b, s1)
		for _, q in list do
			table.insert(out, q)
		end
		total += d
	end
	return out, total, false
end

-- The ways in and out of a house
local index: { [number]: { Way } } = {}
local indexed = 0
local function waysOf(house: number): { Way }
	if indexed ~= #Nav.ways then
		table.clear(index)
		for _, w in Nav.ways do
			index[w.house] = index[w.house] or {}
			table.insert(index[w.house], w)
		end
		indexed = #Nav.ways
	end
	return index[house] or {}
end

-- just outside a way, on the given side
function Nav.beside(w: Way, cell: number, gap: number): Vector3
	return w.pos + w.normal * (if cell == w.b then gap else -gap)
end

-- somewhere to stand in a house, picked with two numbers from 0 to 1; nil if they land in a wall
function Nav.inside(id: number, u: number, v: number): Vector3?
	for _, h in Nav.houses do
		if h.id == id then
			local b = h.built
			local p = h.cf * Vector3.new(b.x0 + 2 + (b.x1 - b.x0 - 4) * u, 0, b.z0 + 2 + (b.z1 - b.z0 - 4) * v)
			return if Nav.cell(p) ~= 0 then p else nil
		end
	end
	return nil
end

-- Up to the front door of whatever house `to` is in, through it, and on. For something with manners.
function Nav.front(from: Vector3, to: Vector3): { Leg }?
	local id = Nav.cell(to) // 100
	for _, w in waysOf(id) do
		if w.kind == "door" and (w.a == 0 or w.b == 0) then
			local legs: { Leg } = {}
			local list, _, cut = Nav.around(from, Nav.beside(w, 0, 3.4))
			for _, p in list do
				table.insert(legs, { at = p, way = nil })
			end
			if cut then
				return legs
			end
			table.insert(legs, { at = Nav.beside(w, 0, 3.4), way = nil })
			local inner = if w.a == 0 then w.b else w.a
			local at = Nav.beside(w, inner, 1.7)
			table.insert(legs, { at = at, way = w })
			for _, l in Nav.path(at, to, 0.8, "doors") do
				table.insert(legs, l)
			end
			return legs
		end
	end
	return nil
end

-- Outside a way, and what can be seen from there; and how far it is from one to another. None of it ever changes.
local spots: { [number]: { at: Vector3, side: number, sees: { number } } } = {}
local gaps: { [number]: number } = {}
local function spot(w: Way): { at: Vector3, side: number, sees: { number } }
	local s = spots[w.id]
	if not s then
		local at = Nav.beside(w, 0, 2) * FLAT
		local side = Nav.side(at)
		s = { at = at, side = side, sees = sees(at, country(side)) }
		spots[w.id] = s
	end
	return s
end
local function between(v: Way, w: Way): number
	local key = if v.id < w.id then v.id * 16384 + w.id else w.id * 16384 + v.id
	local d = gaps[key]
	if not d then
		local a, b = spot(v), spot(w)
		if a.side ~= b.side then
			local _, far = Nav.around(a.at, b.at, true)
			d = far
		else
			local c = country(a.side)
			d = if crosses(a.at, b.at, c.houses) then (through(a.at, a.sees, b.at, b.sees, c)) else (a.at - b.at).Magnitude
		end
		gaps[key] = d
	end
	return d
end

-- The way from one place to another. effort scales how much a shut way puts it off (0: goes straight for whatever's
-- nearest). fit: "small" squeezes through anything, "doors" won't go through a window.
function Nav.path(from: Vector3, to: Vector3, effort: number, fit: string?): { Leg }
	local c0, c1 = Nav.near(from), Nav.near(to)
	local legs: { Leg } = {}
	if c0 == c1 then
		if c0 == 0 then
			local list, _, cut = Nav.around(from, to)
			for _, p in list do
				table.insert(legs, { at = p, way = nil })
			end
			if cut then
				return legs
			end
		end
		table.insert(legs, { at = to, way = nil })
		return legs
	end
	-- search over the ways in and out of the one or two houses it's a matter of
	local ways: { Way } = {}
	for _, h in { c0 // 100, if c1 // 100 ~= c0 // 100 then c1 // 100 else 0 } do
		if h > 0 then
			for _, w in waysOf(h) do
				if w.cost < 900 and not (fit ~= "small" and w.width < 2.4) and not (fit == "doors" and w.kind == "window") then
					table.insert(ways, w)
				end
			end
		end
	end
	local n = #ways
	local dist, prev, side, done = table.create(n, huge), table.create(n, 0), table.create(n, 0), table.create(n, false)
	-- how far each way out is from where it's standing
	local here = from * FLAT
	local seen: { number }? = nil
	local land, there = if crossing(from) > 0 then 0 else Nav.side(from), country(Nav.side(from))
	local function first(w: Way): number
		if c0 ~= 0 then
			return ((from - Nav.beside(w, c0, 2)) * FLAT).Magnitude
		end
		local s = spot(w)
		if s.side ~= land then
			local _, d = Nav.around(from, s.at)
			return d
		end
		if not crosses(here, s.at, there.houses) then
			return (here - s.at).Magnitude
		end
		seen = seen or sees(here, there)
		return (through(here, seen :: { number }, s.at, s.sees, there))
	end
	for i, w in ways do
		if w.a == c0 or w.b == c0 then
			dist[i] = first(w) + w.cost * effort
			side[i] = if w.a == c0 then w.b else w.a
		end
	end
	local last = 0
	for _ = 1, n do
		local at, low = 0, huge
		for i = 1, n do
			if not done[i] and dist[i] < low then
				at, low = i, dist[i]
			end
		end
		if at == 0 then
			break
		end
		done[at] = true
		local w = ways[at]
		local cell = side[at]
		if cell == c1 then
			last = at
			break
		end
		for i, x in ways do
			if not done[i] and (x.a == cell or x.b == cell) then
				local d = low + (if cell == 0 then between(w, x) else ((Nav.beside(w, cell, 2) - Nav.beside(x, cell, 2)) * FLAT).Magnitude) + x.cost * effort + 3
				if d < dist[i] then
					dist[i], prev[i], side[i] = d, at, if x.a == cell then x.b else x.a
				end
			end
		end
	end
	if last == 0 then
		table.insert(legs, { at = to, way = nil })
		return legs
	end
	local chain: { number } = {}
	while last ~= 0 do
		table.insert(chain, 1, last)
		last = prev[last]
	end
	local cell, at = c0, from
	for _, i in chain do
		local w = ways[i]
		local near = Nav.beside(w, cell, 1.7)
		if cell == 0 then
			local list, _, cut = Nav.around(at, Nav.beside(w, 0, 2.6))
			for _, p in list do
				table.insert(legs, { at = p, way = nil })
			end
			if cut then
				return legs
			end
		end
		table.insert(legs, { at = near, way = nil })
		cell = side[i]
		at = Nav.beside(w, cell, 1.7)
		table.insert(legs, { at = at, way = w })
	end
	if cell == 0 then
		local list, _, cut = Nav.around(at, to)
		for _, p in list do
			table.insert(legs, { at = p, way = nil })
		end
		if cut then
			return legs
		end
	end
	table.insert(legs, { at = to, way = nil })
	return legs
end

return Nav
