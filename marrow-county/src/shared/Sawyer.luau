--!strict
-- The Sawyer: a class for play testers, and the first thing there is on Paths. He ran the head saw at Tamarack Lumber. The mill
-- shut; the saw didn't. He's nothing in his hands. He points, and whatever's in front of him comes apart along the grain.
--
-- Everything that's true of it is here, for the server and whoever's doing it to go by: what each cut takes out of them, how
-- hot it gets him, and what there is to learn. The saw's as good as its teeth and no better: run it red and it seizes. (That's
-- what stops him, and nothing else is: with a cooler saw than this nobody fully learnt ever died on a seventh night.)
local Sawyer = {
	RIP = { -- a long thin one, wherever he's looking
		damage = 20, reach = 40, long = 55, every = 0.36, heat = 0.1, loud = 68, knock = 9, thick = 0.25,
	},
	CROSS = { -- and a wide one, close to. share: and that much of whatever's left in them
		damage = 32, share = 0.18, reach = 11, wide = 0.45, most = 3, hold = 0.3, every = 0.72, heat = 0.28, loud = 74, knock = 22, carry = 0.55, cap = 60,
	},
	-- where it lands
	HEAD = { head = 2, chest = 1, belly = 0.95, armL = 0.6, armR = 0.6, legL = 0.7, legR = 0.7 } :: { [string]: number },
	FLOORED = 1.6, -- it can't ride it with the ground behind it
	UNAWARE = 1.6, -- or it never knew
	PLATE = 0.5, -- what's left of a cut that had to go through what's grown over them
	THROUGH = 0.5, -- and how much it minds that there's a lot of stone in some of them (an ordinary edge minds it altogether: 1)
	BIG = { doorman = true, wendigo = true } :: { [string]: boolean }, -- nothing takes more than so much out of these at once

	-- what he leaves in them: that many, for that long, and the next Crosscut has them down
	MORE = { crusted = 1, stander = 1, bellwether = 2, doorman = 3, wendigo = 3 } :: { [string]: number }, -- (some of them want more)
	KERFS = 3, KEEP = 14, FELL = 26, UNDER = 14, ACROSS = 6.5,

	-- how hot it is, from 0 to 1. It starts to cool that long after the last one, and that much of it goes every second
	REST = 0.7, COOL = 0.13, SEIZED = 4, AFTER = 0.3,

	BURN = { -- a bar of steel, white hot
		wind = 1.5, slow = 0.25, far = 95, speed = 190, heat = 0.4, wait = 45, banked = 30,
		wide = 12, wider = 16, damage = 95, edge = 26, yours = 46, catch = 32, lit = 1.4, kerf = 1.3, loud = 104, most = 130,
	},
	WORTH = { fresh = 8, resident = 9, searcher = 10, dowser = 11, climber = 11, repeater = 11, lodger = 12, wrack = 9, stander = 20, crusted = 20, bellwether = 30, doorman = 60, wendigo = 80 } :: { [string]: number },
}

