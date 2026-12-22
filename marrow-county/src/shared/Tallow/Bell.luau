--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local SLAB, CHALK, HAND, TALL = Draw.SLAB, Draw.CHALK, Draw.HAND, Draw.TALL
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local bell: Plan.Blueprint = {
	name = "bell", title = "THE BELL DINER", x = 0, z = 0, turn = 0, base = 0.55, height = 10, front = 14.6, upper = 0,
	siding = { 0.36, 0.41, 0.375 }, sidingMaterial = "Brick", trim = { 0.52, 0.49, 0.40 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "THE BELL", color = { 0.70, 0.18, 0.12 }, back = { 0.60, 0.565, 0.45 }, font = TALL },
	rooms = {
		{ name = "diner", x0 = -16, z0 = -3, x1 = 16, z1 = 13, floor = "CeramicTiles", floorColor = { 0.34, 0.31, 0.27 }, wall = { 0.38, 0.46, 0.41 } },
		{ name = "kitchen", x0 = -16, z0 = -13, x1 = 6, z1 = -3, floor = "CeramicTiles", floorColor = { 0.32, 0.31, 0.28 }, wall = { 0.47, 0.46, 0.40 } },
		{ name = "larder", x0 = 6, z0 = -13, x1 = 16, z1 = -3, floor = "Concrete", floorColor = SLAB, wall = { 0.38, 0.37, 0.33 } },
	},
	gaps = {
		{ x = 0, z = 13, kind = "door", w = 3.6, pane = true, colour = { 0.50, 0.12, 0.09 }, open = 0.3 },
		{ x = -9, z = 13, kind = "window", w = 7.6, sill = 2.6, head = 8 },
		{ x = 9, z = 13, kind = "window", w = 7.6, sill = 2.6, head = 8 },
		{ x = 16, z = 5, kind = "window", w = 7, sill = 2.6, head = 8, broken = true },
		{ x = -6, z = -3, kind = "door", w = 3.4, colour = { 0.44, 0.42, 0.35 }, open = 0.45 },
		{ x = 6, z = -8, kind = "door", w = 3.2, colour = { 0.44, 0.42, 0.35 } },
		{ x = -12.4, z = -13, kind = "door", w = 3.6, colour = { 0.21, 0.20, 0.18 } },
		{ x = -2, z = -13, kind = "window", w = 3.2, sill = 4 },
	},
	dress = {
		F("counter2", -11.2, 1.4, "s"), F("counter2", -2.8, 1.4, "s"), P("register", 0.4, 3.5, 1.4, "s"), F("barstool", -13.6, 4, "n"), F("barstool", -11, 4, "n", 30), F("barstool", -8.2, 4.2, "n"), F("barstool", -5.4, 4, "n", -20), F("barstool", -2.6, 4, "n"), W("jukebox", 13.6, -1, "n"),
		F("booth", -14.4, 9.6, "e"), F("table2", -11.6, 9.6, "e", 0, 0.76), F("chair", -8.9, 10.6, "w", 8), F("chair", -8.7, 8.4, "w", -30),
		-- a table laid for six
		F("roundtable", 9, 5.4, "s", 0, 1.35), F("chair", 9, 9.6, "n", 4), F("chair", 9, 1.2, "s", -6), F("chair", 12.9, 7.4, "w", 24), F("chair", 12.9, 3.4, "w", -24), F("chair", 5.1, 7.4, "e", -24), F("chair", 5.1, 3.4, "e", 24), P("candles", 9, 4.5, 5.4, "s", 0, 0.8),
		W("fridge", -14.2, -1, "n"), P("trashbag", 14.4, 0, 11.4, "s", 40),
		W("stove", 1.6, -11, "n"), W("stove", -8.4, -11, "n"), W("counter", -14, -6.9, "w"), F("table", -0.6, -7.7, "s", 0, 0.8), W("shelves", 4.6, -5, "e", { pool = "kitchen" }), P("bucket", -14.8, 0, -10.4),
		W("rack", 14, -11, "e", { pool = "larder" }), W("rack", 14, -6.6, "e", { pool = "larder" }), W("crate", 9, -11, "n", { pool = "larder" }), P("box", 8, 0, -4.6, "s", 14), W("metalshelf", 12, -11, "n", { pool = "larder" }),
	},
	items = {
		{ prop = "can_old", x = 10.6, y = 4.52, z = 6.6, use = "food" }, { prop = "can_old", x = 7.6, y = 4.52, z = 4.4, use = "food" }, { prop = "jug", x = -8.8, y = 3.52, z = 1.2, use = "water" }, { prop = "machete", x = -1, y = 2.66, z = -7.5, turn = 50, tilt = { 90, 0, 0 } }, { prop = "rags", x = -12.2, y = 3.52, z = 1.5 },
	},
	rest = { { kind = "resident", look = "resident_farmer", x = 1.8, z = 5.6, face = "e" }, { kind = "fresh", look = "fresh_waitress", x = -5, z = -10.4, face = "n" } },
	words = {
		sign("TODAY\nnothing\nPlease eat quietly", -8.4, 7.4, -2.66, "s", 6, 2.3, CHALK, { 0.07, 0.085, 0.08 }, HAND), sign("EAT", 0, 9.5, 13.62, "s", 3.4, 1.3, { 0.72, 0.18, 0.12 }, { 0.60, 0.565, 0.45 }, TALL), chalk("table for 6\nat 6\nshe said", 13.4, 6, 12.66, "n", 1.6, 1.7, 3),
	},
}

return bell
