--!strict
-- Who's on which path (shared/Paths), what they've learnt on it, and handing what they do to whoever does it. Play testers
-- only, for now: whether somebody may is asked every time, and anyone else gets nothing for asking.
--
-- It sits alongside what they carry and never touches it. While they're on one their weapons stay where they are and won't
-- fight for them (Main asks `Paths.on`); the day they come off it everything's as they left it.
local Shared = game:GetService("ReplicatedStorage").Shared
local Rules = require(Shared.Paths)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- What a path does, for whoever does it: act(p, state, what, ...) for everything they send; off, when they come off it or die;
-- step, every frame for everyone on it. caught: a blow turned aside. worth: by kind, what putting one down teaches
export type Doer = {
	act: (p: People.Person, s: State, what: string, ...any) -> (),
	off: (p: People.Person, s: State) -> (),
	step: (p: People.Person, s: State, dt: number) -> (),
	caught: ((p: People.Person, s: State, ids: { any }, way: Vector3) -> ())?,
	worth: { [string]: number },
}
-- hot: how hard it's been worked, 0 to 1. last: when they last did. till: it's no use to them till then. ready: by move, when
-- each can be done again. it: whatever else the one who does it wants to keep
export type State = { known: Rules.Known, sum: Rules.Sum, hot: number, last: number, till: number, due: number, ready: { [string]: number }, it: { [string]: any } }

local Paths = { of = {} :: { [Player]: State }, does = {} :: { [string]: Doer } }

-- whether somebody may (Command fills this in)
Paths.may = function(_player: Player): boolean
	return false
end

local function state(known: Rules.Known): State
	return { known = known, sum = Rules.sum(known), hot = 0, last = -99, till = 0, due = 0, ready = {}, it = {} }
end

-- On it, this minute, and allowed to be
function Paths.on(p: People.Person): State?
	local s = Paths.of[p.player]
	return if s and s.known.on and Paths.may(p.player) then s else nil
end

-- What they know, to them; and what they are, to everybody
function Paths.send(player: Player)
	local s, p = Paths.of[player], People.all[player]
	local on = s ~= nil and s.known.on and Paths.may(player)
	if p then
		p.bare = on -- (anything they pick up goes in the pack, and not into their hand)
		p.model:SetAttribute("Path", if on then (s :: State).known.id else nil)
	end
	if s then
		local k = Rules.keep(s.known)
		k.on = on
		Net.Tell:FireClient(player, "path", k)
	end
end

local function off(player: Player)
	local s, p = Paths.of[player], People.all[player]
	if s and p then
		Paths.does[s.known.id].off(p, s)
	end
end

