--!strict
-- The Queue. They were told six o'clock, Tuesday, one case each, form one line: and they did, along the road to the jetty, and
-- nobody's ever told them anything else. They don't want you. They want the boat. So you can walk up and down beside them, if
-- you're quiet about it, and go through what's in their cases; but a noise will fetch the near ones out of it, and there's none
-- of them will stand for anybody pushing in. And when the boat goes without them, they all come.
local Shared = game:GetService("ReplicatedStorage").Shared
local Land = require(Shared.Land)
local Hash = require(Shared.Hash)
local Net = require(Shared.Net)
local Boat = require(script.Parent.Boat)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Landing = require(script.Parent.Landing)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- n: how far back they were to begin with. push: how long somebody's been stood in front of them. off: when they set off for the
-- boat (nil till then); over: they've got to the end of the jetty
type Member = { w: Brain.Infected, n: number, at: Vector3, push: number, warned: boolean, off: number?, over: boolean, turned: number }

local Queue = {
	all = {} :: { Member },
	phase = "", -- "wait": nobody's come. "turned": somebody has, and they've all had a look. "come": she's going without them
}
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.yAxis
local LOOKS = { "resident_teacher", "fresh_waitress", "resident_farmer", "fresh_nurse", "resident_logger", "fresh_denim", "resident_teacher", "fresh_fisher", "resident_farmer", "fresh_waitress", "resident_logger", "fresh_nurse", "resident_teacher", "fresh_denim" }
local PUSHING, ENOUGH = 2.2, 4.6 -- how long you can stand in front of one of them before it minds, and before it's had enough
local NEAR = 64 -- how close anybody's got to be to be worth looking at
local clock, tick = 0, 0
local rest: Vector3? = nil -- where she was last lying
local landed = false -- somebody's been ashore

local function jetty(): { Vector3 }
	local J = Landing.JETTY
	return { Vector3.new(J.x0 - 5, 0, 6), Vector3.new(J.x0 + 3, 0, 6), Vector3.new(J.head0 - 1, 0, 6) }
end

