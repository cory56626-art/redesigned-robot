--!strict
-- Where the cannery's people slept, in shifts. The first door you come to.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, SLAB, INK, PAPER = Draw.PINE, Draw.SLAB, Draw.INK, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local bunkhouse: Plan.Blueprint = {
	name = "bunkhouse", title = "THE BUNKHOUSE", x = 0, z = 0, turn = 0, base = 1.1, height = 8.6,
	siding = { 0.31, 0.37, 0.34 }, trim = { 0.55, 0.53, 0.46 }, roof = { 0.33, 0.25, 0.21 }, roofPitch = 27, roofMaterial = "CorrodedMetal",
	rooms = {
		{ name = "common room", x0 = -16, z0 = 1, x1 = 2, z1 = 13, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.42, 0.36 }, wallMaterial = "WoodPlanks" },
		{ name = "washroom", x0 = -16, z0 = -13, x1 = -6, z1 = 1, floor = "Concrete", floorColor = SLAB, wall = { 0.44, 0.48, 0.44 } },
		{ name = "front bunks", x0 = 2, z0 = 1, x1 = 16, z1 = 13, floor = "WoodPlanks", floorColor = PINE, wall = { 0.38, 0.40, 0.42 }, wallMaterial = "WoodPlanks" },
		{ name = "passage", x0 = -6, z0 = -13, x1 = 2, z1 = 1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.42, 0.36 }, wallMaterial = "WoodPlanks" },
		{ name = "back bunks", x0 = 2, z0 = -13, x1 = 16, z1 = 1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.38, 0.40, 0.42 }, wallMaterial = "WoodPlanks" },
	},
	gaps = {
		{ x = -7, z = 13, kind = "door", w = 3.4, colour = { 0.20, 0.27, 0.29 }, open = 0.3 },
		{ x = -12.4, z = 13, kind = "window", w = 3.4 },
		{ x = 9.2, z = 13, kind = "window", w = 3.4 },
		{ x = 2, z = 7, kind = "door", w = 3.2, colour = { 0.36, 0.35, 0.29 }, open = 0.8 },
		{ x = -2, z = 1, kind = "door", w = 3.2, colour = { 0.36, 0.35, 0.29 }, open = 1 },
		{ x = -6, z = -4, kind = "door", w = 3, colour = { 0.36, 0.35, 0.29 } },
		{ x = 2, z = -2.6, kind = "door", w = 3.2, colour = { 0.36, 0.35, 0.29 } },
		{ x = -2, z = -13, kind = "door", w = 3.2, colour = { 0.20, 0.27, 0.29 } },
		{ x = -11, z = -13, kind = "window", w = 2.4, sill = 4.6 },
		{ x = 5.2, z = -13, kind = "window", w = 3.4 },
		{ x = -16, z = 6, kind = "window", w = 3.4, broken = true },
		{ x = 16, z = 11, kind = "window", w = 2.8 },
	},
	dress = {
		W("woodstove", -13.8, 2, "n"), F("table", -9, 7, "s", 4), F("chair", -11.2, 4.6, "s", 10), F("chair", -7.6, 4.4, "s", -14), F("chair", -10.4, 9.8, "n", 6), P("chair", -5, 0.7, 8.8, "e", 30, 1, { 88, 0, 0 }), W("sofa", -14, 10.2, "w"), W("cabinet", -6.6, 2, "n", { pool = "kitchen" }), W("nightstand", 0.6, 12, "s", { pool = "" }), P("boombox", 0.6, 2.1, 12, "n", 0, 0.8),
		W("bath", -12, -12, "n"), W("toilet", -15, -2, "w"), W("toilet", -15, -5.2, "w"), W("shelves", -7, -11.2, "e"), P("bucket", -8.4, 0, -0.4),
		F("bunks", 13.8, 5.3, "n"), F("bunks", 7.4, 3.5, "e"), W("lockers", 4.7, 12, "s", { pool = "locker" }), P("suitcase", 11.4, 0, 11.6, "s", 24),
		W("bench", -5, -9.4, "w"), W("oilskins", 1, -8.7, "e", { y = 2.7, soft = true }), P("trashbag", 0.8, 0, -11.8, "s", 60),
		F("bunks", 13.7, -2.9, "n"), W("toolchest", 8.6, 0, "s", { pool = "scrap" }), P("lantern", 6.8, 0, 0, "s", 20, 1.2),
		-- somewhere to make things, and to mend them
		P("benchkit", -6.55, 3.2, 8.05, "n", 0, 0.85),
	},
	items = {
		{ prop = "can_old", x = -8.2, y = 3.5, z = 7.2, use = "food" }, { prop = "can_old", x = -10.4, y = 3.5, z = 6.4, use = "food" }, { prop = "jug", x = -6.2, y = 4.4, z = 2.1, use = "water" }, { prop = "medbox", x = -7.4, y = 3.9, z = -11 }, { prop = "nails", x = -11.6, y = 3.5, z = 7.6, count = 10 },
		{ prop = "plank1", x = -5.4, y = 0.3, z = -5.4, turn = 90, tilt = { 80, 0, 0 }, count = 4, use = "plank" }, { prop = "tape", x = 8.8, y = 2.3, z = 0 },
		{ prop = "leg", x = -3.2, y = 0.12, z = 10.8, turn = 20, tilt = { 90, 0, 0 } }, { prop = "knife", x = -9.1, y = 3.25, z = 5.7, turn = 50, tilt = { 90, 0, 0 } },
	},
	rest = { { kind = "fresh", look = "fresh_fisher", x = 10.4, z = 8.8, face = "e" }, { kind = "resident", look = "resident_logger", x = -3.6, z = -7, face = "s" }, { kind = "resident", look = "resident_farmer", x = 5.2, z = -8.8, face = "n" } },
	words = {
		chalk("11 HERE\n11 WENT TO WORK", -2.9, 4.9, 13.46, "s", 3.2, 1.7), sign("SHIFTS AT 6 AND 6\nBOOTS OFF  VOICES DOWN", -11, 6.2, 1.34, "s", 4.2, 1.3, INK, PAPER), chalk("the whistle went\nand they got up", 2.34, 5.2, 11, "e", 3, 1.2, -4),
	},
	hollows = { { x = -2.6, z = 13, face = "n", says = "he never went to work\nand he never went home" }, { x = 2, z = -9, face = "e" }, { x = -11.6, z = 1, face = "n", says = "EVERY NIGHT\nWHEN THE STOVE GOES OUT" } },
	knot = { 16, -13, -1, 1 }, lair = { room = "the back bunks", hold = { 7, 10 }, how = "Down the passage and on the right: its door and its window, with you inside." },
}

return bunkhouse
