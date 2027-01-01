--!strict
-- From one server to another, with everything they own, and back again.
--
-- What they've got goes on their page and never in a pocket: this server writes it up as they leave, exactly as it does for
-- anybody who goes, and the next one won't open it until that's done (Save). So whatever goes wrong on the way, there's only ever
-- one of anything. What does go with them is a label: whose county it is, who else is coming, where they came from, and what
-- they had on them when they set off, so that it can be counted at the other end.
--
-- It's the fog that takes them: out past the buoy, if whoever's boat it is is in her, and everybody that's in her with them; and
-- down the river again to get home, with everybody there is. (And the test panel can send them, to see whether it works.)
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Shared = ReplicatedStorage.Shared
local Rules = require(Shared.Swell)
local County = require(Shared.County)
local Net = require(Shared.Net)
local Terms = require(Shared.Terms)
local Boat = require(script.Parent.Boat)
local Director = require(script.Parent.Director)
local Home = require(script.Parent.Home)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)
local Which = require(script.Parent.Which)

-- test: nobody's meant to stay there. leg: 1 on the way out, 2 on the way home. host: whose county it is, and who has to be first
-- in. who: everybody who set off. from: the server they set off from, and back: how to get to it, if it's still there. had: what each of them had. left: when.
-- took: how long it's been so far, each way. missing: whatever went astray on the way out
export type Trip = {
	test: boolean, leg: number, host: number, who: { number }, left: number, from: string, back: { job: string?, id: string? },
	had: { [string]: { [string]: number } }, took: { number }, missing: { string },
}
-- job: one server that's running now. id: a private one, which is opened again if it's shut, for anybody who knows what it's called.
-- Neither: somewhere new. any: somewhere new the old way, where it's Roblox that names it and nobody's told (so there's no going
-- back to it); and code: that one again, for whoever's following
type Way = { job: string?, id: string?, any: boolean?, code: string? }

local Crossing = {
	id = Which.id, -- what this one's called, if it's private and whoever opened it said
	came = {} :: { [Player]: Trip }, -- who's here because they crossed
	going = {} :: { [Player]: number }, -- and who's on their way out. Nothing they've got changes hands from then on (Main)
	back = nil :: { job: string?, id: string? }?, -- up the river: how to get to where they all came from
	instant = false, -- (the tests' clock has better things to do)
}
local WAIT = 20 -- how long anybody waits for anybody
local refused: { [Player]: string } = {}
local born = os.clock()
local home: { [Player]: boolean } = {} -- (counted already)

local function ms(): number
	return DateTime.now().UnixTimestampMillis
end

-- Everything that's on a page, whatever it's in, and how many
function Crossing.tally(page: any): { [string]: number }
	local n: { [string]: number } = {}
	local function add(name: any, k: any)
		if type(name) == "string" and type(k) == "number" and k > 0 then
			n[name] = (n[name] or 0) + k
		end
	end
	local function things(x: any)
		if type(x) ~= "table" then
			return
		end
		for name, k in x.counts or {} do
			add(name, k)
		end
		for _, t in x.tools or {} do
			add(t[2], 1)
		end
		for _, c in x.clothes or {} do
			add(c[1], 1)
		end
	end
	things(page.bag)
	things(page.chest)
	things(page.taken)
	for _, list in { page.outfit or {}, page.spare or {} } do
		for _, c in list do
			if type(c) == "table" then
				add(c[1] or c.name, 1)
			elseif type(c) == "string" then
				add(c, 1)
			end
		end
	end
	for _, s in if page.boat then page.boat.hold or {} else {} do
		add(if type(s[2]) == "table" then s[2][2] else s[2], if s[1] == "s" then s[3] else 1)
	end
	for _, d in page.dogs or {} do
		add("dog " .. tostring(d.breed), 1)
	end
	if page.boat and page.boat.fit then
		for job, k in page.boat.fit do
			add("boat " .. tostring(job), k)
		end
	end
	return n
end

-- What was there and isn't now
function Crossing.short(had: { [string]: number }, got: { [string]: number }): { string }
	local out = {}
	for name, n in had do
		local less = n - (got[name] or 0)
		if less > 0 then
			table.insert(out, name .. " " .. less)
		end
	end
	table.sort(out)
	return out
end

-- Going ------------------------------------------------------------------------------------------------------------------------------

-- A name for a private server there isn't yet. Whoever asks for it first opens it (and that's all there is to it)
function Crossing.new(): string
	return HttpService:GenerateGUID(false)
end

local function options(way: Way, data: any): TeleportOptions
	local o = Instance.new("TeleportOptions")
	if way.job then
		o.ServerInstanceId = way.job
	elseif way.code then
		(o :: any).ReservedServerAccessCode = way.code
	elseif way.any then
		(o :: any).ShouldReserveServer = true
	else
		o.ReservedServerId = way.id or Crossing.new()
	end
	o:SetTeleportData(data)
	return o
