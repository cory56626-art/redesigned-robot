--!strict
-- The buildings, as drawings. x runs east, z runs south; a front door on the +z side faces the road.
local County = require(script.Parent.County)
local Land = require(script.Parent.Land)
local Plan = require(script.Parent.Plan)
local Tallow = require(script.Parent.Tallow)
local Slip = require(script.Parent.Slip)

local PINE, OAK = { 0.36, 0.27, 0.18 }, { 0.30, 0.215, 0.14 }

local house: Plan.Blueprint = {
	name = "harlan", title = "THE FARMHOUSE", x = 0, z = 0, turn = 0, base = 1.6, height = 8.7, knot = { -20, -15, 1, 1 },
	hollows = { { x = -5, z = -7.6, face = "w", says = "it breathes\nwhen you breathe" }, { x = -2, z = 1.6, face = "w" }, { x = 5, z = 1.6, face = "e", says = "DAD BOXED IT IN\nTWICE" }, { x = 3, z = -8, face = "e" } },
	lair = { room = "the bedroom", hold = { 17, 10 }, how = "Back of the house, on the left: its door and its window, with you inside." },
	berths = { { prop = "cot", x = -14.4, z = -13.25, face = "e", solid = true } },
	siding = { 0.60, 0.59, 0.54 }, trim = { 0.50, 0.48, 0.42 }, roof = { 0.17, 0.165, 0.17 }, roofPitch = 34,
	rooms = {
		{ name = "living room", x0 = -20, z0 = -2, x1 = -2, z1 = 15, floor = "WoodPlanks", floorColor = OAK, wall = { 0.42, 0.44, 0.36 } },
		{ name = "hall", x0 = -2, z0 = -2, x1 = 5, z1 = 15, floor = "WoodPlanks", floorColor = OAK, wall = { 0.50, 0.44, 0.34 } },
		{ name = "workroom", x0 = 5, z0 = -2, x1 = 20, z1 = 15, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.43, 0.47 } },
		{ name = "bedroom", x0 = -20, z0 = -15, x1 = -5, z1 = -2, floor = "WoodPlanks", floorColor = PINE, wall = { 0.49, 0.40, 0.38 } },
		{ name = "bathroom", x0 = -5, z0 = -15, x1 = 3, z1 = -6, floor = "CeramicTiles", floorColor = { 0.44, 0.45, 0.42 }, wall = { 0.42, 0.49, 0.47 } },
		{ name = "back hall", x0 = -5, z0 = -6, x1 = 3, z1 = -2, floor = "WoodPlanks", floorColor = OAK, wall = { 0.50, 0.44, 0.34 } },
		{ name = "kitchen", x0 = 3, z0 = -15, x1 = 20, z1 = -2, floor = "CeramicTiles", floorColor = { 0.40, 0.36, 0.28 }, wall = { 0.53, 0.49, 0.35 } },
	},
	gaps = {
		{ x = 1.5, z = 15, kind = "door", w = 3.3, colour = { 0.45, 0.21, 0.155 } }, -- 1 front
		{ x = 16.4, z = -15, kind = "door", w = 3.3, colour = { 0.31, 0.33, 0.28 }, open = 0.35 }, -- 2 back
		{ x = -14.6, z = 15, kind = "window", w = 3.6 }, -- 3
		{ x = -7, z = 15, kind = "window", w = 3.6, broken = true }, -- 4
		{ x = 12.5, z = 15, kind = "window", w = 3.6 }, -- 5
		{ x = -20, z = 2, kind = "window", w = 3.4 }, -- 6
		{ x = 20, z = 6, kind = "window", w = 3.4 }, -- 7
		{ x = 20, z = -9.4, kind = "window", w = 3.4 }, -- 8
		{ x = 8, z = -15, kind = "window", w = 3.4, sill = 3.7 }, -- 9
		{ x = -9.5, z = -15, kind = "window", w = 3.4 }, -- 10
		{ x = -1, z = -15, kind = "window", w = 1.9, sill = 5, head = 7.1 }, -- 11, too small for anyone
		{ x = -2, z = 6, kind = "arch", w = 5 },
		{ x = 0.6, z = -2, kind = "arch", w = 3.8 },
		{ x = 3, z = -4, kind = "arch", w = 3.2 },
		{ x = 5, z = 7, kind = "door", w = 3.2, colour = { 0.42, 0.38, 0.30 }, open = 1 }, -- workroom
		{ x = -2.6, z = -6, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 } }, -- bathroom
		{ x = -5, z = -4, kind = "door", w = 3.2, colour = { 0.42, 0.38, 0.30 } }, -- bedroom
	},
	items = {
		-- the old man's, where he could reach it from his chair; and what he had for it, by the bed
		{ prop = "rifle", x = -7.9, y = 7.1, z = -1.56, turn = -90, wear = 0.72, load = 2, hung = true }, { prop = "box762", x = -12.75, y = 2.1, z = -3.72, turn = 12, count = 3, use = "round762" },
		-- and in the workroom, what was left of a table, and a window that wouldn't stay up
		{ prop = "leg", x = 18.9, y = 0.12, z = 6.4, turn = 80, tilt = { 90, 0, 0 } }, { prop = "weight", x = 5.8, y = 0.12, z = -0.9, turn = 20 },
		-- his coat, on the hook where he left it
		{ prop = "coat_hung", x = 4.36, y = 4.8, z = 4.2, turn = 90, use = "workcoat", wear = 0.7, hook = true },
	},
	dress = {
		-- living room
		{ prop = "sofa", x = -18.7, z = 9.6, face = "e", solid = true }, { prop = "armchair", x = -8.4, z = 0.6, face = "s", turn = 24, solid = true }, { prop = "woodstove", x = -12.4, z = -0.4, face = "s", solid = true },
		{ prop = "bookshelf", x = -17.3, z = -0.85, face = "s", solid = true }, { prop = "clock", x = -4.6, z = -1.0, face = "s", solid = true }, { prop = "table2", x = -3.4, z = 11.8, face = "w", solid = true },
		{ prop = "tv", x = -3.4, z = 11.4, face = "w", y = 1.83 }, { prop = "stool", x = -13.6, z = 7.8, turn = 20, solid = true }, { prop = "oillamp", x = -13.6, z = 7.8, y = 1.93 }, { prop = "box", x = -5.6, z = 13.2, turn = 38 },
		{ prop = "frame2", x = -11.1, z = -1.62, y = 4.7, face = "s", tilt = { 0, 0, 7 } }, { prop = "trashbag", x = -18.4, z = 13.6, turn = 70 },
		-- hall
		{ prop = "nightstand", x = 4.0, z = 11.6, face = "w", solid = true }, { prop = "radio", x = 4.0, z = 11.6, y = 2.05, face = "w", scale = 0.7 }, { prop = "chair2", x = -0.7, z = 11.4, face = "e", turn = 12, solid = true }, { prop = "frame", x = 4.66, z = 2.4, y = 4.6, face = "w" },
		-- workroom
		{ prop = "table", x = 14.5, z = 0.2, face = "s", solid = true }, { prop = "drawers", x = 19.0, z = 11.6, face = "w", solid = true }, { prop = "rocker", x = 8.6, z = 12.4, face = "e", turn = -30, solid = true }, { prop = "toolbox", x = 16.6, z = 0.1, y = 3.2, face = "s" },
		{ prop = "crate", x = 18.5, z = 1.2, face = "w", solid = true }, { prop = "stool", x = 13, z = 3.1, turn = 40, solid = true },
		-- bedroom
		{ prop = "bed", x = -16.2, z = -5.75, solid = true }, { prop = "nightstand", x = -12.9, z = -3.1, face = "n", solid = true }, { prop = "dresser", x = -6.4, z = -11, face = "w", solid = true },
		{ prop = "toolchest", x = -9.4, z = -2.95, face = "n", solid = true, pool = "scrap" }, { prop = "lantern", x = -13.35, z = -3.0, y = 2.08, face = "n", turn = 20, scale = 1.2 },
		-- bathroom
		{ prop = "bath", x = -1.4, z = -13.2, face = "s", solid = true }, { prop = "toilet", x = 1.6, z = -9.2, face = "w", solid = true }, { prop = "shelves", x = -4.1, z = -9.4, face = "e", solid = true },
		-- kitchen
		{ prop = "counter", x = 7.6, z = -13.75, face = "s", solid = true }, { prop = "stove", x = 12.2, z = -13.7, face = "s", solid = true }, { prop = "fridge", x = 18.4, z = -4.0, face = "w", solid = true }, { prop = "table2", x = 10.6, z = -4.2, solid = true, y = 0 },
		{ prop = "chair", x = 9, z = -6.3, face = "s", turn = 14, solid = true }, { prop = "chair", x = 12.6, z = -6.6, face = "s", turn = -40, solid = true }, { prop = "microwave", x = 9.6, z = -13.6, y = 3.06, face = "s", scale = 0.72 }, { prop = "trashbag", x = 4.3, z = -10.6 }, { prop = "bucket", x = 18.9, z = -12.8 },
		-- on the workroom table: somewhere to make things, and to mend them
		{ prop = "benchkit", x = 12.6, z = -0.75, y = 3.2, face = "s" }, { prop = "vise", x = 15.1, z = 1.3, y = 3.2, face = "s" },
	},
}

