--!strict
-- What you've got better at, by doing it. Six trades. Each one creeps up on its own, a rank at a time, and twice on the way
-- you settle on a habit: one of three, and you don't get the other two. Only the sums are here, so that the server and
-- whoever's learning always agree; somebody who's learnt nothing gets exactly 1, or 0, out of every one of them.
export type Habit = { id: string, label: string, says: string, gives: { [string]: number } }
export type Trade = { id: string, label: string, how: string, says: string, shows: string, each: { [string]: number }, habits: { { Habit } } }
export type Was = { id: string, label: string, says: string, starts: { [string]: number } }
export type Known = { xp: { [string]: number }, habits: { [string]: string }, was: string? }
export type Sum = { [string]: number }

local Skills = {}
Skills.TOP = 10
Skills.AT = { 3, 7 } -- the ranks you settle on a habit at
Skills.STEP = 40 -- what the first rank takes; each one after takes that much more than the last

-- Everything there is to be better at. "x" is multiplied (and starts at 1); "+" is added (and starts at 0)
Skills.KINDS = {
	hurt = "x", swing = "x", heavy = "x", wear = "x", early = "+", boot = "x", tough = "x",
	step = "+", low = "x", search = "x", seen = "x", lungs = "x", neck = "x",
	secs = "x", keep = "+", boards = "x", hammer = "x", mend = "x", slots = "+",
	yield = "+", draw = "x", skin = "+", arrows = "+", fell = "x", dogs = "x",
	heal = "x", spare = "+", belly = "x", set = "x", lift = "x", bleed = "x",
	run = "x", wind = "x", climb = "x", cold = "x", load = "x", ankle = "x",
} :: { [string]: string }

local function habit(id: string, label: string, says: string, gives: { [string]: number }): Habit
	return { id = id, label = label, says = says, gives = gives }
end