end

local function here(list: { Player }): { Player }
	local out = {}
	for _, player in list do
		if player.Parent then
			table.insert(out, player)
		end
	end
	return out
end

local function present(id: number): boolean
	for _, player in Players:GetPlayers() do
		if player.UserId == id then
			return true
		end
	end
	return false
end

local function put(player: Player, why: string)
	Crossing.going[player] = nil
	Boat.held = false
	local p = People.all[player]
	if p then
		p.graced = os.clock() + 6
	end
	if player.Parent then
		Net.Tell:FireClient(player, "crossing", "back", why)
		Recorder.note(player, "crossing", "put back: " .. why)
	end
end

-- Everybody in the list, to wherever's first of the ways that'll have them. Whoever can't go is put back where they were
local function send(list: { Player }, to: string, trip: Trip, ways: { Way })
	for _, player in list do
		Crossing.going[player] = os.clock()
		refused[player] = nil
		local p = People.all[player]
		if p then
			p.graced = os.clock() + 90 -- (they can't see a thing, and it isn't their doing)
		end
		Net.Tell:FireClient(player, "crossing", "off", { leg = trip.leg, test = trip.test })
	end
	task.wait(if Crossing.instant then 0 else 1.7) -- it closes in
	-- it's all written down first. It will be again as they go, but that's one more than none
	local writing = 0
	for _, player in here(list) do
		writing += 1
		task.spawn(function()
			pcall(Save.write, player, false)
			writing -= 1
		end)
	end
	local from = os.clock()
	while writing > 0 and os.clock() - from < 10 do
		task.wait()
	end
	for _, player in here(list) do
		local page = Save.pages[player]
		if page then
			trip.had[tostring(player.UserId)] = Crossing.tally(page)
		end
	end
	local why = "no reason given"
	local w: Way = {}
	for try, way in ways do
		local left = here(list)
		if #left == 0 then
			break
		elseif #left == #list then
			w = { job = way.job, id = way.id or (if way.job or way.any then nil else Crossing.new()), any = way.any } :: Way
		end -- (and if some of them are there already, the rest of them go there and nowhere else)
		trip.left = ms()
		for _, player in left do
			refused[player] = nil
		end
		local ok, err: any = pcall(function(): any
			return TeleportService:TeleportAsync(game.PlaceId, left, options(w, { terms = Terms.write(Terms.now), over = false, county = to, id = w.id, trip = trip }))
		end)
		if ok then
			if w.any and err then
				pcall(function()
					w = { code = err.ReservedServerAccessCode } :: any
				end)
			end
			-- it's said yes. They've gone when they've gone
			local t0 = os.clock()
			while os.clock() - t0 < 25 do
				local waiting = 0
				for _, player in here(left) do
					waiting += if refused[player] then 0 else 1
				end
				if waiting == 0 then
					break
				end
				task.wait(0.1)
			end
			for player, said in refused do
				why = said
			end
		else
			why = tostring(err)
		end
		if #here(left) > 0 then
			Recorder.note(nil, "crossing", string.format("try %d: %s", try, string.sub(why, 1, 200)))
			task.wait(if Crossing.instant then 0 else 1.5)
		end
	end
	if #here(list) < #list then
		-- she's gone with them: whoever's still ashore has seen the last of her till they're back
		for _, id in trip.who do
			if id == trip.host and id == Home.owner() and not present(id) then
				Boat.vanish()
			end
		end
	end
	for _, player in here(list) do
		put(player, if trip.leg == 2 and trip.test then "stay" else "no")
	end
	for _, player in list do
		Crossing.going[player] = nil
		refused[player] = nil
	end
	Boat.held = false
end

