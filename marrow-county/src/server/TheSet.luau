--!strict
-- The Set, in the players: how it gets in, how it gets on, and what holds it back. A claw that draws blood is all it
-- takes. Nobody's told. A dog would know.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rules = require(ReplicatedStorage.Shared.TheSet)
local Net = require(ReplicatedStorage.Shared.Net)
local Director = require(script.Parent.Director)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

local TheSet = { luck = nil :: number? } -- luck: for tests, what the next throw comes to
local FROM = 0.004
local last: number? = nil
local rng = Random.new()

-- One of them's opened you up. The longer it's gone without, the likelier it is: but nobody gets it on their first night
local function wounded(p: People.Person, kind: string)
	p.raw = os.clock() + Rules.RAW
	if p.set > 0 or Director.day < 2 or (Director.day == 2 and Director.hour < 7) then
		return
	end
	p.bitten += 1
	local chance = math.min(0.3, 0.05 + 0.04 * p.bitten) * (if kind == "claw" then 1 else 0.6)
	if (TheSet.luck or rng:NextNumber()) < chance then
		TheSet.give(p, FROM)
	end
end

function TheSet.give(p: People.Person, much: number)
	p.set, p.stayed = math.clamp(much, 0, 1), 0
	if much <= 0 then
		p.bitten = 0
	end
	People.sendBody(p, true)
	Recorder.note(p.player, "set", string.format("%.3f", p.set))
end

-- A jug of vinegar, over the wound or over both hands. Says what came of it
local function wash(p: People.Person): string?
	local open = p.raw ~= nil and os.clock() < p.raw
	if (p.set < Rules.FELT and not open) or p.stayed > 0 or not People.use(p, "vinegar", 1) then
		return nil
	end
	p.raw = nil
	local before = p.set
	local after = if before < Rules.FELT then 0 else Rules.washed(before)
	TheSet.give(p, after)
	if after > 0 then
		p.stayed = Rules.HOLD
	end
	People.sendBody(p, true)
	People.learn(p, "care", 6)
	Net.Tell:FireClient(p.player, "washed", before >= Rules.FELT, after)
	return "vinegar"
end

-- That much more of the day's gone, for however it went: awake, asleep, or sat waiting
function TheSet.pass(p: People.Person, hours: number)
	if p.set <= 0 or not p.alive then
		return
	end
	local idle = math.min(p.stayed, hours)
	p.stayed -= idle
	p.set = math.min(1, p.set + (hours - idle) / Rules.HOURS * p.sk.set)
end

local wait = 0
function TheSet.step(dt: number)
	wait += dt
	if wait < 0.5 then
		return
	end
	local secs = wait
	wait = 0
	local now = Director.day * 24 + Director.hour
	local gone = now - (last or now)
	last = now
	if gone < 0 or gone > 3 then
		gone = 0 -- somebody's put the clock on
	end
	for _, p in People.list do
		if p.set <= 0 or not p.alive or p.down then
			if p.set <= 0 and p.model:GetAttribute("Set") then
				p.model:SetAttribute("Set", nil)
			end
			continue
		end
		TheSet.pass(p, gone)
		-- (what the others can see of it on you)
		local shown = if p.set < 0.12 then nil else math.floor(p.set * 10 + 0.5) / 10
		if p.model:GetAttribute("Set") ~= shown then
			p.model:SetAttribute("Set", shown)
		end
		local most = Rules.most(p.set)
		if p.hp > most then
			p.hp = math.max(most, p.hp - 1.5 * secs)
		end
		if p.set >= 1 then
			-- not all at once. There's time yet to get to a jug, if it's in the same house
			-- (People says when that's the end of them)
			p.hp -= 1.1 * secs
		end
	end
end

function TheSet.start()
	People.wounded, People.wash = wounded, wash
end

return TheSet
