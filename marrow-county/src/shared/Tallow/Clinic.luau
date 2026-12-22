--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local INK, PAPER = Draw.INK, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local clinic: Plan.Blueprint = {
	name = "clinic", title = "THE CLINIC", x = 0, z = 0, turn = 0, base = 0.55, height = 9.4, front = 13.6, upper = 0,
	siding = { 0.44, 0.46, 0.42 }, sidingMaterial = "Brick", trim = { 0.17, 0.27, 0.25 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "COUNTY CLINIC", color = { 0.13, 0.24, 0.22 }, back = { 0.60, 0.58, 0.50 } },
	rooms = {
		{ name = "waiting room", x0 = -15, z0 = 3, x1 = 5, z1 = 15, floor = "CeramicTiles", floorColor = { 0.40, 0.42, 0.38 }, wall = { 0.43, 0.48, 0.44 } },
		{ name = "front desk", x0 = 5, z0 = 3, x1 = 15, z1 = 15, floor = "CeramicTiles", floorColor = { 0.40, 0.42, 0.38 }, wall = { 0.43, 0.48, 0.44 } },
		{ name = "corridor", x0 = -15, z0 = -2, x1 = 15, z1 = 3, floor = "CeramicTiles", floorColor = { 0.36, 0.38, 0.35 }, wall = { 0.44, 0.46, 0.41 } },
		{ name = "first ward", x0 = -15, z0 = -15, x1 = -5, z1 = -2, floor = "CeramicTiles", floorColor = { 0.40, 0.42, 0.38 }, wall = { 0.45, 0.47, 0.42 } },
		{ name = "second ward", x0 = -5, z0 = -15, x1 = 5, z1 = -2, floor = "CeramicTiles", floorColor = { 0.40, 0.42, 0.38 }, wall = { 0.45, 0.47, 0.42 } },
		{ name = "dispensary", x0 = 5, z0 = -15, x1 = 15, z1 = -2, floor = "CeramicTiles", floorColor = { 0.40, 0.42, 0.38 }, wall = { 0.42, 0.42, 0.37 } },
	},
	gaps = {
		{ x = -5, z = 15, kind = "door", w = 3.6, pane = true, colour = { 0.17, 0.27, 0.25 } },
		{ x = -11, z = 15, kind = "window", w = 4.6, sill = 2.8 },
		{ x = 1, z = 15, kind = "window", w = 5, sill = 2.8, broken = true },
		{ x = 10, z = 15, kind = "window", w = 5, sill = 2.8 },
		{ x = 5, z = 8, kind = "arch", w = 5 },
		{ x = -5, z = 3, kind = "arch", w = 4 },
		{ x = 11.6, z = 3, kind = "door", w = 3, colour = { 0.40, 0.42, 0.38 }, open = 0.4 },
		{ x = -10, z = -2, kind = "door", w = 3.2, colour = { 0.40, 0.42, 0.38 }, open = 1 },
		{ x = 0, z = -2, kind = "door", w = 3.2, colour = { 0.40, 0.42, 0.38 } },
		{ x = 10, z = -2, kind = "door", w = 3.2, colour = { 0.40, 0.42, 0.38 } },
		{ x = 15, z = 0.5, kind = "door", w = 3.4, colour = { 0.24, 0.25, 0.24 } },
		{ x = -10, z = -15, kind = "window", w = 3.4, sill = 3.6 },
		{ x = 0, z = -15, kind = "window", w = 3.4, sill = 3.6, boards = -3 },
		{ x = -15, z = 9, kind = "window", w = 3.6, sill = 2.8 },
	},
	dress = {
		W("chair3", -13.4, 14, "s"), W("chair3", -11, 14, "s"), W("chair3", -8.6, 14, "s"), W("chair3", -14, 5.2, "w"), W("chair3", -14, 9.4, "w"), F("chair3", 1.6, 5, "w", 70), F("wheelchair", -8.4, 7.6, "e", 30), W("bin", 2, 14, "s", { scale = 0.7 }), F("table2", 0.4, 11, "s", 0, 0.7), P("box", -3, 0, 4.6, "s", 24),
		F("counter2", 9.4, 9.4, "w", 0, 0.82), W("drawers", 13.6, 11, "e", { pool = "desk" }), F("chair3", 11.8, 8, "w", 20), W("desk2", 13.6, 5.6, "e"), P("register", 9.4, 2.9, 12, "w", 0, 0.8),
		F("wheelchair", 3.5, 1.6, "w", -3), P("trashbag", -13.6, 0, 1.4, "s", 40), W("bench", 8, 2, "s"),
		F("exam", -12, -8.6, "s"), W("shelves", -7, -13, "e", { pool = "drug" }), W("medcabinet", -7, -6.2, "e", { pool = "drug" }), F("stool", -13.4, -13.4, "s"),
		F("exam", -3, -8.4, "s", 4), F("exam", 3, -9.4, "s", -5), W("shelves", 4, -4, "e", { pool = "bathroom" }), P("bucket", -4, 0, -13.6),
		W("medcabinet", 13, -9, "e", { pool = "drug" }), W("rack", 7.4, -13, "n", { pool = "drug" }), W("rack", 10.8, -13, "n", { pool = "leavings" }), W("fridge", 6, -5.4, "w", { pool = "drug" }),
	},
	items = {
		{ prop = "medbox", x = -12, y = 3.0, z = -7, turn = 30 }, { prop = "rags", x = 0.4, y = 1.3, z = 11 }, { prop = "rags", x = 3, y = 3.0, z = -9.8 }, { prop = "tape", x = 9.4, y = 2.9, z = 7.6 }, { prop = "medbox", x = 7.4, y = 3.9, z = -13.6, turn = 10 }, { prop = "jug", x = 13.4, y = 3.0, z = 5.4, use = "water" },
	},
	rest = { { kind = "fresh", look = "fresh_nurse", x = 0.6, z = -6, face = "n" }, { kind = "resident", look = "resident_teacher", x = -12.4, z = 7.6, face = "s" }, { kind = "fresh", look = "fresh_denim", x = 12.4, z = -4.4, face = "e" } },
	words = {
		sign("IF IT CLICKS\nWHEN YOU BEND IT\nGO HOME", -14.66, 6.2, 4.4, "e", 2.4, 1.9, INK, PAPER), chalk("WE STOPPED COUNTING", 0, 7.9, 2.66, "n", 5, 0.9), chalk("40 IN\n0 OUT", -2.2, 5.2, 15.56, "s", 1.5, 1.6, -3),
	},
}

return clinic
