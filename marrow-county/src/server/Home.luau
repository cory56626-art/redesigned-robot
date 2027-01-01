--!strict
-- What's yours, and what's been used up: how the county is written onto somebody's page, how it's put back the way they
-- left it, and the chest in every house they've kept.
--
-- The county on a server is the first one in's. Whatever houses the others have kept are added to it as they arrive. What
-- you take away is your own houses, and the ones that were sealed while you were there to help.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Look = require(Shared.EquipmentLook)
local Bolted = require(Shared.Bolted)
local County = require(Shared.County)
local Craft = require(Shared.Craft)
local Grades = require(Shared.Grades)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Plans = require(Shared.Plans)
local Day = require(Shared.Day)
local Swell = require(Shared.Swell)
local Terms = require(Shared.Terms)
local Coroner = require(script.Parent.Coroner)
local Director = require(script.Parent.Director)
local Finds = require(script.Parent.Finds)
local Mine = require(script.Parent.Mine)
local Logging = require(script.Parent.Logging)
local Hollows = require(script.Parent.Hollows)
local Openings = require(script.Parent.Openings)
local Packs = require(script.Parent.Packs)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)
local World = require(script.Parent.World)
local Workshop = require(script.Parent.Workshop)

local Home = {
	trying = {} :: { [Player]: boolean }, -- who's only up the river to see whether it works (Crossing)
	terms = nil :: Terms.Set?, -- what sort of county whoever's about to open it has asked for (Lobby)
	onFill = nil :: ((Player, Save.Page) -> ())?,
	onArrive = nil :: ((Player, Save.Page) -> ())?,
	-- What furniture's been taken apart, and on which day; and that it had been (Stripping)
	-- Something's been put down out in the boat: whether that's the end of it, and if not how many there are still to put
	-- down and where (Boat)
	stow = nil :: ((Vector3, string, number, number?, number?, any) -> (boolean, number, Vector3))?,
	strips = nil :: (() -> { [string]: number })?, stripped = nil :: (({ [string]: any }?) -> ())?,
	-- What's living in the walls of a house. Lodgers fills these in: what to write down about it, how it's put back, that
	-- they'd been rid of it already and on which day, and whether there's one anywhere
	lodger = {
		describe = function(_id: number): any
			return nil
		end,
		restore = function(_id: number, _x: any, _whole: boolean) end,
		rid = function(_id: number, _day: number) end,
		any = function(): boolean
			return false
		end,
	},
}

local UP = Vector3.yAxis
local TOOLS = 8 -- as many as a chest holds
local MOST = 4 -- and of anything else, this many times what a pocket does
local LAND = County.land()
local AGAIN = 3 -- days before there's anything more to be had up the river, where you've been through it
local QUAY = { 470, 7, 262, 0 } -- where anybody who stops playing up there will find they are: on the quay at the Slip
local RETURN = 2 -- days before a drawer might have something in it again

-- people are known by their UserId here, so that somebody who drops out and comes back is still who they were
local owner: number? = nil -- whose county this is
local whose: { [number]: { [number]: boolean } } = {} -- the houses that are kept, and who each of them belongs to
local came: { [Player]: { mine: number, here: number } } = {} -- what day it was for them when they came, and here
local gone: { [string]: number } = {} -- everything searched or taken, and on which day
local marks: { [string]: BasePart } = {} -- every drawer, and everything that was lying about to begin with
local nameOf: { [BasePart]: string } = {}
local again: { [BasePart]: number } = {} -- drawers that have been filled since, and when
local robbed: { [Player]: boolean } = {} -- whose chest something's been in, till they next lift the lid
local trying = Home.trying
local byName: { [string]: number } = {}
for id, plan in Plans do
	byName[plan.name] = id
end

-- Things lying about -----------------------------------------------------------------------------------------------------

