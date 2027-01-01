--!strict
-- Raises the county, lets people in, and answers what they do.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Recorder = require(script.Parent.FlightRecorder)
Recorder.start()
require(script.Parent.Which).settle() -- (before anything that wants to know what the ground's like)

local Shared = ReplicatedStorage.Shared
local Craft = require(Shared.Craft)
local Recipes = require(Shared.Recipes)
local Items = require(Shared:WaitForChild("Items"))
local Guns = require(Shared.Guns)
local Grades = require(Shared.Grades)
local Hash = require(Shared.Hash)
local Crew = require(Shared.Crew)
local Land = require(Shared.Land)
local Lessons = require(Shared.Lessons)
local Terms = require(Shared.Terms)
local Coroner = require(script.Parent.Coroner)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Plates = require(Shared.Plates)
local Plans = require(Shared.Plans)
local Archery = require(script.Parent.Archery)
local Barrels = require(script.Parent.Barrels)
local Bench = require(script.Parent.Bench)
local Workshop = require(script.Parent.Workshop)
local Boat = require(script.Parent.Boat)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Climbers = require(script.Parent.Climbers)
local Command = require(script.Parent.Command)
local Copse = require(script.Parent.Copse)
local Crossing = require(script.Parent.Crossing)
local Lobby = require(script.Parent.Lobby)
local Lodgers = require(script.Parent.Lodgers)
local Director = require(script.Parent.Director)
local Dogs = require(script.Parent.Dogs)
local Roster = require(script.Parent.Roster)
local Flares = require(script.Parent.Flares)
local Toss = require(script.Parent.Toss)
local Footing = require(script.Parent.Footing)
local Forage = require(script.Parent.Forage)
local Goats = require(script.Parent.Goats)
local Gulls = require(script.Parent.Gulls)
local Guarding = require(script.Parent.Guarding)
local Takedowns = require(script.Parent.Takedowns)
local Fires = require(script.Parent.Fires)
local Gunfire = require(script.Parent.Gunfire)
local Harbour = require(script.Parent.Harbour)
local Landing = require(script.Parent.Landing)
local Queue = require(script.Parent.Queue)
local Horn = require(script.Parent.Horn)
local Hollows = require(script.Parent.Hollows)
local Home = require(script.Parent.Home)
local Campfires = require(script.Parent.Campfires)
local Kitchen = require(script.Parent.Kitchen)
local Loot = require(script.Parent.Loot)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local Paths = require(script.Parent.Paths)
local Sawyer = require(script.Parent.Sawyer)
local Packs = require(script.Parent.Packs)
local Trades = require(script.Parent.Trades)
local People = require(script.Parent.People)
local Save = require(script.Parent.Save)
local Repeaters = require(script.Parent.Repeaters)
local Flock = require(script.Parent.Flock)
local Bellwethers = require(script.Parent.Bellwethers)
local Handbells = require(script.Parent.Handbells)
local Tolls = require(script.Parent.Tolls)
local Searchers = require(script.Parent.Searchers)
local Sleep = require(script.Parent.Sleep)
local Storm = require(script.Parent.Storm)
local Strand = require(script.Parent.Strand)
local Swell = require(script.Parent.Swell)
local TheSet = require(script.Parent.TheSet)
local Wendigos = require(script.Parent.Wendigos)
local Works = require(script.Parent.Works)
local Wardrobe = require(script.Parent.Wardrobe)
local Stripping = require(script.Parent.Stripping)
local World = require(script.Parent.World)
local lay, lying = Home.lay, Home.lying

local coast = require(ReplicatedStorage.Shared.County).land() == "coast" -- (or else it's Ellery)
Crossing.start()
Save.start() -- while the county's going up
local t0 = os.clock()
local slice = os.clock()
World.raise(function()
	-- never hold the server up for long
	if os.clock() - slice > 0.02 then
		workspace:SetAttribute("Progress", math.min(0.97, (os.clock() - t0) / 9))
		task.wait()
		slice = os.clock()
	end
end)
Gulls.start((if coast then Harbour else Landing :: any).perches.high, (if coast then Harbour else Landing :: any).perches.low)
if coast then
	Works.start()
	Strand.start()
end
Recorder.note(nil, "raised", string.format("%.1fs", os.clock() - t0))

Brain.setSight({ Build.folders.Shell, Build.folders.Openings, Build.folders.Trunks, workspace.Terrain } :: { Instance })
Brain.players = function()
	for _, p in People.list do
		if p.ghost then
			-- somebody's only here to look at them (Command)
			local list = {}
			for _, q in People.list do
				if not q.ghost then
					table.insert(list, q)
				end
			end
			return list :: any
		end
	end
	return People.list :: any
end
Storm.start()
Copse.start()
Lodgers.start()
Climbers.start()
Wendigos.start()
Forage.start(World.start)
Goats.start()
Dogs.start()
Home.onFill = function(player, page)
	Boat.fill(player, page)
	Dogs.fill(player, page)
	Trades.fill(player, page)
	Paths.fill(player, page)
end
Home.onArrive = function(player, page)
	Boat.arrive(player, page)
	Dogs.arrive(player, page)
	Trades.arrive(player, page)
	Paths.arrive(player, page)
end
Boat.start()
if not coast then
	Queue.start()
end
Searchers.start()
require(script.Parent.Echo).start()
Repeaters.start()
Flock.start()
Bellwethers.start()
Handbells.start()
Sleep.start()
TheSet.start()
Command.start()
Guarding.start()
local function land(player: Player, by: Brain.Infected, damage: number, from: Vector3, how: string)
	local p = People.all[player]
	if p then
		local woke = by.woke
		if not p.down then
			p.why = if woke and woke.who == player then { what = woke.what, level = woke.level, far = woke.far, kind = by.kind } else { what = if by.siege then "knot" else "", level = 0, far = 0, kind = by.kind }
		end
		local hp, left, alive = p.hp, p.left, p.alive
		People.hurt(p, damage, from, how, by.k.low, by.known ~= nil and by.known.pick)
		if alive and not p.alive and by.kind == "wendigo" then
			Wendigos.mourn(p, by)
		elseif p.hp < hp or p.left < left then
			Dogs.defend(p, by)
		end
		Recorder.note(player, "hurt", string.format("by %s, %.0f left, bleed %.2f%s", by.kind, p.hp, p.bleed, if p.stopped then ", " .. p.stopped else ""))
	end
end
Brain.hurt = function(player: Player, by: Brain.Infected, damage: number, from: Vector3, how: string?)
	local p, sort = People.all[player], Guarding.sort(by, how)
	if p and not Guarding.hold(p, by, damage, from, sort, land) then
		land(player, by, damage, from, sort)
	end
end

People.haunted, People.turned = Wendigos.far, Coroner.turned
People.clearance = function(at: Vector3): number
	local least = 1e9
	for _, w in Brain.all do
		if not w.dead and w.state ~= "root" and not w.k.tame then
			least = math.min(least, ((w.pos - at) * Vector3.new(1, 0, 1)).Magnitude)
		end
	end
	return least
end

local function isPart(x: any): BasePart?
	if typeof(x) == "Instance" and (x :: Instance):IsA("BasePart") then
		return x :: BasePart
	end
	return nil
end

-- Only so many of you can be walking about at once. The ones nobody's near lie down again, and what they had is there
-- to be found
local function settle(look: string)
	local mine: { Brain.Infected } = {}
	for _, w in Brain.all do
		if w.look == look and not w.dead and not w.k.apart then
			table.insert(mine, w)
		end
	end
	table.sort(mine, function(a: Brain.Infected, b: Brain.Infected): boolean
		return a.id < b.id
	end)
	for i = 1, #mine - 1 do
		if People.clear(mine[i].pos) > 60 then
			Brain.struck(mine[i], "chest", 1e5, Vector3.zero, 0, nil)
			Net.Tell:FireAllClients("struck", mine[i].id, "chest", Vector3.new(0, 0, 0.1), 0.1, "dead", false, nil)
		end
	end
end

-- whatever door they were holding, or plank they had up, or had in the way of a blow, they aren't now
local function slacken(player: Player)
	Guarding.drop(player)
	for _, s in Openings.all do
		if s.brace[player] then
			s.brace[player] = nil
			Openings.refresh(s)
		end
	end
	local planks, p = Openings.release(player), People.all[player]
	if p and planks > 0 then
		local over = planks - People.give(p, "plank", planks)
		if over > 0 then
			lay("plank", p.pos + p.root.CFrame.LookVector, over)
		end
	end
end

-- somebody's down, and somebody else is still standing
(People.fell :: BindableEvent).Event:Connect(function(player: Player, how: string)
	local p = People.all[player]
	if p then
		slacken(player)
		Recorder.note(player, "fell", string.format("%s at %.0f,%.0f hour %.1f, %.0f s", how, p.pos.X, p.pos.Z, Director.hour, p.left))
		Director.faint(player, p.pos)
	end
end);
(People.raised :: BindableEvent).Event:Connect(function(player: Player)
	local p = People.all[player]
	Recorder.note(player, "raised", if p then string.format("with %.0f s to go", p.left) else "")
end);

-- a body gets up, wearing what you were wearing
(People.died :: BindableEvent).Event:Connect(function(player: Player, how: string)
	local p = People.all[player]
	if not p then
		return
	end
	slacken(player)
	settle("survivor_" .. p.look)
	Recorder.note(player, "died", string.format("%s at %.0f,%.0f hour %.1f", how, p.pos.X, p.pos.Z, Director.hour))
	Director.mourn(player, p.pos)
	local at, face, bag = p.pos, p.root.CFrame.LookVector, { slots = p.slots, counts = p.counts, worn = p.outfit, spare = p.spare } :: Packs.Bag
	if p.deep > 2.4 or p.aboard or p.overboard then
		at = Land.ashore(at) -- it comes in with the tide
	end
	local inHand = p.slots[p.hand]
	-- (what becomes of what they had on them is up to whoever's county it is: it's left with the body, or it isn't, or it's gone)
	local death = Terms.k("death")
	local pack: Packs.Pack? = nil
	if death == 0 then
		p.keeps, inHand = true, nil
	else
		p.slots, p.counts, p.outfit, p.spare = {}, {}, {}, {}
		pack = if death == 1 then Packs.lost(player, bag, at) else nil
	end
	task.delay(6, function()
		-- still lying where you fell, for a moment; and your torch is still on
		local w = Brain.spawn("fresh", "survivor_" .. p.look, at, face, "down", if inHand then inHand.name else nil, true)
		w.burst = 1.6
		Packs.walks(pack, w)
	end)
	task.delay(7, function()
		if player.Parent then
			local bed = People.wakes(p)
			if bed then
				Director.hush(player, bed.Position)
			end
			People.spawn(player, true)
			if People.all[player] then
				Boat.wakes(People.all[player])
			end
			Paths.born(player)
			local again = People.all[player]
			if again then
				if p.keeps then
					again.slots, again.counts, again.outfit, again.spare, again.hand = p.slots, p.counts, p.outfit, p.spare, p.hand
					People.sendBag(again)
					People.sendOutfit(again)
				end
				if next(again.slots) == nil then
					Home.scrap(again)
				end
			end
		end
	end)
end)

-- The means to board a house up can't all walk off on the backs of the dead: when there's none left lying about or in
-- anybody's hands, there's more in the shed the next time you go to look
local LEAST: { [string]: number } = { hammer = 1, nails = 8, plank = 4 }
local function restock()
	for name, least in LEAST do
		local s = World.spares[name]
		if not s then
			continue -- (up the river there's only what you find, and what you bring)
		end
		local n, room = 0, true
		for _, p in People.list do
			n += p.counts[name] or 0
			for _, t in p.slots do
				if t.name == name then
					n += 1
				end
			end
		end
		lying(function(x, item, count)
			if item == name then
				n += count
			end
			room = room and (x.Position - s.at.Position).Magnitude > 0.8
		end)
		Packs.each(function(item, count)
			if item == name then
				n += count
			end
		end)
		if n < least and room and People.clear(s.at.Position) > 34 then
			World.spare(name)
			Recorder.note(nil, "restock", name)
		end
	end
end

(Brain.killed :: BindableEvent).Event:Connect(function(id: number, where: string)
	local w = Brain.all[id]
	if w and w.carrying then
		Packs.killed(w, where == "sea")
	end
end)

People.start()
Director.start()
Swell.start()
Home.start()
Stripping.start()
Packs.start()
Trades.start()
Paths.start()
Lobby.start()

-- What players tell us ------------------------------------------------------------------------------------
local ACTS: { [string]: (p: People.Person, ...any) -> () } = {}

local function near(p: People.Person, at: Vector3, range: number): boolean
	return (p.pos + Vector3.new(0, 3, 0) - at).Magnitude < range
end
local function num(x: any, lo: number, hi: number): number
	return if type(x) == "number" and x == x then math.clamp(x, lo, hi) else lo
end
local function dir(x: any): Vector3
	if typeof(x) == "Vector3" and x == x and x.Magnitude > 0.01 and x.Magnitude < 1e4 then
		return x.Unit
	end
	return Vector3.new(0, 0, -1)
end

-- A tool on the floor; or the two of them, side by side
local function rest(p: People.Person, t: People.Tool, at: Vector3)
	lay(t.name, at, 1, t.wear, t.load, t.kit, p.player)
	local b = t.mate
	if b then
		t.mate = nil
		lay(b.name, at + p.root.CFrame.RightVector * -0.9, 1, b.wear, b.load, b.kit, p.player)
	end
end
People.spill = function(p: People.Person, t: People.Tool)
	rest(p, t, p.pos + p.root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.05, 0))
end

function ACTS.me(p: People.Person, crouch: any, light: any, aiming: any)
	local t = p.slots[p.hand]
	p.crouch, p.light, p.aiming = crouch == true, light == true, aiming == true and t ~= nil and Guns.all[t.name] ~= nil
end

-- one small gun with another, one for each hand, and the two of them in the one place; or each by itself again. Seen to in
-- your pack, and by what they were when you looked: your hands may be in the middle of loading one
function ACTS.pair(p: People.Person, i: any, j: any, right: any, left: any)
	if p.caught or p.bed or p.down or type(i) ~= "number" or type(j) ~= "number" then
		return
	end
	local a, b = p.slots[i], p.slots[j]
	if a and b and a.name == right and b.name == left and People.match(p, i, j) then
		People.sendBag(p)
		Recorder.note(p.player, "pair", a.name .. " and " .. b.name)
		Save.soon(p.player)
	end
end
function ACTS.split(p: People.Person, i: any)
	if p.caught or p.bed or p.down or type(i) ~= "number" or not p.slots[i] or not p.slots[i].mate then
		return
	elseif not People.part(p, i) then
		Net.Tell:FireClient(p.player, "note", "There's nowhere to put the other one. Free a slot first.")
		return
	end
	People.sendBag(p)
	Recorder.note(p.player, "pair", "one again")
	Save.soon(p.player)
end

function ACTS.equip(p: People.Person, slot: any)
	local n = num(slot, 0, Outfit.SLOTS) // 1
	p.hand = n
	People.sendBag(p)
end

local burst: (p: People.Person, s: Openings.State, k: number) -> ()
function ACTS.door(p: People.Person, id: any, open: any, how: any, power: any)
	local s = Openings.by[id]
	if s and near(p, s.o.pos, 12) then
		local hard = num(how, 0, 3) // 1
		local was = s.open
		Openings.swing(s, num(open, 0, 1), math.min(hard, 2))
		if hard == 3 and was < 0.3 and s.open > 0.5 then
			burst(p, s, num(power, 0.2, 1.2))
		end
	end
end

function ACTS.search(p: People.Person, what: any)
	local on = isPart(what)
	if not on or on:GetAttribute("Use") ~= "search" or on:GetAttribute("Searched") or not near(p, on.Position, 13) then
		Net.Tell:FireClient(p.player, "loot", {})
		return
	elseif Strand.search(on, p) then
		return -- they won't be wondering what else was in it
	end
	on:SetAttribute("Searched", true)
	Home.spent(on)
	Noise.emit(on.Position, 46, 0.35, p.player, "search")
	local at = on.Position
	local got: { { name: string, count: number, kit: string? } } = {}
	for i, f in Loot.roll(on:GetAttribute("Pool") :: string, Home.seed(on)) do
		local kit = Grades.found(f.name, Hash.at(Home.seed(on), i, 615), not coast)
		if Items.all[f.name].kind == "tool" and not People.free(p, f.name) then
			-- (no hand for it, and what you've got you've got for a reason. It's on the floor if you want it)
			lay(f.name, p.pos + dir(at - p.pos) * 0.7 + Vector3.new(0, 0.05, 0), 1, 1, nil, kit)
			table.insert(got, { name = f.name, count = 1, kit = kit })
			continue
		elseif Items.all[f.name].kind == "wear" then
			-- (and whether you'd be seen dead in it is up to you)
			lay(f.name, p.pos + dir(at - p.pos) * 0.9 + Vector3.new(0, 0.05, 0), 1, 0.55 + 0.4 * math.random())
			table.insert(got, { name = f.name, count = 1 })
			continue
		end
		local took, out = People.give(p, f.name, f.count, nil, nil, kit)
		if took > 0 then
			table.insert(got, { name = f.name, count = took, kit = kit })
		end
		local left = f.count - took
		if left > 0 then
			lay(f.name, p.pos + dir(at - p.pos) * 0.5 + Vector3.new(0, 0.05, 0), left, 1)
		end
		if out then
			rest(p, out, p.pos + Vector3.new(0.6, 0.05, 0.6))
		end
	end
	Net.Tell:FireClient(p.player, "loot", got)
	Recorder.note(p.player, "search", on.Name)
end

function ACTS.take(p: People.Person, what: any)
	local on = isPart(what)
	if not on or on:GetAttribute("Use") ~= "take" or not on.Parent or not near(p, on.Position, 13) then
		return
	end
	local name, count = on:GetAttribute("Item") :: string, (on:GetAttribute("Count") or 1) :: number
	local took, out = People.give(p, name, count, (on:GetAttribute("Wear") or 1) :: number, on:GetAttribute("Load") :: number?, on:GetAttribute("Kit"))
	if took <= 0 then
		Net.Tell:FireClient(p.player, "full", name)
		return
	end
	local at = on.Position
	if took >= count then
		Home.spent(on)
		CollectionService:RemoveTag(on, "Use")
		on:Destroy()
	else
		on:SetAttribute("Count", count - took)
	end
	if out then
		rest(p, out, Vector3.new(at.X, at.Y - 0.1, at.Z))
	end
	Net.Tell:FireClient(p.player, "took", name, took, Grades.sane(name, on:GetAttribute("Kit")))
	Recorder.note(p.player, "took", name)
end

-- what somebody had on them when they died, theirs or yours
function ACTS.loot(p: People.Person, what: any)
	local on = isPart(what)
	if on and on:GetAttribute("Use") == "loot" and on.Parent and near(p, on.Position, 13) then
		Packs.loot(p, on)
	end
end

-- the chest in a house you've kept: a look in it, something into it, something out
function ACTS.chest(p: People.Person)
	Home.chest(p)
	Noise.emit(p.pos, 44, 0.3, p.player, "search")
end

function ACTS.put(p: People.Person, what: any, n: any)
	Home.put(p, what, n)
end

function ACTS.fetch(p: People.Person, what: any, n: any)
	Home.fetch(p, what, n)
end

-- on to a bed, in a house that's yours; whether they're trying to sleep; and up off it again
function ACTS.bed(p: People.Person, what: any)
	local on = isPart(what)
	if on and on:GetAttribute("Bed") and near(p, on.Position, 13) then
		local why = Sleep.lie(p, on)
		if why then
			Net.Tell:FireClient(p.player, "bed", "no", why)
		end
	end
end

function ACTS.settle(p: People.Person, shut: any)
	Sleep.settle(p, shut == true)
end

function ACTS.rise(p: People.Person)
	Sleep.rise(p, "up")
end

-- the boat: one more piece of her, her name, down the slip, in and out of her, and what she's asked to do
function ACTS.boat(p: People.Person, what: any, a: any, b: any, c: any)
	if what == "steer" then
		Boat.steer(p, a, b, c)
	elseif what == "work" then
		Boat.work(p, a)
	elseif what == "name" then
		Boat.christen(p, a)
	elseif what == "launch" then
		Boat.launch(p)
	elseif what == "board" then
		Boat.board(p, a)
	elseif what == "ashore" then
		Boat.ashore(p, a)
	elseif what == "open" then
		Boat.open(p)
	elseif what == "stow" then
		Boat.stow(p, a, b)
	elseif what == "fetch" then
		Boat.fetch(p, a)
	elseif what == "fend" then
		local due = Moves.due(p.shoveDue, os.clock(), 0.42)
		if due and not p.caught then
			p.shoveDue = due
			Boat.fend(p, dir(a) * Vector3.new(1, 0, 1))
		end
	elseif what == "patch" then
		Boat.patch(p)
	elseif what == "haul" then
		Boat.haul(p)
	end
end

function ACTS.drop(p: People.Person, slot: any, expected: any)
	if slot == nil then slot = p.hand
	elseif type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Outfit.SLOTS or type(expected) ~= "string" then return end
	local t = p.slots[slot]
	if t and (not expected or t.name == expected) then
		p.slots[slot] = nil
		People.sendBag(p)
		People.spill(p, t)
	end
end

-- Drop only from the bag the player actually saw. Taking the count and
-- advancing its revision before laying the pile makes repeat taps harmless.
function ACTS.discard(p: People.Person, key: any, amount: any, revision: any)
	if p.caught or p.bed or type(revision) ~= "number" or revision ~= p.bagRevision then return end
	if type(amount) ~= "number" or amount < 1 or amount % 1 ~= 0 then return end
	local name, wear
	local n = if type(key) == "string" then tonumber(string.match(key, "^spare(%d+)$")) else nil
	if n then
		local w = p.spare[n]
		if amount ~= 1 or not w then return end
		name,wear = w.name,w.wear
		table.remove(p.spare,n)
	elseif type(key) == "number" then
		if amount ~= 1 or key%1 ~= 0 or key < 1 or key > Outfit.SLOTS then return end
		local t = p.slots[key]
		if not t then return end
		p.slots[key] = nil
		People.sendBag(p)
		rest(p, t, p.pos + Vector3.new(0, 0.04, 0))
		Save.soon(p.player)
		return
	elseif type(key) == "string" then
		local item = Items.all[key]
		if not item or (item.kind ~= "supply" and item.kind ~= "plank") then return end
		local have = p.counts[key] or 0
		if amount > have or (amount ~= 1 and amount ~= have and amount ~= have//2) then return end
		if key == "wovenpack" and People.over(p)+Items.WOVEN > 0 then
			Net.Tell:FireClient(p.player,"note","There's too much in it. Make some room first.")
			return
		end
		name = key
		p.counts[key] = have-amount
	else
		return
	end
	People.sendBag(p)
	lay(name,p.pos+Vector3.new(0,.04,0),amount,wear,nil,nil,p.player)
	Save.soon(p.player)
end

-- something out of your pack and on; off, and into it, or on to the floor; put right. And one tool for another on your belt
function ACTS.dress(p: People.Person, n: any, revision: any)
	Wardrobe.dress(p, n, revision)
end

function ACTS.doff(p: People.Person, at: any, down: any)
	Wardrobe.doff(p, at, down == true)
end

function ACTS.shift(p: People.Person, from: any, to: any, revision: any)
	if p.caught or p.bed or p.down or revision ~= p.bagRevision or type(from) ~= "number" or type(to) ~= "number" or from % 1 ~= 0 or to % 1 ~= 0 then
		return
	elseif from ~= to and Outfit.open(p.outfit, from) and p.slots[from] and Outfit.open(p.outfit, to) then
		local there = p.slots[to]
		if not Outfit.fits(p.outfit, to, p.slots[from].name) or there and not Outfit.fits(p.outfit, from, there.name) then
			Net.Tell:FireClient(p.player, "note", "Only something long goes across your back.")
			return
		end
		p.slots[from], p.slots[to] = p.slots[to], p.slots[from]
		-- (what was in your hand still is)
		p.hand = if p.hand == from then to elseif p.hand == to then from else p.hand
		People.sendBag(p)
		Save.soon(p.player)
	end
end

-- taken apart: a piece of furniture; and something out of your pack
function ACTS.strip(p: People.Person, what: any)
	Stripping.take(p, what)
end
function ACTS.apart(p: People.Person, key: any, revision: any)
	Stripping.carried(p, key, revision)
end

-- settling on a habit, and saying who you were
function ACTS.habit(p: People.Person, trade: any, tier: any, id: any)
	Trades.settle(p, trade, tier, id)
end
function ACTS.was(p: People.Person, id: any)
	Trades.was(p, id)
end

function ACTS.lamp(p: People.Person, at: any, revision: any)
	Wardrobe.lamp(p, at, revision)
end

function ACTS.patch(p: People.Person, at: any)
	Wardrobe.patch(p, at)
end

function ACTS.mend(p: People.Person, requested: any)
	if type(requested) ~= "string" then return end
	local how = People.mend(p, requested)
	Net.Tell:FireClient(p.player, "mended", how)
	Recorder.note(p.player, "mend", how)
end

-- something out of a couple of other things, or something put right, at a bench
function ACTS.work(p: People.Person, what: any, slot: any, id: any, tie: any)
	local on = isPart(what)
	if on and on:GetAttribute("Use") == "bench" and near(p, on.Position, 11) then
		Bench.work(p, num(slot, 1, Outfit.SLOTS) // 1, if type(id) == "string" then id else "", num(tie, 1, #Craft.TIES) // 1, on)
	end
end

ACTS.workshop = Workshop.act
ACTS.service = Bench.service

-- tape round whatever's in your hand
function ACTS.tape(p: People.Person)
	Bench.tape(p)
end

-- stove burner on/off while cooking, and finishing a cut of goat meat
function ACTS.fire(p:People.Person,what:any,action:any)
	local pit=isPart(what)
	if pit and type(action)=="string" then Campfires.tend(p,pit,action) end
end

function ACTS.stove(p: People.Person, what: any, on: any, hot:any)
	local part = isPart(what)
	if part then
		Kitchen.burner(p, part, on == true, if hot==true then "metal" elseif type(hot)=="string" and Craft.HOT[hot] then hot else nil)
	end
end

function ACTS.cook(p: People.Person, what: any)
	local part = isPart(what)
	if part then
		Kitchen.cook(p, part)
	end
end

function ACTS.butcher(p: People.Person, what: any)
	local part = isPart(what)
	if part then
		Goats.butcher(p, part)
	end
end

function ACTS.salvage(p:People.Person, what:any)
	local part=isPart(what)
	if part then Forage.salvage(p,part) end
end

function ACTS.gather(p: People.Person, what: any)
	local part = isPart(what)
	if part then
		Forage.gather(p, part)
	end
end

function ACTS.hangLine(p: People.Person, id: any)
	local s = if type(id) == "number" then Openings.by[id] else nil
	if not s or p.caught or p.bed or s.line or s.o.kind ~= "window" then return end
	if p.cell == 0 or (p.cell ~= s.o.a and p.cell ~= s.o.b) then return end
	if not near(p, s.o.pos, 8) or not People.use(p,"tripline",1) then return end
	Openings.line(s, if s.o.cf:PointToObjectSpace(p.pos).Z > 0 then 1 else -1)
	Net.Tell:FireClient(p.player, "note", "Tin set. A climber will wake the house.")
end

function ACTS.hand(p: People.Person, id: any)
	if type(id) == "string" then
		if not Forage.hand(p, id) and id~="campfire" then Net.Tell:FireClient(p.player, "made", "", "hand") end
	end
end

function ACTS.bow(p: People.Person, origin: any, dir: any, draw: any, hitId: any, hitWhere: any, hitPos: any, ammo: any)
	Archery.shoot(p, origin, dir, draw, hitId, hitWhere, hitPos, ammo)
end

function ACTS.dogOffer(p: People.Person, dogId: any)
	if type(dogId) == "number" then
		local ok, why = Dogs.offer(p, dogId)
		if not ok and why == "spooked" then Net.Tell:FireClient(p.player, "note", "Down low. Let it come to you.") end
		if not ok and why == "full" then Net.Tell:FireClient(p.player, "note", "Three dogs already. Open orders to swap or release one.") end
	end
end

function ACTS.dogAside(p: People.Person, at: any)
	if typeof(at) == "Vector3" then Dogs.aside(p,at) end
end

function ACTS.dogPet(p: People.Person, dogId: any)
	if type(dogId) == "number" then
		Dogs.pet(p, dogId)
	end
end

function ACTS.dogHeal(p: People.Person, dogId: any)
	if type(dogId) == "number" then
		Dogs.heal(p, dogId)
	end
end

function ACTS.dogName(p: People.Person, dogId: any, name: any)
	if type(dogId) == "number" and type(name) == "string" then
		local ok, why = Dogs.rename(p, dogId, name)
		if not ok then
			Net.Tell:FireClient(p.player, "note", if why=="empty" then "Enter a name first." else "Couldn’t save that name. Try another.")
		end
	end
end

function ACTS.dogChange(p: People.Person, id: any, action: any)
	if type(id)=="number" and (action=="swap" or action=="release") then
		Dogs.change(p,id,action=="release")
	end
end

function ACTS.dogOrder(p: People.Person, order: any, aimPos: any)
	if type(order) == "string" then
		local ok, why = Dogs.order(p, order, if typeof(aimPos) == "Vector3" then aimPos else nil)
		if not ok then
			if why == "notarget" then Net.Tell:FireClient(p.player, "note", "Look straight at one of them first.") end
			if why == "hurt" then Net.Tell:FireClient(p.player, "note", "Too hurt. Bring meat or a clean rag.") end
		end
	end
end

-- the barrel under the eaves: a drink out of your hands, or a jug of it to take with you
function ACTS.drink(p: People.Person, what: any, fill: any)
	local on = isPart(what)
	local creek = typeof(what) == "Vector3" and what == what and near(p, what, 9) and Land.fresh(what.X, what.Z) and Land.height(what.X, what.Z) < Land.WATER
	if not creek and (not on or on:GetAttribute("Use") ~= "drink" or not near(p, on.Position, 12)) then
		return
	end
	if fill == true then
		local most = Items.limit("water",p.counts)
		if (p.counts.water or 0) < most and (creek or Barrels.draw(on :: BasePart)) then
			People.give(p, "water", 1)
			Net.Tell:FireClient(p.player, "took", "water", 1)
		end
	elseif creek or Barrels.draw(on :: BasePart) then
		-- (what you can hold in your hand isn't much, and it's snow that melted this morning)
		p.water = math.min(1, p.water + (if creek then 0.25 else 0.45))
		if creek then
			p.cold = math.min(1, p.cold + 0.05)
		end
		People.sendBody(p, true)
	end
	Recorder.note(p.player, "drink", (if creek then "creek" else "barrel") .. (if fill == true then ", a jugful" else ""))
end

function ACTS.board(p: People.Person, id: any)
	local s = Openings.by[id]
	if not s or not near(p, s.o.pos, 11) or (People.held(p).nails or 0) <= 0 or Gunfire.nails(p) < 1 then
		return
	end
	-- one that's hanging by a nail only wants the other
	local loose = Openings.loose(s, p.pos)
	if loose then
		Openings.lift(loose, true)
		loose.by = p.player
		Net.Tell:FireClient(p.player, "holding", id, loose.slot)
		return
	end
	if Items.have(p.counts, "plank") < 1 or Gunfire.nails(p) < 2 or Brain.inTheWay(s) then
		return
	end
	local slot = Openings.hold(s, p.pos, p.player)
	if slot then
		People.use(p, "plank", 1, true)
		Net.Tell:FireClient(p.player, "holding", id, slot)
	end
end

function ACTS.blow(p: People.Person, id: any, slot: any, power: any)
	local s = Openings.by[id]
	local good = People.held(p).nails or 0
	if not s or not near(p, s.o.pos, 12) or Gunfire.nails(p) < 1 or good <= 0 then
		return
	end
	local k = num(slot, 1, 9) // 1
	local r = Openings.blow(s, k, num(power, 0, 1.3), good, p.sk.boards, p.sk.hammer)
	if r == "in" then
		People.learn(p, "hands", 3)
		Gunfire.nail(p)
		Recorder.note(p.player, "nail", tostring(id))
	end
	if r then
		Net.Tell:FireAllClients("nail", id, k, r)
	end
end

-- walked away from a board nobody nailed
function ACTS.unhold(p: People.Person, id: any, slot: any)
	local s = Openings.by[id]
	local k = num(slot, 1, 9) // 1
	local b = s and s.boards[k]
	if not s or not b or b.by ~= p.player then
		return
	end
	b.by = nil
	if b.nails == 0 then
		Openings.drop(s, k, false)
		if People.give(p, "plank", 1) < 1 then
			lay("plank", p.pos + p.root.CFrame.LookVector, 1)
		end
	elseif b.nails == 1 then
		Openings.lift(b, false)
	end
end

-- Taking a board down. Whatever's in your bag will do to lever it with, and your fingers if there's nothing. You get the plank
-- and the nails that were in it
local pried: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function ACTS.pry(p: People.Person, id: any)
	local s = Openings.by[id]
	if not s or not near(p, s.o.pos, 11) or p.down or p.caught or os.clock() - (pried[p.player] or -9) < 0.5 then
		return
	end
	pried[p.player] = os.clock()
	local lever = false
	for i = 1, Outfit.SLOTS do
		local t = p.slots[i]
		local item = t and Items.all[t.name]
		lever = lever or (item ~= nil and (item.pry or 0) > 0)
	end
	local nails = Openings.pry(s, p.pos, lever, (if lever then 42 else 47) - (if p.crouch then 5 else 0))
	if nails then
		if People.give(p, "plank", 1) < 1 then
			lay("plank", p.pos + p.root.CFrame.LookVector, 1)
		end
		if nails > 0 then
			local took = People.give(p, "nails", nails)
			if took < nails and Items.room(p.counts) < 1e8 and (p.counts.nails or 0) < 1 then
				lay("nails", p.pos + p.root.CFrame.LookVector * 1.3, nails - took) -- (nowhere to put them at all)
			end
		end
		Recorder.note(p.player, "unboard", tostring(id))
	end
end

function ACTS.brace(p: People.Person, id: any, strength: any)
	local s, k = Openings.by[id], num(strength, 0, 1)
	-- (letting go counts from anywhere: you may have been knocked clean across the yard)
	for _, x in Openings.all do
		if x.brace[p.player] and (x ~= s or k <= 0) then
			x.brace[p.player] = nil
			Openings.refresh(x)
		end
	end
	if s and k > 0 and near(p, s.o.pos, 9) then
		s.brace[p.player] = k
		Openings.refresh(s)
	end
end

-- a gun: it goes off, or only clicks; a heave at whatever's stuck in it; the empties out, and the next one in
-- (left: it's the one in the other hand)
function ACTS.shoot(p: People.Person, way: any, hits: any, marks: any, ends: any, left: any)
	if Paths.on(p) then
		People.sendBag(p)
		return
	end
	Gunfire.shoot(p, way, hits, marks, ends, left)
end
function ACTS.snap(p: People.Person, left: any)
	Gunfire.snap(p, left)
end
function ACTS.rack(p: People.Person, left: any)
	Gunfire.rack(p, left)
end
function ACTS.tip(p: People.Person, left: any)
	Gunfire.tip(p, left)
end
function ACTS.feed(p: People.Person, left: any, kind: any)
	Gunfire.feed(p, left, kind)
end
function ACTS.loose(p: People.Person, from: any, way: any, who: any, where: any, at: any)
	if Paths.on(p) then
		People.sendBag(p)
		return
	end
	Gunfire.loose(p, from, way, who, where, at)
end

local HEAD = { head = 2.2, chest = 1, belly = 0.9, armL = 0.5, armR = 0.5, legL = 0.6, legR = 0.6 } :: { [string]: number }
local FLOORED = 2.2 -- it can't ride a blow with the ground behind it
local UNAWARE = 2 -- or one it didn't know was coming

-- What a blow does to somebody with plate grown over them. An edge skates off it. Something heavy goes through, a bit,
-- and takes the plate with it before long; and what's under there never sees daylight, and doesn't like to be hit.
local function met(w: Brain.Infected, where: string, d: Vector3, blunt: number, blade: number, k: number, floored: boolean, edge: boolean): (number, string?, boolean)
	local set = w.plates
	local plate = if set then Plates.met(set, where, d, w.face, floored) else nil
	if not plate then
		return (blunt + blade) * k * (if set and where == "head" then 1.25 else 1), nil, false
	end
	if Plates.scab(plate) then
		-- an edge finds nothing soft to go into. Anything else goes through it like a dropped plate
		if edge then
			return (blunt * 0.45 + blade * 0.2) * k, plate, Brain.crack(w, plate :: string, (blunt * 0.4 + blade * 0.1) * k)
		end
		return (blunt * 1.35 + blade * 0.22) * k, plate, Brain.crack(w, plate :: string, blunt * 1.3 * k)
	end
	local broke = Brain.crack(w, plate, Plates.weight(plate, blunt, blade, edge) * k * (if floored then 1.6 else 1) * (if where == "head" then 1.25 else 1))
	return (blunt * 0.35 + blade * 0.12) * k, plate, broke
end

-- Everything they had behind it, if there's been time to get it there. n: 2 for the next one along, on the way through
local function allOfIt(p: People.Person, item: Items.Item, n: any, now: number): Moves.Heavy?
	if n ~= 1 and n ~= 2 then
		return nil
	end
	local big = Moves.heavy(item)
	if n == 2 then
		local on = big.carry > 0 and now - (p.bigAt or -9) < 0.6
		p.bigAt = nil
		return if on then big else nil
	end
	local due = Moves.due(p.bigDue, now, Moves.soonest(item))
	if not due then
		return nil
	end
	p.bigAt, p.bigDue = now, due
	return big
end

-- big: with everything they've got, and which of them this is that it's gone through
function ACTS.hit(p: People.Person, id: any, where: any, power: any, way: any, n: any)
	if Paths.on(p) then
		return -- (they've another way of going about it)
	end
	local w = Brain.all[id]
	local now = os.clock()
	if not w or w.dead or w.companion or type(where) ~= "string" or not HEAD[where] or not near(p, w.pos + Vector3.new(0, 3, 0), 11) then
		return
	end
	local item, tool = People.held(p)
	local big = allOfIt(p, item, n, now)
	local due = if big and n == 2 then p.hitDue else Moves.due(p.hitDue, now, 0.25)
	if not due then
		return
	end
	p.hitDue = due
	local k = num(power, 0, 1.25)
	local d = dir(way)
	local dull = if tool then 0.75 + 0.25 * tool.wear else 1
	local floored = w.state == "down" or w.state == "rise" -- (a Wrack always is, and it's no worse off for it)
	-- it never knew there was anybody there
	local unaware = w.state == "still" or w.state == "root" or w.state == "stalk" or ((w.state == "wander" or w.state == "curious") and w.sure < 0.25)
	local wide = Brain.wide(w, true) -- or somebody's just knocked its arm aside
	local raw, plate, broke = met(w, where, d, item.blunt * (w.k.blunt or 1), item.blade * w.k.blade * dull, k * (if big then big.hurt else 1) * p.sk.hurt, floored, item.blade > item.blunt)
	local damage = raw * HEAD[where] * (if floored then FLOORED elseif unaware then UNAWARE elseif wide then Moves.OPEN else 1)
	local impact = (item.blunt * 1.3 + item.blade * 0.6) * k * (if where == "head" then 1.35 else 1) * (if big then big.knock else 1)
	if big and big.floors and k >= 0.7 and Moves.ordinary(w.kind) and not w.k.heavy and not plate and where ~= "armL" and where ~= "armR" then
		impact = math.max(impact, w.k.poise + 1) -- flat on its back
	end
	local push = d * Items.push(item) * k * (if big then big.throw else 1)
	local fate = Brain.struck(w, where, damage, push, impact, p.player, if item.blade > item.blunt then "cut" else "struck")
	Net.Tell:FireAllClients("struck", id, where, push, k, fate, item.blade > item.blunt, p.player, plate, broke)
	People.learn(p, "fight", 1)
	Recorder.note(p.player, "hit", string.format("%s in the %s with %s%s%s: %s", Lessons.called(w.kind, w.known), where, item.name, (if big then ", heavy" else "") .. (if floored then " while down" elseif unaware then " unawares" elseif wide then " wide open" else ""), if broke then ", plate off" elseif plate then ", plated" else "", fate))
	if tool and item.break_ then
		tool.wear -= k * p.sk.wear * (if big then 1.4 else 1) / item.break_ * (if plate and item.blade > item.blunt then 3 elseif where == "head" and w.kind ~= "fresh" then 2 else 1)
		if tool.wear <= 0 and item.made then
			Bench.off(p, item, d)
		elseif tool.wear <= 0 then
			People.lose(p, p.hand)
			Net.Tell:FireClient(p.player, "broke", tool.name)
		end
		People.sendBag(p)
	end
end

-- butt: with the stock of something in both hands, which isn't the same as a pair of palms
local function shoved(p: People.Person, w: Brain.Infected, d: Vector3, k: number, butt: boolean?)
	if butt then
		local hard = Guns.BUTT.damage * k * p.sk.hurt
		if Brain.struck(w, "chest", hard, Vector3.zero, 0, p.player) == "dead" then
			Net.Tell:FireAllClients("struck", w.id, "chest", d * 9 * k, 0.8, "dead", false, p.player, nil, nil)
			Recorder.note(p.player, "butt", Lessons.called(w.kind, w.known) .. ": dead")
			return
		end
		k *= Guns.BUTT.push
	end
	local fate = Brain.shoved(w, d, k, Brain.luck(w, d, k) + (if butt then Guns.BUTT.luck else 0), p.player)
	Net.Tell:FireAllClients("shoved", w.id, d * 18 * k, fate, p.player)
	Recorder.note(p.player, "shove", Lessons.called(w.kind, w.known) .. ": " .. fate)
end

-- a door in the face, for whoever was leaning on it
function burst(p: People.Person, s: Openings.State, k: number)
	local now = os.clock()
	local due = Moves.due(p.shoveDue, now, 0.42)
	if not due then
		return
	end
	p.shoveDue = due
	s.brace[p.player] = nil
	local side = if s.o.cf:PointToObjectSpace(p.pos).Z > 0 then 1 else -1
	local away = s.o.cf.ZVector * -side
	local n = 0
	for _, w in Brain.all do
		local q = s.o.cf:PointToObjectSpace(w.pos)
		if not w.dead and not w.k.tame and n < 4 and q.Z * side < 0.5 and math.abs(q.Z) < 5 and math.abs(q.X) < s.o.width / 2 + 1.4 and math.abs(w.pos.Y - p.pos.Y) < 4 then
			n += 1
			shoved(p, w, away, k * (if n == 1 then 1.1 else 0.8))
		end
	end
	Recorder.note(p.player, "burst", n .. " behind it")
end

-- both hands out, at whoever's in front: up to three of them, the nearest getting most of it
function ACTS.shove(p: People.Person, ids: any, way: any, power: any)
	local now = os.clock()
	local due = Moves.due(p.shoveDue, now, 0.42)
	if type(ids) ~= "table" or not due then
		return
	end
	p.shoveDue = due
	if p.caught and (Lodgers.wrench(p, 1, true) or Wendigos.wrench(p, 1, true)) then
		return -- an elbow, straight back
	end
	local g = People.held(p).gun
	if g and not g.fore then
		return -- there's nothing of it to push with
	end
	local ahead, k = dir(way) * Vector3.new(1, 0, 1), num(power, 0.2, 1.2)
	local met: { [Brain.Infected]: boolean } = {}
	local first: Brain.Infected?, push = nil, ahead
	for i = 1, 3 do
		local w = Brain.all[ids[i]]
		if w and not w.dead and not w.companion and not met[w] and near(p, w.pos + Vector3.new(0, 3, 0), 9.5) then
			met[w] = true
			local away = (w.pos - p.pos) * Vector3.new(1, 0, 1)
			local d = ahead * 0.4 + (if away.Magnitude > 0.1 then away.Unit else ahead) * 0.6
			d = if d.Magnitude > 0.1 then d.Unit else ahead
			shoved(p, w, d, k * (if not first then 1 else 0.6), g ~= nil)
			if not first then
				first, push = w, d
			end
		end
	end
	if first then
		-- and whatever's right behind it gets it in the lap
		for _, o in Brain.all do
			local by = (o.pos - first.pos) * Vector3.new(1, 0, 1)
			if not met[o] and not o.dead and not o.companion and not o.k.low and o.cell == first.cell and first.kind ~= "doorman" and not first.k.firm and o.state ~= "down" and by.Magnitude < 3.6 and by.Magnitude > 0.1 and by.Unit:Dot(push) > 0.45 then
				met[o] = true
				local fate = Brain.shoved(o, push, k * 0.4, 0.12, nil)
				Net.Tell:FireAllClients("shoved", o.id, push * 8 * k, fate, nil)
			end
		end
		Noise.emit(first.pos + Vector3.new(0, 4, 0), 50, 0.3, p.player, "swing")
	end
end

-- something up in front of them, or down again; and just as the blow came
function ACTS.guard(p: People.Person, on: any)
	Guarding.guard(p, on == true and not People.left(p)) -- (not with one in each hand)
end
function ACTS.turn(p: People.Person, ids: any, way: any)
	if type(ids) == "table" and Guarding.turn(p, ids, dir(way)) > 0 then
		Paths.caught(p, ids, dir(way))
	end
end

-- somebody on a path, doing whatever it is they do; and something learnt on it
ACTS.path, ACTS.learn = Paths.act, Paths.spend

-- an arm round one from behind; and the end of it
ACTS.neck, ACTS.finish = Takedowns.take, Takedowns.finish

ACTS.chime = Handbells.ring

-- a boot going up: the others see it before it lands
function ACTS.boot(p: People.Person, at: any)
	if typeof(at) == "Vector3" and near(p, at, 10) then
		for _, q in People.list do
			if q ~= p then
				Net.Crew:FireClient(q.player, p.seat, "stomp", at, 1)
			end
		end
	end
end

-- and coming down on something that's on the floor
function ACTS.stomp(p: People.Person, id: any, where: any, power: any, way: any)
	local w = Brain.all[id]
	local now = os.clock()
	if not w or w.dead or w.companion or type(where) ~= "string" or not HEAD[where] or not near(p, w.pos + Vector3.new(0, 1, 0), 9) then
		return
	elseif w.state ~= "down" and w.state ~= "rise" and not w.k.low then
		return
	end
	local due = Moves.due(p.hitDue, now, 0.4)
	if not due then
		return
	end
	p.hitDue = due
	local k = num(power, 0.3, 1.1) * (1 - 0.3 * p.ankle)
	local push = dir(way) * 7 * k
	local raw, plate, broke = met(w, where, push, 21 * Outfit.sum(p.outfit).kick * p.sk.boot * p.sk.hurt, 0, k, true, false)
	local fate = Brain.struck(w, where, raw * (if w.k.low then 1 else FLOORED) * HEAD[where], push, 20, p.player)
	Net.Tell:FireAllClients("struck", id, where, push, 0.9 * k, fate, false, p.player, plate, broke)
	Recorder.note(p.player, "stomp", string.format("%s in the %s%s: %s", w.kind, where, if broke then ", plate off" elseif plate then ", plated" else "", fate))
end

-- a swing that met the building instead
function ACTS.strike(p: People.Person, what: any, at: any, power: any, n: any)
	local on = isPart(what)
	local due = Moves.due(p.hitDue, os.clock(), 0.25)
	if not on or typeof(at) ~= "Vector3" or not near(p, at, 12) or not due then
		return
	end
	p.hitDue = due
	local item = People.held(p)
	local k = num(power, 0, 1.25) * (if n == true and allOfIt(p, item, 1, os.clock()) then 1.6 else 1)
	if on:GetAttribute("Resource") then
		Forage.strike(p, on, at, k)
		return
	elseif on.Name == "KnotCore" then
		-- heavy is what it takes; an edge only chips at it
		local power = item.blunt + item.blade * 0.3
		if power >= 15 then
			Director.strike(on:GetAttribute("House") :: number, power * k, at)
		end
		return
	elseif on:HasTag("Heap") then
		Strand.prod(on, p)
		return
	elseif on.Name == "FallenBell" then
		Tolls.struck(on, p.player)
		return
	end
	local hollow = Hollows.hit(on, at)
	if hollow then
		Hollows.strike(hollow, at, (item.blunt + item.blade * 0.6) * k, p.player)
		return
	end
	local m = on.Parent
	local s = if m and m:IsA("Model") then Openings.by[(m:GetAttribute("Id") or 0) :: number] else nil
	if s then
		if s.glass and on.Name == "Glass" then
			Openings.smash(s, dir(s.o.pos - p.pos))
		elseif item.blunt + item.blade > 12 then
			Openings.bash(s, (item.blunt * 0.6 + item.blade * 0.5) * k, p.pos)
		end
	end
end

-- takes hold of somebody who's down
function ACTS.lift(p: People.Person, seat: any, stage: any)
	if type(seat) == "number" and type(stage) == "string" then
		People.lift(p, seat, stage)
	end
end

-- enough
function ACTS.yield(p: People.Person)
	if p.down then
		People.die(p, p.pos, "let go")
	end
end

local packing: { [number]: boolean } = {}
function ACTS.seal(p: People.Person)
	for id, k in World.knots do
		local h = Director.houses[id]
		if near(p, k.prop.Position, 11) and h and h.state == "open" and not packing[id] then
			-- it takes an hour or so to make somewhere fit to live in. Nobody has to watch
			packing[id] = true
			Net.Tell:FireAllClients("house", id, "packing", 0)
			task.delay(0.6, function()
				packing[id] = nil
				Director.seal(id)
			end)
		end
	end
end

-- takes hold of the rope in the church porch, and pulls
function ACTS.ring(p: People.Person, what: any)
	local on = isPart(what)
	if on and on:GetAttribute("Use") == "ring" and near(p, on.Position, 13) then
		if on:GetAttribute("Fallen") then
			Tolls.ring(p, on)
		else
			Director.ring(p.player)
		end
	end
end

-- something's got hold of them, and they'd sooner it hadn't
function ACTS.wrench(p: People.Person, k: any)
	if not Lodgers.wrench(p, num(k, 0, 1)) and not Wendigos.wrench(p, num(k, 0, 1)) then
		Strand.wrench(p, num(k, 0, 1))
	end
end

-- the cap across the end of it; and away
function ACTS.flare(p: People.Person, look: any)
	if typeof(look) == "Vector3" then
		Flares.throw(p, dir(look))
	else
		Flares.strike(p)
	end
end

-- a tin, or a pebble
function ACTS.toss(p: People.Person, what: any, look: any)
	Toss.throw(p, what, dir(look))
end

-- the chain in the foreman's office
function ACTS.pull(p: People.Person, what: any)
	local on = isPart(what)
	if on and on == Harbour.pull and near(p, on.Position, 11) then
		Works.blow(p.player)
	end
end

-- a can in the engine, and over with the lever
function ACTS.horn(p: People.Person, what: any)
	local on = isPart(what)
	if on and on == Harbour.lever and near(p, on.Position, 11) and (p.counts.fuel or 0) > 0 and Horn.sound(p.player) then
		People.use(p, "fuel", 1)
	end
end

function ACTS.fall(p: People.Person, v: any)
	local x = num(v, 0, 90)
	if x > 31 then
		p.ankle = math.min(1, p.ankle + (x - 27) * 0.045 * p.sk.ankle)
		People.hurt(p, (x - 30) * 1.7, p.pos, "fall")
	end
end

local budget: { [Player]: number } = {}
Net.Act.OnServerEvent:Connect(function(player: Player, act: any, ...: any)
	local p = People.all[player]
	local f = if type(act) == "string" then ACTS[act] else nil
	local b = budget[player] or 30
	if not p or not p.alive or not f or b <= 0 or (p.down and act ~= "yield") or Crossing.going[player] then
		return
	end
	budget[player] = b - 1
	f(p, ...)
	if Handbells.BREAKS[act] then
		Handbells.broke(p)
	end
end)

-- the sounds a body makes. The device says how loud; the server decides how loud it can possibly have been.
local MOST: { [string]: number } = { step = 74, breath = 58, gasp = 66, cough = 68, voice = 74, swing = 60, hit = 86, glass = 66, thicket = 62, twig = 60, body = 48, door = 60, land = 78, item = 60, splash = 74, swim = 58 }
Net.Noise.OnServerEvent:Connect(function(player: Player, kind: any, at: any, level: any, carry: any)
	local p = People.all[player]
	local most = if type(kind) == "string" then MOST[kind] else nil
	if p and p.alive and most and typeof(at) == "Vector3" and near(p, at, 14) then
		local n = num(level, 0, most)
		if kind=="step" and (p.counts.quiver or 0)>0 and (p.counts.arrows or 0)+(p.counts.blunts or 0)>0 then
			n = math.max(0,n-4)
		end
		if kind == "step" and p.sk.step ~= 0 then
			n = math.max(0, n + p.sk.step)
		end
		if kind == "step" and (next(p.outfit) or Outfit.extra(p.slots) > 0) then
			n = math.max(0, n + Outfit.sum(p.outfit, p.wet, Outfit.extra(p.slots)).loud) -- plate rings, oilskin rustles, and felt hardly touches the floor
		end
		-- the cry you go down with is the last of you, as far as whatever did it's concerned
		if not p.down or os.clock() - p.fellAt > 1.2 then
			Noise.emit(at, n - 14 * (1 - People.fresh(p)), num(carry, 0, 1), player, kind)
		end
		-- the others hear it too. Steps and breath they work out for themselves, from watching you
		if kind ~= "step" and kind ~= "breath" then
			for _, q in People.list do
				if q ~= p and (q.pos - p.pos).Magnitude < 190 then
					Net.Crew:FireClient(q.player, p.seat, kind, at, n)
				end
			end
		end
	end
end)

-- where everyone's hands are goes straight on to everyone else
local chatter: { [Player]: number } = {}
Net.Crew.OnServerEvent:Connect(function(player: Player, b: any)
	local p = People.all[player]
	if not p or typeof(b) ~= "buffer" or buffer.len(b) ~= Crew.SIZE then
		return
	end
	local left = chatter[player] or 10
	if left < 1 then
		return
	end
	chatter[player] = left - 1
	p.pitch = Crew.pitch(b)
	for _, q in People.list do
		if q ~= p then
			Net.Crew:FireClient(q.player, p.seat, b)
		end
	end
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	Takedowns.forget(player)
	budget[player] = nil
	chatter[player] = nil
	slacken(player)
	task.spawn(Save.write, player, true) -- it's written up before anything else is touched
	Campfires.leave(player)
	Dogs.leave(player)
	Home.leave(player)
	People.gone(player)
end)

-- one thing going wrong mustn't stop the others: the clock runs on, and what's coming for you can always be seen
local function run(f: (number) -> (), dt: number)
	local ok, err = (xpcall :: any)(f, debug.traceback, dt)
	if not ok then
		Recorder.fault(tostring(err))
	end
end
Brain.fault = Recorder.fault
local stockIn = 12

RunService.Heartbeat:Connect(function(dt)
	run(Campfires.step,dt)
	run(Home.step, dt)
	run(Workshop.step, dt)
	dt = math.min(dt, 0.1)
	for player in budget do
		budget[player] = math.min(40, budget[player] + dt * 24)
	end
	for _, p in People.list do
		if not budget[p.player] then
			budget[p.player] = 30
		end
		chatter[p.player] = math.min(12, (chatter[p.player] or 12) + dt * 26)
	end
	run(People.step, dt)
	run(Brain.step, dt)
	run(Flock.step, dt)
	run(Tolls.step, dt)
	run(Director.step, dt)
	run(Swell.step, dt)
	run(Gulls.step, dt)
	if coast then
		run(Horn.step, dt)
		run(Works.step, dt)
		run(Strand.step, dt)
		run(Copse.step, dt)
		run(Searchers.step, dt)
		run(Repeaters.step, dt)
		run(Bellwethers.step, dt)
	else
		run(Queue.step, dt)
	end
	run(Boat.step, dt)
	run(Storm.step, dt)
	run(Barrels.step, dt)
	run(Sleep.step, dt)
	run(TheSet.step, dt)
	run(Trades.step, dt)
	run(Paths.step, dt)
	run(Sawyer.step, dt)
	run(Lodgers.step, dt)
	run(Climbers.step, dt)
	run(Wendigos.step, dt)
	run(Goats.step, dt)
	run(Dogs.step, dt)
	run(Roster.step, dt)
	run(Kitchen.step, dt)
	run(Forage.step, dt)
	run(Archery.step, dt)
	run(Flares.step, dt)
	run(Toss.step, dt)
	run(Fires.step, dt)
	run(Command.step, dt)
	stockIn -= dt
	if stockIn < 0 then
		stockIn = 12
		run(restock, dt)
	end
end)

-- What they'd like the voice on the title to know: what's on their page
-- No county has been installed yet. Leave the page untouched until the
-- receiving server acquires the same save through Save.load.
local reserved = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
local departures: {[Player]: number} = setmetatable({}, {__mode="k"}) :: any
local turned: {[Player]: boolean} = setmetatable({}, {__mode="k"}) :: any -- (sent off, and sent back)
local function failed(player: Player, reason: string)
	departures[player] = nil
	if player.Parent then Net.Tell:FireClient(player,"tripFailed",reason) end
end
if not RunService:IsStudio() then
	local service = game:GetService("TeleportService")
	service.TeleportInitFailed:Connect(function(player)
		if departures[player] then
			turned[player] = true
			failed(player,"The road is closed. Try again or play here.")
		end
	end)
end

-- What came over the road with them, from the server they set it up on: what sort of county, and whether it's to be a new one
local function brought(player: Player): any
	local data = Crossing.label(player)
	return if data and (reserved or Crossing.came[player]) then data else nil
end

local function solo(player: Player, what: any)
	if reserved or People.all[player] then return end
	if RunService:IsStudio() then
		failed(player,"Studio cannot open a solo server.")
		return
	end
	if departures[player] and os.clock() - departures[player] < 20 then return end
	departures[player] = os.clock()
	local ok = pcall(function()
		-- (it goes by a name we've given it, which they take with them: for whenever they've left it and want to go home, Crossing)
		local id = Crossing.new()
		for try = 1, 2 do
			-- (and if that's no good, there or on the way: the way it always was, with no name to it)
			local named = try == 1 and not turned[player]
			local went, err = pcall(function()
				local options = Instance.new("TeleportOptions")
				if named then options.ReservedServerId = id else options.ShouldReserveServer = true end
				options:SetTeleportData({ terms = if type(what) == "table" then Terms.write(Terms.read(what.terms)) else nil, over = type(what) == "table" and what.over == true, id = if named then id else nil })
				game:GetService("TeleportService"):TeleportAsync(game.PlaceId,{player},options)
			end)
			if went then return elseif try == 2 then error(err) end
			Recorder.note(player, "crossing", "solo: " .. string.sub(tostring(err), 1, 200))
		end
	end)
	if not ok then failed(player,"Couldn't open a solo server. Try again or play here.") end
end

local settled: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function read(player: Player)
	local page = Save.page(player)
	local data = brought(player)
	if page and data and not settled[player] then
		-- they've been through all the menus once: they're only passing the sign
		settled[player] = true
		if data.over == true and not People.all[player] then
			Home.forget(player)
			Save.wipe(player)
			page = Save.page(player)
		end
		if Director.began == 0 and (reserved or #Lobby.room == 0) then
			Lobby.wanted = Terms.read(data.terms)
		end
	end
	if page then
		local kept = {}
		for _, plan in Plans do
			if page.kept[plan.name] then
				table.insert(kept, plan.title or plan.name)
			end
		end
		Net.Tell:FireClient(player, "page", { state = Save.state[player], solo = reserved, go = data ~= nil, terms = page.terms, day = page.day, hour = page.hour, kept = kept, told = page.told, chosen = page.chosen, favorites = page.favorites, pinned = page.pinned })
	end
end

local coming: { [Player]: boolean } = {}
local function enter(player: Player)
	if coming[player] or not workspace:GetAttribute("Raised") then
		return
	end
	coming[player] = true
	Crossing.hold(player)
	-- whoever's first brings the county with them, so nobody comes in ahead of their own page
	local page = Save.page(player)
	coming[player] = nil
	if not page or not player.Parent then
		return
	end
	Brain.describe(player)
	Wendigos.describe(player)
	Flares.describe(player)
	Fires.describe(player)
	if not People.all[player] then
		Lobby.enter(player)
		Home.arrive(player, page)
	end
	local p = People.all[player]
	if p then
		People.sendBag(p)
		People.sendBody(p, true)
	end
	for id, h in Director.houses do
		Net.Tell:FireClient(player, "house", id, h.state, math.max(0, h.till - os.clock()))
	end
	Crossing.landed(player)
end

-- somebody new: tell them who's already here, then let them in
Net.Report.OnServerEvent:Connect(function(player: Player, kind: any, what: any)
	if kind == "page" then
		read(player)
	elseif kind == "solo" then
		solo(player, what)
	elseif kind == "room" then
		Lobby.sit(player, what == true)
	elseif kind == "terms" then
		Lobby.ask(player, what)
	elseif kind == "ready" then
		departures[player] = nil
		enter(player)
	elseif kind == "over" and not People.all[player] then
		Home.forget(player)
		Save.wipe(player)
		read(player)
	elseif kind == "told" and type(what) == "string" and #what < 24 then
		-- a tip they've had, and needn't have again
		local page = Save.pages[player]
		if page then
			page.told[what] = true
		end
	elseif kind == "notebook" and type(what) == "table" then
		local page = Save.pages[player]
		if page and type(what.key)=="string" and Recipes.by[what.key] and type(what.on)=="boolean" then
			if what.pin then
				page.pinned = if what.on then what.key else nil
			else
				local favorites = page.favorites or {}
				favorites[what.key] = if what.on then true else nil
				page.favorites = favorites
			end
		end
	elseif kind == "chosen" and type(what) == "table" then
		local page = Save.pages[player]
		if page then
			local n = 0
			table.clear(page.chosen)
			for k, v in what do
				n += 1
				if n <= 24 and type(k) == "string" and #k < 24 and ((type(v) == "number" and v == v and math.abs(v) < 1e6) or type(v) == "boolean") then
					page.chosen[k] = v
				end
			end
		end
	end
end)
