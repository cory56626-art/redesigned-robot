--!strict
-- What you've got on, and how much it lets you carry. Six places, one thing on each. Warm, tough or quiet: nothing's all
-- three. This is only the sums, so that the server and whoever's wearing it always agree about them; with nothing on, every
-- one of them comes to nothing.
local Items = require(script.Parent.Items)

export type Place = "head" | "body" | "arms" | "legs" | "feet" | "back" | "belt" | "strap"
export type Piece = {
	name: string, place: Place,
	tough: number, -- 0 to 3: how much of a blow it takes, and whether claws go through it
	warm: number, -- a coat and a hat come to 0.85, which is all anybody needs of a night
	dry: number, -- how much of the rain it keeps off, out of 1
	wade: number, -- how deep the sea can be before it's over the top of them
	loud: number, -- decibels on every step
	weight: number, slow: number, muffle: number,
	lasts: number, -- how much it'll stop before it's in rags
	mend: { name: string, count: number, bench: boolean },
	kick: number?, -- what it does for a boot coming down
	holds: number, -- how many more things you can carry, for its pockets
	tools: number, -- and how many more tools
	lamp: boolean?, -- there's a light on the front of it
	plain: string?, lamped: string?, -- what it is without; and what it'd be with one
}
export type Worn = { name: string, wear: number }
export type On = { [string]: Worn } -- by place
export type Sum = { warm: number, dry: number, wade: number, loud: number, weight: number, slow: number, muffle: number, kick: number, tough: number }