function Home.lay(name: string, at: Vector3, count: number, wear: number?, load: number?, kit: any, droppedBy: Player?): BasePart
	if Home.stow then
		-- (out in the boat there's nowhere to put anything down)
		local done, left, to = Home.stow(at, name, count, wear, load, kit)
		if done then
			return nil :: any
		end
		count, at = left, to
	end
	local mesh = Items.all[name].mesh or name
	local p = World.item(mesh, CFrame.new(at), count)
	if droppedBy then p:SetAttribute("DroppedBy", droppedBy.UserId) end
	local on = Grades.sane(name, kit)
	p:SetAttribute("Kit", on)
	if Items.all[name].gun then
		-- on one side or the other
		p.CFrame = CFrame.new(at + Vector3.new(0, p.Size.X / 2 + 0.01, 0)) * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.Angles(0, 0, if math.random() < 0.5 then math.pi / 2 else -math.pi / 2)
		Look.finish(p,name)
		Look.trim(p,name,Items.all[name].gun.whole)
		Bolted.put(p, name, on)
		p:SetAttribute("Item", name)
		p:SetAttribute("Wear", wear or 1)
		p:SetAttribute("Load", load or 0)
		return p
	end
	Look.finish(p,name)
	local tall = p.Size.Y > math.max(p.Size.X, p.Size.Z) * 1.2 and Items.all[name].kind ~= "supply"
	p.CFrame = if tall then CFrame.new(at + Vector3.new(0, p.Size.Z / 2 + 0.03, 0)) * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.Angles(math.pi / 2, 0, 0) else CFrame.new(at + Vector3.new(0, p.Size.Y / 2, 0)) * CFrame.Angles(0, math.random() * 6.28, 0)
	Bolted.put(p, name, on) -- (once it's lying where it's going to lie)
	p:SetAttribute("Item", name)
	p:SetAttribute("Wear", wear or 1)
	if name == "moss" or name == "poultice" or name == "plantbandage" then p.Color = Color3.fromRGB(118,147,72) end
	if name=="backedbow" then p:SetAttribute("Load",load or 0) end
	if Items.all[name].made then
		p:SetAttribute("Load", load or 2)
		Craft.dress(p, name, load, (ReplicatedStorage :: any).Kit.Props)
	end
	return p
end

Packs.lay = function(w: Outfit.Worn, at: Vector3, by: Player)
	Home.lay(w.name, at, 1, w.wear, nil, nil, by)
end

-- everything that could be picked up
function Home.lying(f: (p: BasePart, item: string, count: number) -> ())
	for _, x in CollectionService:GetTagged("Use") do
		if x:IsA("BasePart") and x:GetAttribute("Use") == "take" and x:IsDescendantOf(workspace) then
			f(x, (x:GetAttribute("Item") or "") :: string, (x:GetAttribute("Count") or 1) :: number)
		end
	end
end

function Home.start()
	-- The faded bundles sit on top of the furniture. Their fixed positions
	-- are marked and spent like other pickups, independently of searches.
	for _,x in CollectionService:GetTagged("Use") do
		if x:IsA("BasePart") and (x.Name=="dresser" or x.Name=="nightstand") then
			local clothes = World.item("rags",x.CFrame*CFrame.new(-x.Size.X*.22,x.Size.Y/2+.1,0),2)
			clothes.Color=Color3.fromRGB(96,117,133)
			clothes:SetAttribute("Item","cloth")
			clothes:SetAttribute("Clothes",true)
		end
	end
	-- named for where it was, so that it's the same one in every county
	local harlan = World.houses[byName.harlan or 0]
	local farm = if harlan then harlan.Position else Vector3.one * 1e5 -- (and there's none of that at Ellery)
	for _, x in CollectionService:GetTagged("Use") do
		if x:IsA("BasePart") then
			local at = x.Position * 2
			local name = string.format("%d,%d,%d", math.round(at.X), math.round(at.Y), math.round(at.Z))
			marks[name], nameOf[x] = x, name
			-- (some of what's been left behind was better made than the rest. What's at the farm is what it always was)
			local item = x:GetAttribute("Item")
			if x:GetAttribute("Use") == "take" and type(item) == "string" and (x.Position - farm).Magnitude > 170 then
				local kit = Grades.at(item, x.Position, LAND == "ellery")
				x:SetAttribute("Kit", kit)
				Bolted.put(x, item, kit)
			end
		end
	end
	Save.fill = Home.fill;
	(Director.sealed :: BindableEvent).Event:Connect(function(id: number)
		for player in came do
			Home.owns(id, player)
		end
		Save.soon()
	end);
	(Director.dawn :: BindableEvent).Event:Connect(function(day: number)
		Home.refill(day)
		Save.soon()
	end)
end

-- Somebody has been by while you were out, and put something in your hand
local SCRAP = { "spade", "wrench", "bat", "machete" }
function Home.scrap(p: People.Person)
	People.give(p, SCRAP[p.deaths % #SCRAP + 1], 1, 0.4)
end

function Home.owns(id: number, player: Player)
	local w = whose[id] or {}
	w[player.UserId] = true
	whose[id] = w
end

-- That's been emptied, or taken
function Home.spent(x: BasePart)
	local name = nameOf[x]
	if name then
		gone[name] = Director.day
	end
end

-- Somebody's been through that wall
function Home.broken(p: Hollows.Place)
	gone[string.format("wall %s %d", Plans[p.house].name, p.n)] = Director.day
end

-- And that's the end of what was living in there
function Home.vacant(house: number)
	gone["guest " .. Plans[house].name] = Director.day
end

-- which of the things it might hold it holds today
function Home.seed(x: BasePart): number
	local at = x.Position
	return math.floor(math.abs(at.X * 73 + at.Z * 179 + at.Y * 7)) + 5 + (again[x] or 0) * 7919
end

-- Other people are living on this county too: a drawer you emptied has something in it again, some days, if it isn't yours
function Home.refill(day: number)
	for name, when in gone do
		local x = marks[name]
		if x and x.Parent and x:GetAttribute("Searched") and day - when >= RETURN and math.random() < 0.4 and People.clear(x.Position) > 45 then
			local house = Nav.cell(x.Position) // 100
			local h = Director.houses[house]
			if not h or h.state ~= "sealed" then
				x:SetAttribute("Searched", nil)
				again[x] = day
				gone[name] = nil
			end
		end
	end
end

-- Written down -----------------------------------------------------------------------------------------------------------------

local function two(x: number): number
	return math.round(x * 100) / 100
end

-- Recovery can exceed the normal deposit limit, as when a lodger returns
-- stolen goods. The chest can always be emptied, one free slot at a time.
local function recover(player: Player, page: Save.Page)
	local c = page.chest
	Home.lying(function(x, name, n)
		if x:GetAttribute("DroppedBy") ~= player.UserId then return end
		local keepers = whose[Nav.cell(x.Position) // 100]
		if not keepers or not keepers[player.UserId] then return end
		if Items.all[name].kind == "tool" then
			table.insert(c.tools, People.row(0, People.tool(name, (x:GetAttribute("Wear") or 1) :: number, x:GetAttribute("Load") :: number?, x:GetAttribute("Kit"))))
		elseif Items.all[name].kind == "wear" then
			c.clothes = c.clothes or {}
			table.insert(c.clothes :: { any }, { name, x:GetAttribute("Wear") or 1 } :: { any })
		else
			c.counts[name] = (c.counts[name] or 0) + n
		end
		CollectionService:RemoveTag(x, "Use")
		x:Destroy()
	end)
end

local function sore(p: People.Person): { [string]: number }?
	local out = {}
	for at, n in p.hurts do
		out[at] = if n >= 1 then math.round(n) else nil
	end
	return if next(out) then out else nil
end

local function house(id: number, player: Player): any
	local frame = World.houses[id]
	local things = {}
	Home.lying(function(x, item, count)
		local by = x:GetAttribute("DroppedBy")
		if by and by ~= player.UserId then return end
		if #things < 60 and Items.all[item] and Nav.cell(x.Position) // 100 == id then
			local at = frame:ToObjectSpace(x.CFrame)
			local rx, ry, rz = at:ToOrientation()
			table.insert(things, { item, count, two((x:GetAttribute("Wear") or 1) :: number), two(at.X), two(at.Y), two(at.Z), two(rx), two(ry), two(rz), x:GetAttribute("Load") or 0, x:GetAttribute("Kit") or false, by, x:GetAttribute("Clothes") } :: { any })
		end
	end)
	return { ways = Openings.describe(id), things = things, guns = true, worn = true, late = true, walls = Hollows.describe(id), guest = Home.lodger.describe(id) }
end

-- everything that's been had out of the place, and who was lying in wait in it and isn't now
local function gone_(): { [string]: number }
	local all = table.clone(gone)
	for name, day in Director.laid() do
		all[name] = day
	end
	return all
end

-- There's been one of those nights at home, and nobody in for it. It'll keep
local function missed(page: Save.Page)
	local c = (page :: any).since
	if Terms.k("swell") <= 0 or type(c) ~= "number" then
		return
	end
	local now = (page.day - 1) * 24 + page.hour
	local n = (page.day // Swell.EVERY)
	local over = (n * Swell.EVERY - 1) * 24 + Swell.LAST + 0.4
	if over > now then
		n -= 1
		over -= Swell.EVERY * 24
	end
	if n >= 1 and over > c then
		page.owed = { n = n }
	end
end

function Home.fill(player: Player, page: Save.Page, closing: boolean?)
	if Director.began == 0 then
		return
	end
	local c = came[player]
	if not c then
		return -- never got as far as coming in
	end
	if closing then recover(player, page) end
	page.day, page.hour = c.mine + Director.day - c.here, two(Director.hour)
	for id, w in whose do
		if w[player.UserId] then
			page.kept[Plans[id].name] = house(id, player)
		end
	end
	if LAND ~= "coast" then
		if owner == player.UserId then
			-- what there is of the Coast on the page is none of this county's business
			local all = gone_()
			page.lands = page.lands or {};
			(page.lands :: any)[LAND] = { gone = all, equipment = Finds.describe(), stripped = if Home.strips then Home.strips() else {}, seen = page.day }
			page.fittings, page.learnt = Workshop.describe(), Coroner.page()
		end
		missed(page)
	elseif owner == player.UserId then
		local on = workspace:GetAttribute("OwedOn")
		page.owed = if type(on) == "number" and Director.night() <= on then { on = on, n = workspace:GetAttribute("Owed") :: number } else nil
		page.timber = Logging.describe()
		page.mining = Mine.describe()
		page.fittings = Workshop.describe()
		page.equipment = Finds.describe()
		page.gone = table.clone(gone)
		for name, day in Director.laid() do
			page.gone[name] = day
		end
		page.learnt = Coroner.page()
		if Home.strips then
			page.stripped = Home.strips()
		end
	end
	local p = People.all[player]
	if p and p.alive then
		local tools = {}
		for i, t in p.slots do
			table.insert(tools, People.row(i, t))
		end
		page.outfit, page.spare = Outfit.keep(p.outfit), Outfit.fold(p.spare)
		page.bag, page.hand = { tools = tools, counts = table.clone(p.counts) }, p.hand
		page.body = { hp = math.max(math.round(p.hp), 25), bleed = two(p.bleed), food = two(p.food), water = two(p.water), ankle = two(p.ankle), arm = two(p.arm), set = if p.set > 0 then math.max(0.001, math.floor(p.set * 1000 + 0.5) / 1000) else nil, hurts = sore(p), cut = p.cut }
		local _, yaw = p.root.CFrame:ToOrientation()
		page.place = if LAND ~= "coast" then (if trying[player] then page.place else table.clone(QUAY)) elseif p.down or p.aboard then nil else { two(p.pos.X), two(p.pos.Y), two(p.pos.Z), two(yaw) }
	elseif p and p.keeps then
		-- on the floor, but it's all still theirs when they come round
		local tools = {}
		for i, t in p.slots do
			table.insert(tools, People.row(i, t))
		end
		page.outfit, page.spare = Outfit.keep(p.outfit), Outfit.fold(p.spare)
		page.bag, page.hand = { tools = tools, counts = table.clone(p.counts) }, p.hand
		page.body, page.place = nil, if LAND ~= "coast" then table.clone(QUAY) else nil
	elseif p then
		-- what they had is walking about without them
		page.bag, page.body, page.place, page.outfit, page.spare = nil, nil, if LAND ~= "coast" then table.clone(QUAY) else nil, nil, nil
	end
	Packs.fill(player, page, closing)
	if Home.onFill then
		Home.onFill(player, page)
	end
end

-- And put back ------------------------------------------------------------------------------------------------------------------

local function armed(name: string): boolean
	local item = Items.all[name]
	return item ~= nil and (item.gun ~= nil or name == "round38" or name == "shell12" or name == "round762")
end

-- One of their houses. whole: nobody's been here before them, so it's exactly as they left it, not as it was drawn
local function settle(id: number, x: any, whole: boolean): boolean
	if not Director.keep(id) then
		return false
	end
	if type(x) ~= "table" then
		return true
	end
	if type(x.ways) == "table" then
		Openings.restore(id, x.ways, whole)
	end
	if type(x.walls) == "table" then
		for _, n in x.walls do
			Hollows.restore(id, n)
		end
	end
	Home.lodger.restore(id, if type(x.walls) == "table" then x.guest or false else nil, whole)
	if type(x.things) == "table" then
		if whole then
			Home.lying(function(y, item)
				-- (kept since before there were any guns in the county: then the one that hangs here's still hanging)
				-- (and the same for the coat on the hook, from before anybody could put one on)
				local worn = Items.all[item] ~= nil and Items.all[item].kind == "wear"
				if Nav.cell(y.Position) // 100 == id and (x.guns or not armed(item)) and (x.worn or not worn) and (x.late or not y:GetAttribute("Late")) then
					CollectionService:RemoveTag(y, "Use")
					y:Destroy()
				end
			end)
		end
		for _, t in x.things do
			local item = Items.all[t[1]]
			if item then
				local y = World.item(item.mesh or t[1], World.houses[id] * CFrame.new(t[4], t[5], t[6]) * CFrame.fromOrientation(t[7], t[8], t[9]), t[2])
				y:SetAttribute("Item", t[1])
				y:SetAttribute("Wear", t[3])
				y:SetAttribute("Load", t[10])
				local on = Grades.sane(t[1], t[11])
				y:SetAttribute("Kit", on)
				Bolted.put(y, t[1], on)
				y:SetAttribute("DroppedBy", t[12])
				Look.finish(y,t[1])
				if item.gun then Look.trim(y,t[1],item.gun.whole) end
				if t[13] then y:SetAttribute("Clothes",true) end
			end
		end
	end
	return true
end

-- Is it still somewhere you could stand?
local function standing(x: { number }): CFrame?
	local at = Vector3.new(x[1], x[2], x[3])
	local hit = workspace:Raycast(at + UP * 3, UP * -6)
	if not hit or math.abs(hit.Position.Y - at.Y) > 1.6 or Land.outside(at.X, at.Z) > 0 or People.clearance(at) < 24 then
		return nil
	end
	return CFrame.new(at.X, hit.Position.Y, at.Z) * CFrame.Angles(0, x[4] or 0, 0)
end

-- One of those nights came and they weren't here for it: so it's the next one that they are. (Unless that's one already)
local function owing(player: Player, x: { on: number?, n: number })
	local night = Director.night()
	local on = x.on or (if Swell.late(Director.hour) > Swell.FIRST - 2 then night + 1 else night)
	if Terms.k("swell") <= 0 or on < night or Swell.number(on) then
		return
	end
	workspace:SetAttribute("Owed", x.n)
	workspace:SetAttribute("OwedOn", on)
	task.delay(8, function()
		Net.Tell:FireClient(player, "owed", on == Director.day and Director.hour > 5)
	end)
end

-- Somebody's come in. The first of them brings the county with them
function Home.arrive(player: Player, page: Save.Page)
	local begun = Save.begun(page)
	local whole = Director.began == 0
	if whole then
		owner = player.UserId
		-- what sort of county: as they've just asked for it, or as it was
		local set = Home.terms or Terms.read(page.terms)
		Terms.settle(set, true)
		Terms.now, Home.terms = set, nil
		Day.stretch(Terms.k("day", set)) -- (without waiting for the workspace to say so)
		page.terms = Terms.write(set)
		Workshop.restore(if begun then page.fittings else nil)
		local was: any = page
		if LAND ~= "coast" then
			was = (page.lands or {})[LAND] or { gone = {}, stripped = {} }
			if page.day - (was.seen or 0) >= AGAIN then
				-- (they've been a while. There's been somebody by since, and more of it's come down the river)
				was = { gone = {}, stripped = {} }
			end
		end
		Finds.open(if LAND == "coast" then begun else was.equipment ~= nil, was.equipment, marks)
		if begun then
			for name, day in was.gone do
				local x = marks[name]
				local wall, n = string.match(name, "^wall (%a+) (%d+)$")
				local guest = string.match(name, "^guest (%a+)$")
				if wall and byName[wall] then
					gone[name] = day
					Hollows.restore(byName[wall], tonumber(n) or 0)
				elseif guest and byName[guest] then
					gone[name] = day
					Home.lodger.rid(byName[guest], day)
				elseif x and x.Parent then
					gone[name] = day
					if x:GetAttribute("Use") == "search" then
						x:SetAttribute("Searched", true)
					else
						CollectionService:RemoveTag(x, "Use")
						x:Destroy()
					end
				end
			end
			if Home.stripped then
				Home.stripped(was.stripped)
			end
			Director.lay(was.gone, Day.when(page.day, page.hour))
			if LAND == "coast" then
				Logging.restore(page.timber)
				Mine.restore(page.mining)
			end
		else
			page.day, page.hour = 1, 17
		end
		Coroner.restore(if begun then page.learnt else nil)
		Director.open(page.day, page.hour)
		if LAND == "coast" and page.owed then
			owing(player, page.owed)
		end
	end
	if LAND ~= "coast" and not (page :: any).since then
		(page :: any).since = (page.day - 1) * 24 + page.hour
	elseif LAND == "coast" then
		(page :: any).since = nil
		page.owed = nil
	end
	came[player] = { mine = page.day, here = Director.day }
	for name, x in page.kept do
		local id = byName[name]
		if id and settle(id, x, whole) then
			Home.owns(id, player)
		end
	end
	if not Home.lodger.any() then
		-- there's nothing here to have it any more
		for _, t in page.taken.tools do
			table.insert(page.chest.tools, t)
		end
		for name, n in page.taken.counts do
			page.chest.counts[name] = (page.chest.counts[name] or 0) + n
		end
		page.taken = Save.empty()
	end
	People.spawn(player, false, if page.place then standing(page.place) else nil, begun)
	local p = People.all[player]
	if p and begun then
		local bag, body = page.bag, page.body
		if bag then
			table.clear(p.slots)
			for _, t in bag.tools do
				local item = Items.all[t[2]]
				if item and item.kind == "tool" and t[1] >= 1 and t[1] <= Outfit.SLOTS then
					p.slots[t[1]] = People.unrow(t)
				end
			end
			p.hand = math.clamp(page.hand, 0, Outfit.SLOTS)
			if bag.pair then
				People.match(p, bag.pair[1], bag.pair[2]) -- (from when they'd a place each)
			end
			-- Restore ownership first. A valid saved bag may still be above
			-- its new limits if the player handed the pack to a friend.
			p.counts.wovenpack = if (bag.counts.wovenpack or 0)>0 then 1 else 0
			for name in p.counts do
				if name ~= "wovenpack" then
					p.counts[name] = math.max(0, math.floor(bag.counts[name] or 0))
				end
			end
		else
			Home.scrap(p) -- they left before they'd come round
		end
		if body then
			local function n(k: string, lo: number, hi: number, or_: number): number
				local v = body[k]
				return if type(v) == "number" then math.clamp(v, lo, hi) else or_
			end
			p.hp, p.bleed, p.food, p.water = n("hp", 25, 100, 100), n("bleed", 0, 1, 0), n("food", 0.1, 1, 0.6), n("water", 0.1, 1, 0.6)
			p.ankle, p.arm = n("ankle", 0, 1, 0), n("arm", 0, 1, 0)
			p.set = n("set", 0, 1, 0)
			for _, at in Outfit.PLACES do
				local v = if type((body :: any).hurts) == "table" then (body :: any).hurts[at] else nil
				p.hurts[at] = if type(v) == "number" and v > 0 then math.min(v, 100) else nil
			end
			p.cut = if type(body.cut) == "string" and Outfit.CALLED[body.cut] then body.cut else nil
		end
		p.outfit, p.spare = Outfit.kept(page.outfit), Outfit.unfold(page.spare)
		People.sendBag(p)
		People.sendBody(p, true)
		People.sendOutfit(p)
	end
	Packs.arrive(player, page)
	if Home.onArrive then
		Home.onArrive(player, page)
	end
	Recorder.note(player, "arrive", string.format("%s day %d hour %.1f", if whole then "first," else "", Director.day, Director.hour))
end

-- Whose county it is
function Home.owner(): number?
	return owner
end

function Home.leave(player: Player)
	came[player] = nil
	robbed[player] = nil
	trying[player] = nil
end

-- They've asked for a clean page: nothing here is theirs any more
function Home.forget(player: Player)
	if owner == player.UserId then
		owner = nil
	end
	Packs.forget(player)
	for _, w in whose do
		w[player.UserId] = nil
	end
end

-- The chest ----------------------------------------------------------------------------------------------------------------------

local function by(p: People.Person): boolean
	for id, k in World.knots do
		local h = Director.houses[id]
		if k.chest and h and h.state == "sealed" and (p.pos + UP * 2 - k.chest.Position).Magnitude < 10 then
			return true
		end
	end
	return false
end

local function mine(p: People.Person): Save.Things
	local page = Save.pages[p.player]
	return if page then page.chest else Save.empty()
end

local function room(name: string): number
	return MOST * Items.limit(name,nil)
end

-- Whether it's near enough to work out of. That's anywhere in the house it's in, or just outside one: you'd go and fetch it
local REACH = 40
local function handy(p: People.Person): boolean
	if not p.alive or p.down then
		return false
	end
	local cell = Nav.cell(p.pos) // 100
	for id, k in World.knots do
		local h = Director.houses[id]
		if k.chest and h and h.state == "sealed" and (cell == id or (p.pos - k.chest.Position).Magnitude < REACH) then
			return true
		end
	end
	return false
end

-- What each of them's been told there is in theirs, or nothing if they're nowhere near one
local told: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local function same(a: { [string]: number }?, b: { [string]: number }?): boolean
	if not a or not b then
		return a == b
	end
	for name, n in a do
		if b[name] ~= n then
			return false
		end
	end
	for name in b do
		if not a[name] then
			return false
		end
	end
	return true
end
function Home.stocked(p: People.Person)
	local c = if handy(p) and Save.pages[p.player] then mine(p).counts else nil
	Items.chests[p.counts] = c :: any
	if not same(c, told[p.player]) then
		told[p.player] = (if c then table.clone(c) else nil) :: any
		Net.Tell:FireClient(p.player, "stock", c)
	end
end
local look = 0
function Home.step(dt: number)
	look -= dt
	if look <= 0 then
		look = 0.4
		for _, p in People.all do
			Home.stocked(p)
		end
	end
end

function Home.chest(p: People.Person)
	if by(p) then
		local c = mine(p)
		Net.Tell:FireClient(p.player, "chest", { tools = c.tools, counts = c.counts, room = TOOLS, clothes = c.clothes or {} })
		if robbed[p.player] then
			robbed[p.player] = nil
			Net.Tell:FireClient(p.player, "robbed")
		end
	end
end

-- Something that's no business in there has a thing of somebody's away with it: half of whatever there is of something, or
-- a tool, but not the only one. Nothing, if there's nothing worth having
function Home.rob(): string?
	local rng = Random.new()
	local from: { Player } = {}
	for player, page in Save.pages do
		if came[player] and (next(page.chest.counts) or #page.chest.tools > 1) then
			table.insert(from, player)
		end
	end
	if #from == 0 then
		return nil
	end
	local player = from[rng:NextInteger(1, #from)]
	local page = Save.pages[player]
	local names: { string } = {}
	for name, n in page.chest.counts do
		if n > 0 and Items.all[name] then
			table.insert(names, name)
		end
	end
	local tools = page.chest.tools
	local i = rng:NextInteger(1, #names + (if #tools > 1 then 1 else 0))
	robbed[player] = true
	if i > #names then
		local t = table.remove(tools, rng:NextInteger(1, #tools)) :: { any }
		table.insert(page.taken.tools, t)
		return t[2]
	end
	local name = names[i]
	local n = math.ceil(page.chest.counts[name] / 2)
	page.taken.counts[name] = (page.taken.counts[name] or 0) + n
	page.chest.counts[name] = if page.chest.counts[name] > n then page.chest.counts[name] - n else nil
	return name
end

-- And everything it's ever had, back again: what, how many, and how worn
function Home.hoard(): { { name: string, count: number, wear: number, load: number?, kit: string? } }
	local out: { { name: string, count: number, wear: number, load: number?, kit: string? } } = {}
	for player, page in Save.pages do
		if came[player] then
			for _, t in page.taken.tools do
				if Items.all[t[2]] then
					local a = People.unrow(t)
					for _, x in { a, a.mate :: any } do
						table.insert(out, { name = x.name, count = 1, wear = x.wear, load = x.load, kit = x.kit })
					end
				end
			end
			for name, n in page.taken.counts do
				if Items.all[name] and n > 0 then
					table.insert(out, { name = name, count = n, wear = 1 })
				end
			end
			page.taken = Save.empty()
		end
	end
	return out
end

-- Into it: the tool in a slot, or so many of something
function Home.put(p: People.Person, what: any, n: any)
	if not by(p) then
		return
	end
	local c = mine(p)
	if type(what) == "number" then
		local t = p.slots[what]
		if t and #c.tools < TOOLS then
			table.insert(c.tools, People.row(0, t))
			p.slots[what] = nil
			if p.hand == what then
				-- the next one you've got, if you've got one
				for i = 1, Outfit.SLOTS do
					if p.slots[i] then
						p.hand = i
						break
					end
				end
			end
		end
	elseif type(what) == "string" and p.outfit[what] then
		-- something they've got on: the body, the head
		local hung, w = c.clothes or {}, p.outfit[what]
		if #hung < Outfit.CHEST and People.bare(p, what) then
			table.insert(hung, { w.name, two(w.wear) } :: { any })
			c.clothes = hung
			People.sendOutfit(p, "off", what, w.name)
		end
	elseif what == "spare" and type(n) == "number" and p.spare[n] then
		-- or something to wear that's only in their pack
		local hung = c.clothes or {}
		if #hung < Outfit.CHEST then
			local w = table.remove(p.spare, n) :: Outfit.Worn
			table.insert(hung, { w.name, two(w.wear) } :: { any })
			c.clothes = hung
		end
	elseif type(what) == "string" and p.counts[what] and type(n) == "number" and n == n then
		local move = math.min(math.max(0, n // 1), p.counts[what], room(what) - (c.counts[what] or 0))
		if move > 0 then
			p.counts[what] -= move
			c.counts[what] = (c.counts[what] or 0) + move
		end
	end
	People.sendBag(p)
	Home.stocked(p)
	Home.chest(p)
end

-- And out of it
function Home.fetch(p: People.Person, what: any, n: any)
	if not by(p) then
		return
	end
	local c = mine(p)
	if type(what) == "number" then
		local t = c.tools[what]
		if t and Items.all[t[2]] then
			local i = People.free(p, t[2])
			if i then
				p.slots[i] = People.unrow(t)
				if not p.slots[p.hand] then
					p.hand = i
				end
				table.remove(c.tools, what)
			end
		end
	elseif what == "clothes" and type(n) == "number" and c.clothes then
		-- on it goes, or into their pack; or what it's instead of hangs where it was
		local hung = c.clothes :: { any }
		local w = hung[n]
		if w and Outfit.all[w[1]] then
			local took, old = People.give(p, w[1], 1, math.clamp(w[2], 0, 1))
			if took < 1 then
				Net.Tell:FireClient(p.player, "full", w[1])
			elseif old and Outfit.all[old.name] then
				hung[n] = { old.name, two(old.wear) } :: { any }
			else
				table.remove(hung, n)
				if old then
					Home.lay(old.name, p.pos + p.root.CFrame.LookVector * 1.4 + Vector3.new(0, 0.05, 0), 1, 1, nil, nil, p.player)
				end
			end
		end
	elseif type(what) == "string" and p.counts[what] and type(n) == "number" and n == n then
		local move = math.min(math.max(0, n // 1), c.counts[what] or 0, Items.limit(what,p.counts) - p.counts[what])
		if move > 0 then
			p.counts[what] += move
			c.counts[what] -= move
			if c.counts[what] <= 0 then
				c.counts[what] = nil
			end
		end
	end
	People.sendBag(p)
	Home.stocked(p)
	Home.chest(p)
end

return Home
