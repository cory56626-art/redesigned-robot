--!strict
-- Getting something in the way of a blow. Held up, it takes the worst of it; put there just as the blow comes, it turns it
-- aside altogether, and whoever threw it is left standing there wide open. Word of that takes a moment to get here, so a
-- blow you could still have caught waits that long before it lands.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

type Land = (player: Player, by: Brain.Infected, damage: number, from: Vector3, how: string) -> ()
type Blow = { p: People.Person, by: Brain.Infected, damage: number, from: Vector3, how: string, due: number, land: Land }

local Guarding = { stopped = 0, turned = 0, late = 0 }

local FLAT = Vector3.new(1, 0, 1)
local coming: { Blow } = {}
local up: { [Player]: boolean } = {} -- who's got something up in front of them
local weary: { [Player]: { much: number, at: number } } = {} -- roughly how much they've held off lately
local tried: { [Player]: number } = {}

-- what sort of blow it is, for one that hasn't said
function Guarding.sort(by: Brain.Infected, how: string?): string
	return how or (if by.kind == "doorman" then "slab" elseif by.kind == "wendigo" then "rake" else "claw")
end

local function able(p: People.Person): boolean
	return p.alive and not p.down and not p.caught and not p.bed and People.all[p.player] == p
end

-- is that in front of them?
local function before(p: People.Person, at: Vector3, way: Vector3): boolean
	local to, look = (at - p.pos) * FLAT, way * FLAT
	return to.Magnitude < 1 or look.Magnitude < 0.05 or to.Unit:Dot(look.Unit) > Moves.FRONT
end

local function ping(player: Player): number
	local ok, n = pcall(player.GetNetworkPing, player)
	return if ok and type(n) == "number" and n == n then n else 0.1
end

-- A blow that's just been thrown and hasn't missed. True if it's been held back, and will land by itself
function Guarding.hold(p: People.Person, by: Brain.Infected, damage: number, from: Vector3, how: string, land: Land): boolean
	if not able(p) or not Moves.stop(by.kind, how, damage) then
		return false
	end
	table.insert(coming, { p = p, by = by, damage = damage, from = from, how = how, due = os.clock() + Moves.grace(ping(p.player)), land = land })
	return true
end

-- What gets through to somebody with their arms up, or nil for all of it
local function stopped(b: Blow): Moves.Stop?
	local p = b.p
	if not up[p.player] or not before(p, b.from, p.gaze) then
		return nil
	end
	local stop = Moves.stop(b.by.kind, b.how, b.damage)
	local w = weary[p.player] or { much = 0, at = os.clock() }
	w.much = math.max(0, w.much - (os.clock() - w.at) * 0.08)
	w.at = os.clock()
	weary[p.player] = w
	if not stop or w.much > 1.7 then
		return nil -- (nobody's got that much breath)
	end
	w.much += stop.tires
	return stop
end

function Guarding.step()
	local now = os.clock()
	for i = #coming, 1, -1 do
		local b = coming[i]
		if now < b.due then
			continue
		end
		table.remove(coming, i)
		local p = b.p
		if People.all[p.player] ~= p or not p.alive then
			continue
		elseif b.by.dead or b.by.state == "down" then
			Guarding.late += 1
			continue -- whoever threw it's gone, or been put on their back, since. That was never going to land
		end
		local stop = if able(p) then stopped(b) else nil
		if not stop then
			b.land(p.player, b.by, b.damage, b.from, b.how)
			continue
		end
		Guarding.stopped += 1
		local left = b.damage * stop.share
		-- (if that's the end of you all the same, it was what it was)
		b.land(p.player, b.by, left, b.from, if left >= p.hp then b.how else "guard")
		Net.Tell:FireAllClients("blocked", b.by.id, p.player, b.how, b.damage)
		Recorder.note(p.player, "block", string.format("%s: %.0f of %.0f got through", b.by.kind, left, b.damage))
	end
end

-- Whatever's still on its way, landing (the stories can't wait)
function Guarding.now()
	for _, b in coming do
		b.due = 0
	end
	Guarding.step()
end

function Guarding.guard(p: People.Person, on: boolean)
	up[p.player] = if on then true else nil
	p.guarding = on
end

-- They're down, or dead: their arms aren't up now, whether or not anybody says so. (Nothing's heard from somebody who's down,
-- so word of them letting go would never have got here.)
function Guarding.drop(player: Player)
	up[player] = nil
	local p = People.all[player]
	if p then
		p.guarding = false
	end
end

-- Just as it came: the ones they say they've caught, as many as were coming at them from there
function Guarding.turn(p: People.Person, ids: { any }, way: Vector3): number
	local now = os.clock()
	if not able(p) or now - (tried[p.player] or 0) < Moves.SECOND * 0.8 then
		return 0
	end
	tried[p.player] = now
	local n = 0
	for i = 1, 3 do
		local w = Brain.all[ids[i]]
		if not w or w.dead or w.companion or ((w.pos - p.pos) * FLAT).Magnitude > Moves.REACH or not before(p, w.pos, way) then
			continue
		end
		-- landed, all but; or still on its way
		local got: Blow? = nil
		for j = #coming, 1, -1 do
			if coming[j].by == w and coming[j].p == p then
				got = coming[j]
				table.remove(coming, j)
			end
		end
		local how = if got then got.how else Guarding.sort(w)
		local stop = Moves.stop(w.kind, how, w.k.damage)
		if not stop or not (got or (w.state == "attack" and not w.struck and w.strikeAt - w.t < Moves.EARLY_THUMB + p.sk.early + Moves.WAIT + 0.1)) then
			continue
		end
		n += 1
		local d = (w.pos - p.pos) * FLAT
		d = if d.Magnitude > 0.1 then d.Unit else way
		Brain.open(w, stop.open, d)
		Net.Tell:FireAllClients("turned", w.id, d, stop.open, p.player)
		Recorder.note(p.player, "turned", w.kind)
	end
	Guarding.turned += n
	if n > 0 then
		People.learn(p, "fight", 3 * n)
	end
	return n
end

function Guarding.start()
	RunService.Heartbeat:Connect(function()
		Guarding.step()
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		up[player], weary[player], tried[player] = nil, nil, nil
	end)
end

return Guarding
