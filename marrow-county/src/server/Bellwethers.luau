--!strict
-- He rang the bell at the church in Tallow, and on the third morning he rang it to bring everybody in. Everybody came. The
-- bell came down on him after that; and now you couldn't say where he stops and it starts. It's got up, and it walks.
--
-- It goes by the roads with whoever's fallen in behind. There's nothing in there to see with. Every time it rings there's a
-- ring goes out along the ground, and that's how he looks: whatever's moving when it gets there, he feels. Stood still, you're
-- a post. Once, and he'll stop, and ring again to see. Twice, and he's got you, and then they all have.
--   Get too near and he'll bring the whole thing down on you. But then he's got to get it out of the ground again; and if
-- somebody rings it for him, when he wasn't going to, there's nobody behind him can keep their feet.
--
-- Break the bell and there's nothing keeping them together. Do it quietly and they never even notice it's stopped, and it's
-- still sat there afterwards for anybody to ring.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Bells = require(Shared.Bells)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Terms = require(Shared.Terms)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Flock = require(script.Parent.Flock)
local Footing = require(script.Parent.Footing)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Repeaters = require(script.Parent.Repeaters)
local Tolls = require(script.Parent.Tolls)
local World = require(script.Parent.World)

-- One of his rings, on its way out: where from, and when by the clock everybody has. felt: who's been moving once already
type Wave = { at: Vector3, t: number, felt: { [Player]: number } }

-- stage: what he's doing, for how long (t, of secs). path: where he's going, i: how far along it he is; stops: at which of
-- those he'll stop a while. band: whoever he's set on somebody. who: that somebody; mark: where they were; lost: how long
-- since he last felt them; house: which one they're in, if they are. heard: something he's going to see about, and how loud;
-- toll: when he next rings; foot: which foot it last rang on; bell: what was left of it last time he looked; alone: seconds
-- since anybody could have seen him. knocked: somebody's rung it for him; trip: and when that'll next bring the rest of them
-- down. down: when he can next come down on anybody; twice: when he last thought he felt something
export type One = {
	w: Brain.Infected, flock: Flock.Flock, stage: string, t: number, secs: number, path: { Vector3 }, i: number, stops: { [number]: boolean }, band: { [Brain.Infected]: boolean },
	who: Player?, mark: Vector3, lost: number, house: number, heard: { at: Vector3, much: number, who: Player?, house: number }?, toll: number, bell: number, hp: number, alone: number,
	off: boolean?, away: boolean?, turns: number, reached: boolean?, waves: { Wave }, foot: number, knocked: any, trip: number, down: number, twice: number, up: string?,
}

local Bellwethers = { all = {} :: { [number]: One }, due = 1e9 }

local LOOK = "bellwether_sexton"
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local PACE = 3.6 -- as fast as it lets him go
local HURRY = 4.9 -- and if there's something he wants to see
local NEAR = 9 -- as near as he needs to come to somebody
local EVERY = 3.4 -- seconds between, while he's got you
local GIVES = 11 -- how long he goes on for once he can't feel you; and longer, if he knows which house it is
local GIVES_IN = 14
local LONGEST = 80
local REST = 6.5 -- how long before he can get it up in the air again
local UPFOR = 1.05 -- and how long it's up there (shared.Bellwether has the same)
local SIDE = 2.6 -- how much room he wants, to either side
local clock = 0
local rng = Random.new()
local today = { n = -1, at = nil :: number? }

