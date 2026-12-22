--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local SLAB, INK, TALL, PAPER = Draw.SLAB, Draw.INK, Draw.TALL, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local pruitt: Plan.Blueprint = {
	name = "pruitt", title = "PRUITT'S GROCERY", x = 0, z = 0, turn = 0, base = 0.55, height = 10, front = 18.6, upper = 5,
	siding = { 0.34, 0.165, 0.11 }, sidingMaterial = "Brick", trim = { 0.47, 0.44, 0.35 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "PRUITT'S", color = { 0.14, 0.12, 0.09 }, back = { 0.62, 0.50, 0.24 }, font = TALL }, awning = { 0.42, 0.34, 0.17 },
	rooms = {
		{ name = "shop", x0 = -18, z0 = -6, x1 = 18, z1 = 17, floor = "CeramicTiles", floorColor = { 0.40, 0.385, 0.33 }, wall = { 0.45, 0.44, 0.37 } },
		{ name = "stock room", x0 = -18, z0 = -17, x1 = 6, z1 = -6, floor = "Concrete", floorColor = SLAB, wall = { 0.31, 0.16, 0.12 }, wallMaterial = "Brick" },
		{ name = "cold room", x0 = 6, z0 = -17, x1 = 18, z1 = -6, floor = "Concrete", floorColor = { 0.35, 0.36, 0.36 }, wall = { 0.44, 0.46, 0.46 }, wallMaterial = "Metal" },
	},
	gaps = {
		{ x = 0, z = 17, kind = "door", w = 4, pane = true, colour = { 0.40, 0.37, 0.29 }, open = 1 },
		{ x = -10, z = 17, kind = "window", w = 7.8, sill = 1.8, head = 8, broken = true },
		{ x = 10, z = 17, kind = "window", w = 7.8, sill = 1.8, head = 8 },
		{ x = -9, z = -6, kind = "arch", w = 4.2 },
		{ x = 12, z = -6, kind = "door", w = 3.8, colour = { 0.40, 0.42, 0.42 }, boards = 4 },
		{ x = -12, z = -17, kind = "door", w = 4.4, colour = { 0.24, 0.25, 0.24 } },
		{ x = 6, z = -12, kind = "door", w = 3.4, colour = { 0.40, 0.42, 0.42 }, open = 0.2 },
		{ x = 18, z = 8, kind = "window", w = 3.4, sill = 5, head = 7.8 },
	},
	dress = {
		F("gondola1", -13, 6.2, "e"), F("gondola2", -13, -0.9, "e"), F("gondola1", -5.6, 6.2, "e"), F("gondola1", -5.6, -0.9, "e"), F("gondola2", 1.8, 6.2, "e"), F("gondola1", 1.8, -0.9, "e"), W("freezer", 16, 0.2, "e"), W("freezer", 16, 12.6, "e"),
		F("counter2", 8.4, 12.6, "w", 0, 0.78), P("register", 8.4, 2.75, 14.4, "w"), F("cart", 10.6, 4.4, "s", 34, 0.8, "shelf"), P("trashbag", -16.4, 0, 12.6, "s", 20), P("wetfloor", 5.2, 0, 9.6, "s", -20), P("box", -8.8, 0, 11, "s", 60),
		W("crate2", -16, -9, "w", { pool = "larder" }), W("rack", -5, -15, "n", { pool = "larder" }), W("rack", -1.8, -15, "n", { pool = "larder" }), W("rack", 1.4, -15, "n", { pool = "shelf" }), P("pallet", -8, 0, -11.4, "s", 6), F("crate", -8, -11.4, "s", 20, 1, "larder"), F("handtruck", 3.6, -8, "s", 160), W("barrel", -16.6, -14.6, "w"),
		W("rack", 16, -9, "e", { pool = "leavings" }), W("rack", 16, -13, "e", { pool = "leavings" }), F("table", 10.6, -14.6, "s", 0, 0.7),
	},
	items = {
		{ prop = "can_old", x = 8.2, y = 2.75, z = 10.6, use = "food", count = 2 }, { prop = "jug", x = 0.6, y = 0.6, z = -8, use = "vinegar" }, { prop = "jug", x = -3.4, y = 0.05, z = 13, use = "water", tilt = { 90, 0, 0 } }, { prop = "machete", x = 10.4, y = 2.32, z = -14.4, turn = 20, tilt = { 90, 0, 0 } }, { prop = "tape", x = -1.8, y = 0.4, z = -10 },
	},
	rest = { { kind = "resident", look = "resident_farmer", x = -9.4, z = 1.6, face = "n" }, { kind = "fresh", look = "fresh_fisher", x = 5.4, z = 1, face = "n" }, { kind = "resident", look = "resident_logger", x = 13, z = -11, face = "s" } },
	words = {
		sign("TAKE ONE BAG", -15.6, 5.3, 17.56, "s", 2.6, 1.3, INK, PAPER), chalk("TAKE IT ALL", -15.5, 3.7, 17.58, "s", 2.7, 1.1, -6), chalk("WALT IS IN THE COLD ROOM\nLEAVE HIM BE", 12, 8.5, -5.66, "s", 6, 1.2),
	},
}

return pruitt