Sawyer.path = {
	id = "sawyer", label = "THE SAWYER", says = "He ran the head saw at Tamarack Lumber. The mill shut. The saw didn't.",
	root = "saw", step = 18, more = 3, -- what the first point takes, and how much more each one after
	branches = {
		{ id = "blade", label = "BLADE", color = Color3.fromRGB(226, 214, 186) }, { id = "fire", label = "FIRE", color = Color3.fromRGB(232, 128, 62) },
		{ id = "mill", label = "MILL", color = Color3.fromRGB(138, 158, 150) }, { id = "crew", label = "CREW", color = Color3.fromRGB(132, 138, 172) },
	},
	-- What he can do besides cut. heat: what it puts on him; wait: how long before he can again
	moves = {
		{ id = "burn", label = "SLASH BURN", short = "BURN", says = "Hold still, and throw it.", heat = Sawyer.BURN.heat, wait = Sawyer.BURN.wait },
		{ id = "shift", label = "NIGHT SHIFT", short = "SHIFT", says = "", heat = 0, wait = 240, soon = true },
		{ id = "crew", label = "NIGHT CREW", short = "CREW", says = "", heat = 0, wait = 40, soon = true },
	},
	-- x: across, a box at a time; y: down. needs: all of those first. any: one of those. either: this, or that one, and never both
	nodes = {
		{ id = "saw", branch = "blade", label = "THE HEAD SAW", x = 0, y = 0, cost = 0, most = 1, says = "RIP: tap. A long thin cut, wherever you're looking.  CROSSCUT: hold. A wide one, close to." },

		{ id = "teeth", branch = "blade", label = "FILED TEETH", x = -1.5, y = 1, cost = 1, most = 3, needs = { "saw" }, says = "Every cut bites a tenth deeper.", gives = { hurt = 0.1 } },
		{ id = "oil", branch = "blade", label = "GOOD OIL", x = -0.5, y = 1, cost = 1, most = 3, needs = { "saw" }, says = "Every cut heats the saw a tenth less.", gives = { heat = -0.1 } },
		{ id = "bar", branch = "blade", label = "LONG BAR", x = -2, y = 2, cost = 1, most = 1, needs = { "teeth" }, says = "Rip reaches 55 feet. It was 40.", gives = { long = 1 } },
		{ id = "through", branch = "blade", label = "RUNS ON", x = -2, y = 3, cost = 2, most = 1, needs = { "bar" }, says = "Rip goes on through, into one more behind.", gives = { through = 1 } },
		{ id = "wide", branch = "blade", label = "WIDE KERF", x = -1, y = 2, cost = 2, most = 1, needs = { "oil" }, either = "thin", says = "Two kerfs will fell them, instead of three.", gives = { kerfs = -1 } },
		{ id = "thin", branch = "blade", label = "THIN KERF", x = -0, y = 2, cost = 2, most = 1, needs = { "oil" }, either = "wide", says = "Rip's a quarter quicker, and lighter on the saw.", gives = { quick = -0.25, light = -0.2 } },
		{ id = "kick", branch = "blade", label = "KICKBACK", x = -0.5, y = 3, cost = 2, most = 1, any = { "wide", "thin" }, says = "Catch a blow just as it comes, and it's a Crosscut they get for it.", gives = { kick = 1 } },

		{ id = "burn", branch = "fire", label = "SLASH BURN", x = 1, y = 1, cost = 2, most = 1, needs = { "saw" }, move = "burn", says = "Draw out a bar of white-hot steel, and throw it. Everything near with a kerf in it catches." },
		{ id = "dry", branch = "fire", label = "DRY TIMBER", x = 1, y = 2, cost = 1, most = 2, needs = { "burn" }, says = "What catches burns a third longer.", gives = { dry = 0.34 } },
		{ id = "pitch", branch = "fire", label = "PITCH", x = 2, y = 2, cost = 2, most = 1, needs = { "burn" }, says = "It bursts a third wider.", gives = { pitch = 1 } },
		{ id = "banked", branch = "fire", label = "BANKED COALS", x = 1, y = 3, cost = 2, most = 1, any = { "dry", "pitch" }, either = "line", says = "Ready again in 30 seconds. It was 45.", gives = { banked = 1 } },
		{ id = "line", branch = "fire", label = "FIRE LINE", x = 2, y = 3, cost = 2, most = 1, any = { "dry", "pitch" }, either = "banked", says = "The ground goes on burning, in a line across where it lands.", gives = { line = 1 } },

		{ id = "shift", branch = "mill", label = "NIGHT SHIFT", x = 3.25, y = 1, cost = 3, most = 1, needs = { "saw" }, move = "shift", soon = true, says = "The whistle blows, and it's the mill floor you're standing on." },
		{ id = "third", branch = "mill", label = "THIRD BLADE", x = 3.25, y = 2, cost = 2, most = 1, needs = { "shift" }, soon = true, says = "Three of them running, instead of two." },
		{ id = "over", branch = "mill", label = "OVERTIME", x = 4.25, y = 2, cost = 1, most = 2, needs = { "shift" }, soon = true, says = "The shift's three seconds longer." },
		{ id = "clock", branch = "mill", label = "CLOCKED IN", x = 3.75, y = 3, cost = 2, most = 1, needs = { "third" }, soon = true, says = "They're slow on that floor." },

		{ id = "punk", branch = "crew", label = "WHISTLE PUNK", x = 5.5, y = 1, cost = 1, most = 1, needs = { "saw" }, move = "crew", soon = true, says = "He runs off blowing his whistle, and they go after him." },
		{ id = "choker", branch = "crew", label = "CHOKERMAN", x = 5.5, y = 2, cost = 2, most = 1, needs = { "punk" }, soon = true, says = "A cable round one of them, and it stays where it is." },
		{ id = "faller", branch = "crew", label = "FALLER", x = 6.5, y = 2, cost = 2, most = 1, needs = { "punk" }, soon = true, says = "An axe, and three good swings in him." },
		{ id = "donkey", branch = "crew", label = "THE DONKEY", x = 6, y = 3, cost = 3, most = 1, needs = { "choker", "faller" }, soon = true, says = "An old steam winch. Everything near ends up in one heap." },
	},
	-- everything those can add to, and where each starts
	starts = { hurt = 1, heat = 1, long = 0, through = 0, kerfs = 0, quick = 1, light = 1, kick = 0, dry = 1, pitch = 0, banked = 0, line = 0 } :: { [string]: number },
}

export type Sum = { [string]: number }

-- The saw, a moment later. at: how hot; since: how long since it last went into anything
function Sawyer.cool(hot: number, since: number, dt: number): number
	return if since < Sawyer.REST then hot else math.max(0, hot - Sawyer.COOL * dt)
end

function Sawyer.ripHeat(s: Sum): number
	return Sawyer.RIP.heat * s.heat * s.light
end
function Sawyer.crossHeat(s: Sum): number
	return Sawyer.CROSS.heat * s.heat
end
function Sawyer.every(s: Sum): number
	return Sawyer.RIP.every * s.quick
end
function Sawyer.reach(s: Sum): number
	return if s.long > 0 then Sawyer.RIP.long else Sawyer.RIP.reach
end
function Sawyer.kerfs(s: Sum): number
	return Sawyer.KERFS + s.kerfs
end
function Sawyer.need(s: Sum, kind: string): number
	return Sawyer.kerfs(s) + (Sawyer.MORE[kind] or 0)
end
function Sawyer.wait(s: Sum, move: string): number
	for _, m in Sawyer.path.moves do
		if m.id == move then
			return if move == "burn" and s.banked > 0 then Sawyer.BURN.banked else m.wait
		end
	end
	return 1e9
end
function Sawyer.wide(s: Sum): number
	return if s.pitch > 0 then Sawyer.BURN.wider else Sawyer.BURN.wide
end
-- How loud a cut is: a good deal louder with it running hot
function Sawyer.loud(level: number, hot: number): number
	return level + 12 * math.clamp(hot, 0, 1)
end
-- What it does to somebody that far from where it came down
function Sawyer.burst(s: Sum, far: number): number
	local k = math.clamp(1 - far / Sawyer.wide(s), 0, 1)
	return if k <= 0 then 0 else Sawyer.BURN.edge + (Sawyer.BURN.damage - Sawyer.BURN.edge) * k
end

return Sawyer
