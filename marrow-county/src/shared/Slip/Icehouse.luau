--!strict
-- Nets on one side, ice on the other. For a while they had another use for the ice.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local SLAB, SERIF = Draw.SLAB, Draw.SERIF
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local icehouse: Plan.Blueprint = {
	name = "icehouse", title = "THE ICE HOUSE", x = 0, z = 0, turn = 0, base = 0.6, height = 8.4,
	siding = { 0.50, 0.53, 0.52 }, sidingMaterial = "CorrodedMetal", trim = { 0.33, 0.36, 0.36 }, roof = { 0.35, 0.33, 0.32 }, roofPitch = 21, roofMaterial = "CorrodedMetal",
	rooms = {
		{ name = "net store", x0 = -11, z0 = -8, x1 = -3, z1 = 8, floor = "Concrete", floorColor = SLAB, wall = { 0.34, 0.30, 0.24 }, wallMaterial = "WoodPlanks" },
		{ name = "ice room", x0 = -3, z0 = -8, x1 = 11, z1 = 8, floor = "Concrete", floorColor = { 0.40, 0.43, 0.44 }, wall = { 0.52, 0.56, 0.57 }, wallMaterial = "Metal", ceiling = { 0.45, 0.48, 0.49 }, ring = 1.5 },
	},
	gaps = {
		{ x = -7, z = 8, kind = "door", w = 4, colour = { 0.27, 0.33, 0.34 }, open = 0.6 },
		{ x = -3, z = 3, kind = "door", w = 4, colour = { 0.50, 0.53, 0.53 } },
		{ x = -7, z = -8, kind = "door", w = 3.4, colour = { 0.27, 0.33, 0.34 } },
		{ x = -11, z = -2, kind = "window", w = 3, sill = 3.8 },
	},
	dress = {
		P("net1", -8.6, 0, -4.4, "s", 30, 0.66), W("creel", -10, 2, "w"), P("creel", -9.6, 2.1, 2.1, "e", 16, 0.9), W("handtruck", -4, -2.2, "e"), P("floats", -10.3, 4, 6.6, "e", 0, 0.9), W("barrel2", -4, 6.8, "e"), W("crate", -4, -5.6, "e"),
		W("ice", 9, 1, "e", { scale = 0.92, pool = "" }), W("ice", 8.4, 7, "s", { scale = 0.8, pool = "" }), F("cot", -1.2, -5, "s", 0, 0.88, ""), F("cot", 2.2, -5, "s", 3, 0.88, ""), F("cot", 5.6, -5, "s", -2, 0.88, ""), F("cot", 9, -5, "s", 0, 0.88, ""), F("cot", 2.8, 5, "s", 6, 0.88, ""), P("bucket", 5.4, 0, 6.6), P("lantern", 7.4, 0, -1.8, "s", 40, 1.1),
	},
	items = {
		{ prop = "rags", x = 2.2, y = 2.3, z = -4.4 }, { prop = "rags", x = 9, y = 2.3, z = -5.6 }, { prop = "medbox", x = 2.8, y = 2.3, z = 4.4 }, { prop = "axe", x = -3.7, y = 1.1, z = -0.4, turn = 90, tilt = { 12, 0, 0 } }, { prop = "jug", x = -4, y = 1.7, z = -5.2, use = "vinegar" }, { prop = "nails", x = -4, y = 3.4, z = 6.8, count = 8 },
	},
	rest = { { kind = "crusted", look = "crusted_pumps", x = 5.4, z = 1.2, face = "e" } },
	words = {
		sign("ICE", -2.6, 6.4, 8.46, "s", 3, 1.5, { 0.62, 0.68, 0.70 }, { 0.12, 0.17, 0.20 }, SERIF), chalk("WE PUT THEM\nIN THE COLD", -3.34, 5.4, -1.4, "w", 3.2, 1.6), chalk("it doesnt help", -3.34, 4, -1.2, "w", 2.6, 0.7, -5), chalk("1  2  3  4  5", 4, 6.2, -7.66, "s", 9, 0.9),
	},
}

return icehouse
