--!strict
-- How well a thing's made, and what's been bolted on to it. It hits harder and lasts longer the better it is, and there's
-- room on it for more. Both go wherever it goes in one short word: a figure (1 rough, 2 sound, 3 fine, 4 what the company
-- used to buy) and a letter for each part. Nothing at all is sound, and bare, which is what everything was before.
-- Nobody works any of this out for themselves: ask for the thing as it is now (Grades.item, Grades.gun) and read that.
local Craft = require(script.Parent.Craft)
local Guns = require(script.Parent.Guns)
local Items = require(script.Parent.Items)
local Hash = require(script.Parent.Hash)

type Cost = { { name: string, count: number } }
export type Part = {
	id: string, letter: string, label: string, says: string, -- one line, and it's the one that's read
	cost: Cost, secs: number, how: string,
}

local Grades = {
	NAMES = { "ROUGH", "SOUND", "FINE", "COMPANY" },
	COLOURS = { Color3.fromRGB(150, 152, 148), Color3.fromRGB(163, 192, 159), Color3.fromRGB(128, 184, 206), Color3.fromRGB(232, 176, 78) },
	ROOM = { 0, 1, 2, 3 }, -- how many parts it'll take
	HURT = { 0.9, 1, 1.12, 1.22 },
	LAST = { 0.75, 1, 1.35, 1.8 },
	RANK = { 0, 0, 3, 6 }, -- how good at making things you've to be, to make it that good
}
-- a gun's as strong as what's in it. What's better about a good one is where it goes
local GUN = { 0.95, 1, 1.05, 1.1 }
local STRAY = { 1.3, 1, 0.85, 0.7 }

local function cost(words: string): Cost
	local out: Cost = {}
	for name, n in string.gmatch(words, "(%w+) (%d+)") do
		table.insert(out, { name = name, count = tonumber(n) :: number })
	end
	return out
end

Grades.parts = {
	{ id = "wrap", letter = "w", label = "WRAPPED GRIP", says = "Takes less out of you.", cost = cost("cloth 1, cord 1"), secs = 4, how = "clean" },
	{ id = "band", letter = "b", label = "STEEL BAND", says = "Hits harder.", cost = cost("metal 1, nails 4"), secs = 5, how = "nail" },
	{ id = "edge", letter = "e", label = "STEEL EDGE", says = "Cuts deeper, and lasts.", cost = cost("metal 2"), secs = 6, how = "grind" },
	{ id = "collar", letter = "k", label = "STEEL COLLAR", says = "The head stays on longer.", cost = cost("metal 1, wire 1"), secs = 5, how = "nail" },
	{ id = "bar", letter = "c", label = "CROSSBAR", says = "Throws them further back.", cost = cost("metal 1, wire 1"), secs = 5, how = "nail" },
	{ id = "loop", letter = "l", label = "WRIST LOOP", says = "Blocking takes less out of you.", cost = cost("cord 1"), secs = 3, how = "clean" },
	{ id = "lamp", letter = "t", label = "TAPED LAMP", says = "Light, with both hands full.", cost = cost("metal 1, wire 1, tape 1"), secs = 5, how = "clean" },
	{ id = "string", letter = "s", label = "WAXED STRING", says = "It lasts half as long again.", cost = cost("cord 2"), secs = 4, how = "clean" },
	{ id = "pad", letter = "p", label = "PADDED STOCK", says = "Kicks less, shoves harder.", cost = cost("cloth 2, cord 1"), secs = 5, how = "clean" },
	{ id = "shells", letter = "o", label = "AMMO LOOPS", says = "Loads a quarter faster.", cost = cost("cloth 1, cord 1"), secs = 4, how = "clean" },
	{ id = "bead", letter = "d", label = "BRIGHT SIGHT", says = "Shoots straighter.", cost = cost("wire 1"), secs = 4, how = "grind" },
	{ id = "quiet", letter = "q", label = "SUPPRESSOR", says = "Quieter. It still carries.", cost = cost("emptytin 2, wire 1"), secs = 6, how = "clean" }, -- (Craft does the fitting of it)
} :: { Part }
Grades.by = {} :: { [string]: Part } -- by letter, and by name
for _, x in Grades.parts do
	Grades.by[x.letter], Grades.by[x.id] = x, x
