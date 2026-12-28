--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local LINO, SLAB, WHITE, INK, ROAD, PAPER = Draw.LINO, Draw.SLAB, Draw.WHITE, Draw.INK, Draw.ROAD, Draw.PAPER
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local dunmore: Plan.Blueprint = {
	name = "dunmore", title = "DUNMORE'S GARAGE", x = 0, z = 0, turn = 0, base = 0.4, height = 10, front = 13.4, upper = 0,
	siding = { 0.47, 0.455, 0.40 }, sidingMaterial = "Concrete", trim = { 0.33, 0.09, 0.07 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "DUNMORE GAS & REPAIR", color = WHITE, back = { 0.33, 0.085, 0.065 }, font = ROAD },
	rooms = {
		{ name = "office", x0 = -17, z0 = 0, x1 = -5, z1 = 14, floor = "CeramicTiles", floorColor = LINO, wall = { 0.44, 0.43, 0.36 } },
		{ name = "parts store", x0 = -17, z0 = -14, x1 = -5, z1 = 0, floor = "Concrete", floorColor = SLAB, wall = { 0.37, 0.36, 0.32 } },
		{ name = "workshop", x0 = -5, z0 = -14, x1 = 17, z1 = 14, floor = "Concrete", floorColor = { 0.235, 0.23, 0.22 }, wall = { 0.36, 0.35, 0.31 } },
	},
	gaps = {
		{ x = -8.6, z = 14, kind = "door", w = 3.4, pane = true, colour = { 0.33, 0.09, 0.07 } },
		{ x = -13.4, z = 14, kind = "window", w = 4.6, sill = 2.6, head = 7.6 },
		{ x = 0.4, z = 14, kind = "arch", w = 8, head = 8.6 },
		{ x = -11, z = 0, kind = "door", w = 3.2, colour = { 0.40, 0.38, 0.31 }, open = 0.6 },
		{ x = -5, z = 8, kind = "door", w = 3.2, colour = { 0.40, 0.38, 0.31 } },
		{ x = -5, z = -9, kind = "door", w = 3.2, colour = { 0.40, 0.38, 0.31 } },
		{ x = 13, z = -14, kind = "door", w = 3.6, colour = { 0.24, 0.25, 0.24 } },
		{ x = 17, z = -4, kind = "window", w = 3.6, sill = 4, broken = true },
		{ x = -17, z = -7, kind = "window", w = 3, sill = 4.6 },
	},
	dress = {
		F("counter2", -12, 6.4, "s", 0, 0.8), P("register", -13.6, 2.85, 6.4, "s"), W("drawers", -15.6, 2, "w", { pool = "desk" }), W("rack", -15.6, 11, "w", { pool = "leavings" }), P("tyre", -6.2, 0, 1.6, "s", 0, 1, { 12, 20, 0 }),
		W("rack", -15, -12, "n"), W("rack", -11.8, -12, "n"), W("rack", -8.6, -12, "n", { pool = "tools" }), W("crate2", -15.6, -3, "w"), P("box", -7, 0, -3, "s", 30), P("oilcan", -12, 3.4, -12.6),
		F("sedan1", 11.4, 3.4, "s", 0, 1, ""), W("toolchest", 1, -12, "n"), F("table", 6.6, -12, "s", 0, 0.9), P("vise", 9, 2.9, -11.6, "s"), F("welder", 15.2, -7.8, "w", 14), W("barrel2", -3.8, -5.4, "w"), W("barrel2", -3.8, -3, "w"), P("tyre", 3.4, 0, -4, "s", 0, 1, { 90, 0, 0 }), P("tyre", 3.5, 0.6, -4.1, "s", 0, 1, { 90, 0, 30 }), P("jerrycan", 15.6, 0, 12.6, "s", 40), W("bin", -2.6, -12, "n", { scale = 0.66 }), P("oilcan", 6, 2.9, -12),
		-- somewhere to make things, and to mend them
		P("benchkit", 6.5, 2.88, -12.95, "s", 0, 0.9),
	},
	items = {
		{ prop="weight", use="mechanism", x=7.27, y=3.04, z=-11.15, turn=17, tilt={90,0,0} },
		{ prop = "wrench", x = 5, y = 3.0, z = -11.4, turn = 60, tilt = { 90, 0, 0 } }, { prop = "crowbar", x = 1, y = 2.3, z = -13, turn = 90, tilt = { 90, 0, 0 } }, { prop = "sledge", x = -4.2, y = 1.7, z = 0.8, turn = 90, tilt = { 14, 0, 0 } }, { prop = "tape", x = -10.4, y = 2.86, z = 6.2 }, { prop = "rags", x = 7.6, y = 3.0, z = -12.4 }, { prop = "nails", x = -8.6, y = 3.4, z = -13, count = 8 },
		{ prop = "pipe", x = 16.3, y = 1.45, z = -13.2, turn = -45, tilt = { 10, 0, 0 } }, { prop = "saw", x = 2.6, y = 3.1, z = -12.9, tilt = { 0, 0, 90 } },
		{ prop = "wear_gauntlets", x = -11.8, y = 3.0, z = 6.4, turn = 24, use = "gauntlets", wear = 0.75 },
	},
	rest = { { kind = "resident", look = "resident_logger", x = 7, z = -7.6, face = "n" }, { kind = "fresh", look = "fresh_denim", x = -7.4, z = -7, face = "w" } },
	words = {
		sign("PUMPS DRY", -5.9, 5.4, 14.56, "s", 1.5, 1.3, INK, PAPER), chalk("DONT TOUCH THE HORN", 11.4, 6.6, 14.56, "s", 4.6, 1.2, 3), sign("NO SMOKING", 10, 7, -13.66, "s", 3.4, 0.9, { 0.55, 0.10, 0.07 }, { 0.60, 0.57, 0.47 }, ROAD),
	},
}

return dunmore
