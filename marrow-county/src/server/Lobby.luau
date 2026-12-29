--!strict
-- Before anybody's gone in: who's here, whose county it's going to be, and what sort of one. The first to sit down at it says,
-- and everybody else watches them say it. Once the county's open it's only a list of who's where, and what's been settled.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Terms = require(Shared.Terms)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Home = require(script.Parent.Home)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)

local Lobby = {
	room = {} :: { Player }, -- sitting down to it, in the order they did
	wanted = nil :: Terms.Set?, -- what whoever's first of them has asked for
}
local moved = 0 -- when they last did anything about it
local owing = false

function Lobby.host(): Player?
	if Director.began ~= 0 then
		local id = Home.owner()
		for _, p in Players:GetPlayers() do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	return Lobby.room[1]
end

local function say()
	local host = Lobby.host()
	local list = {}
	for _, p in Players:GetPlayers() do
		table.insert(list, {
			id = p.UserId, name = p.DisplayName,
			at = if People.all[p] then "in" elseif table.find(Lobby.room, p) then "room" else "menu",
		})
	end
	Net.Tell:FireAllClients("lobby", {
		open = Director.began ~= 0, day = Director.day, hour = Director.hour, host = if host then host.UserId else 0, idle = math.floor(os.clock() - moved),
		terms = Terms.write(if Director.began ~= 0 then Terms.now else Lobby.wanted or Terms.MARROW), list = list,
	})
end
function Lobby.say()
	owing = true
end

-- Sat down, or got up again
function Lobby.sit(player: Player, down: boolean)
	local i = table.find(Lobby.room, player)
	if down and not i and not People.all[player] then
		table.insert(Lobby.room, player)
		if #Lobby.room == 1 then
			-- it's theirs, then: as they left it, if they've been before
			local page = Save.pages[player]
			Lobby.wanted, moved = Terms.read(if page then page.terms else nil), os.clock()
		end
	elseif not down and i then
		table.remove(Lobby.room, i)
		if i == 1 then
			local next_ = Lobby.room[1]
			local page = next_ and Save.pages[next_]
			Lobby.wanted, moved = Terms.read(if page then page.terms else nil), os.clock()
		end
	end
	Lobby.say()
end

-- Somebody's said what sort of county it's to be. Whoever's it is can go on saying, once it's open
function Lobby.ask(player: Player, what: any)
	if type(what) ~= "string" then
		return
	end
	local set = Terms.read(what)
	if Director.began == 0 then
		if Lobby.room[1] == player or #Lobby.room == 0 then
			Lobby.wanted, moved = set, os.clock()
			Lobby.say()
		end
		return
	end
	if Home.owner() ~= player.UserId or Terms.same(set, Terms.now) then
		return
	end
	local was = Terms.now
	Terms.settle(set)
	Terms.now = set -- (whatever's next needn't wait for the workspace to say so)
	Brain.resettle()
	local page = Save.pages[player]
	if page then
		page.terms = Terms.write(set)
		Save.soon(player)
	end
	local n, said = 0, ""
	for _, r in Terms.LIST do
		if was[r.id] ~= set[r.id] then
			n += 1
			said = r.label .. ": " .. string.lower(r.words[set[r.id]]) .. "."
		end
	end
	local kind = Terms.kind(set)
	for _, p in Players:GetPlayers() do
		if p ~= player and People.all[p] then
			Net.Tell:FireClient(p, "note", player.DisplayName .. " changed the county. " .. (if n == 1 then said elseif kind then "It's " .. kind.name .. " now." else tostring(n) .. " things are different."))
		end
	end
	Recorder.note(player, "terms", Terms.write(set))
	Lobby.say()
end

-- They're going in. If there's no county yet it's theirs that's opened, and this is what it's to be like
function Lobby.enter(player: Player)
	if Director.began == 0 then
		if Lobby.room[1] ~= player then
			-- (whoever was meant to hasn't; or nobody was asked)
			Lobby.sit(player, false)
			if not Lobby.wanted or #Lobby.room == 0 then
				local page = Save.pages[player]
				Lobby.wanted = Lobby.wanted or Terms.read(if page then page.terms else nil)
			end
		end
		Home.terms = Lobby.wanted
	end
	local i = table.find(Lobby.room, player)
	if i then
		table.remove(Lobby.room, i)
	end
	Lobby.say()
end

function Lobby.start()
	Players.PlayerAdded:Connect(Lobby.say)
	Players.PlayerRemoving:Connect(function(player)
		Lobby.sit(player, false)
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			if owing then
				owing = false
				say()
			end
		end
	end)
end

return Lobby
