--!strict
-- The search party. They went in on the Tuesday, with torches, to look for the others, and they're still looking. From
-- across a valley it's a light going about between the trees, the way a friend's would be. Put yours out and it puts its
-- own out too; put it on again, and there it is.
--
-- It only sees what's in its own light. Once you've been in that, or it's been in yours, it puts the light out: and then
-- it's as blind as you are, and it runs at where you were. So don't be there. If it gets there and there's nobody, it
-- puts the light on again to see why.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- stage: what it's doing, for how long (t, of secs). mark: where it last knew you were. who: whose light it's answering;
-- flicks: what it's still to do about that light, and when; owns: what it last saw it doing. hp: what it had left last time
-- it looked; broke: it's lost the torch. still_: how long whoever it's answering has been in the dark. turn: how far round
-- it's looked. alone: seconds since anybody could have seen it; quiet: when it'll next take any notice of a light
export type One = {
	w: Brain.Infected, stage: string, t: number, secs: number, mark: Vector3?, who: Player?, flicks: { { at: number, on: boolean } }, owns: boolean,
	hp: number, broke: boolean, still_: number, turn: number, from: number, alone: number, quiet: number, runs: number, away: boolean?,
}

local Searchers = { all = {} :: { [number]: One }, due = 1e9 }

local LOOK = "searcher_jacket"
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local BEAM, HALF = 50, math.rad(27) -- how far its light's any good to it, and how wide that is either side
local FAR = 150 -- how far off it'll see somebody else's
local TOUCH = 4.4 -- it doesn't need to see you if it's run into you
local LATE = 0.62 -- how long after yours its light goes
local DARK = 0.5 -- how dark it has to be before any of them are out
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

local function eyeOf(w: Brain.Infected): Vector3
	return w.pos + UP * 5.3
end

