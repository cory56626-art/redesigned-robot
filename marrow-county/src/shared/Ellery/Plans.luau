--!strict
-- What's still standing at Ellery Landing: the ferry waiting room, the lock-keeper's house up by the gate, and the shed where the
-- ferryman mended his boats. None of them's anybody's to keep yet, but you can board one up for the night. What number a
-- building is depends on where it comes in this, so new ones go on the end.
local Plan = require(script.Parent.Parent.Plan)
local Draw = require(script.Parent.Parent.Draw)
local PINE, OAK, LINO, SLAB, INK, PAPER, WHITE, TYPED, SERIF = Draw.PINE, Draw.OAK, Draw.LINO, Draw.SLAB, Draw.INK, Draw.PAPER, Draw.WHITE, Draw.TYPED, Draw.SERIF
local W, F, P, chalk, sign = Draw.wall, Draw.floor, Draw.put, Draw.chalk, Draw.sign

local GREEN, TAN = { 0.16, 0.24, 0.19 }, { 0.44, 0.41, 0.33 }

-- The clock stopped at ten to six. There's tea in the pot
local waiting: Plan.Blueprint = {
	name = "waiting", title = "THE WAITING ROOM", x = -104, z = -32, turn = 0, base = 1, height = 9.2,
	siding = { 0.50, 0.47, 0.36 }, trim = GREEN, roof = { 0.20, 0.17, 0.15 }, roofPitch = 32,
	rooms = {
		{ name = "waiting room", x0 = -13, z0 = -3, x1 = 4, z1 = 9, floor = "WoodPlanks", floorColor = OAK, wall = { 0.43, 0.45, 0.37 } },
		{ name = "ticket office", x0 = 4, z0 = -1, x1 = 13, z1 = 9, floor = "WoodPlanks", floorColor = PINE, wall = { 0.46, 0.42, 0.33 } },
		{ name = "left luggage", x0 = 4, z0 = -10, x1 = 13, z1 = -1, floor = "WoodPlanks", floorColor = PINE, wall = { 0.37, 0.37, 0.33 } },
		{ name = "back hall", x0 = -3, z0 = -10, x1 = 4, z1 = -3, floor = "WoodPlanks", floorColor = OAK, wall = { 0.40, 0.41, 0.35 } },
		{ name = "washroom", x0 = -13, z0 = -10, x1 = -3, z1 = -3, floor = "Concrete", floorColor = LINO, wall = { 0.50, 0.52, 0.48 } },
	},
	gaps = {
		{ x = -4.4, z = 9, kind = "door", w = 3.6, colour = GREEN },
		{ x = -9.4, z = 9, kind = "window", w = 3.6 },
		{ x = 0.6, z = 9, kind = "window", w = 3.4, broken = true },
		{ x = -13, z = 3, kind = "window", w = 3.4 },
		{ x = 4, z = 4.4, kind = "bars", w = 3, sill = 3.1, head = 6 },
		{ x = 8.6, z = 9, kind = "window", w = 3 },
		{ x = 11, z = -1, kind = "door", w = 3, colour = TAN },
		{ x = 4, z = -7.4, kind = "door", w = 3, colour = TAN, open = 0.5 },
		{ x = 0.6, z = -3, kind = "door", w = 3.2, colour = TAN },
		{ x = -3, z = -6.8, kind = "door", w = 3, colour = TAN, open = 0.3 },
		{ x = 0.6, z = -10, kind = "door", w = 3.2, colour = GREEN },
		{ x = 13, z = -5.4, kind = "window", w = 2.8, sill = 3.4 },
		{ x = -9, z = -10, kind = "window", w = 2.2, sill = 4.2 },
	},
	dress = {
		-- two rows of seats, back to back, and the stove
		F("seats", -7.4, 4.4, "s"), F("seats", -7.4, 2.2, "n"), W("woodstove", -11.4, -2, "n"), W("clock", -3.2, -2, "n"), W("bench", 2.9, 1.2, "e"), P("roundtable", -11.5, 0, 7.2, "s", 0, 0.5),
		W("bookshelf", -7.4, -2, "n", { scale = 0.9 }),
		P("suitcase", -2.2, 0, 4.2, "s", 14), P("wheelchair", 1.2, 0, 7.2, "w", 20, 0.95),
		-- the office: the window, and everything behind it
		F("counter2", 5.5, 4.6, "w", 0, 0.9, "till"), P("register", 5.3, 3.15, 6.6, "w", 0, 0.72), W("desk", 9.4, 0, "n", { pool = "desk", scale = 0.82 }), F("chair3", 9, 3, "n", 20), W("cabinet", 12, 7.4, "e", { pool = "desk" }), W("lockers", 11.6, 4, "e", { pool = "locker", scale = 0.9 }), P("radio", 11.2, 2.2, 0.7, "n", -14, 0.9),
		-- what they'd left till they came back for it
		W("metalshelf", 7, -2, "s", { pool = "luggage" }), W("metalshelf", 12, -8.6, "n", { pool = "luggage" }), W("metalshelf", 7.6, -9, "n", { pool = "luggage" }), P("suitcase", 9.9, 0, -6.2, "s", 24, 1.05), P("suitcase", 10.6, 1.9, -6, "e", 8, 0.92), P("handtruck", 12, 0, -2.6, "w", -20),
		W("rack", -2.2, -5, "w", { pool = "oilskins" }), P("bucket", 3.1, 0, -4.2, "s"), W("barrel", -2, -9.2, "n"),
		W("toilet", -11.8, -4, "w"), W("medcabinet", -6.2, -9, "n", { pool = "drug", scale = 0.62 }), W("bench", -6.8, -4, "s", { scale = 0.8 }),
	},
	items = {
		{ prop = "jug", x = -11.9, y = 1.75, z = 7.1, use = "water" }, { prop = "crackers", x = -11, y = 1.72, z = 7.6, turn = 20 }, { prop = "can_food", x = 5.5, y = 3.3, z = 2.9, use = "food" }, { prop = "flare", x = 7.6, y = 2.3, z = 0.3, turn = 30, tilt = { 90, 0, 0 } }, { prop = "round38", x = 9.9, y = 2.24, z = 0.4, count = 4 },
		{ prop = "medbox", x = -6.8, y = 1.75, z = -4, turn = 12 }, { prop = "crowbar", x = 3.5, y = 1.2, z = -5.6, tilt = { 10, 0, 4 } },
	},
	rest = { { kind = "fresh", look = "fresh_waitress", x = 9, z = 5.8, face = "w" }, { kind = "resident", look = "resident_teacher", x = -10, z = 7, face = "s" } },
	words = {
		sign("ELLERY LANDING", -4.4, 8.3, 9.46, "s", 6.6, 1.3, WHITE, { 0.10, 0.16, 0.13 }, SERIF),
		sign("TICKETS", 3.66, 6.7, 4.4, "w", 2.6, 0.7, WHITE, { 0.10, 0.16, 0.13 }, SERIF),
		sign("BOAT FOR THE COAST\n6 AM TUESDAY\nONE CASE EACH", -0.9, 5.7, -2.64, "s", 2.9, 1.9, INK, PAPER, TYPED),
		chalk("TUES  WEDS  THURS\nshe's coming", -12.66, 6.3, -0.2, "e", 3, 1.4, 2),
		chalk("they said it was\nsafe down there", 8.6, 6.2, -9.66, "s", 3, 1.3, -2),
		sign("LEFT LUGGAGE\nNOT LEFT AFTER FRIDAY", 3.66, 6.5, -5, "w", 2.6, 0.9, INK, PAPER),
	},
	hollows = { { x = -5.4, z = -3, face = "s", says = "WE HEARD A HORN\nDOWN THE RIVER" }, { x = 13, z = -3, face = "w" } },
}

