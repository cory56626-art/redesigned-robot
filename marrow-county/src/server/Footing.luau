--!strict
--!optimize 2
-- What the infected stand on and walk into, as plain shapes the server can check without physics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Sea = require(Shared.Sea)

local COAST = require(Shared.County).land() == "coast"
local Footing = { sea = Sea.HIGH } -- how high the sea stands (Footing.tide)

type Deck = { inv: CFrame, cf: CFrame, hx: number, hy: number, hz: number, under: number } -- under: how far the ground comes up over it, at most
type Block = { inv: CFrame, cf: CFrame, hx: number, hz: number, cell: number, low: boolean } -- low: out of doors, and no more than knee high to something that tall

type Corner = { at: Vector3, wall: number, sees: { [number]: number } } -- how close to a wall it is, and how far to each other corner that can be walked to in a straight line

local CELL = 16
local KNEE = 3.2 -- anything lower than this, a Wendigo goes over the top of, and doesn't so much as look down
local decks: { [number]: { Deck } } = {} -- by which square of ground they're over
local blocks: { [number]: { Block } } = {} -- indoors, by room
local lots: { [number]: { Block } } = {} -- out of doors, by square of ground
local corners: { [number]: { Corner } } = {} -- worked out for a room the first time anything has to find its way round it
local trees: { [number]: { Vector3 } } = {} -- x, radius, z
local rafts: { { inv: CFrame, hx: number, hz: number, top: number, rest: number, draft: number } } = {} -- decks that go up and down with the tide

function Footing.deck(cf: CFrame, size: Vector3)
	local d: Deck = { inv = cf:Inverse(), cf = cf, hx = size.X / 2, hy = size.Y / 2, hz = size.Z / 2, under = 0 }
	for i = -3, 3 do
		for k = -3, 3 do
			local p = cf * Vector3.new(d.hx * i / 3, d.hy, d.hz * k / 3)
			d.under = math.max(d.under, Land.height(p.X, p.Z) - p.Y)
		end
	end
	local x, z = cf.RightVector * d.hx, cf.LookVector * d.hz
	local wx, wz = math.abs(x.X) + math.abs(z.X), math.abs(x.Z) + math.abs(z.Z)
	for i = math.floor((cf.X - wx) / CELL), math.floor((cf.X + wx) / CELL) do
		for k = math.floor((cf.Z - wz) / CELL), math.floor((cf.Z + wz) / CELL) do
			local list = decks[i * 4096 + k]
			if not list then
				list = {}
				decks[i * 4096 + k] = list
			end
			table.insert(list, d)
		end
	end
end

-- The deck of a boat: `top` above where she floats, which is as far over the water as she draws, or on the bottom
function Footing.raft(cf: CFrame, size: Vector3, top: number, rest: number, draft: number)
	table.insert(rafts, { inv = cf:Inverse(), hx = size.X / 2, hz = size.Z / 2, top = top, rest = rest, draft = draft })
end

function Footing.tide()
	Footing.sea = Sea.now()
end

-- Something in the way. Returns what takes it away again.
function Footing.block(cf: CFrame, size: Vector3): () -> ()
	local cell = Nav.cell(cf.Position)
	local tops = math.abs(cf.RightVector.Y) * size.X / 2 + math.abs(cf.UpVector.Y) * size.Y / 2 + math.abs(cf.LookVector.Y) * size.Z / 2
	local it: Block = { inv = cf:Inverse(), cf = cf, hx = size.X / 2, hz = size.Z / 2, cell = cell, low = cell == 0 and cf.Y + tops - Land.height(cf.X, cf.Z) < KNEE }
	local on: { { Block } } = {}
	local function put(where: { [number]: { Block } }, k: number)
		local list = where[k]
		if not list then
			list = {}
			where[k] = list
		end
		table.insert(list, it)
		table.insert(on, list)
	end
	if cell == 0 then
		local x, z = cf.RightVector * it.hx, cf.LookVector * it.hz
		local wx, wz = math.abs(x.X) + math.abs(z.X) + 1.2, math.abs(x.Z) + math.abs(z.Z) + 1.2
		for i = math.floor((cf.X - wx) / CELL), math.floor((cf.X + wx) / CELL) do
			for k = math.floor((cf.Z - wz) / CELL), math.floor((cf.Z + wz) / CELL) do
				put(lots, i * 4096 + k)
			end
		end
	else
		put(blocks, cell)
		corners[cell] = nil
	end
	return function()
		for _, list in on do
			local i = table.find(list, it)
			if i then
				table.remove(list, i)
			end
		end
		corners[cell] = nil
	end
