--!strict
-- The Marrow Packing Company. Everybody in the Slip worked here, and some of them haven't stopped.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, SLAB, INK, PAPER, SERIF, WHITE = Draw.PINE, Draw.SLAB, Draw.INK, Draw.PAPER, Draw.SERIF, Draw.WHITE
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local WET = { 0.27, 0.275, 0.265 }
local TIN = { 0.40, 0.45, 0.42 }

local cannery: Plan.Blueprint = {
	name = "cannery", title = "THE CANNERY", x = 0, z = 0, turn = 0, base = 0.5, height = 12, beams = 8,
	siding = { 0.42, 0.47, 0.44 }, sidingMaterial = "CorrodedMetal", trim = { 0.34, 0.33, 0.29 }, roof = { 0.37, 0.27, 0.22 }, roofPitch = 17, roofMaterial = "CorrodedMetal",
	rooms = {
		{ name = "clock room", x0 = -6, z0 = 12, x1 = 8, z1 = 22, high = 8.8, floor = "Concrete", floorColor = SLAB, wall = { 0.44, 0.47, 0.41 } },
		{ name = "foreman's office", x0 = 8, z0 = 12, x1 = 20, z1 = 22, high = 8.8, floor = "WoodPlanks", floorColor = PINE, wall = { 0.40, 0.37, 0.29 }, wallMaterial = "WoodPlanks" },
		{ name = "locker room", x0 = 20, z0 = 12, x1 = 32, z1 = 22, high = 8.8, floor = "Concrete", floorColor = SLAB, wall = { 0.44, 0.47, 0.41 } },
		{ name = "cold store", x0 = -20, z0 = 12, x1 = -6, z1 = 22, high = 8.8, floor = "Concrete", floorColor = { 0.40, 0.43, 0.44 }, wall = { 0.50, 0.54, 0.54 }, wallMaterial = "Metal", ceiling = { 0.45, 0.48, 0.49 }, ring = 1.4 },
		{ name = "loading bay", x0 = -32, z0 = 12, x1 = -20, z1 = 22, floor = "Concrete", floorColor = SLAB, wall = TIN, wallMaterial = "CorrodedMetal", open = true },
		{ name = "packing floor", x0 = -20, z0 = -22, x1 = 32, z1 = 12, floor = "Concrete", floorColor = WET, wall = TIN, wallMaterial = "CorrodedMetal", open = true, ring = 2.2 },
		{ name = "boiler room", x0 = -32, z0 = -22, x1 = -20, z1 = 12, floor = "Concrete", floorColor = WET, wall = { 0.33, 0.30, 0.27 }, wallMaterial = "Brick", open = true, ring = 1.6 },
	},
	gaps = {
		{ x = 1, z = 22, kind = "door", w = 4.6, head = 7.6, colour = { 0.23, 0.30, 0.27 }, open = 0.4 },
		{ x = 14, z = 22, kind = "window", w = 4 },
		{ x = 26, z = 22, kind = "window", w = 3.6, sill = 5, head = 7.6 },
		{ x = -26, z = 22, kind = "arch", w = 8, head = 9.2 },
		{ x = 1, z = 12, kind = "arch", w = 5, head = 7.8 },
		{ x = 8, z = 17, kind = "door", w = 3.2, colour = { 0.30, 0.25, 0.18 }, open = 0.5 },
		{ x = 14, z = 12, kind = "window", w = 6, sill = 3, head = 7.4, broken = true },
		{ x = 25.4, z = 12, kind = "door", w = 3.4, colour = { 0.23, 0.30, 0.27 }, open = 0.3 },
		{ x = -13, z = 12, kind = "door", w = 4, colour = { 0.50, 0.53, 0.53 } },
		{ x = -20, z = 17, kind = "door", w = 4, colour = { 0.50, 0.53, 0.53 } },
		{ x = -26, z = 12, kind = "arch", w = 6, head = 8.6 },
		{ x = -20, z = 5, kind = "arch", w = 6, head = 8.8 },
		{ x = -20, z = -16, kind = "door", w = 3.4, colour = { 0.23, 0.30, 0.27 }, open = 1 },
		{ x = -9, z = -22, kind = "window", w = 5.6, sill = 4, head = 9 },
		{ x = 6, z = -22, kind = "window", w = 5.6, sill = 4, head = 9 },
		{ x = 21, z = -22, kind = "window", w = 5.6, sill = 4, head = 9, broken = true },
		{ x = 32, z = 1, kind = "door", w = 4, colour = { 0.23, 0.30, 0.27 }, open = 0.7 },
		{ x = 32, z = -12, kind = "window", w = 5.6, sill = 4, head = 9 },
		{ x = -32, z = 7, kind = "window", w = 4, sill = 5, head = 9 },
	},
	dress = {
		-- where they clocked in
		W("timeclock", -5, 17, "w", { y = 2.7, soft = true }), W("bench", 5.7, 21, "s"), P("trashbag", 6.6, 0, 13.4, "s", 40),
		-- somebody watched them through that window all day
		W("desk", 14, 13, "n", { pool = "desk" }), F("chair3", 14.4, 16.4, "n", 14), W("drawers", 19, 16.6, "e", { pool = "desk" }), W("cabinet", 17.2, 21, "s", { pool = "desk" }), P("walllamp", 18.4, 5.4, 12.4, "s"),
		-- lockers
		W("lockers", 31, 19.2, "e", { pool = "locker" }), W("lockers", 31, 14.4, "e", { pool = "locker" }), W("oilskins", 21, 17, "w", { y = 3, soft = true }), F("bench", 25.6, 17, "n", 90), P("bucket", 21.4, 0, 20.8),
		-- cold
		W("ice", -9.4, 21, "s", { scale = 0.9, pool = "" }), W("metalshelf", -7, 15.6, "e", { pool = "line" }), F("pallet", -14.2, 19.5, "s", 6), { prop = "tins", x = -14.2, y = 0.44, z = 19.5, face = "s", turn = 6, solid = true, scale = 0.92 }, P("fishbox", -18.6, 0, 13.6, "s", 14, 1.4), P("fishbox", -18.6, 1.1, 13.6, "s", -6, 1.4),
		-- out by the road
		F("pallet", -29.8, 16.7, "s", -4), { prop = "tins", x = -29.8, y = 0.44, z = 16.7, face = "s", turn = -4, solid = true, scale = 0.92 }, W("barrel2", -21.6, 21, "s"), W("barrel2", -21.6, 13.4, "e"), F("cart", -29.5, 6.6, "e", 8, 1, "tins"),
		-- the lines
		F("line", 1.4, 4.6, "s"), F("line", 1.4, -4.2, "s"), F("line", 1.4, -13, "s"), F("line", 18.4, -4.2, "s"), F("line", 18.4, -13, "s"), F("pallet", 20, 5.4, "s", 12), { prop = "tins", x = 20, y = 0.44, z = 5.4, face = "s", turn = 12, solid = true, scale = 0.96 }, F("pallet", 25.4, 6.4, "s", -8), F("pallet", 14.6, 5, "s", 3), { prop = "tins", x = 14.6, y = 0.44, z = 5, face = "s", turn = 3, solid = true, scale = 0.96 },
		F("cart", -13.6, -3.4, "n", 8, 1, "line"), W("barrel2", -18.8, -4, "w"), W("barrel2", -18.8, -6.4, "w"), P("fishbox", -14, 0, -19.6, "s", 20, 1.5), P("fishbox", -14, 1.2, -19.6, "s", 4, 1.5), P("fishbox", -11.6, 0, -20, "s", -14, 1.5), W("crate", 30.6, -19.6, "s", { pool = "" }), W("handtruck", 31, 7.6, "e"), P("wetfloor", 25.8, 0, -8.6, "s", 40),
		-- and the pressure
		F("retort", -28.6, -14.6, "s"), F("retort", -28.6, -3.6, "s"), W("gastank", -31, 1.9, "w", { scale = 1.4, pool = "" }), W("toolchest", -21.6, -8, "e", { pool = "tools" }), W("welder", -21.6, -11.4, "e"), W("barrel2", -21.4, -20.6, "e"),
		-- somewhere to make things, and to mend them
		P("benchkit", 12.7, 2.62, 13.05, "s"),
	},
	items = {
		{ prop = "can_old", x = 15.6, y = 2.8, z = 13.6, use = "food" }, { prop = "nails", x = 12.4, y = 2.8, z = 13.6, count = 10 }, { prop = "crowbar", x = -21.4, y = 2.4, z = -8, turn = 60, tilt = { 90, 0, 0 } }, { prop = "bat", x = 30.4, y = 1.6, z = 9.8, tilt = { 10, 0, 0 } },
		{ prop = "medbox", x = 25.6, y = 3.2, z = 17, turn = 80 }, { prop = "jug", x = 16.8, y = 4.1, z = 20.8, use = "vinegar" }, { prop = "rags", x = 3.2, y = 0.2, z = 14 }, { prop = "plank1", x = -23, y = 0.3, z = 14.6, turn = 100, tilt = { 86, 0, 0 }, count = 6, use = "plank" }, { prop = "jug", x = -7.2, y = 4.4, z = 15.4, use = "vinegar" },
		{ prop = "knife", x = 1.8, y = 3.6, z = 4.6, turn = 80, tilt = { 90, 0, 0 } }, { prop = "knife", x = 18, y = 3.6, z = -4.2, turn = 20, tilt = { 90, 0, 0 } }, { prop = "pole", x = 31.3, y = 3.1, z = -20.6, turn = 45, tilt = { 6, 0, 0 } }, { prop = "wire", x = -31, y = 0.1, z = -20.8 },
		{ prop = "wear_hardhatlamp", x = 25.6, y = 3.4, z = 18.5, turn = -40, use = "hardhatlamp", wear = 0.6 },
	},
	rest = {
		-- the shift
		{ kind = "resident", look = "resident_teacher", x = -2.6, z = 0.7, face = "n" }, { kind = "resident", look = "resident_farmer", x = 4.4, z = 0.5, face = "s" }, { kind = "resident", look = "resident_logger", x = 0.8, z = -8.4, face = "n" }, { kind = "resident", look = "resident_teacher", x = 20.2, z = -8.7, face = "s" }, { kind = "resident", look = "resident_farmer", x = 15.6, z = -0.4, face = "s" },
		{ kind = "fresh", look = "fresh_waitress", x = 23.6, z = 14.6, face = "w" },
	},
	words = {
		sign("MARROW PACKING CO.", 1, 9.9, 22.5, "s", 15, 1.9, WHITE, { 0.12, 0.17, 0.15 }, SERIF), sign("CLOCK IN  CLOCK OUT", -5.62, 7.9, 17, "e", 6, 0.8, INK, PAPER), chalk("nobody clocked out", -5.6, 2.1, 17, "e", 5, 0.8, 3), sign("THE LINE DOES NOT STOP", 1, 9.6, 11.66, "n", 12, 1.3, { 0.55, 0.13, 0.10 }, PAPER),
		chalk("WALK ON THE WAVES\nDONT WAKE THE SHIFT", 5.7, 5, 22.5, "s", 4, 1.6, -3), sign("THIS SHIFT HAS WORKED\n 61 \nDAYS WITHOUT AN ACCIDENT", 5.95, 5.6, 12.34, "s", 3.6, 1.9, INK, PAPER), chalk("I pulled it to see if anyone was left\nthey all came in", 8.34, 5.6, 20.6, "e", 2.4, 1.5, 2), sign("HANDS CLEAR", -5, 5.8, -21.66, "s", 3.4, 0.9, { 0.55, 0.13, 0.10 }, PAPER),
	},
}

return cannery
