--!strict
-- What you'd have chalked on the back of your hand: the one thing to do next, worked out from how things stand. It's said
-- when it changes, when you come round, and when you've stood still a while with nothing near you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Day = require(Shared:WaitForChild("Day"))
local Items = require(Shared:WaitForChild("Items"))
local Land = require(Shared:WaitForChild("Land"))
local Plans = require(Shared:WaitForChild("Plans"))
local Sea = require(Shared:WaitForChild("Sea"))
local Boat = require(script.Parent.Boat)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Doors = require(script.Parent.Doors)
local Fallen = require(script.Parent.Fallen)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Interact = require(script.Parent.Interact)
local Others = require(script.Parent.Others)
local Rest = require(script.Parent.Rest)
local River = require(script.Parent.River)
local Sky = require(script.Parent.Sky)
local Horn = require(script.Parent.Horn)
local Swell = require(script.Parent.Swell)

local Goal = { key = "", head = "", line = "", died = 0, struck = {} :: { [number]: boolean } }

-- Where it's heading: the farmhouse first, then Tallow, then down to the water, and across it
local ORDER = { "woods", "town", "slip", "point" }
-- where the things you need are, in each of them
local FIND: { [string]: { hammer: string, wood: string, heavy: string } } = {
	woods = { hammer = "On the porch bench, left of the front door. Or in the red shed.", wood = "On the porch, in the workroom to the right, and in the red shed.", heavy = "A hammer, a crowbar, a hatchet. Bare hands won't break the knot." },
	town = { hammer = "Hollis Hardware, near the west end of Main Street.", wood = "Hollis Hardware has both, at the back. So has most furniture, if you take it apart.", heavy = "A hammer, a sledge, a crowbar. Hollis Hardware, near the west end of Main Street." },
	slip = { hammer = "The ship's chandler, on the street, across from the pier.", wood = "The boat shed by the slipway has planks, and so has the chandler.", heavy = "There's a wrench and a sledge in the boat shed, by the slipway." },
	point = { hammer = "The keeper kept one in the cottage bedroom.", wood = "There's a plank in the cottage, and nails in the bedroom. After that, take the furniture apart.", heavy = "There's a spade by the cottage stove. That would do it." },
}
-- the way to each, and what it's called, for somebody who's done with where they are
local function crossing(): string
	local day, hour = Sky.day, Sky.hour
	if Sea.tide(day, hour) < Sea.DRY then
		return "West along the beach, and follow the stakes. The bar's dry till " .. Day.written((hour + Sea.when(day, hour, Sea.DRY, false)) % 24) .. "."
	end
	return "The sea's over the bar. There'll be a way across at " .. Day.written((hour + Sea.when(day, hour, Sea.DRY, true)) % 24) .. "."
end
local WAY: { [string]: { head: string, line: (from: string) -> string } } = {
	woods = { head = "HARLAN'S FARMHOUSE", line = function(from: string)
		return (if from == "town" then "West along the road" else "Up through Tallow, west along the road") .. " and left at the signpost. There's a lamp lit on the porch."
	end },
	town = { head = "FOLLOW THE ROAD TO TALLOW", line = function(from: string)
		return (if from == "woods" then "Back down to the signpost, then east." else "Up the hill from the harbour.") .. " It's a town: medicine, tools, and more than one place to hold."
	end },
	slip = { head = "GO DOWN TO THE WATER", line = function(from: string)
		return if from == "point" then "Back across the bar, when there is one." else (if from == "town" then "South" else "Through Tallow, and south") .. " at the crossroads, down past the mill. There's a harbour at the bottom, and the cannery whistle still goes."
	end },
	point = { head = "CROSS TO GANNET POINT", line = crossing },
}

local clock, due, still, said = 0, 0, 0, -1e3
local till = 0
local reached: { [number]: boolean } = {}

-- something heavy enough to break it with, and something that will drive a nail
local function tools(): (boolean, boolean)
	local heavy, nailer = false, false
	for _, t in Interact.bag.tools :: { any } do
		local i = Items.all[t.name]
		if i then
			heavy = heavy or i.blunt + i.blade * 0.3 >= 15
			nailer = nailer or (i.nails or 0) > 0
		end
	end
	return heavy, nailer
