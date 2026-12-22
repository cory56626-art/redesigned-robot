--!strict
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local DARK, SERIF = Draw.DARK, Draw.SERIF
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local orpheum: Plan.Blueprint = {
	name = "orpheum", title = "THE ORPHEUM", x = 0, z = 0, turn = 0, base = 0.55, height = 13, front = 24, upper = 5,
	siding = { 0.40, 0.33, 0.235 }, sidingMaterial = "Brick", trim = { 0.36, 0.27, 0.12 }, roof = { 0.15, 0.15, 0.155 }, roofPitch = 0,
	rooms = {
		{ name = "lobby", x0 = -20, z0 = 12, x1 = 20, z1 = 23, high = 10, floor = "Carpet", floorColor = { 0.23, 0.075, 0.07 }, wall = { 0.34, 0.27, 0.16 }, ceiling = { 0.32, 0.28, 0.20 } },
		{ name = "house", x0 = -20, z0 = -17, x1 = 20, z1 = 12, floor = "Carpet", floorColor = { 0.17, 0.06, 0.058 }, wall = { 0.155, 0.06, 0.055 }, ceiling = { 0.12, 0.10, 0.085 } },
		{ name = "backstage", x0 = -20, z0 = -23, x1 = 20, z1 = -17, floor = "WoodPlanks", floorColor = DARK, wall = { 0.24, 0.15, 0.11 }, wallMaterial = "Brick" },
	},
	gaps = {
		{ x = -2.8, z = 23, kind = "door", w = 3.6, pane = true, colour = { 0.36, 0.27, 0.12 }, open = 0.5 },
		{ x = 2.8, z = 23, kind = "door", w = 3.6, pane = true, colour = { 0.36, 0.27, 0.12 } },
		{ x = -12.4, z = 23, kind = "window", w = 6, sill = 2.6, head = 8 },
		{ x = 12.4, z = 23, kind = "window", w = 6, sill = 2.6, head = 8, broken = true },
		{ x = -14, z = 12, kind = "arch", w = 4.6 },
		{ x = 14, z = 12, kind = "arch", w = 4.6 },
		{ x = -17, z = -17, kind = "door", w = 3.2, colour = { 0.16, 0.13, 0.10 }, open = 0.7 },
		{ x = 11, z = -23, kind = "door", w = 3.6, colour = { 0.21, 0.20, 0.18 } },
		{ x = 20, z = -8, kind = "door", w = 3.6, colour = { 0.16, 0.13, 0.10 } },
	},
	dress = {
		F("counter2", -4.2, 14.6, "s"), F("counter2", 4.2, 14.6, "s"), P("register", 0.4, 3.5, 14.6, "s"), W("bin", 17, 22, "s", { scale = 0.7 }), W("booth", -18, 18, "w"), P("box", 9.4, 0, 20.6, "s", 20), P("trashbag", 18.2, 0, 14, "s", 60),
		F("seats", -8.8, 7.4, "n"), F("seats", 8.8, 7.4, "n"), F("seats", -8.8, 3.2, "n"), F("seats", 8.8, 3.2, "n"), F("seats", -8.8, -1, "n"), F("seats", 8.8, -1, "n"), F("seats", -8.8, -5.2, "n"), F("seats", 8.8, -5.2, "n"),
		W("rack", -6, -21, "n", { pool = "hardware" }), W("rack", -2.6, -21, "n", { pool = "leavings" }), F("crate2", 4, -21.7, "e", 0, 1, "house"), F("ladder", 17.4, -20.6, "w", 90), W("barrel2", 18, -18.4, "e"), P("suitcase", -11, 0, -20.4, "s", 24), W("bookshelf", -13.6, -21, "n"),
	},
	items = {
		{ prop = "reels", x = -4.6, y = 1.9, z = -21.6, use = "vinegar" }, { prop = "reels", x = 3.6, y = 1.3, z = -21.4, turn = 40, use = "vinegar" }, { prop = "can_old", x = -5.8, y = 3.55, z = 14.8, use = "food" }, { prop = "crowbar", x = 5.2, y = 1.36, z = -21.6, turn = 60, tilt = { 90, 0, 0 } }, { prop = "nails", x = 6, y = 3.55, z = 14.4, count = 10 },
	},
	-- a full house, and somebody still showing people to their seats
	rest = {
		{ kind = "dowser", look = "dowser_usher", x = 0.6, z = -13, face = "s" },
		{ kind = "resident", look = "resident_farmer", x = -10.8, z = 1, face = "n" }, { kind = "resident", look = "resident_teacher", x = -6.6, z = 1.1, face = "n" }, { kind = "resident", look = "resident_logger", x = 7, z = 5.2, face = "n" }, { kind = "resident", look = "resident_teacher", x = 11, z = 5.3, face = "n" }, { kind = "resident", look = "resident_farmer", x = 8.8, z = -3.2, face = "n" }, { kind = "resident", look = "resident_logger", x = -9, z = -3.2, face = "n" },
	},
	words = {
		chalk("SHH", 0, 6.4, 11.66 + 0.62, "s", 5, 2.4, -5), sign("NO TALKING\nDURING THE PICTURE", -8.6, 6.4, 12.36, "s", 3.6, 1.5, { 0.60, 0.50, 0.28 }, { 0.14, 0.05, 0.045 }, SERIF),
	},
}

return orpheum
