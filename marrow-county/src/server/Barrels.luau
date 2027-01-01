--!strict
-- Under the eaves of every house that could be yours there's a barrel. It fills when it rains, and anybody can drink
-- from it, whoever's house it is.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Day = require(Shared.Day)
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Plan = require(Shared.Plan)
local Plans = require(Shared.Plans)
local Weather = require(Shared.Weather)
local Build = require(script.Parent.Build)
local Stage = require(script.Parent.Stage)

type Barrel = { cask: BasePart, water: BasePart, foot: CFrame, level: number, shown: number, seed: number }

local Barrels = { all = {} :: { [BasePart]: Barrel }, HOLDS = 8 } -- HOLDS: in drinks

local FILLS = 7 -- seconds of the hardest rain there is, to a drink. (It's off a whole roof)
local LEFT = 2.4 -- what's in one, more or less, before there's been any
local M = Enum.Material
local TIN, WATER = Color3.fromRGB(88, 84, 76), Color3.fromRGB(23, 29, 31)

-- where each one stands, in its house's own measure, and which way the wall behind it faces. On the sides the roof comes
-- down to: a gable end sheds nothing
local STANDS: { [string]: { x: number, z: number, out: Vector3 } } = {
	harlan = { x = 17.4, z = 16.55, out = Vector3.zAxis },
	sheriff = { x = 19.6, z = 1.6, out = Vector3.xAxis },
	marsh = { x = 14.3, z = 18.55, out = Vector3.zAxis },
	bunkhouse = { x = 2, z = 14.55, out = Vector3.zAxis },
	office = { x = 8.05, z = 10.55, out = Vector3.zAxis },
	cottage = { x = -8.2, z = -10.55, out = -Vector3.zAxis },
	waiting = { x = -6.4, z = -11.55, out = -Vector3.zAxis },
	lock = { x = 3.4, z = 10.55, out = Vector3.zAxis },
}

local function length(a: Vector3, b: Vector3, thick: number)
	Build.part(Build.folders.Dress, Vector3.new(thick * 1.25, thick, (b - a).Magnitude + thick * 0.6), CFrame.lookAt((a + b) / 2, b), M.Metal, TIN, { solid = false, surface = "metal" })
end

-- how high up the inside of it so many drinks come
local function top(b: Barrel): CFrame
	return b.foot * CFrame.new(0, 0.3 + 2.4 * b.level / Barrels.HOLDS, 0) * CFrame.Angles(0, 0, math.pi / 2)
end

local function show(b: Barrel)
	b.shown = b.level
	b.water.CFrame = top(b)
	b.water.Transparency = if b.level < 0.3 then 1 else 0.06
	b.cask:SetAttribute("Water", math.floor(b.level * 10) / 10)
end

function Barrels.raise(houses: { CFrame })
	for i, plan in Plans do
		local s = STANDS[plan.name]
		local cf = houses[i]
		if s and cf then
			local built = Plan.derive(plan)
			local out = cf:VectorToWorldSpace(s.out)
			local at = cf * Vector3.new(s.x, 0, s.z)
			local y = -1e6
			for _, d in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
				y = math.max(y, Land.height(at.X + d.X, at.Z + d.Z))
			end
			-- a flagstone, and the barrel on that
			local foot = CFrame.lookAlong(Vector3.new(at.X, y + 0.16, at.Z), out)
			Build.part(Build.folders.Dress, Vector3.new(2.7, 1.2, 2.6), foot * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0.06, 0), M.Slate, Color3.fromRGB(96, 94, 90), { surface = "stone" })
			local cask = Stage.stand("rainbarrel", foot)
			cask.Name = "Barrel"
			cask:SetAttribute("Use", "drink")
			CollectionService:AddTag(cask, "Use")
			CollectionService:AddTag(cask, "Barrel")
			-- somebody's hung a dipper on the rim, to the right of you as you come up to it
			local way = foot:VectorToWorldSpace(Vector3.new(0.55, 0, -0.835))
			local dipper = Build.prop("dipper", CFrame.identity, 1, cask)
			dipper.Name = "Dipper"
			dipper.CFrame = CFrame.lookAlong(foot.Position + Vector3.new(0, 2.33, 0) + way * 1.14, way) * CFrame.Angles(-0.9, 0, 0)
			local water = Build.part(Build.folders.Dress, Vector3.new(0.05, 1.84, 1.84), foot, M.SmoothPlastic, WATER, { shape = "cylinder", solid = false, shadow = false, name = "Water", finish = "Glaze" })
			water.Reflectance = 0.22
			local b: Barrel = { cask = cask, water = water, foot = foot, level = LEFT, shown = -1, seed = i }
			Barrels.all[cask] = b
			show(b)

			-- what the roof sheds, and the way it gets here: a gutter, a pipe back to the wall and down it, and out over the rim
			local wall = if s.out.X ~= 0 then math.sign(s.out.X) * (if s.out.X > 0 then built.x1 else -built.x0) else math.sign(s.out.Z) * (if s.out.Z > 0 then built.z1 else -built.z0)
			local function on(off: number, up: number): Vector3
				-- so far out from the wall, at a height from the floor of the house
				return cf * (if s.out.X ~= 0 then Vector3.new(wall + s.out.X * off, up, s.z) else Vector3.new(s.x, up, wall + s.out.Z * off))
			end
			local rim = foot.Y + 3.14 - cf.Y
			local high: number
			if plan.roofPitch > 0 then
				local eave = plan.height + 0.3 - math.tan(math.rad(plan.roofPitch)) * 1.5 - 0.42
				local mid = on(1.5, eave)
				local along = cf:VectorToWorldSpace(Vector3.xAxis)
				-- (as far along as there's roof to put it under)
				local lo, hi = math.max(s.x - 5, built.x0 - 1.1) - s.x, math.min(s.x + 5, built.x1 + 1.1) - s.x
				Build.part(Build.folders.Dress, Vector3.new(hi - lo, 0.34, 0.46), CFrame.fromMatrix(mid + along * ((lo + hi) / 2), along, Vector3.yAxis) * CFrame.Angles(0, 0, 0.012), M.Metal, TIN, { solid = false, surface = "metal" })
				high = eave - 1.35
				length(mid - Vector3.new(0, 0.1, 0), on(0.62, high), 0.3)
			else
				high = plan.height - 0.5
				length(on(0, high), on(0.62, high), 0.3)
			end
			length(on(0.62, high + 0.1), on(0.62, rim + 0.95), 0.3)
			length(on(0.62, rim + 1.0), on((if s.out.X ~= 0 then s.x else s.z) * (if (s.out.X + s.out.Z) > 0 then 1 else -1) - math.abs(wall) - 0.12, rim + 0.32), 0.3)
		end
	end
end

-- Takes a drink's worth out of one, if there is one
function Barrels.draw(cask: BasePart): boolean
	local b = Barrels.all[cask]
	if not b or b.level < 1 then
		return false
	end
	b.level -= 1
	show(b)
	return true
end

-- What should be in them at some hour that hasn't been waited for: what's fallen since this time yesterday
local function reckon(t: number)
	local fell = 0
	for s = math.max(0, t - Day.CYCLE), t, 6 do
		fell += Weather.rain(s) * 6 / FILLS
	end
	for _, b in Barrels.all do
		b.level = math.min(Barrels.HOLDS, LEFT + 1.6 * (Hash.at(b.seed, 47) - 0.5) + fell)
		show(b)
	end
end

local last: number? = nil
local due = 0
function Barrels.step(dt: number)
	due += dt
	if due < 1 then
		return
	end
	due = 0
	local now = workspace:GetServerTimeNow()
	local t = now - ((workspace:GetAttribute("Began") or now) :: number)
	local from = last
	last = t
	if not from or t < from or t - from > 30 then
		reckon(t)
		return
	end
	local fell = Weather.rain(t) * (t - from) / FILLS
	if fell > 0 then
		for _, b in Barrels.all do
			b.level = math.min(Barrels.HOLDS, b.level + fell)
			if b.level - b.shown > 0.12 or (b.level == Barrels.HOLDS and b.shown ~= b.level) then
				show(b)
			end
		end
	end
end

return Barrels
