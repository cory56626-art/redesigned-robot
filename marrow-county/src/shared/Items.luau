--!strict
-- Everything that can be carried. For tools, the numbers describe the object: where it's held, how heavy the head is,
-- which way it strikes. How it swings, how loud it is and what it does to a skull are worked out from those.
-- (Guns are tools as well, as far as your pockets are concerned. Everything else about them is in Guns.)
local Guns = require(script.Parent.Guns)

export type Item = {
	name: string, label: string, kind: string, -- tool, light, supply, plank, wear
	mesh: string?, turn: number, -- degrees about its shaft so that it strikes toward -Z
	sx: number, sz: number, -- where the shaft runs through the model, before turning
	grip: number, -- from the bottom of the model to the leading hand
	second: number?, -- from there down to the other hand, if it takes two
	thrust: boolean?, -- it's too long to swing: it goes straight out, through the hand in front
	head: number, -- from the grip to the middle of the head
	mass: number, -- of the head, in hammers
	blunt: number, blade: number, -- damage at full swing
	effort: number, -- stamina for a full swing
	whoosh: string, metal: number, -- what the swing and the head sound like
	nails: number?, pry: number?, -- how well it drives a nail, a hammer being 1; how well it pulls a board
	break_: number?, -- how many hits it's good for
	stack: number?,
	gun: Guns.Gun?,
	bow: boolean?,
	bell: boolean?, -- it isn't for hitting anything with (Bells)
	made: { handle: string, head: string }?, -- it's one of these on the end of one of those (Craft)
	-- and what only one that's been worked on has (Grades):
	kit: string?, hurt: number?, -- how well it's made and what's on it; and how much harder it hits for the first of those
	send: number?, holds: number?, lamp: boolean?, -- how much further back it sends them; what's left of the strain of blocking with it; there's a light on it
}

local Items = { INHAND = CFrame.identity }

local function tool(name: string, label: string, turn: number, sx: number, sz: number, grip: number, second: number?, head: number, mass: number, blunt: number, blade: number, effort: number, extra: { [string]: any }?): Item
	local t: any = {
		name = name, label = label, kind = "tool", mesh = name, turn = turn, sx = sx, sz = sz, grip = grip, second = second, head = head, mass = mass, blunt = blunt, blade = blade, effort = effort,
		whoosh = if mass > 2.4 then "WhooshHeavy" elseif mass > 1.2 then "WhooshMid" else "WhooshLight", metal = 1,
	}
	for k, v in extra or {} do
		t[k] = v
	end
	return t
end

local function supply(name: string, label: string, mesh: string, stack: number): Item
	return { name = name, label = label, kind = "supply", mesh = mesh, turn = 0, sx = 0, sz = 0, grip = 0, head = 0, mass = 1, blunt = 0, blade = 0, effort = 0, whoosh = "WhooshLight", metal = 0, stack = stack }
end