Skills.all = {
	{
		id = "fight", label = "FIGHTING", how = "Hit things. The bigger they are, the more there is to learn.", says = "You hit harder.", shows = "%d%% harder",
		each = { hurt = 0.015 },
		habits = {
			{
				habit("shoulder", "FROM THE SHOULDER", "Heavy swings take a quarter less out of you.", { heavy = -0.25 }),
				habit("eye", "GOOD EYE", "A bit longer to knock a blow aside.", { early = 0.08 }),
				habit("boot", "THE BOOT", "Half as much again when you put the boot in.", { boot = 0.5 }),
			},
			{
				habit("oak", "HARD TO DROP", "Once you're badly hurt, blows take a fifth less.", { tough = -0.2 }),
				habit("edge", "KEEPS AN EDGE", "What you swing lasts half as long again.", { wear = -0.33 }),
				habit("tireless", "DOESN'T TIRE", "Every swing takes a fifth less out of you.", { swing = -0.2 }),
			},
		},
	},
	{
		id = "quiet", label = "QUIET", how = "Get by them without being noticed. End one from behind.", says = "Your steps are quieter.", shows = "heard %d%% less far",
		each = { step = -0.2 },
		habits = {
			{
				habit("feet", "SOFT FEET", "Quieter again, however you're going.", { step = -1.5 }),
				habit("low", "KEEPS LOW", "A fifth faster when you're crouched.", { low = 0.2 }),
				habit("fingers", "LIGHT FINGERS", "You search in half the time.", { search = -0.5 }),
			},
			{
				habit("shade", "HARD TO SPOT", "It takes them longer to be sure it's you.", { seen = -0.18 }),
				habit("lungs", "GOOD LUNGS", "Hold your breath half as long again.", { lungs = 0.5 }),
				habit("neck", "CLOSE WORK", "Ending one from behind is a third quicker.", { neck = -0.33 }),
			},
		},
	},
	{
		id = "hands", label = "MAKING", how = "Make things, mend things, board things up.", says = "You make things faster.", shows = "%d%% faster",
		each = { secs = -0.03 },
		habits = {
			{
				habit("saver", "WASTES NOTHING", "One time in four, one of the parts isn't used.", { keep = 0.25 }),
				habit("joiner", "JOINER", "Boards you put up hold a third more.", { boards = 0.34 }),
				habit("quick", "QUICK HANDS", "A quarter faster again.", { secs = -0.25 }),
			},
			{
				habit("tailor", "GOOD AS NEW", "Mending puts back half as much again.", { mend = 0.5 }),
				habit("pockets", "DEEP POCKETS", "Three more places in your pack.", { slots = 3 }),
				habit("muffle", "MUFFLED HAMMER", "Boards go up with far less noise.", { hammer = -0.6 }),
			},
		},
	},
	{
		id = "woods", label = "WOODCRAFT", how = "Fell trees, dig ore, strip ferns, hunt.", says = "Sometimes there's one more than you'd think.", shows = "%d times in 100",
		each = { yield = 0.03 },
		habits = {
			{
				habit("forager", "FORAGER", "One more, a good deal more often.", { yield = 0.25 }),
				habit("steady", "STEADY DRAW", "A bow comes back a quarter faster.", { draw = -0.25 }),
				habit("skinner", "SKINNER", "One more cut of meat off anything.", { skin = 1 }),
			},
			{
				habit("fletcher", "FLETCHER", "Far more of your arrows can be used again.", { arrows = 0.3 }),
				habit("feller", "FELLER", "A tree comes down in a third fewer strokes.", { fell = 0.5 }),
				habit("whistle", "GOOD WITH DOGS", "Your dog takes a quarter less from everything.", { dogs = -0.25 }),
			},
		},
	},
	{
		id = "care", label = "DOCTORING", how = "Bandage, strap and feed yourself. Get your friends up.", says = "What you patch up heals better.", shows = "%d%% better",
		each = { heal = 0.03 },
		habits = {
			{
				habit("thrifty", "THRIFTY", "One time in four, the bandage does twice.", { spare = 0.25 }),
				habit("stomach", "SMALL STOMACH", "Food and water last a quarter longer.", { belly = -0.2 }),
				habit("clot", "THICK BLOOD", "You bleed a third slower.", { bleed = -0.33 }),
			},
			{
				habit("notyet", "NOT YET", "The Set takes a third longer to get on.", { set = -0.25 }),
				habit("up", "ON YOUR FEET", "You get your friends up in half the time.", { lift = -0.5 }),
				habit("healer", "GOOD NURSE", "A quarter better again.", { heal = 0.25 }),
			},
		},
	},
	{
		id = "legs", label = "LEGS", how = "Run, climb, swim, and cover ground.", says = "Running takes less out of you.", shows = "%d%% less",
		each = { run = -0.02 },
		habits = {
			{
				habit("wind", "SECOND WIND", "You get your breath back a third faster.", { wind = 0.33 }),
				habit("goat", "GOAT", "Up and over things in three quarters of the time.", { climb = -0.25 }),
				habit("mule", "MULE", "Heavy clothes weigh half as much.", { load = -0.5 }),
			},
			{
				habit("postman", "ALL DAY LONG", "Running takes a fifth less out of you again.", { run = -0.2 }),
				habit("winter", "WINTER BLOOD", "The cold gets into you a third slower.", { cold = -0.33 }),
				habit("ankles", "SURE FEET", "A bad landing does half as much to your ankle.", { ankle = -0.5 }),
			},
		},
	},
} :: { Trade }

Skills.by = {} :: { [string]: Trade }
for _, t in Skills.all do
	Skills.by[t.id] = t
end

-- Who you were, before. It's a start, and that's all it is
Skills.was = {
	{ id = "logger", label = "LOGGER", says = "Tamarack Lumber, nineteen years.", starts = { woods = 2 } },
	{ id = "nurse", label = "NURSE", says = "Nights, at the county clinic.", starts = { care = 2 } },
	{ id = "mechanic", label = "MECHANIC", says = "Dunmore's Garage. You kept the tow truck going.", starts = { hands = 2 } },
	{ id = "trapper", label = "TRAPPER", says = "Marten and beaver, up past the lake.", starts = { quiet = 2 } },
	{ id = "post", label = "POST CARRIER", says = "Forty miles a day, and every dog in the county.", starts = { legs = 2 } },
	{ id = "bouncer", label = "BOUNCER", says = "Saturday nights at the Bunkhouse.", starts = { fight = 2 } },
} :: { Was }

