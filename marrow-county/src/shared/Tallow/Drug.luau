--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local LINO, SLAB, CREAM, WHITE, INK, SERIF, PAPER = Draw.LINO, Draw.SLAB, Draw.CREAM, Draw.WHITE, Draw.INK, Draw.SERIF, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local drug: Plan.Blueprint = {
	name = "drug", title = "TALLOW DRUG", x = 0, z = 0, turn = 0, base = 0.55, height = 10, front = 17.6, upper = 4,
	siding = CREAM, sidingMaterial = "Brick", trim = { 0.27, 0.075, 0.07 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "TALLOW DRUG CO.", color = WHITE, back = { 0.23, 0.06, 0.055 } }, awning = { 0.27, 0.075, 0.065 },
	rooms = {
		{ name = "shop", x0 = -14, z0 = -3, x1 = 14, z1 = 15, floor = "CeramicTiles", floorColor = LINO, wall = { 0.44, 0.47, 0.42 } },
		{ name = "dispensary", x0 = -14, z0 = -15, x1 = 3, z1 = -3, floor = "CeramicTiles", floorColor = { 0.38, 0.39, 0.36 }, wall = { 0.46, 0.45, 0.38 } },
		{ name = "stock room", x0 = 3, z0 = -15, x1 = 14, z1 = -3, floor = "Concrete", floorColor = SLAB, wall = { 0.36, 0.34, 0.29 } },
	},
	gaps = {
		{ x = 8.4, z = 15, kind = "door", w = 3.4, pane = true, colour = { 0.27, 0.075, 0.07 } },
		{ x = -8, z = 15, kind = "window", w = 7.4, sill = 2, head = 8 },
		{ x = 1.4, z = 15, kind = "window", w = 6.4, sill = 2, head = 8, broken = true },
		{ x = -0.4, z = -3, kind = "door", w = 3, colour = { 0.40, 0.38, 0.32 }, boards = 3 },
		{ x = 3, z = -9, kind = "door", w = 3, colour = { 0.40, 0.38, 0.32 }, open = 0.5 },
		{ x = 9, z = -15, kind = "door", w = 3.6, colour = { 0.22, 0.23, 0.22 } },
		{ x = -9, z = -15, kind = "window", w = 3.4, sill = 4.4 },
		{ x = -8.6, z = -3, kind = "bars", w = 5, sill = 3.5, head = 7 },
		{ x = 9.4, z = -3, kind = "door", w = 3, colour = { 0.40, 0.38, 0.32 } },
	},
	dress = {
		F("counter2", 7.6, 4.3, "w", 0, 0.9), P("register", 7.6, 3.16, 6.9, "w"), F("barstool", 5, 1.6, "e", 20), F("barstool", 5, 4.2, "e", -12), F("barstool", 4.8, 6.8, "e", 60), W("rack", 12, 1, "e", { pool = "drug" }), W("rack", 12, 4.4, "e", { pool = "shelf" }), W("medcabinet", 12, 9.4, "e", { pool = "drug" }),
		F("gondola2", -4.4, 5, "e", 4), W("rack", -13, 9.6, "w", { pool = "drug" }), W("rack", -13, 6, "w", { pool = "leavings" }), F("chair3", -11.6, -1.4, "e", 16), P("wetfloor", 1.2, 0, 1, "s", 30), P("box", -9, 0, 8, "s", 40),
		F("counter2", -9, -4.6, "n", 0, 0.85), F("stool", -9, -7, "s", 12), W("medcabinet", -12, -10, "w", { pool = "drug" }), W("rack", -4.4, -13, "n", { pool = "drug" }), W("rack", -1.2, -13, "n", { pool = "leavings" }), W("desk2", 1, -6, "e"),
		W("rack", 12, -8, "e", { pool = "drug" }), W("rack", 12, -4.8, "e"), W("crate", 5, -13, "n"), P("box", 6.4, 0, -6, "s", 30), P("trashbag", 12.4, 0, -13.2, "s", 80),
	},
	items = {
		{ prop = "jug", x = -10.8, y = 3.35, z = -4.6, turn = 20, use = "vinegar" }, { prop = "jug", x = -7.2, y = 3.35, z = -4.8, turn = 70, use = "vinegar" }, { prop = "medbox", x = 1.4, y = 3.1, z = -6.2, turn = 80 }, { prop = "rags", x = 7.6, y = 3.4, z = 2.2 }, { prop = "tape", x = 10.4, y = 0.4, z = -11 },
	},
	rest = { { kind = "fresh", look = "fresh_nurse", x = -5, z = -10, face = "n" }, { kind = "resident", look = "resident_teacher", x = -10.4, z = 2.4, face = "e" } },
	words = {
		sign("VINEGAR\n1 PER HOUSEHOLD", -8.6, 8.2, -2.68, "s", 4.2, 1.7, INK, PAPER), chalk("NONE", -7.4, 8.3, -2.6, "s", 3, 1.3, -9), chalk("shes still in there", -0.4, 8, -2.66, "s", 3, 0.8), sign("CURB SERVICE", -8, 1.1, 15.56, "s", 4, 0.8, { 0.62, 0.56, 0.42 }, { 0.23, 0.06, 0.055 }, SERIF),
	},
}

return drug
