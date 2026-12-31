--!strict
-- A bell on a stick, and whoever's ringing it. The ordinary ones round about that haven't seen anybody fall in behind, and
-- they'll go on following for as long as it's rung often enough. It's the server that says how long that is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Bells = require(Shared.Bells)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Flock = require(script.Parent.Flock)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

local Handbells = {
	-- what you can't be doing at the same time
	BREAKS = { hit = true, strike = true, shove = true, stomp = true, shoot = true, bow = true, loose = true, blow = true, finish = true } :: { [string]: boolean },
}

local UP = Vector3.yAxis
local LOUD = 66
local due: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

function Handbells.ring(p: People.Person)
	local item, tool = People.held(p)
	if not item.bell or not tool or p.down or p.caught then
		return
	end
	local next_ = Moves.due(due[p.player] or 0, os.clock(), Bells.SLOWEST)
	if not next_ then
		return
	end
	due[p.player] = next_
	local at = p.pos
	for _, q in People.list do
		if q ~= p then
			Net.Crew:FireClient(q.player, p.seat, "ring", at, LOUD)
		end
	end
	local f = Flock.of(p.player)
	local had = if f then #f.list else 0
	local mine = f or Flock.new(nil, p.player, Bells.MOST)
	Flock.hold(mine)
	Flock.gather(mine, at, Bells.REACH, true)
	-- (and the ones it was no good to, because they'd already seen somebody)
	local deaf = 0
	for _, w in Brain.all do
		if not w.dead and not w.led and w.prey and w.seen < 4 and (w.pos - at).Magnitude < Bells.REACH and not w.k.lives and not w.companion then
			deaf += 1
		end
	end
	Noise.emit(at + UP * 4, LOUD, 0, nil, "chime")
	local n = #mine.list
	if n == 0 then
		Flock.finish(mine)
	end
	Net.Tell:FireClient(p.player, "led", if n > 0 then Bells.HOLD else 0, n, if n == 0 and deaf > 0 then "seen" else "rang")
	if n > had or n == 0 then
		Recorder.note(p.player, "handbell", string.format("%d behind them%s", n, if deaf > 0 then ", " .. deaf .. " that had seen somebody" else ""))
	end
	People.learn(p, "hands", 1)
	tool.wear -= p.sk.wear / (item.break_ or 12)
	if tool.wear <= 1e-3 then
		p.slots[p.hand] = nil
		Net.Tell:FireClient(p.player, "broke", item.name)
	end
	People.sendBag(p)
end

-- They've done something a man with a bell doesn't do
function Handbells.broke(p: People.Person)
	local f = Flock.of(p.player)
	if f then
		f.hit = true
	end
end

-- (and that's the end of that)
local function ended(f: Flock.Flock, how: string)
	local p = if f.who then People.all[f.who] else nil
	if p and f.who then
		Net.Tell:FireClient(f.who, "led", 0, 0, how)
		Recorder.note(f.who, "handbell", if how == "out" then "it's stopped" elseif how == "ran" then "they ran" else how)
	end
end

function Handbells.start()
	(Flock.ended :: BindableEvent).Event:Connect(ended)
end

return Handbells
