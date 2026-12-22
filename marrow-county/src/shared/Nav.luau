--!strict
--!optimize 2
-- How the infected find their way. Every room is a cell; doorways, doors and windows are the ways between; everything
-- outdoors is one more cell. Going through a closed or boarded way costs what it would take to break it, so without
-- being told to, they look for the gap you left.
local Plan = require(script.Parent.Plan)

export type Way = {
	id: number, house: number, kind: string, pos: Vector3, normal: Vector3, a: number, b: number, width: number, sill: number,
	cost: number, -- of getting through as things stand, in studs of walking
	shut: boolean, -- something solid is in the way right now
}
export type Leg = { at: Vector3, way: Way? }

local Nav = {}

Nav.ways = {} :: { Way }
Nav.houses = {} :: { { plan: Plan.Blueprint, built: Plan.Built, cf: CFrame, inv: CFrame, id: number } }

local corners: { { Vector3 } } = {}
local FLAT = Vector3.new(1, 0, 1)

function Nav.addHouse(id: number, plan: Plan.Blueprint, built: Plan.Built, cf: CFrame)
	table.insert(Nav.houses, { plan = plan, built = built, cf = cf, inv = cf:Inverse(), id = id })
	local g = 2.4
	local list = {}
	for _, c in { { built.x0 - g, built.z0 - g }, { built.x1 + g, built.z0 - g }, { built.x1 + g, built.z1 + g }, { built.x0 - g, built.z1 + g } } do
		table.insert(list, (cf * Vector3.new(c[1], 0, c[2])) * FLAT)
	end
	table.insert(corners, list)
end

-- Which cell a point is in: 0 outdoors, otherwise house * 100 + room
function Nav.cell(p: Vector3): number
	for _, h in Nav.houses do
		local l = h.inv * p
		if l.X > h.built.x0 and l.X < h.built.x1 and l.Z > h.built.z0 and l.Z < h.built.z1 then
			local r = Plan.roomAt(h.plan, l.X, l.Z)
			if r > 0 then
				return h.id * 100 + r
			end
		end
	end
	return 0
end

-- The same, but standing in the thickness of a wall counts as being in the nearest room
function Nav.near(p: Vector3): number
	for _, h in Nav.houses do
		local l = h.inv * p
		if l.X > h.built.x0 and l.X < h.built.x1 and l.Z > h.built.z0 and l.Z < h.built.z1 then
			local best, d = 0, math.huge
			for i, r in h.plan.rooms do
				local dx, dz = math.max(r.x0 - l.X, 0, l.X - r.x1), math.max(r.z0 - l.Z, 0, l.Z - r.z1)
				if dx + dz < d then
					best, d = i, dx + dz
				end
			end
			return h.id * 100 + best
		end
	end
	return 0
end

-- does the line between two outdoor points cut through a building?
local function crosses(a: Vector3, b: Vector3): number
	for i, h in Nav.houses do
		local p, q = h.inv * a, h.inv * b
		local x0, x1, z0, z1 = h.built.x0 - 1.4, h.built.x1 + 1.4, h.built.z0 - 1.4, h.built.z1 + 1.4
		local dx, dz = q.X - p.X, q.Z - p.Z
		local t0, t1 = 0, 1
		local miss = false
		for _, e in { { -dx, p.X - x0 }, { dx, x1 - p.X }, { -dz, p.Z - z0 }, { dz, z1 - p.Z } } do
			if math.abs(e[1]) < 1e-6 then
				if e[2] < 0 then
					miss = true
					break
				end
			else
				local r = e[2] / e[1]
				if e[1] < 0 then
					t0 = math.max(t0, r)
				else
					t1 = math.min(t1, r)
				end
			end
		end
		if not miss and t1 - t0 > 0.004 then
			return i
		end
	end
	return 0
end

-- The creek, and the one way over it. side says which bank a point is on; the deck runs along Z in its own frame
local bridge: { inv: CFrame, hx: number, hz: number, top: number, ends: { [number]: Vector3 }, side: (Vector3) -> number }? = nil
function Nav.addBridge(cf: CFrame, wide: number, long: number, side: (Vector3) -> number)
	local ends = {}
	for s = -1, 1, 2 do
		local e = cf * Vector3.new(0, 0, s * (long / 2 + 1.5))
		ends[side(e)] = e * FLAT
	end
	bridge = { inv = cf:Inverse(), hx = wide / 2 + 0.3, hz = long / 2, top = cf.Position.Y, ends = ends, side = side }
end

