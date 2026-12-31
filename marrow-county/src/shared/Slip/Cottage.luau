--!strict
-- The keeper's cottage, out on Gannet Point: the last house in the county, and the only one that knew what the horn does.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, INK, PAPER, TYPED = Draw.PINE, Draw.OAK, Draw.INK, Draw.PAPER, Draw.TYPED
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local cottage: Plan.Blueprint = {
	name = "cottage", title = "THE KEEPER'S COTTAGE", x = 0, z = 0, turn = 0, base = 1, height = 8.2,
	siding = { 0.62, 0.61, 0.56 }, trim = { 0.42, 0.16, 0.12 }, roof = { 0.20, 0.20, 0.21 }, roofPitch = 40,
	rooms = {
		{ name = "kitchen", x0 = -11, z0 = 0, x1 = 0, z1 = 9, floor = "WoodPlanks", floorColor = OAK, wall = { 0.46, 0.47, 0.38 } },
		{ name = "sitting room", x0 = 0, z0 = 1, x1 = 11, z1 = 9, floor = "WoodPlanks", floorColor = OAK, wall = { 0.38, 0.43, 0.46 } },
		{ name = "store", x0 = -11, z0 = -9, x1 = 0, z1 = 0, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.40, 0.35 } },
		{ name = "bedroom", x0 = 0, z0 = -9, x1 = 11, z1 = 1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.46, 0.43, 0.37 } },
	},
	gaps = {
		{ x = -5, z = 9, kind = "door", w = 3.3, colour = { 0.40, 0.13, 0.10 } },
		{ x = -9, z = 9, kind = "window", w = 2.4 },
		{ x = 4.2, z = 9, kind = "window", w = 3.4 },
		{ x = 0, z = 5, kind = "arch", w = 3.6 },
		{ x = 2.6, z = 1, kind = "door", w = 3, colour = { 0.44, 0.41, 0.33 }, open = 0.2 },
		{ x = -6, z = 0, kind = "door", w = 3, colour = { 0.44, 0.41, 0.33 } },
		{ x = -11, z = -4, kind = "door", w = 3.2, colour = { 0.40, 0.13, 0.10 } },
		{ x = 2.8, z = -9, kind = "window", w = 3.4 },
		{ x = 11, z = 5, kind = "window", w = 3.4, broken = true },
	},
	dress = {
		W("counter", -10, 4, "w"), W("stove", -1.6, 8, "s"), F("roundtable", -7.4, 4.2, "s", 0, 0.62), P("chair", -3.4, 0.7, 5.2, "n", 40, 1, { 88, 0, 0 }),
		F("armchair", 9.1, 3.8, "w", 12), W("bookshelf", 8.6, 8, "s"), W("woodstove", 6, 2, "n"), F("rocker", 4.3, 7.1, "e", -20),
		W("metalshelf", -2.4, -8, "n"), W("crate", -7.4, -8, "n"), W("barrel2", -1.2, -2, "e"), P("coil", -8.6, 0, -1.4, "s", 40, 0.8), P("jerrycan", -4.4, 0, -8.2, "s", 10),
		W("toolchest", 8.8, 0, "s", { pool = "scrap" }), P("lantern", 7, 0, 0.1, "s", 20, 1.2), W("nightstand", 0.9, -4, "w", { pool = "bedside" }),
	},
	items = {
		{ prop = "can_old", x = -9.6, y = 4.2, z = 5.6, use = "food" }, { prop = "jug", x = -9.8, y = 4.4, z = 2.6, use = "water" }, { prop = "can_old", x = -6.8, y = 2.2, z = 4.6, use = "food" }, { prop = "nails", x = -7.6, y = 1.5, z = -8, count = 14 }, { prop = "hammer", x = -8.5, y = 1.5, z = -7.8, turn = 50, tilt = { 90, 0, 0 } }, { prop = "spade", x = -10.3, y = 1.9, z = -1, turn = 90, tilt = { 8, 0, 0 } },
		{ prop = "jerrycan", x = -3.2, y = 0.86, z = -5.4, turn = 80, use = "fuel" },
		{ prop = "medbox", x = 1.2, y = 2.3, z = -4 }, { prop = "plank2", x = -0.9, y = 0.3, z = -4.6, turn = 90, tilt = { 82, 0, 0 }, count = 5, use = "plank" },
		{ prop = "gun38", x = -7.9, y = 2.14, z = 3.6, turn = 205, tilt = { 0, 0, 90 }, wear = 0.55, load = 3, late = true },
	},
	rest = { { kind = "resident", look = "resident_farmer", x = 5.6, z = 4.6, face = "n" }, { kind = "fresh", look = "fresh_nurse", x = -4, z = -4, face = "w" } },
	words = {
		sign("LOG   GANNET POINT LIGHT\n11th  fog. horn 40 min.\n12th  they came down to the water.\nall of them. stood in it to the neck.\n13th  not sounding it again.", 4.4, 5.3, 1.34, "s", 4.6, 2.6, INK, PAPER, TYPED), chalk("KEYS WENT\nWITH ELLIS", -7.2, 5, 9.46, "s", 1.7, 1.2, 3),
	},
	hollows = { { x = -2.4, z = 0, face = "s", says = "KEEP THE WIRELESS ON\nKEEP IT ON" }, { x = -11, z = -7.4, face = "e" }, { x = 0, z = -7.1, face = "e" } },
	berths = { F("bunks", 8.95, -5.25, "n", 0, 0.9) }, knot = { 11, -9, -1, 1 }, lair = { room = "the bedroom", hold = { 5, 8 }, how = "Through the kitchen and the sitting room: its door and its window, with you inside." },
}

return cottage