end

function Footing.tree(at: Vector3, radius: number)
	local k = math.floor(at.X / CELL) * 4096 + math.floor(at.Z / CELL)
	local list = trees[k]
	if not list then
		list = {}
		trees[k] = list
	end
	table.insert(list, Vector3.new(at.X, radius, at.Z))
end

function Footing.removeTree(at: Vector3)
	local list=trees[math.floor(at.X/CELL)*4096+math.floor(at.Z/CELL)]
	if not list then return end
	for i,t in list do
		if t.X==at.X and t.Z==at.Z then table.remove(list,i) return end
	end
end

-- The nearest thing growing there, no nearer than arm's length and no further than that: x, how thick it is, z. least: too
-- thin to be any use
function Footing.trunk(p: Vector3, within: number, least: number): Vector3?
	local best: Vector3?, far = nil, within
	local n = math.ceil(within / CELL)
	local gx, gz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
	for x = gx - n, gx + n do
		for z = gz - n, gz + n do
			for _, t in trees[x * 4096 + z] or {} do
				local d = math.sqrt((p.X - t.X) ^ 2 + (p.Z - t.Z) ^ 2)
				if d < far and d > 3 and t.Y >= least then
					best, far = t, d
				end
			end
		end
	end
	return best
end

function Footing.height(p: Vector3): number
	local over = decks[math.floor(p.X / CELL) * 4096 + math.floor(p.Z / CELL)]
	if over then
		for _, d in over do
			local l = d.inv * p
			if math.abs(l.X) < d.hx and math.abs(l.Z) < d.hz then
				local y = (d.cf * Vector3.new(l.X, d.hy, l.Z)).Y
				-- any lower and it's walking about underneath; and where the ground comes up over it, it's the ground
				if p.Y > y - 2.6 and (d.under < 0.5 or Land.height(p.X, p.Z) < y + 0.5) then
					return y
				end
			end
		end
	end
	local c = Nav.cell(p)
	if c > 0 then
		for _, h in Nav.houses do
			if h.id == c // 100 then
				return h.cf.Position.Y
			end
		end
	end
	if p.Z > 340 then
		for _, r in rafts do
			local l = r.inv * p
			if math.abs(l.X) < r.hx and math.abs(l.Z) < r.hz then
				local y = math.max(Footing.sea + r.draft, r.rest) + r.top
				if p.Y > y - 2.6 then
					return y
				end
			end
		end
	end
	local y = Land.height(p.X, p.Z)
	-- the creek's only ever as deep as your shins, wherever it's worn a hole
	return if COAST and p.X < 250 and p.Z < 372 then math.max(y, Land.WATER - 1.2) else y
end

-- How much water there is over whatever it's standing on there
function Footing.deep(p: Vector3, y: number): number
	return math.max(0, Land.water(p.X, p.Z, Footing.sea) - y)
end

