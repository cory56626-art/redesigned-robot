--!strict
-- Written by assets/icons/sheet.py: a picture of everything that can be carried, and of whoever's carrying it.
local Icons = {}

Icons.SHEETS = { "rbxassetid://76448715610891", "rbxassetid://139497155881983" }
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
	food = 22,
	gauntlets = 23,
	gun12 = 24,
	gun38 = 25,
	haft = 26,
	haft_knife = 27,
	haft_saw = 28,
	haft_spikes = 29,
	haft_weight = 30,
	hammer = 31,
	hardhat = 32,
	hatchet = 33,
	hedger = 34,
	hide = 35,
	hidecoat = 36,
	hideleggings = 37,
	hockeyhelmet = 38,
	ironpick = 39,
	knife = 40,
	lampoil = 41,
	leg = 42,
	leg_knife = 43,
	leg_saw = 44,
	leg_spikes = 45,
	leg_weight = 46,
	machete = 47,
	mallet = 48,
	meat = 49,
	mechanism = 50,
	medbox = 51,
	metal = 52,
	moss = 53,
	nailbomb = 54,
	nails = 55,
	oilskin = 56,
	ore = 57,
	parts_gun12 = 58,
	parts_gun38 = 59,
	parts_rifle = 60,
	pebbles = 61,
	pickaxe = 62,
	pipe = 63,
	pipe_knife = 64,
	pipe_saw = 65,
	pipe_weight = 66,
	plank = 67,
	plantbandage = 68,
	platevest = 69,
	pole = 70,
	pole_knife = 71,
	pole_saw = 72,
	pole_weight = 73,
	poultice = 74,
	quiver = 75,
	rags = 76,
	rifle = 77,
	round38 = 78,
	round762 = 79,
	rubberboots = 80,
	rucksack = 81,
	saw = 82,
	shell12 = 83,
	sledge = 84,
	sling = 85,
	spade = 86,
	splint = 87,
	stick = 88,
	stone = 89,
	stoneaxe = 90,
	stonespear = 91,
	tape = 92,
	toecaps = 93,
	toolbelt = 94,
	torch = 95,
	tripline = 96,
	vinegar = 97,
	waders = 98,
	water = 99,
	weight = 100,
	wire = 101,
	wood = 102,
	woolhat = 103,
	workcoat = 104,
	worn_gun12 = 105,
	worn_gun38 = 106,
	worn_rifle = 107,
	wovenpack = 108,
	wraps = 109,
	wrench = 110,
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