-- He's the one who shut the gate
local lock: Plan.Blueprint = {
	name = "lock", title = "THE LOCK-KEEPER'S HOUSE", x = -104, z = -138, turn = 90, base = 1, height = 8.6,
	siding = { 0.38, 0.40, 0.40 }, trim = { 0.52, 0.49, 0.40 }, roof = { 0.17, 0.18, 0.18 }, roofPitch = 40, sidingMaterial = nil,
	rooms = {
		{ name = "kitchen", x0 = -11, z0 = 0, x1 = 1, z1 = 9, floor = "WoodPlanks", floorColor = OAK, wall = { 0.47, 0.44, 0.35 } },
		{ name = "lock office", x0 = 1, z0 = 0, x1 = 11, z1 = 9, floor = "WoodPlanks", floorColor = PINE, wall = { 0.36, 0.41, 0.41 } },
		{ name = "bedroom", x0 = -11, z0 = -9, x1 = 0, z1 = 0, floor = "WoodPlanks", floorColor = PINE, wall = { 0.43, 0.39, 0.37 } },
		{ name = "workroom", x0 = 0, z0 = -9, x1 = 11, z1 = 0, floor = "Concrete", floorColor = SLAB, wall = { 0.36, 0.34, 0.29 } },
	},
	gaps = {
		{ x = -2, z = 9, kind = "door", w = 3.4, colour = { 0.22, 0.28, 0.30 } },
		{ x = -7.4, z = 9, kind = "window", w = 3.2 },
		{ x = 6, z = 9, kind = "window", w = 5.4, sill = 2.9, head = 7 },
		{ x = 1, z = 4, kind = "door", w = 3, colour = TAN, open = 0.3 },
		{ x = -6.4, z = 0, kind = "door", w = 3, colour = TAN },
		{ x = 5.4, z = 0, kind = "door", w = 3, colour = TAN },
		{ x = -11, z = -5, kind = "window", w = 3, boards = -2 },
		{ x = 8, z = -9, kind = "door", w = 3.4, colour = { 0.22, 0.28, 0.30 } },
		{ x = 11, z = 4.6, kind = "window", w = 2.8, broken = true },
	},
	dress = {
		W("counter", -10, 3, "w"), W("stove", -10, 7.4, "w"), F("roundtable", -5.6, 4, "s", 0, 0.66), P("chair2", -3.3, 0, 3, "w", 20), P("chair2", -5.2, 0.8, 6.4, "n", 30, 1, { 88, 0, 0 }), W("fridge", -1.1, 1, "n", { pool = "larder" }),
		W("desk", 6.6, 8, "s", { pool = "desk" }), F("chair3", 6.4, 4.7, "s", -14), W("cabinet", 10, 1.4, "e", { pool = "desk" }), W("rack", 2.8, 1, "n", { pool = "hardware" }), P("coil", 2.4, 0, 7.7, "s", 30, 0.7), P("radio", 9, 2.6, 7.6, "s", 20),
		W("bed", -8.6, -7, "n"), W("nightstand", -5.4, -8, "n", { pool = "bedside" }), W("drawers", -1, -2.4, "e", { pool = "house" }), W("dresser", -2.2, -8, "n", { pool = "house" }),
		W("table", 2.4, -6, "w", { scale = 0.8, turn = 0 }), W("toolchest", 9.6, -1, "s", { pool = "tools" }), W("metalshelf", 2.3, -1, "s", { pool = "hardware", scale = 0.9 }), W("barrel2", 4.8, -8, "n"), P("lantern", 10.2, 0, -5, "w", 20, 1.2),
		P("benchkit", 1.3, 2.56, -6.6, "e", 0, 0.86), P("vise", 1.7, 2.56, -3.9, "e", 0, 0.9),
	},
	items = {
		{ prop = "can_old", x = -9.8, y = 3.9, z = 2, use = "food" }, { prop = "can_old", x = -10.1, y = 3.9, z = 3.6, use = "food" }, { prop = "jug", x = -5.8, y = 2.3, z = 4.2, use = "water" },
		{ prop = "lever", x = 6, y = 5.9, z = 0.32, hung = true, wear = 0.7, load = 4 }, { prop = "round762", x = 8.6, y = 2.72, z = 7.4, count = 5 },
		{ prop = "medbox", x = -5.4, y = 2.3, z = -8 }, { prop = "nails", x = 1.9, y = 2.7, z = -5.2, count = 16 }, { prop = "plank2", x = 10.6, y = 0.3, z = -3.6, turn = 90, tilt = { 82, 0, 0 }, count = 4, use = "plank" },
	},
	rest = { { kind = "resident", look = "resident_logger", x = 6.6, z = 3.2, face = "s" } },
	words = {
		sign("ELLERY LOCK\nNO PASSAGE WITHOUT THE KEEPER", 2.1, 6.2, 9.46, "s", 2.4, 1.2, WHITE, { 0.13, 0.17, 0.18 }, SERIF),
		sign("LOG   ELLERY LOCK\n14th  shut the gate. nothing up, nothing down.\n15th  something against it from above.\nlogs, I said.\n17th  logs don't take turns.", 1.34, 5.6, 7, "e", 3, 2.5, INK, PAPER, TYPED),
		chalk("LEAVE IT SHUT", 8, 7.9, -8.66, "s", 3.4, 0.8, 2),
	},
	hollows = { { x = -3.6, z = 0, face = "n", says = "it asked for me\nby the other name" } },
}

