--!strict
-- What things are made of, to look at. The pictures are in the place file (assets/surfaces, put there by tools/surfaces.py):
-- one for each of the engine's own materials, used wherever that material is, and a few that are only for the parts that ask for them.
-- Everything here can be taken off again, on one screen only, for a look at how it was
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Skins = require(script.Parent.Skins)

local M = Enum.Material
local Finish = { new = true, small = false }

-- the colour of the ground, as it ought to come out
local TONES: { [Enum.Material]: Color3 } = {
	[M.LeafyGrass] = Color3.fromRGB(88, 72, 50), [M.Grass] = Color3.fromRGB(66, 74, 46), [M.Ground] = Color3.fromRGB(80, 66, 51), [M.Mud] = Color3.fromRGB(62, 51, 40), [M.Rock] = Color3.fromRGB(92, 91, 88), [M.Limestone] = Color3.fromRGB(92, 87, 80), [M.Asphalt] = Color3.fromRGB(47, 47, 49),
	[M.Sand] = Color3.fromRGB(118, 108, 88), [M.Cobblestone] = Color3.fromRGB(94, 95, 95), [M.Basalt] = Color3.fromRGB(52, 53, 55),
}

-- The engine's own ground comes out the colour it's told to be; ours is that colour times its picture, so it's told a paler one
local function pale(c: Color3, mean: number): Color3
	local k = mean ^ (-1 / 2.2)
	return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
end

function Finish.ground()
	local terrain = workspace.Terrain
	local mean: { [Enum.Material]: number } = {}
	if Finish.new then
		for _, s in Skins do
			if not s.asked then
				mean[s.base] = s.mean
			end
		end
	end
	for m, c in TONES do
		terrain:SetMaterialColor(m, pale(c, mean[m] or 1))
	end
end

-- Which way the grain goes. It runs along x, and across whatever stands up, so what's taller than it's wide has its own.
-- outside: lapped boards, for the weather side of a house
function Finish.grain(p: BasePart, outside: boolean?)
	local s = p.Size
	if p.Material == M.Wood then
		if s.Y > s.X * 1.2 and s.Y > s.Z * 1.2 then
			p.MaterialVariant = "Upright"
		end
	elseif p.Material == M.WoodPlanks then
		if outside then
			p.MaterialVariant = "Siding"
		elseif s.Z > s.X * 1.1 and s.Y < s.X * 0.3 then
			p.MaterialVariant = "Lengths" -- a floor's laid the long way of the room
		end
	elseif p.Material == M.CorrodedMetal and (s.X > 1.5 and s.Y > 1.5 or s.X > 1.5 and s.Z > 1.5 or s.Y > 1.5 and s.Z > 1.5) then
		p.MaterialVariant = "Sheet" -- a wall or a roof of it's in corrugated sheets
	end
end

-- What's painted or polished, out of the kit. The rest of it's as dull as things are that have stood about for years
local POLISHED = [[ sedan1 sedan2 pickup bus fridge freezer stove microwave bath toilet hydrant pump gastank propane register tv radio boombox jukebox buoy utility
	lockers toolbox toolchest medcabinet lantern oillamp bottle bell foghorn weight watch streetlamp streetlamp2 stoplight walllamp torch headlamp cassette clock
	payphone projector welder generator knife machete hatchet axe saw wrench boltcutters wear_hardhat wear_hardhatlamp wear_hockeyhelmet wear_hockeyhelmetlamp ]]
local GUNS = { gun38 = true, gun12 = true, rifle = true, lever = true, pipe38 = true, nailgun = true, flaregun = true } -- and all their parts: gun38_cyl

function Finish.sheen()
	local kit = ReplicatedStorage:FindFirstChild("Kit")
	local props = kit and kit:FindFirstChild("Props")
	local shiny: { [string]: boolean } = {}
	for name in string.gmatch(POLISHED, "%S+") do
		shiny[name] = true
	end
	for _, p in if props then props:GetChildren() else {} do
		if p:IsA("BasePart") and p.Material == M.SmoothPlastic and (shiny[p.Name] or GUNS[string.match(p.Name, "^[^_]+") :: string]) then
			p.MaterialVariant = "Enamel"
		end
	end
end

-- the full set's where it's used, in the place file; the small one's put by
local full: { [string]: Instance }, small: { [string]: Instance } = {}, {}
local spare: Folder

-- Puts the new surfaces on this screen, or takes them off it
function Finish.wear(new: boolean)
	Finish.new = new
	if not spare then
		spare = Instance.new("Folder")
		for _, v in MaterialService:GetChildren() do
			full[v.Name] = v
		end
		local box = ReplicatedStorage:FindFirstChild("SmallSurfaces")
		for _, v in if box then box:GetChildren() else {} do
			small[v.Name] = v
		end
	end
	for name, s in Skins do
		local little = Finish.small and small[name] ~= nil
		for set, on in { [full] = new and not little, [small] = new and little } do
			if set[name] then
				set[name].Parent = if on then MaterialService else spare
			end
		end
		if not s.asked then
			MaterialService:SetBaseMaterialOverride(s.base, if new then name else "")
		end
	end
	Finish.ground()
end

-- A small screen has the small ones: there's nothing to see in the others that far down
function Finish.start()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local cam = workspace.CurrentCamera
	local size = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
	Finish.small = math.min(size.X, size.Y) < 560
	if Finish.small then
		Finish.wear(true)
	end
end

return Finish
