--!strict
-- What each thing underfoot (or under a swing) is like: how loud it is, what it sounds like, what comes off it.
-- loud: decibels added to a footstep. carry: how well it passes vibration to whatever stands on it (0 moss .. 1 bare boards).
export type Surface = { name: string, loud: number, carry: number, step: string, hit: string, dust: Color3, soft: number }

local function s(name: string, loud: number, carry: number, step: string, hit: string, dust: { number }, soft: number): Surface
	return { name = name, loud = loud, carry = carry, step = step, hit = hit, dust = Color3.fromRGB(dust[1], dust[2], dust[3]), soft = soft }
end

local S = {
	dirt = s("dirt", 0, 0.2, "StepDirt", "HitDirt", { 74, 60, 45 }, 0.5),
	leaves = s("leaves", 6, 0.1, "StepLeaves", "HitDirt", { 82, 66, 44 }, 0.6),
	moss = s("moss", -7, 0.05, "StepMoss", "HitDirt", { 60, 66, 44 }, 0.9),
	mud = s("mud", -2, 0.05, "StepMud", "HitDirt", { 58, 46, 34 }, 0.9),
	gravel = s("gravel", 8, 0.25, "StepGravel", "HitStone", { 112, 106, 98 }, 0.2),
	sand = s("sand", -3, 0.05, "StepSand", "HitDirt", { 128, 116, 92 }, 0.8),
	stone = s("stone", 1, 0.5, "StepStone", "HitStone", { 128, 126, 120 }, 0),
	asphalt = s("asphalt", 0, 0.4, "StepStone", "HitStone", { 82, 82, 84 }, 0),
	wood = s("wood", 5, 1, "StepWood", "HitWood", { 122, 96, 68 }, 0.15),
	pier = s("pier", 8, 1, "StepPier", "HitWood", { 122, 112, 98 }, 0.15), -- boards with nothing under them but the sea
	carpet = s("carpet", -6, 0.12, "StepCarpet", "HitCloth", { 96, 84, 76 }, 0.7),
	tile = s("tile", 3, 0.55, "StepStone", "HitStone", { 178, 176, 170 }, 0),
	metal = s("metal", 10, 0.95, "StepMetal", "HitMetal", { 96, 92, 88 }, 0),
	glass = s("glass", 16, 0.6, "StepGlass", "HitGlass", { 190, 205, 210 }, 0),
	water = s("water", 6, 0.1, "StepWater", "HitWater", { 120, 132, 136 }, 1),
	cloth = s("cloth", -8, 0.2, "StepCarpet", "HitCloth", { 110, 104, 96 }, 1),
	flesh = s("flesh", 0, 0.3, "StepCarpet", "HitFlesh", { 92, 20, 18 }, 0.8),
	set = s("set", 4, 0.8, "StepStone", "HitSet", { 188, 182, 166 }, 0),
}

local M = Enum.Material
local by: { [Enum.Material]: Surface } = {
	[M.Grass] = S.moss, [M.LeafyGrass] = S.leaves, [M.Ground] = S.dirt, [M.Mud] = S.mud, [M.Sand] = S.sand, [M.Snow] = S.sand,
	[M.Rock] = S.stone, [M.Slate] = S.stone, [M.Basalt] = S.stone, [M.Limestone] = S.gravel, [M.Sandstone] = S.stone, [M.Salt] = S.sand,
	[M.Concrete] = S.stone, [M.Pavement] = S.stone, [M.Cobblestone] = S.gravel, [M.Pebble] = S.gravel, [M.Asphalt] = S.asphalt, [M.Brick] = S.stone, [M.Granite] = S.stone, [M.Marble] = S.tile,
	[M.Wood] = S.wood, [M.WoodPlanks] = S.wood, [M.Cardboard] = S.carpet, [M.RoofShingles] = S.wood, [M.ClayRoofTiles] = S.tile,
	[M.Fabric] = S.carpet, [M.Carpet] = S.carpet, [M.Leather] = S.cloth, [M.CeramicTiles] = S.tile, [M.Plaster] = S.stone,
	[M.Metal] = S.metal, [M.CorrodedMetal] = S.metal, [M.DiamondPlate] = S.metal, [M.Foil] = S.metal, [M.Glass] = S.glass, [M.Water] = S.water, [M.SmoothPlastic] = S.wood, [M.Plastic] = S.wood,
}

local Surfaces = { all = S }

-- A part can say what it is with a "Surface" attribute; otherwise its material decides
function Surfaces.of(material: Enum.Material, on: Instance?): Surface
	if on then
		local named = on:GetAttribute("Surface")
		if type(named) == "string" and (S :: any)[named] then
			return (S :: any)[named]
		end
	end
	return by[material] or S.stone
end

return Surfaces
