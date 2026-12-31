--!strict
-- What's in the drawers. Each place is searched once; what it holds was decided when the county was left.
local Shared = game:GetService("ReplicatedStorage").Shared
local Hash = require(Shared.Hash)
local Terms = require(Shared.Terms)

export type Find = { name: string, count: number }

local Finds = require(script.Parent.Finds)
local Loot = {}

-- each entry: {weight, name, least, most}; "" is nothing at all
local POOLS: { [string]: { { any } } } = {
	scrap = { { 4, "" }, { 2, "rags", 1, 1 }, { 3, "nails", 3, 6 }, { 1, "tape", 1, 1 }, { 0.7, "wire", 1, 1 }, { 0.5, "weight", 1, 1 }, { 0.4, "pipe", 1, 1 } },
	kitchen = { { 1, "" }, { 4, "food", 1, 2 }, { 3, "water", 1, 1 }, { 1.5, "vinegar", 1, 1 }, { 1, "rags", 1, 1 }, { 0.7, "knife", 1, 1 }, { 1, "bottle", 1, 1 }, { 0.5, "lampoil", 1, 1 } },
	house = { { 2, "" }, { 3, "rags", 1, 2 }, { 1.5, "tape", 1, 1 }, { 1, "food", 1, 1 }, { 0.5, "leg", 1, 1 }, { 0.5, "weight", 1, 1 }, { 0.5, "crackers", 1, 1 }, { 0.6, "bottle", 1, 1 } },
	bedside = { { 2, "" }, { 0.5, "round38", 1, 3 }, { 2, "rags", 1, 1 }, { 1, "water", 1, 1 }, { 1, "medbox", 1, 1 } },
	bathroom = { { 3, "medbox", 1, 1 }, { 2, "rags", 1, 2 }, { 1, "water", 1, 1 } },
	hardware = { { 1, "" }, { 0.6, "shell12", 1, 2 }, { 5, "nails", 6, 14 }, { 2, "tape", 1, 1 }, { 1, "wrench", 1, 1 }, { 1.4, "wire", 1, 1 }, { 0.9, "saw", 1, 1 }, { 0.6, "haft", 1, 1 }, { 0.5, "pipe", 1, 1 }, { 1.2, "lampoil", 1, 1 } },
	car = { { 2, "water", 1, 1 }, { 2, "rags", 1, 1 }, { 1, "food", 1, 1 }, { 0.8, "flare", 1, 1 }, { 0.5, "shell12", 1, 2 }, { 0.4, "round762", 1, 2 }, { 0.5, "wire", 1, 1 }, { 0.6, "bottle", 1, 1 }, { 0.5, "crackers", 1, 1 } },
	-- the town's. Most of it's been gone through already
	till = { { 3, "" }, { 0.8, "round38", 2, 4 }, { 2, "rags", 1, 1 }, { 2, "tape", 1, 1 }, { 1, "nails", 4, 8 }, { 0.8, "crackers", 1, 1 } },
	shelf = { { 1.5, "" }, { 4, "food", 1, 2 }, { 3, "water", 1, 1 }, { 1, "vinegar", 1, 1 }, { 1, "bottle", 1, 2 } },
	leavings = { { 5, "" }, { 1, "food", 1, 1 }, { 1, "rags", 1, 1 }, { 1, "water", 1, 1 }, { 1.2, "bottle", 1, 1 } },
	larder = { { 2, "" }, { 4, "food", 1, 2 }, { 2, "water", 1, 1 }, { 1.5, "vinegar", 1, 1 }, { 0.5, "knife", 1, 1 }, { 0.8, "bottle", 1, 1 }, { 0.8, "lampoil", 1, 1 } },
	drug = { { 2.5, "" }, { 3, "rags", 1, 2 }, { 2, "medbox", 1, 1 }, { 1.5, "vinegar", 1, 1 }, { 1, "tape", 1, 1 } },
	nails = { { 1, "nails", 14, 24 } },
	tools = { { 2, "" }, { 2, "hammer", 1, 1 }, { 1.5, "wrench", 1, 1 }, { 1.5, "crowbar", 1, 1 }, { 1, "hatchet", 1, 1 }, { 2.5, "nails", 6, 12 }, { 1, "tape", 1, 1 }, { 1, "wire", 1, 1 }, { 0.9, "saw", 1, 1 }, { 0.7, "haft", 1, 1 }, { 0.6, "pipe", 1, 1 }, { 1, "lampoil", 1, 1 } },
	locker = { { 3, "" }, { 0.8, "shell12", 1, 3 }, { 1.5, "bat", 1, 1 }, { 2, "rags", 1, 1 }, { 1, "medbox", 1, 1 }, { 2, "tape", 1, 1 }, { 1, "crowbar", 1, 1 }, { 0.8, "knife", 1, 1 }, { 0.5, "pipe", 1, 1 }, { 0.7, "crackers", 1, 1 } },
	-- the harbour's. Nobody's been through most of it
	luggage = { { 1.5, "" }, { 3, "rags", 1, 2 }, { 1, "medbox", 1, 1 }, { 1.5, "food", 1, 1 }, { 1.5, "water", 1, 1 }, { 1, "tape", 1, 1 }, { 0.6, "crackers", 1, 1 } },
	tins = { { 1, "food", 2, 3 } },
	line = { { 3, "" }, { 3, "food", 1, 2 }, { 1, "rags", 1, 1 }, { 1.6, "knife", 1, 1 } },
	oilskins = { { 3, "" }, { 2, "rags", 1, 2 }, { 1, "tape", 1, 1 }, { 1, "water", 1, 1 } },
	bunk = { { 3, "" }, { 2, "rags", 1, 2 }, { 1, "water", 1, 1 }, { 1, "food", 1, 1 }, { 0.6, "medbox", 1, 1 }, { 0.5, "shell12", 1, 2 }, { 0.7, "bottle", 1, 1 } },
	hold = { { 2, "food", 1, 2 }, { 2, "vinegar", 1, 2 }, { 1, "rags", 1, 2 }, { 1.5, "flare", 1, 2 }, { 1.2, "lampoil", 1, 2 } },
	-- what comes in on the tide, what's caught up in the weed, and what somebody it brought in still had on them
	tide = { { 0.8, "" }, { 2, "food", 1, 2 }, { 2, "nails", 5, 12 }, { 2, "vinegar", 1, 1 }, { 1.5, "water", 1, 1 }, { 1.5, "tape", 1, 1 }, { 1, "rags", 1, 2 }, { 0.5, "medbox", 1, 1 }, { 2, "flare", 1, 1 }, { 1, "pole", 1, 1 }, { 1, "wire", 1, 1 }, { 0.6, "knife", 1, 1 } },
	weed = { { 5, "" }, { 1.5, "rags", 1, 1 }, { 1, "nails", 2, 5 }, { 0.8, "food", 1, 1 }, { 0.8, "flare", 1, 1 }, { 0.5, "tape", 1, 1 } },
	wrack = { { 2, "flare", 1, 2 }, { 2, "tape", 1, 1 }, { 1.5, "vinegar", 1, 1 }, { 1.5, "rags", 1, 2 }, { 1, "medbox", 1, 1 }, { 1, "food", 1, 1 }, { 0.8, "knife", 1, 1 }, { 0.8, "wire", 1, 1 } },
	-- somebody meant to come back for it
	stash = { { 3, "nails", 12, 24 }, { 2, "tape", 1, 2 }, { 2, "medbox", 1, 1 }, { 2, "flare", 1, 2 }, { 2, "food", 2, 3 }, { 1.5, "vinegar", 1, 2 }, { 1, "hatchet", 1, 1 }, { 1, "crowbar", 1, 1 }, { 1.6, "round38", 4, 8 }, { 1.6, "shell12", 2, 4 }, { 1.4, "round762", 2, 4 }, { 1, "wire", 1, 1 }, { 0.8, "saw", 1, 1 }, { 0.8, "knife", 1, 1 }, { 1, "crackers", 1, 2 }, { 1, "lampoil", 1, 1 }, { 0.5, "firejar", 1, 1 } },
	-- the gun room, once everybody who had a key had been
	armoury = { { 3, "round38", 3, 6 }, { 2.4, "shell12", 2, 3 }, { 2, "round762", 2, 4 } },
	desk = { { 4, "" }, { 0.8, "round38", 1, 3 }, { 2, "tape", 1, 1 }, { 1, "water", 1, 1 }, { 1, "food", 1, 1 }, { 1, "rags", 1, 1 } },
}