end

-- What'll go on what ------------------------------------------------------------------------------------------------------------

-- Something you could make better. Not a bell, nor your own two hands, nor a gun that's past firing
function Grades.can(name: string): boolean
	local item = Items.all[name]
	return item ~= nil and item.kind == "tool" and not item.bell and (item.break_ ~= nil or item.gun ~= nil and not item.gun.fault)
end

local goes: { [string]: { Part } } = {}
function Grades.goes(name: string): { Part }
	local had = goes[name]
	if had then
		return had
	end
	local out: { Part } = {}
	local item = Items.all[name]
	if Grades.can(name) then
		local function add(id: string, if_: boolean?)
			if if_ then
				table.insert(out, Grades.by[id])
			end
		end
		local g = item.gun
		if g then
			local big = g.fore ~= nil
			add("quiet", name == "gun38")
			add("wrap", not big)
			add("bead", g.power == nil)
			add("lamp", big)
			add("pad", big)
			add("shells", big)
		elseif item.bow then
			add("wrap", true)
			add("string", true)
		else
			local cuts = item.blade > item.blunt
			add("collar", item.made ~= nil)
			add("bar", item.thrust)
			add("edge", cuts and not item.made and not item.thrust)
			add("band", not cuts and not item.made and not item.thrust)
			add("wrap", true)
			add("loop", item.second == nil)
			add("lamp", item.second ~= nil)
		end
	end
	goes[name] = out
	return out
end

-- The word --------------------------------------------------------------------------------------------------------------------

function Grades.read(kit: any): (number, string)
	if type(kit) ~= "string" then
		return 2, if kit == true then "q" else "" -- (true: it had a suppressor on it, from before there was anything else)
	end
	return math.clamp(tonumber(string.sub(kit, 1, 1)) or 2, 1, 4) // 1, string.sub(kit, 2)
end

function Grades.word(grade: number, letters: string): string?
	return if grade == 2 and letters == "" then nil else grade .. letters
end

-- Whatever that was, made sense of for one of these: nothing twice, and nothing that won't go on it
function Grades.sane(name: string, kit: any): string?
	if kit == nil or kit == false or not Grades.can(name) then
		return nil
	end
	local grade, letters = Grades.read(kit)
	local on = ""
	for _, x in Grades.goes(name) do
		if string.find(letters, x.letter, 1, true) then
			on ..= x.letter
		end
	end
	return Grades.word(grade, on)
end

-- How much room's been used. (A suppressor goes on the end, and takes up none)
function Grades.used(kit: any): number
	local _, letters = Grades.read(kit)
	return #letters - (if string.find(letters, "q", 1, true) then 1 else 0)
end

-- The same with that on it as well
function Grades.with(name: string, kit: any, id: string): string?
	local grade, letters = Grades.read(kit)
	return Grades.sane(name, grade .. letters .. Grades.by[id].letter)
end

-- What was on that and won't go on this: a bit of each of them, back
function Grades.left(kit: any, to: string?): Cost
	local out: Cost = {}
	for _, x in Grades.fitted(kit) do
		if not to or not table.find(Grades.goes(to), x) then
			table.insert(out, { name = x.cost[1].name, count = 1 })
		end
	end
	return out
end

function Grades.has(kit: any, id: string): boolean
	local _, letters = Grades.read(kit)
	return string.find(letters, Grades.by[id].letter, 1, true) ~= nil
end

function Grades.fitted(kit: any): { Part }
	local _, letters = Grades.read(kit)
	local out = {}
	for l in string.gmatch(letters, "%l") do
		if Grades.by[l] then
			table.insert(out, Grades.by[l])
		end
	end
	return out
end

