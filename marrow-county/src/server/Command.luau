--!strict
-- What /command opens: the test panel, for whoever's game this is and whoever they've asked to try it out. The panel's
-- only buttons. What they do is done here, and every time one's pressed so is finding out who pressed it: a stranger who
-- knew what to say would get nothing for it, not even a no.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Shared = ReplicatedStorage.Shared
local County = require(Shared.County)
local Day = require(Shared.Day)
local Guns = require(Shared.Guns)
local Hull = require(Shared.Hull)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Lessons = require(Shared.Lessons)
local Nav = require(Shared.Nav)
local Ways = require(Shared.Paths)
local Net = require(Shared.Net)
local Rules = require(Shared.Swell)
local Weather = require(Shared.Weather)
local Bellwethers = require(script.Parent.Bellwethers)
local Boat = require(script.Parent.Boat)
local Brain = require(script.Parent.Brain)
local Climbers = require(script.Parent.Climbers)
local Copse = require(script.Parent.Copse)
local Coroner = require(script.Parent.Coroner)
local Crossing = require(script.Parent.Crossing)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Goats = require(script.Parent.Goats)
local Horn = require(script.Parent.Horn)
local Landing = require(script.Parent.Landing)
local Lodgers = require(script.Parent.Lodgers)
local Noise = require(script.Parent.Noise)
local Paths = require(script.Parent.Paths)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Repeaters = require(script.Parent.Repeaters)
local Searchers = require(script.Parent.Searchers)
local Strand = require(script.Parent.Strand)
local Swell = require(script.Parent.Swell)
local TheSet = require(script.Parent.TheSet)
local Wendigos = require(script.Parent.Wendigos)
local World = require(script.Parent.World)
local Wardrobe = require(script.Parent.Wardrobe)

-- god: nothing can hurt them. ghost: nothing can see or hear them. noises: they're shown everything that's heard
type Wants = { god: boolean, ghost: boolean, noises: boolean, open: boolean }
type Deed = (player: Player, p: People.Person?, ...any) -> string?

local Command = {
	NAME = "/command",
	testers = {} :: { [string]: string }, -- by UserId: who's been asked, and what they're called
	held = false, -- the clock's stopped
	sky = "", -- what the weather's been told to do, if it has
}

local FLAT = Vector3.new(1, 0, 1)
local MOST = 60 -- as many as there can be about altogether, however often it's pressed
local EACH = 10 -- and at a time
local LIST = 60 -- how many testers there's room for
local rng = Random.new()
local wants: { [Player]: Wants } = {}
local budget: { [Player]: number } = {}
local asked: { [Player]: number } = {}

local LOOKS: { [string]: { string } } = {
	fresh = { "fresh_denim", "fresh_fisher", "fresh_nurse", "fresh_waitress" },
	resident = { "resident_logger", "resident_farmer", "resident_teacher" },
	crusted = { "crusted_miller", "crusted_pumps" },
	dowser = { "dowser_usher", "dowser_piano" },
}
-- what can be had for the asking, and how much of it comes at once
local GIVES: { [string]: number } = {
	hammer = 1, crowbar = 1, wrench = 1, hatchet = 1, machete = 1, bat = 1, axe = 1, spade = 1, sledge = 1, boathook = 1,
	flare = 3, fuel = 1, bottle = 3, crackers = 2, firejar = 2, nailbomb = 2, reed = 1, echotin = 1, clapper = 1, handbell = 1, nails = 30, plank = 4, rags = 4, food = 2, water = 2, tape = 2, vinegar = 2, medbox = 1,
	woolhat = 1, hardhat = 1, hockeyhelmet = 1, hardhatlamp = 1, headlamp = 1, workcoat = 1, oilskin = 1, hidecoat = 1, platevest = 1, deputyvest = 1, wraps = 1, gauntlets = 1, bracers = 1,
	chaps = 1, waders = 1, hideleggings = 1, rubberboots = 1, feltboots = 1, toecaps = 1, rucksack = 1, toolbelt = 1, sling = 1, hide = 4, cloth = 6, metal = 8, cord = 8, wood = 8, lampoil = 2, oar = 2, tar = 3, sailcloth = 1,
	gun38 = 1, pipe38 = 1, nailgun = 1, flaregun = 1, gun12 = 1, rifle = 1, lever = 1, crossbow = 1, arrows = 8, blunts = 8, round38 = 12, shell12 = 8, round762 = 10,
	pipe = 1, leg = 1, haft = 1, pole = 1, weight = 1, saw = 1, knife = 1, wire = 2, pipe_weight = 1, haft_saw = 1, pole_knife = 1, bat_spikes = 1,
}
-- where there is to go. Stood here, looking there
local PLACES: { [string]: { at: Vector3, to: Vector3 } } = {
	start = { at = World.start.Position, to = World.start.Position + World.start.LookVector * 20 },
	bridge = { at = Vector3.new(-4, 0, 236), to = Vector3.new(-7, 0, 200) },
	farm = { at = Vector3.new(4, 0, 58), to = Vector3.new(0, 0, 0) },
	town = { at = Land.TOWN + Vector3.new(0, 0, 46), to = Land.TOWN + Vector3.new(0, 0, -60) },
	harbour = { at = Land.SLIP + Vector3.new(0, 0, 14), to = Land.SLIP + Vector3.new(10, 0, 90) },
	point = { at = Land.POINT + Vector3.new(0, 0, -34), to = Land.POINT },
}
if County.land() == "ellery" then
	PLACES = {
		jetty = { at = Landing.moor + Vector3.new(-6, 0, 0), to = Landing.moor + Vector3.new(-60, 0, 0) },
		["waiting room"] = { at = Vector3.new(-106, 0, -12), to = Vector3.new(-106, 0, -32) },
		lock = { at = World.houses[2] * Vector3.new(0, 0, 24), to = World.houses[2].Position },
		camp = { at = Vector3.new(-212, 0, 72), to = Vector3.new(-226, 0, 84) },
		gate = { at = Vector3.new(-58, 0, -168), to = Vector3.new(0, 0, -182) },
		river = { at = Landing.moor + Vector3.new(-6, 0, 12), to = Landing.moor + Vector3.new(40, 0, 90) },
	}
