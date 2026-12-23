--!strict
-- The hollow walls. You can hear there's something in one, or nothing. Any tool will go through the front of it in three or
-- four blows, and it stays open after that: whatever was living in there has to find another.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Hash = require(Shared.Hash)
local Hollow = require(Shared.Hollow)
local Net = require(Shared.Net)
local Plan = require(Shared.Plan)
local Plans = require(Shared.Plans)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)

export type Place = {
	id: number, house: number, n: number, at: CFrame, -- at: on the floor, against the wall, looking out
	front: Vector3, -- somewhere to stand, in the room
	material: Enum.Material, color: Color3, height: number, says: string?,
	face: BasePart?, bits: { BasePart }, hatch: BasePart?, -- what it's faced with: all of a piece, till somebody hits it
	open: boolean, hits: number,
}

local Hollows = {
	all = {} :: { [number]: Place }, of = {} :: { [number]: { Place } },
	-- somebody's through (by), or it was open already when the county was put back (nil)
	opened = function(_: Place, _by: Player?) end,
	-- somebody's hit one, and isn't through yet
	struck = function(_: Place, _by: Player) end,
}

local part = Build.part
local M = Enum.Material
local WIDE, DEEP, THICK, TOP = Hollow.WIDE, Hollow.DEEP, Hollow.THICK, Hollow.TOP
local HATCH = Hollow.HATCH
local PAPER = "rbxassetid://101160825286260"
local COLS, ROWS = 2, 3
local LATH = Color3.fromRGB(98, 80, 58)
local DARK = Color3.fromRGB(24, 20, 17)

local function parent(p: Place): Instance
	return Build.folders.Shell:FindFirstChild(Plans[p.house].name) :: Instance
end

local function piece(p: Place, x: number, y: number, z: number, w: number, h: number, d: number, name: string?): BasePart
	local b = part(parent(p), Vector3.new(w, h, d), p.at * CFrame.new(x, y, -z), p.material, p.color, { loss = 7, name = name or "Hollow" })
	b:SetAttribute("Hollow", p.id)
	return b
end

function Hollows.raise(id: number, plan: Plan.Blueprint, house: CFrame)
	local list: { Place } = {}
	Hollows.of[id] = list
	for n, h in plan.hollows or {} do
		local room = plan.rooms[Hollow.room(plan, h)]
		local at = Hollow.at(house, h)
		local wall = room.wall
		local tone = 0.95 + 0.05 * Hash.at(id, n, 8)
		local H = room.high or plan.height
		local p: Place = {
			id = id * 100 + n, house = id, n = n, at = at, front = (at * CFrame.new(0, 0, -DEEP - 1.7)).Position, height = H, says = h.says,
			material = if room.wallMaterial then (M :: any)[room.wallMaterial] else M.Plaster, color = Color3.new(wall[1] * tone, wall[2] * tone, wall[3] * tone),
			face = nil, bits = {}, hatch = nil, open = false, hits = 0,
		}
		Hollows.all[p.id] = p
		table.insert(list, p)
		local trim = Color3.new(plan.trim[1], plan.trim[2], plan.trim[3])
		for s = -1, 1, 2 do
			piece(p, s * (WIDE - THICK) / 2, H / 2, (DEEP - THICK) / 2, THICK, H, DEEP - THICK, "HollowSide")
			local strip = (WIDE - HATCH.X) / 2
			piece(p, s * (WIDE - strip) / 2, HATCH.Y / 2, DEEP - THICK / 2, strip, HATCH.Y, THICK, "HollowSide")
		end
		p.face = piece(p, 0, (H + HATCH.Y) / 2, DEEP - THICK / 2, WIDE, H - HATCH.Y, THICK)
		-- the boards round the foot of it, and the moulding along the top: whoever did it, did it properly
		if not plan.front then
			local dull: Build.Look = { solid = false, shadow = false }
			local strip = (WIDE - HATCH.X) / 2
			for s = -1, 1, 2 do
				part(parent(p), Vector3.new(0.07, 0.5, DEEP + 0.07), at * CFrame.new(s * (WIDE / 2 + 0.035), 0.25, -(DEEP + 0.07) / 2), M.Wood, trim, dull)
				part(parent(p), Vector3.new(strip, 0.5, 0.07), at * CFrame.new(s * (WIDE - strip) / 2, 0.25, -DEEP - 0.035), M.Wood, trim, dull)
				part(parent(p), Vector3.new(0.07, 0.22, DEEP + 0.07), at * CFrame.new(s * (WIDE / 2 + 0.035), H - 0.11, -(DEEP + 0.07) / 2), M.Wood, trim, dull)
			end
			part(parent(p), Vector3.new(WIDE, 0.22, 0.07), at * CFrame.new(0, H - 0.11, -DEEP - 0.035), M.Wood, trim, dull)
		end
		-- the back of it's never seen daylight
		local back = part(parent(p), Vector3.new(WIDE - THICK * 2, TOP + 0.6, 0.04), at * CFrame.new(0, (TOP + 0.6) / 2, -0.03), M.WoodPlanks, DARK, { solid = false, shadow = false })
		if h.says then
			Build.words(back, Enum.NormalId.Front, h.says, { color = Color3.fromRGB(178, 170, 150), clear = 0.2, size = UDim2.fromScale(0.86, 0.26), pos = UDim2.fromScale(0.07, 0.2), rot = Hash.at(id, n, 4) * 6 - 3, far = 24 })
		end
		local hatch = part(parent(p), HATCH, Hollow.hatch(at, 0), M.Cardboard, p.color:Lerp(Color3.fromRGB(96, 78, 56), 0.7), { loss = 4, name = "Hatch" })
		hatch:SetAttribute("Hollow", p.id)
		local sheet = Instance.new("Decal")
		sheet.Face, sheet.Texture = Enum.NormalId.Front, PAPER
		sheet.Parent = hatch
		CollectionService:AddTag(hatch, "Hatch")
		p.hatch = hatch
		Footing.block(at * CFrame.new(0, 0, -DEEP / 2), Vector3.new(WIDE, 6, DEEP))
	end
