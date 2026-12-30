--!strict
-- What sort of a county it is: how many of them, how quick, how much there is to live on, what it costs you to die. Whoever
-- brings the county in says, a word at a time. In the middle of every one of them it's as it was before anybody asked.
-- The server settles it and writes it on the workspace, like the weather, so everyone's working from the same.
local Day = require(script.Parent.Day)

export type Row = { id: string, label: string, words: { string }, k: { number }, mid: number, note: string? }
export type Set = { [string]: number } -- by id: which of its words
export type Kind = { id: string, name: string, say: string, set: Set }

local LIST: { Row } = {
	{ id = "many", label = "How many there are", words = { "A handful", "Fewer", "Normal", "More", "Too many" }, k = { 0.5, 0.75, 1, 1.4, 2 }, mid = 3 },
	{ id = "quick", label = "How fast they are", words = { "Shamblers", "Slow", "Normal", "Quick", "Runners" }, k = { 0.6, 0.8, 1, 1.15, 1.35 }, mid = 3 },
	{ id = "hard", label = "How hard they hit", words = { "Softly", "Less", "Normal", "Hard", "Like a door" }, k = { 0.5, 0.75, 1, 1.35, 1.8 }, mid = 3 },
	{ id = "tough", label = "How much they can take", words = { "Rotten", "Less", "Normal", "More", "Like oak" }, k = { 0.6, 0.8, 1, 1.3, 1.7 }, mid = 3 },
	{ id = "keen", label = "How well they hear and see", words = { "Barely", "Badly", "Normal", "Well", "Everything" }, k = { 0.55, 0.78, 1, 1.18, 1.4 }, mid = 3 },
	{ id = "swell", label = "The seventh night", words = { "Never comes", "Gentle", "Normal", "Hard", "All of them" }, k = { 0, 0.6, 1, 1.4, 2 }, mid = 3 },
	{ id = "learn", label = "How they learn from you", words = { "They never do", "Slowly", "Every dawn", "Fast" }, k = { 0, 0.5, 1, 2 }, mid = 3 },
	{ id = "find", label = "How much you find", words = { "Bare shelves", "Slim", "Enough", "Plenty" }, k = { 0.5, 0.75, 1, 1.6 }, mid = 3 },
	{ id = "need", label = "Hunger, thirst and cold", words = { "Off", "Gentle", "Real", "Harsh" }, k = { 0, 0.5, 1, 1.6 }, mid = 3 },
	{ id = "day", label = "Length of a day", words = { "15 minutes", "23 minutes", "40 minutes", "An hour" }, k = { 15 / 23, 1, 40 / 23, 60 / 23 }, mid = 2, note = "Changes the next time you go in." },
	{ id = "death", label = "If you die", words = { "Keep your pack", "Drop your pack", "Lose the lot" }, k = { 0, 1, 2 }, mid = 2 },
}
-- how much quieter a thing it'll notice than it would have, for each of keen's words
local EARS = { 9, 4, 0, -2.5, -5 }

local Terms = { LIST = LIST, by = {} :: { [string]: Row }, MARROW = {} :: Set, now = {} :: Set, changed = Instance.new("BindableEvent") }
for _, r in LIST do
	Terms.by[r.id], Terms.MARROW[r.id] = r, r.mid
end

local KINDS: { Kind } = {
	{ id = "sunday", name = "Sunday drive", say = "Explore, build and take your time. Good for younger friends and first games.", set = { many = 2, quick = 2, hard = 2, tough = 2, keen = 2, swell = 2, learn = 2, find = 4, need = 2, day = 3, death = 1 } },
	{ id = "marrow", name = "Marrow", say = "The way it's meant to be. Tense, fair, worth staying in every night for.", set = Terms.MARROW },
	{ id = "listens", name = "It listens", say = "They're quick, they're many, and they've read your report.", set = { many = 4, quick = 4, hard = 4, tough = 3, keen = 4, swell = 4, learn = 4, find = 2, need = 4, day = 2, death = 2 } },
}
Terms.KINDS = KINDS

-- Whatever it's come out of (a save, somebody else's screen, the workspace), made whole. Anything missing is as it was
function Terms.read(x: any): Set
	local out = table.clone(Terms.MARROW)
	local from: { [string]: any } = {}
	if type(x) == "string" then
		for id, n in string.gmatch(string.sub(x, 1, 240), "(%a+)(%d+)") do
			from[id] = tonumber(n)
		end
	elseif type(x) == "table" then
		from = x
	end
	for _, r in LIST do
		local n = from[r.id]
		if type(n) == "number" and n == n then
			out[r.id] = math.clamp(math.floor(n + 0.5), 1, #r.words)
		end
	end
	if from.swell == nil then
		-- (from before there was one: if it was one of the three, it still is)
		for _, k in KINDS do
			local was = table.clone(k.set)
			was.swell = out.swell
			if Terms.same(was, out) then
				return table.clone(k.set)
			end
		end
	end
	return out
end

-- and as something short enough to send
function Terms.write(set: Set): string
	local out = {}
	for _, r in LIST do
		table.insert(out, r.id .. (set[r.id] or r.mid))
	end
	return table.concat(out, " ")
end

function Terms.same(a: Set, b: Set): boolean
	for _, r in LIST do
		if (a[r.id] or r.mid) ~= (b[r.id] or r.mid) then
			return false
		end
	end
	return true
end

-- Which of the three it is, or nil if somebody's been at it
function Terms.kind(set: Set): Kind?
	for _, k in KINDS do
		if Terms.same(k.set, set) then
			return k
		end
	end
	return nil
end

function Terms.name(set: Set): string
	local k = Terms.kind(set)
	return if k then k.name else "Your own"
end

-- how much of it there is, as things stand (or for some other lot of terms)
function Terms.k(id: string, set: Set?): number
	local r = Terms.by[id]
	return r.k[(set or Terms.now)[id] or r.mid]
end

function Terms.ears(): number
	return EARS[Terms.now.keen or 3]
end

-- (server) That's how it's to be. fresh: the county's only just being opened, so the clock can be a different length
function Terms.settle(set: Set, fresh: boolean?)
	workspace:SetAttribute("Terms", Terms.write(set))
	if fresh then
		workspace:SetAttribute("Long", Terms.k("day", set))
	end
end

Terms.now = table.clone(Terms.MARROW)
if workspace then
	local function look()
		Terms.now = Terms.read(workspace:GetAttribute("Terms"))
		Terms.changed:Fire()
	end
	look()
	workspace:GetAttributeChangedSignal("Terms"):Connect(look)
	local function long()
		local k = workspace:GetAttribute("Long")
		Day.stretch(if type(k) == "number" then k else 1)
	end
	long()
	workspace:GetAttributeChangedSignal("Long"):Connect(long)
end

return Terms