end
local HOURS: { [string]: number } = { morning = 7, noon = 12, dusk = 17.6, night = 20.5 }

-- Who's asking ----------------------------------------------------------------------------------------------------------------

local boss: { [Player]: boolean } = {} -- worked out when they come in: for a group it means asking Roblox

local function owns(player: Player): boolean
	if RunService:IsStudio() then
		return true
	elseif game.CreatorType ~= Enum.CreatorType.Group then
		return player.UserId == game.CreatorId
	elseif boss[player] == nil then
		local ok, rank = pcall(function()
			return (player :: any):GetRankInGroup(game.CreatorId)
		end)
		if not ok then
			return false -- and ask again another time
		end
		boss[player] = rank == 255
	end
	return boss[player] == true
end

local function may(player: Player): string?
	return if owns(player) then "owner" elseif Command.testers[tostring(player.UserId)] then "tester" else nil
end
Command.may = may
Paths.may = function(player: Player): boolean
	return may(player) ~= nil
end

-- The list, which goes with the game and not with the server: anyone added in one can use it in all of them
local store: DataStore? = nil
local readAt = -1e9

local function tidy(x: any): { [string]: string }
	local out = {}
	local n = 0
	if type(x) == "table" then
		for id, name in x do
			if type(id) == "string" and tonumber(id) and type(name) == "string" and n < LIST then
				n += 1
				out[id] = string.sub(name, 1, 24)
			end
		end
	end
	return out
end

local function read(every: number)
	if store and os.clock() - readAt > every then
		readAt = os.clock()
		local ok, got = pcall(function()
			return ((store :: DataStore):GetAsync("list"))
		end)
		if ok then
			Command.testers = tidy(got)
		else
			Recorder.fault("panel: the list couldn't be read: " .. tostring(got))
		end
	end
end

-- name: what they're called, or nothing to have them off it
local function write(id: string, name: string?): boolean
	Command.testers[id] = name :: any
	if not store then
		return false
	end
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync("list", function(old: any)
			local list = tidy(old)
			list[id] = name :: any
			return list
		end)
	end)
	if not ok then
		Recorder.fault("panel: the list couldn't be kept: " .. tostring(err))
	end
	return ok
end

-- What the panel's told -------------------------------------------------------------------------------------------------------

local function want(player: Player): Wants
	local w = wants[player]
	if not w then
		w = { god = false, ghost = false, noises = false, open = false }
		wants[player] = w
	end
	return w
end

local function state(player: Player): any
	local rank = may(player)
	if not rank then
		return nil
	end
	local w = want(player)
	local list: { { id: string, name: string } }, here: { { id: string, name: string } } = {}, {}
	if rank == "owner" then
		for id, name in Command.testers do
			table.insert(list, { id = id, name = name })
		end
		table.sort(list, function(a, b)
			return string.lower(a.name) < string.lower(b.name)
		end)
		for _, q in Players:GetPlayers() do
			if q ~= player then
				table.insert(here, { id = tostring(q.UserId), name = q.Name })
			end
		end
	end
	return { rank = rank, god = w.god, ghost = w.ghost, noises = w.noises, still = Brain.still, calm = Director.calm, held = Command.held, sky = Command.sky, lessons = Coroner.levels(), testers = list, here = here }
end

-- open: put it up, or away if it's up already
local function tell(player: Player, open: boolean?)
	Net.Tell:FireClient(player, "test", "state", state(player), open == true)
