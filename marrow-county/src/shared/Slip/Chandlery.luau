--!strict
-- Rope, oilskins, paint, and whatever else a boat needs. Somebody's asked people to leave one thing alone.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, INK, PAPER, SERIF = Draw.PINE, Draw.OAK, Draw.INK, Draw.PAPER, Draw.SERIF
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local chandlery: Plan.Blueprint = {
	name = "chandlery", title = "GANNET MARINE SUPPLY", x = 0, z = 0, turn = 0, base = 0.55, height = 9.4, front = 14.6, upper = 0,
	siding = { 0.36, 0.42, 0.44 }, sidingMaterial = "WoodPlanks", trim = { 0.56, 0.54, 0.47 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	sign = { text = "GANNET MARINE SUPPLY", color = { 0.76, 0.73, 0.62 }, back = { 0.11, 0.16, 0.20 }, font = SERIF },
	rooms = {
		{ name = "the shop", x0 = -14, z0 = -1, x1 = 14, z1 = 12, floor = "WoodPlanks", floorColor = OAK, wall = { 0.42, 0.41, 0.34 }, wallMaterial = "WoodPlanks" },
		{ name = "stockroom", x0 = -14, z0 = -12, x1 = 3, z1 = -1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.35, 0.29, 0.21 }, wallMaterial = "WoodPlanks" },
		{ name = "office", x0 = 3, z0 = -12, x1 = 14, z1 = -1, floor = "WoodPlanks", floorColor = OAK, wall = { 0.38, 0.41, 0.41 } },
	},
	gaps = {
		{ x = 0, z = 12, kind = "door", w = 4, colour = { 0.17, 0.25, 0.30 }, pane = true, open = 0.2 },
		{ x = -8, z = 12, kind = "window", w = 6, sill = 2.6, head = 7.8 },
		{ x = 8, z = 12, kind = "window", w = 6, sill = 2.6, head = 7.8, broken = true },
		{ x = -4.6, z = -1, kind = "door", w = 3.4, colour = { 0.30, 0.25, 0.18 }, open = 0.6 },
		{ x = 8.6, z = -1, kind = "door", w = 3.2, colour = { 0.30, 0.25, 0.18 } },
		{ x = -9, z = -12, kind = "door", w = 3.4, colour = { 0.17, 0.25, 0.30 } },
		{ x = 14, z = -6.4, kind = "window", w = 3.4, sill = 3.6 },
		{ x = -14, z = -6, kind = "window", w = 2.4, sill = 5, head = 7.6 },
	},
	dress = {
		F("counter2", -10.1, 2.1, "s", 0, 0.8), P("register", -8.2, 2.8, 2.1, "s", 0, 0.8), F("gondola1", -7.6, 6.9, "s", 0, 1, "hardware"), F("gondola2", 8, 5, "s", 0, 1, "scrap"), W("rack", -0.8, 0, "n", { pool = "hardware" }), W("rack", 2.6, 0, "n", { pool = "" }), W("oilskins", 13, 5, "e", { y = 3.1, soft = true }), P("lifebuoy", 13.4, 5.4, 10.2, "w"), P("coil", 3.4, 0, 9.8, "s", 40), P("coil", -2.6, 0, 9.6, "s", 200, 0.8), F("creel", 12.4, 10, "s", 24), F("crate", 5.6, 0, "s", 3, 1, ""), P("floats", -13, 3.6, 10.6, "e", 0, 0.9), P("anchor", 3.2, 0, 4.6, "s", 74, 0.7),
		W("rack", -3.6, -11, "n", { pool = "hardware" }), W("rack", 0, -11, "n", { pool = "tools" }), W("crate2", 2, -5, "e"), P("net2", -11.4, 0, -5, "s", 30, 0.7), W("barrel2", -5.8, -11, "n"), P("coil", -0.6, 0, -3, "s", 100), W("metalshelf", -10.8, -2, "s"),
		F("desk", 8, -6.6, "s", 4), F("chair3", 7.9, -9.2, "s", -12), W("drawers", 5.4, -11, "n", { pool = "desk" }), W("nightstand", 12.9, -2, "s", { pool = "" }), P("trashbag", 12.8, 0, -10.9, "s"),
	},
	items = {
		{ prop = "hammer", x = -11.6, y = 3, z = 2.2, turn = 70, tilt = { 90, 0, 0 } }, { prop = "nails", x = -7.1, y = 3, z = 2, count = 14 }, { prop = "tape", x = 6.8, y = 2.8, z = -6.2 }, { prop = "rags", x = 9.2, y = 2.8, z = -6.8 }, { prop = "machete", x = 13.2, y = 1.3, z = 0.2, tilt = { 8, 0, 0 } },
		{ prop = "plank2", x = -13.4, y = 0.3, z = -10, turn = 90, tilt = { 82, 0, 0 }, count = 4, use = "plank" }, { prop = "jug", x = 5.6, y = 6.8, z = -10.9, use = "vinegar" },
		-- stood on end, like candles
		{ prop = "flare", x = 4.9, y = 1.7, z = 0.1, turn = 20 }, { prop = "flare", x = 5.7, y = 1.7, z = -0.1, turn = 100 }, { prop = "flare", x = 6.35, y = 1.7, z = 0.2, turn = 200 },
		{ prop = "flaregun", x = 5.35, y = 1.25, z = 0.36, turn = 250, tilt = { 0, 0, 90 }, wear = 0.9, load = 1, late = true },
		{ prop = "wear_rubberboots", x = -12.9, y = 0.94, z = 8.2, turn = 100, use = "rubberboots" },
		-- for the bottom of a boat
		{ prop = "tar", x = 2.3, y = 0.45, z = -7.5, turn = 30 }, { prop = "tar", x = 2.2, y = 0.45, z = -8.5, turn = 200 },
	},
	rest = { { kind = "fresh", look = "fresh_denim", x = 2.8, z = 2.6, face = "n" }, { kind = "resident", look = "resident_teacher", x = -8, z = -7, face = "e" } },
	words = {
		sign("IN DISTRESS SHOW RED\nSOMEONE WILL COME", -9.8, 6.6, -0.64, "s", 5.6, 1.7, { 0.55, 0.13, 0.10 }, PAPER, SERIF), chalk("TAKE WHAT YOU NEED\nLEAVE THE FLARES", 5.6, 6.4, -0.64, "s", 3.4, 1.4, 3), chalk("SOMEONE DID", -9.6, 5.1, -0.62, "s", 3, 0.9, -5), sign("ALL ACCOUNTS\nDUE BY SPRING", 11.4, 5.8, -11.66, "s", 2.4, 1.2, INK, PAPER),
	},
}

return chandlery