-- How many there are for so many of you
function Queue.count(crew: number): number
	return math.min(#LOOKS, 8 + 2 * (math.max(1, crew) - 1))
end

local function form(crew: number)
	for n = 1, Queue.count(crew) do
		local spot = Landing.line[n]
		local way = (if n == 1 then jetty()[1] else Landing.line[n - 1]) - spot
		local look = LOOKS[n]
		local w = Brain.spawn(string.match(look, "^%a+") :: string, look, spot, way * FLAT, "still")
		w.queued = true
		table.insert(Queue.all, { w = w, n = n, at = spot, push = 0, warned = false, off = nil, over = false, turned = 0 })
	end
	Queue.phase = "wait"
	Recorder.note(nil, "queue", string.format("%d of them in it", #Queue.all))
end

-- Out of it, and on their own account
local function out(m: Member, why: string, who: Player?)
	local w = m.w
	w.queued = nil
	local i = table.find(Queue.all, m)
	if i then
		table.remove(Queue.all, i)
	end
	if not w.dead and Brain.all[w.id] == w and who then
		w.prey, w.sure, w.seen, w.look_ = who, 1, 0, nil
		if w.state == "still" or w.state == "wander" or w.state == "hunt" then
			Brain.become(w, "hunt", "hunt")
		end
		Net.Tell:FireAllClients("voice", w.id, "Alert")
	end
	Recorder.note(who, "queue", string.format("number %d out: %s", m.n, why))
end

-- Who's nearest to one of them, of those that are up and about
local function nearest(at: Vector3): (People.Person?, number)
	local best, far = nil :: People.Person?, 1e9
	for _, p in People.list do
		if p.alive and not p.down then
			local d = ((p.pos - at) * FLAT).Magnitude
			if d < far then
				best, far = p, d
			end
		end
	end
	return best, far
end

local function waiting(dt: number)
	-- has somebody come?
	if Queue.phase == "wait" then
		for _, p in People.list do
			if p.alive and not p.aboard and ((p.pos - Landing.moor) * FLAT).Magnitude < 190 and Land.inland(p.pos.X, p.pos.Z) > -45 then
				landed = true
			end
		end
		if landed or Boat.aboard() > 0 and math.abs(Boat.v) < 1 and ((Boat.cf.Position - Landing.moor) * FLAT).Magnitude < 34 then
			Queue.phase = "turned"
			for _, m in Queue.all do
				m.turned = clock + 0.5 + 0.11 * m.n
			end
			Net.Tell:FireAllClients("queue", "turn", Landing.line[1], #Queue.all)
		end
	end
	for i = #Queue.all, 1, -1 do
		local m = Queue.all[i]
		local w = m.w
		if w.dead or Brain.all[w.id] ~= w then
			table.remove(Queue.all, i)
			continue
		elseif w.state ~= "still" then
			-- a noise, or a light, or somebody's had hold of it
			out(m, w.state)
			continue
		end
		local p, far = nearest(w.pos)
		if Queue.phase == "turned" and clock > m.turned then
			w.look_ = if p and far < NEAR then p.eye elseif Boat.phase == "out" and ((Boat.cf.Position - w.pos) * FLAT).Magnitude < 150 then Boat.cf.Position + UP * 4 else nil
		end
		-- pushing in
		local d = if p then (p.pos - w.pos) * FLAT else Vector3.zero
		local ahead = d:Dot(w.face)
		local pushing = p ~= nil and not (p :: People.Person).aboard and ahead > 0 and ahead < 4.6 and (d - w.face * ahead).Magnitude < 1.5 and math.abs((p :: People.Person).pos.Y - w.pos.Y) < 4
		m.push = math.max(0, m.push + (if pushing then dt else -dt * 0.7))
		if pushing and p then
			if m.push > ENOUGH then
				out(m, "pushed in on", p.player)
			elseif m.push > PUSHING and not m.warned then
				m.warned = true
				w.mood = "curious"
				Net.Tell:FireAllClients("voice", w.id, "Idle")
				Net.Tell:FireClient(p.player, "queue", "pushing", w.pos)
			end
		elseif m.warned and m.push <= 0 then
			m.warned, w.mood = false, "idle"
		end
	end
end

-- She's going, and they're not in her
local function leaving(): boolean
	local at = Boat.cf.Position * FLAT
	if Boat.aboard() == 0 or Boat.phase ~= "out" then
		rest = at
		return false
	elseif math.abs(Boat.v) < 0.6 then
		rest = if rest and (rest - at).Magnitude < 12 then rest else at
		return false
	end
	local from = rest
	return Queue.phase == "turned" and landed and from ~= nil and (from - Landing.moor * FLAT).Magnitude < 130 and (at - from).Magnitude > 14
end

-- What each of them does about it: down the road, along the jetty and off the end, if she's gone; or on to her, if she hasn't.
-- True if that's all there is for it to think about (Brain)
local function coming(w: Brain.Infected, _dt: number): boolean
	local mine: Member? = nil
	for _, m in Queue.all do
		if m.w == w then
			mine = m
		end
	end
	if not mine or not mine.off then
		return false
	end
	local m = mine :: Member
	if clock < m.off :: number then
		return true
	end
	local s = w.state
	if s == "stagger" or s == "down" or s == "rise" or s == "attack" then
		return true
	end
	-- (anybody that's still ashore, and in the way, will do)
	for _, p in People.list do
		if p.alive and not p.aboard and ((p.pos - w.pos) * FLAT).Magnitude < 15 and math.abs(p.pos.Y - w.pos.Y) < 6 then
			out(m, "met somebody", p.player)
			return false
		end
	end
	if s ~= "hunt" then
		Brain.become(w, "hunt", "hunt")
		w.burst = 9
		local legs = {}
		for _, at in jetty() do
			table.insert(legs, { at = at + Vector3.new(0, 0, (Hash.at(w.seed, 3) - 0.5) * 4), way = nil })
		end
		w.legs, w.leg, w.target, w.cell = legs, 1, legs[#legs].at, 0
		Net.Tell:FireAllClients("voice", w.id, "Alert")
	end
	w.burst = math.max(w.burst, 1)
	w.look_ = Boat.cf.Position + UP * 4
	local J = Landing.JETTY
	if w.pos.X > J.head0 - 3 and not m.over then
		-- along the head of it to wherever she's nearest, and over
		local l = Boat.cf.Position
		local z = math.clamp(l.Z, J.out0 + 2, J.out1 - 2)
		local edge = Vector3.new(J.head1 - 1.4, 0, z)
		if ((edge - w.pos) * FLAT).Magnitude > 2.2 then
			w.legs, w.leg, w.target = { { at = edge, way = nil } }, 1, edge
		else
			m.over = true
			if ((l - w.pos) * FLAT).Magnitude < 17 and Boat.clasp(w.pos) then
				-- it's got hold of her
				Recorder.note(nil, "queue", string.format("number %d has hold of her", m.n))
				table.remove(Queue.all, table.find(Queue.all, m) :: number)
				Brain.remove(w)
				return true
			end
			local way = ((l - w.pos) * FLAT)
			way = if way.Magnitude > 1 and way.X > 0 then way.Unit else Vector3.xAxis
			local to = w.pos + way * 16
			w.legs, w.leg, w.target, w.leap = { { at = to * FLAT, way = nil } }, 1, to, clock + 6 + 1e3
			Boat.under_ = math.min(6, Boat.under_ + 1)
		end
	elseif not w.target or #w.legs == 0 then
		w.legs, w.leg, w.target = { { at = jetty()[3], way = nil } }, 1, jetty()[3]
	end
	return true
end

function Queue.start()
	Brain.queue = coming
end

function Queue.step(dt: number)
	clock += dt
	tick += dt
	if tick < 0.15 then
		return
	end
	local since = tick
	tick = 0
	if Director.began == 0 or #People.list == 0 then
		return
	end
	if Queue.phase == "" then
		-- (once whoever's coming is here to be counted)
		for _, p in People.list do
			if p.alive and ((p.pos - Landing.moor) * FLAT).Magnitude < 420 then
				form(#People.list)
				break
			end
		end
		return
	elseif Queue.phase == "come" then
		for i = #Queue.all, 1, -1 do
			local m = Queue.all[i]
			if m.w.dead or Brain.all[m.w.id] ~= m.w then
				table.remove(Queue.all, i)
			elseif m.off and clock > m.off + 45 and m.w.state ~= "still" then
				-- (it never got there. Then it'll stand where it's got to, till there's another)
				m.w.queued, m.off = nil, nil
				Brain.lull(m.w)
			end
		end
		return
	end
	waiting(since)
	if leaving() then
		Queue.phase = "come"
		for i, m in Queue.all do
			m.off = clock + 0.9 + 0.55 * (i - 1)
			m.w.look_ = Boat.cf.Position + UP * 4
		end
		Recorder.note(nil, "queue", string.format("she's gone without them: %d coming", #Queue.all))
		Net.Tell:FireAllClients("queue", "come", Landing.line[1], #Queue.all)
	end
end

return Queue