local shed: Plan.Blueprint = {
	name = "shed", x = 47, z = -12, turn = 0, base = 0.35, height = 7.6,
	siding = { 0.36, 0.16, 0.12 }, trim = { 0.44, 0.42, 0.37 }, roof = { 0.27, 0.24, 0.22 }, roofPitch = 30,
	rooms = { { name = "shed", x0 = -7.5, z0 = -6.5, x1 = 7.5, z1 = 6.5, floor = "Concrete", floorColor = { 0.36, 0.35, 0.33 }, wall = { 0.33, 0.27, 0.20 }, wallMaterial = "WoodPlanks", open = true } },
	gaps = {
		{ x = -7.5, z = 1.2, kind = "door", w = 4, colour = { 0.46, 0.225, 0.17 }, open = 0.7 },
		{ x = 1, z = 6.5, kind = "window", w = 3, sill = 3.4 },
	},
	dress = {
		{ prop = "table", x = 2.6, z = -4.6, face = "s", solid = true }, { prop = "vise", x = 5.4, z = -4.0, y = 3.2, face = "s" }, { prop = "metalshelf", x = 6.4, z = 1.6, face = "w", solid = true }, { prop = "barrel2", x = 6.1, z = 5.2, solid = true },
		{ prop = "tyre", x = -6.4, z = -5.3, tilt = { 14, 60, 0 } }, { prop = "ladder", x = -4.2, z = 5.2, turn = 90, solid = true }, { prop = "bucket", x = -2.4, z = -5.6 }, { prop = "generator", x = -4.6, z = -3.6, face = "s", solid = true }, { prop = "crate2", x = 5.8, z = -1.6, solid = true },
		{ prop = "benchkit", x = 2.2, z = -5.3, y = 3.2, face = "s" },
	},
	items = {
		{ prop = "pipe", x = -7.0, y = 1.45, z = -1.8, turn = 90, tilt = { 10, 0, 0 } }, { prop = "weight", x = -0.3, y = 3.32, z = -3.6, turn = 70 }, { prop = "wire", x = 0.2, y = 3.3, z = -5.2 }, { prop = "saw", x = 5.0, y = 3.3, z = -5.7, tilt = { 0, 0, 90 } },
		{ prop = "wear_chaps", x = 3.5, y = 3.45, z = -3.9, turn = 84, use = "chaps", wear = 0.6 },
	},
}

-- the farm's two, then the town's, and then the harbour's, each on its own plot. What number a building is depends on where
-- it comes in this, and people's houses are kept by name, so new ones go on the end
local all: { Plan.Blueprint } = { house, shed }
for _, place in { { at = Land.TOWN, plots = Tallow.plots }, { at = Land.SLIP, plots = Slip.plots } } do
	for _, p in place.plots do
		p.plan.x, p.plan.z, p.plan.turn = place.at.X + p.u, place.at.Z + p.v, p.turn
		table.insert(all, p.plan)
	end
end

-- (and Ellery's are its own)
if County.land() == "ellery" then
	return require(script.Parent.Ellery.Plans) :: { Plan.Blueprint }
end
return all