-- and what might be hanging up in there as well, or have been kicked off under it. That's a roll of its own, so whatever else
-- there is in it's no different: how likely, and then how likely each
local HUNG: { [string]: { chance: number, of: { { any } } } } = {
	house = { chance = 0.11, of = { { 3, "woolhat" }, { 1.5, "feltboots" }, { 1, "workcoat" }, { 1, "rubberboots" } } },
	bedside = { chance = 0.05, of = { { 1, "woolhat" } } },
	locker = { chance = 0.19, of = { { 2, "headlamp" }, { 2, "hardhat" }, { 2, "toecaps" }, { 1.5, "gauntlets" }, { 1, "chaps" }, { 1, "workcoat" }, { 0.4, "hockeyhelmet" }, { 0.8, "toolbelt" }, { 0.6, "sling" } } },
	tools = { chance = 0.2, of = { { 1.4, "headlamp" }, { 3, "gauntlets" }, { 1, "hardhat" }, { 1.3, "toolbelt" } } },
	hardware = { chance = 0.13, of = { { 2, "gauntlets" }, { 1, "rubberboots" }, { 1.3, "toolbelt" } } },
	oilskins = { chance = 0.5, of = { { 3, "oilskin" }, { 2, "rubberboots" }, { 1.2, "waders" } } },
	bunk = { chance = 0.17, of = { { 2, "woolhat" }, { 1, "workcoat" }, { 1, "feltboots" }, { 1, "rucksack" }, { 1, "sling" } } },
	luggage = { chance = 0.2, of = { { 2, "woolhat" }, { 1, "workcoat" }, { 0.5, "hockeyhelmet" }, { 2, "rucksack" } } },
	car = { chance = 0.09, of = { { 1, "workcoat" }, { 1, "woolhat" }, { 1, "rucksack" }, { 0.8, "sling" } } },
	stash = { chance = 0.14, of = { { 1, "toecaps" }, { 1, "hidecoat" }, { 1, "hockeyhelmet" }, { 1.2, "rucksack" }, { 1, "toolbelt" }, { 1, "sling" } } },
}
type Rolls = { [string]: { chance: number, of: { { any } } } }
local function hung(from: Rolls, pool: string, seed: number, roll: number): string?
	local x = from[pool]
	if not x or Hash.at(seed, roll) >= x.chance * Terms.k("find") then
		return nil
	end
	local total = 0
	for _, e in x.of do
		total += e[1]
	end
	local r = Hash.at(seed, roll + 1) * total
	for _, e in x.of do
		r -= e[1]
		if r <= 0 then
			return e[2]
		end
	end
	return nil