local function ours(): { job: string?, id: string? }
	-- (a private one's known by the name it was opened with, in the real game. If it wasn't, that's only the name of a new one)
	return if game.PrivateServerId == "" then { job = game.JobId } else { id = Crossing.id or game.PrivateServerId }
end

-- Up the river, for good or till they come back. Whose boat it is goes first at the other end
local function up(list: { Player }, host: number, by: Player)
	local who = {}
	for _, x in list do
		table.insert(who, x.UserId)
	end
	local trip: Trip = { test = false, leg = 1, host = host, who = who, left = 0, from = game.JobId, back = ours() :: any, had = {}, took = {}, missing = {} }
	Recorder.note(by, "crossing", string.format("up the river, %d of them, day %d hour %.1f", #list, Director.day, Director.hour))
	task.spawn(send, list, "ellery", trip, { {}, {}, { any = true } } :: { Way })
end

-- And home again, all of them, to where they came from if it's still there
local function down(list: { Player }, by: Player?)
	local who = {}
	local host = 0
	for _, x in list do
		table.insert(who, x.UserId)
		host = if x.UserId == Home.owner() or host == 0 then x.UserId else host
	end
	local way = Crossing.back or {} :: Way
	local new: Way = {}
	local ways: { Way } = if way.job or way.id then { way :: Way, way :: Way, new, { any = true } } else { new, new, { any = true } }
	Recorder.note(by, "crossing", string.format("home, %d of them, day %d hour %.1f", #list, Director.day, Director.hour))
	task.spawn(send, list, "coast", { test = false, leg = 2, host = host, who = who, left = 0, from = game.JobId, back = {} :: any, had = {}, took = {}, missing = {} }, ways)
end

-- There's one of those nights coming, or it's here
local function tonight(): boolean
	return Director.restless or (Director.hour > 15 or Director.hour < 5) and Rules.number(Director.night()) ~= nil
end

-- Why they can't, if they can't. nil: there's nothing to stop them
function Crossing.why(list: { Player }): string?
	local home_ = County.here() == "coast"
	if RunService:IsStudio() then
		return "studio"
	elseif next(Crossing.going) then
		return "busy"
	elseif #list == 0 then
		return "nobody"
	elseif home_ and not (Home.owner() and table.find(list, Players:GetPlayerByUserId(Home.owner() :: number) :: any)) then
		return "whose"
	elseif home_ and tonight() then
		return "tonight"
	end
	for _, player in list do
		if Save.state[player] == "none" then
			return "page"
		end
	end
	return nil
end

-- She's so far into it there's nothing else to see. True if it's taken them; or why it hasn't
function Crossing.lost(): (boolean, string?)
	local list: { Player } = {}
	if County.here() == "coast" then
		for _, p in Boat.seats do
			table.insert(list, p.player)
		end
	else
		-- (nobody's left up there. Anybody who's still ashore hears her go, and the next thing they know they're in her)
		for player in People.all do
			table.insert(list, player)
		end
	end
	local why = Crossing.why(list)
	if why then
		return false, why
	elseif County.here() == "coast" then
		up(list, Home.owner() :: number, Boat.seats[next(Boat.seats) :: number].player)
	else
		down(list)
	end
	return true, nil
end

-- For the test panel: there, or home from there, without a boat to do it in
function Crossing.go(player: Player): string?
	local p = People.all[player]
	local list: { Player } = {}
	local away = County.here() ~= "coast"
	for _, q in People.list do
		if away or q == p or p and q.alive and (q.pos - p.pos).Magnitude < 40 then
			table.insert(list, q.player)
		end
	end
	local why = Crossing.why(list)
	if why == "studio" then
		return "Studio can't do it. It has to be the real game"
	elseif why == "busy" then
		return "Somebody's on their way already"
	elseif why == "page" then
		return "Somebody's page couldn't be read, so it wouldn't get there. Try later"
	elseif not p then
		return "Not from the menu"
	end
	if away then
		down(list, player)
		return "Home"
	end
	up(list, if Home.owner() and present(Home.owner() :: number) and table.find(list, Players:GetPlayerByUserId(Home.owner() :: number) :: any) then Home.owner() :: number else player.UserId, player)
	return "Up the river"
end

-- There and back, for whoever asked and anybody in the boat with them (or close by them, if they aren't in her)
function Crossing.test(player: Player): string?
	local p = People.all[player]
	if RunService:IsStudio() then
		return "Studio can't do it. It has to be the real game"
	elseif not p or not p.alive or p.down then
		return "Not from down there"
	elseif next(Crossing.going) then
		return "Somebody's on their way already"
	end
	local list = {}
	for _, q in People.list do
		if q == p or (q.alive and not q.down and (if p.aboard then q.aboard ~= nil else (q.pos - p.pos).Magnitude < 40)) then
			if Save.state[q.player] == "none" then
				return (if q == p then "Your" else q.player.DisplayName .. "'s") .. " page couldn't be read, so it wouldn't get there. Try later"
			end
			table.insert(list, q.player)
		end
	end
	local who, host = {}, player.UserId
	for _, x in list do
		table.insert(who, x.UserId)
		if x.UserId == Home.owner() then
			host = x.UserId
		end
	end
	local back = ours()
	local trip: Trip = { test = true, leg = 1, host = host, who = who, left = 0, from = game.JobId, back = back :: any, had = {}, took = {}, missing = {} }
	Recorder.note(player, "crossing", string.format("off, %d of them, from a %s server", #list, if game.PrivateServerId == "" then "public" elseif Crossing.id then "private" else "private, and no way back into it"))
	task.spawn(send, list, "ellery", trip, { {}, {}, { any = true } } :: { Way })
	return "Into the fog. It'll bring you back by itself"
end

-- Coming --------------------------------------------------------------------------------------------------------------------------------

Crossing.label = Which.label

local function whole(x: any): Trip?
	if type(x) ~= "table" or type(x.host) ~= "number" or type(x.left) ~= "number" or type(x.who) ~= "table" then
		return nil
	end
	local function tab(v: any): any
		return if type(v) == "table" then v else {}
	end
	local back = tab(x.back)
	return {
		test = x.test == true, leg = if x.leg == 2 then 2 else 1, host = x.host, who = x.who, left = x.left, from = tostring(x.from), had = tab(x.had), took = tab(x.took), missing = tab(x.missing),
		back = { job = if type(back.job) == "string" and back.job ~= "" then back.job else nil, id = if type(back.id) == "string" and back.id ~= "" then back.id else nil },
	}
end

-- Somebody's at the door with a label on them
local function met(player: Player)
	local data = Crossing.label(player)
	local trip = if data then whole(data.trip) else nil
	if trip then
		Crossing.came[player] = trip
		if trip.leg == 1 then
			Crossing.back = Crossing.back or trip.back
			Home.trying[player] = if trip.test then true else nil
		end
	end
end

-- They're ready to come in; but not ahead of whoever's county it is, if that's somebody who's on their way
function Crossing.hold(player: Player)
	local trip = Crossing.came[player]
	if not trip or trip.host == player.UserId then
		return
	end
	local from = os.clock()
	while player.Parent and os.clock() - from < WAIT do
		for other in People.all do
			if other.UserId == trip.host then
				return
			end
		end
		task.wait(0.1)
	end
end

local function homeward(trip: Trip)
	-- when they're all here, or it's plain they aren't all coming
	local from = os.clock()
	while os.clock() - from < WAIT do
		local n = 0
		for player in Crossing.came do
			n += if home[player] then 1 else 0
		end
		if n >= #trip.who then
			break
		end
		task.wait(0.2)
	end
	task.wait(if Crossing.instant then 0 else 9)
	local list = {}
	for player in Crossing.came do
		if People.all[player] then
			table.insert(list, player)
		end
	end
	if #list == 0 then
		return
	end
	local way = trip.back :: Way
	local new: Way = {}
	local ways: { Way } = if way.job or way.id then { way, way, new, { any = true } } else { new, new, { any = true } }
	send(list, "coast", { test = true, leg = 2, host = trip.host, who = trip.who, left = 0, from = trip.from, back = {} :: any, had = {}, took = trip.took, missing = trip.missing }, ways)
end

local homing = false
-- They're in, and what was theirs has been given back to them. Is it all there?
function Crossing.landed(player: Player)
	local trip = Crossing.came[player]
	if not trip or home[player] or not People.all[player] then
		return
	end
	local took = math.max(0, (ms() - trip.left) / 1000)
	local page = Save.pages[player]
	home[player] = true;
	(People.all[player] :: People.Person).graced = os.clock() + 8 -- (it's still clearing)
	Save.fill(player, page)
	local got = Crossing.tally(page)
	local had = trip.had[tostring(player.UserId)]
	local short = if had then Crossing.short(had, got) else { "nothing was counted" }
	local n = 0
	for _, k in got do
		n += k
	end
	table.insert(trip.took, took)
	for _, x in short do
		table.insert(trip.missing, x)
	end
	Recorder.note(player, "crossing", string.format("leg %d: in after %.1fs, %d things, %s; %s server, %.0fs old", trip.leg, took, n, if #short == 0 then "all there" else "short of " .. string.sub(table.concat(short, ", "), 1, 200), County.here(), os.clock() - born))
	Net.Tell:FireClient(player, "crossing", if trip.leg == 2 then "home" else "there", { took = trip.took, things = n, missing = trip.missing, test = trip.test, same = trip.from == game.JobId })
	if trip.leg == 1 and trip.test and not homing then
		homing = true
		task.spawn(homeward, trip)
	elseif trip.leg == 2 then
		Crossing.came[player] = nil
	end
end

function Crossing.start()
	Boat.onLost = Crossing.lost
	Boat.came = function(player: Player): (string?, boolean)
		local trip = Crossing.came[player]
		if not trip then
			return nil, false
		end
		return if trip.leg == 1 then "up" elseif trip.test then nil else "home", trip.test
	end
	Recorder.note(nil, "county", string.format("%s: known after %.1fs", County.here(), Which.after))
	pcall(function()
		TeleportService.TeleportInitFailed:Connect(function(player: Player, result: any, err: any)
			if Crossing.going[player] then
				refused[player] = tostring(result) .. " " .. tostring(err)
			end
		end)
	end)
	Players.PlayerAdded:Connect(met)
	for _, player in Players:GetPlayers() do
		met(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		Crossing.came[player], Crossing.going[player], home[player] = nil, nil, nil
	end)
end

return Crossing
