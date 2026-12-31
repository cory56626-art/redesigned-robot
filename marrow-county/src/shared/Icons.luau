--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {}

Icons.SHEETS = { "rbxassetid://108153727619728", "rbxassetid://139205268789552" }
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
	crossbow = 15,
	crowbar = 16,
	deputyvest = 17,
	emptytin = 18,
	feltboots = 19,
	fibre = 20,
	firejar = 21,
	flare = 22,
	flaregun = 23,
	food = 24,
	gauntlets = 25,
	gun12 = 26,
	gun38 = 27,
	haft = 28,
	haft_knife = 29,
	haft_saw = 30,
	haft_spikes = 31,
	haft_weight = 32,
	hammer = 33,
	hardhat = 34,
	hardhatlamp = 35,
	hatchet = 36,
	headlamp = 37,
	hedger = 38,
	hide = 39,
	hidecoat = 40,
	hideleggings = 41,
	hockeyhelmet = 42,
	hockeyhelmetlamp = 43,
	ironpick = 44,
	knife = 45,
	lampoil = 46,
	leg = 47,
	leg_knife = 48,
	leg_saw = 49,
	leg_spikes = 50,
	leg_weight = 51,
	lever = 52,
	machete = 53,
	mallet = 54,
	meat = 55,
	mechanism = 56,
	medbox = 57,
	metal = 58,
	moss = 59,
	nailbomb = 60,
	nailgun = 61,
	nails = 62,
	oilskin = 63,
	ore = 64,
	parts_gun12 = 65,
	parts_gun38 = 66,
	parts_rifle = 67,
	pebbles = 68,
	pickaxe = 69,
	pipe = 70,
	pipe38 = 71,
	pipe_knife = 72,
	pipe_saw = 73,
	pipe_weight = 74,
	plank = 75,
	plantbandage = 76,
	platevest = 77,
	pole = 78,
	pole_knife = 79,
	pole_saw = 80,
	pole_weight = 81,
	poultice = 82,
	quiver = 83,
	rags = 84,
	rifle = 85,
	round38 = 86,
	round762 = 87,
	rubberboots = 88,
	rucksack = 89,
	saw = 90,
	shell12 = 91,
	sledge = 92,
	sling = 93,
	spade = 94,
	splint = 95,
	stick = 96,
	stone = 97,
	stoneaxe = 98,
	stonespear = 99,
	tape = 100,
	toecaps = 101,
	toolbelt = 102,
	torch = 103,
	tripline = 104,
	vinegar = 105,
	waders = 106,
	water = 107,
	weight = 108,
	wire = 109,
	wood = 110,
	woolhat = 111,
	woolhatlamp = 112,
	workcoat = 113,
	worn_gun12 = 114,
	worn_gun38 = 115,
	worn_rifle = 116,
	wovenpack = 117,
	wraps = 118,
	wrench = 119,
	fuel = 120,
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
