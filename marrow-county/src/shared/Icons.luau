--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {}

Icons.SHEETS = { "rbxassetid://82215003537071", "rbxassetid://104967002591668" }
Icons.FIGURE = "rbxassetid://75931377984906"
Icons.PARTS = { line = 0, head = 1, body = 2, arms = 3, legs = 4, feet = 5 } :: { [string]: number } -- where each of them is on it
Icons.PX, Icons.ACROSS = 128, 8

local at: { [string]: number } = {
	arrows = 0,
	axe = 1,
	backedbow = 2,
	bat = 3,
	bat_spikes = 4,
	blunts = 5,
	boathook = 6,
	bottle = 7,
	bow = 8,
	bracers = 9,
	chaps = 10,
	cloth = 11,
	cooked = 12,
	cord = 13,
	crackers = 14,
	crowbar = 15,
	deputyvest = 16,
	emptytin = 17,
	feltboots = 18,
	fibre = 19,
	firejar = 20,
	flare = 21,
	flaregun = 22,
	food = 23,
	gauntlets = 24,
	gun12 = 25,
	gun38 = 26,
	haft = 27,
	haft_knife = 28,
	haft_saw = 29,
	haft_spikes = 30,
	haft_weight = 31,
	hammer = 32,
	hardhat = 33,
	hatchet = 34,
	hedger = 35,
	hide = 36,
	hidecoat = 37,
	hideleggings = 38,
	hockeyhelmet = 39,
	ironpick = 40,
	knife = 41,
	lampoil = 42,
	leg = 43,
	leg_knife = 44,
	leg_saw = 45,
	leg_spikes = 46,
	leg_weight = 47,
	machete = 48,
	mallet = 49,
	meat = 50,
	mechanism = 51,
	medbox = 52,
	metal = 53,
	moss = 54,
	nailbomb = 55,
	nailgun = 56,
	nails = 57,
	oilskin = 58,
	ore = 59,
	parts_gun12 = 60,
	parts_gun38 = 61,
	parts_rifle = 62,
	pebbles = 63,
	pickaxe = 64,
	pipe = 65,
	pipe38 = 66,
	pipe_knife = 67,
	pipe_saw = 68,
	pipe_weight = 69,
	plank = 70,
	plantbandage = 71,
	platevest = 72,
	pole = 73,
	pole_knife = 74,
	pole_saw = 75,
	pole_weight = 76,
	poultice = 77,
	quiver = 78,
	rags = 79,
	rifle = 80,
	round38 = 81,
	round762 = 82,
	rubberboots = 83,
	rucksack = 84,
	saw = 85,
	shell12 = 86,
	sledge = 87,
	sling = 88,
	spade = 89,
	splint = 90,
	stick = 91,
	stone = 92,
	stoneaxe = 93,
	stonespear = 94,
	tape = 95,
	toecaps = 96,
	toolbelt = 97,
	torch = 98,
	tripline = 99,
	vinegar = 100,
	waders = 101,
	water = 102,
	weight = 103,
	wire = 104,
	wood = 105,
	woolhat = 106,
	workcoat = 107,
	worn_gun12 = 108,
	worn_gun38 = 109,
	worn_rifle = 110,
	wovenpack = 111,
	wraps = 112,
	wrench = 113,
}

-- Which picture it's on, and where. Nil if nobody's drawn it
function Icons.find(name: string): (string?, Vector2, Vector2)
	local i = at[name]
	local size = Vector2.new(Icons.PX, Icons.PX)
	if not i then
		return nil, Vector2.zero, size
	end
	local n = Icons.ACROSS * Icons.ACROSS
	local k = i % n
	return Icons.SHEETS[i // n + 1], Vector2.new(k % Icons.ACROSS, k // Icons.ACROSS) * Icons.PX, size
end

function Icons.part(name: string): (Vector2, Vector2)
	local i = Icons.PARTS[name]
	return Vector2.new(i % 4 * 256, i // 4 * 512), Vector2.new(256, 512)
end

return Icons