end

local function count(name: string): number
	return Items.have(Interact.bag.counts, name) -- (in the chest's as good as on you)
end

local function named(m: Others.Mate): string
	local who = string.upper(m.player.DisplayName)
	return if #who > 14 then string.sub(who, 1, 13) .. "…" else who
end

local function clocked(secs: number): string
	return string.format("%d:%02d", secs // 60, math.floor(secs) % 60)
end

-- what a building's called, in the middle of a sentence
function Goal.called(id: number): string
	local name = string.lower((Plans[id] and Plans[id].title) or "a house")
	if string.sub(name, 1, 4) == "the " or string.sub(name, 1, 2) == "a " then
		return name
	end
	return (string.gsub(name, "%f[%a]%a", string.upper))
end

-- how far off it is
local NEAR = 70
local function off(id: number): number
	return math.sqrt((Plans[id].x - Body.feet.X) ^ 2 + (Plans[id].z - Body.feet.Z) ^ 2)
end

-- the nearest building with a knot in it still standing, in one stretch of country, and how far off
local function nearest(where: string): (number?, number)
	local best: number?, far = nil, 1e9
	for id, plan in Plans do
		if plan.lair and Land.country(Vector3.new(plan.x, 0, plan.z)) == where and (Interact.house[id] or "knot") ~= "sealed" then
			local d = off(id)
			if d < far then
				best, far = id, d
			end
		end
	end
	return best, far
end

-- Which way, from how you're standing; and how far
local WAYS = { "Straight ahead", "Ahead and to your right", "To your right", "Behind you, to the right", "Behind you", "Behind you, to the left", "To your left", "Ahead and to your left" }
function Goal.way(at: Vector3): string
	local d = (at - Body.feet) * Vector3.new(1, 0, 1)
	if d.Magnitude < 22 then
		return "Close by"
	end
	local f = Body.heading(Body.yaw)
	local turn = math.atan2(-f.Z * d.X + f.X * d.Z, f:Dot(d))
	return string.format("%s, %d studs off", WAYS[math.round(turn / (math.pi / 4)) % 8 + 1], math.round(d.Magnitude / 10) * 10)
end

-- and the same, as where something's coming from
local FROM = { "in front of you", "the right, ahead of you", "your right", "the right, behind you", "behind you", "the left, behind you", "your left", "the left, ahead of you" }
local function toward(d: Vector3): string
	local f = Body.heading(Body.yaw)
	return FROM[math.round(math.atan2(-f.Z * d.X + f.X * d.Z, f:Dot(d)) / (math.pi / 4)) % 8 + 1]
end

local mine: { at: Vector3, lying: boolean }? = nil
local mineTill = 0

local function now(): (string, string, string)
	if Body.fallen then
		return "down", "LIE STILL", "Don't move and they'll lose interest. Someone has to pull you up before time runs out."
	end
	local mate = Others.down()
	if mate then
		return "lift" .. mate.seat, "GET " .. named(mate) .. " UP", if mate.dist < 14 then "They're down. Hold the button till they're up." else string.format("They're down, %d studs off. Get to them in time.", math.round(mate.dist / 10) * 10)
	end
	-- while the horn's going there's nothing out there that's any trouble to you, unless you make it
	if Horn.going then
		local point = Land.country(Body.feet) == "point"
		return "horn", if point then "THE HORN'S GOING" else "THE HORN'S GOING ON GANNET POINT", "They're all off to the water, deaf and blind to you till it stops. Hit one and it'll remember you. Dowsers don't hear it."
	end
	-- the one night there's nothing else to be done but that
	local swell, swellHead, swellLine = Swell.goal(Acoustics.houseAt(Body.feet + Vector3.new(0, 3, 0)) ~= nil, toward)
	if swell and swell ~= "swelleve" then
		return swell, swellHead, swellLine
	end
	-- nobody should be told to set off for town with an hour of light left
	local late = Sky.hour > 16 or Sky.hour < 5.5
	-- the house they've been called to, or one that's been held and not packed yet. You may have woken up a long way from it
	local id0: number?, state0, far0 = nil, "", 1e9
	for id, state in Interact.house do
		if state == "siege" or state == "open" then
			local d = off(id) + (if state == "siege" then 0 else 1) + (if off(id) < NEAR then 0 else if state == "open" then 1e3 else 2e3)
			if d < far0 then
				id0, state0, far0 = id, state, d
			end
		end
	end
	if id0 then
		local lair = Plans[id0].lair
		local room = if lair then lair.room else "the corner"
		if far0 < NEAR + 1 then
			if state0 == "siege" then
				return "siege", "KEEP THEM OUT", "Hold the door, board what breaks, hit what gets in. It stops when it goes quiet."
			end
			return "open" .. id0, "PACK THE CRACK", "In " .. room .. ", where the knot was. Before they come round again."
		elseif state0 == "siege" then
			return "again" .. id0, "GET BACK TO " .. string.upper(Goal.called(id0)), "The knot's gone, and they're all over the place. It isn't yours till it's gone quiet and you've packed the crack."
		elseif late then
			return "later" .. id0, "LAST UNTIL MORNING", "You held " .. Goal.called(id0) .. ". Go back when it's light, and pack the crack in " .. room .. "."
		end
		return "again" .. id0, "GO BACK TO " .. string.upper(Goal.called(id0)), "You held it. Pack the crack in " .. room .. ", where the knot was, and it's yours."
	end
	if swell then
		return swell, swellHead, swellLine
	end
	-- indoors, in a house of their own, after dark
	local house = if Sky.hour > 18.6 or Sky.hour < 5.2 then Acoustics.houseAt(Body.feet + Vector3.new(0, 3, 0)) else nil
	if house and Interact.house[house.id] == "sealed" then
		return "sleep" .. house.id, "SLEEP, IF YOU CAN", if Rest.others() then "Find somewhere to lie down and keep still. The night goes by once you're all asleep." else "Find somewhere to lie down and keep still, and the night goes by."
	end
	if mine and clock < mineTill then
		local way = Goal.way(mine.at)
		return "mine", "GET YOUR PACK BACK", way .. (if mine.lying then ": it's lying there, with everything still in it." else ": your body was last seen there, walking off with your things. Its torch is still on.")
	end
	if River.on then
		return River.goal(Boat.seat ~= nil, late)
	elseif Boat.seat then
		return "aboard", "SHE'S YOURS", "Past the buoy it's nothing but fog, and on the other side of that there's a river. They say Ellery's up it. Take what you can carry, and go by daylight."
	end
	local here = Land.country(Body.feet)
	local id, far = nearest(here)
	local boat, boatHead, boatLine = Boat.goal()
	if boat and here == "slip" and not late and (not id or Boat.near < 55) then
		-- you've nowhere left to keep down there, or you're stood looking at her
		return boat, boatHead, boatLine
	end
	if id and far < 37 then
		reached[id] = true
	elseif id and not (reached[id] and far < 90) then
		reached[id] = false
	end
	if not id then
		-- there's nowhere left to keep round here
		if late then
			return "night", "LAST UNTIL MORNING", if here ~= "woods" then "What you've sealed is yours. Nothing gets up in it now, and if you die you'll wake there." else "The house is yours. Nothing gets up in it now, and if you die you'll wake here."
		end
		for _, to in ORDER do
			if to ~= here and nearest(to) then
				return "to " .. to, WAY[to].head, WAY[to].line(here)
			end
		end
		if boat then
			return boat, boatHead, boatLine
		elseif Boat.phase == "out" then
			return "ellery", "GO UP THE RIVER", "You've kept every house there is to keep. Take the boat out past the buoy, and into the fog. Ellery's on the other side of it."
		end
		return "done", "THE COUNTY'S QUIET", "You've kept every house there is to keep. What's left is the light on Gannet Point, and that's locked. The keys went with Ellis."
	end
	if not reached[id] then
		if here == "town" then
			return "town", "FIND SOMEWHERE TO HOLD", "Past the crossroads, on the left: the sheriff's office, and the big grey house after it."
		elseif here == "slip" then
			return "slip", "FIND SOMEWHERE TO HOLD", "The bunkhouse, on the right as the road comes down. Or the harbour office, out on the quay."
		elseif here == "point" then
			return "point", "GET TO THE COTTAGE", "The keeper's, up at the top by the light."
		elseif Goal.died > 0 then
			return "back", "GET BACK TO THE FARMHOUSE", if mine then "Your body got up and walked off with your things. Its torch is still on." else "Up the road and over the bridge. There's a lamp lit on the porch."
		end
		return "road", "GET TO THE FARMHOUSE", "Up the road and over the bridge. There's a lamp lit on the porch."
	end
	local lair = Plans[id].lair
	if not lair then
		return "", "", ""
	end
	local find = FIND[here] or FIND.woods
	local boards = 0
	for _, gap in lair.hold do
		local w = Doors.by[id * 100 + gap]
		boards += if w then math.min(2, Doors.count(w)) else 0
	end
	local heavy, nailer = tools()
	if boards < #lair.hold * 2 and not Goal.struck[id] then
		if not nailer then
			return "hammer", "FIND A HAMMER", find.hammer
		elseif count("plank") < 1 or count("nails") < 2 then
			return "wood", "FIND PLANKS AND NAILS", find.wood
		end
		return "room" .. id, "BOARD UP " .. string.upper(lair.room), lair.how
	elseif not heavy then
		return "heavy", "FIND SOMETHING HEAVY", find.heavy
	end
	return "knot" .. id, "BREAK THE KNOT", "In the corner of " .. lair.room .. ". They'll all hear it go, so be ready to hold the place."
end

-- the one they've been called to, if any
local function called(): boolean
	for _, state in Interact.house do
		if state == "siege" then
			return true
		end
	end
	return false
end

local function say(secs: number)
	said, still = clock, 0
	Hud.goal(Goal.head, Goal.line, secs, Goal.key == "siege" or Goal.key == "down" or (string.sub(Goal.key, 1, 5) == "swell" and Goal.key ~= "swelleve") or string.sub(Goal.key, 1, 4) == "lift")
end

-- you've come round again, somewhere else and with nothing
function Goal.again()
	Goal.died += 1
	reached = {}
	Goal.key = ""
	due = 6
end

-- Whereabouts what you had on you is: where the one that's walking about in it was last seen, or where it's lying
function Goal.lost(at: Vector3?, lying: boolean?)
	if at and not mine then
		mineTill = clock + 720 -- after that you'll have better things to do, and it's still where it is
	elseif mine and lying and not mine.lying then
		mineTill = math.max(mineTill, clock + 240)
	end
	mine = if at then { at = at, lying = lying == true } else nil
end

-- they've been called: how long until they stop
function Goal.siege(secs: number)
	till = clock + secs
end

function Goal.step(dt: number)
	clock += dt
	due -= dt
	local siege = called()
	local left = if siege then till - clock else 0
	Hud.tally(if Body.fallen and Body.alive then clocked(Fallen.left) elseif left > 0 then clocked(left) elseif siege then "CLEAR THE HOUSE" elseif Horn.going then clocked(Horn.left()) elseif Swell.phase == "wave" then Swell.wave .. " OF " .. Swell.of elseif Swell.phase == "in" and Swell.left() > 0 then clocked(Swell.left()) else "")
	local a = Interact.active
	local lifting = a ~= nil and a.key == "lift"
	Hud.busy = lifting or (Body.fallen and Body.alive)
	if lifting then
		Hud.unsay()
	end
	local mate = if Body.alive and not Body.fallen and not lifting then Others.down() else nil
	Hud.beacon(if mate then mate.pos + Vector3.new(0, 2.6, 0) else nil, if mate then named(mate) else nil, if mate then mate.secs else nil)
	if Caught.by then
		-- (one thing at a time)
		Hud.unsay()
		return
	elseif due > 0 or not Body.alive then
		return
	end
	due = 0.4
	local key, head, line = now()
	if key ~= Goal.key then
		Goal.key, Goal.head, Goal.line = key, head, line
		say(8)
		return
	end
	Goal.line = line -- (the tide's always turning)
	Hud.reword(head, line)
	still = if Body.speed < 0.5 and Herd.fear < 0.35 and not Interact.active and not Interact.bracing then still + 0.4 else 0
	if still > 7 and clock - said > 45 then
		say(5)
	end
end

return Goal