end

-- and something small that goes bang, that whoever it belonged to had put away. Another roll of its own
local ARMS: { [string]: { chance: number, of: { { any } } } } = {
	locker = { chance = 0.05, of = { { 2, "gun38" }, { 2, "pipe38" }, { 1, "flaregun" } } },
	stash = { chance = 0.2, of = { { 2, "gun38" }, { 2, "pipe38" }, { 1.5, "flaregun" }, { 1, "nailgun" } } },
	tools = { chance = 0.05, of = { { 2, "nailgun" }, { 1, "pipe38" } } },
	hardware = { chance = 0.03, of = { { 1, "nailgun" } } },
	hold = { chance = 0.08, of = { { 1, "flaregun" } } },
	wrack = { chance = 0.04, of = { { 1, "flaregun" } } },
}

-- and a can with something still in it. So's this
local CANS: Rolls = {
	hardware = { chance = 0.07, of = { { 1, "fuel" } } },
	tools = { chance = 0.08, of = { { 1, "fuel" } } },
	car = { chance = 0.07, of = { { 1, "fuel" } } },
	hold = { chance = 0.12, of = { { 1, "fuel" } } },
}

-- what's always where you'd expect it to be
local SURE: { [string]: { Find } } = {
	deputy = { { name = "round38", count = 5 } },
	toolbox = { { name = "hammer", count = 1 }, { name = "nails", count = 8 } },
}

function Loot.roll(pool: string, seed: number): { Find }
	if SURE[pool] then
		return SURE[pool]
	end
	local list = POOLS[pool]
	if not list then
		return {}
	end
	local out: { Find } = {}
	local total = 0
	for _, e in list do
		total += e[1]
	end
	-- where there's plenty there's another go at it, and it's worth more; where there isn't, somebody's been here first
	local find = Terms.k("find")
	local goes = if Hash.at(seed, 9) < 0.35 then 2 else 1
	if find > 1 and Hash.at(seed, 71) < find - 1 then
		goes += 1
	end
	for n = 1, goes do
		if find < 1 and Hash.at(seed, n, 72) >= find then
			continue
		end
		local r = Hash.at(seed, n, 1) * total
		for _, e in list do
			r -= e[1]
			if r <= 0 then
				local had = false
				for _, f in out do
					had = had or f.name == e[2]
				end
				if e[2] ~= "" and not had then
					local count = e[3] + math.floor(Hash.at(seed, n, 2) * (e[4] - e[3] + 1))
					table.insert(out, { name = e[2], count = if find > 1 and e[4] > 1 then math.ceil(count * (1 + (find - 1) * 0.6)) else count })
				end
				break
			end
		end
	end
	local extra = Finds.extra(pool,seed)
	if extra then table.insert(out,{name=extra,count=1}) end
	for _, name in { hung(HUNG, pool, seed, 31) or "", if extra then "" else hung(ARMS, pool, seed, 41) or "", hung(CANS, pool, seed, 51) or "" } do
		if name ~= "" then table.insert(out, { name = name, count = 1 }) end
	end
	return out
end

return Loot
