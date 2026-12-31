--!strict
-- She had the night board at the exchange in Tallow. The headset's still round her neck, and there's a row of pipes come up
-- down the front of her throat; and she's still putting people through.
--
-- She doesn't come after you. She keeps just out of sight, and goes where you go, and listens; and when you've made enough
-- noise to be worth it, she gives it back. The others can't tell the difference. They come to where it was, which is where
-- she is; and she's never very far from you.
--
-- While she's at it she can't hear and she isn't looking. That's when to go and find her.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Rules = require(Shared.Repeater)
local Terms = require(Shared.Terms)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Echo = require(script.Parent.Echo)
local Footing = require(script.Parent.Footing)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- stage: what she's doing, for how long (t, of secs). heard: what she's got; list: what she's saying, how far through it she
-- is, and from where. due: when she'll next say something; last: which bit of it she said the time before; plays, clicks: how
-- often she has. seen: how long somebody's been looking at her; shy: how many times that's sent her off. hp: what she had left
-- last time she looked; alone: seconds since anybody could have seen her; look: when she'll next see about somewhere better
export type One = {
	w: Brain.Infected, stage: string, t: number, secs: number, heard: { Rules.Said }, list: { { t: number, said: Rules.Said } }, n: number, due: number, last: number,
	plays: number, clicks: number, seen: number, shy: number, hp: number, alone: number, look: number, hit: boolean, away: boolean?, asked: boolean?, off: boolean?, turned: boolean?,
}

local Repeaters = { all = {} :: { [number]: One }, due = 1e9, FIRST = 3 }

local LOOK = "repeater_operator"
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local NEAR, FAR = 44, 68 -- how far off she likes to be
local EVERY = { 25, 45 } -- seconds between one go and the next
local ALONE = { 36, 60 } -- and when there's only the one of you to deal with what comes of it
local DARK = 0.5
local TOUCH = 8.5 -- you've as good as walked into her
local PLAYS, SHIES = 9, 4 -- after so many of either she's had enough of you, for tonight
local clock = 0
local rng = Random.new()
local night = { n = -1, left = 0 }

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else or_
end

local function stage(m: One, what: string, secs: number?)
	m.stage, m.t, m.secs = what, 0, secs or 1e9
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

-- Stood where she is, looking that way
local function stand(m: One, at: Vector3?)
	local w = m.w
	if w.state ~= "curious" then
		Brain.become(w, "curious", "idle")
	end
	w.mood, w.t, w.burst = "idle", 0, 1e9
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
	w.look_ = at or w.look_
	w.prey, w.sure, w.seen, w.interest = nil, 0, 99, 0
end

-- Somewhere outdoors anybody could walk to
local function open(p: Vector3): boolean
	if Land.outside(p.X, p.Z) > 0 or Nav.close(p.X, p.Z, 1.6) or Nav.cell(p) ~= 0 then
		return false
	end
	local y = Land.height(p.X, p.Z)
	return y < 40 and Footing.deep(p, y) < 0.6 and Land.near(Land.creek, p.X, p.Z) > 7
end

-- Could any of them see her there, if they looked? (It's dark. A good way off with nothing on her, she's not there)
local function shows(at: Vector3): boolean
	for _, p in Brain.players() do
		if p.alive and flat(p.pos, at) < 78 and Brain.clear(p.eye, at + UP * 5) then
			return true
		end
	end
	return false
end

-- Somewhere so far off from somebody, with something in between, that she can get to without going past them
local function spot(w: Brain.Infected, at: Vector3, least: number, most: number, hidden: boolean): Vector3?
	local best: Vector3?, cost = nil, 1e9
	for _ = 1, 18 do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(least, most)
		local p = Vector3.new(at.X + math.cos(a) * r, 0, at.Z + math.sin(a) * r)
		if not open(p) then
			continue
		end
		p = Vector3.new(p.X, Land.height(p.X, p.Z), p.Z)
		local go = (p - w.pos) * FLAT
		local along = math.clamp(((at - w.pos) * FLAT):Dot(go) / math.max(go:Dot(go), 1), 0, 1)
		local by = flat(w.pos + go * along, at)
		local c = go.Magnitude + math.max(0, 30 - by) * 6 + (if hidden and shows(p) then 130 else 0)
		if c < cost then
			best, cost = p, c
		end
	end
	return best
