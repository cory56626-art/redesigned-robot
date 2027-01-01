--!strict
-- What things come apart into. Nothing you pick up is junk: there's wire in a dead radio and springs in a sofa, and a bad
-- axe is a handle and a bit of iron. Never as much as went into it, or you could go round and round for ever.
-- Two sorts: what you're carrying, which you can do on your knee; and furniture, which wants something to do it with
local Craft = require(script.Parent.Craft)
local Grades = require(script.Parent.Grades)
local Guns = require(script.Parent.Guns)
local Items = require(script.Parent.Items)
local Outfit = require(script.Parent.Outfit)

export type Bit = { name: string, count: number }

local Scrap = {}

-- "metal 2, wire 1"
local function of(words: string): { Bit }
	local out: { Bit } = {}
	for name, n in string.gmatch(words, "(%w+) (%d+)") do
		table.insert(out, { name = name, count = tonumber(n) :: number })
	end
	return out
end
local function all(list: { [string]: string }): { [string]: { Bit } }
	local out = {}
	for name, words in list do
		out[name] = of(words)
	end
	return out
end

-- On your knee ------------------------------------------------------------------------------------------------------------------

Scrap.carried = all({
	hammer = "metal 1, stick 1", crowbar = "metal 2", wrench = "metal 1", machete = "metal 1", hatchet = "metal 1, stick 1", bat = "stick 2", axe = "metal 1, wood 1",
	spade = "metal 1, wood 1", sledge = "metal 2, wood 1", boathook = "metal 1, wood 1", leg = "stick 1", pipe = "metal 1", haft = "stick 1", pole = "stick 2",
	stoneaxe = "stick 1, stone 1", pickaxe = "stick 1, stone 1", ironpick = "metal 1, stick 1", stonespear = "stick 1, stone 1", mallet = "stick 1, stone 1",
	bow = "stick 1, cord 1", backedbow = "stick 2, cord 1", crossbow = "metal 2, plank 1, wire 1", handbell = "clapper 1, stick 1",
	pipe38 = "metal 1", flaregun = "metal 1", nailgun = "metal 1, wire 2",
	gun38 = "mechanism 1", gun12 = "mechanism 1, metal 1", lever = "mechanism 1, metal 1", rifle = "mechanism 1, metal 1", hedger = "mechanism 1, metal 1",
	rags = "cloth 1", plank = "stick 2", medbox = "rags 2, tape 1", plantbandage = "fibre 2", splint = "stick 1",
	saw = "metal 1", knife = "metal 1", weight = "metal 1", mechanism = "metal 1",
	wovenpack = "stick 1, cord 2", quiver = "cloth 1", headlamp = "metal 1, wire 1", oar = "plank 1", sailcloth = "cloth 4", tripline = "emptytin 1, cord 1", echotin = "reed 1, wire 1", nailbomb = "nails 6, crackers 1",
	-- to wear. What isn't here comes back as a bit of whatever it's mended with
	wraps = "cloth 1", hidecoat = "hide 2", hideleggings = "hide 1", bracers = "metal 1", platevest = "metal 3, cloth 1", rucksack = "cloth 3, cord 1", toolbelt = "hide 1", sling = "cloth 1",
})
Scrap.BENCH = { gun38 = true, gun12 = true, lever = true, rifle = true, hedger = true } :: { [string]: boolean } -- these want a vice

-- and that much more of one of them
local function add(out: { Bit }, name: string, count: number)
	for i, b in out do
		if b.name == name then
			out[i] = { name = name, count = b.count + count }
			return
		end
	end
	table.insert(out, { name = name, count = count })
end

