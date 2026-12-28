--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local OAK, DARK, SLAB, BROWN, INK, PAPER = Draw.OAK, Draw.DARK, Draw.SLAB, Draw.BROWN, Draw.INK, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local sheriff: Plan.Blueprint = {
	name = "sheriff", title = "THE SHERIFF'S OFFICE", x = 0, z = 0, turn = 0, base = 0.55, height = 10, front = 15.4, upper = 0,
	siding = BROWN, sidingMaterial = "Brick", trim = { 0.44, 0.41, 0.33 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "MARROW COUNTY SHERIFF", color = { 0.74, 0.66, 0.42 }, back = { 0.10, 0.10, 0.095 } },
	rooms = {
		{ name = "front office", x0 = -18, z0 = 0, x1 = 6, z1 = 16, floor = "WoodPlanks", floorColor = DARK, wall = { 0.40, 0.42, 0.37 } },
		{ name = "sheriff's room", x0 = 6, z0 = 0, x1 = 18, z1 = 16, floor = "WoodPlanks", floorColor = OAK, wall = { 0.36, 0.30, 0.22 }, wallMaterial = "WoodPlanks" },
		{ name = "cell row", x0 = -18, z0 = -6, x1 = 18, z1 = 0, floor = "Concrete", floorColor = SLAB, wall = { 0.34, 0.37, 0.34 } },
		{ name = "first cell", x0 = -18, z0 = -16, x1 = -6, z1 = -6, floor = "Concrete", floorColor = { 0.26, 0.255, 0.24 }, wall = { 0.32, 0.33, 0.30 } },
		{ name = "second cell", x0 = -6, z0 = -16, x1 = 6, z1 = -6, floor = "Concrete", floorColor = { 0.26, 0.255, 0.24 }, wall = { 0.32, 0.33, 0.30 } },
		{ name = "gun room", x0 = 6, z0 = -16, x1 = 18, z1 = -6, floor = "Concrete", floorColor = SLAB, wall = { 0.33, 0.33, 0.30 } },
	},
	gaps = {
		{ x = -4, z = 16, kind = "door", w = 3.6, colour = { 0.25, 0.16, 0.10 } },
		{ x = -12, z = 16, kind = "window", w = 5.6, sill = 2.8, head = 7.8, boards = -2 },
		{ x = 2.2, z = 16, kind = "window", w = 4.6, sill = 2.8, head = 7.8 },
		{ x = 12, z = 16, kind = "window", w = 5.6, sill = 2.8, head = 7.8 },
		{ x = 6, z = 9, kind = "door", w = 3.2, colour = { 0.28, 0.19, 0.12 }, open = 0.8 },
		{ x = -3, z = 0, kind = "door", w = 3.4, colour = { 0.20, 0.225, 0.21 }, open = 1 },
		{ x = -14, z = -6, kind = "bars", w = 6.4, sill = 0.2, head = 8 },
		{ x = -8.4, z = -6, kind = "arch", w = 3.2 },
		{ x = -2, z = -6, kind = "bars", w = 6.4, sill = 0.2, head = 8 },
		{ x = 3.6, z = -6, kind = "arch", w = 3.2 },
		{ x = 12, z = -6, kind = "door", w = 3.2, colour = { 0.20, 0.225, 0.21 } },
		{ x = 18, z = -3, kind = "door", w = 3.4, colour = { 0.20, 0.225, 0.21 } },
		{ x = -18, z = 8, kind = "window", w = 3.6, sill = 3.6 },
		{ x = 18, z = 6, kind = "window", w = 3.6, sill = 3.6, broken = true },
		{ x = -12, z = -16, kind = "window", w = 2, sill = 6, head = 7.8 },
		{ x = 0, z = -16, kind = "window", w = 2, sill = 6, head = 7.8, broken = true },
	},
	dress = {
		F("counter2", -13.2, 8.6, "s"), F("desk", 1.8, 5.4, "s", -6), F("chair3", 1.6, 2.6, "s", 22), F("desk", -13.6, 4.6, "s"), F("chair3", -13.2, 1.7, "s", -14), W("lockers", -8, 1, "n", { pool = "locker" }), W("drawers", 4, 12.6, "e", { pool = "desk" }), P("payphone", -7.6, 4.4, 15.3, "n", 0, 0.9), W("bench", -16, 13, "w"), P("box", 3.8, 0, 1.6, "s", 30),
		F("desk", 11.6, 6.2, "s"), F("chair2", 11, 3, "s", 14), W("bookshelf", 15.2, 1, "n"), W("drawers", 16, 11.4, "e", { pool = "deputy" }), W("nightstand", 7.4, 13.6, "w", { pool = "" }), P("radio", 7.6, 2.05, 13.6, "e", 0, 0.7),
		W("chair3", 9, -1, "s"), P("trashbag", -16.4, 0, -4.4, "s", 10),
		F("cot", -16.2, -12.4, "s"), W("toilet", -8, -14, "n"),
		W("toilet", 4, -14, "n"), W("toolchest", 3, -9.7, "e", { pool = "scrap" }), P("lantern", 5.3, 0, -8.1, "e", 20, 1.2),
		W("lockers", 16, -11, "e", { pool = "locker" }), W("rack", 9.2, -14, "n", { pool = "tools" }), W("rack", 12.6, -14, "n", { pool = "armoury" }), W("crate", 8, -8, "w", { pool = "tools" }),
		-- somewhere to make things, and to mend them
		P("benchkit", -14.5, 2.62, 5.25, "n"), P("vise", -11.1, 2.62, 3.4, "n"),
	},
	items = {
		{ prop = "bat", x = 1, y = 2.76, z = 5.2, turn = 70, tilt = { 90, 0, 0 } }, { prop = "medbox", x = 10, y = 2.76, z = 6.6, turn = 10 }, { prop = "tape", x = 12.4, y = 2.76, z = 5.6 }, { prop = "flare", x = 11.6, y = 2.72, z = 5.1, turn = 118, tilt = { 90, 0, 0 } }, { prop = "nails", x = -12.6, y = 3.55, z = 8.4, count = 12 }, { prop = "plank2", x = 16.6, y = 0.3, z = -14.6, turn = 0, tilt = { 86, 0, 0 }, count = 4, use = "plank" }, { prop = "gun38", x = 7.0, y = 1.3, z = -7.6, turn = 14, tilt = { 0, 0, 90 }, wear = 0.66, load = 3 }, { prop = "box38", x = 7.05, y = 1.3, z = -8.75, turn = -24, count = 6, use = "round38" }, { prop = "boltcutters", x = -1.6, y = 1.4, z = 0.5, tilt = { 10, 0, 0 }, use = "" },
		{ prop = "haft", x = 17.4, y = 1.5, z = -6.6, turn = -45, tilt = { 12, 0, 0 } }, { prop = "wire", x = -10.9, y = 2.75, z = 5.5 },
		{ prop = "wear_deputyvest", x = 15.6, y = 0.38, z = -8, turn = -30, use = "deputyvest", wear = 0.8 },
	},
	rest = { { kind = "resident", look = "resident_logger", x = -13, z = -10, face = "n" }, { kind = "resident", look = "resident_farmer", x = 14.4, z = 13.4, face = "e" }, { kind = "fresh", look = "fresh_denim", x = 14, z = -2.6, face = "w" } },
	words = {
		chalk("16 HERE\n5 LEFT\n11 SET", 7.4, 5, 16.56, "s", 1.9, 2.6), sign("ALL PERSONS MUST\nREGISTER INSIDE", -7.8, 5.2, 16.58, "s", 2.4, 1.3, INK, PAPER), chalk("HE WAS FINE LAST NIGHT", -2, 8.9, -5.66, "s", 6, 0.8), chalk("WE LET HIM OUT", 9, 5.4, -5.66, "s", 2.4, 1.4, 5),
	},
	hollows = { { x = -16.4, z = 0, face = "s", says = "FOUR NIGHTS RUNNING\nWE SEARCHED EVERYWHERE" }, { x = 8.3, z = 0, face = "s" }, { x = 6, z = -12, face = "e", says = "in case" } },
	berths = { F("bunks", -3.8, -9.9, "s") }, knot = { -6, -16, 1, 1 }, lair = { room = "the second cell", hold = { 6, 12 }, how = "Through the office to the back: the door behind you, and the one at the far end of the row." },
}

return sheriff
