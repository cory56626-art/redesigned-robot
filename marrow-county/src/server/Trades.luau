--!strict
-- How people get better at things: by doing them. Most of what's worth something says so itself (People.learn), where it's
-- done. What's here is the rest: who got what killed, who's got by without being seen, and how far everybody's run; and
-- settling on a habit, and who you were before, when somebody asks to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Skills = require(ReplicatedStorage.Shared.Skills)
local Brain = require(script.Parent.Brain)
local Recorder = require(script.Parent.FlightRecorder)
local People = require(script.Parent.People)

local Trades = {}

-- what there is to be learnt from putting one of them down
local WORTH: { [string]: number } = { fresh = 8, resident = 8, searcher = 10, dowser = 12, climber = 12, repeater = 12, bellwether = 34, lodger = 14, wrack = 10, stander = 24, crusted = 24, doorman = 70, wendigo = 90 }
local FLAT = Vector3.new(1, 0, 1)

function Trades.start()
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number, _where: string, by: Player?, how: string?)
		local w, p = Brain.all[id], if by then People.all[by] else nil
		if not w or not p or w.companion then
			return
		end
		local much = WORTH[w.kind]
		if how == "quiet" then
			People.learn(p, "quiet", 14)
		elseif not much then
			People.learn(p, "woods", 6) -- a goat, or a deer
		elseif how == "arrow" then
			People.learn(p, "fight", much * 0.6)
			People.learn(p, "woods", 4)
		else
			People.learn(p, "fight", much)
		end
	end);
	(People.rose :: BindableEvent).Event:Connect(function(p: People.Person, trade: string, rank: number)
		Recorder.note(p.player, "rank", string.format("%s %d", trade, rank))
	end)
end

-- One of them close by, up and about, and it doesn't know
local function under(p: People.Person): boolean
	for _, w in Brain.all do
		if not w.dead and not w.companion and WORTH[w.kind] and (w.state == "wander" or w.state == "curious") and w.sure < 0.3 and ((w.pos - p.pos) * FLAT).Magnitude < 28 and math.abs(w.pos.Y - p.pos.Y) < 6 then
			return true
		end
	end
	return false
end

local since = 0
function Trades.step(dt: number)
	since += dt
	if since < 1 then
		return
	end
	local s = since
	since = 0
	for _, p in People.list do
		if p.alive and not p.down and not p.bed then
			local v = (p.vel * FLAT).Magnitude
			if v > 11 then
				People.learn(p, "legs", v * s / 60)
			elseif p.deep > 3.2 and v > 1 then
				People.learn(p, "legs", 0.2 * s)
			end
			if v > 1 and v < 9 and under(p) then
				People.learn(p, "quiet", 0.8 * s)
			end
		end
	end
end

-- That one, then, and not the other two
function Trades.settle(p: People.Person, trade: any, tier: any, id: any)
	if type(trade) ~= "string" or type(tier) ~= "number" or type(id) ~= "string" or not Skills.may(p.known, trade, tier) or not Skills.find(trade, tier, id) then
		People.sendSkills(p)
		return
	end
	p.known.habits[Skills.slot(trade, tier)] = id
	p.sk = Skills.sum(p.known)
	People.sendSkills(p)
	People.sendBag(p) -- (one of them's more room)
	Net.Tell:FireClient(p.player, "settled", trade, tier, id)
	Recorder.note(p.player, "habit", trade .. " " .. id)
end

-- And who you were. The once
function Trades.was(p: People.Person, id: any)
	if p.known.was then
		People.sendSkills(p)
		return
	end
	for _, w in Skills.was do
		if w.id == id then
			p.known.was = w.id
			for trade, ranks in w.starts do
				People.learn(p, trade, Skills.need(ranks))
			end
			p.sk = Skills.sum(p.known)
			People.sendSkills(p)
			Recorder.note(p.player, "was", w.id)
		end
	end
end

-- From their page, and back on to it. What you know's the one thing you can't drop
function Trades.arrive(player: Player, page: any)
	local p = People.all[player]
	if p then
		p.known = Skills.kept(page.skills)
		p.sk = Skills.sum(p.known)
		People.sendSkills(p)
		People.sendBag(p)
	end
end

function Trades.fill(player: Player, page: any)
	local p = People.all[player]
	if p then
		page.skills = Skills.keep(p.known)
	end
end

return Trades