-- Where he kept her going: what you'd want for a boat that's taken a knock
local ferry: Plan.Blueprint = {
	name = "ferryshed", title = "THE FERRY SHED", x = -150, z = 46, turn = 0, base = 0.4, height = 8,
	siding = { 0.30, 0.27, 0.22 }, trim = { 0.40, 0.38, 0.32 }, roof = { 0.25, 0.20, 0.17 }, roofPitch = 30,
	rooms = { { name = "ferry shed", x0 = -9, z0 = -7, x1 = 9, z1 = 7, floor = "Concrete", floorColor = { 0.34, 0.33, 0.30 }, wall = { 0.32, 0.27, 0.21 }, wallMaterial = "WoodPlanks", open = true } },
	gaps = {
		{ x = 3, z = -7, kind = "door", w = 4.2, colour = { 0.30, 0.34, 0.30 }, open = 0.4 },
		{ x = -4, z = -7, kind = "window", w = 3, sill = 3.4 },
		{ x = -9, z = 2, kind = "window", w = 2.6, sill = 3.6 },
	},
	dress = {
		F("skiff2", -4.6, 1.4, "s", 8), W("table", 5, 6, "s"), P("benchkit", 3.4, 3.2, 6, "n"), P("vise", 7.2, 3.2, 5.4, "n"), W("metalshelf", 8, 0.6, "e", { pool = "hardware" }), W("toolchest", 8, -4, "e", { pool = "tools" }), W("barrel2", -8, 6, "w"), P("coil", -7.6, 0, -5.6, "s", 20, 0.9), P("oar", -1.2, 3.1, -6.6, "s", 0, 1, { 8, 0, 4 }), W("creel", 0, 6, "s"),
	},
	items = {
		{ prop = "tar", x = 1.9, y = 3.6, z = 5.2 }, { prop = "tar", x = -8, y = 3.4, z = 5.9 }, { prop = "sailcloth", x = 8, y = 3, z = 2.9, turn = 90 }, { prop = "nails", x = 5.4, y = 3.45, z = 5, count = 20 }, { prop = "hammer", x = 5.9, y = 3.28, z = 6.3, turn = 40, tilt = { 90, 0, 0 } },
		{ prop = "plank1", x = 8.5, y = 0.4, z = -1.6, turn = 90, tilt = { 82, 0, 0 }, count = 6, use = "plank" }, { prop = "lampoil", x = 2.6, y = 3.6, z = 4.9 },
	},
	words = { sign("NO SAILING IN FOG", 7, 5.6, -7.46, "n", 2.8, 0.8, WHITE, { 0.12, 0.15, 0.14 }, SERIF), chalk("she leaks\nthey all leak", -8.66, 5.9, -3, "e", 2.6, 1.3, 3) },
}

return { waiting, lock, ferry } :: { Plan.Blueprint }
