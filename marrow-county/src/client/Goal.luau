--!strict
-- What you'd have chalked on the back of your hand: the one thing to do next, worked out from how things stand. It's said
-- when it changes, when you come round, and when you've stood still a while with nothing near you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"))
local Body = require(script.Parent.Body)
local Doors = require(script.Parent.Doors)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Interact = require(script.Parent.Interact)
local Sky = require(script.Parent.Sky)

local Goal = { key = "", head = "", line = "", died = 0, struck = false }

local HOUSE, ROOM = 1, { 117, 110 } -- the farmhouse; the bedroom's door and its window

local clock, due, still, said = 0, 0, 0, -1e3
local till = 0
local reached = false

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
	return Interact.bag.counts[name] or 0
end

local function now(): (string, string, string)
	local state = Interact.house[HOUSE] or "knot"
	if state == "siege" then
		return "siege", "KEEP THEM OUT", "Hold the door, board what breaks, hit what gets in. It stops when it goes quiet."
	elseif state == "open" then
		return "open", "PACK THE CRACK", "In the bedroom, where the knot was. Before they come round again."
	elseif state == "sealed" then
		if Sky.hour > 12 or Sky.hour < 5.5 then
			return "night", "LAST UNTIL MORNING", "The house is yours. Nothing gets up in it now, and if you die you'll wake here."
		end
		return "done", "YOU KEPT THE HOUSE", "This is as far as the road goes for now. There's more of the county to come."
	end
	if not reached then
		if Goal.died > 0 then
			return "back", "GET BACK TO THE FARMHOUSE", "Your body got up and walked off with your things. Its torch is still on."
		end
		return "road", "GET TO THE FARMHOUSE", "Up the road and over the bridge. There's a lamp lit on the porch."
	end
	local boards = 0
	for _, id in ROOM do
		local w = Doors.by[id]
		boards += if w then math.min(2, Doors.count(w)) else 0
	end
	local heavy, nailer = tools()
	if boards < 4 and not Goal.struck then
		if not nailer then
			return "hammer", "FIND A HAMMER", "On the porch bench, left of the front door. Or in the red shed."
		elseif count("plank") < 1 or count("nails") < 2 then
			return "wood", "FIND PLANKS AND NAILS", "On the porch, in the workroom to the right, and in the red shed."
		end
		return "room", "BOARD UP THE BEDROOM", "Back of the house, on the left: its door and its window, with you inside."
	elseif not heavy then
		return "heavy", "FIND SOMETHING HEAVY", "A hammer, a crowbar, a hatchet. Bare hands won't break the knot."
	end
	return "knot", "BREAK THE KNOT", "In the corner of the bedroom. They'll all hear it go, so be ready to hold the house."
end

local function say(secs: number)
	said, still = clock, 0
	Hud.goal(Goal.head, Goal.line, secs, Goal.key == "siege")
end

-- you've come round again, somewhere else and with nothing
function Goal.again()
	Goal.died += 1
	reached = false
	Goal.key = ""
	due = 6
end

-- they've been called: how long until they stop
function Goal.siege(secs: number)
	till = clock + secs
end

function Goal.step(dt: number)
	clock += dt
	due -= dt
	local left = if Interact.house[HOUSE] == "siege" then till - clock else 0
	Hud.tally(if left > 0 then string.format("%d:%02d", left // 60, math.floor(left) % 60) elseif Interact.house[HOUSE] == "siege" then "CLEAR THE HOUSE" else "")
	if due > 0 or not Body.alive then
		return
	end
	due = 0.4
	reached = reached or (Body.feet * Vector3.new(1, 0, 1)).Magnitude < 37
	local key, head, line = now()
	if key ~= Goal.key then
		Goal.key, Goal.head, Goal.line = key, head, line
		say(8)
		return
	end
	still = if Body.speed < 0.5 and Herd.fear < 0.35 and not Interact.active and not Interact.bracing then still + 0.4 else 0
	if still > 7 and clock - said > 45 then
		say(5)
	end
end

return Goal