-- Main Street and Mill Street, which join the roads up
local STREETS = { { Land.tallow[#Land.tallow], Land.TOWN, Vector3.new(452, 0, 40), Land.down[1] }, { Land.TOWN, Vector3.new(452, 0, -70) }, { Land.TOWN, Vector3.new(540, 0, -20) } }

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else or_
end

local function stage(m: One, what: string, secs: number?)
	m.stage, m.t, m.secs, m.reached = what, 0, secs or 1e9, nil
end

local function of(who: Player?): any?
	for _, p in Brain.players() do
		if p.player == who and p.alive then
			return p
		end
	end
	return nil
end

local function nearest(at: Vector3): (any?, number)
	local best, far = nil, 1e9
	for _, p in Brain.players() do
		if p.alive then
			local d = flat(p.pos, at)
			if d < far then
				best, far = p, d
			end
		end
	end
	return best, far
end

local function open(p: Vector3): boolean
	if Land.outside(p.X, p.Z) > 0 or Nav.close(p.X, p.Z, SIDE) or Nav.cell(p) ~= 0 then
		return false
	end
	local y = Land.height(p.X, p.Z)
	return y < 40 and Footing.deep(p, y) < 0.8
end

-- Could any of you see something stood there, from where you are?
local function shows(at: Vector3, far: number): boolean
	for _, p in Brain.players() do
		if p.alive and flat(p.pos, at) < far and Brain.clear(p.eye, at + UP * 5) then
			return true
		end
	end
	return false
end

local function stand(m: One, at: Vector3?)
	local w = m.w
	if w.state ~= "curious" then
		Brain.become(w, "curious", "idle")
	end
	w.mood, w.t, w.burst = "idle", 0, 1e9
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
	w.look_ = at or w.look_
	w.interest = 0
	m.flock.pace = 0
	m.flock.halted = m.flock.halted or w.face
end

local function walk(m: One, to: Vector3, pace: number)
	local w = m.w
	w.look_, w.interest = nil, 0
	if w.state ~= "stalk" then
		Brain.become(w, "stalk", "idle")
		w.target, w.repath = nil, 9
	end
	w.mood, w.pace = "idle", pace
	m.flock.pace, m.flock.halted = pace, nil
	if not w.target or (w.repath > 0.8 and flat(w.target :: Vector3, to) > 1) then
		Brain.go(w, to)
	end
end

local function now(): number
	return workspace:GetServerTimeNow() % 86400
end

-- It rings. how: slow; or as fast as it'll go; or once, hard, to tell them where. They all hear it who can hear it; and
-- there's a ring goes out along the ground from it
local function toll(m: One, how: string)
	local t = now()
	Net.Tell:FireAllClients("toll", m.w.id, how, t)
	table.insert(m.waves, { at = m.w.pos, t = t, felt = {} } :: Wave)
end

local function say(m: One, how: string)
	Net.Tell:FireAllClients("toll", m.w.id, how)
end

local function people(m: One): { Brain.Infected }
	local out = table.clone(m.flock.list)
	for w in m.band do
		if not w.dead and Brain.all[w.id] == w then
			table.insert(out, w)
		end
	end
	return out
end

-- Whoever's been set on somebody and has lost them comes back to it
local function back(m: One)
	for w in m.band do
		if w.dead or Brain.all[w.id] ~= w then
			m.band[w] = nil
		elseif w.led then
			m.band[w] = nil
		elseif (not w.prey or w.seen > 3) and w.state ~= "attack" and w.state ~= "down" and w.state ~= "rise" and w.state ~= "stagger" and flat(w.pos, m.w.pos) < 95 then
			w.siege, w.sure, w.seen, w.prey = false, 0, 99, nil
			if w.state == "bash" then
				Brain.lull(w)
			end
			if #m.flock.list < m.flock.most and Flock.can(w) then
				m.band[w] = nil
				Flock.join(m.flock, w)
			end
		end
	end
end

local function loose(m: One)
	for w in m.band do
		w.siege = false
	end
	table.clear(m.band)
end

local function front(house: number, from: Vector3): Vector3
	local cf = World.houses[house]
	local mid = if cf then cf.Position else from
	-- the side of it he's on, well out from the wall
	local way = unit(from - mid, Vector3.zAxis)
	for r = 27, 60, 3 do
		for _, a in { 0, 0.5, -0.5, 1.1, -1.1 } do
			local c, k = math.cos(a), math.sin(a)
			local p = mid + Vector3.new(way.X * c - way.Z * k, 0, way.X * k + way.Z * c) * r
			if open(p) then
				return Vector3.new(p.X, Land.height(p.X, p.Z), p.Z)
			end
		end
	end
	return from
end

-- He's seen you, or he knows which house you're in. That's all of them
local function alarm(m: One, p: any, how: string)
	local w = m.w
	m.who, m.mark, m.lost, m.heard = p.player, p.pos, 0, nil
	m.house = if p.cell > 0 then p.cell // 100 else 0
	w.sure = 1
	stage(m, "alarm")
	m.toll = clock + 2.4
	stand(m, p.eye)
	toll(m, "fast")
	Noise.emit(w.pos + UP * 4, 92, 0, nil, "toll")
	for _, o in Flock.wake(m.flock, p.player, p.pos) do
		m.band[o] = true
	end
	Recorder.note(p.player, "bellwether", string.format("%s, %.0f off, with %d", how, flat(p.pos, w.pos), #people(m)))
end

-- He's stopped. There was something, just then; and he's going to ring again, and see
local function wonder(m: One, at: Vector3, who: Player?)
	m.who, m.mark, m.twice = who, at, clock
	stage(m, "feel", 5.4)
	m.toll = clock + 1.7
	stand(m, at + UP * 4)
	say(m, "listen")
	Recorder.note(who, "bellwether", string.format("felt something, %.0f off", flat(at, m.w.pos)))
end

-- That was somebody, and he knows where
local function feels(m: One, p: any, pace: number)
	local w = m.w
	local far = flat(p.pos, w.pos)
	Net.Tell:FireClient(p.player, "toll", w.id, "felt")
	if m.stage == "alarm" or m.stage == "rear" or m.stage == "stuck" then
		if p.player == m.who or far < flat(m.mark, w.pos) then
			m.who, m.mark, m.lost = p.player, p.pos, 0
		end
	elseif m.stage == "feel" or far < 18 or (pace > Bells.QUICK and far < 42) or clock - m.twice < 16 then
		alarm(m, p, "felt them")
	else
		wonder(m, p.pos, p.player)
	end
end

-- Off the ground, there's nothing for him to feel. Nor through a wall
local function grounded(p: any): boolean
	return p.alive == true and p.cell == 0 and p.pos.Y - Land.height(p.pos.X, p.pos.Z) < 2.4 and (p.deep or 0) < 1.5
end

-- What's come back, off the ones that are out there
local function listens(m: One)
	local w, t = m.w, now()
	local foot = Bells.foot(t, 1)
	if w.beat > 0 and foot ~= m.foot then
		m.foot = foot
		if foot % Bells.EVERY == 0 and (w.vel * FLAT).Magnitude > 1 and (m.stage == "walk" or m.stage == "look" or m.stage == "search") then
			-- (everybody's own ears see to that one)
			table.insert(m.waves, { at = w.pos, t = foot * Bells.BEAT[1], felt = {} } :: Wave)
		end
	end
	for i = #m.waves, 1, -1 do
		local v = m.waves[i]
		local since = t - v.t
		if since * Bells.SPEED > Bells.SPREAD + 40 or since < -5 then
			table.remove(m.waves, i)
			continue
		end
		for _, p in Brain.players() do
			local who = p.player
			local been = v.felt[who] or 0
			if been < 2 then
				local far = flat(p.pos, v.at)
				local due = far / Bells.SPEED + Bells.LATE[been + 1]
				if since > due then
					local pace = (p.vel * FLAT).Magnitude
					if far < Bells.felt(pace, p.crouch) and p.visible > 0.01 and grounded(p) then
						v.felt[who] = been + 1
						if been == 1 then
							feels(m, p, pace)
							if m.stage == "alarm" then
								return
							end
						end
					else
						v.felt[who] = 2
					end
				end
			end
		end
	end
end

-- Somebody he's as good as trodden on
local function bumped(m: One): any?
	local w = m.w
	for _, p in Brain.players() do
		if p.alive and p.visible > 0.01 and math.abs(p.pos.Y - w.pos.Y) < 4.5 then
			local far = flat(p.pos, w.pos)
			local pace = (p.vel * FLAT).Magnitude
			-- (from behind, and low, and slowly: he'd not know a thing about it)
			local soft = p.crouch and pace < 6
			local near = if soft then (if unit(p.pos - w.pos, w.face):Dot(w.face) > 0 then 5 else 0) elseif pace > 2 then 8.5 else 5
			if far < near and Brain.clear(w.pos + UP * 3, p.eye) then
				return p
			end
		end
	end
	return nil
end

-- Up it goes. at: who it's for
local function rear(m: One, at: Vector3)
	m.mark = at
	m.down = clock + REST
	stage(m, "rear", UPFOR)
	stand(m, at + UP * 4)
	say(m, "rear")
end

-- That's everybody who was stood behind it on the floor. from: where they were too near to
local function heap(m: One, from: Vector3, reach: number): number
	local n = 0
	for _, o in Brain.all do
		if o ~= m.w and not o.dead and not o.k.tame and not o.k.low and not o.k.blind and not o.aloft and not o.companion and not o.k.firm and o.kind ~= "doorman" and o.kind ~= "wendigo" and o.state ~= "down" and flat(o.pos, from) < reach and math.abs(o.pos.Y - from.Y) < 6 and o.cell == 0 then
			local way = unit(o.pos - from, o.face)
			Brain.topple(o, way * 0.7)
			Net.Tell:FireAllClients("struck", o.id, "chest", way * 9, 0.5, "down", false, nil, nil, nil)
			n += 1
		end
	end
	return n
end

-- And down
local function slam(m: One)
	local w = m.w
	say(m, "slam")
	local at = w.pos + w.face * 1.6
	Noise.emit(at + UP, 92, 0.6, nil, "toll")
	local n = heap(m, at, Bells.SLAM - 1)
	for _, p in Brain.players() do
		local d = flat(p.pos, at)
		if p.alive and d < Bells.SLAM and math.abs(p.pos.Y - w.pos.Y) < 5 and Brain.clear(at + UP * 3, p.eye) then
			local k = d / Bells.SLAM
			Brain.hurt(p.player, w, w.k.damage * (1 - 0.72 * k) * Brain.aggression * Brain.harm, at, "ram")
			Recorder.note(p.player, "bellwether", string.format("came down on them, %.0f off", d))
		end
	end
	if n > 0 then
		Recorder.note(nil, "bellwether", string.format("and on %d of his own", n))
	end
	table.insert(m.waves, { at = at, t = now(), felt = {} } :: Wave)
	stage(m, "stuck", Bells.STUCK)
	stand(m)
end

-- Somebody's rung it for him. Every one of them puts a foot down that shouldn't have been there
local function rung(m: One, by: any)
	local w = m.w
	m.knocked = nil
	say(m, "struck")
	Noise.emit(w.pos + UP * 4, 84, 0, nil, "toll")
	if clock > m.trip then
		m.trip = clock + Bells.TRIP
		local n = 0
		for _, o in people(m) do
			if o.state ~= "down" and o.state ~= "rise" and not o.aloft and flat(o.pos, w.pos) < 40 then
				local way = unit(o.vel, o.face)
				Brain.topple(o, way * 0.5)
				Net.Tell:FireAllClients("struck", o.id, "chest", way * 5, 0.35, "down", false, nil, nil, nil)
				n += 1
			end
		end
		Recorder.note(if by and by ~= true then by else nil, "bellwether", string.format("rung for him: %d down", n))
	end
	if m.stage == "rear" then
		-- (it was all he could do to stay up there)
		say(m, "trip")
		stage(m, "stuck", Bells.STUCK * 0.75)
		return
	elseif m.stage == "alarm" or m.stage == "stuck" then
		return
	end
	local p = if by and by ~= true then of(by) else nil
	if p and flat(p.pos, w.pos) < 13 then
		alarm(m, p, "was hit")
	else
		-- he'd like to know who that was
		wonder(m, if p then w.pos:Lerp(p.pos, 0.5) else w.pos + w.face * 12, if p then p.player else nil)
		m.toll = clock + 2.1
	end
end

-- What he's heard that's worth going to see about
local function off(m: One): boolean
	local h = m.heard
	if not h then
		return false
	end
	stage(m, "look", 46)
	m.house = h.house
	m.mark = if h.house > 0 then front(h.house, m.w.pos) else h.at
	m.who = h.who
	m.heard = nil
	Recorder.note(h.who, "bellwether", string.format("off to see about something, %.0f away", flat(h.at, m.w.pos)))
	return true
end

local ON: { [string]: (One, Brain.Infected, number) -> () } = {}

ON.walk = function(m: One, w: Brain.Infected, dt: number)
	local p = bumped(m)
	if p then
		alarm(m, p, "walked into them")
		return
	elseif off(m) then
		return
	end
	local to = m.path[m.i]
	if not to then
		-- that's the end of the road. Back the other way; or if he's been, he's been
		m.turns += 1
		if m.turns > 1 then
			m.off = true
		end
		local n = #m.path
		for k = 1, n // 2 do
			m.path[k], m.path[n + 1 - k] = m.path[n + 1 - k], m.path[k]
		end
		m.i = 1
		stage(m, "stop", rng:NextNumber(9, 14))
		return
	end
	walk(m, to, PACE)
	if flat(w.pos, to) < 3.4 or m.t > 30 or w.tries > 2 then
		m.i += 1
		m.t = 0
		w.target, w.tries = nil, 0
		if m.stops[m.i - 1] and not m.off then
			stage(m, "stop", rng:NextNumber(13, 21))
			m.toll = clock + 3
			return
		end
	end
	if clock > m.toll then
		m.toll = clock + Bells.BEAT[1] * Bells.EVERY
		Flock.gather(m.flock, w.pos, Bells.GATHER, false)
	end
end

-- He stops, and they all do, and nobody says anything
ON.stop = function(m: One, w: Brain.Infected, dt: number)
	local p = bumped(m)
	if p then
		alarm(m, p, "walked into them")
		return
	elseif off(m) then
		return
	end
	stand(m)
	if clock > m.toll then
		m.toll = clock + 5.5
		toll(m, "slow")
		Flock.gather(m.flock, w.pos, Bells.GATHER, false)
	end
	if m.t > m.secs then
		stage(m, "walk")
	end
end

-- There was something over there, and he's bringing everybody to see
ON.look = function(m: One, w: Brain.Infected, dt: number)
	local p = bumped(m)
	if p then
		alarm(m, p, "walked into them")
		return
	end
	if m.heard and not (m.heard.house > 0 and m.heard.house == m.house) then
		off(m)
		return
	end
	local far = flat(w.pos, m.mark)
	if not m.reached then
		walk(m, m.mark, HURRY)
		if clock > m.toll then
			m.toll = clock + Bells.BEAT[1] * Bells.EVERY
			Flock.gather(m.flock, w.pos, Bells.GATHER, false)
		end
		if far < (if m.house > 0 then 3 else 7) or m.t > m.secs or (w.tries > 2 and far < 26) then
			m.reached, m.t, m.toll = true, 0, clock + 1.5
			local q = of(m.who)
			if m.house > 0 and q and q.cell // 100 == m.house then
				alarm(m, q, "came to the house")
			end
		end
		return
	end
	-- he has a good look round
	local a = m.t * 0.9 + w.seed
	stand(m, w.pos + Vector3.new(math.cos(a) * 20, 5, math.sin(a) * 20))
	if clock > m.toll then
		m.toll = clock + 5
		toll(m, "slow")
	end
	m.heard = nil
	if m.t > 9 then
		stage(m, "walk")
	end
end

-- He's stopped, and so has everything behind him. Nobody move
ON.feel = function(m: One, w: Brain.Infected, _dt: number)
	local p = bumped(m)
	if p then
		alarm(m, p, "walked into them")
		return
	end
	stand(m, m.mark + UP * 4)
	if clock > m.toll then
		m.toll = 1e9
		toll(m, "slow")
	end
	if m.t > m.secs then
		m.toll = clock + 2
		if not off(m) then
			stage(m, "walk")
		end
	end
end

-- Whoever's nearest, if they're near enough to have it brought down on them, and he knows they're there
local function under(m: One): any?
	local w = m.w
	if clock < m.down then
		return nil
	end
	local best, near = nil, Bells.SLAM - 3
	for _, p in Brain.players() do
		if p.alive and p.visible > 0.01 then
			local far = flat(p.pos, w.pos)
			local moves = (p.vel * FLAT).Magnitude > (if p.crouch then 5.5 else 1.5)
			if far < near and math.abs(p.pos.Y - w.pos.Y) < 4.5 and (moves or far < 5 or (m.lost < 1.5 and flat(p.pos, m.mark) < 3)) and Brain.clear(w.pos + UP * 3, p.eye) then
				best, near = p, far
			end
		end
	end
	return best
end

-- He's got you, and he's telling everybody
ON.alarm = function(m: One, w: Brain.Infected, dt: number)
	local q = of(m.who)
	m.lost += dt
	if q and q.cell > 0 and m.lost < 3 then
		m.house = q.cell // 100 -- (there's a door just shut on it)
	elseif q and q.cell == 0 and m.house > 0 and m.lost < 1 then
		m.house = 0
	end
	if not q or m.lost > (if m.house > 0 then GIVES_IN else GIVES) or m.t > LONGEST then
		loose(m)
		w.sure, w.prey = 0, nil
		if not q then
			m.off = true -- there's nobody left to ring for
		end
		stage(m, "search", 20)
		return
	end
	local p = under(m)
	if p then
		m.up = "alarm"
		rear(m, p.pos)
		return
	end
	w.prey = nil
	local mark = if m.house > 0 then front(m.house, w.pos) else m.mark
	local far = flat(w.pos, mark)
	if far > (if w.state == "stalk" then (if m.house > 0 then 2 else NEAR - 2) else (if m.house > 0 then 8 else NEAR + 2)) then
		walk(m, mark, HURRY)
	else
		stand(m, m.mark + UP * 5)
	end
	if clock > m.toll then
		m.toll = clock + EVERY
		toll(m, "call")
		Noise.emit(w.pos + UP * 4, 88, 0, nil, "toll")
		if m.lost > 5 then
			return
		end
		-- and that's as good as pointing
		for o in m.band do
			if o.dead or Brain.all[o.id] ~= o then
				m.band[o] = nil
			elseif not o.led and not o.called and o.seen > 1 and (o.state == "hunt" or o.state == "curious" or o.state == "wander" or o.state == "still") then
				o.prey, o.sure, o.seen = q.player, 0.9, 0.7
				local h = if m.house > 0 then World.houses[m.house] else nil
				if h then
					o.siege, o.home = true, h.Position
				end
				Brain.become(o, "hunt", "hunt")
				Brain.go(o, if m.lost < 2 then q.pos else m.mark)
			end
		end
	end
end

ON.rear = function(m: One, w: Brain.Infected, _dt: number)
	if m.t < UPFOR * 0.55 then
		local q = of(m.who)
		m.mark = if q and flat(q.pos, w.pos) < Bells.SLAM + 4 then q.pos else m.mark
	end
	stand(m, m.mark + UP * 4)
	if m.t > UPFOR then
		slam(m)
	end
end

-- It's in the ground, as far as it'll go. This is as good a time as you'll get
ON.stuck = function(m: One, _w: Brain.Infected, _dt: number)
	stand(m)
	if m.t > m.secs then
		stage(m, "alarm")
		m.toll = clock + 1.2
	end
end

-- He had you a minute ago
ON.search = function(m: One, w: Brain.Infected, dt: number)
	local p = bumped(m)
	if p then
		alarm(m, p, "walked into them")
		return
	elseif off(m) then
		return
	end
	back(m)
	if m.house == 0 and not m.off and not m.reached and flat(w.pos, m.mark) > 5 and m.t < 13 then
		walk(m, m.mark, PACE)
	else
		m.reached = true
		stand(m, w.pos + Vector3.new(math.cos(m.t) * 20, 5, math.sin(m.t) * 20))
	end
	if clock > m.toll then
		m.toll = clock + 3
		toll(m, "slow")
	end
	if m.t > m.secs then
		m.house = 0
		loose(m)
		stage(m, "walk")
	end
end

-- There's no bell. He doesn't know what to do with his hands
ON.cracked = function(m: One, w: Brain.Infected, dt: number)
	local p: any, far: number = nearest(w.pos)
	if p and far < 11 and w.state ~= "stalk" then
		Brain.think(w, dt)
		if w.state == "hunt" or w.state == "attack" then
			return
		end
	end
	if m.t > 5 then
		m.off = true
		local to = m.path[m.i] or w.pos + w.face * 30
		walk(m, to, PACE)
		if flat(w.pos, to) < 4 or w.tries > 2 then
			m.i += 1
			w.target, w.tries = nil, 0
			if m.i > #m.path then
				m.path = { w.pos + unit(w.pos - (if p then p.pos else w.pos - w.face), w.face) * 60 }
				m.i = 1
			end
		end
	elseif w.state ~= "hunt" and w.state ~= "attack" then
		stand(m)
	end
end

-- Something's out there that even he goes quiet for
ON.hide = function(m: One, w: Brain.Infected, _dt: number)
	stand(m)
	if not Brain.dread or flat(Brain.dread :: Vector3, w.pos) > 105 then
		stage(m, "walk")
	end
end

local BORING: { [string]: number } = { bash = 0, step = 0.45, swing = 0.6, breath = 0, splash = 0.3 }

local function hear(m: One, what: string, at: Vector3, strength: number, who: Player?)
	local w = m.w
	if w.dead or w.called or m.stage == "cracked" or m.stage == "hide" or m.off or what == "toll" then
		return
	end
	local much = strength * (BORING[what] or 1)
	if what == "chime" or what == "bell" then
		much += 60 -- (who's that?)
	end
	if m.stage == "rear" or m.stage == "stuck" then
		return
	elseif m.stage == "alarm" then
		-- he can't feel you any more, but he can hear you in there
		if who and who == m.who and much > 5 then
			m.lost = math.min(m.lost, 2)
			if m.house == 0 then
				m.mark = at
			end
		end
		return
	elseif much < 11 then
		return
	elseif m.stage == "feel" then
		if who and flat(at, m.w.pos) < 60 and much > 20 then
			m.mark = at
		end
	end
	local house = Nav.cell(at) // 100
	local last = m.heard
	if last and last.much > much then
		return
	end
	if m.stage == "look" and not m.reached and m.house > 0 and house == m.house then
		m.who = who or m.who
		return
	end
	m.heard = { at = Vector3.new(at.X, Land.height(at.X, at.Z), at.Z), much = much, who = who, house = if house > 0 and World.houses[house] then house else 0 }
end

local function crack(m: One, by: any?)
	local w = m.w
	stage(m, "cracked")
	w.prey, w.sure = if by then by.player else nil, if by then 1 else 0
	w.beat = 0
	m.flock.halted = nil
	local all = people(m)
	loose(m)
	Flock.finish(m.flock)
	Flock.scatter(all, w.pos)
	Net.Tell:FireAllClients("toll", w.id, "crack")
	Noise.emit(w.pos + UP * 4, 90, 0.3, nil, "glass")
	Recorder.note(if by then by.player else nil, "bellwether", string.format("cracked, and %d of them off", #all))
end

local function mind(w: Brain.Infected, dt: number)
	local m = Bellwethers.all[w.id]
	if not m then
		return
	end
	m.t += dt
	w.repath += dt
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos, ear.house = w.pos + UP * 5, w.cell // 100
	end
	local hurt = w.hp < m.hp
	m.hp = w.hp
	if m.stage ~= "cracked" then
		local bell = (w.plates and w.plates.bell) or 0
		local by: any, far: number = nearest(w.pos)
		if bell <= 0 then
			crack(m, if by and far < 90 then by else nil)
			return
		end
		m.bell = bell
		if m.knocked then
			rung(m, m.knocked) -- you can hear that in Tallow
			hurt = false
		end
		if hurt and by and far < 90 and m.stage ~= "alarm" and m.stage ~= "rear" and m.stage ~= "stuck" then
			alarm(m, by, "was hit")
			return
		end
		if not w.called then
			listens(m)
		end
	end
	if w.called then
		-- he's to go down to the water, and they're all to come with him
		if not m.away then
			m.away = true
			loose(m)
			w.beat = 1
			m.flock.halted = nil
		end
		Brain.think(w, dt)
		return
	elseif m.away then
		m.away = false
		stage(m, "stop", 12)
	end
	w.beat = if m.stage == "cracked" then 0 else 1
	local dread = Brain.dread
	if dread and m.stage ~= "hide" and m.stage ~= "rear" and m.stage ~= "cracked" and flat(dread, w.pos) < 85 then
		loose(m)
		stage(m, "hide")
	end
	ON[m.stage](m, w, dt)
end

-- The roads ------------------------------------------------------------------------------------------------------------------

local lines: { { Vector3 } }? = nil
local function roads(): { { Vector3 } }
	if not lines then
		local out = {}
		for _, r in Land.roads do
			table.insert(out, r.line)
		end
		for _, s in STREETS do
			local line = {}
			for i = 1, #s - 1 do
				local n = math.ceil(flat(s[i], s[i + 1]) / 14)
				for k = 0, n - 1 do
					table.insert(line, s[i]:Lerp(s[i + 1], k / n))
				end
			end
			table.insert(line, s[#s])
			table.insert(out, line)
		end
		lines = out
	end
	return lines :: any
end

-- Along that one from there, and on to whatever it joins, until that's far enough
local function follow(r: number, i: number, way: number, far: number): { Vector3 }
	local list = roads()
	local out = {}
	local been, went = { [r] = true }, 0
	local at = list[r][i]
	while went < far do
		i += way
		local p = list[r][i]
		if p then
			went += flat(p, at)
			at = p
			table.insert(out, p)
			-- there's another turns off it here
			if rng:NextNumber() < 0.5 then
				for k, line in list do
					if not been[k] and (flat(line[1], p) < 9 or flat(line[#line], p) < 9) then
						been[k] = true
						r = k
						i, way = if flat(line[1], p) < 9 then 1 else #line, if flat(line[1], p) < 9 then 1 else -1
						break
					end
				end
			end
		else
			local on = false
			for k, line in list do
				if not been[k] then
					local best, near = 0, 24
					for j, q in line do
						if flat(q, at) < near then
							best, near = j, flat(q, at)
						end
					end
					if best > 0 then
						been[k], on = true, true
						r, i = k, best
						way = if best < #line * 0.15 then 1 elseif best > #line * 0.85 then -1 elseif rng:NextNumber() < 0.5 then 1 else -1
						break
					end
				end
			end
			if not on then
				break
			end
		end
	end
	return out
end

-- A walk that goes by somewhere: from well short of it to well past it
local function route(by: Vector3): { Vector3 }?
	local r, i, near = 0, 0, 1e9
	for k, line in roads() do
		for j, p in line do
			if flat(p, by) < near then
				r, i, near = k, j, flat(p, by)
			end
		end
	end
	if r == 0 then
		return nil
	end
	local way = if rng:NextNumber() < 0.5 then 1 else -1
	local before, after = follow(r, i, -way, rng:NextNumber(190, 260)), follow(r, i, way, 260)
	local all = {}
	for k = #before, 1, -1 do
		table.insert(all, before[k])
	end
	table.insert(all, roads()[r][i])
	table.move(after, 1, #after, #all + 1, all)
	-- (one every so often, a little to one side or the other)
	local out, last = {}, nil :: Vector3?
	for k, p in all do
		if not last or flat(p, last) > 13 or k == #all then
			local q = Vector3.new(p.X + rng:NextNumber(-1.2, 1.2), 0, p.Z + rng:NextNumber(-1.2, 1.2))
			if open(q) then
				table.insert(out, Vector3.new(q.X, Land.height(q.X, q.Z), q.Z))
				last = p
			end
		end
	end
	return if #out > 5 then out else nil
end
Bellwethers.route = route

function Bellwethers.raise(path: { Vector3 }, n: number): One
	local at = path[1]
	local face = if path[2] then unit(path[2] - at, Vector3.zAxis) else Vector3.zAxis
	local w = Brain.spawn("bellwether", LOOK, at, face, "wander")
	local f = Flock.new(w, nil, math.min(10, n + (if #People.list > 1 then 2 else 1)))
	local m: One = {
		w = w, flock = f, stage = "walk", t = 0, secs = 1e9, path = path, i = 2, stops = {}, band = {}, who = nil, mark = at, lost = 0, house = 0, heard = nil,
		toll = clock + 1, bell = (w.plates and w.plates.bell) or 0, hp = w.hp, alone = 0, turns = 0, waves = {}, foot = -1, knocked = nil, trip = -99, down = clock + 2, twice = -99,
	}
	local gap = 0
	for i = 3, #path do
		gap += flat(path[i], path[i - 1])
		if gap > 95 then
			m.stops[i], gap = true, rng:NextNumber(-30, 20)
		end
	end
	Bellwethers.all[w.id] = m
	w.beat = 1
	Noise.ears[w.id] = {
		pos = at + UP * 5, house = w.cell // 100, floor = 3 + math.min(0, Terms.ears()),
		hear = function(what, from, strength, who)
			hear(m, what, from, strength, who)
		end,
	}
	for k = 1, n do
		local back, side = Bells.place(k, 1)
		local p = at - face * back + Vector3.new(-face.Z, 0, face.X) * side
		if not open(p) then
			p = at - face * (1.5 + back * 0.6)
		end
		if open(p) then
			local kind = if n > 4 and k == 3 then "crusted" elseif rng:NextNumber() < 0.45 then "fresh" else "resident"
			Flock.join(f, Brain.spawn(kind, Director.lookOf(kind, p), p, face, "wander"))
		end
	end
	Recorder.note(nil, "bellwether", string.format("out, at %.0f,%.0f with %d behind him", at.X, at.Z, #f.list))
	return m
end

-- Right there, and off along whichever road's nearest (the panel, and whatever else wants one in a particular place)
function Bellwethers.put(at: Vector3, n: number): One?
	local path = route(at)
	if not path then
		return nil
	end
	local i, near = 1, 1e9
	for k, p in path do
		if flat(p, at) < near then
			i, near = k, flat(p, at)
		end
	end
	-- (or on the road itself, if that's off the edge of everything)
	local out = if open(at) then { at } else { path[i] }
	table.move(path, math.min(i + 1, #path), #path, 2, out)
	return Bellwethers.raise(out, n)
end

-- Somewhere up the road, where nobody'd see him come from
local function set(): boolean
	local list = Brain.players()
	if #list == 0 then
		return false
	end
	local p = list[rng:NextInteger(1, #list)]
	if not p.alive then
		return false
	end
	for _ = 1, 5 do
		local path = route(p.pos)
		if path then
			-- he might have to start from the other end of it
			for _ = 1, 2 do
				local _, far = nearest(path[1])
				if far > 118 and not shows(path[1], 160) then
					Bellwethers.raise(path, Bells.size(#People.list, Director.tolls))
					if Director.tolled == 0 then
						Director.tolled = Director.day -- (it's on the radio in the morning)
					end
					Director.tolls += 1
					return true
				end
				local n = #path
				for k = 1, n // 2 do
					path[k], path[n + 1 - k] = path[n + 1 - k], path[k]
				end
			end
		end
	end
	return false
end

function Bellwethers.step(dt: number)
	clock += dt
	local day, hour = Director.day, Director.hour
	local over = Director.calm or Brain.swell or (day % 7 == 0 and hour > 16)
	local gone = #People.list > 0
	for _, p in People.list do
		gone = gone and not p.alive
	end
	local count = 0
	for id, m in Bellwethers.all do
		local w = m.w
		if Brain.all[id] ~= w or w.dead then
			Bellwethers.all[id] = nil
			continue
		end
		count += 1
		if gone then
			m.off = true
		end
		if (over or m.off) and not w.called then
			local _, far = nearest(w.pos)
			m.alone = if shows(w.pos, 130) then 0 else m.alone + dt
			if m.stage ~= "alarm" and ((m.alone > 4 and far > 72) or far > 210) then
				-- (and whoever's behind him goes wherever it is he goes)
				local all = table.clone(m.flock.list)
				Flock.finish(m.flock)
				loose(m)
				for _, o in all do
					local _, off_ = nearest(o.pos)
					Flock.free(o)
					if off_ > 60 and not shows(o.pos, 130) then
						Brain.remove(o)
					else
						Director.enough(o)
					end
				end
				Brain.remove(w)
				Bellwethers.all[id] = nil
				count -= 1
			end
		end
	end
	Director.belled = count > 0
	if over then
		return
	end
	if today.n ~= day then
		-- some time between getting up and midnight
		today.n = day
		today.at = if Bells.today(day, rng:NextNumber()) then rng:NextNumber(math.max(8, math.min(hour, 21)), 22.5) else nil
	end
	if gone then
		Bellwethers.due = math.max(Bellwethers.due, clock + 150)
	end
	if today.at and hour > today.at and count == 0 and (clock > Bellwethers.due or Bellwethers.due == 1e9) and not Director.busy() and next(Repeaters.all) == nil then
		Bellwethers.due = clock + 9
		if set() then
			today.at = nil
			Bellwethers.due = 1e9
		end
	end
end

-- That's him done. What it does to the rest of them depends on whether they heard
local function ended(id: number, where: string, by: Player?, how: string?)
	local m = Bellwethers.all[id]
	if not m then
		return
	end
	Bellwethers.all[id] = nil
	local w = m.w
	local all = people(m)
	loose(m)
	Flock.finish(m.flock)
	if m.stage ~= "cracked" then
		if how == "quiet" then
			Flock.stand(all, 28)
			say(m, "still")
		else
			Flock.scatter(all, w.pos)
			say(m, "drop")
		end
		if w.plates and w.plates.bell and where ~= "sea" then
			Tolls.leave(id, w.pos, w.face)
		end
		Recorder.note(by, "bellwether", string.format("dead%s, with %d behind him", if how == "quiet" then ", quietly" else "", #all))
	end
	if where ~= "sea" then
		local at = w.pos + unit(w.face, Vector3.zAxis):Cross(UP) * 1.6
		Home.lay("clapper", Vector3.new(at.X, Footing.height(at), at.Z), 1)
	end
end

-- What it's like to hit him. Most of what you'd hit's a bell, and what isn't's rock
local function blow(w: Brain.Infected, where: string, damage: number, impact: number, by: Player?): (number, number, string?)
	local m = Bellwethers.all[w.id]
	local whole = w.plates and w.plates.bell
	if where == "chest" or where == "belly" then
		if whole then
			if not by and impact > 30 then
				-- (something's gone off beside him)
				Brain.crack(w, "bell", damage * 1.1)
			end
			damage *= 0.4 -- (there's all that to get through first)
			if m then
				m.knocked = by or true
			end
		end
	elseif where ~= "head" then
		damage *= 0.4
		impact *= 0.2
	end
	return damage, impact, if whole then "hurt" elseif impact > 20 and w.state ~= "attack" then "stagger" else "hurt"
end

-- (a tin, or a pebble: it doesn't hurt him, but it rings)
local function clink(w: Brain.Infected, by: Player)
	local m = Bellwethers.all[w.id]
	if m and w.plates and w.plates.bell then
		m.knocked = by
	end
end

-- One of them's seen somebody, so he wants to as well
local function noticed(f: Flock.Flock, who: Player, at: Vector3)
	local w = f.leader
	local m = if w then Bellwethers.all[w.id] else nil
	if m and w and not w.dead and (m.stage == "walk" or m.stage == "stop" or m.stage == "look" or m.stage == "search") and not m.off then
		m.heard = { at = at, much = 99, who = who, house = 0 }
	end
end

-- (the panel wants him to have seen somebody)
function Bellwethers.rouse(m: One, p: People.Person)
	local q = of(p.player)
	if q and m.stage ~= "cracked" then
		alarm(m, q, "was told")
	end
end

function Bellwethers.start()
	Brain.minds.bellwether, Brain.blows.bellwether, Brain.knocks.bellwether = mind, blow, clink;
	(Brain.killed :: BindableEvent).Event:Connect(ended);
	(Flock.noticed :: BindableEvent).Event:Connect(noticed)
end

return Bellwethers