-- On to it, or off it again. id: which
function Paths.turn(player: Player, id: string, on: boolean): boolean
	local p = People.all[player]
	if not p or not Rules.by[id] or (on and not Paths.may(player)) then
		return false
	end
	local s = Paths.of[player]
	if not s or s.known.id ~= id then
		if not on then
			return false
		end
		off(player)
		s = state(Rules.new(id))
		Paths.of[player] = s
	end
	if s.known.on ~= on then
		if not on then
			off(player)
		end
		s.known.on = on
		s.hot, s.till = 0, 0
		if on then
			p.hand = 0 -- (nothing in them. It's all still where it was)
			People.sendBag(p)
		end
		Recorder.note(player, "path", id .. (if on then " on" else " off"))
	end
	Paths.send(player)
	return true
end

-- How much there was to learn from that
function Paths.learn(p: People.Person, much: number)
	local s = Paths.on(p)
	if not s then
		return
	end
	local path = Rules.by[s.known.id]
	local was = Rules.points(path, s.known.xp)
	s.known.xp += much
	local now = Rules.points(path, s.known.xp)
	if now > was then
		Paths.send(p.player)
		Net.Tell:FireClient(p.player, "pathpoint", Rules.left(s.known))
		Recorder.note(p.player, "path", now .. " points")
	elseif math.floor(s.known.xp / 6) > math.floor((s.known.xp - much) / 6) then
		Paths.send(p.player)
	end
end

function Paths.spend(p: People.Person, id: any)
	local s = Paths.on(p)
	if not s or type(id) ~= "string" then
		return
	end
	if Rules.learn(s.known, id) then
		s.sum = Rules.sum(s.known)
		Recorder.note(p.player, "learnt", id)
		Net.Tell:FireClient(p.player, "pathlearnt", id)
	end
	Paths.send(p.player)
end

-- For whoever's trying it out: a point, the lot, or back to the beginning
function Paths.given(player: Player, what: string)
	local s = Paths.of[player]
	if not s then
		return
	end
	if what == "point" then
		s.known.extra = math.min(200, s.known.extra + 1)
	elseif what == "all" then
		Rules.most(s.known)
	elseif what == "again" then
		local on = s.known.on
		s.known = Rules.new(s.known.id)
		s.known.on = on
		s.ready = {}
	elseif what == "ready" then
		s.ready, s.hot, s.till = {}, 0, 0
		Net.Tell:FireClient(player, "pathready")
	end
	s.sum = Rules.sum(s.known)
	Paths.send(player)
end

-- Is that one of theirs, and is it time? Then it's begun, and it'll be this long till the next
function Paths.take(s: State, move: string, wait: number): boolean
	local now = os.clock()
	for _, m in Rules.moves(s.known) do
		if m.id == move then
			if now < (s.ready[move] or 0) - 0.25 then
				return false
			end
			s.ready[move] = now + wait
			return true
		end
	end
	return false
end

-- Everything they send that's to do with it
function Paths.act(p: People.Person, what: any, ...: any)
	local s = Paths.on(p)
	if s and type(what) == "string" then
		Paths.does[s.known.id].act(p, s, what, ...)
	end
end

function Paths.caught(p: People.Person, ids: any, way: Vector3)
	local s = Paths.on(p)
	local f = if s then Paths.does[s.known.id].caught else nil
	if s and f and type(ids) == "table" then
		f(p, s, ids, way)
	end
end

function Paths.step(dt: number)
	for player, s in Paths.of do
		local p = People.all[player]
		if p and s.known.on then
			if not Paths.may(player) then
				Paths.turn(player, s.known.id, false) -- (they've been taken off the list)
			else
				Paths.does[s.known.id].step(p, s, dt)
			end
		end
	end
end

-- From their page and back on to it. Somebody who isn't a tester any more is off it, and it keeps
function Paths.arrive(player: Player, page: any)
	local known = Rules.kept(page.path)
	if known then
		Paths.of[player] = state(known)
		local p = People.all[player]
		if p and Paths.on(p) then
			p.hand = 0
			People.sendBag(p)
		end
		Paths.send(player)
	end
end

function Paths.fill(player: Player, page: any)
	local s = Paths.of[player]
	if s then
		page.path = Rules.keep(s.known)
	end
end

-- Back on their feet, in a new body: nothing's hot, and nothing's in their hands
function Paths.born(player: Player)
	local s, p = Paths.of[player], People.all[player]
	if s and p then
		s.hot, s.till = 0, 0
		if Paths.on(p) then
			p.hand = 0
			People.sendBag(p)
		end
		Paths.send(player)
	end
end

function Paths.start()
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, _where: string, by: Player?)
		local w, p = Brain.all[id], if by then People.all[by] else nil
		local s = if p then Paths.on(p) else nil
		if w and p and s and not w.companion then
			Paths.learn(p, Paths.does[s.known.id].worth[w.kind] or 0)
		end
	end);
	(People.died :: BindableEvent).Event:Connect(function(a: any)
		local player = if typeof(a) == "Instance" then a :: Player elseif type(a) == "table" then a.player else nil
		if player then
			off(player)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		task.delay(5, function()
			if not player.Parent then
				Paths.of[player] = nil -- (once their page has been written)
			end
		end)
	end)
end

return Paths
