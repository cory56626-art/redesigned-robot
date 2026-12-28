--!strict
-- One big room open to the water at one end, and a boat that nobody got finished in time.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local W, F, P, chalk = Draw.wall, Draw.floor, Draw.put, Draw.chalk

local boatshed: Plan.Blueprint = {
	name = "boatshed", title = "THE BOAT SHED", x = 0, z = 0, turn = 0, base = 0.45, height = 10.6, ridge = "z", beams = 6,
	siding = { 0.29, 0.25, 0.21 }, trim = { 0.42, 0.40, 0.34 }, roof = { 0.36, 0.29, 0.25 }, roofPitch = 30, roofMaterial = "CorrodedMetal",
	rooms = {
		{ name = "the shed", x0 = -11, z0 = -15, x1 = 11, z1 = 15, floor = "Concrete", floorColor = { 0.31, 0.30, 0.27 }, wall = { 0.34, 0.29, 0.22 }, wallMaterial = "WoodPlanks", open = true },
	},
	gaps = {
		{ x = 0, z = 15, kind = "arch", w = 13, head = 9.6 },
		{ x = -4.6, z = -15, kind = "door", w = 4, colour = { 0.26, 0.31, 0.30 }, open = 0.7 },
		{ x = 11, z = 2, kind = "door", w = 3.4, colour = { 0.26, 0.31, 0.30 } },
		{ x = -11, z = -6.4, kind = "window", w = 3.4, sill = 4 },
		{ x = -11, z = 6, kind = "window", w = 3.4, sill = 4, broken = true },
		{ x = 11, z = -8, kind = "window", w = 3.4, sill = 4 },
	},
	dress = {
		F("crate", 0.6, -4.4, "s", 0, 1.3, ""), F("crate", 0.6, 3.6, "s", 0, 1.3, ""), { prop = "skiff2", x = 0.6, y = 1.56, z = -0.4, face = "s", solid = true, pool = "" },
		W("table", -9, -9.6, "w"), P("vise", -8.2, 3.2, -6.8, "e"), P("toolbox", -9.2, 3.2, -11.6, "e", 10), F("toolcart", 7.6, -5, "w", 14), W("metalshelf", 7.8, -14, "n"), W("rack", 3.6, -14, "n", { pool = "tools" }), W("barrel2", 10, -11.4, "e"), W("generator", -9.8, 9.6, "w"), P("jerrycan", -9.6, 0, 12.4, "e", 20), W("ladder", 10, 9, "e"), P("tyre", 9.4, 0, 12.8, "w", 30), P("oilcan", -7.6, 3.2, -9.2, "e", 30), P("net1", -8, 0, 2.6, "s", 40, 0.62), P("bucket", 4.6, 0, 1.6), P("coil", 6.6, 0, 6.6, "s", 20, 0.9),
		-- somewhere to make things, and to mend them
		P("benchkit", -9.6, 3.2, -9.1, "e"),
	},
	items = {
		{ prop = "nails", x = -8.6, y = 3.4, z = -9.8, count = 16 }, { prop = "plank2", x = -5.6, y = 0.3, z = -0.6, turn = 84, tilt = { 86, 0, 0 }, count = 6, use = "plank" }, { prop = "plank1", x = 9.9, y = 0.3, z = -3, turn = 90, tilt = { 80, 0, 0 }, count = 4, use = "plank" }, { prop = "sledge", x = 10.2, y = 1.7, z = 5, turn = 90, tilt = { 9, 0, 0 } }, { prop = "wrench", x = 7.4, y = 3.4, z = -5, turn = 40, tilt = { 90, 0, 0 } }, { prop = "boathook", x = -10.2, y = 3.3, z = 0.4, turn = 90, tilt = { 7, 0, 0 } },
		{ prop = "pole", x = -10.5, y = 3.1, z = 3.2, turn = 90, tilt = { 6, 0, 0 } }, { prop = "wire", x = -8.2, y = 3.3, z = -12.9 }, { prop = "weight", x = 8.6, y = 0.12, z = -13, turn = 60 },
		{ prop = "wear_waders", x = -9.8, y = 0.36, z = 5.9, turn = 6, use = "waders", wear = 0.7 },
	},
	rest = { { kind = "resident", look = "resident_logger", x = 4.8, z = -0.6, face = "w" } },
	words = {
		chalk("HELP ME FINISH HER", 5.4, 8.6, -14.66, "s", 6.4, 1.2, -2), chalk("still here\nstill here\nstill here\nstill", 10.66, 5.2, 6.4, "w", 2.2, 2.2, 3),
	},
}

return boatshed
