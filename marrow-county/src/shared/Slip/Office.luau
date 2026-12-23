--!strict
-- The harbour office. The room at the back has the best window on the coast, and somebody sat at it a long time.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, INK, PAPER, SERIF, WHITE = Draw.PINE, Draw.OAK, Draw.INK, Draw.PAPER, Draw.SERIF, Draw.WHITE
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local office: Plan.Blueprint = {
	name = "office", title = "THE HARBOUR OFFICE", x = 0, z = 0, turn = 0, base = 1, height = 8.8,
	siding = { 0.54, 0.54, 0.50 }, trim = { 0.20, 0.27, 0.32 }, roof = { 0.17, 0.18, 0.19 }, roofPitch = 34,
	rooms = {
		{ name = "front office", x0 = -10, z0 = 1, x1 = 3, z1 = 9, floor = "WoodPlanks", floorColor = OAK, wall = { 0.42, 0.46, 0.45 } },
		{ name = "store", x0 = 3, z0 = 1, x1 = 10, z1 = 9, floor = "WoodPlanks", floorColor = PINE, wall = { 0.38, 0.39, 0.35 } },
		{ name = "watch room", x0 = -10, z0 = -9, x1 = 10, z1 = 1, floor = "WoodPlanks", floorColor = OAK, wall = { 0.40, 0.44, 0.45 } },
	},
	gaps = {
		{ x = 0.6, z = 9, kind = "door", w = 3.4, colour = { 0.17, 0.25, 0.32 } },
		{ x = -5.6, z = 9, kind = "window", w = 3.4 },
		{ x = -6, z = 1, kind = "door", w = 3.2, colour = { 0.36, 0.38, 0.36 }, open = 0.4 },
		{ x = 3, z = 5, kind = "door", w = 3, colour = { 0.36, 0.38, 0.36 } },
		{ x = -4, z = -9, kind = "window", w = 6.4, sill = 2.9, head = 7.4 },
		{ x = 10, z = 5, kind = "window", w = 2.4, sill = 4.4 },
		{ x = -10, z = 5.9, kind = "window", w = 3, broken = true },
	},
	dress = {
		F("counter2", -5.8, 5, "s", 0, 0.8, "desk"), P("register", -7.8, 2.8, 5, "s", 0, 0.7), W("bench", -7.6, 8, "s"), W("nightstand", 1.8, 2, "n", { pool = "desk" }), P("lifebuoy", 2.4, 4, 7.6, "w"),
		W("rack", 6, 8, "s", { pool = "hardware" }), W("metalshelf", 7.4, 2, "n"), P("coil", 5, 0, 5.4, "s", 40, 0.7), P("box", 8.9, 0, 7.8, "s", 20),
		W("desk", -9, -5.3, "w", { pool = "desk" }), F("chair3", -5.1, -5.4, "w", 24), P("radio", -8.6, 2.6, -7, "e", 10), W("toolchest", 8.4, 0, "s", { pool = "scrap" }), P("lantern", 6.6, 0, 0, "s", 20, 1.2), W("bookshelf", 3.4, 0, "s"),
	},
	items = {
		{ prop = "jug", x = -8.8, y = 3, z = -3.2, use = "water" }, { prop = "can_old", x = -8.2, y = 3, z = -4, use = "food" }, { prop = "can_old", x = -9.4, y = 3, z = -4.4, use = "food" }, { prop = "tape", x = -4.2, y = 3, z = 5.1 }, { prop = "medbox", x = 1.8, y = 2.3, z = 2 }, { prop = "nails", x = 8.4, y = 2.4, z = -0.2, count = 8 }, { prop = "flare", x = -8.4, y = 2.72, z = -5.2, turn = 34, tilt = { 90, 0, 0 } },
	},
	rest = { { kind = "resident", look = "resident_farmer", x = -3, z = -6.4, face = "n" }, { kind = "fresh", look = "fresh_waitress", x = 7, z = 4.8, face = "n" } },
	words = {
		sign("HARBOUR OFFICE", 4.8, 6.2, 9.46, "s", 4, 1.1, WHITE, { 0.10, 0.15, 0.19 }, SERIF), chalk("no answer\nno answer\nno answer\nno answer\nONE ANSWER", -9.66, 6.1, -3.4, "e", 2.6, 2.5, 2), sign("LOG ALL ARRIVALS", -5.8, 5.6, 1.34, "s", 3, 0.8, INK, PAPER),
	},
	hollows = { { x = -10, z = 2.6, face = "e" }, { x = -1.8, z = 1, face = "n", says = "it wasn't on the radio\nit was in here" } },
	berths = { F("bunks", 4.4, -6.75, "w") }, knot = { 10, -9, -1, 1 }, lair = { room = "the watch room", hold = { 3, 5 }, how = "Behind the counter: the door, and the long window on the sea." },
}

return office