-- What you'd have afterwards, or nothing if there's no taking it apart. load: what's in it. kit: how well it's made, and what's
-- on it (Grades): there's more in a good one, and a bit of every part comes back
function Scrap.of(name: string, load: number?, kit: string?): { Bit }?
	local item = Items.all[name]
	local gun = if item then item.gun else nil
	if gun and gun.fault then
		return nil -- (that's a job for a repair tray)
	end
	local handle, head = Craft.of(name)
	if handle and head then
		local out: { Bit } = { { name = handle, count = 1 }, if head == "spikes" then { name = "nails", count = 6 } else { name = head, count = 1 } }
		for _, c in Grades.left(kit, handle) do
			add(out, c.name, c.count)
		end
		return out
	end
	local x = Outfit.all[name]
	local out = Scrap.carried[name]
	if x and x.plain then
		-- a hat with a lamp round it: that, and whatever the hat would have been
		out = table.clone(Scrap.of(x.plain) or {})
		table.insert(out, { name = "headlamp", count = 1 })
	elseif x and not out then
		out = { { name = if x.mend.name == "tape" then "cloth" else x.mend.name, count = if x.place == "body" then 2 else 1 } }
	end
	if out and gun and load then
		local live = Guns.read(load)
		if live > 0 then
			out = table.clone(out)
			table.insert(out, { name = gun.ammo, count = live })
		end
	end
	if out and kit then
		out = table.clone(out)
		add(out, out[1].name, math.max(0, Grades.read(kit) - 2))
		for _, c in Grades.left(kit) do
			add(out, c.name, c.count)
		end
	end
	return out
end

-- Furniture ---------------------------------------------------------------------------------------------------------------------

Scrap.standing = all({
	chair = "stick 2, nails 2", chair2 = "stick 2, nails 2", chair3 = "metal 1, cloth 1", stool = "stick 2", barstool = "metal 1", rocker = "stick 3, nails 2", bench = "plank 2, nails 3",
	pew = "plank 3, nails 4", table = "leg 1, plank 2, nails 3", table2 = "leg 1, plank 1, nails 2", roundtable = "leg 1, plank 2, nails 3", desk = "metal 2", desk2 = "plank 1, nails 3",
	bookshelf = "plank 2, nails 4", shelves = "plank 1, nails 3", drawers = "plank 2, nails 3", dresser = "plank 2, nails 3", nightstand = "plank 1, nails 2", counter = "plank 2, nails 4",
	counter2 = "plank 2, nails 4", cabinet = "plank 2, nails 3", medcabinet = "plank 1, metal 1", nailbins = "plank 2, nails 6",
	crate = "plank 1, nails 4", crate2 = "plank 1, nails 4", pallet = "plank 2, nails 3", fishbox = "plank 1, nails 2", creel = "stick 2, cord 1",
	sofa = "cloth 3, wire 1", armchair = "cloth 2, wire 1", seats = "cloth 2, metal 1", booth = "cloth 2, plank 1", daybed = "cloth 3, wire 1", bed = "cloth 3, wire 2", cot = "cloth 1, metal 1",
	bunks = "cloth 2, metal 2", exam = "cloth 1, metal 2", wheelchair = "metal 2, cloth 1", suitcase = "cloth 1", curtain1 = "cloth 1", curtain2 = "cloth 1",
	tv = "wire 2, metal 1", radio = "wire 1, metal 1", boombox = "wire 2, metal 1", jukebox = "wire 3, metal 2", microwave = "wire 1, metal 1", clock = "plank 1, metal 1", register = "metal 1",
	payphone = "wire 2, metal 1", utility = "wire 3, metal 1", fridge = "metal 2, wire 1", freezer = "metal 3, wire 1", generator = "metal 2, wire 3", welder = "metal 2, wire 2", pump = "metal 2, wire 1",
	metalshelf = "metal 2", rack = "metal 1, nails 2", lockers = "metal 2", gondola1 = "metal 2", gondola2 = "metal 2", toolchest = "metal 2", toolcart = "metal 2", cart = "metal 2",
	handtruck = "metal 1", bin = "metal 1", barrel = "metal 1", barrel2 = "metal 1", bucket = "metal 1", coil = "cord 2", lifebuoy = "cord 1",
	Picture = "sailcloth 1",
})
-- (the screen at the Orpheum: there was only ever the one, and you cut it rather than knock it to bits)
Scrap.ONCE = { Picture = true } :: { [string]: boolean }

-- What'll do it, and how good each of them is at it: how long it takes with one, against a hammer. wood: for something that's
-- mostly wood, or cloth; metal: for something that isn't
Scrap.tools = {
	hammer = { wood = 1, metal = 1 }, mallet = { wood = 1.15, metal = 1.4 }, crowbar = { wood = 0.7, metal = 0.8 }, wrench = { wood = 1.1, metal = 0.6 },
	hatchet = { wood = 0.75, metal = 1.4 }, axe = { wood = 0.65, metal = 1.3 }, stoneaxe = { wood = 0.95, metal = 1.6 }, sledge = { wood = 0.7, metal = 0.75 },
} :: { [string]: { wood: number, metal: number } }

local SOFT: { [string]: boolean } = { plank = true, stick = true, cloth = true, cord = true, leg = true, nails = true }
function Scrap.metal(name: string): boolean
	local hard, soft = 0, 0
	for _, b in Scrap.standing[name] or {} do
		if not SOFT[b.name] then
			hard += b.count
		elseif b.name ~= "nails" then
			soft += b.count
		end
	end
	return hard > soft
end

-- How long it takes to get through, or nothing if that's no use for it. Quick for a stool, and not for a generator
function Scrap.secs(name: string, tool: string): number?
	local bits, with = Scrap.standing[name], Scrap.tools[tool]
	if Scrap.ONCE[name] then
		-- anything with an edge; or haul it down with whatever you have got
		local item = Items.all[tool]
		return if item and item.kind == "tool" and item.blade >= 12 then 6 elseif with then 9 else nil
	end
	if not bits or not with then
		return nil
	end
	local n = 0
	for _, b in bits do
		n += if b.name == "nails" then 0.5 else b.count
	end
	return (1.4 + 0.5 * n) * (if Scrap.metal(name) then with.metal else with.wood)
end

-- "SCRAP METAL ×2, FENCE WIRE"
function Scrap.words(bits: { Bit }): string
	local out = {}
	for _, b in bits do
		local item = Items.all[b.name]
		table.insert(out, (if item then item.label else b.name) .. (if b.count > 1 then " ×" .. b.count else ""))
	end
	return table.concat(out, ", ")
end

return Scrap
