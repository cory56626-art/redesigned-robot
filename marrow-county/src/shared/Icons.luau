--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {}

Icons.SHEETS = { "rbxassetid://83181993644094", "rbxassetid://126065431824866" }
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
	clapper = 11,
	cloth = 12,
	cooked = 13,
	cord = 14,
	crackers = 15,
	crossbow = 16,
	crowbar = 17,
	deputyvest = 18,
	echotin = 19,
	emptytin = 20,
	feltboots = 21,
	fibre = 22,
	firejar = 23,
	flare = 24,
	flaregun = 25,
	food = 26,
	gauntlets = 27,
	gun12 = 28,
	gun38 = 29,
	haft = 30,
	haft_knife = 31,
	haft_saw = 32,
	haft_spikes = 33,
	haft_weight = 34,
	hammer = 35,
	handbell = 36,
	hardhat = 37,
	hardhatlamp = 38,
	hatchet = 39,
	headlamp = 40,
	hedger = 41,
	hide = 42,
	hidecoat = 43,
	hideleggings = 44,
	hockeyhelmet = 45,
	hockeyhelmetlamp = 46,
	ironpick = 47,
	knife = 48,
	lampoil = 49,
	leg = 50,
	leg_knife = 51,
	leg_saw = 52,
	leg_spikes = 53,
	leg_weight = 54,
	lever = 55,
	machete = 56,
	mallet = 57,
	meat = 58,
	mechanism = 59,
	medbox = 60,
	metal = 61,
	moss = 62,
	nailbomb = 63,
	nailgun = 64,
	nails = 65,
	oilskin = 66,
	ore = 67,
	parts_gun12 = 68,
	parts_gun38 = 69,
	parts_rifle = 70,
	pebbles = 71,
	pickaxe = 72,
	pipe = 73,
	pipe38 = 74,
	pipe_knife = 75,
	pipe_saw = 76,
	pipe_weight = 77,
	plank = 78,
	plantbandage = 79,
	platevest = 80,
	pole = 81,
	pole_knife = 82,
	pole_saw = 83,
	pole_weight = 84,
	poultice = 85,
	quiver = 86,
	rags = 87,
	reed = 88,
	rifle = 89,
	round38 = 90,
	round762 = 91,
	rubberboots = 92,
	rucksack = 93,
	saw = 94,
	shell12 = 95,
	sledge = 96,
	sling = 97,
	spade = 98,
	splint = 99,
	stick = 100,
	stone = 101,
	stoneaxe = 102,
	stonespear = 103,
	tape = 104,
	toecaps = 105,
	toolbelt = 106,
	torch = 107,
	tripline = 108,
	vinegar = 109,
	waders = 110,
	water = 111,
	weight = 112,
	wire = 113,
	wood = 114,
	woolhat = 115,
	woolhatlamp = 116,
	workcoat = 117,
	worn_gun12 = 118,
	worn_gun38 = 119,
	worn_rifle = 120,
	wovenpack = 121,
	wraps = 122,
	wrench = 123,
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
