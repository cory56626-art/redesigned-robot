--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, INK, SERIF, PAPER = Draw.PINE, Draw.OAK, Draw.INK, Draw.SERIF, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local church: Plan.Blueprint = {
	name = "church", title = "THE CHURCH", x = 0, z = 0, turn = 0, base = 1.4, height = 14, ridge = "z",
	siding = { 0.60, 0.59, 0.545 }, trim = { 0.55, 0.535, 0.48 }, roof = { 0.15, 0.15, 0.16 }, roofPitch = 48,
	rooms = {
		{ name = "porch", x0 = -5, z0 = 12, x1 = 5, z1 = 22, floor = "WoodPlanks", floorColor = OAK, wall = { 0.47, 0.455, 0.40 } },
		{ name = "cloakroom", x0 = -14, z0 = 12, x1 = -5, z1 = 22, high = 9, floor = "WoodPlanks", floorColor = PINE, wall = { 0.44, 0.42, 0.36 } },
		{ name = "vestry", x0 = 5, z0 = 12, x1 = 14, z1 = 22, high = 9, floor = "WoodPlanks", floorColor = PINE, wall = { 0.44, 0.42, 0.36 } },
		{ name = "nave", x0 = -14, z0 = -20, x1 = 14, z1 = 12, ring = 2.6, floor = "WoodPlanks", floorColor = OAK, wall = { 0.50, 0.485, 0.43 } },
	},
	gaps = {
		{ x = 0, z = 22, kind = "door", w = 4.4, head = 8, colour = { 0.30, 0.10, 0.08 }, boards = 4 },
		{ x = 0, z = 12, kind = "arch", w = 5, head = 8.4 },
		{ x = -5, z = 17, kind = "door", w = 3, colour = { 0.42, 0.40, 0.34 }, open = 0.6 },
		{ x = 5, z = 17, kind = "door", w = 3, colour = { 0.42, 0.40, 0.34 } },
		{ x = -14, z = 6, kind = "window", w = 3, sill = 4, head = 11 },
		{ x = -14, z = -3, kind = "window", w = 3, sill = 4, head = 11, broken = true },
		{ x = -14, z = -12, kind = "window", w = 3, sill = 4, head = 11 },
		{ x = 14, z = 6, kind = "window", w = 3, sill = 4, head = 11 },
		{ x = 14, z = -3, kind = "window", w = 3, sill = 4, head = 11 },
		{ x = 14, z = -12, kind = "window", w = 3, sill = 4, head = 11, broken = true },
		{ x = 14, z = 17, kind = "window", w = 3, sill = 3.4 },
		{ x = 9.5, z = -20, kind = "door", w = 3.4, colour = { 0.30, 0.10, 0.08 }, open = 0.4 },
	},
	dress = {
		F("pew", -7.6, 7.6, "n"), F("pew", 7.6, 7.6, "n", 5), F("pew", -7.6, 3.4, "n"), F("pew", 7.6, 3.4, "n"), F("pew", -7.6, -0.8, "n", -4), F("pew", 7.6, -0.8, "n"), F("pew", -7.6, -5, "n"), F("pew", 7.6, -5, "n"), F("table", 0, -16, "s"), P("candles", -2.6, 3.2, -16, "s"), P("candles", 2.6, 3.2, -16.2, "s"), W("bookshelf", -9, -18, "n"),
		W("bench", -12, 15, "w"), W("dresser", -9, 21, "s"), P("suitcase", -7, 0, 14, "s", 20), P("suitcase", -9.4, 0, 14.4, "s", 80), P("suitcase", -8, 0, 16.4, "s", -40),
		W("desk", 10, 14, "n"), F("chair2", 12.4, 17.4, "w", 20), W("drawers", 11.4, 21, "s", { pool = "desk" }), W("nightstand", 6.4, 20, "w", { pool = "bedside" }),
	},
	items = {
		{ prop = "jug", x = 0.4, y = 3.22, z = -15.6, use = "vinegar" }, { prop = "rags", x = -8, y = 1.7, z = 3.4 }, { prop = "medbox", x = 11.4, y = 2.76, z = 13.8 }, { prop = "spade", x = 12.6, y = 1.9, z = -19.2, tilt = { 8, 0, 0 } },
		{ prop = "weight", x = -11.2, y = 0.12, z = 2, turn = 40 }, { prop = "pole", x = 11.4, y = 3.1, z = -3, turn = 90, tilt = { 5, 0, 0 } },
	},
	rest = { { kind = "resident", look = "resident_teacher", x = 0, z = -13, face = "n" }, { kind = "resident", look = "resident_farmer", x = -9, z = 5.4, face = "n" }, { kind = "resident", look = "resident_logger", x = 6, z = 1.2, face = "n" } },
	words = {
		chalk("DONT RING IT", 0, 9.6, 22.46, "s", 5.4, 1.6, -3), chalk("IT BRINGS\nTHEM ALL", 3.6, 5.2, 12.34, "s", 2, 1.7, 4), sign("ALL ARE WELCOME", 6.6, 5.2, 22.46, "s", 2.8, 1.5, INK, PAPER, SERIF), chalk("THEY ALL CAME", 6.7, 3.6, 22.48, "s", 2.9, 1, -4),
	},
}

return church
