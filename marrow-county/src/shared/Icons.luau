--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {}

Icons.SHEETS = { "rbxassetid://124986023936688", "rbxassetid://135336699213859" }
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
	hatchet = 35,
	hedger = 36,
	hide = 37,
	hidecoat = 38,
	hideleggings = 39,
	hockeyhelmet = 40,
	ironpick = 41,
	knife = 42,
	lampoil = 43,
	leg = 44,
	leg_knife = 45,
	leg_saw = 46,
	leg_spikes = 47,
	leg_weight = 48,
	lever = 49,
	machete = 50,
	mallet = 51,
	meat = 52,
	mechanism = 53,
	medbox = 54,
	metal = 55,
	moss = 56,
	nailbomb = 57,
	nailgun = 58,
	nails = 59,
	oilskin = 60,
	ore = 61,
	parts_gun12 = 62,
	parts_gun38 = 63,
	parts_rifle = 64,
	pebbles = 65,
	pickaxe = 66,
	pipe = 67,
	pipe38 = 68,
	pipe_knife = 69,
	pipe_saw = 70,
	pipe_weight = 71,
	plank = 72,
	plantbandage = 73,
	platevest = 74,
	pole = 75,
	pole_knife = 76,
	pole_saw = 77,
	pole_weight = 78,
	poultice = 79,
	quiver = 80,
	rags = 81,
	rifle = 82,
	round38 = 83,
	round762 = 84,
	rubberboots = 85,
	rucksack = 86,
	saw = 87,
	shell12 = 88,
	sledge = 89,
	sling = 90,
	spade = 91,
	splint = 92,
	stick = 93,
	stone = 94,
	stoneaxe = 95,
	stonespear = 96,
	tape = 97,
	toecaps = 98,
	toolbelt = 99,
	torch = 100,
	tripline = 101,
	vinegar = 102,
	waders = 103,
	water = 104,
	weight = 105,
	wire = 106,
	wood = 107,
	woolhat = 108,
	workcoat = 109,
	worn_gun12 = 110,
	worn_gun38 = 111,
	worn_rifle = 112,
	wovenpack = 113,
	wraps = 114,
	wrench = 115,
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