-- What it takes to have got to that rank, from nothing
function Skills.need(rank: number): number
	return Skills.STEP * rank * (rank + 1) / 2
end

function Skills.rank(xp: number): number
	local r = math.floor((math.sqrt(1 + 8 * math.max(0, xp) / Skills.STEP) - 1) / 2 + 1e-6)
	return math.clamp(r, 0, Skills.TOP)
end

-- How far it is from this rank to the next: 0 to 1
function Skills.along(xp: number): number
	local r = Skills.rank(xp)
	if r >= Skills.TOP then
		return 1
	end
	local from, to = Skills.need(r), Skills.need(r + 1)
	return math.clamp((xp - from) / (to - from), 0, 1)
end

function Skills.none(): Known
	return { xp = {}, habits = {}, was = nil }
end

-- What the ranks alone have come to, in words
function Skills.shows(t: Trade, rank: number): string
	local _, x = next(t.each)
	x = (x or 0) * rank
	if t.id == "quiet" then
		x = 1 - 10 ^ (x / 20) -- (it's in decibels, and nobody thinks in those)
	end
	return string.format(t.shows, math.floor(math.abs(x) * 100 + 0.5))
end

-- the key a choice is kept under: "fight1"
function Skills.slot(trade: string, tier: number): string
	return trade .. tier
end

function Skills.find(trade: string, tier: number, id: string): Habit?
	local t = Skills.by[trade]
	for _, h in if t then t.habits[tier] or {} else {} do
		if h.id == id then
			return h
		end
	end
	return nil
end

-- Can they settle on that now? Only once they're good enough, and only the once
function Skills.may(k: Known, trade: string, tier: number): boolean
	local at = Skills.AT[tier]
	return at ~= nil and Skills.by[trade] ~= nil and Skills.rank(k.xp[trade] or 0) >= at and k.habits[Skills.slot(trade, tier)] == nil
end

-- how many there are to settle on
function Skills.waiting(k: Known): number
	local n = 0
	for _, t in Skills.all do
		for tier = 1, #Skills.AT do
			n += if Skills.may(k, t.id, tier) then 1 else 0
		end
	end
	return n
end

local BARE: Sum = {}
for name, kind in Skills.KINDS do
	BARE[name] = if kind == "x" then 1 else 0
end

-- Everything it comes to
function Skills.sum(k: Known?): Sum
	local s = table.clone(BARE)
	if not k then
		return s
	end
	for _, t in Skills.all do
		local r = Skills.rank(k.xp[t.id] or 0)
		for name, x in t.each do
			s[name] += x * r
		end
		for tier = 1, #Skills.AT do
			local h = Skills.find(t.id, tier, k.habits[Skills.slot(t.id, tier)] or "")
			for name, x in if h then h.gives else {} do
				s[name] += x
			end
		end
	end
	return s
end

-- For the shelf at home, and back again: nothing it doesn't know, and nothing silly
function Skills.keep(k: Known): any
	local xp = {}
	for name, x in k.xp do
		xp[name] = math.floor(x * 10 + 0.5) / 10
	end
	return { xp = xp, habits = table.clone(k.habits), was = k.was }
end

function Skills.kept(x: any): Known
	local k = Skills.none()
	if type(x) ~= "table" then
		return k
	end
	for _, t in Skills.all do
		local n = type(x.xp) == "table" and x.xp[t.id]
		if type(n) == "number" and n == n and n > 0 then
			k.xp[t.id] = math.min(n, Skills.need(Skills.TOP))
		end
		for tier, at in Skills.AT do
			local slot = Skills.slot(t.id, tier)
			local id = type(x.habits) == "table" and x.habits[slot]
			if type(id) == "string" and Skills.find(t.id, tier, id) and Skills.rank(k.xp[t.id] or 0) >= at then
				k.habits[slot] = id
			end
		end
	end
	for _, w in Skills.was do
		if x.was == w.id then
			k.was = w.id
		end
	end
	return k
end

return Skills
