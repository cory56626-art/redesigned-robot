--!strict
-- They follow the bell. It doesn't much matter whose hands it's in. While it's going they're as good as asleep on their feet:
-- one behind another, all in step, and they don't hear you, and you'd have to walk into one before it saw you.
--
-- Whoever's leading leaves a trail, and each of them has its place along it. When it's all over it's over for every one of
-- them at once; and what they do then depends on how it ended.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Bells = require(Shared.Bells)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)

-- leader: one of them, or who: one of you. how: whose beat it is (Bells.BEAT). trail: where it's been, latest last. list: who's
-- in it, in order. pace: how fast it's going; halted: it's stopped, and since which way it was facing. till: when a hand bell
-- wants ringing again; rush: how long whoever's got it has been running
export type Flock = {
	id: number, leader: Brain.Infected?, who: Player?, how: number, trail: { Vector3 }, list: { Brain.Infected }, most: number,
	pace: number, halted: Vector3?, till: number, rush: number, over: boolean, spot: Vector3?, -- (or it's nobody's: it's only somewhere to stand)
	hit: boolean?, -- (somebody's hit one of them, or something else)
}
-- What one of them's up to. follow: it's in its place. stand: it's been switched off. scatter: it's off, anywhere. look:
-- it's just come round, and it doesn't know where it is
export type Led = { flock: Flock?, n: number, how: string, till: number, to: Vector3?, who: Player?, next: number }

local Flock = { all = {} :: { [number]: Flock }, noticed = Instance.new("BindableEvent"), ended = Instance.new("BindableEvent") }

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local STRIDE = 1.5 -- how often the trail's written down
local LONG = 44 -- and how much of it's kept
local clock, nextId = 0, 0
local rng = Random.new()

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else or_
end

local function person(who: Player?): any?
	for _, p in Brain.players() do
		if p.player == who and p.alive then
			return p
		end
	end
	return nil
end

local function put(w: Brain.Infected, at: Vector3?)
	-- stood where it is
	if w.state ~= "curious" then
		Brain.become(w, "curious", "idle")
	end
	w.mood, w.t, w.burst = "idle", 0, 1e9
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
	w.look_ = at
end

local function blank(w: Brain.Infected)
	w.prey, w.sure, w.seen, w.interest, w.look_, w.shift, w.light, w.woke = nil, 0, 99, 0, nil, nil, nil, nil
end

-- Would it come? hand: to one that's only in somebody's hand. It has to have nothing better to do
function Flock.can(w: Brain.Infected): boolean
	local k, s = w.k, w.state
	if w.dead or w.led or w.called or k.blind or k.apart or k.tame or k.low or k.lives or w.post or w.aloft or w.fall or w.leave or w.siege or w.swell or w.companion or w.game or w.fled or w.passing or w.kind == "doorman" then
		return false
	end
	if (w.prey and w.seen < 4) or w.sure > 0.5 then
		return false
	end
	return s == "still" or s == "wander" or s == "curious" or s == "work" or (s == "hunt" and w.seen > 4)
end

function Flock.new(leader: Brain.Infected?, who: Player?, most: number): Flock
	nextId += 1
	local f: Flock = {
		id = nextId, leader = leader, who = who, how = if who then 2 else 1, trail = {}, list = {}, most = most,
		pace = 0, halted = nil, till = 1e9, rush = 0, over = false,
	}
	Flock.all[f.id] = f
	return f
end

function Flock.of(who: Player): Flock?
	for _, f in Flock.all do
		if f.who == who and not f.over then
			return f
		end
	end
	return nil
end

function Flock.join(f: Flock, w: Brain.Infected)
	if w.state ~= "still" then
		Brain.lull(w)
	end
	blank(w)
	table.insert(f.list, w)
	w.led, w.beat = { flock = f, n = #f.list, how = "follow", till = 1e9, to = nil, who = f.who, next = 0 } :: Led, f.how
	put(w, nil)
end

-- Everyone near enough to have heard that, and with nothing better to do. How many came
function Flock.gather(f: Flock, at: Vector3, reach: number, indoors: boolean): number
	local near: { { w: Brain.Infected, d: number } } = {}
	for _, w in Brain.all do
		local d = flat(w.pos, at)
		if d < reach and math.abs(w.pos.Y - at.Y) < 16 and (indoors or w.cell == 0) and Flock.can(w) then
			table.insert(near, { w = w, d = d })
		end
	end
	table.sort(near, function(a: any, b: any): boolean
		return a.d < b.d
	end)
	local n = 0
	for _, x in near do
		if #f.list >= f.most then
			break
		end
		Flock.join(f, x.w)
		n += 1
	end
	return n
end

local function free(w: Brain.Infected)
	w.led, w.beat = nil, 0
end
Flock.free = free

-- It's got over it. Half of them have had enough of wherever this is; the rest are only one of the ones about, now
local function round(w: Brain.Infected)
	free(w)
	blank(w)
	w.home, w.drift, w.burst, w.t, w.target, w.legs, w.leg = w.pos, nil, rng:NextNumber(0.5, 3), 0, nil, {}, 1
	Brain.become(w, "wander", "idle")
	if rng:NextNumber() < 0.5 then
		Director.enough(w)
	end
end

local function off(w: Brain.Infected, how: string, secs: number, from: Vector3?)
	blank(w)
	w.led = { flock = nil, n = 0, how = how, till = clock + secs, to = from, who = nil, next = 0 } :: Led
	w.beat = if how == "stand" then 1 else 0 -- (they've still got their heads down. They're waiting for the next one)
end

-- There's nobody left in it, and there isn't going to be
function Flock.finish(f: Flock)
	f.over = true
	Flock.all[f.id] = nil
	table.clear(f.list)
end

-- The bell's gone, and not quietly: every one of them for itself
function Flock.scatter(list: { Brain.Infected }, from: Vector3)
	for _, w in list do
		if not w.dead and not w.called and w.state ~= "hold" then
			w.siege = false
			Brain.lull(w)
			off(w, "scatter", rng:NextNumber(5, 8.5), from)
		end
	end
end

-- It stopped, and nobody told them anything else
function Flock.stand(list: { Brain.Infected }, secs: number)
	for _, w in list do
		if not w.dead and not w.called and w.state ~= "hold" then
			w.siege = false
			Brain.lull(w)
			off(w, "stand", secs + rng:NextNumber(0, 5), nil)
			put(w, nil)
		end
	end
end

-- They've come round, and there's somebody stood right in front of them
function Flock.come(f: Flock, who: Player?)
	local list = table.clone(f.list)
	Flock.finish(f)
	for _, w in list do
		if not w.dead and w.led then
			off(w, "look", Bells.LOOK + rng:NextNumber(-0.5, 0.7), nil);
			(w.led :: Led).who = who
			put(w, nil)
			w.mood = "curious"
		end
	end
end

-- All of them, at once, and they know who it was
function Flock.wake(f: Flock, who: Player, at: Vector3): { Brain.Infected }
	local out = {}
	for _, w in f.list do
		if not w.dead and w.led then
			free(w)
			w.prey, w.sure, w.seen = who, 1, 0
			w.woke = { who = who, what = "bell", level = 90, far = flat(w.pos, at), last = os.clock() }
			Brain.become(w, "hunt", "hunt")
			Brain.go(w, at)
			table.insert(out, w)
		end
	end
	table.clear(f.list)
	return out
end

-- A place so far back along the trail, and which way it was going there
local function along(f: Flock, at: Vector3, face: Vector3, back: number): (Vector3, Vector3)
	local last, left = at, back
	for i = #f.trail, 1, -1 do
		local p = f.trail[i]
		local d = (last - p) * FLAT
		local m = d.Magnitude
		if m >= left and m > 1e-3 then
			return last - d / m * left, d / m
		end
		left -= m
		last = p
	end
	return last - face * left, face
end

local function leads(f: Flock): (Vector3?, Vector3)
	if f.spot then
		return f.spot, f.halted or Vector3.zAxis
	end
	local l = f.leader
	if l then
		return if l.dead or not Brain.all[l.id] then nil else l.pos, l.face
	end
	local p = person(f.who)
	if p then
		return p.pos, unit(p.gaze, Vector3.zAxis)
	end
	return nil, Vector3.zAxis
end

-- Somebody it's as good as walked into: or who's as good as walked into it. (Whoever's got the bell doesn't count; nor does
-- anybody with whoever's got the bell, unless they're running about)
local function met(w: Brain.Infected, l: Led): any?
	for _, p in Brain.players() do
		if p.alive and p.visible > 0.01 and p.player ~= l.who and math.abs(p.pos.Y - w.pos.Y) < 5 then
			local far, pace = flat(p.pos, w.pos), (p.vel * FLAT).Magnitude
			local near = if l.who then (if pace > Bells.QUICK then 5 else 0) elseif pace > Bells.QUICK then 17 elseif (p.hushed or 0) > os.clock() then 2.5 elseif p.crouch then (if pace > 5.4 then 4 else 2.5) elseif pace > 1 then 8.5 else 4.5
			if far < near and Brain.clear(w.pos + UP * 4.5, p.eye) then
				return p
			end
		end
	end
	return nil
end

-- One of them, for one thought. True if that's all there is to think about
local function follow(w: Brain.Infected, dt: number): boolean
	local l = w.led :: Led
	local s = w.state
	w.repath += dt
	w.interest = 0
	if s == "attack" or s == "climb" or s == "knock" or s == "hold" then
		return true -- when it's finished
	elseif s == "hunt" and not w.prey then
		put(w, nil) -- (it's been down, and it's got up, and the bell's still going)
		s = w.state
	elseif s == "bash" or s == "hunt" then
		free(w) -- something's stopped it, or somebody has
		return false
	end
	w.prey, w.sure, w.seen = nil, 0, 99
	if l.how == "follow" then
		local f = l.flock
		if not f or f.over then
			round(w)
			return true
		end
		local lead, face = leads(f)
		if not lead then
			round(w)
			return true
		end
		local at: Vector3 = lead
		local p = met(w, l)
		if p then
			free(w)
			w.prey, w.sure, w.seen = p.player, 1, 0
			Brain.become(w, "hunt", "hunt")
			Brain.go(w, p.pos)
			Net.Tell:FireAllClients("voice", w.id, "Alert");
			(Flock.noticed :: BindableEvent):Fire(f, p.player, w.pos)
			return true
		end
		local to: Vector3
		if f.halted then
			local a, r = Bells.ring(l.n, #f.list)
			local back = -(f.halted :: Vector3)
			local c, k = math.cos(a), math.sin(a)
			to = at + Vector3.new(back.X * c - back.Z * k, 0, back.X * k + back.Z * c) * r
		else
			local back, side = Bells.place(l.n, f.how)
			local on, way = along(f, at, face, back)
			-- (no wider than the way through)
			to = on + Vector3.new(-way.Z, 0, way.X) * (if Nav.cell(on) ~= 0 then side * 0.35 else side)
			-- it's turned round, and it's coming back through the middle of them. They get out of its way
			local h = f.leader
			if h and h.target then
				local going_, off_ = unit(h.target - at, face), (w.pos - at) * FLAT
				local ahead = off_:Dot(going_)
				local across = Vector3.new(-going_.Z, 0, going_.X)
				if ahead > -1 and ahead < 13 then
					local out = off_:Dot(across)
					to = at + going_ * ahead + across * (if math.abs(out) > 0.4 then math.sign(out) else math.sign(side)) * math.max(5, math.abs(out))
				end
			end
		end
		local far = flat(to, w.pos)
		local going = s == "stalk"
		if far < (if going then 0.9 else 2.4) or (w.tries > 2 and far < 9) then
			if going then
				put(w, nil)
			end
			-- all of them the way it's facing, with their heads down
			w.look_ = w.pos + (if f.halted then unit(at - w.pos, face) else face) * 12
			w.tries = if far < 2.4 then 0 else w.tries
		else
			if not going then
				Brain.become(w, "stalk", "idle")
				w.target, w.repath = nil, 9
			end
			w.look_ = nil
			w.pace = math.clamp(f.pace + (far - 0.6) * 0.8, 1.5, if f.how == 2 or f.spot then 8.6 else 6.4)
			if not w.target or (w.repath > 0.3 and flat(w.target :: Vector3, to) > 1) then
				Brain.go(w, to)
			end
		end
		return true
	elseif l.how == "scatter" then
		if clock > l.till then
			round(w)
		elseif s ~= "stalk" or not w.target then
			local out = if l.to then unit(w.pos - (l.to :: Vector3), w.face) else w.face
			local a = rng:NextNumber(-1.1, 1.1)
			local c, k = math.cos(a), math.sin(a)
			Brain.become(w, "stalk", "idle")
			w.look_, w.pace = nil, math.min(w.k.run, 13) * rng:NextNumber(0.75, 1)
			Brain.go(w, w.pos + Vector3.new(out.X * c - out.Z * k, 0, out.X * k + out.Z * c) * rng:NextNumber(26, 52))
		end
		return true
	elseif clock > l.till then
		local p = if l.how == "look" then person(l.who) else nil
		if p and flat(p.pos, w.pos) < 34 and p.visible > 0.01 and Brain.clear(w.pos + UP * 5, p.eye) then
			free(w)
			w.home = w.pos
			w.prey, w.sure, w.seen = p.player, 1, 0
			w.woke = { who = p.player, what = "bell", level = 60, far = flat(p.pos, w.pos), last = os.clock() }
			Brain.become(w, "hunt", "hunt")
			Brain.go(w, p.pos)
			Net.Tell:FireAllClients("voice", w.id, "Alert")
		else
			round(w)
		end
		return true
	end
	-- stood there
	w.t, w.burst = 0, 1e9
	if l.how == "look" and clock > l.next then
		l.next = clock + rng:NextNumber(0.5, 1.1)
		local a = rng:NextNumber(0, 2 * math.pi)
		w.look_ = w.pos + Vector3.new(math.cos(a) * 14, 5, math.sin(a) * 14)
	end
	return true
end

function Flock.step(dt: number)
	clock += dt
	for id, f in Flock.all do
		local at, face = leads(f)
		if not at then
			-- (whoever had it's dead, or gone. If it was one of them that's been seen to already: Bellwethers)
			if f.who then
				Flock.come(f, nil);
				(Flock.ended :: BindableEvent):Fire(f, "gone")
			elseif #f.list == 0 then
				Flock.finish(f)
			end
			continue
		end
		-- who's still in it
		local n = 0
		for _, w in table.clone(f.list) do
			local l = w.led :: Led?
			if not w.dead and Brain.all[w.id] == w and l and l.flock == f and not w.called and not (f.who and flat(w.pos, at) > Bells.LOST) then
				n += 1
				f.list[n], l.n = w, n
			elseif l and l.flock == f and not w.dead then
				if w.called then
					w.led = nil -- (it's still in step, all the way down)
				else
					round(w)
				end
			end
		end
		for i = #f.list, n + 1, -1 do
			f.list[i] = nil
		end
		local last = f.trail[#f.trail]
		if not last or flat(last, at) > 14 then
			f.trail = { at - face * 4, at }
		elseif flat(last, at) > STRIDE then
			table.insert(f.trail, at)
			if #f.trail > LONG then
				table.remove(f.trail, 1)
			end
		end
		if f.spot then
			if clock > f.till or n == 0 and clock > f.till - 5 then
				local list = table.clone(f.list)
				Flock.finish(f)
				for _, w in list do
					round(w)
				end
			end
		elseif f.who then
			local p = person(f.who)
			local pace = if p then (p.vel * FLAT).Magnitude else 0
			f.pace = pace
			f.rush = if pace > Bells.QUICK then f.rush + dt else math.max(0, f.rush - dt * 2)
			local fell = p ~= nil and (p.down or p.caught) and true or false
			if clock > f.till or f.rush > 0.45 or f.hit or fell then
				local how = if f.hit then "hit" elseif fell then "gone" elseif clock > f.till then "out" else "ran"
				Flock.come(f, f.who);
				(Flock.ended :: BindableEvent):Fire(f, how)
			end
		end
	end
end

-- (a hand bell's been rung)
function Flock.hold(f: Flock)
	f.till = clock + Bells.HOLD
end

function Flock.clock(): number
	return clock
end

function Flock.start()
	Brain.follow = follow :: any
end

return Flock
