--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {}

Icons.SHEETS = { "rbxassetid://77252553437679", "rbxassetid://135296948711794" }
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
	echotin = 18,
	emptytin = 19,
	feltboots = 20,
	fibre = 21,
	firejar = 22,
	flare = 23,
	flaregun = 24,
	food = 25,
	gauntlets = 26,
	gun12 = 27,
	gun38 = 28,
	haft = 29,
	haft_knife = 30,
	haft_saw = 31,
	haft_spikes = 32,
	haft_weight = 33,
	hammer = 34,
	hardhat = 35,
	hardhatlamp = 36,
	hatchet = 37,
	headlamp = 38,
	hedger = 39,
	hide = 40,
	hidecoat = 41,
	hideleggings = 42,
	hockeyhelmet = 43,
	hockeyhelmetlamp = 44,
	ironpick = 45,
	knife = 46,
	lampoil = 47,
	leg = 48,
	leg_knife = 49,
	leg_saw = 50,
	leg_spikes = 51,
	leg_weight = 52,
	lever = 53,
	machete = 54,
	mallet = 55,
	meat = 56,
	mechanism = 57,
	medbox = 58,
	metal = 59,
	moss = 60,
	nailbomb = 61,
	nailgun = 62,
	nails = 63,
	oilskin = 64,
	ore = 65,
	parts_gun12 = 66,
	parts_gun38 = 67,
	parts_rifle = 68,
	pebbles = 69,
	pickaxe = 70,
	pipe = 71,
	pipe38 = 72,
	pipe_knife = 73,
	pipe_saw = 74,
	pipe_weight = 75,
	plank = 76,
	plantbandage = 77,
	platevest = 78,
	pole = 79,
	pole_knife = 80,
	pole_saw = 81,
	pole_weight = 82,
	poultice = 83,
	quiver = 84,
	rags = 85,
	reed = 86,
	rifle = 87,
	round38 = 88,
	round762 = 89,
	rubberboots = 90,
	rucksack = 91,
	saw = 92,
	shell12 = 93,
	sledge = 94,
	sling = 95,
	spade = 96,
	splint = 97,
	stick = 98,
	stone = 99,
	stoneaxe = 100,
	stonespear = 101,
	tape = 102,
	toecaps = 103,
	toolbelt = 104,
	torch = 105,
	tripline = 106,
	vinegar = 107,
	waders = 108,
	water = 109,
	weight = 110,
	wire = 111,
	wood = 112,
	woolhat = 113,
	woolhatlamp = 114,
	workcoat = 115,
	worn_gun12 = 116,
	worn_gun38 = 117,
	worn_rifle = 118,
	wovenpack = 119,
	wraps = 120,
	wrench = 121,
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