local Outfit = {}
Outfit.HIT = { "head", "body", "arms", "legs", "feet" } :: { Place } -- (where there's any of you to hit)
Outfit.PLACES = { "head", "body", "arms", "legs", "feet", "back", "belt", "strap" } :: { Place }
Outfit.CALLED = { head = "HEAD", body = "CHEST", arms = "HANDS", legs = "LEGS", feet = "FEET", back = "BACK", belt = "BELT", strap = "SHOULDER" } :: { [string]: string }
Outfit.POCKETS = 10 -- how many different things anybody can carry, with nothing on at all; what's in your hands is besides
Outfit.MOST = 25 -- and with everything on that there is

local CLOTH, HIDE = { name = "cloth", count = 1, bench = false }, { name = "hide", count = 1, bench = false }
local TAPE, METAL = { name = "tape", count = 1, bench = false }, { name = "metal", count = 1, bench = true }

Outfit.all = {} :: { [string]: Piece }
local function piece(place: Place, name: string, x: any)
	Outfit.all[name] = {
		name = name, place = place, tough = x.tough or 0, warm = x.warm or 0, dry = x.dry or 0, wade = x.wade or 0, loud = x.loud or 0,
		weight = x.weight or 0, slow = x.slow or 0, muffle = x.muffle or 0, lasts = x.lasts or 80, mend = x.mend or CLOTH, kick = x.kick, holds = x.holds or 0, tools = x.tools or 0,
	}
end
piece("head", "woolhat", { warm = 0.35, dry = 0.05, lasts = 60 })
piece("head", "hardhat", { tough = 2, dry = 0.15, weight = 0.2, lasts = 110, mend = TAPE })
piece("head", "hockeyhelmet", { tough = 3, warm = 0.05, dry = 0.1, weight = 0.45, muffle = 0.24, lasts = 170, mend = TAPE })
piece("body", "workcoat", { tough = 1, warm = 0.5, dry = 0.45, weight = 0.2, lasts = 150, holds = 3 })
piece("body", "oilskin", { warm = 0.2, dry = 1, loud = 2, weight = 0.2, lasts = 120, mend = TAPE, holds = 1 })
piece("body", "hidecoat", { tough = 2, warm = 0.6, dry = 0.5, loud = 1.5, weight = 0.5, lasts = 240, mend = HIDE, holds = 1 })
piece("body", "platevest", { tough = 3, loud = 4, weight = 1.2, slow = 0.03, lasts = 420, mend = METAL })
piece("body", "deputyvest", { tough = 2, warm = 0.1, dry = 0.1, weight = 0.4, lasts = 300, holds = 2 })
piece("arms", "wraps", { tough = 1, warm = 0.1, lasts = 80 })
piece("arms", "gauntlets", { tough = 2, warm = 0.1, weight = 0.2, lasts = 170, mend = HIDE })
piece("arms", "bracers", { tough = 3, loud = 1.5, weight = 0.4, lasts = 280, mend = METAL })
piece("legs", "chaps", { tough = 2, warm = 0.1, dry = 0.05, loud = 1, weight = 0.4, lasts = 180, holds = 2 })
piece("legs", "waders", { warm = 0.1, dry = 0.2, wade = 3.7, loud = 1, weight = 0.5, slow = 0.07, lasts = 90, mend = TAPE })
piece("legs", "hideleggings", { tough = 1, warm = 0.3, dry = 0.1, weight = 0.1, lasts = 130, mend = HIDE })
piece("feet", "rubberboots", { dry = 0.05, wade = 1.9, loud = 0.5, weight = 0.1, lasts = 90, mend = TAPE })
piece("feet", "feltboots", { warm = 0.2, loud = -3, lasts = 70 })
piece("feet", "toecaps", { tough = 2, loud = 2.5, weight = 0.35, lasts = 200, mend = HIDE, kick = 1.35 })
piece("back", "rucksack", { loud = 1, weight = 0.35, lasts = 200, holds = 10, tools = 2 })
piece("belt", "toolbelt", { loud = 0.5, weight = 0.1, lasts = 200, tools = 2, mend = HIDE })
piece("strap", "sling", { weight = 0.05, lasts = 200, mend = { name = "cord", count = 1, bench = false } })

-- Any hat, with a headlamp strapped round it: the same hat in every other way, and a thing of its own, so that whatever looks
-- after hats looks after these
for _, name in { "woolhat", "hardhat", "hockeyhelmet" } do
	local hat = Outfit.all[name]
	hat.lamped = name .. "lamp"
	local x = table.clone(hat)
	x.name, x.lamp, x.plain, x.lamped = name .. "lamp", true, name, nil
	Outfit.all[x.name] = x
end
function Outfit.lamp(on: { [string]: Worn }?): boolean
	local hat = if on then on.head else nil
	local x = if hat then Outfit.all[hat.name] else nil
	return x ~= nil and x.lamp == true
end
Outfit.SHOWS = { torch = 0.5, lamp = 0.65 } -- how much more there is to see of you in the dark with either of them lit

Outfit.TAKES = { [0] = 0, 0.3, 0.5, 0.68 } :: { [number]: number } -- how much of a blow stops there, by how tough it is
Outfit.OPENS = { [0] = 1, 0.5, 0.2, 0 } :: { [number]: number } -- how often what's under it is opened up, out of how often it would be
Outfit.BIG = 0.65 -- and how much of that there's left of it, against something the size of a Doorman
Outfit.GOES = 0.65 -- how much of a blow goes into wearing it out
Outfit.WEARING = 0.3 -- below this it's hanging off you, and it says so
Outfit.MENDS = 0.5 -- how much of it one piece of whatever it's made of puts back
Outfit.CHEST = 10 -- how many the chest at home has room for

-- How many different things somebody dressed like that can carry, the woven pack aside. Pockets hold, torn or not
function Outfit.room(on: On?): number
	local n = Outfit.POCKETS
	for _, w in on or {} do
		local x = Outfit.all[w.name]
		n += if x then x.holds else 0
	end
	return n
end

-- What there is to put a tool in. Four that anybody has. A belt's two more, and a rucksack's two, and those are the fifth to
-- the eighth of them, whichever of the two they're for; and the ninth's across your back, on a sling, for one long thing
Outfit.HANDS = 4
Outfit.SLOTS = 9
Outfit.BACK = 9
function Outfit.open(on: On?, i: number): boolean
	if i < 1 or i > Outfit.SLOTS or i % 1 ~= 0 then
		return false
	elseif i <= Outfit.HANDS then
		return true
	elseif i == Outfit.BACK then
		return on ~= nil and on.strap ~= nil
	end
	local n = Outfit.HANDS
	for _, w in on or {} do
		local x = Outfit.all[w.name]
		n += if x then x.tools else 0
	end
	return i <= n
end

-- Is there enough of it to go across your back?
function Outfit.long(name: string): boolean
	local item = Items.all[name]
	return item ~= nil and item.kind == "tool" and (item.second ~= nil or item.bow == true)
end

function Outfit.fits(on: On?, i: number, name: string): boolean
	return Outfit.open(on, i) and (i ~= Outfit.BACK or Outfit.long(name))
end

-- The first there's room in: what's to hand, then your back if it'll go there, then the rest
local ORDER = { 1, 2, 3, 4, 9, 5, 6, 7, 8 }
Outfit.ORDER = ORDER
function Outfit.free(slots: { any }, on: On?, name: string): number?
	for _, i in ORDER do
		if not slots[i] and Outfit.fits(on, i, name) then
			return i
		end
	end
	return nil
end

-- The same, by the list that's sent to whoever's they are: "" for nothing there; more: which of the fifth to the ninth there are
function Outfit.more(on: On?): { boolean }
	local more = {}
	for i = Outfit.HANDS + 1, Outfit.SLOTS do
		more[i - Outfit.HANDS] = Outfit.open(on, i)
	end
	return more
end
function Outfit.vacant(tools: { any }, more: { boolean }?, name: string): number?
	for _, i in ORDER do
		local t = tools[i]
		if (not t or t.name == "") and (i <= Outfit.HANDS or (more ~= nil and more[i - Outfit.HANDS])) and (i ~= Outfit.BACK or Outfit.long(name)) then
			return i
		end
	end
	return nil
end

-- How many more than four they've got about them. It all has to be carried, and it all knocks together
function Outfit.extra(slots: { any }): number
	local n = 0
	for i = Outfit.HANDS + 1, Outfit.SLOTS do
		local t = slots[i]
		n += if t and t.name ~= "" then 1 else 0
	end
	return n
end

-- and written down against their counts, so that everything that puts something in their pocket knows (Items.limit)
function Outfit.pockets(counts: { [string]: number }, on: On, spare: { Worn }, more: number?)
	Items.rooms[counts] = { n = Outfit.room(on) + (more or 0) - #spare, back = on.back ~= nil }
end

-- How often each part of you is what gets hit, by anything that's on its feet
local FALLS: { { any } } = { { "body", 0.4 }, { "arms", 0.3 }, { "head", 0.15 }, { "legs", 0.11 }, { "feet", 0.04 } }

-- Where a blow lands. roll: 0 to 1. low: it came from something on the ground
function Outfit.where(kind: string, roll: number, low: boolean?): Place?
	if kind == "guard" then
		return "arms" -- that's what you put in the way of it
	elseif kind == "slab" or kind == "ram" or kind == "rake" or kind == "blast" then
		return "body" -- there's no part of you it isn't as big as
	elseif kind ~= "claw" then
		return nil
	elseif low then
		return if roll < 0.7 then "legs" else "feet"
	end
	for _, x in FALLS do
		roll -= x[2]
		if roll < 0 then
			return x[1]
		end
	end
	return "feet"
end

-- and where one that's learnt to look for it puts it: wherever there's least in the way (nil: there's nothing to choose between)
function Outfit.barest(on: On, roll: number): Place?
	local least, most = 9, -1
	local by: { [string]: number } = {}
	for _, at in Outfit.HIT do
		local w = on[at]
		local tough = if w and w.wear > 0 then Outfit.all[w.name].tough else 0
		by[at] = tough
		least, most = math.min(least, tough), math.max(most, tough)
	end
	if least == most then
		return nil
	end
	local open: { Place } = {}
	for _, at in Outfit.HIT do
		if by[at] == least then
			table.insert(open, at)
		end
	end
	return open[math.min(math.floor(roll * #open) + 1, #open)]
end

-- How much of it stops there, and how much of the chance it had of opening you up is left
function Outfit.met(on: Worn?, kind: string): (number, number)
	local x = if on and on.wear > 0 then Outfit.all[on.name] else nil
	if not x then
		return 0, 1
	end
	local takes, opens = Outfit.TAKES[x.tough], Outfit.OPENS[x.tough]
	if kind == "slab" or kind == "rake" then
		-- the Doorman and the Wendigo. It's something, but it isn't what it was made for
		return takes * Outfit.BIG, 0.5 + opens * 0.5
	end
	return takes, opens
end

-- How much one of them stops, out of 1; and how much of everything that ever hits you all of it does between them
function Outfit.stops(on: Worn?): number
	local x = if on and on.wear > 0 then Outfit.all[on.name] else nil
	return if x then Outfit.TAKES[x.tough] else 0
end
function Outfit.armour(on: On?): number
	local s = 0
	for _, x in FALLS do
		s += (x[2] :: number) * Outfit.stops(if on then on[x[1] :: string] else nil)
	end
	return s
end

-- What stopping that much has done to it
function Outfit.after(on: Worn, damage: number): number
	local x = Outfit.all[on.name]
	return if x then math.max(0, on.wear - damage * Outfit.GOES / x.lasts) else on.wear
end

-- All of it together. wet: how wet they are (felt's no good to anybody then). What's torn still weighs what it did
function Outfit.sum(on: On?, wet: number?, extra: number?): Sum
	local s: Sum = { warm = 0, dry = 0, wade = 0, loud = 0, weight = 0, slow = 0, muffle = 0, kick = 1, tough = 0 }
	for _, w in on or {} do
		local x = Outfit.all[w.name]
		if x then
			local k = if w.wear > 0 then 1 else 0.4
			local soaked = w.name == "feltboots" and (wet or 0) > 0.5
			s.warm += if soaked then 0 else x.warm * k
			s.dry += x.dry * k
			s.wade = math.max(s.wade, if w.wear > 0 then x.wade else 0)
			s.loud += if soaked then 1 else x.loud
			s.weight += x.weight
			s.slow += x.slow
			s.muffle += x.muffle
			s.tough += if w.wear > 0 then x.tough else 0
			if x.kick and w.wear > 0 then
				s.kick = x.kick
			end
		end
	end
	s.loud += 0.5 * (extra or 0)
	s.weight += 0.12 * (extra or 0)
	s.dry = math.min(1, s.dry)
	s.loud = math.min(8, s.loud)
	return s
end

-- The cold of a night out of doors: how fast it gets into you, and how far it'll ever get. Nothing until the third, and
-- then a little worse with every week. It won't kill you; you'll only wish you'd a coat
Outfit.FIRST = 3
Outfit.ENOUGH = 0.8
function Outfit.night(night: number, dark: number, warm: number): (number, number)
	local bare = math.clamp((Outfit.ENOUGH - warm) / Outfit.ENOUGH, 0, 1)
	if night < Outfit.FIRST or dark < 0.35 or bare <= 0 then
		return 0, 0
	end
	local weeks = math.clamp((night - 1) // 7, 0, 5)
	return bare * dark * (1 + 0.25 * weeks) / 420, math.min(0.7, 0.5 + 0.05 * weeks) * (0.35 + 0.65 * bare)
end

-- What it'd be to have that on instead: the words that go on the button, or under it. Three of them at most
function Outfit.compare(name: string, now: Worn?): string
	local a, b = Outfit.all[name], if now then Outfit.all[now.name] else nil
	if not a then
		return ""
	end
	local out: { string } = {}
	local function say(more: number, up: string, down: string, plain: string)
		if math.abs(more) > 0.001 and #out < 3 then
			table.insert(out, if b then (if more > 0 then up else down) else if more > 0 then plain else down)
		end
	end
	local function of(f: (Piece) -> number): number
		return f(a) - (if b then f(b) else 0)
	end
	local new, old = Outfit.stops({ name = name, wear = 1 }), Outfit.stops(now)
	if math.abs(new - old) > 0.001 then
		table.insert(out, string.format(if old > 0 then "stops %d%% of a hit, not %d%%" else "stops %d%% of a hit", math.round(new * 100), math.round(old * 100)))
	end
	local warm, dry, loud = of(function(x) return x.warm end), of(function(x) return x.dry + x.wade / 4 end), of(function(x) return x.loud end)
	if math.abs(warm) >= 0.15 then
		say(warm, "warmer", "colder", "warm")
	end
	if math.abs(dry) >= 0.3 then
		say(dry, "drier", "lets the wet in", "dry")
	end
	if math.abs(loud) >= 1 then
		say(loud, "louder", if b then "quieter" else "quiet", "loud")
	end
	local heavy = of(function(x) return x.weight + x.slow * 5 end)
	if math.abs(heavy) >= 0.25 then
		say(heavy, "heavier", "lighter", "heavy")
	end
	local more = a.holds - (if b then b.holds else 0)
	if more ~= 0 then
		table.insert(out, 1, if more > 0 then "+" .. more .. " slots" else "−" .. -more .. " slots")
		while #out > 3 do
			table.remove(out)
		end
	end
	local tools = a.tools - (if b then b.tools else 0)
	if a.place == "strap" then
		return "one long thing on your back"
	elseif tools ~= 0 and a.place == "belt" then
		return "+" .. tools .. " tools"
	elseif tools ~= 0 then
		table.insert(out, 2, if tools > 0 then "+" .. tools .. " tools" else "−" .. -tools .. " tools")
		while #out > 3 do
			table.remove(out)
		end
	end
	if (a.lamp == true) ~= (b ~= nil and b.lamp == true) then
		table.insert(out, 1, if a.lamp then "has a light" else "no light")
		while #out > 3 do
			table.remove(out)
		end
	end
	return if #out > 0 then table.concat(out, ", ") else if b and b.name == name then "the same again" else "much the same"
end

-- Written small enough to go on somebody's model for everyone else to see, and read back off it
function Outfit.write(on: On): string
	local out = {}
	for _, at in Outfit.PLACES do
		local w = on[at]
		if w then
			table.insert(out, w.name .. (if w.wear <= 0 then "~" else ""))
		end
	end
	return table.concat(out, ",")
end

function Outfit.read(s: string?): { [string]: string }
	local out = {}
	for name in string.gmatch(s or "", "%a+") do
		local x = Outfit.all[name]
		if x then
			out[x.place] = name
		end
	end
	return out
end

-- On to a page, and off one that might have anything on it
function Outfit.keep(on: On): { [string]: any }
	local out = {}
	for at, w in on do
		out[at] = { w.name, math.round(w.wear * 100) / 100 }
	end
	return out
end

function Outfit.kept(x: any): On
	local out: On = {}
	if type(x) == "table" then
		for _, w in x do
			local a = if type(w) == "table" then Outfit.all[w[1]] else nil
			if a and type(w[2]) == "number" and w[2] == w[2] then
				out[a.place] = { name = a.name, wear = math.clamp(w[2], 0, 1) }
			end
		end
	end
	return out
end

-- and the same for what's only carried
function Outfit.fold(spare: { Worn }): { any }
	local out = {}
	for i, w in spare do
		out[i] = { w.name, math.round(w.wear * 100) / 100 }
	end
	return out
end

function Outfit.unfold(x: any): { Worn }
	local out: { Worn } = {}
	if type(x) == "table" then
		for _, w in x do
			local a = if type(w) == "table" then Outfit.all[w[1]] else nil
			if a and type(w[2]) == "number" and w[2] == w[2] and #out < Outfit.MOST then
				table.insert(out, { name = a.name, wear = math.clamp(w[2], 0, 1) })
			end
		end
	end
	return out
end

return Outfit