-- Moves a point out of whatever it's overlapping, and says which way to slide past it. tall: it's got the legs to step over
-- the low things
function Footing.clear(p: Vector3, going: Vector3, cell: number, r: number, tall: boolean?): Vector3
	if cell == 0 then
		local gx, gz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
		for x = gx - 1, gx + 1 do
			for z = gz - 1, gz + 1 do
				local list = trees[x * 4096 + z]
				if list then
					for _, t in list do
						local dx, dz = p.X - t.X, p.Z - t.Z
						local need = t.Y + r
						local d2 = dx * dx + dz * dz
						if d2 < need * need and d2 > 1e-6 then
							local d = math.sqrt(d2)
							local out = Vector3.new(dx / d, 0, dz / d)
							-- slide round the side it's already nearer
							local side = Vector3.new(-out.Z, 0, out.X)
							if side:Dot(going) < 0 then
								side = -side
							end
							p += out * (need - d) + side * math.min(0.12, need - d)
						end
					end
				end
			end
		end
	end
	local list = if cell == 0 then lots[math.floor(p.X / CELL) * 4096 + math.floor(p.Z / CELL)] else blocks[cell]
	if list then
		for _, b in list do
			local l = b.inv * p
			local ox, oz = b.hx + r * 0.8 - math.abs(l.X), b.hz + r * 0.8 - math.abs(l.Z)
			if ox > 0 and oz > 0 and not (tall and b.low) then
				local g = b.inv:VectorToObjectSpace(going)
				if ox < oz then
					local push = (if l.X > 0 then 1 else -1) * ox
					p += b.cf:VectorToWorldSpace(Vector3.new(push, 0, (if math.abs(g.Z) > 0.05 then math.sign(g.Z) else (if l.Z > 0 then 1 else -1)) * math.min(0.1, ox)))
				else
					local push = (if l.Z > 0 then 1 else -1) * oz
					p += b.cf:VectorToWorldSpace(Vector3.new((if math.abs(g.X) > 0.05 then math.sign(g.X) else (if l.X > 0 then 1 else -1)) * math.min(0.1, oz), 0, push))
				end
			end
		end
	end
	return p
end

-- Round the furniture -----------------------------------------------------------------------------------------------------

local WIDE, SNUG = 0.94, 0.86 -- how far off a corner to pass, and how near the side of a thing counts as walking into it

-- Does the straight line from one to the other go through it? Both of them as it sees them
local function through(b: Block, p: Vector3, q: Vector3, grow: number): boolean
	local hx, hz = b.hx + grow, b.hz + grow
	local dx: number, dz: number = q.X - p.X, q.Z - p.Z
	-- the stretch of it that's between the two sides, and then between the front and the back
	local on: number, off: number = 0, 1
	if math.abs(dx) > 1e-5 then
		local i: number, j: number = (-hx - p.X) / dx, (hx - p.X) / dx
		on = math.max(on, math.min(i, j))
		off = math.min(off, math.max(i, j))
	elseif math.abs(p.X) >= hx then
		return false
	end
	if math.abs(dz) > 1e-5 then
		local i: number, j: number = (-hz - p.Z) / dz, (hz - p.Z) / dz
		on = math.max(on, math.min(i, j))
		off = math.min(off, math.max(i, j))
	elseif math.abs(p.Z) >= hz then
		return false
	end
	return off - on > 1e-4
end

local function within(b: Block, l: Vector3, grow: number): boolean
	return math.abs(l.X) < b.hx + grow and math.abs(l.Z) < b.hz + grow
end

-- Nothing between them. What either of them's already up against doesn't count: it has to be able to come away from it
local function open(list: { Block }, a: Vector3, b: Vector3): boolean
	for _, x in list do
		local p, q = x.inv * a, x.inv * b
		if through(x, p, q, SNUG) and not within(x, p, SNUG) and not within(x, q, SNUG) then
			return false
		elseif through(x, p, q, 0) and not within(x, p, 0) and not within(x, q, 0) then
			return false
		end
	end
	return true
end

local FLAT = Vector3.new(1, 0, 1)