end

-- The laths behind the plaster, most of them gone, and the ragged edge that's left round the hole
local function ruin(p: Place)
	local home = parent(p)
	local seed = p.id
	local inside = WIDE - THICK * 2
	local z = -(DEEP - THICK - 0.03)
	local k = 0
	for y = HATCH.Y + 0.2, TOP - 0.1, 0.36 do
		k += 1
		-- both ends still nailed on, and not much in between; nothing at all in front of anything somebody wrote
		local clear = p.says ~= nil and y > 3.75 and y < 5.9
		local much = if clear then 0.05 else 0.3
		local a, b = 0.06 + much * Hash.at(seed, k, 2), 0.06 + much * Hash.at(seed, k, 3)
		if Hash.at(seed, k, 1) < 0.14 and not clear then
			a, b = 1, 0
		end
		for s = -1, 1, 2 do
			local long = inside * (if s < 0 then a else b)
			if long > 0.1 then
				local tilt = (Hash.at(seed, k, 5 + s) - 0.5) * (if long < inside then 0.34 else 0.03)
				part(home, Vector3.new(long, 0.14, 0.04), p.at * CFrame.new(s * inside / 2, y, z) * CFrame.Angles(0, 0, tilt) * CFrame.new(-s * long / 2, 0, 0), M.Wood, LATH, { solid = false, shadow = false })
			end
		end
	end
	local function shard(x: number, y: number, w: number, h: number, sx: number, sy: number)
		-- a corner of plaster, square where it's still fixed on
		local up, back = Vector3.new(0, -sy, 0), Vector3.new(-sx, 0, 0)
		local cf = CFrame.fromMatrix(Vector3.new(x + sx * w / 2, y + sy * h / 2, -(DEEP - THICK / 2)), up:Cross(back), up, back)
		part(home, Vector3.new(THICK * 0.8, h, w), p.at * cf, p.material, p.color, { solid = false, shadow = false, shape = "wedge" })
	end
	for s = -1, 1, 2 do
		local y, i = HATCH.Y, 0
		while y < TOP - 0.1 do
			i += 1
			local h = math.min(TOP - y, 0.45 + 0.9 * Hash.at(seed, i, 11 + s))
			local w = 0.16 + (if p.says and y + h > 3.8 and y < 5.8 then 0.12 else 0.5) * Hash.at(seed, i, 14 + s) ^ 1.6
			-- up to a point and back down again
			local a = h * (0.3 + 0.4 * Hash.at(seed, i, 17 + s))
			shard(s * WIDE / 2, y + a, w, a, -s, -1)
			shard(s * WIDE / 2, y + a, w, h - a, -s, 1)
			y += h
		end
	end
	local x, i = -WIDE / 2, 0
	while x < WIDE / 2 - 0.05 do
		i += 1
		local w = math.min(WIDE / 2 - x, 0.35 + 0.6 * Hash.at(seed, i, 21))
		local h = 0.08 + 0.42 * Hash.at(seed, i, 22) ^ 2
		local a = w * (0.1 + 0.8 * Hash.at(seed, i, 23))
		shard(x + a, TOP, a, h, -1, -1)
		shard(x + a, TOP, w - a, h, 1, -1)
		x += w
	end
