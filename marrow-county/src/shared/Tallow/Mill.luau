--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK = Draw.PINE, Draw.OAK
local W, F, P, chalk = Draw.wall, Draw.floor, Draw.put, Draw.chalk

local mill: Plan.Blueprint = {
	name = "mill", title = "12 MILL STREET", x = 0, z = 0, turn = 0, base = 1.3, height = 8.2,
	siding = { 0.50, 0.44, 0.31 }, trim = { 0.53, 0.51, 0.44 }, roof = { 0.20, 0.15, 0.13 }, roofPitch = 36,
	rooms = {
		{ name = "front room", x0 = -13, z0 = -1, x1 = 2, z1 = 11, floor = "WoodPlanks", floorColor = OAK, wall = { 0.46, 0.41, 0.31 } },
		{ name = "kitchen", x0 = 2, z0 = -1, x1 = 13, z1 = 11, floor = "CeramicTiles", floorColor = { 0.40, 0.36, 0.28 }, wall = { 0.42, 0.47, 0.42 } },
		{ name = "bedroom", x0 = -13, z0 = -11, x1 = -3, z1 = -1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.42, 0.42, 0.47 } },
		{ name = "bathroom", x0 = -3, z0 = -11, x1 = 4, z1 = -1, floor = "CeramicTiles", floorColor = { 0.44, 0.45, 0.42 }, wall = { 0.42, 0.49, 0.47 } },
		{ name = "nursery", x0 = 4, z0 = -11, x1 = 13, z1 = -1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.50, 0.46, 0.33 } },
	},
	gaps = {
		{ x = -2, z = 11, kind = "door", w = 3.2, colour = { 0.20, 0.27, 0.22 }, open = 0.2 },
		{ x = -8.6, z = 11, kind = "window", w = 3.6, broken = true },
		{ x = 7.4, z = 11, kind = "window", w = 3.6, sill = 3.7 },
		{ x = 2, z = 6, kind = "arch", w = 4 },
		{ x = -6, z = -1, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 }, open = 1 },
		{ x = -0.6, z = -1, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 } },
		{ x = 8, z = -1, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 }, boards = 3 },
		{ x = 13, z = 4, kind = "door", w = 3.2, colour = { 0.31, 0.33, 0.28 } },
		{ x = -6, z = -11, kind = "window", w = 3.4 },
		{ x = 9, z = -11, kind = "window", w = 3.4 },
		{ x = -13, z = 5, kind = "window", w = 3.4 },
	},
	dress = {
		W("sofa", -11, 2.3, "w"), F("armchair", -7.4, 7.4, "w", -24), F("table2", -9.4, 4, "s", 80, 0.6), W("tv", -11.4, 10, "s", { y = 1.9, soft = true }), W("nightstand", -11.4, 10, "s"), P("trashbag", 0.6, 0, 9.6, "s", 20),
		W("stove", 4.4, 0, "n"), W("counter", 9.3, 9.4, "s"), W("fridge", 11.2, 0.6, "n"), F("roundtable", 6.4, 5.6, "s", 0, 0.62), F("chair", 6.1, 7.6, "n", -8), F("chair", 3.8, 9.9, "e", 38),
		F("bed", -10.4, -7, "s"), W("drawers", -4, -8, "e", { pool = "house" }), W("nightstand", -7.4, -10, "n"),
		W("bath", 0, -9.6, "n"), W("toilet", 3, -4, "e"), W("shelves", -2, -5.4, "w"),
		W("drawers", 6, -10, "n", { pool = "house" }), F("daybed", 11.6, -5, "w", 0, 0.8), F("rocker", 6.6, -6.4, "e", -16), P("box", 5.6, 0, -3.4, "s", 20),
	},
	items = {
		{ prop = "can_old", x = 6.6, y = 2.1, z = 5.8, use = "food" }, { prop = "jug", x = 9.6, y = 4.05, z = 9.8, use = "water" }, { prop = "hatchet", x = 12.4, y = 0.7, z = 6.6, turn = 90, tilt = { 14, 0, 0 } }, { prop = "nails", x = -11.2, y = 2.3, z = 9.4, count = 8 }, { prop = "medbox", x = -1.4, y = 3.9, z = -5.4 },
	},
	rest = { { kind = "fresh", look = "fresh_waitress", x = 10.8, z = 7.2, face = "s" }, { kind = "crusted", look = "crusted_miller", x = 9, z = -3.4, face = "e" } },
	words = {
		chalk("4 HERE\n3 LEFT", 1.6, 4.8, 11.46, "s", 1.6, 1.7), chalk("she wont\nstop\nrocking", 8, 7.5, -0.66, "s", 2.6, 0.9),
	},
}

return mill