-- Every corner in a room that can be walked round, and which of them can be seen from which
local function around(cell: number, list: { Block }): { Corner }
	local out: { Corner } = {}
	local home: any, room: any = nil, nil
	for _, h in Nav.houses do
		if h.id == cell // 100 then
			home, room = h, h.plan.rooms[cell % 100]
		end
	end
	if not room then
		return out
	end
	for _, b in list do
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local at = b.cf * Vector3.new(sx * (b.hx + WIDE), 0, sz * (b.hz + WIDE))
				local l = home.inv * at
				local wall = math.min(l.X - room.x0, room.x1 - l.X, l.Z - room.z0, room.z1 - l.Z)
				local free = wall > 0.85
				for _, o in list do
					if free and o ~= b and within(o, o.inv * at, SNUG) then
						free = false
					end
				end
				if free then
					table.insert(out, { at = at * FLAT, wall = wall, sees = {} :: { [number]: number } })
				end
			end
		end
	end
	for i, a in out do
		for j = i + 1, #out do
			local b = out[j]
			if open(list, a.at, b.at) then
				local far = (a.at - b.at).Magnitude
				a.sees[j], b.sees[i] = far, far
			end
		end
	end
	return out
end

-- The way from one place in a room to another, round what's standing in it: where to turn, in order. Nothing at all, if
-- it can go straight there. r: how wide it is; it won't go where it can't fit between a thing and the wall. And whether
-- there's a way at all
function Footing.round(from: Vector3, to: Vector3, cell: number, r: number): ({ Vector3 }, boolean)
	local list = blocks[cell]
	if not list or #list == 0 or open(list, from, to) then
		return {}, true
	end
	local all: { Corner } = corners[cell]
	if not all then
		all = around(cell, list)
		corners[cell] = all
	end
	local a, b = from * FLAT, to * FLAT
	local n = #all
	local far, back, done, last = table.create(n, math.huge), table.create(n, 0), table.create(n, false), table.create(n, math.huge)
	for i, c in all do
		if c.wall < r * 0.8 then
			done[i] = true
			continue
		end
		if open(list, a, c.at) then
			far[i] = (c.at - a).Magnitude
		end
		if open(list, c.at, b) then
			last[i] = (b - c.at).Magnitude
		end
	end
	local best, ends = math.huge, 0
	for _ = 1, n do
		local at, low = 0, math.huge
		for i = 1, n do
			if not done[i] and far[i] < low then
				at, low = i, far[i]
			end
		end
		if at == 0 or low >= best then
			break
		end
		done[at] = true
		if low + last[at] < best then
			best, ends = low + last[at], at
		end
		for j, d in all[at].sees do
			if not done[j] and low + d < far[j] then
				far[j], back[j] = low + d, at
			end
		end
	end
	local way: { Vector3 } = {}
	local found = ends ~= 0
	while ends ~= 0 do
		table.insert(way, 1, Vector3.new(all[ends].at.X, from.Y, all[ends].at.Z))
		ends = back[ends]
	end
	return way, found
end