end

local function tellAll()
	for player, w in wants do
		if w.open and may(player) then
			tell(player)
		end
	end
end

local function say(player: Player, line: string)
	Net.Tell:FireClient(player, "test", "said", line)
end

-- Somebody's typed it. If the list says no, that may only be because it's an old one
function Command.ask(player: Player)
	if os.clock() - (asked[player] or -9) < 0.8 then
		return -- (chat has two ways of telling us)
	end
	asked[player] = os.clock()
	if not may(player) then
		read(20)
	end
	if may(player) and player.Parent then
		want(player).open = true
		tell(player, true)
		Recorder.note(player, "panel", "opened by the " .. may(player) :: string)
	end
end

-- What it does ----------------------------------------------------------------------------------------------------------------

local function num(x: any, lo: number, hi: number, or_: number): number
	return if type(x) == "number" and x == x then math.clamp(x, lo, hi) else or_
end

-- Somewhere in the county, on something
local function spot(x: any): Vector3?
	if typeof(x) ~= "Vector3" or x ~= x or x.Magnitude > 4000 then
		return nil
	end
	local at = Vector3.new(math.clamp(x.X, Land.MIN.X + 6, Land.MAX.X - 6), x.Y, math.clamp(x.Z, Land.MIN.Z + 6, Land.MAX.Z - 6))
	return Vector3.new(at.X, Footing.height(at + Vector3.yAxis), at.Z)
end

-- Room for one near there, that isn't inside anything
local function room(at: Vector3, r: number): Vector3
	local cell = Nav.cell(at)
	local p = Footing.clear(at, Vector3.zero, cell, r)
	if cell > 0 then
		p = Footing.confine(p, cell, r)
	end
	return Vector3.new(p.X, Footing.height(Vector3.new(p.X, at.Y + 1, p.Z)), p.Z)
end

