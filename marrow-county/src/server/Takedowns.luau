--!strict
-- One that doesn't know you're there, and you right behind it. It's got hold of first, and then it's over with; and if the
-- thing in your hand has an edge, nobody else need ever know.
local Shared = game:GetService("ReplicatedStorage").Shared
local Items = require(Shared.Items)
local Lessons = require(Shared.Lessons)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Bench = require(script.Parent.Bench)
local Brain = require(script.Parent.Brain)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

type Grip = { w: Brain.Infected, at: number, take: Moves.Take, item: string }

local Takedowns = { done = 0 }

local FLAT = Vector3.new(1, 0, 1)
local grips: { [Player]: Grip } = {}

local function able(p: People.Person): boolean
	return p.alive and not p.down and not p.caught and not p.bed
end

-- Behind it, and near enough to touch? slack: how much further it's let go once you've started
local function behind(p: People.Person, w: Brain.Infected, close: number, slack: number): boolean
	local d = (p.pos - w.pos) * FLAT
	return d.Magnitude < close + 2.6 + slack and math.abs(p.pos.Y - w.pos.Y) < 4 and (slack > 0 or d.Magnitude < 0.8 or d.Unit:Dot(w.face) < Moves.BEHIND + 0.2)
end

local LATE = 0.5 -- word of the start of it can be that much slower getting here than word of the end

-- An arm round its neck. From here it can't do a thing about it, unless you let go
function Takedowns.take(p: People.Person, id: any)
	local w = Brain.all[id]
	local item = People.held(p)
	local take = Moves.take(item)
	local had = grips[p.player]
	if not w or w.dead or not take or not able(p) or (had and not had.w.dead and Brain.all[had.w.id] == had.w) or not Moves.quarry(w.kind) or not Brain.unaware(w) or not behind(p, w, take.close, 0) then
		Net.Tell:FireClient(p.player, "slipped", id)
		return
	end
	grips[p.player] = { w = w, at = os.clock(), take = take, item = item.name }
	take.secs *= p.sk.neck
	p.hushed = os.clock() + take.secs + 1.5 -- (stood right up against it, you're only part of it)
	Brain.grab(w, p.player, take.secs + 0.6)
	Net.Tell:FireAllClients("taken", w.id, p.player, take.secs, take.edge)
	task.delay(take.secs + 0.7 + LATE, function()
		local g = grips[p.player]
		if g and g.w == w then
			grips[p.player] = nil
		end
	end)
end

-- And that's that
function Takedowns.finish(p: People.Person, id: any)
	local g = grips[p.player]
	local item, tool = People.held(p)
	if not g or g.w.id ~= id or os.clock() - g.at < g.take.secs * 0.6 - LATE then
		return
	end
	grips[p.player] = nil
	local w = g.w
	if w.dead or Brain.all[id] ~= w or not able(p) or item.name ~= g.item or not behind(p, w, g.take.close, 2) then
		return
	end
	Takedowns.done += 1
	local push = w.face * (if g.take.stab then 3 else 7)
	local where = if g.take.stab then "chest" else "head"
	Brain.struck(w, where, 1e5, push, 0, p.player, "quiet")
	Net.Tell:FireAllClients("ended", w.id, where, push, g.take.edge, p.player)
	Recorder.note(p.player, "takedown", string.format("%s with %s", Lessons.called(w.kind, w.known), item.name))
	if tool and item.break_ then
		tool.wear -= 1.2 * p.sk.wear / item.break_
		if tool.wear <= 0 and item.made then
			Bench.off(p, item, w.face)
		elseif tool.wear <= 0 then
			People.lose(p, p.hand)
			Net.Tell:FireClient(p.player, "broke", tool.name)
		end
		People.sendBag(p)
	end
end

function Takedowns.forget(player: Player)
	grips[player] = nil
end

return Takedowns
