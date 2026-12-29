--!strict
--!optimize 2
-- What's round your feet out of doors: young ferns and wisps of grass, too small to be worth anybody's stripping. They're only
-- on your own screen, and only near you. There's none under a roof, on a road, in the water, or anywhere a floor's been laid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Body = require(script.Parent.Body)
local Quality = require(script.Parent.Quality)

local CELL = 2.9
local OUT = { 0, 14, 20, 26, 31 } -- how far out they go, for each step of Quality. The furthest is about 170 of them
local HIDE = 1.4 -- how far down one comes up from
local M = Enum.Material
-- how likely each is, a cell at a time, by what the ground is
local GROWS: { [Enum.Material]: { { any } } } = {
	[M.LeafyGrass] = { { 0.2, "fern" }, { 0.44, "tuft" } },
	[M.Grass] = { { 0.1, "fern" }, { 0.66, "tuft" } },
	[M.Ground] = { { 0.03, "fern" }, { 0.13, "tuft" } },
}

type Spot = { kind: string, cf: CFrame, size: number }
type One = { part: MeshPart, spot: Spot, up: number }

local Undergrowth = { shown = 0 }
local known: { [number]: Spot | false } = {}
local count = 0
local grown: { [number]: One } = {}
local pool: { [string]: { MeshPart } } = { fern = {}, tuft = {} }
local rings: { Vector3 } = {} -- the cells round you, nearest first: x, z, and how far
local folder: Folder
local wait, turn = 0, 1

local function key(x: number, z: number): number
	return x * 4096 + z
end

-- What grows in a cell, if there's anything over it but sky there isn't
local function look(x: number, z: number): Spot | false
	local seed = x * 7919 + z * 104729
	local r = Hash.at(seed, 81)
	if r > 0.66 then
		return false
	end
	local px, pz = (x + 0.1 + 0.8 * Hash.at(seed, 82)) * CELL, (z + 0.1 + 0.8 * Hash.at(seed, 83)) * CELL
	local list = GROWS[Land.material(px, pz)]
	local kind: string? = nil
	for _, e in list or {} do
		if r < e[1] then
			kind = e[2]
			break
		end
	end
	if not kind then
		return false
	end
	local hit = Body.cast(Vector3.new(px, Land.height(px, pz) + 44, pz), Vector3.new(0, -50, 0))
	if not hit or not hit.Instance:IsA("Terrain") or hit.Material == M.Water or hit.Normal.Y < 0.7 then
		return false
	end
	local k = Hash.at(seed, 84)
	return {
		kind = kind :: string, size = if kind == "fern" then 0.3 + 0.3 * k else 0.38 + 0.36 * k,
		cf = CFrame.new(hit.Position - Vector3.new(0, 0.05, 0)) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(hit.Normal + Vector3.new(1e-4, 0, 0)).Unit, math.acos(math.min(hit.Normal.Y, 1)) * 0.8) * CFrame.Angles(0, Hash.at(seed, 85) * 6.283, 0),
	}
end

local function away(k: number, one: One)
	grown[k] = nil
	one.part.Parent = nil
	Undergrowth.shown -= 1
	table.insert(pool[one.spot.kind], one.part)
end

function Undergrowth.clear()
	for k, one in grown do
		away(k, one)
	end
end

local function put(k: number, spot: Spot, from: MeshPart, now: boolean)
	local p = table.remove(pool[spot.kind]) or from:Clone()
	p.Size = from.Size * spot.size * (if spot.kind == "fern" then Vector3.new(1, 1.8, 1) else Vector3.new(0.8, 1.15, 0.8))
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local one = { part = p, spot = spot, up = if now then 1 else 0 }
	p.CFrame = spot.cf * CFrame.new(0, p.Size.Y / 2 - (1 - one.up) * HIDE, 0)
	p.Parent = folder
	grown[k] = one
	Undergrowth.shown += 1
end

function Undergrowth.start()
	folder = Instance.new("Folder")
	folder.Name = "Undergrowth"
	folder.Parent = workspace
	local n = math.ceil(OUT[#OUT] / CELL)
	for x = -n, n do
		for z = -n, n do
			table.insert(rings, Vector3.new(x, z, math.sqrt(x * x + z * z) * CELL))
		end
	end
	table.sort(rings, function(a: Vector3, b: Vector3)
		return a.Z < b.Z
	end)
end

function Undergrowth.step(dt: number, on: boolean)
	-- (they come up out of the ground at the far edge of things, not out of nowhere)
	for _, one in grown do
		if one.up < 1 then
			one.up = math.min(1, one.up + dt * 1.8)
			one.part.CFrame = one.spot.cf * CFrame.new(0, one.part.Size.Y / 2 - (1 - one.up) * HIDE, 0)
		end
	end
	local reach = if on and folder then OUT[Quality.index] else 0
	local eye = Body.cf.Position
	if reach == 0 or eye.Y - Land.height(eye.X, eye.Z) > 16 then
		if Undergrowth.shown > 0 then
			Undergrowth.clear()
		end
		return
	end
	local cx, cz = eye.X // CELL, eye.Z // CELL
	wait -= dt
	if wait <= 0 then
		wait = 0.3
		turn = 1
		for k, one in grown do
			if ((one.spot.cf.Position - eye) * Vector3.new(1, 0, 1)).Magnitude > reach + 4 then
				away(k, one)
			end
		end
	end
	-- a few new ones a frame, from your feet outwards
	local looks = 0
	local woods = (ReplicatedStorage :: any).Woods
	while turn <= #rings and looks < 5 do
		local c = rings[turn]
		if c.Z > reach then
			break
		end
		turn += 1
		local x, z = cx + c.X, cz + c.Y
		local k = key(x, z)
		local spot = known[k]
		if spot == nil then
			looks += 1
			count += 1
			if count > 6000 then -- (that's the best part of a square mile)
				table.clear(known)
				count = 0
			end
			spot = look(x, z)
			known[k] = spot
		end
		if spot and not grown[k] then
			put(k, spot, woods[spot.kind], false)
		end
	end
end

return Undergrowth