-- Out of doors the way-finding knows about buildings, and not about everything that's been left lying about between them.
-- Where to go first, on the way to there, if there's something of the kind across the next few steps
local AHEAD = 15
function Footing.skirt(from: Vector3, to: Vector3, tall: boolean?): Vector3?
	local a, d = from * FLAT, (to - from) * FLAT
	local whole = d.Magnitude
	if whole < 1.5 then
		return nil
	end
	d = d.Unit
	local far = math.min(whole, AHEAD)
	local b = a + d * far
	local x0, x1 = math.min(a.X, b.X) - 5, math.max(a.X, b.X) + 5
	local z0, z1 = math.min(a.Z, b.Z) - 5, math.max(a.Z, b.Z) + 5
	local list: { Block } = {}
	local met: { [Block]: boolean } = {}
	for i = math.floor(x0 / CELL), math.floor(x1 / CELL) do
		for k = math.floor(z0 / CELL), math.floor(z1 / CELL) do
			local here = lots[i * 4096 + k]
			if here then
				for _, x in here do
					if not met[x] and not (tall and x.low) then
						met[x] = true
						table.insert(list, x)
					end
				end
			end
		end
	end
	if #list == 0 then
		return nil
	end
	-- looking to the far side of a thing, not into the middle of it
	for _ = 1, 6 do
		local inside = false
		for _, x in list do
			if within(x, x.inv * b, SNUG) then
				inside = true
				break
			end
		end
		if not inside or far >= whole then
			break
		end
		far = math.min(whole, far + 3)
		b = a + d * far
	end
	if open(list, a, b) then
		return nil
	end
	local all: { Vector3 } = {}
	for _, x in list do
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local at = (x.cf * Vector3.new(sx * (x.hx + WIDE), 0, sz * (x.hz + WIDE))) * FLAT
				if #all < 28 and (at - a).Magnitude + (b - at).Magnitude < far + 22 and not Nav.close(at.X, at.Z, 1.2) then
					local free = true
					for _, o in list do
						if o ~= x and within(o, o.inv * at, SNUG) then
							free = false
							break
						end
					end
					if free then
						local y = Footing.height(Vector3.new(at.X, from.Y, at.Z))
						if math.abs(y - from.Y) < 2.4 and Footing.deep(at, y) < 1.4 then
							table.insert(all, at)
						end
					end
				end
			end
		end
	end
	local n = #all
	local sum, back, done = table.create(n, math.huge), table.create(n, 0), table.create(n, false)
	for i, c in all do
		if open(list, a, c) then
			sum[i] = (c - a).Magnitude
		end
	end
	for _ = 1, n do
		local at, low, score = 0, math.huge, math.huge
		for i = 1, n do
			if not done[i] and sum[i] + (b - all[i]).Magnitude < score then
				at, low, score = i, sum[i], sum[i] + (b - all[i]).Magnitude
			end
		end
		if at == 0 then
			break
		end
		done[at] = true
		if open(list, all[at], b) then
			while back[at] ~= 0 do
				at = back[at]
			end
			return Vector3.new(all[at].X, from.Y, all[at].Z)
		end
		for j, c in all do
			if not done[j] then
				local s = low + (c - all[at]).Magnitude
				if s < sum[j] and open(list, all[at], c) then
					sum[j], back[j] = s, at
				end
			end
		end
	end
	return nil
end

-- Somewhere between two walls; halfway, if whoever it is won't fit between them
local function between(x: number, lo: number, hi: number): number
	return if lo < hi then math.clamp(x, lo, hi) else (lo + hi) / 2
end

-- Keeps a point inside its own room, or outside every building
function Footing.confine(p: Vector3, cell: number, r: number): Vector3
	if cell == 0 then
		for _, h in Nav.houses do
			local l = h.inv * p
			local b = h.built
			local x0, x1, z0, z1 = b.x0 - r - 0.4, b.x1 + r + 0.4, b.z0 - r - 0.4, b.z1 + r + 0.4
			if not h.edge and l.X > x0 and l.X < x1 and l.Z > z0 and l.Z < z1 then
				local a, c, d, e = l.X - x0, x1 - l.X, l.Z - z0, z1 - l.Z
				local m = math.min(a, c, d, e)
				local x, z = l.X, l.Z
				if m == a then
					x = x0
				elseif m == c then
					x = x1
				elseif m == d then
					z = z0
				else
					z = z1
				end
				p = h.cf * Vector3.new(x, l.Y, z)
			end
		end
		return p
	end
	for _, h in Nav.houses do
		if h.id == cell // 100 then
			local room = h.plan.rooms[cell % 100]
			local l = h.inv * p
			local x = between(l.X, room.x0 + r + 0.2, room.x1 - r - 0.2)
			local z = between(l.Z, room.z0 + r + 0.2, room.z1 - r - 0.2)
			return h.cf * Vector3.new(x, l.Y, z)
		end
	end
	return p
end

return Footing
