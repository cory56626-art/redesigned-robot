--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, INK, SERIF = Draw.PINE, Draw.OAK, Draw.INK, Draw.SERIF
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local marsh: Plan.Blueprint = {
	name = "marsh", title = "MARSH HOUSE", x = 0, z = 0, turn = 0, base = 1.5, height = 8.7,
	siding = { 0.41, 0.45, 0.46 }, trim = { 0.55, 0.53, 0.45 }, roof = { 0.17, 0.165, 0.17 }, roofPitch = 41,
	rooms = {
		{ name = "hall", x0 = -3, z0 = -17, x1 = 3, z1 = 17, floor = "WoodPlanks", floorColor = OAK, wall = { 0.45, 0.38, 0.29 } },
		{ name = "parlour", x0 = -15, z0 = 5, x1 = -3, z1 = 17, floor = "WoodPlanks", floorColor = OAK, wall = { 0.35, 0.40, 0.35 } },
		{ name = "dining room", x0 = -15, z0 = -6, x1 = -3, z1 = 5, floor = "WoodPlanks", floorColor = OAK, wall = { 0.47, 0.39, 0.35 } },
		{ name = "kitchen", x0 = -15, z0 = -17, x1 = -3, z1 = -6, floor = "CeramicTiles", floorColor = { 0.40, 0.36, 0.28 }, wall = { 0.50, 0.47, 0.35 } },
		{ name = "room one", x0 = 3, z0 = 7, x1 = 15, z1 = 17, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.43, 0.47 } },
		{ name = "room two", x0 = 3, z0 = -3, x1 = 15, z1 = 7, floor = "WoodPlanks", floorColor = PINE, wall = { 0.47, 0.42, 0.33 } },
		{ name = "washroom", x0 = 3, z0 = -8, x1 = 15, z1 = -3, floor = "CeramicTiles", floorColor = { 0.44, 0.45, 0.42 }, wall = { 0.42, 0.49, 0.47 } },
		{ name = "room three", x0 = 3, z0 = -17, x1 = 15, z1 = -8, floor = "WoodPlanks", floorColor = PINE, wall = { 0.42, 0.36, 0.38 } },
	},
	gaps = {
		{ x = 0, z = 17, kind = "door", w = 3.3, colour = { 0.20, 0.25, 0.30 } },
		{ x = -9, z = 17, kind = "window", w = 3.6 },
		{ x = 9, z = 17, kind = "window", w = 3.6, broken = true },
		{ x = 0, z = -17, kind = "door", w = 3.2, colour = { 0.31, 0.33, 0.28 }, open = 0.3 },
		{ x = -3, z = 11, kind = "arch", w = 5 },
		{ x = -3, z = 0, kind = "door", w = 3.2, colour = { 0.42, 0.38, 0.30 }, open = 0.7 },
		{ x = -3, z = -11, kind = "door", w = 3.2, colour = { 0.42, 0.38, 0.30 } },
		{ x = -9, z = -6, kind = "arch", w = 3.4 },
		{ x = 3, z = 12, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 }, open = 0.5 },
		{ x = 3, z = 2, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 } },
		{ x = 3, z = -5.4, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 } },
		{ x = 3, z = -13, kind = "door", w = 3, colour = { 0.42, 0.38, 0.30 } },
		{ x = -15, z = 11, kind = "window", w = 3.4 },
		{ x = -15, z = -1, kind = "window", w = 3.4, broken = true },
		{ x = -9, z = -17, kind = "window", w = 3.4, sill = 3.7 },
		{ x = 15, z = 4.4, kind = "window", w = 3.4 },
		{ x = 5.8, z = -17, kind = "window", w = 3.4 },
	},
	dress = {
		W("nightstand", 1.6, 8, "e"), W("clock", -1.8, 4.6, "w"), P("trashbag", 1.8, 0, -15.4, "s", 40),
		W("sofa", -13, 11, "w"), F("armchair", -5.4, 15, "w", 20), W("bookshelf", -11, 7, "n"), F("table2", -10.5, 11, "s", 84, 0.7), W("tv", -6, 6, "n", { y = 1.8, soft = true }), W("nightstand", -6, 6, "n", { pool = "bedside" }), P("rags", -10.5, 1.3, 11, "s"),
		F("table", -9.5, -0.9, "s", 0, 0.75), F("chair", -11.7, -3, "s", 6), F("chair", -11.4, 1.3, "n", -10), F("chair", -8, 1.3, "n", 12), F("chair", -13.4, -0.8, "e", 14, 0.9), W("medcabinet", -10.7, 3, "s", { pool = "house" }),
		W("stove", -13, -15, "n"), W("counter", -13, -11, "w"), W("fridge", -4.6, -15, "n"), W("shelves", -4, -7.4, "e", { pool = "kitchen" }), P("bucket", -13.6, 0, -7.4),
		F("bed", 12.4, 11, "s"), W("nightstand", 8.6, 8, "n"), W("drawers", 6.2, 16, "s", { pool = "house" }), P("suitcase", 8, 0, 13.4, "s", 34),
		F("bed", 11.2, -0.6, "w"), W("nightstand", 11, 6, "s"), W("dresser", 5.6, 6, "s"), P("suitcase", 5.2, 0, -1.8, "s", -20), P("suitcase", 9, 0, 2.6, "s", 70),
		W("bath", 11.6, -7, "n"), W("toilet", 13.8, -4.2, "e"), W("shelves", 7, -7, "n"),
		W("toolchest", 4.6, -11, "s", { pool = "scrap" }), P("lantern", 6.4, 0, -8.9, "s", 20, 1.2), F("chair2", -1.6, -7, "e", -30),
		-- somewhere to make things, and to mend them
		P("benchkit", -11, 2.4, -1.55, "s", 0, 0.8),
	},
	items = {
		{ prop = "can_old", x = -9, y = 2.5, z = -0.6, use = "food" }, { prop = "jug", x = -13.6, y = 4.02, z = -11.6, use = "water" }, { prop = "cassette", x = 11, y = 2.18, z = 5.4, turn = 20, tilt = { 90, 0, 0 }, use = "" }, { prop = "axe", x = 1.9, y = 1.05, z = -16.2, turn = 30, tilt = { 16, 0, 0 } }, { prop = "nails", x = 1.9, y = 2.3, z = 8, count = 10 }, { prop = "plank1", x = -1.7, y = 0.3, z = -13.4, turn = 90, tilt = { 80, 0, 0 }, count = 5, use = "plank" }, { prop = "rags", x = 8.5, y = 2.2, z = 7.9 },
		-- packed, and by the window, and never picked up
		{ prop = "wear_rucksack", x = 8.8, y = 0.75, z = 15.4, turn = 170, use = "rucksack", wear = 0.9 },
		-- older than the house, and only ever down off the wall to be dusted; and what somebody went and bought for it
		{ prop = "lever", x = -6.8, y = 5.9, z = 5.46, turn = -90, wear = 0.7, load = 5, hung = true, late = true }, { prop = "box38", x = -10.95, y = 1.3, z = 11.35, turn = 24, count = 6, use = "round38", late = true },
		{ prop = "leg", x = -4.1, y = 0.12, z = 4.2, turn = 70, tilt = { 90, 0, 0 } }, { prop = "weight", x = -3.6, y = 0.12, z = 16.2, turn = 30 },
	},
	rest = { { kind = "resident", look = "resident_teacher", x = -5.2, z = 2.4, face = "w" }, { kind = "fresh", look = "fresh_nurse", x = 8.4, z = -5, face = "e" }, { kind = "fresh", look = "fresh_fisher", x = 9, z = 4.4, face = "e" } },
	words = {
		sign("MARSH HOUSE\nROOMS  BY WEEK OR MONTH", 6.4, 6.3, 17.46, "s", 3.6, 1.5, INK, { 0.62, 0.59, 0.47 }, SERIF), chalk("1\nGONE", 2.64, 5.2, 14.4, "w", 1.2, 1.6), chalk("2\nGONE", 2.64, 5.2, 4.4, "w", 1.2, 1.6), chalk("3\nDONT", 2.64, 5.2, -10.6, "w", 1.2, 1.6, 4), chalk("rent is due", -2.64, 4.4, -4, "e", 2, 0.8, -5),
	},
	hollows = { { x = -15, z = 15.3, face = "e", says = "NO NOISE\nAFTER NINE" }, { x = -3, z = -4.2, face = "w" }, { x = 3, z = 8.6, face = "e", says = "ROOM FOUR" } },
	berths = { F("cot", 13.1, -11.4, "n") }, knot = { 15, -17, -1, 1 }, lair = { room = "room three", hold = { 12, 17 }, how = "The end of the hall, on the right: its door and its window, with you inside." },
}

return marsh
