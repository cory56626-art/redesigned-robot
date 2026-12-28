--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, SLAB, RED, WHITE, INK, SERIF = Draw.PINE, Draw.OAK, Draw.SLAB, Draw.RED, Draw.WHITE, Draw.INK, Draw.SERIF
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local hollis: Plan.Blueprint = {
	name = "hollis", title = "HOLLIS HARDWARE", x = 0, z = 0, turn = 0, base = 0.55, height = 10, front = 20, upper = 5,
	siding = RED, sidingMaterial = "Brick", trim = { 0.13, 0.19, 0.145 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "HOLLIS HARDWARE", color = WHITE, back = { 0.09, 0.145, 0.11 } }, awning = { 0.12, 0.18, 0.135 },
	rooms = {
		{ name = "shop", x0 = -17, z0 = -4, x1 = 17, z1 = 16, floor = "WoodPlanks", floorColor = OAK, wall = { 0.42, 0.40, 0.32 } },
		{ name = "store", x0 = -17, z0 = -16, x1 = 1, z1 = -4, floor = "Concrete", floorColor = SLAB, wall = { 0.30, 0.16, 0.12 }, wallMaterial = "Brick" },
		{ name = "office", x0 = 1, z0 = -16, x1 = 17, z1 = -4, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.42, 0.36 } },
	},
	gaps = {
		{ x = 0, z = 16, kind = "door", w = 3.6, pane = true, colour = { 0.13, 0.19, 0.145 }, open = 0.6 },
		{ x = -9.4, z = 16, kind = "window", w = 7.4, sill = 2, head = 8 },
		{ x = 9.4, z = 16, kind = "window", w = 7.4, sill = 2, head = 8, broken = true },
		{ x = -8, z = -4, kind = "door", w = 3.4, colour = { 0.33, 0.29, 0.22 }, open = 1 },
		{ x = 6, z = -4, kind = "door", w = 3.2, colour = { 0.33, 0.29, 0.22 } },
		{ x = -12.6, z = -16, kind = "door", w = 3.8, colour = { 0.25, 0.14, 0.10 } },
		{ x = 11, z = -16, kind = "window", w = 3.4, sill = 4 },
		{ x = 17, z = 5, kind = "window", w = 3.4, sill = 4 },
		{ x = -17, z = 4, kind = "window", w = 3.4, sill = 4, boards = -3 },
	},
	dress = {
		W("nailbins", -13, 11.5, "w"), W("nailbins", 12.6, -1, "n"), F("gondola1", -7.6, 6.6, "e"), F("gondola2", 7.6, 9.4, "e"), F("counter2", 8.2, 1.4, "s", 0, 1, "till"), P("register", 5.8, 3.5, 1.4, "s"),
		W("ladder", 15, 12, "e"), F("barrel", -1.8, -2.3, "s"), F("barrel", 0.4, -2.5, "s", 40), W("toolchest", -14, -1, "w", { pool = "tools" }), F("chalkboard", 3.6, 14, "s", -14),
		W("rack", -8.4, -14, "n"), W("rack", -5.2, -14, "n"), W("rack", -2, -14, "n"), W("crate2", -15, -7, "w"), F("cement", -10.6, -11.4, "e", 8), P("cement", -10.6, 0.6, -11.4, "e", -6), F("handtruck", -4, -5.6, "n", 20), P("tyre", -15.6, 0, -10.8, "n", 0, 1, { 14, 40, 0 }), P("pallet", -11, 0, -7, "n", 12),
		W("desk", 11, -14, "n"), F("chair3", 11.4, -10.6, "n", 30), W("drawers", 15, -8, "e"), P("tv", 13.4, 2.6, -14.2, "s", -14, 0.9), W("bookshelf", 3, -12, "w"), P("box", 14.6, 0, -11.6, "w", 25), P("trashbag", 3.2, 0, -5.8, "s"),
		-- somewhere to make things, and to mend them
		P("benchkit", 9.05, 2.62, -14.7, "s", 0, 0.85), P("vise", 13.9, 2.62, -13.2, "s"),
	},
	items = {
		{ prop = "hammer", x = 9.4, y = 3.56, z = 1.2, turn = 24, tilt = { 90, 0, 0 } }, { prop = "nails", x = -14.9, y = 2.9, z = 12.4, count = 14 }, { prop = "sledge", x = 16, y = 1.75, z = 8.4, turn = 90, tilt = { 14, 0, 0 } }, { prop = "tape", x = 10.4, y = 2.75, z = -14.2 },
		{ prop = "plank1", x = -16, y = 0.5, z = -13.2, turn = 90, tilt = { 82, 0, 0 }, count = 6, use = "plank" }, { prop = "jerrycan", x = -3.4, y = 0.86, z = -9.4, turn = 60, use = "" },
		-- stood in the corner behind the desk, and he never got to it
		{ prop = "gun12", x = 16.3, y = 2, z = -15.2, turn = 45, tilt = { 82, 0, 0 }, wear = 0.5, load = 2 }, { prop = "box12", x = 11.9, y = 2.75, z = -13.4, turn = 30, count = 3, use = "shell12" },
		-- and what was for the porch roof, on the bench beside it
		{ prop = "nailgun", x = 11.1, y = 2.74, z = -14.3, turn = 200, tilt = { 0, 0, 90 }, wear = 0.8, load = 6, late = true },
		{ prop = "haft", x = -6.8, y = 1.5, z = -13.0, turn = 20, tilt = { 14, 0, 0 } }, { prop = "saw", x = -9.4, y = 0.1, z = -6.2, tilt = { 0, 0, 90 } }, { prop = "saw", x = 9.9, y = 3.6, z = 2.1, turn = 30, tilt = { 0, 0, 90 } }, { prop = "wire", x = -13.2, y = 0.1, z = -13.4 }, { prop = "wire", x = 7.4, y = 3.6, z = 1.8 }, { prop = "pipe", x = -16.4, y = 1.45, z = -4.7, turn = 45, tilt = { 12, 0, 0 } },
		{ prop = "wear_hardhat", x = -15.8, y = 2.04, z = -7, turn = 60, use = "hardhat", wear = 0.85 },
		{ prop = "wear_toolbelt", x = 6.2, y = 3.86, z = 1.5, turn = 12, use = "toolbelt", wear = 0.9 },
	},
	rest = { { kind = "resident", look = "resident_logger", x = 3.4, z = -1.4, face = "s" }, { kind = "fresh", look = "fresh_denim", x = 12.6, z = -9.2, face = "e" } },
	words = {
		sign("ONE HAMMER PER FAMILY", -4.3, 6.2, 16.56, "s", 1.5, 1.1, INK, { 0.62, 0.58, 0.46 }), chalk("NO NAILS\nDONT ASK", 4, 4.6, 16.56, "s", 1.5, 1.7, 4), sign("NAILS\nBY THE POUND", -16.66, 6.7, 11.5, "e", 4.6, 1.7, WHITE, { 0.09, 0.145, 0.11 }, SERIF),
		chalk("HE HEARD ME COUNTING", 5.6, 5, -15.66, "s", 3.4, 1.6, -3),
	},
}

return hollis