-- The same, for what won't go in a house: there, or the nearest place out of doors to it. And whether that's where they said
local function outside(at: Vector3, r: number): (Vector3?, boolean)
	if Nav.cell(at) == 0 then
		return room(at, r), true
	end
	for far = 10, 70, 6 do
		for i = 0, 11 do
			local x, z = at.X + math.cos(i * math.pi / 6) * far, at.Z + math.sin(i * math.pi / 6) * far
			local p = spot(Vector3.new(x, Land.height(x, z) + 1, z))
			if p and Nav.cell(p) == 0 and Footing.deep(p, p.Y) < 1 then
				-- (with room all round it: it hasn't been put up against the wall)
				local q = room(p, r)
				if Nav.cell(q) == 0 and ((q - p) * FLAT).Magnitude < 1 then
					return q, false
				end
			end
		end
	end
	return nil, false
end

-- the first there, and the rest round about it like seeds in a sunflower
local function ring(at: Vector3, i: number, gap: number): Vector3
	local r, a = gap * math.sqrt(i - 1), (i - 1) * 2.39996
	return at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local function house(at: Vector3): (number?, number)
	local best: number?, far = nil, 1e9
	for id, cf in World.houses do
		local d = ((cf.Position - at) * FLAT).Magnitude
		if d < far then
			best, far = id, d
		end
	end
	return best, far
end

-- It knows where they are, and it isn't pleased
local function rouse(w: Brain.Infected, p: People.Person)
	local ear = Noise.ears[w.id]
	if w.kind == "wendigo" then
		local g = Wendigos.all[w.id]
		if g then
			g.prey, g.at, g.sure = p, p.pos, 1
		end
	elseif w.kind == "repeater" then
		local m = Repeaters.all[w.id]
		if m then
			Repeaters.ask(m)
		end
	elseif w.kind == "bellwether" then
		local m = Bellwethers.all[w.id]
		if m then
			Bellwethers.rouse(m, p)
		end
	elseif w.kind == "searcher" then
		local m = Searchers.all[w.id]
		if m then
			Searchers.rouse(m, p)
		end
	elseif w.aloft then
		local m = Climbers.all[w.id]
		if m then
			Climbers.rouse(m, p, "it was told to")
		end
	elseif w.k.blind then
		if ear then
			ear.hear("step", p.pos, 40, p.player)
		end
	elseif not w.k.apart or w.kind == "doorman" or w.kind == "climber" then
		w.prey, w.sure, w.seen, w.interest = p.player, 1, 0, 1
		Brain.become(w, "hunt", "hunt")
		Brain.go(w, p.pos)
	end
end

local function gone(w: Brain.Infected)
	for _, q in People.list do
		if q.caught == w.id then
			q.caught = nil
		end
	end
	Strand.out[w.id] = nil
	Brain.remove(w)
end

local function kill(w: Brain.Infected, by: Player)
	if not w.dead then
		Brain.struck(w, "chest", 1e5, Vector3.zero, 0, by)
		Net.Tell:FireAllClients("struck", w.id, "chest", Vector3.new(0, 0, 0.1), 0.1, "dead", false, nil)
	end
end

local function living(): number
	local n = 0
	for _, w in Brain.all do
		n += if w.dead then 0 else 1
	end
	return n
end

local DO: { [string]: Deed } = {}

function DO.shut(player: Player): string?
	want(player).open = false
	return nil
end

function DO.open(player: Player): string?
	want(player).open = true
	return nil
end

function DO.spawn(player: Player, p: People.Person?, kind: any, many: any, at: any, after: any): string?
	local to = spot(at)
	if type(kind) ~= "string" or not to or not p then
		return "Can't put anything there"
	end
	local n = math.floor(num(many, 1, EACH, 1))
	if living() + n > MOST then
		return "That's as many as there's room for. Clear some first"
	end
	local face = ((p.pos - to) * FLAT)
	face = if face.Magnitude > 0.1 then face.Unit else Vector3.zAxis
	if LOOKS[kind] then
		for i = 1, n do
			local where = room(ring(to, i, 3.4), 1.6)
			local w = Brain.spawn(kind, LOOKS[kind][rng:NextInteger(1, #LOOKS[kind])], where, face, "wander")
			if after == true then
				rouse(w, p)
			end
		end
		return n .. " " .. kind .. (if after == true then ", and after you" else "")
	elseif kind == "stander" then
		local out, there = outside(to, 2.4)
		if not out then
			return "Standers only stand outside"
		end
		for i = 1, n do
			Copse.add(room(ring(out, i, 9), 2.4), face)
		end
		return n .. (if there then " stander. Don't take your eyes off it" else " stander, outside. They don't come in")
	elseif kind == "climber" then
		local up = 0
		for _ = 1, n do
			local t = Climbers.near(to, 70, 0, 0)
			if not t then
				break
			end
			up += 1
			local w = Climbers.add(t)
			if after == true then
				rouse(w, p)
			end
		end
		return if up == 0 then "There's no tree near there it could get up. Try the woods" else up .. (if after == true then " climber, and it's coming down" else " climber. Look up, and wait for one to move")
	elseif kind == "lodger" then
		local id, far = house(to)
		if not id or far > 90 then
			return "Lodgers live in walls. Go to a house first"
		end
		return if Lodgers.lodge(id) then "There's something in the walls" else "There's one in these walls already, or nowhere left to hide"
	elseif kind == "doorman" then
		local id, far = house(to)
		if not id or far > 90 then
			return "He only comes to houses. Go to one first"
		end
		Director.visitor(id, room(to, 2.4))
		return "He's here for the house"
	elseif kind == "wrack" then
		return if Strand.bury(to) then "Somebody's under that. Mind your feet" else "Wracks only come up on the beach"
	elseif kind == "wendigo" then
		local out, there = outside(to, 3.2)
		if not out then
			return "It's too tall to come up in there"
		end
		local g = Wendigos.raise(out, face)
		if not g then
			return "There's one about already. One's enough"
		elseif after == true then
			rouse(g.w, p)
		end
		return if there then "Wendigo. Go for its legs" else "It's too tall for in here, so it's coming up outside. Go for its legs"
	elseif kind == "searcher" then
		local out, there = outside(to, 1.6)
		if not out then
			return "They only look outside"
		end
		for i = 1, n do
			local m = Searchers.raise(room(ring(out, i, 7), 1.6), face)
			if after == true then
				Searchers.rouse(m, p)
			end
		end
		return n .. (if there then " searcher. Watch its light" else " searcher, outside. Watch its light")
	elseif kind == "repeater" then
		if next(Repeaters.all) then
			return "There's one about already. One's enough"
		end
		local out, there = outside(to, 1.6)
		if not out then
			return "It only follows you about outside"
		end
		local m = Repeaters.raise(out, face)
		if after == true then
			Repeaters.ask(m)
		end
		return if there then "Repeater. Make some noise, look away, and wait" else "Repeater, outside. Make some noise and wait"
	elseif kind == "bellwether" then
		if next(Bellwethers.all) then
			return "He's about already. One's enough"
		end
		local out, there = outside(to, 1.8)
		local m = if out then Bellwethers.put(out, math.max(3, n)) else nil
		if not m then
			return "He keeps to the roads. Try it outside"
		end
		local n_ = #m.flock.list
		if after == true then
			Bellwethers.rouse(m, p)
		end
		return "The Bellwether, and " .. n_ .. " behind him" .. (if there then "" else ", outside")
	elseif kind == "goats" then
		local out, there = outside(to, 1.6)
		if not out then
			return "Goats stay outside"
		end
		Goats.put(out, n)
		return n .. (if n == 1 then " goat" else " goats") .. (if there then "" else ", outside")
	elseif kind == "bitten" or kind == "turning" then
		-- the nearest of them, if there's one by; one of its own, if there isn't
		local g, far = Goats.nearest(to)
		if not g or far > 14 or g.bit then
			local trip = Goats.put(outside(to, 1.6) or to, 1)
			g = nil
			for _, x in Goats.all do
				if x.trip == trip then
					g = x
				end
			end
		end
		if not g then
			return "No goat came"
		end
		Goats.bitten(g, kind == "turning")
		return if kind == "turning" then "Bitten. This one will turn" else "Bitten. This one won't turn"
	end
	return nil
end

-- Whatever the Repeater's got, now
function DO.say(_player: Player): string?
	local _, m = next(Repeaters.all)
	if not m then
		return "There isn't a Repeater about. Put one there first"
	end
	Repeaters.ask(m)
	return if #m.heard == 0 then "It hasn't heard you do anything yet. It'll only click" else "Listen"
end

-- The one they were looking at
function DO.one(player: Player, _p: People.Person?, how: any, id: any): string?
	local w = if type(id) == "number" then Brain.all[id] else nil
	if not w then
		return "Look at one first"
	elseif how == "kill" then
		kill(w, player)
		return "Killed one " .. w.kind
	elseif how == "gone" then
		gone(w)
		return "Took one " .. w.kind .. " away"
	end
	return nil
end

function DO.all(player: Player, _p: People.Person?, how: any): string?
	local n = 0
	for _, w in table.clone(Brain.all) do
		if how == "gone" then
			n += 1
			gone(w)
		elseif how == "kill" and not w.dead and not w.k.tame then
			n += 1
			kill(w, player)
		end
	end
	return (if how == "gone" then "Took away " else "Killed ") .. n
end

function DO.still(_player: Player, _p: People.Person?, on: any): string?
	Brain.still = on == true
	return if Brain.still then "Nothing moves" else "They can move again"
end

function DO.calm(_player: Player, _p: People.Person?, on: any): string?
	Director.calm = on == true
	return if Director.calm then "Nobody new will come" else "They'll come as they always did"
end

function DO.god(player: Player, p: People.Person?, on: any): string?
	want(player).god = on == true
	if p and on ~= true then
		p.graced = 0
	end
	return if on == true then "Nothing can hurt you" else "You can be hurt again"
end

function DO.ghost(player: Player, p: People.Person?, on: any): string?
	want(player).ghost = on == true
	Noise.unheard[player] = if on == true then true else nil
	if p then
		p.ghost = on == true
	end
	return if on == true then "They can't see or hear you" else "They can see and hear you again"
end

function DO.noises(player: Player, _p: People.Person?, on: any): string?
	want(player).noises = on == true
	return nil
end

function DO.heal(player: Player, p: People.Person?): string?
	if not p or not p.alive then
		return "It's too late for that"
	end
	if p.down then
		People.raise(p, p)
	end
	p.hp, p.bleed, p.food, p.water, p.cold, p.wet, p.ankle, p.arm = 100, 0, 1, 1, 0, 0, 0, 0
	TheSet.give(p, 0)
	return "As good as new"
end

-- The Set, as far on as you like
local SETS: { [string]: { much: number, said: string } } = {
	none = { much = 0, said = "There's nothing the matter with you" }, bitten = { much = 0.004, said = "You've caught it. Only a dog would know" },
	early = { much = 0.12, said = "A few hours in" }, half = { much = 0.5, said = "Halfway" }, late = { much = 0.88, said = "Nearly all the way" },
}
function DO.set(_player: Player, p: People.Person?, how: any): string?
	local x = if type(how) == "string" then SETS[how] else nil
	if not p or not p.alive or not x then
		return "It's too late for that"
	end
	TheSet.give(p, x.much)
	return x.said
end

-- On to a path, off it, or something to go down it with
function DO.path(player: Player, p: People.Person?, what: any, id: any): string?
	local path = if type(id) == "string" then Ways.by[id] else nil
	if not p or not p.alive or p.down or not path then
		return if path then "Not while you're down" else nil
	end
	local s = Paths.of[player]
	local mine = s ~= nil and s.known.id == id and s.known.on
	if what == "on" then
		return if Paths.turn(player, path.id, true) then path.label .. ". Your weapons are still in your pack" else nil
	elseif what == "off" then
		return if mine and Paths.turn(player, path.id, false) then "You're yourself again" else nil
	elseif not mine and not Paths.turn(player, path.id, true) then
		return nil -- (asking for any of the rest is asking to be one)
	elseif what == "point" or what == "all" or what == "again" or what == "ready" then
		Paths.given(player, what)
		return if what == "point" then "One more point" elseif what == "all" then "All there is to learn" elseif what == "again" then "Back to the beginning" else "Cold, and ready"
	end
	return nil
end

function DO.give(_player: Player, p: People.Person?, name: any): string?
	local n = if type(name) == "string" then GIVES[name] else nil
	local item = if n then Items.all[name] else nil
	if not n or not item or not p or not p.alive then
		return nil
	end
	if item.kind == "tool" then
		local free = false
		free = People.free(p, name) ~= nil
		if not free then
			return "Your hands are full. Drop something first"
		end
	end
	-- (a gun comes full, and as good as they get)
	local got, out = People.give(p, name, n, nil, if item.gun then Guns.load(item.gun.holds, 0, 0, 0) else nil)
	if out and item.kind == "wear" then
		Wardrobe.lay(p, out :: any)
	end
	return if got > 0 then string.lower(item.label) .. (if got > 1 then " ×" .. got else "") else "You can't carry any more of that"
end

local function send(player: Player, at: Vector3, to: Vector3)
	local face = (to - at) * FLAT
	Net.Tell:FireClient(player, "test", "go", CFrame.lookAlong(at, if face.Magnitude > 0.1 then face.Unit else Vector3.zAxis))
end

function DO.go(player: Player, p: People.Person?, where: any): string?
	if not p or not p.alive or p.down then
		return "Not from down there"
	end
	local place = if type(where) == "string" then PLACES[where] else nil
	local at = if place then spot(Vector3.new(place.at.X, Land.height(place.at.X, place.at.Z), place.at.Z)) else spot(where)
	if not at then
		return nil
	end
	send(player, room(at, 1.4), if place then place.to else at + p.gaze)
	return nil
end

-- The boat: all of her done but her name and the launch; or out on the bay with whoever's asking at the tiller; or through the
-- fog to another server and back, which is the one thing about her that can't be tried any other way
function DO.boat(player: Player, p: People.Person?, what: any): string?
	if what == "cross" then
		return Crossing.test(player)
	elseif what == "up" then
		return Crossing.go(player)
	elseif Director.began == 0 then
		return "It hasn't started yet"
	end
	local all = Boat.describe()
	for _, j in Hull.JOBS do
		all.fit[j.key] = j.n
	end
	if what == "finish" then
		if Boat.phase ~= "stocks" then
			return "She's finished, and she's out"
		end
		Boat.restore(all)
		return "Finished. Give her a name and knock the blocks out"
	elseif what == "sail" then
		if not p or not p.alive or p.down then
			return "Not from down there"
		elseif p.aboard or Boat.aboard() > 0 or Boat.phase == "going" then
			return "There's somebody in her"
		end
		all.at = { 480, 528, 0.3 }
		Boat.restore(all)
		p.pos = Boat.cf.Position
		Boat.board(p, 1)
		return if County.land() == "ellery" then "You're in her, at the foot of the river" else "You're in her, out by the buoy"
	end
	return nil
end

-- Everybody else, to wherever they are. That's the owner's to do: the rest of them are in the middle of a game
function DO.bring(player: Player, p: People.Person?): string?
	if not p or not owns(player) then
		return nil
	end
	local n = 0
	for _, q in People.list do
		if q ~= p and q.alive and not q.down then
			n += 1
			local at = room(ring(p.pos, n + 1, 4), 1.4)
			send(q.player, at, p.pos)
		end
	end
	return if n == 0 then "There's nobody else here" else "Brought " .. n
end

local due: number? = nil -- where the clock's on its way to, in seconds since it all began
local dueIn = 0

local function now(): number
	return workspace:GetServerTimeNow() - Director.began
end

function DO.hour(_player: Player, _p: People.Person?, what: any): string?
	if Director.began == 0 then
		return "It hasn't started yet"
	end
	local t = due or now()
	local hour = Day.at(t)
	if what == "more" then
		due = t + math.max(1, Day.untilHour(t, (hour + 1) % 24))
	elseif what == "day" then
		due = t + Day.CYCLE
	elseif type(what) == "string" and HOURS[what] then
		due = t + math.max(1, Day.untilHour(t, HOURS[what]))
	else
		return nil
	end
	dueIn = 0
	local to, day = Day.at(due :: number)
	return Day.written(to) .. ", day " .. day
end

-- The seventh night: on to the evening of the next one, or the next lot of them, or that's enough
function DO.swell(_player: Player, _p: People.Person?, what: any): string?
	if Director.began == 0 then
		return "It hasn't started yet"
	elseif what == "more" then
		return if Swell.hurry() then "Here's the next lot" else "There's no more to come just now"
	elseif what == "stop" then
		return if Swell.stop() then "It's gone out" else "It isn't in"
	elseif what ~= "go" then
		return nil
	end
	local t = now()
	local _, today = Day.at(t)
	local day = today + Rules.toGo(today)
	if Day.when(day, 18.4) <= t + 1 then
		day += Rules.EVERY
	end
	due, dueIn = Day.when(day, 18.4), 0
	return if Rules.number(day) then "On to day " .. day else "It never comes, the way this county's set"
end

-- The horn, from wherever they are; and enough air to sound it again tonight
function DO.horn(player: Player, _p: People.Person?, what: any): string?
	if Director.began == 0 then
		return "It hasn't started yet"
	elseif what == "stop" then
		return if Horn.stop() then "It's stopped" else "It isn't going"
	elseif what == "air" then
		Director.horned = 0
		return "There's air for it again"
	elseif what ~= "go" then
		return nil
	end
	Director.horned = 0
	return if Horn.sound(player) then "It's going" else "It's going already"
end

-- Not while there's lightning, or thunder on its way: it'd be stood still in the middle of it
local function quiet()
	for _ = 1, 40 do
		local t = now()
		if #Weather.bolts(t - 1.2, t + 1.2) == 0 and #Weather.claps(t - 1.2, t + 1.2) == 0 then
			return
		end
		Director.skip(0.5)
	end
end

function DO.hold(_player: Player, _p: People.Person?, on: any): string?
	Command.held = on == true and Director.began ~= 0
	if Command.held then
		quiet()
	end
	return if Command.held then "The clock's stopped" else "The clock's going again"
end

local SKIES: { [string]: { number } } = { rain = { 0.62, 0 }, storm = { 0.95, 1 }, dry = { 0, 0 } }
local overhead = 0 -- when the storm was last put right on top of everybody

-- It's begun already, and it's in no hurry to stop. A storm's at its nearest in the middle, so it's never let get past that
local function pour()
	local s = SKIES[Command.sky]
	local t = now()
	local since, still = 22, 1e5
	if s and s[2] > 0 then
		since, still, overhead = 290, 310, t
	end
	workspace:SetAttribute("Weather", if s then string.format("%.1f,%.1f,%.2f,%.2f", t - since, t + still, s[1], s[2]) else nil)
end

function DO.sky(_player: Player, _p: People.Person?, what: any): string?
	Command.sky = if type(what) == "string" and SKIES[what] then what else ""
	pour()
	if Command.held then
		quiet()
	end
	return if what == "rain" then "Rain" elseif what == "storm" then "Here it comes" elseif what == "dry" then "Not a drop" else "The weather can please itself"
end

-- what the infected have made of you all. Everything that's about changes with it, wherever it's standing
function DO.lesson(_player: Player, _p: People.Person?, id: any, level: any): string?
	if id == "" then
		for _, l in Lessons.LIST do
			Coroner.set(l.id, 0)
		end
		tellAll()
		return "They don't remember a thing"
	end
	local l = if type(id) == "string" then Lessons.by[id] else nil
	if not l then
		return nil
	end
	local n = math.floor(num(level, 0, Lessons.DEEPEST, 0))
	Coroner.set(l.id, n)
	tellAll()
	return if n == 0 then "They've forgotten that" else (if n == 1 then "Some of them " elseif n == 2 then "Most of them " else "Nearly all of them ") .. l.now
end

-- and the coroner's report, without waiting for the morning
function DO.report(): string?
	local lines = Coroner.dawn(Director.day)
	Director.say("house", lines)
	tellAll()
	return "He's up early"
end

function DO.siege(_player: Player, p: People.Person?): string?
	local id, far = nil :: number?, 0
	if p then
		id, far = house(p.pos)
	end
	local h = if id then Director.houses[id] else nil
	if not id or not h or far > 90 then
		return "Go to a house first"
	elseif h.state ~= "knot" then
		return if h.state == "siege" then "It's under way" else "There's no knot left in this one"
	end
	local k = World.knots[id]
	Director.strike(id, 1e4, if k then k.prop.Position else World.houses[id].Position)
	return "That's done it. Hold on till it stops"
end

-- The list's the owner's, and nobody else's
function DO.add(player: Player, _p: People.Person?, who: any): string?
	if not owns(player) or type(who) ~= "string" then
		return nil
	end
	local name = string.match(who, "^%s*@?([%w_]+)%s*$")
	if not name or #name < 3 or #name > 20 then
		return "That isn't a username"
	end
	local id: number? = nil
	for _, q in Players:GetPlayers() do
		if string.lower(q.Name) == string.lower(name) then
			id, name = q.UserId, q.Name
		end
	end
	if not id then
		local ok, got = pcall(function()
			return Players:GetUserIdFromNameAsync(name)
		end)
		if not ok or type(got) ~= "number" then
			return "Nobody's called " .. name
		end
		id = got
	end
	local n = 0
	for _ in Command.testers do
		n += 1
	end
	if n >= LIST then
		return "The list's full"
	end
	local kept = write(tostring(id), name)
	for _, q in Players:GetPlayers() do
		if q.UserId == id then
			tell(q)
			Net.Tell:FireClient(q, "test", "made")
		end
	end
	return name .. (if kept then " is a play tester now" else " is a tester here, but it couldn't be saved")
end

function DO.drop(player: Player, _p: People.Person?, id: any): string?
	local name = if type(id) == "string" then Command.testers[id] else nil
	if not owns(player) or not name then
		return nil
	end
	local kept = write(id, nil)
	for _, q in Players:GetPlayers() do
		if tostring(q.UserId) == id and not may(q) then
			-- and everything they'd turned on goes off
			local p = People.all[q]
			wants[q] = nil
			Noise.unheard[q] = nil
			if p then
				p.ghost = false
				p.graced = 0
			end
			local on = Paths.of[q]
			if on and on.known.on then
				Paths.turn(q, on.known.id, false)
			end
			tell(q)
		end
	end
	return name .. (if kept then " isn't a tester any more" else " isn't one here, but it couldn't be saved")
end

Net.Command.OnServerEvent:Connect(function(player: Player, what: any, ...: any)
	local f = if type(what) == "string" then DO[what] else nil
	if not f or not may(player) then
		return
	end
	local b = budget[player] or 20
	if b < 1 then
		return
	end
	budget[player] = b - 1
	local ok, said = (pcall :: any)(f, player, People.all[player], ...)
	if not ok then
		Recorder.fault("panel " .. what .. ": " .. tostring(said))
		say(player, "That didn't work. It's been written down")
	elseif said then
		say(player, said)
		Recorder.note(player, "panel", what .. ": " .. said)
	end
	tellAll()
end)

-- As it goes along ------------------------------------------------------------------------------------------------------------

local shown = 0 -- how many noises have been passed on, this second
-- everything there is to hear, to whoever's asked to see it
local function overheard(at: Vector3, level: number, kind: string, _who: Player?, ears: number)
	if shown > 40 then
		return
	end
	for player, w in wants do
		local p = People.all[player]
		if w.noises and p and (p.pos - at).Magnitude < 260 and may(player) then
			shown += 1
			Net.Tell:FireClient(player, "test", "noise", at, math.round(level), kind, ears)
		end
	end
end

function Command.step(dt: number)
	shown = math.max(0, shown - dt * 40)
	local listening = false
	for player, w in wants do
		budget[player] = math.min(20, (budget[player] or 20) + dt * 10)
		listening = listening or w.noises
		local p = People.all[player]
		if p then
			if p.ghost ~= w.ghost then
				p.ghost = w.ghost
			end
			if w.god and p.alive then
				if p.down then
					People.raise(p, p)
				end
				p.graced = math.huge
				p.hp, p.bleed, p.food, p.water, p.cold, p.wet, p.ankle, p.arm = 100, 0, math.max(p.food, 0.9), math.max(p.water, 0.9), 0, 0, 0, 0
			end
		end
	end
	Noise.told = if listening then overheard else nil
	if Director.began == 0 then
		return
	end
	if due then
		-- never straight past the end of an evening, or the start of a morning: there are things that happen then
		dueIn -= dt
		if dueIn <= 0 then
			dueIn = 0.7
			local t = now()
			local to = due :: number
			for _, hour in { 18.8, 5.8 } do
				local there = t + Day.untilHour(t, hour)
				if there > t + 1 and there < to then
					to = there
				end
			end
			if to > t then
				Director.skip(to - t)
			end
			if to >= (due :: number) - 0.01 then
				due = nil
				if Command.held then
					quiet()
				end
			end
		end
	elseif Command.held then
		Director.skip(-dt)
	end
	if Command.sky == "storm" and math.abs(now() - overhead) > 45 then
		pour()
	end
end

local function arrive(player: Player)
	player.Chatted:Connect(function(said: string)
		if string.lower(string.match(said, "^%s*(%S+)") or "") == Command.NAME then
			Command.ask(player)
		end
	end)
	read(60)
	if may(player) then
		tell(player) -- so there's a way to it for anybody whose chat's turned off
	end
end

function Command.start()
	pcall(function()
		store = DataStoreService:GetDataStore("Testers")
	end)
	local c = Instance.new("TextChatCommand")
	c.Name = "Command"
	c.PrimaryAlias, c.SecondaryAlias = Command.NAME, "/commands"
	c.AutocompleteVisible = false -- nobody else need know there is one
	c.Triggered:Connect(function(source: TextSource)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player then
			Command.ask(player)
		end
	end)
	c.Parent = TextChatService
	Players.PlayerAdded:Connect(arrive)
	for _, player in Players:GetPlayers() do
		task.spawn(arrive, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		wants[player], budget[player], asked[player], boss[player] = nil, nil, nil, nil
		Noise.unheard[player] = nil
	end)
end

return Command