local camp=supply("campfire","CAMPFIRE","campfire",1)
camp.kind,camp.stack="site",nil -- a build preview, never a pocket or loot item
Items.all = {
	campfire=camp,
	-- name, label, turn, shaft x, shaft z, grip, second hand, head, mass, blunt, blade, effort
	hammer = tool("hammer", "HAMMER", 90, -0.018, 0, 0.2, nil, 0.72, 1, 27, 0, 0.05, { nails = 1, pry = 0.6, break_ = 220 }),
	crowbar = tool("crowbar", "CROWBAR", 180, 0, -0.103, 0.36, nil, 1.28, 1.5, 34, 6, 0.065, { nails = 0.5, pry = 1, break_ = 400 }),
	wrench = tool("wrench", "PIPE WRENCH", 90, 0.067, 0, 0.3, nil, 0.92, 1.6, 33, 0, 0.065, { nails = 0.55, break_ = 300 }),
	stonespear = tool("stonespear", "STONE SPEAR", 0, 0, 0, 1.24, -.8, 3.78, 1.14, 9, 23, .061, { thrust = true, metal = 0, break_ = 32 }),
	mallet = tool("mallet", "STONE MALLET", 0, 0, .02, .26, nil, .99, 1.68, 21, 0, .071, { metal = 0, nails = .65, break_ = 54 }),
	stoneaxe = tool("stoneaxe", "STONE AXE", 0, 0, .16, .28, nil, .98, 1.45, 14, 21, .075, { metal = 0, nails = .42, break_ = 48 }),
	ironpick = tool("ironpick","IRON PICK",0,0,.1,.78,.48,1.45,2.6,23,14,.10,{metal=1,break_=192}),
	pickaxe = tool("pickaxe", "STONE PICKAXE", 0, 0, .1, .78, .48, 1.45, 2.4, 23, 14, .10, { metal = 0, break_ = 64 }),
	hatchet = tool("hatchet", "HATCHET", 180, 0, -0.105, 0.24, nil, 0.92, 1.3, 14, 34, 0.06, { nails = 0.75, break_ = 140 }),
	machete = tool("machete", "MACHETE", 180, 0, -0.026, 0.3, nil, 1.3, 1.1, 4, 40, 0.055, { break_ = 110 }),
	bat = tool("bat", "BAT", 0, 0, 0, 0.62, 0.36, 1.75, 1.9, 42, 0, 0.085, { metal = 0, break_ = 90 }),
	axe = tool("axe", "AXE", 180, 0, -0.15, 0.95, 0.6, 1.05, 2.6, 22, 52, 0.11, { nails = 0.6, break_ = 160 }),
	spade = tool("spade", "SPADE", 0, 0, 0.024, 1.35, 1.0, 1.9, 2.1, 38, 12, 0.095, { break_ = 120 }),
	sledge = tool("sledge", "SLEDGEHAMMER", 90, 0, 0, 1.15, 0.85, 1.95, 4.4, 78, 0, 0.17, { nails = 0.7, break_ = 400 }),
	boathook = tool("boathook", "BOATHOOK", 0, 0, 0.175, 1.15, -0.8, 4.75, 1.5, 12, 20, 0.07, { thrust = true, break_ = 160 }),
	-- not much, until there's something on the end of them
	leg = tool("leg", "TABLE LEG", 0, 0, 0, 0.32, nil, 1.3, 1, 20, 0, 0.045, { metal = 0, break_ = 45 }),
	pipe = tool("pipe", "LENGTH OF PIPE", 0, 0, 0, 0.36, nil, 1.9, 1.5, 28, 0, 0.062, { nails = 0.35, break_ = 220 }),
	haft = tool("haft", "AXE HANDLE", 0, 0, 0, 0.95, 0.6, 1.5, 1.25, 25, 0, 0.06, { metal = 0, break_ = 70 }),
	pole = tool("pole", "LONG POLE", 0, 0, 0, 1.15, -0.8, 4.75, 0.9, 14, 0, 0.055, { thrust = true, metal = 0, break_ = 60 }),
	gun38 = tool("gun38", "REVOLVER", 0, 0, 0, 0, nil, 0.3, 1.1, 0, 0, 0.04, { gun = Guns.all.gun38 }),
	gun12 = tool("gun12", "SHOTGUN", 0, 0, 0, 0, 1.4, 0.9, 2.3, 0, 0, 0.08, { gun = Guns.all.gun12 }),
	pipe38 = tool("pipe38", "PIPE PISTOL", 0, 0, 0, 0, nil, 0.3, 1, 0, 0, 0.04, { gun = Guns.all.pipe38 }),
	flaregun = tool("flaregun", "FLARE PISTOL", 0, 0, 0, 0, nil, 0.3, 0.9, 0, 0, 0.04, { gun = Guns.all.flaregun }),
	nailgun = tool("nailgun", "NAIL GUN", 0, 0, 0, 0, nil, 0.3, 1.7, 0, 0, 0.05, { gun = Guns.all.nailgun, nails = 4.5 }), -- (one press, and it's in)
	lever = tool("lever", "LEVER RIFLE", 0, 0, 0, 0, 1.2, 0.9, 2.2, 0, 0, 0.075, { gun = Guns.all.lever }),
	crossbow = tool("crossbow", "CROSSBOW", 0, 0, 0, 0, 1.2, 0.9, 2.2, 0, 0, 0.075, { gun = Guns.all.crossbow }),
	rifle = tool("rifle", "RIFLE", 0, 0, 0, 0, 1.2, 0.9, 2.5, 0, 0, 0.08, { gun = Guns.all.rifle }),
	backedbow = tool("backedbow", "BACKED BOW", 0, 0, 0, 1.95, 0.4, 1.85, 1.0, 6, 0, 0.04, { mesh = "bow", metal = 0, break_ = 85, bow = true }),
	bow = tool("bow", "BOW", 0, 0, 0, 1.95, 0.4, 1.85, 0.9, 6, 0, 0.04, { metal = 0, break_ = 55, bow = true }),
	-- pockets
	round38 = supply("round38", ".38 ROUNDS", "box38", 24),
	shell12 = supply("shell12", "SHELLS", "box12", 16),
	round762 = supply("round762", "RIFLE ROUNDS", "box762", 15),
	flare = supply("flare", "FLARE", "flare", 3),
	nails = supply("nails", "NAILS", "nails", 60),
	rags = supply("rags", "BANDAGE", "rags", 6),
	food = supply("food", "TINNED FOOD", "can_old", 5),
	water = supply("water", "WATER", "jug", 4),
	tape = supply("tape", "TAPE", "tape", 4),
	wire = supply("wire", "FENCE WIRE", "wire", 4),
	weight = supply("weight", "SASH WEIGHT", "weight", 3),
	saw = supply("saw", "SAW BLADE", "saw", 3),
	knife = supply("knife", "GUTTING KNIFE", "knife", 3),
	vinegar = supply("vinegar", "VINEGAR", "jug", 3),
	medbox = supply("medbox", "FIRST AID TIN", "medbox", 1),
	meat = supply("meat", "RAW MEAT", "meat_raw", 6),
	cooked = supply("cooked", "COOKED MEAT", "meat_cooked", 6),
	wovenpack = supply("wovenpack", "WOVEN PACK", "wovenpack", 1),
	emptytin = supply("emptytin", "EMPTY TIN", "emptytin", 4),
	pebbles = supply("pebbles", "PEBBLES", "pebbles", 12),
	bottle = supply("bottle", "EMPTY BOTTLE", "bottle", 3),
	lampoil = supply("lampoil", "LAMP OIL", "lampoil", 3),
	fuel = supply("fuel", "CAN OF FUEL", "jerrycan", 2),
	crackers = supply("crackers", "FIRECRACKERS", "crackers", 3),
	firejar = supply("firejar", "JAR OF FIRE", "firejar", 2),
	nailbomb = supply("nailbomb", "NAIL BOMB", "nailbomb", 2),
	reed = supply("reed", "REED", "reed", 2),
	echotin = supply("echotin", "ECHO TIN", "echotin", 1),
	clapper = supply("clapper", "CLAPPER", "clapper", 2),
	tripline = supply("tripline", "TIN WARNING LINE", "tripline", 3),
	wood = supply("wood", "WOOD", "wood", 12),
	ore = supply("ore","IRON ORE","ore",12),
	metal = supply("metal","SCRAP METAL","metal",8),
	stone = supply("stone", "STONE", "stone", 16),
	stick = supply("stick", "STICK", "stick", 8),
	moss = supply("moss", "MOSS", "fibre", 12),
	plantbandage = supply("plantbandage", "PLANT BANDAGE", "cord", 4),
	splint = supply("splint", "SPLINT", "stick", 2),
	poultice = supply("poultice", "MOSS POULTICE", "rags", 3),
	fibre = supply("fibre", "PLANT FIBRE", "fibre", 12),
	cord = supply("cord", "PLANT CORD", "cord", 8),
	cloth = supply("cloth","CLOTH","rags",8),
	hide = supply("hide","GOAT HIDE","hide",6),
	quiver = supply("quiver","SOFT QUIVER","wovenpack",1),
	blunts = supply("blunts","BLUNT ARROWS","arrow",16),
	mechanism = supply("mechanism","MECHANISM","weight",2),
	headlamp = supply("headlamp", "HEADLAMP", "headlamp", 2),
	-- for the boat
	oar = supply("oar", "OAR", "oar", 2),
	tar = supply("tar", "TIN OF TAR", "tar", 3),
	sailcloth = supply("sailcloth", "SAILCLOTH", "sailcloth", 1),
	arrows = supply("arrows", "ARROWS", "arrow", 16),
	plank = { name = "plank", label = "PLANK", kind = "plank", mesh = "plank1", turn = 0, sx = 0, sz = 0, grip = 0, head = 0, mass = 2, blunt = 0, blade = 0, effort = 0, whoosh = "WhooshMid", metal = 0, stack = 6 } :: Item,
	torch = { name = "torch", label = "TORCH", kind = "light", mesh = "torch", turn = 0, sx = 0, sz = 0, grip = 0.34, head = 0.6, mass = 0.6, blunt = 0, blade = 0, effort = 0, whoosh = "WhooshLight", metal = 0 } :: Item,
	handbell = tool("handbell", "HAND BELL", 0, 0, 0, 0.22, nil, 0.85, 1.1, 8, 0, 0.04, { bell = true, break_ = 12 }), -- (and that's how many times you can ring it)
	fists = tool("fists", "BARE HANDS", 0, 0, 0, 0, nil, 0.25, 0.5, 9, 0, 0.05, { mesh = nil, metal = 0 }),
} :: { [string]: Item }

-- What there is to put on (Outfit). It's on you, folded up in your pack one to a place, in the chest, or lying about
for name, label in ({
	woolhat = "WOOL HAT", hardhat = "HARD HAT", hockeyhelmet = "HOCKEY HELMET",
	woolhatlamp = "WOOL HAT + LAMP", hardhatlamp = "HARD HAT + LAMP", hockeyhelmetlamp = "HOCKEY HELMET + LAMP",
	workcoat = "WORK COAT", oilskin = "OILSKIN", hidecoat = "HIDE COAT", platevest = "PLATE VEST", deputyvest = "DEPUTY'S VEST",
	wraps = "PADDED WRAPS", gauntlets = "WELDING GAUNTLETS", bracers = "TIN BRACERS",
	chaps = "SAW CHAPS", waders = "WADERS", hideleggings = "HIDE LEGGINGS",
	rubberboots = "RUBBER BOOTS", feltboots = "FELT BOOTS", toecaps = "STEEL TOECAPS",
	rucksack = "RUCKSACK", toolbelt = "TOOL BELT", sling = "SLING",
} :: { [string]: string }) do
	local x = supply(name, label, "wear_" .. name, 1)
	x.kind, x.stack = "wear", nil;
	(Items :: any).all[name] = x
end

for key, gun in Guns.all do
	if gun.pattern then
		local item = table.clone(Items.all[gun.pattern])
		item.name, item.gun = key, gun
		item.label = if key=="hedger" then "HEDGER" elseif gun.fault=="worn" then "WORN "..item.label else item.label.." PARTS"
		Items.all[key] = item
	end
end

-- What you can make out of those: every handle with every head that'll go on it. What it does is what's on the end of it, and
-- how far out that is
do
	local ON: { [string]: { [string]: string } } = {
		leg = { weight = "COSH", saw = "RIPPER", knife = "SHANK", spikes = "NAIL CLUB" },
		pipe = { weight = "SASH HAMMER", saw = "SAW AXE", knife = "PIPE BLADE" },
		haft = { weight = "MAUL", saw = "BUZZ AXE", knife = "GLAIVE", spikes = "SPIKED CLUB" },
		pole = { weight = "RAM", saw = "POLE SAW", knife = "SPEAR" },
		bat = { spikes = "SPIKED BAT" },
	}
	-- mass, blunt, blade, effort, how far past the end of the handle the middle of it is, and how many good hits before it's off
	local HEADS: { [string]: { number } } = {
		weight = { 1.9, 38, 0, 0.032, -0.1, 75 }, saw = { 0.85, 8, 42, 0.02, 0.12, 70 }, knife = { 0.25, 2, 38, 0.004, 0.42, 85 }, spikes = { 0.25, 3, 19, 0.008, -0.35, 60 },
	}
	local LEVER: { [string]: number } = { leg = 1, pipe = 1.1, haft = 1.32, pole = 1.12, bat = 1 }
	local LONG: { [string]: number } = { leg = 1.87, pipe = 2.76, haft = 2.94, pole = 6.09, bat = 0 } -- to where the head goes on
	for handle, heads in ON do
		local h = (Items :: any).all[handle] :: Item
		for head, label in heads do
			local w, k = HEADS[head], LEVER[handle]
			local at = if handle == "bat" then h.head else LONG[handle] - h.grip + w[5]
			local name = handle .. "_" .. head
			local t = tool(name, label, h.turn, h.sx, h.sz, h.grip, h.second, at, h.mass * 0.6 + w[1], w[2] * k + h.blunt * (if head == "spikes" then 1 else 0.3), w[3] * k, h.effort * 0.8 + w[4], {
				mesh = h.mesh, thrust = h.thrust, metal = if head == "spikes" then 0 else 1, break_ = w[6], nails = if head == "weight" and not h.thrust then 0.45 else nil,
			})
			t.made = { handle = handle, head = head };
			(Items :: any).all[name] = t
		end
	end
end

-- Where a gripped shaft is, from the right hand that grips it (Hands.grasp, turned round)
do
	local a = 0.33
	local along, way = Vector3.yAxis, -Vector3.zAxis
	local x, y = along * math.cos(a) - way * math.sin(a), along * math.sin(a) + way * math.cos(a)
	local z = along:Cross(way)
	Items.INHAND = CFrame.fromMatrix(-y * 0.3 - z * 0.105, x, y, z):Inverse()
end

-- How far from your eyes the head of a thing gets, with your arms out behind it
function Items.stretch(item: Item): number
	return if item.thrust then item.head + 1.4 else (if item.second then 0.81 else 0.96) + item.head + 0.5
end

-- How hard being hit with it sends anyone back. The point of a pole is that they come up short on the end of it
function Items.push(item: Item): number
	return (6 + item.mass * 6.5) * (if item.thrust then 1.7 else 1) * (item.send or 1)
end

-- How the model sits when the item's own frame is at the leading hand: Y up the shaft, -Z the way it strikes
function Items.offset(item: Item, height: number): CFrame
	local g = item.gun
	if g then
		return Items.INHAND:Inverse() * Guns.wrist(g):Inverse() * CFrame.new(g.whole)
	end
	local a = math.rad(item.turn)
	local c, s = math.cos(a), math.sin(a)
	-- the shaft's place in the model, after turning
	local x, z = item.sx * c + item.sz * s, -item.sx * s + item.sz * c
	return CFrame.new(-x, height / 2 - item.grip, -z) * CFrame.Angles(0, a, 0)
end

-- How many different things there's room for on somebody (Outfit.room), by whose counts they are. Counts that aren't in
-- here have all the room they like: a chest, or a sum somebody's doing
export type Room = { n: number, back: boolean? } -- n: without the woven pack, that everything looks up for itself. back: there's something else on it
Items.rooms = setmetatable({}, { __mode = "k" }) :: { [any]: Room }
Items.WORN = { wovenpack = true, quiver = true } :: { [string]: boolean } -- they're on you, not in there
Items.WOVEN = 5 -- what the woven pack adds, besides deeper piles of everything

-- How many of those places have something in them; and how many there are, if it matters
function Items.used(counts: { [string]: number }): number
	local n = 0
	for name, c in counts do
		if c > 0 and not Items.WORN[name] then
			n += 1
		end
	end
	return n
end
function Items.room(counts: { [string]: number }): number
	local r = Items.rooms[counts]
	return if r then r.n + (if (counts.wovenpack or 0) > 0 then Items.WOVEN else 0) else 1e9
end

-- Odd stacks round up. The pack occupies its own single pocket, and
-- putting it down can prevent more pickups but never takes anything away.
local function pile(name: string, counts: { [string]: number }?): number
	local item=(Items :: any).all[name]
	if not item or not item.stack then return 1 end
	local base=item.stack
	return if name~="wovenpack" and counts and (counts.wovenpack or 0)>0 then base+math.ceil(base/2) else base
end
-- cost: what's about to be used up. The last of something gives up its place
function Items.limit(name:string, counts:{[string]:number}?, cost: { { name: string, count: number } }?):number
	local most = pile(name, counts)
	local r = if counts then Items.rooms[counts] else nil
	if not r or not counts or (counts[name] or 0) > 0 then
		return most
	elseif Items.WORN[name] then
		return if r.back and name == "wovenpack" then 0 else most
	end
	local used = Items.used(counts)
	for _, c in cost or {} do
		if not Items.WORN[c.name] and (counts[c.name] or 0) > 0 and (counts[c.name] or 0) <= c.count then
			used -= 1
		end
	end
	return if used < Items.room(counts) then most else 0
end

-- What's in their chest, by whose counts they are, for as long as they're in a house with one in it (Home). Making things,
-- mending them and boarding up go by what's in your pockets and that as well. Your pockets are emptied first
Items.chests = setmetatable({}, { __mode = "k" }) :: { [any]: { [string]: number } }
function Items.have(counts: { [string]: number }, name: string): number
	local chest = Items.chests[counts]
	return (counts[name] or 0) + (if chest then chest[name] or 0 else 0)
end
function Items.spend(counts: { [string]: number }, name: string, n: number)
	local here = math.min(counts[name] or 0, n)
	counts[name] = (counts[name] or 0) - here
	local chest = Items.chests[counts]
	if n > here and chest then
		local left = (chest[name] or 0) - (n - here)
		chest[name] = if left > 0 then left else nil
	end
end

-- What it's called; or what the two of them are, in the hands they're in as you look at them
function Items.both(right: string, left: string?): string
	local a, b = Items.all[right].label, if left then Items.all[left].label else nil
	return if not b then a elseif a == b then a .. " ×2" else b .. " + " .. a
end

return Items
