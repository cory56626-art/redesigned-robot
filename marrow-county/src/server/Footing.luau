--!strict
--!optimize 2
-- What the infected stand on and walk into, as plain shapes the server can check without physics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)

local Footing = {}

type Deck = { inv: CFrame, cf: CFrame, hx: number, hy: number, hz: number }
type Block = { inv: CFrame, cf: CFrame, hx: number, hz: number, cell: number }

local CELL = 16
local decks: { [number]: { Deck } } = {} -- by which square of ground they're over
local blocks: { [number]: { Block } } = {}
local trees: { [number]: { Vector3 } } = {} -- x, radius, z

function Footing.deck(cf: CFrame, size: Vector3)
	local d: Deck = { inv = cf:Inverse(), cf = cf, hx = size.X / 2, hy = size.Y / 2, hz = size.Z / 2 }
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

-- Something in the way. Returns what takes it away again.
function Footing.block(cf: CFrame, size: Vector3): () -> ()
	local cell = Nav.cell(cf.Position)
	local list = blocks[cell]
	if not list then
		list = {}
		blocks[cell] = list
	end
	local it: Block = { inv = cf:Inverse(), cf = cf, hx = size.X / 2, hz = size.Z / 2, cell = cell }
	table.insert(list, it)
	return function()
		local i = table.find(list, it)
		if i then
			table.remove(list, i)
		end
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

function Footing.height(p: Vector3): number
	local over = decks[math.floor(p.X / CELL) * 4096 + math.floor(p.Z / CELL)]
	if over then
		for _, d in over do
			local l = d.inv * p
			if math.abs(l.X) < d.hx and math.abs(l.Z) < d.hz then
				local y = (d.cf * Vector3.new(l.X, d.hy, l.Z)).Y
				if p.Y > y - 2.6 then -- any lower and it's walking about underneath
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
	return math.max(Land.height(p.X, p.Z), Land.WATER - 1.2)
end

-- Moves a point out of whatever it's overlapping, and says which way to slide past it
function Footing.clear(p: Vector3, going: Vector3, cell: number, r: number): Vector3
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
	local list = blocks[cell]
	if list then
		for _, b in list do
			local l = b.inv * p
			local ox, oz = b.hx + r * 0.8 - math.abs(l.X), b.hz + r * 0.8 - math.abs(l.Z)
			if ox > 0 and oz > 0 then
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
			if l.X > x0 and l.X < x1 and l.Z > z0 and l.Z < z1 then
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