-- The way round buildings between two outdoor points, and over the bridge if the creek's between them: the corners to
-- pass, and how far it is
local round: (a: Vector3, b: Vector3) -> ({ Vector3 }, number)
function Nav.around(a: Vector3, b: Vector3): ({ Vector3 }, number)
	local br = bridge
	if not br then
		return round(a, b)
	end
	local function on(p: Vector3): boolean
		local l = br.inv * Vector3.new(p.X, br.top, p.Z)
		return math.abs(l.X) < br.hx and math.abs(l.Z) < br.hz and p.Y > br.top - 3
	end
	local up, over = on(a), on(b)
	if up and over then
		return {}, ((b - a) * FLAT).Magnitude
	elseif up then
		local e = br.ends[br.side(b)]
		local list, d = round(e, b)
		table.insert(list, 1, e)
		return list, d + ((e - a) * FLAT).Magnitude
	elseif over then
		local e = br.ends[br.side(a)]
		local list, d = round(a, e)
		table.insert(list, e)
		return list, d + ((e - b) * FLAT).Magnitude
	elseif br.side(a) ~= br.side(b) then
		local e, f = br.ends[br.side(a)], br.ends[br.side(b)]
		local list, d = round(a, e)
		local rest, more = round(f, b)
		table.insert(list, e)
		table.insert(list, f)
		for _, p in rest do
			table.insert(list, p)
		end
		return list, d + more + (e - f).Magnitude
	end
	return round(a, b)
end

function round(a: Vector3, b: Vector3): ({ Vector3 }, number)
	a *= FLAT
	b *= FLAT
	local hit = crosses(a, b)
	if hit == 0 then
		return {}, (b - a).Magnitude
	end
	-- a small search over the corners; there are never many
	local nodes = { a }
	for _, list in corners do
		for _, c in list do
			table.insert(nodes, c)
		end
	end
	table.insert(nodes, b)
	local n = #nodes
	local dist, from, done = table.create(n, math.huge), table.create(n, 0), table.create(n, false)
	dist[1] = 0
	for _ = 1, n do
		local at, low = 0, math.huge
		for i = 1, n do
			if not done[i] and dist[i] < low then
				at, low = i, dist[i]
			end
		end
		if at == 0 or at == n then
			break
		end
		done[at] = true
		for i = 2, n do
			if not done[i] then
				local d = low + (nodes[i] - nodes[at]).Magnitude
				-- leaving or reaching a point right beside a wall is allowed; passing through a building isn't
				if d < dist[i] and crosses(nodes[at], nodes[i]) == 0 then
					dist[i], from[i] = d, at
				end
			end
		end
	end
	if dist[n] == math.huge then
		return {}, (b - a).Magnitude * 1.5
	end
	local out = {}
	local k = from[n]
	while k > 1 do
		table.insert(out, 1, nodes[k])
		k = from[k]
	end
	return out, dist[n]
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
	for _, w in Nav.ways do
		if w.house == id and w.kind == "door" and (w.a == 0 or w.b == 0) then
			local legs: { Leg } = {}
			for _, p in (Nav.around(from, Nav.beside(w, 0, 3.4))) do
				table.insert(legs, { at = p, way = nil })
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

-- The way from one place to another. effort scales how much a shut way puts it off (0: goes straight for whatever's
-- nearest). fit: "small" squeezes through anything, "doors" won't go through a window.
function Nav.path(from: Vector3, to: Vector3, effort: number, fit: string?): { Leg }
	local c0, c1 = Nav.near(from), Nav.near(to)
	local legs: { Leg } = {}
	if c0 == c1 then
		if c0 == 0 then
			for _, p in (Nav.around(from, to)) do
				table.insert(legs, { at = p, way = nil })
			end
		end
		table.insert(legs, { at = to, way = nil })
		return legs
	end
	-- search over the ways
	local ways = Nav.ways
	local n = #ways
	local dist, prev, side, done = table.create(n, math.huge), table.create(n, 0), table.create(n, 0), table.create(n, false)
	local function usable(w: Way): boolean
		return w.cost < 900 and not (fit ~= "small" and w.width < 2.4) and not (fit == "doors" and w.kind == "window")
	end
	local function span(cell: number, a: Vector3, b: Vector3): number
		if cell == 0 then
			local _, d = Nav.around(a, b)
			return d
		end
		return ((a - b) * FLAT).Magnitude
	end
	for i, w in ways do
		if usable(w) and (w.a == c0 or w.b == c0) then
			dist[i] = span(c0, from, Nav.beside(w, c0, 2)) + w.cost * effort
			side[i] = if w.a == c0 then w.b else w.a
		end
	end
	local last = 0
	for _ = 1, n do
		local at, low = 0, math.huge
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
			if not done[i] and usable(x) and (x.a == cell or x.b == cell) then
				local d = low + span(cell, Nav.beside(w, cell, 2), Nav.beside(x, cell, 2)) + x.cost * effort + 3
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
			for _, p in (Nav.around(at, Nav.beside(w, 0, 2.6))) do
				table.insert(legs, { at = p, way = nil })
			end
		end
		table.insert(legs, { at = near, way = nil })
		cell = side[i]
		at = Nav.beside(w, cell, 1.7)
		table.insert(legs, { at = at, way = w })
	end
	if cell == 0 then
		for _, p in (Nav.around(at, to)) do
			table.insert(legs, { at = p, way = nil })
		end
	end
	table.insert(legs, { at = to, way = nil })
	return legs
end

return Nav