-- "FINE AXE". Nobody says it's sound
function Grades.label(name: string, kit: any): string
	local item = Items.all[name]
	local said = if item then item.label else string.upper(name)
	local grade = Grades.read(kit)
	return if grade == 2 or not Grades.can(name) then said else Grades.NAMES[grade] .. " " .. said
end
-- What to write it in, if it's anything out of the ordinary
function Grades.colour(kit: any): Color3?
	local grade = Grades.read(kit)
	return if grade == 2 then nil else Grades.COLOURS[grade]
end
-- "Fine, with a steel band, wrapped grip.", for anybody who's asked. Nothing, if it's only sound
function Grades.says(kit: any): string
	local grade = Grades.read(kit)
	if type(kit) ~= "string" then
		return ""
	end
	local out = {}
	for _, x in Grades.fitted(kit) do
		table.insert(out, string.lower(x.label))
	end
	local said = ({ "Rough", "Sound", "Fine", "Company grade" })[grade]
	local last = if #out > 1 then " and " .. table.remove(out) :: string else ""
	return said .. (if #out > 0 then ", with " .. table.concat(out, ", ") .. last else "") .. ". "
end

-- What it is now -----------------------------------------------------------------------------------------------------------------

local items: { [string]: Items.Item } = {}
local guns: { [string]: Guns.Gun } = {}

function Grades.gun(name: string, kit: any): Guns.Gun?
	local g = Guns.all[name]
	local word = Grades.sane(name, kit)
	if not g or not word then
		return g
	end
	local key = name .. word
	local had = guns[key]
	if had then
		return had
	end
	local grade = Grades.read(word)
	local x = table.clone(g)
	x.kit = word
	x.damage *= GUN[grade]
	x.life *= Grades.LAST[grade]
	x.spread *= STRAY[grade]
	x.loose *= STRAY[grade] ^ 0.5
	x.fickle = if grade == 1 then (g.fickle or 0) + 0.015 elseif g.fickle then g.fickle * (if grade == 4 then 0.4 elseif grade == 3 then 0.7 else 1) else nil
	if Grades.has(word, "bead") then
		x.spread *= 0.75
		x.loose *= 0.75
	end
	if Grades.has(word, "wrap") or Grades.has(word, "pad") then
		x.kick = g.kick * 0.7
	end
	x.quick = if Grades.has(word, "shells") then 0.75 else nil
	guns[key] = x
	return x
end

function Grades.item(name: string, kit: any): Items.Item
	local item = Items.all[name] or Items.all.fists
	local word = Grades.sane(name, kit)
	if not word then
		return item
	end
	local key = name .. word
	local had = items[key]
	if had then
		return had
	end
	local grade = Grades.read(word)
	local x = table.clone(item)
	x.kit, x.hurt = word, Grades.HURT[grade]
	x.gun = Grades.gun(name, word)
	local band, edge = Grades.has(word, "band"), Grades.has(word, "edge")
	x.blunt *= Grades.HURT[grade] * (if band then 1.15 else 1)
	x.blade *= Grades.HURT[grade] * (if edge then 1.15 else 1)
	x.effort *= (if band then 1.05 else 1) * (if Grades.has(word, "wrap") then 0.85 else 1)
	if item.break_ then
		x.break_ = item.break_ * Grades.LAST[grade] * (if edge then 1.25 else 1) * (if Grades.has(word, "collar") or Grades.has(word, "string") then 1.5 else 1)
	end
	x.send = if Grades.has(word, "bar") then 1.4 elseif Grades.has(word, "pad") then 1.25 else nil
	x.holds = if Grades.has(word, "loop") or item.bow and Grades.has(word, "wrap") then 0.65 else nil
	x.lamp = Grades.has(word, "lamp") or nil
	items[key] = x
	return x
end

-- Making it better ----------------------------------------------------------------------------------------------------------------

-- Iron's beaten and ground, and wood's shaved and bound
local function wooden(item: Items.Item): boolean
	return item.bow == true or item.gun == nil and item.metal == 0 or item.name == "haft" or item.name == "crossbow"
end
local UP: { { iron: Cost, wood: Cost } } = {
	{ iron = cost("metal 1"), wood = cost("plank 1") },
	{ iron = cost("metal 3, cloth 1"), wood = cost("plank 2, cord 2") },
	{ iron = cost("metal 5, wire 2, cloth 1"), wood = cost("plank 4, cord 2, wire 1") },
}

local UP_SAYS = { "As good as most. Room for one part.", "Hits harder, lasts longer. Two parts.", "As good as it gets. Three parts." }

-- What could be done for that on a bench, over and above mending it: the next grade up, and then every part that'd go on, or
-- come off. rank: how good they are at making things. tray: there's a repair tray on this bench
function Grades.jobs(tool: Craft.Tool?, bag: Craft.Bag, rank: number, tray: boolean): { Craft.Job }
	local out: { Craft.Job } = {}
	if not tool or not Grades.can(tool.name) then
		return out
	end
	local item = Items.all[tool.name]
	local kit: any = Grades.sane(tool.name, tool.kit)
	local grade, letters = Grades.read(kit)
	local function job(j: any)
		j.gives, j.wear = tool.name, tool.wear
		if not j.why then
			for _, c in j.cost do
				if Items.have(bag, c.name) < c.count then
					j.why = "NO " .. Items.all[c.name].label
					break
				end
			end
		end
		j.ok = j.why == nil
		table.insert(out, j)
	end
	local up = UP[grade]
	if up then
		local need = Grades.RANK[grade + 1]
		job({
			id = "grade", verb = "MAKE IT " .. Grades.NAMES[grade + 1] .. (if grade == 3 then " GRADE" else ""), label = "", cost = if wooden(item) then up.wood else up.iron,
			says = UP_SAYS[grade], secs = 4 + 2 * grade, how = if wooden(item) then "saw" elseif item.gun then "clean" else "grind", kit = Grades.word(grade + 1, letters) or "",
			why = if rank < need then "NEEDS MAKING " .. need elseif grade == 3 and not tray then "NEEDS A REPAIR TRAY HERE" else nil,
		})
	end
	local full = Grades.used(kit) >= Grades.ROOM[grade]
	for _, x in Grades.goes(tool.name) do
		if x.id == "quiet" then
			continue -- (that's with the mending, where it's always been)
		elseif string.find(letters, x.letter, 1, true) then
			job({ id = x.id, verb = "TAKE OFF", label = x.label, cost = {}, secs = 2, how = "clean", kit = Grades.word(grade, (string.gsub(letters, x.letter, ""))) or "", off = true, says = "Makes room. You get a bit of it back.", back = { name = x.cost[1].name, count = 1 } })
		else
			job({ id = x.id, verb = x.label, label = "", cost = x.cost, secs = x.secs, how = x.how, kit = Grades.word(grade, letters .. x.letter) or "", says = x.says,
				why = if full then (if grade == 1 then "NO ROOM ON A ROUGH ONE" elseif grade == 4 then "NO ROOM. TAKE ONE OFF" else "NO ROOM. MAKE IT BETTER") else nil })
		end
	end
	return out
end

-- How good the first one you make is: rough, till you've made a few things; or sound, on anything you could call a bench
function Grades.first(name: string, rank: number, bench: boolean): string?
	return if rank < 1 and not bench and Grades.can(name) then "1" else nil
end

-- And how good one is that somebody left behind, which has nothing to do with you. roll: 0 to 1. rich: up the river, where
-- they'd one case each and took the best of what they had, it's three times as often that it's a good one
function Grades.found(name: string, roll: number, rich: boolean?): string?
	if not Grades.can(name) then
		return nil
	end
	if rich then
		return if roll < 0.05 then "1" elseif roll < 0.34 then nil elseif roll < 0.88 then "3" else "4"
	end
	return if roll < 0.2 then "1" elseif roll < 0.78 then nil elseif roll < 0.96 then "3" else "4"
end
-- the same one in the same place every time
function Grades.at(name: string, at: Vector3, rich: boolean?): string?
	return Grades.found(name, Hash.at(math.round(at.X * 4), math.round(at.Z * 4), 615), rich)
end

return Grades