end

local function walk(m: One, to: Vector3, pace: number)
	local w = m.w
	w.look_, w.prey, w.sure, w.seen, w.interest = nil, nil, 0, 99, 0
	if w.state ~= "stalk" then
		Brain.become(w, "stalk", "idle")
	end
	w.mood, w.pace = "idle", pace
	Brain.go(w, to)
end

local function hushed(m: One)
	if #m.list > 0 then
		m.list, m.n = {}, 1
		Net.Tell:FireAllClients("hushed", m.w.id)
	end
end

local function later(m: One, least: number, most: number)
	m.due = clock + rng:NextNumber(least, most)
end

-- Off, and quick about it. She'll be back
local function bolt(m: One, from: Vector3)
	local w = m.w
	hushed(m)
	m.shy += 1
	m.seen, m.look = 0, 0
	stage(m, "flee", 11)
	later(m, 20, 34)
	local to: Vector3 = spot(w, from, 88, 128, true) :: any
	if not to then
		local p = w.pos + unit(w.pos - from, w.face) * 70
		to = Vector3.new(p.X, Land.height(p.X, p.Z), p.Z)
	end
	walk(m, to, w.k.run)
end

-- All of it, at once, right in your face; and then she hits you, because she's as frightened as you are
local function caught(m: One, p: any)
	local w = m.w
	hushed(m)
	m.hit = false
	stage(m, "caught", 2.6)
	w.look_ = nil
	w.prey, w.sure, w.seen, w.woke = p.player, 1, 0, { who = p.player, what = "", level = 0, far = flat(p.pos, w.pos), last = clock }
	Brain.become(w, "hunt", "hunt")
	Brain.go(w, p.pos)
	local all = {}
	for i = math.max(1, #m.heard - 5), #m.heard do
		table.insert(all, { t = rng:NextNumber(0, 0.45), said = m.heard[i] })
	end
	Repeaters.tell(w.id, all, "burst")
	Noise.emit(w.pos + UP * 5, 84, 0.1, nil, "copy")
	Recorder.note(p.player, "repeater", string.format("was walked in on, %.0f from them", flat(p.pos, w.pos)))
end

-- What everybody's to hear. The words go along with whose it was
function Repeaters.tell(id: number, list: { { t: number, said: Rules.Said } }, how: string)
	local out = {}
	for _, x in list do
		table.insert(out, { x.t, x.said.key, if x.said.who then x.said.who.UserId else 0 })
	end
	Net.Tell:FireAllClients("repeat", id, out, how)
end

-- How many of them are here on her account already
local function company(at: Vector3): number
	local n = 0
	for _, o in Brain.all do
		if not o.dead and not o.k.tame and not o.k.apart and (o.state == "hunt" or o.state == "curious" or o.state == "bash") and flat(o.pos, at) < 60 then
			n += 1
		end
	end
	return n
end

local function floored(): boolean
	for _, p in People.list do
		if p.down then
			return true
		end
	end
	return false
end

-- In with the breath, and then whatever she's got. Nothing, if you've been careful: only the pipes, clicking
local function speak(m: One)
	local w = m.w
	local list = Rules.phrase(m.heard, os.clock(), m.last, floored(), rng:NextNumber())
	local p: any = nearest(w.pos)
	-- (she turns her back to do it. She always did: it's bad manners to talk where people can hear)
	stand(m, if p then w.pos + unit(w.pos - p.pos, w.face) * 20 + UP * 8 else nil)
	m.asked = nil
	if list then
		m.list, m.n, m.last = list, 1, list[1].said.at
		m.plays += 1
		stage(m, "say", Rules.BREATH + list[#list].t + 2)
		Repeaters.tell(w.id, list, "say")
		local words = {}
		for _, x in list do
			table.insert(words, x.said.key)
		end
		Recorder.note(if p then p.player else nil, "repeater", string.format("said %s, %.0f from them", table.concat(words, " "), if p then flat(p.pos, w.pos) else 0))
	else
		m.clicks += 1
		stage(m, "say", 2.2)
		Repeaters.tell(w.id, {}, "say")
	end
end

local ON: { [string]: (One, Brain.Infected, number) -> () } = {}

-- Has somebody got their eyes on her? (She's got to be looking to know it. With her back to you she isn't)
local function watched(m: One, dt: number): any?
	local w = m.w
	local top = w.pos + UP * 5
	local by = nil
	for _, p in Brain.players() do
		if p.alive then
			local d = top - p.eye
			local far = d.Magnitude
			local on = if far > 0.1 then d.Unit:Dot(p.gaze) else 1
			local reach = if p.light and on > 0.94 then 62 elseif People.dark > DARK then 24 else 80
			if far < reach and on > 0.86 and w.face:Dot(unit(p.pos - w.pos, w.face)) > -0.25 and Brain.clear(p.eye, top) then
				by = p
			end
		end
	end
	m.seen = if by then m.seen + dt else math.max(0, m.seen - dt * 0.5)
	return if m.seen > 0.55 then by else nil
end

-- Near enough to have as good as trodden on her? (Not if she's no idea: somebody creeping up behind her is another matter)
local function trodden(w: Brain.Infected): any?
	for _, p in Brain.players() do
		if p.alive and p.visible > 0.01 and math.abs(p.pos.Y - w.pos.Y) < 5 then
			local d = (p.pos - w.pos) * FLAT
			local far = d.Magnitude
			if far < TOUCH and Brain.clear(w.pos + UP * 4, p.eye) then
				local before = far < 0.5 or d.Unit:Dot(w.face) > -0.1
				local pace = (p.vel * FLAT).Magnitude
				if before or pace > (if p.crouch then 9 else 5.5) then
					return p
				end
			end
		end
	end
	return nil
end

ON.follow = function(m: One, w: Brain.Infected, dt: number)
	local p: any, far: number = nearest(w.pos)
	if not p then
		stand(m)
		return
	end
	local q = trodden(w)
	if q then
		caught(m, q)
		return
	end
	q = watched(m, dt)
	if q then
		bolt(m, q.pos)
		return
	end
	m.look -= dt
	if m.look <= 0 then
		m.turned = nil
	end
	local moving = w.state == "stalk" and w.target ~= nil
	if m.look <= 0 then
		m.look = rng:NextNumber(1.4, 2.4)
		local bad = far < NEAR - 9 or far > FAR + 16 or (not moving and shows(w.pos))
		if bad or m.off then
			local to = spot(w, p.pos, if m.off then 100 else NEAR, if m.off then 150 else FAR, true)
			if to then
				walk(m, to, if far > 120 then w.k.run * 0.9 elseif far > 84 or far < 30 then 11 else w.k.walk)
				moving = true
			end
		end
	end
	if not moving then
		-- she only stands there with her head on one side. (Just after she's said something it's still with her back to you: she's
		-- listening for what comes of it. She'd hear you walk, by then)
		stand(m, if m.turned and m.look > 0 then nil else p.eye)
	end
	if m.asked and not moving then
		speak(m)
		return
	end
	if clock < m.due or moving or m.off then
		return
	end
	if far > 98 or company(w.pos) >= (if #People.list > 1 then 5 else 2) or Director.asleep or Director.busy() then
		later(m, 8, 14)
	else
		speak(m)
	end
end

-- She's giving it back. It goes out in the same order, with the same gaps, and she hears nothing else till it's done
ON.say = function(m: One, w: Brain.Infected, _dt: number)
	while m.list[m.n] and m.t >= Rules.BREATH + m.list[m.n].t do
		Echo.copy(w.pos + UP * 5, m.list[m.n].said.key)
		m.n += 1
	end
	stand(m)
	if m.t > m.secs then
		m.list, m.n = {}, 1
		local every = if #People.list > 1 then EVERY else ALONE
		later(m, every[1], every[2])
		if m.plays + m.clicks >= PLAYS then
			m.off = true
		end
		-- (and she stops where she is for a bit, to hear what comes of it)
		m.look, m.turned = rng:NextNumber(4, 7), true
		stage(m, "follow")
	end
end

ON.caught = function(m: One, w: Brain.Infected, dt: number)
	Brain.think(w, dt)
	if w.state == "attack" then
		m.hit = true
	elseif m.hit or m.t > m.secs or not w.prey then
		local p: any = nearest(w.pos)
		bolt(m, if p then p.pos else w.pos + w.face)
	end
end

ON.flee = function(m: One, w: Brain.Infected, _dt: number)
	if w.state ~= "stalk" then
		-- she's been knocked about on the way, and she's still going
		local p: any = nearest(w.pos)
		local to = spot(w, if p then p.pos else w.pos, 88, 128, true)
		if to then
			walk(m, to, w.k.run)
		end
	end
	if not w.target or m.t > m.secs then
		if m.shy >= SHIES then
			m.off = true
		end
		m.look = 0
		stage(m, "follow")
	end
end

-- There's something out there that even she doesn't want to hear from
ON.hide = function(m: One, w: Brain.Infected, _dt: number)
	stand(m)
	w.mood = "cower"
	if not Brain.dread or flat(Brain.dread :: Vector3, w.pos) > 105 then
		stage(m, "follow")
		later(m, 10, 20)
	end
end

local function hear(m: One)
	local s = Echo.now
	-- (she can't listen and talk)
	if not s or m.w.dead or m.w.called or m.stage == "say" or m.stage == "caught" then
		return
	end
	table.insert(m.heard, s)
	if #m.heard > Rules.KEEPS then
		table.remove(m.heard, 1)
	end
end

local function mind(w: Brain.Infected, dt: number)
	local m = Repeaters.all[w.id]
	if not m then
		return
	end
	m.t += dt
	w.repath += dt
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos, ear.house = w.pos + UP * 5, w.cell // 100
	end
	if w.hp < m.hp then
		m.hp = w.hp
		if m.stage ~= "flee" and m.stage ~= "caught" then
			local p: any, far: number = nearest(w.pos)
			if p and far < TOUCH then
				caught(m, p)
			else
				bolt(m, if p then p.pos else w.pos - w.face)
			end
			return
		end
	end
	if w.called then
		-- she's to go down to the water with the rest of them
		if not m.away then
			m.away = true
			hushed(m)
		end
		Brain.think(w, dt)
		return
	elseif m.away then
		m.away = false
		stage(m, "follow")
		later(m, 12, 24)
	end
	local dread = Brain.dread
	if dread and m.stage ~= "hide" and m.stage ~= "caught" and flat(dread, w.pos) < 85 then
		hushed(m)
		stage(m, "hide")
	end
	ON[m.stage](m, w, dt)
end

function Repeaters.raise(at: Vector3, face: Vector3?): One
	local w = Brain.spawn("repeater", LOOK, at, face, "wander")
	local m: One = {
		w = w, stage = "follow", t = 0, secs = 1e9, heard = {}, list = {}, n = 1, due = clock + rng:NextNumber(16, 30), last = -1, plays = 0, clicks = 0, seen = 0, shy = 0,
		hp = w.hp, alone = 0, look = 0, hit = false,
	}
	Repeaters.all[w.id] = m
	Noise.ears[w.id] = {
		pos = at + UP * 5, house = w.cell // 100, floor = 2 + math.min(0, Terms.ears()),
		hear = function()
			hear(m)
		end,
	}
	Recorder.note(nil, "repeater", string.format("out, at %.0f,%.0f", at.X, at.Z))
	return m
end

-- Now, never mind when she was going to (Command)
function Repeaters.ask(m: One)
	m.asked, m.due = true, 0
end

-- Somewhere nobody'd see her come from
local function put(): boolean
	local list = Brain.players()
	if #list == 0 then
		return false
	end
	local p = list[rng:NextInteger(1, #list)]
	if not p.alive then
		return false
	end
	for _ = 1, 16 do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(92, 135)
		local at = Vector3.new(p.pos.X + math.cos(a) * r, 0, p.pos.Z + math.sin(a) * r)
		if open(at) then
			at = Vector3.new(at.X, Land.height(at.X, at.Z), at.Z)
			if not shows(at) then
				Repeaters.raise(at, unit(p.pos - at, Vector3.zAxis))
				if Director.echoed == 0 then
					Director.echoed = Director.night() -- (it's on the radio in the morning)
				end
				return true
			end
		end
	end
	return false
end

function Repeaters.step(dt: number)
	clock += dt
	local over = People.dark <= DARK or Director.calm or Brain.swell
	-- with nobody left to listen to she goes. You've enough to do, coming round out there with nothing in your hands, without
	-- her telling everybody
	local gone = #People.list > 0
	for _, p in People.list do
		gone = gone and not p.alive
	end
	local count = 0
	for id, m in Repeaters.all do
		local w = m.w
		if Brain.all[id] ~= w or w.dead then
			Repeaters.all[id] = nil
			continue
		end
		count += 1
		if gone then
			hushed(m)
			m.off = true
		end
		if (over or m.off) and not w.called then
			-- (nobody ever sees where she goes)
			local _, far = nearest(w.pos)
			m.alone = if shows(w.pos) then 0 else m.alone + dt
			if m.stage ~= "caught" and ((m.alone > 4 and far > 45) or far > 170) then
				hushed(m)
				Brain.remove(w)
				Repeaters.all[id] = nil
			end
		end
	end
	if over then
		return
	end
	local n = Director.night()
	if night.n ~= n then
		-- the third night, always. After that it's about every other one
		night.n = n
		night.left = if n < Repeaters.FIRST or n % 7 == 0 then 0 elseif n == Repeaters.FIRST or rng:NextNumber() < 0.55 * Terms.k("many") then 1 else 0
		Repeaters.due = clock + rng:NextNumber(40, 200)
	end
	if gone then
		Repeaters.due = math.max(Repeaters.due, clock + 150) -- (and if she's still to come, not till you've got yourself indoors)
	end
	if night.left > 0 and count == 0 and clock > Repeaters.due and not Director.busy() and not Director.belled then
		Repeaters.due = clock + 6
		if put() then
			night.left -= 1
		end
	end
end

-- What was in her throat. With a tin and a bit of wire, there's somebody else could do with it
local function ended(id: number, where: string, _by: Player?, how: string?)
	local m = Repeaters.all[id]
	if not m then
		return
	end
	Repeaters.all[id] = nil
	local w = m.w
	if m.stage == "say" then
		Net.Tell:FireAllClients("hushed", id)
	end
	if how ~= "quiet" and where ~= "sea" and #m.heard > 0 then
		-- (it all comes out of her at once. If you'd got hold of her first, it wouldn't have)
		local all = {}
		for i = math.max(1, #m.heard - 4), #m.heard do
			table.insert(all, { t = 0.15 + rng:NextNumber(0, 0.7), said = m.heard[i] })
		end
		Repeaters.tell(id, all, "last")
		Noise.emit(w.pos + UP * 3, 80, 0.1, nil, "copy")
	end
	if where ~= "sea" then
		local at = w.pos + unit(w.face, Vector3.zAxis):Cross(UP) * 1.5
		Home.lay("reed", Vector3.new(at.X, Footing.height(at), at.Z), 1)
	end
end

function Repeaters.start()
	Brain.minds.repeater = mind;
	(Brain.killed :: BindableEvent).Event:Connect(ended)
end

return Repeaters