-- the light: on, or not
local function light(m: One, on: boolean)
	on = on and not m.broke
	m.w.dark = not on -- (it goes along with where it is and which way it's facing: Brain)
end

local function stage(m: One, what: string, secs: number?)
	m.stage, m.t, m.secs = what, 0, secs or 1e9
end

-- Stood where it is, looking that way
local function stand(m: One, at: Vector3?, mood: string?)
	local w = m.w
	if w.state ~= "curious" then
		Brain.become(w, "curious", mood or "idle")
	end
	w.mood, w.t, w.burst = mood or "idle", 0, 1e9
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
	w.look_ = at or w.look_
end

-- Whoever's nearest, out of those it could know about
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

local function of(who: Player?): any?
	for _, p in Brain.players() do
		if p.player == who and p.alive then
			return p
		end
	end
	return nil
end

-- Is there anybody in its light? It has to be on, and there has to be nothing between them
local function lit(m: One): (any?, number)
	local w = m.w
	if w.dark then
		return nil, 1e9
	end
	local eye = eyeOf(w)
	local way = unit(if w.look_ then w.look_ - w.pos else w.face, w.face)
	local best, far = nil, 1e9
	for _, p in Brain.players() do
		if p.alive and p.visible > 0.01 then
			local d = p.eye - eye
			local out = (d * FLAT).Magnitude
			-- (it goes by what the light falls on: somebody lying down in the grass is a good deal less of it)
			if out < BEAM * (if p.crouch then 0.62 else 1) and out < far and (out < 5 or unit(d, way):Dot(way) > math.cos(HALF)) and Brain.clear(eye, p.eye) then
				best, far = p, out
			end
		end
	end
	return best, far
end

-- and is it in theirs?
local function shone(w: Brain.Infected): any?
	for _, p in Brain.players() do
		if p.alive and p.light then
			local d = w.pos + UP * 4 - p.eye
			if d.Magnitude < 58 and d.Unit:Dot(p.gaze) > 0.955 and Brain.clear(p.eye, eyeOf(w)) then
				return p
			end
		end
	end
	return nil
end

-- Somewhere outdoors anybody could walk to
local function open(p: Vector3): boolean
	if Land.outside(p.X, p.Z) > 0 or Nav.close(p.X, p.Z, 1.6) or Nav.cell(p) ~= 0 then
		return false
	end
	local y = Land.height(p.X, p.Z)
	return y < 40 and Footing.deep(p, y) < 0.6 and Land.near(Land.creek, p.X, p.Z) > 7
end

local function about(at: Vector3, least: number, most: number): Vector3?
	for _ = 1, 16 do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(least, most)
		local p = Vector3.new(at.X + math.cos(a) * r, 0, at.Z + math.sin(a) * r)
		if open(p) then
			return Vector3.new(p.X, Land.height(p.X, p.Z), p.Z)
		end
	end
	return nil
end

-- Off somewhere else, with the light going in front of it. It isn't after anybody, that it knows of; but it's never so far
-- from them that they couldn't see it going by
local function stroll(m: One)
	local w = m.w
	light(m, true)
	Brain.become(w, "wander", "idle")
	w.look_, w.prey, w.sure, w.seen, w.interest = nil, nil, 0, 99, 0
	stage(m, "walk", rng:NextNumber(9, 20))
	local p, far = nearest(w.pos)
	local to = if p then (if far > 95 then about(p.pos, 45, 80) else about(w.pos:Lerp(p.pos, 0.3), 26, 60)) else about(w.pos, 25, 60)
	if to then
		Brain.go(w, to)
	end
end

local function lost(m: One)
	m.mark, m.who, m.runs = nil, nil, 0
	table.clear(m.flicks)
	m.quiet = clock + rng:NextNumber(14, 26)
	stroll(m)
end

-- It's after you now, and it doesn't care who knows
local function hunt(m: One, p: any?, seen: boolean)
	local w = m.w
	light(m, true)
	stage(m, "hunt")
	w.look_ = nil
	if p then
		w.prey, w.sure, w.seen, w.woke = p.player, 1, 0, { who = p.player, what = if seen then "seen" else "search", level = 0, far = flat(p.pos, w.pos), last = clock }
	end
	if w.state ~= "stagger" and w.state ~= "down" and w.state ~= "rise" then
		Brain.become(w, "hunt", "hunt")
		if p then
			Brain.go(w, p.pos)
		end
	end
	Net.Tell:FireAllClients("voice", w.id, "Alert")
end

-- Out goes the light
local function snuff(m: One, at: Vector3)
	m.mark = at
	m.runs += 1
	table.clear(m.flicks)
	light(m, false)
	stand(m, at + UP * 5, "curious")
	stage(m, "dark", rng:NextNumber(0.55, 1.15))
	Recorder.note(nil, "searcher", string.format("put its light out, %.0f from them", flat(at, m.w.pos)))
end

local ON: { [string]: (One, Brain.Infected, number) -> () } = {}

-- Anything that would stop it going about its business
local function notices(m: One): boolean
	local w = m.w
	local p, far = lit(m)
	if p then
		if far < 9 then
			hunt(m, p, true)
		else
			-- it's got you. It only stands there, with the light on you
			m.who, m.mark = p.player, p.pos
			stand(m, p.eye)
			stage(m, "found", rng:NextNumber(1.2, 2))
		end
		return true
	end
	p = shone(w)
	if p then
		m.who, m.mark = p.player, p.pos
		stand(m, p.eye)
		stage(m, "found", rng:NextNumber(0.8, 1.4))
		return true
	end
	return false
end

-- Somebody else with a light?
local function hails(m: One): boolean
	if clock < m.quiet or m.broke then
		return false
	end
	local eye = eyeOf(m.w)
	for _, p in Brain.players() do
		if p.alive and p.light then
			local far = flat(p.pos, m.w.pos)
			if far > 30 and far < FAR and Brain.clear(eye, p.eye) then
				m.who, m.owns, m.still_, m.mark = p.player, true, 0, p.pos
				table.clear(m.flicks)
				stand(m, p.eye)
				stage(m, "answer", rng:NextNumber(5, 9))
				return true
			end
		end
	end
	return false
end

-- Whatever that light does, so does this one, a moment after. It's all it's got to go on; and it's all you have, too
local function copy(m: One, dt: number)
	local p = of(m.who)
	if p and p.light ~= m.owns then
		m.owns = p.light
		m.secs = math.min(math.max(m.secs, m.t + 4), 15) -- (it'll play for a bit. Not all night)
		table.insert(m.flicks, { at = clock + LATE, on = p.light })
	end
	while m.flicks[1] and clock >= m.flicks[1].at do
		light(m, (table.remove(m.flicks, 1) :: any).on)
	end
	m.still_ = if p and p.light then 0 else m.still_ + dt
	if m.still_ > 3.2 and m.w.dark then
		light(m, true) -- are you there?
		m.owns = false
	end
end

ON.walk = function(m, w, _dt)
	if notices(m) or hails(m) then
		return
	end
	if w.state ~= "wander" then
		Brain.become(w, "wander", "idle")
	end
	if not w.target or m.t > m.secs then
		if rng:NextNumber() < 0.6 then
			m.turn, m.from = 0, math.atan2(w.face.X, w.face.Z)
			stand(m)
			stage(m, "sweep", rng:NextNumber(3, 6))
		else
			stroll(m)
		end
	end
end

-- A look round, one side and then the other
ON.sweep = function(m, w, _dt)
	if notices(m) or hails(m) then
		return
	end
	local a = m.from + 1.25 * math.sin(m.t * 1.05)
	stand(m, w.pos + Vector3.new(math.sin(a), 0, math.cos(a)) * 20 + UP * 5)
	if m.t > m.secs then
		stroll(m)
	end
end

ON.answer = function(m, w, dt)
	local p = of(m.who)
	copy(m, dt)
	if not p then
		lost(m)
		return
	elseif p.light or m.still_ < 1 then
		m.mark = p.pos
	end
	local far = flat(p.pos, w.pos)
	if shone(w) or (not w.dark and far < 26) then
		m.mark = p.pos
		stand(m, p.eye)
		stage(m, "found", rng:NextNumber(0.4, 0.8))
		return
	end
	stand(m, (m.mark :: Vector3) + UP * 5)
	if m.t > m.secs and (#m.flicks == 0 or m.t > 16) then
		-- and over it comes, the way anybody would
		light(m, true)
		Brain.become(w, "wander", "idle")
		w.look_ = nil
		stage(m, "come", 24)
		Brain.go(w, m.mark :: Vector3)
	end
end

ON.come = function(m, w, dt)
	copy(m, dt)
	if notices(m) then
		return
	end
	local p = of(m.who)
	if p and (p.light or m.still_ < 1) and w.repath > 1.2 then
		m.mark = p.pos
		Brain.go(w, p.pos)
	end
	if not p or m.t > m.secs or not w.target or flat(m.mark :: Vector3, w.pos) < 8 then
		m.turn, m.from = 0, math.atan2(w.face.X, w.face.Z)
		stand(m)
		stage(m, "round")
	end
end

-- The light's on you, and it isn't moving
ON.found = function(m, w, _dt)
	local p = of(m.who)
	if not p then
		lost(m)
		return
	end
	local eye = eyeOf(w)
	if Brain.clear(eye, p.eye) and flat(p.pos, w.pos) < BEAM + 12 then
		m.mark = p.pos
		stand(m, p.eye)
		if flat(p.pos, w.pos) < 9 then
			hunt(m, p, true)
			return
		end
	end
	if m.t > m.secs then
		snuff(m, m.mark :: Vector3)
	end
end

-- It's out. It lets you have a moment to think about that
ON.dark = function(m, w, _dt)
	stand(m, (m.mark :: Vector3) + UP * 5, "curious")
	if m.t > m.secs then
		Brain.become(w, "hunt", "hunt")
		w.prey, w.look_, w.tries = nil, nil, 0
		stage(m, "dash", 1.5 + flat(m.mark :: Vector3, w.pos) / 9)
		Brain.go(w, m.mark :: Vector3)
	end
end

-- To where you were, as fast as it'll go. It can't see where it's going; but it can hear, and it'd know if it ran into you
ON.dash = function(m, w, _dt)
	local mark = m.mark :: Vector3
	local p, far = nearest(w.pos)
	if p and far < TOUCH and math.abs(p.pos.Y - w.pos.Y) < 5 and Brain.clear(w.pos + UP * 3, p.pos + UP * 3) then
		hunt(m, p, false)
		return
	elseif w.state ~= "hunt" and w.state ~= "bash" and w.state ~= "climb" and w.state ~= "stagger" and w.state ~= "down" and w.state ~= "rise" then
		Brain.become(w, "hunt", "hunt")
	end
	if w.state == "bash" then
		m.secs = math.max(m.secs, m.t + 1.5)
	elseif w.state == "hunt" and w.repath > 0.7 and flat(mark, w.pos) > 2.5 then
		Brain.go(w, mark)
	end
	if flat(mark, w.pos) < 2.6 or m.t > m.secs then
		stand(m)
		stage(m, "grope", rng:NextNumber(0.8, 1.7))
	end
end

-- You're not here
ON.grope = function(m, w, _dt)
	stand(m, nil, "curious")
	local p, far = nearest(w.pos)
	if p and far < TOUCH - 0.8 and math.abs(p.pos.Y - w.pos.Y) < 5 then
		hunt(m, p, false)
	elseif m.t > m.secs then
		if m.broke then
			-- it'll have to go by ear
			stand(m, nil, "curious")
			stage(m, "listen")
			return
		end
		light(m, true)
		-- (whichever way it's facing, that's the last way it looks)
		m.turn, m.from = 0, math.atan2(w.face.X, w.face.Z) + math.pi * 0.6
		stage(m, "round")
	end
end

-- All the way round, with the light on
ON.round = function(m, w, dt)
	local p, far = lit(m)
	if p then
		if far < 20 or m.runs >= 3 then
			hunt(m, p, true)
		else
			m.who, m.mark = p.player, p.pos
			stand(m, p.eye)
			stage(m, "found", rng:NextNumber(0.35, 0.8))
		end
		return
	end
	m.turn += dt * 1.9
	local a = m.from + m.turn
	stand(m, w.pos + Vector3.new(math.sin(a), 0, math.cos(a)) * 20 + UP * 5)
	if m.turn > 2 * math.pi then
		lost(m)
	end
end

ON.hunt = function(m, w, dt)
	Brain.think(w, dt)
	if w.prey and w.woke and w.woke.what == "search" and w.seen > 0 then
		w.woke.last = clock
	end
	if w.state == "wander" or (w.state == "curious" and w.t > 2.5) then
		-- it's lost you. It'll have another look before it gives you up
		m.turn, m.from = 0, math.atan2(w.face.X, w.face.Z)
		stand(m)
		stage(m, if m.broke then "listen" else "round")
	end
end

-- No light any more, and no eyes worth the name without it
ON.listen = function(m, w, _dt)
	stand(m, nil, "curious")
	local p, far = nearest(w.pos)
	if p and far < TOUCH then
		hunt(m, p, false)
	end
end

-- There's something out there that even they won't show a light to
ON.hide = function(m, w, _dt)
	stand(m, nil, "cower")
	if not Brain.dread or flat(Brain.dread :: Vector3, w.pos) > 105 then
		lost(m)
	end
end

local LOUD: { [string]: number } = { glass = 1.3, gun = 1.4, voice = 1.2, breath = 0.8, goat = 0 }

local function hear(m: One, what: string, from: Vector3, strength: number, who: Player?)
	local w, s = m.w, m.stage
	if w.dead or w.called or w.state == "down" or w.state == "rise" or w.state == "attack" or s == "hide" then
		return
	elseif s == "hunt" then
		Brain.hear(w, what, from, strength, who)
		return
	elseif not who then
		return
	end
	local pull = strength * (LOUD[what] or 1)
	local d = flat(from, w.pos)
	local miss = d * math.clamp(0.24 - pull * 0.014, 0, 0.24)
	local at = from + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * miss
	if s == "dark" or s == "dash" or s == "grope" or s == "listen" then
		-- in the dark it's all ears. Run, and it only has to follow you
		if pull > (if s == "listen" then 1.5 else 3) then
			m.mark, m.who = at, who
			if s == "grope" or s == "listen" then
				stage(m, "dark", 0.15)
			end
		end
	elseif (s == "walk" or s == "sweep" or s == "round") and pull > 5 and pull > w.interest then
		-- it comes over to see. Light and all
		w.interest = math.min(pull, 30)
		m.who, m.mark, m.owns, m.still_ = who, at, false, 0
		if pull > 24 and d < 60 then
			snuff(m, at)
			return
		end
		light(m, true)
		Brain.become(w, "wander", "idle")
		w.look_ = nil
		stage(m, "come", 24)
		Brain.go(w, at)
	end
end

-- The arm with the torch on the end of it. Enough of a knock, and that's the last of its light
local function blow(w: Brain.Infected, where: string, damage: number, impact: number, by: Player?): (number, number, string?)
	local m = Searchers.all[w.id]
	if m and not m.broke and where == "armL" and damage > 9 then
		m.broke = true
		w.dark = true
		w.k = table.clone(w.k)
		w.k.sight = 5
		Net.Tell:FireAllClients("torch", w.id)
		Recorder.note(by, "searcher", "broke its torch")
	end
	if where == "legL" or where == "legR" then
		w.limp = math.min(1, w.limp + damage / w.k.hp * 1.4)
		impact *= 1.5
	end
	return damage, impact, nil
end

local function mind(w: Brain.Infected, dt: number)
	local m = Searchers.all[w.id]
	if not m then
		return
	end
	m.t += dt
	w.repath += dt
	w.interest = math.max(0, w.interest - dt * 1.4)
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos, ear.house = w.pos + UP * 5, w.cell // 100
	end
	if w.hp < m.hp then
		-- somebody's hit it
		m.hp = w.hp
		if m.stage ~= "hunt" then
			hunt(m, of(w.prey), false)
			return
		end
	end
	if w.called then
		-- even that one's put you out of its mind. It takes its light down to the water with the rest of them
		m.away = true
		light(m, true)
		Brain.think(w, dt)
		return
	elseif m.away then
		m.away = false
		if m.stage ~= "hunt" then
			lost(m)
		end
	end
	local dread = Brain.dread
	if dread and m.stage ~= "hide" and m.stage ~= "hunt" and flat(dread, w.pos) < 85 then
		light(m, false)
		stage(m, "hide")
	end
	ON[m.stage](m, w, dt)
end

function Searchers.raise(at: Vector3, face: Vector3?): One
	local w = Brain.spawn("searcher", LOOK, at, face, "wander")
	local m: One = {
		w = w, stage = "walk", t = 0, secs = 0, mark = nil, who = nil, flicks = {}, owns = false, hp = w.hp, broke = false, still_ = 0, turn = 0, from = 0, alone = 0, quiet = 0, runs = 0,
	}
	Searchers.all[w.id] = m
	Noise.ears[w.id] = {
		pos = at + UP * 5, house = w.cell // 100, floor = 3,
		hear = function(what, from, strength, who)
			hear(m, what, from, strength, who)
		end,
	}
	stroll(m)
	Recorder.note(nil, "searcher", string.format("out, at %.0f,%.0f", at.X, at.Z))
	return m
end

-- After somebody, from the off (Command)
function Searchers.rouse(m: One, p: any)
	m.who, m.mark = p.player, p.pos
	stand(m, p.eye)
	stage(m, "found", 1)
end


-- Somewhere nobody'd see it come from
local function put(): boolean
	local list = Brain.players()
	if #list == 0 then
		return false
	end
	local p = list[rng:NextInteger(1, #list)]
	local at = if p.alive then about(p.pos, 105, 150) else nil
	if not at then
		return false
	end
	for _, q in list do
		if q.alive and flat(q.pos, at) < 80 then
			return false
		end
	end
	Searchers.raise(at, unit(p.pos - at, Vector3.zAxis))
	return true
end

function Searchers.step(dt: number)
	clock += dt
	local dark = People.dark > DARK
	local count = 0
	for id, m in Searchers.all do
		local w = m.w
		if Brain.all[id] ~= w or w.dead then
			Searchers.all[id] = nil
			continue
		end
		count += 1
		if not dark then
			-- it's getting light. Nobody ever sees where they go
			local seen = false
			local _, far = nearest(w.pos)
			for _, p in Brain.players() do
				if p.alive and flat(p.pos, w.pos) < 170 and Brain.clear(p.eye, eyeOf(w)) then
					seen = true
				end
			end
			m.alone = if seen then 0 else m.alone + dt
			if m.stage ~= "hunt" and ((m.alone > 4 and far > 45) or far > 170) then
				Brain.remove(w)
				Searchers.all[id] = nil
			end
		end
	end
	if not dark or Director.calm or Brain.swell then
		return
	end
	local n = Director.night()
	if night.n ~= n then
		-- not the first night: they've enough to be going on with. The second, there's always one
		night.n = n
		night.left = if n < 2 then 0 elseif n == 2 then 1 elseif rng:NextNumber() < 0.7 then (if n > 4 and rng:NextNumber() < 0.4 then 2 else 1) else 0
		Searchers.due = clock + rng:NextNumber(25, 170)
	end
	if night.left > 0 and count == 0 and clock > Searchers.due and not Director.busy() then
		Searchers.due = clock + 6
		if put() then
			night.left -= 1
			Searchers.due = clock + rng:NextNumber(60, 160)
		end
	end
end

function Searchers.start()
	Brain.minds.searcher = mind
	Brain.blows.searcher = blow
end

return Searchers