end

-- What's come off it, trodden into the floor
local function litter(p: Place)
	for i = 1, 9 do
		local a, r = Hash.at(p.id, i, 31) * math.pi - math.pi / 2, 0.3 + 1.5 * Hash.at(p.id, i, 32)
		local w, d = 0.25 + 0.55 * Hash.at(p.id, i, 33), 0.2 + 0.4 * Hash.at(p.id, i, 34)
		local at = p.at * CFrame.new(math.sin(a) * r, 0.045, -DEEP - 0.1 - math.cos(a) * r) * CFrame.Angles((Hash.at(p.id, i, 35) - 0.5) * 0.2, Hash.at(p.id, i, 36) * 6.28, 0)
		part(parent(p), Vector3.new(w, 0.09, d), at, if i % 3 == 0 then M.Wood else p.material, if i % 3 == 0 then LATH else p.color, { solid = false, shadow = false })
	end
end

-- The face of it, in pieces that can come off one at a time
local function crack(p: Place)
	local face = p.face
	if not face then
		return
	end
	face:Destroy()
	p.face = nil
	ruin(p)
	piece(p, 0, (p.height + TOP) / 2, DEEP - THICK / 2, WIDE, p.height - TOP, THICK, "HollowSide")
	local w, h = WIDE / COLS, (TOP - HATCH.Y) / ROWS
	for row = 1, ROWS do
		for col = 1, COLS do
			table.insert(p.bits, piece(p, -WIDE / 2 + (col - 0.5) * w, HATCH.Y + (row - 0.5) * h, DEEP - THICK / 2, w, h, THICK))
		end
	end
end

local function finish(p: Place, by: Player?)
	p.open = true
	for _, b in p.bits do
		b:Destroy()
	end
	table.clear(p.bits)
	if p.hatch then
		p.hatch:Destroy()
		p.hatch = nil
	end
	litter(p)
	Hollows.opened(p, by)
end

-- Which of them a blow's landed on. It may have gone in by the hole the last one made, and stopped at the back
function Hollows.hit(on: BasePart, at: Vector3): Place?
	local p = Hollows.all[(on:GetAttribute("Hollow") or 0) :: number]
	if p then
		return p
	end
	for _, q in Hollows.all do
		if not q.open then
			local d = q.at:PointToObjectSpace(at)
			if math.abs(d.X) < WIDE / 2 + 0.2 and d.Y > -0.5 and d.Y < q.height and d.Z > -DEEP - 0.4 and d.Z < 0.3 then
				return q
			end
		end
	end
	return nil
end

-- Somebody's put a tool to one. hard: what the tool does
function Hollows.strike(p: Place, at: Vector3, hard: number, by: Player)
	if p.open or hard < 5 then
		return
	end
	local out = p.at.LookVector
	crack(p)
	p.hits += 1
	local much = 1 + math.floor(hard / 24)
	table.sort(p.bits, function(a: BasePart, b: BasePart): boolean
		return (a.Position - at).Magnitude < (b.Position - at).Magnitude
	end)
	local gone: { CFrame } = {}
	local size = p.bits[1].Size
	local rest = #p.bits - much
	local through = rest <= 1
	for i = 1, if through then #p.bits else much do
		local b = table.remove(p.bits, 1) :: BasePart
		table.insert(gone, b.CFrame)
		b:Destroy()
	end
	Net.Tell:FireAllClients("plaster", p.id, at, out, gone, size, p.color, p.material, through)
	Noise.emit(at, if through then 76 else 66, 0.9, by, "hammer")
	if through then
		finish(p, by)
	else
		Hollows.struck(p, by)
	end
end

-- Saved and put back -----------------------------------------------------------------------------------------------------------

function Hollows.describe(house: number): { number }
	local out: { number } = {}
	for _, p in Hollows.of[house] or {} do
		if p.open then
			table.insert(out, p.n)
		end
	end
	return out
end

-- It was open when they left it
function Hollows.restore(house: number, n: number)
	local p = Hollows.all[house * 100 + n]
	if p and not p.open then
		crack(p)
		finish(p, nil)
	end
end

-- The nearest of them somewhere nobody's been through yet; except is one it can't be
function Hollows.near(house: number, at: Vector3, except: Place?): Place?
	local best: Place?, far = nil, 1e9
	for _, p in Hollows.of[house] or {} do
		if not p.open and p ~= except then
			local d = (p.front - at).Magnitude
			if d < far then
				best, far = p, d
			end
		end
	end
	return best
end

return Hollows
