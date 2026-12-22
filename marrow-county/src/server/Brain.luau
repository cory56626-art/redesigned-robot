--!strict
-- What the infected want. Each is a light thing: where it is, what it heard, what it's sure of. Players' devices build
-- the bodies and work out the steps. Nothing here cheats: they only know what reached their ears and eyes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Hash = require(Shared.Hash)
local Traits = require(Shared.Traits)
local Noise = require(script.Parent.Noise)
local Footing = require(script.Parent.Footing)
local Openings = require(script.Parent.Openings)

export type Kind = {
	hp: number, walk: number, run: number, sight: number, hearing: number, wake: number, memory: number, poise: number,
	damage: number, reach: number, wind: number, rest: number, bash: number, bashEvery: number, radius: number, blade: number, turn: number,
}

local KINDS: { [string]: Kind } = {
	-- quick, wild, short attention
	fresh = { hp = 72, walk = 4.4, run = 14.5, sight = 74, hearing = 5, wake = 9, memory = 5, poise = 42, damage = 13, reach = 4.3, wind = 0.45, rest = 0.7, bash = 13, bashEvery = 0.85, radius = 0.9, blade = 1, turn = 7 },
	-- half set: slow, deaf to nothing, doesn't forget
	resident = { hp = 135, walk = 2.9, run = 5.6, sight = 34, hearing = 0, wake = 6, memory = 22, poise = 78, damage = 22, reach = 4.7, wind = 0.62, rest = 1.1, bash = 24, bashEvery = 1.35, radius = 1, blade = 0.6, turn = 3 },
	doorman = { hp = 900, walk = 2.3, run = 4.1, sight = 30, hearing = 2, wake = 0, memory = 40, poise = 420, damage = 46, reach = 6.2, wind = 0.95, rest = 1.7, bash = 150, bashEvery = 1.9, radius = 1.9, blade = 0.3, turn = 1.5 },
}

export type Infected = {
	id: number, kind: string, look: string, seed: number, k: Kind,
	pos: Vector3, vel: Vector3, face: Vector3, mood: string, state: string, t: number,
	hp: number, shock: number, dead: boolean, cell: number, limp: number,
	legs: { Nav.Leg }, leg: number, repath: number, target: Vector3?, interest: number,
	prey: Player?, seen: number, sure: number, think: number, burst: number, cool: number, strikeAt: number, struck: boolean, stuck: number, stuckAt: Vector3,
	way: Openings.State?, bashAt: number, knocks: number, home: Vector3, drift: Vector3?, leave: boolean, siege: boolean, look_: Vector3?, slide: Vector3, voiced: number, carrying: any?, held: string?, lit: boolean, passing: boolean, passed: number, faults: number, real: Vector3,
	post: number?, came: number, -- the Doorman: the house he's come to, and when he got in
	thrown: number, -- seconds since it was shoved, while it could still be thrown against something; -1 otherwise
	wait: number, -- somebody else is at its prey: it circles until then
}

local Brain = { all = {} :: { [number]: Infected }, count = 0, KINDS = KINDS, killed = Instance.new("BindableEvent"), aggression = 1, patience = 1, harm = 1 }

-- set by the main script: who can be seen and where, how visible they are, and what to do when they're hit
Brain.players = function(): { { player: Player, pos: Vector3, eye: Vector3, visible: number, cell: number, alive: boolean, vel: Vector3 } }
	return {}
end
Brain.hurt = function(_player: Player, _by: Infected, _damage: number, _from: Vector3) end
Brain.fault = function(_what: string) end

local FLAT = Vector3.new(1, 0, 1)
local MASS: { [string]: number } = { fresh = 1, resident = 1.5, doorman = 5 }
local SHOVE = 21 -- studs a second: two hands in the chest of a body of mass 1
local turns: { [Player]: number } = {} -- when each player may next be gone for
local nextId = 0
local clock = 0
local rng = Random.new()

-- Only one of them goes for you at a time, and there's always a moment between one blow and the next. Three of them all
-- landing at once isn't a fight, it's an execution.
local function turn(w: Infected, who: Player): boolean
	if w.kind ~= "doorman" and clock < (turns[who] or 0) then
		return false
	end
	turns[who] = clock + w.k.wind + Brain.patience
	return true
end

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Include
sight.IgnoreWater = true
function Brain.setSight(list: { Instance })
	sight.FilterDescendantsInstances = list
end

local function clear(from: Vector3, to: Vector3): boolean
	local d = to - from
	local hit = workspace:Raycast(from, d, sight)
	local tries = 0
	while hit and (hit.Instance.Name == "Glass" or hit.Instance.Name == "Crunch") and tries < 3 do
		tries += 1
		local at = hit.Position + d.Unit * 0.15
		hit = workspace:Raycast(at, to - at, sight)
	end
	return hit == nil
end
Brain.clear = clear

local function unit(v: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.zAxis
end

local function become(w: Infected, state: string, mood: string?)
	if w.state ~= state then
		w.state, w.t = state, 0
	end
	if mood then
		w.mood = mood
	end
end

-- stopped halfway through a doorway, wherever it has got to is where it is
local function settle(w: Infected)
	if w.passing then
		w.passing = false
		w.cell = Nav.near(w.pos)
	end
end

local function go(w: Infected, to: Vector3)
	settle(w)
	w.target = to
	-- the Doorman only knows one way into a house
	local polite = if w.kind == "doorman" and w.knocks < 3 and w.cell == 0 and Nav.cell(to) ~= 0 then Nav.front(w.pos, to) else nil
	w.legs = polite or Nav.path(w.pos, to, if w.kind == "fresh" then 1.3 else 0.8, if w.kind == "doorman" then "doors" else nil)
	w.leg = 1
	w.repath = 0
end
Brain.go = go

function Brain.spawn(kind: string, look: string, at: Vector3, face: Vector3?, state: string?, held: string?, lit: boolean?): Infected
	nextId += 1
	local id = nextId
	local k = KINDS[kind]
	local cell = Nav.cell(at)
	local pos = Vector3.new(at.X, Footing.height(at), at.Z)
	local w: Infected = {
		id = id, kind = kind, look = look, seed = rng:NextInteger(1, 60000), k = k, pos = pos, vel = Vector3.zero, face = unit(face or Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))),
		mood = "idle", state = state or "wander", t = 0, hp = k.hp, shock = 0, dead = false, cell = cell, limp = 0, legs = {}, leg = 1, repath = 0, target = nil, interest = 0,
		prey = nil, seen = 99, sure = 0, think = rng:NextNumber(0, 0.2), burst = 0, cool = 0, strikeAt = 0, struck = false, stuck = 0, stuckAt = pos, way = nil, bashAt = 0, knocks = 0, home = pos, drift = nil, leave = false, siege = false, look_ = nil,
		slide = Vector3.zero, voiced = 0, carrying = nil, held = held, lit = lit or false, passing = false, passed = 0, faults = 0, real = Vector3.zero, post = nil, came = 0, thrown = -1, wait = 0,
	}
	Brain.all[id] = w
	Brain.count += 1
	Noise.ears[id] = {
		pos = pos + Vector3.new(0, 5, 0), house = cell // 100, floor = k.hearing,
		hear = function(what, from, strength, who)
			Brain.hear(w, what, from, strength, who)
		end,
	}
	Net.Tell:FireAllClients("spawn", id, kind, look, w.seed, pos, w.face, w.state, held, w.lit)
	return w
end

function Brain.describe(to: Player)
	for _, w in Brain.all do
		Net.Tell:FireClient(to, "spawn", w.id, w.kind, w.look, w.seed, w.pos, w.face, if w.dead then "dead" else w.state, if w.dead then nil else w.held, w.lit and not w.dead)
	end
end

function Brain.remove(w: Infected)
	if Brain.all[w.id] then
		Brain.all[w.id] = nil
		Brain.count -= 1
		Noise.ears[w.id] = nil
		Net.Tell:FireAllClients("gone", w.id)
	end
end

-- Somewhere else entirely, with nothing on its mind. Only for when nobody could have seen it get there
function Brain.place(w: Infected, at: Vector3)
	w.pos = Vector3.new(at.X, Footing.height(at), at.Z)
	w.cell, w.passing = Nav.cell(at), false
	w.vel, w.slide, w.real = Vector3.zero, Vector3.zero, Vector3.zero
	w.prey, w.sure, w.interest, w.look_ = nil, 0, 0, nil
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
	w.home, w.stuckAt, w.stuck = w.pos, w.pos, 0
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos, ear.house = w.pos + Vector3.new(0, 5, 0), w.cell // 100
	end
	Brain.become(w, "wander", "idle")
end

local LOUD: { [string]: number } = { hammer = 1, bash = 0.25, glass = 1, door = 0.8, step = 1, swing = 0.8, breath = 1.1, cough = 1.2, gasp = 1.2, voice = 1.2, knot = 1.3, hit = 0.9, pry = 1, gun = 1.6, radio = 1, bell = 1 }

function Brain.hear(w: Infected, what: string, from: Vector3, strength: number, who: Player?)
	if w.dead or w.state == "down" then
		return
	end
	-- he's come to one house, and there's nothing for him anywhere else
	if w.post and (from - w.pos).Magnitude > 10 and (w.leave or Nav.cell(from) // 100 ~= w.post) then
		return
	end
	local pull = strength * (LOUD[what] or 1)
	if w.state == "still" then
		if pull < w.k.wake then
			return
		end
		become(w, "wander", "idle")
	end
	-- their own noise barely matters to them; it's how they gather, a few at a time
	if not who and what == "bash" and w.state == "hunt" then
		return
	end
	if pull <= w.interest then
		return
	end
	w.interest = math.min(pull, 40)
	-- a faint sound gives a rough idea; a loud one gives you away exactly
	local d = (from - w.pos).Magnitude
	local miss = d * math.clamp(0.3 - pull * 0.016, 0, 0.3)
	local at = from + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * miss
	w.look_ = at
	if w.state == "attack" or w.state == "climb" or w.state == "stagger" or w.state == "knock" then
		return
	elseif w.state == "rise" then
		-- it has to get to its feet before it can come, but it knows where you are when it does
		if who and pull > 13 then
			w.prey, w.sure, w.seen = who, math.max(w.sure, 0.75), 0
		end
		return
	end
	if w.state == "hunt" and w.prey and w.seen < 1 then
		return
	end
	if who and pull > (if w.kind == "resident" then 13 else 18) then
		w.prey, w.sure, w.seen = who, math.max(w.sure, 0.75), 0
		become(w, "hunt", "hunt")
		go(w, at)
	elseif w.state ~= "hunt" and w.state ~= "bash" then
		-- head comes round first; the body follows
		become(w, "curious", "curious")
		w.t = 0
		w.burst = rng:NextNumber(0.35, 1.3)
		go(w, at)
	elseif w.state == "hunt" then
		go(w, at)
	end
end

-- Has it noticed anyone by eye?
local function look(w: Infected, dt: number)
	local best, score = nil, 0
	local eye = w.pos + Vector3.new(0, 5.2, 0)
	for _, p in Brain.players() do
		if p.alive then
			local d = p.eye - eye
			local far = d.Magnitude
			local reach = w.k.sight * p.visible
			if w.state == "hunt" then
				reach *= 1.35
			elseif w.state == "still" then
				reach *= 0.5
			end
			if w.post and (w.leave or p.cell // 100 ~= w.post) then
				reach = math.min(reach, 7.5) -- not past the porch; and not on his way out, unless you're in it
			end
			if far < reach then
				local ahead = unit(d):Dot(w.face)
				if ahead > (if w.state == "hunt" then -0.2 else 0.25) or far < 5 then
					local s = (1 - far / reach) * (0.6 + 0.4 * math.max(0, ahead))
					if s > score and clear(eye, p.eye) then
						best, score = p, s
					end
				end
			end
		end
	end
	w.seen += dt
	if best then
		w.sure = math.min(1, w.sure + dt * (0.7 + score * 7) * (if w.state == "hunt" then 3 else 1))
		w.look_ = best.eye
		if w.sure > 0.55 then
			w.prey, w.seen = best.player, 0
			if w.state ~= "hunt" and w.state ~= "attack" and w.state ~= "bash" and w.state ~= "climb" and w.state ~= "stagger" and w.state ~= "knock" then
				become(w, "hunt", "hunt")
				Net.Tell:FireAllClients("voice", w.id, "Alert")
			end
			if w.state == "hunt" then
				w.target = best.pos
			end
		elseif w.state == "wander" or w.state == "still" then
			become(w, "curious", "curious")
			w.burst = 1.5
			w.target, w.legs, w.leg = nil, {}, 1
		end
	else
		w.sure = math.max(0, w.sure - dt / w.k.memory)
	end
end

local function preyOf(w: Infected): any?
	for _, p in Brain.players() do
		if p.player == w.prey and p.alive then
			return p
		end
	end
	return nil
end

-- One thought: what now?
local function think(w: Infected, dt: number)
	look(w, dt)
	w.interest = math.max(0, w.interest - dt * 1.6)
	w.repath += dt
	local s = w.state
	if w.leave and w.post and s ~= "wander" and s ~= "attack" then
		-- he's done here. He'll knock you out of his way, but he won't turn round for you
		local p = preyOf(w)
		if not p or ((p.pos - w.pos) * FLAT).Magnitude > w.k.reach + 0.6 then
			w.prey, w.sure, w.target, w.legs, w.leg, w.way = nil, 0, nil, {}, 1, nil
			become(w, "wander", "idle")
			w.burst = 0
			s = "wander"
		end
	end
	if s == "still" then
		return
	elseif s == "wander" then
		w.mood = "idle"
		if w.siege then
			become(w, "hunt", "hunt")
			w.repath = 9
		elseif not w.target and w.t > w.burst then
			w.t = 0
			w.burst = rng:NextNumber(3, 11)
			-- somewhere near where it belongs; indoors it stays in its room
			if w.drift then
				local d = (w.drift - w.home) * FLAT
				if d.Magnitude > 6 then
					w.home += d.Unit * math.min(d.Magnitude, rng:NextNumber(8, 20))
				end
				if w.leave then
					w.burst = 0.3
				end
			end
			local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(3, if w.cell == 0 then 24 else 7)
			local to = w.home + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			if w.leave or Nav.cell(to) == w.cell then
				go(w, to)
			end
		end
	elseif s == "curious" then
		w.mood = "curious"
		if w.t > w.burst and not w.target then
			if w.siege then
				become(w, "hunt", "hunt")
				w.repath = 9
			elseif w.t > w.burst + rng:NextNumber(4, 7) then
				w.home = w.pos
				w.look_ = nil
				become(w, "wander", "idle")
				w.burst = 1
			end
		end
	elseif s == "hunt" then
		w.mood = "hunt"
		local p = preyOf(w)
		if p and w.seen < 0.6 then
			local d = ((p.pos - w.pos) * FLAT).Magnitude
			local same = p.cell == w.cell
			if d < w.k.reach and math.abs(p.pos.Y - w.pos.Y) < 5.4 and (same or clear(w.pos + Vector3.new(0, 4, 0), p.pos + Vector3.new(0, 1, 0))) then
				if w.cool <= 0 then
					if not turn(w, p.player) then
						-- edges round, looking for the other side of you
						local a = unit(w.pos - p.pos)
						local s1 = if w.seed % 2 == 0 then 1 else -1
						local c, k = math.cos(0.8), math.sin(0.8) * s1
						local to = p.pos + Vector3.new(a.X * c - a.Z * k, 0, a.X * k + a.Z * c) * (w.k.reach - 0.5)
						w.cool = rng:NextNumber(0.2, 0.45)
						w.wait = clock + 0.6
						settle(w)
						w.legs, w.leg, w.target = {}, 1, nil
						if Nav.cell(to) == w.cell then
							go(w, to)
						end
						return
					end
					become(w, "attack", "attack")
					w.strikeAt, w.struck = w.k.wind, false
					settle(w)
					w.legs, w.leg, w.target = {}, 1, nil
					Net.Tell:FireAllClients("wind", w.id, w.k.wind)
					return
				end
			elseif w.repath > (if same then 0.25 else 0.8) then
				go(w, p.pos)
			end
		elseif p and w.sure > 0.4 and w.kind ~= "fresh" and w.repath > 1.4 and p.cell == w.cell then
			go(w, p.pos)
		elseif w.siege then
			-- nobody in sight, but the house is what it came for: to the knot, and then from room to room
			local here = Nav.cell(w.home) // 100
			if not w.target and w.repath > 1.2 then
				local room = if w.cell // 100 == here then Nav.inside(here, rng:NextNumber(), rng:NextNumber()) else nil
				go(w, room or w.home)
			end
		elseif w.sure <= 0.02 or (not w.target and w.seen > w.k.memory * 0.35) then
			become(w, "curious", "curious")
			w.burst = rng:NextNumber(0.5, 1.5)
		end
	end
end

local function arrive(w: Infected)
	w.target = nil
	w.legs, w.leg = {}, 1
	if w.state == "curious" then
		w.t = 0
		w.burst = 0.4
	end
end

-- Walks along its legs
local function walk(w: Infected, dt: number, speed: number)
	local leg = w.legs[w.leg]
	local want = Vector3.zero
	if leg then
		local d = (leg.at - w.pos) * FLAT
		if leg.way and not w.passing then
			local s = Openings.by[(leg.way :: Nav.Way).id]
			if s and w.kind == "doorman" and w.knocks < 3 and w.cell == 0 then
				-- open or shut, he knocks
				become(w, "knock", "idle")
				w.way, w.bashAt, w.knocks = s, 1.6, 0
				return
			end
			if s and Openings.shut(s) then
				-- something's in the way
				if s.crowd >= 3 and rng:NextNumber() < 0.5 then
					(leg.way :: Nav.Way).cost += 30
					if w.target then
						go(w, w.target)
					end
					return
				end
				become(w, "bash", "bash")
				w.way, w.bashAt = s, w.k.bashEvery * rng:NextNumber(0.5, 1)
				Net.Tell:FireAllClients("windbash", w.id, w.bashAt)
				return
			end
			w.passing, w.passed = true, 0
			if (leg.way :: Nav.Way).kind == "window" then
				become(w, "climb")
			end
		end
		local near = if leg.way or w.legs[w.leg + 1] then 0.7 else 1.2
		if d.Magnitude < near then
			if leg.way then
				w.passing = false
				local way = leg.way :: Nav.Way
				w.cell = if w.cell == way.a then way.b else way.a
				if w.state == "climb" then
					become(w, if w.prey then "hunt" else "curious")
				end
			end
			w.leg += 1
			if w.leg > #w.legs then
				arrive(w)
			end
		else
			want = d.Unit * speed
			if w.passing then
				w.passed += dt
				if w.passed > 6 then -- wedged: let it through
					w.pos = Vector3.new(leg.at.X, w.pos.Y, leg.at.Z)
				end
			end
		end
	end
	local accel = if w.kind == "fresh" then 34 elseif w.kind == "resident" then 12 else 7
	local dv = want - w.vel
	local most = accel * dt
	w.vel += if dv.Magnitude > most then dv.Unit * most else dv
end

-- It's been thrown against something that doesn't give
local function slam(w: Infected)
	w.thrown = -1
	w.slide = Vector3.zero
	w.hp = math.max(1, w.hp - 6)
	local falls = rng:NextNumber() < (if w.kind == "fresh" then 0.6 else 0.4)
	if falls then
		w.shock, w.t = 0, 0
		become(w, "down")
		w.burst = rng:NextNumber(1.6, 2.8)
	else
		w.t = 0
		w.burst = math.max(w.burst, 0.8)
	end
	Net.Tell:FireAllClients("slammed", w.id, falls)
	-- the wall passes it on to anything touching the house
	Noise.emit(w.pos + Vector3.new(0, 3, 0), 58, 0.8, nil, "hit")
end

local function step(w: Infected, dt: number)
	local began = w.pos
	w.t += dt
	w.cool = math.max(0, w.cool - dt)
	w.shock = math.max(0, w.shock - dt * 22)
	local s = w.state
	local speed = 0
	local faceTo: Vector3? = nil
	if s == "wander" then
		speed = w.k.walk * (if w.leave then 1.15 else 0.62)
	elseif s == "curious" then
		speed = if w.t > w.burst then w.k.walk else 0
		if w.look_ and (speed == 0 or not w.target) then
			faceTo = unit(w.look_ - w.pos)
		end
	elseif s == "hunt" then
		speed = w.k.run * Brain.aggression
		if clock < w.wait then
			speed = w.k.walk * 0.7
		elseif w.kind == "fresh" then
			-- runs in bursts; stops dead; changes its mind
			w.burst -= dt
			if w.burst < -0.7 then
				w.burst = rng:NextNumber(1.1, 3.2)
			elseif w.burst < 0 then
				speed = if (w.target and (w.target - w.pos).Magnitude < 9) then w.k.run else 0.4
			end
		end
		local p = preyOf(w)
		if p and w.seen < 1 and ((p.pos - w.pos) * FLAT).Magnitude < 9 then
			faceTo = unit(p.pos - w.pos)
		end
	elseif s == "climb" then
		speed = if w.kind == "fresh" then 3 else 1.7
	elseif s == "attack" then
		local p = preyOf(w)
		if p then
			local d = (p.pos - w.pos) * FLAT
			if w.t < w.strikeAt then
				faceTo = unit(d)
				-- throws itself forward at the end of the wind-up
				if w.t > w.strikeAt - 0.16 and d.Magnitude > 2.4 then
					w.slide = d.Unit * (if w.kind == "fresh" then 13 else 7)
				end
			end
			if not w.struck and w.t >= w.strikeAt then
				w.struck = true
				if d.Magnitude < w.k.reach + 1 and math.abs(p.pos.Y - w.pos.Y) < 5.4 and w.face:Dot(unit(d)) > 0.2 and (p.cell == w.cell or clear(w.pos + Vector3.new(0, 4, 0), p.pos + Vector3.new(0, 1, 0))) then
					Brain.hurt(p.player, w, w.k.damage * Brain.aggression * Brain.harm, w.pos)
				end
			end
		end
		if w.t > w.strikeAt + w.k.rest then
			w.cool = rng:NextNumber(0.15, 0.7)
			become(w, "hunt", "hunt")
		end
	elseif s == "bash" then
		local o = w.way
		if not o or not Openings.shut(o) then
			w.way = nil
			become(w, if w.prey or w.siege then "hunt" else "curious")
			if w.legs[w.leg] == nil and w.target then
				go(w, w.target)
			end
		else
			faceTo = unit(o.o.pos - w.pos)
			w.bashAt -= dt
			if w.bashAt <= 0 then
				local gone = Openings.bash(o, w.k.bash * rng:NextNumber(0.8, 1.2), w.pos)
				w.bashAt = w.k.bashEvery * rng:NextNumber(0.75, 1.4)
				if not gone then
					Net.Tell:FireAllClients("windbash", w.id, w.bashAt)
					-- it gives up in the end if it has nothing more to go on
					if not w.siege and w.sure < 0.05 and w.interest <= 0 and w.t > 14 then
						w.way = nil
						w.target = nil
						w.legs = {}
						w.home = w.pos
						become(w, "wander", "idle")
					end
				end
			end
		end
	elseif s == "knock" then
		-- always three
		local o = w.way
		if o then
			faceTo = unit(o.o.pos - w.pos)
			w.bashAt -= dt
			if w.bashAt <= 0 then
				if w.knocks < 3 then
					w.knocks += 1
					w.bashAt = if w.knocks == 3 then 3.4 else 1.5
					Net.Tell:FireAllClients("knock", w.id, o.o.id, w.knocks)
				elseif not Openings.shut(o) then
					w.way = nil
					become(w, "hunt", "hunt")
				else
					become(w, "bash", "bash")
					w.bashAt = w.k.wind
					Net.Tell:FireAllClients("windbash", w.id, w.bashAt)
				end
			end
		else
			become(w, "hunt", "hunt")
		end
	elseif s == "stagger" then
		if w.t > w.burst then
			become(w, if w.prey then "hunt" else "curious", if w.prey then "hunt" else "curious")
		end
	elseif s == "down" then
		if w.t > w.burst then
			become(w, "rise")
			Net.Tell:FireAllClients("rise", w.id)
		end
	elseif s == "rise" then
		-- as long as the body takes over it (Walker), and a little for the news to get there
		if w.t > (if w.kind == "doorman" then 3.95 elseif w.kind == "resident" then 2.9 else 1.8) then
			w.shock = 0
			become(w, if w.prey then "hunt" else "curious", if w.prey then "hunt" else "curious")
			w.burst = 0.5
		end
	end
	if speed > 0 and (w.legs[w.leg] ~= nil) then
		walk(w, dt, speed * (1 - 0.35 * w.limp))
	else
		w.vel *= math.exp(-dt * 9)
	end
	-- nobody walks through anybody: it can get in your face, never inside it
	if s ~= "down" and s ~= "rise" and not w.passing then
		for _, p in Brain.players() do
			if p.alive and p.cell == w.cell and math.abs(p.pos.Y - w.pos.Y) < 5 then
				local d = (w.pos - p.pos) * FLAT
				local m = d.Magnitude
				local need = w.k.radius + 1.75
				if m < need and m > 0.01 then
					local out = d / m
					local into = -(w.vel + w.slide):Dot(out)
					if into > 0 then
						w.vel += out * math.max(0, -w.vel:Dot(out))
						w.slide += out * math.max(0, -w.slide:Dot(out))
					end
					w.pos += out * (need - m) * math.min(1, dt * 10)
				end
			end
		end
	end
	-- knocked about. Something reeling backward has nothing to stop itself with
	local thrown = w.slide
	w.slide *= math.exp(-dt * (if s == "stagger" then 4.5 else 6.5))
	local move = (w.vel + w.slide) * dt
	local r = w.k.radius
	if move.Magnitude > 1e-4 or w.passing then
		local p = w.pos + move
		if not w.passing then
			p = Footing.clear(p, w.vel, w.cell, math.min(r, 1.05)) -- the widest of them shoulders furniture aside
			for _, o in Brain.all do
				if o ~= w and not o.dead and o.cell == w.cell and not o.passing then
					local d = (p - o.pos) * FLAT
					local need = r + o.k.radius + 0.35
					local m = d.Magnitude
					if m < need and m > 0.01 then
						p += d / m * (need - m) * math.min(1, dt * 8)
					end
				end
			end
			p = Footing.confine(p, w.cell, r)
		end
		w.pos = Vector3.new(p.X, w.pos.Y, p.Z)
	end
	local y = Footing.height(w.pos)
	w.pos += Vector3.new(0, (y - w.pos.Y) * math.min(1, dt * 9), 0)
	-- turning
	local aim = faceTo or (if w.vel.Magnitude > 0.6 then unit(w.vel) else w.face)
	local a, b = math.atan2(w.face.X, w.face.Z), math.atan2(aim.X, aim.Z)
	local diff = (b - a + math.pi) % (2 * math.pi) - math.pi
	a += math.clamp(diff, -w.k.turn * dt, w.k.turn * dt)
	w.face = Vector3.new(math.sin(a), 0, math.cos(a))
	-- going nowhere?
	if w.legs[w.leg] and speed > 1 and s ~= "bash" then
		w.stuck += dt
		if w.stuck > 2.2 then
			if (w.pos - w.stuckAt).Magnitude < speed * 0.35 then
				if w.target then
					w.pos = Footing.confine(w.pos + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), w.cell, r)
					w.passing = false
					w.cell = Nav.near(w.pos)
					go(w, w.target)
				end
			end
			w.stuck, w.stuckAt = 0, w.pos
		end
	end
	if w.thrown >= 0 then
		w.thrown += dt
		if w.thrown > 0.5 or s ~= "stagger" or thrown.Magnitude < 6 then
			w.thrown = -1
		elseif ((w.pos - began) * FLAT):Dot(thrown.Unit) < thrown.Magnitude * dt * 0.35 then
			slam(w)
		end
	end
	-- how it's really moving. Up against a wall or against you, what it wants to do is no use to anyone watching: its
	-- body would walk on through you on their screens, and hit you from where nobody can see it
	local went = (w.pos - began) * FLAT / math.max(dt, 1 / 240)
	w.real = w.real:Lerp(if went.Magnitude > 26 then went.Unit * 26 else went, math.min(1, dt * 14))
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos = w.pos + Vector3.new(0, 5, 0)
		ear.house = w.cell // 100
	end
end

-- A blow has landed. push is studs a second for a body of mass 1. Returns what became of it.
function Brain.struck(w: Infected, where: string, damage: number, push: Vector3, impact: number, by: Player?): string
	if w.dead then
		return "dead"
	end
	w.hp -= damage
	w.shock += impact
	w.slide += push * FLAT / (MASS[w.kind] or 1) * 0.55
	if where == "legL" or where == "legR" then
		w.limp = math.min(1, w.limp + damage / w.k.hp * 1.4)
		w.shock += impact * 0.5
	end
	if by then
		w.prey, w.sure, w.seen = by, 1, 0
	end
	local fate = "hurt"
	if w.hp <= 0 then
		w.dead = true
		w.way = nil
		w.state, w.mood, w.t = "dead", "idle", 0
		w.vel, w.slide = Vector3.zero, Vector3.zero
		Noise.ears[w.id] = nil
		fate = "dead";
		(Brain.killed :: BindableEvent):Fire(w.id, where, by)
	elseif w.state == "down" or w.state == "rise" then
		w.state, w.t = "down", 0
		w.burst = rng:NextNumber(1, 2)
		fate = "down"
	elseif w.shock > w.k.poise then
		w.shock = 0
		settle(w)
		become(w, "down")
		w.t = 0
		w.burst = rng:NextNumber(1.7, 3.2)
		fate = "down"
	elseif w.shock > w.k.poise * 0.38 and w.state ~= "climb" and w.state ~= "knock" then
		w.t = 0
		settle(w)
		become(w, "stagger", if w.prey then "hunt" else nil)
		w.burst = 0.35 + 0.5 * math.min(1, w.shock / w.k.poise)
		w.way = nil
		fate = "stagger"
	end
	return fate
end

-- Is one of them halfway through here?
function Brain.inTheWay(s: Openings.State): boolean
	for _, w in Brain.all do
		if not w.dead and ((w.pos - s.o.pos) * FLAT).Magnitude < 1.8 then
			return true
		end
	end
	return false
end

-- Caught halfway through a door or a window: it goes out the way it came, or on through. True if it was up on a sill,
-- where nobody keeps their feet
local function unseat(w: Infected, way: Vector3): boolean
	if not w.passing then
		return false
	end
	w.passing = false
	local leg = w.legs[w.leg]
	local door = leg and leg.way
	if not door then
		w.cell = Nav.near(w.pos)
		return false
	end
	local other = if w.cell == door.a then door.b else door.a
	local back, on = Nav.beside(door, w.cell, 1.7), Nav.beside(door, other, 1.7)
	local to = back
	if way:Dot(back - on) < 0 then
		to, w.cell = on, other
	end
	w.pos = Vector3.new(to.X, w.pos.Y, to.Z)
	return door.kind == "window"
end

-- What the chances are of it going over. Straight on, with it ready for you, not good. Better if it's running at you or
-- already reeling, better still from behind; and a Resident can't save itself at all toward its set side.
local LUCK: { [string]: number } = { fresh = 0.42, resident = 0.2, doorman = 0 }
function Brain.luck(w: Infected, d: Vector3, k: number): number
	local c = LUCK[w.kind] or 0
	if c <= 0 then
		return 0
	end
	if w.kind == "resident" then
		local right = Vector3.new(-w.face.Z, 0, w.face.X)
		if d:Dot(right) * (if Traits.of(w.kind, w.seed).bad == 2 then 1 else -1) > 0.25 then
			c += 0.5
		end
	end
	local from = w.face:Dot(d) -- 1: pushed the way it's already facing
	c += if from > 0.5 then 0.3 elseif from > -0.35 then 0.15 else 0
	if w.state == "stagger" then
		c += 0.24
	elseif w.vel.Magnitude > 8 then
		c += 0.16
	elseif w.state == "attack" then
		c += 0.1
	end
	return (c + 0.3 * w.limp) * (0.3 + 0.7 * k)
end

-- Two hands in the chest. It always gives ground and always loses what it was doing. Whether it keeps its feet is a matter
-- of luck, and see above for that.
function Brain.shoved(w: Infected, way: Vector3, much: number, luck: number, by: Player?): string
	if w.dead then
		return "dead"
	end
	if by then
		w.prey, w.sure, w.seen = by, 1, 0
	end
	local d = unit(way)
	local mass = MASS[w.kind] or 1
	if w.kind == "doorman" then
		w.slide += d * (SHOVE * much / mass)
		return "held"
	elseif w.state == "down" then
		return "down"
	end
	local falls = unseat(w, d) or w.state == "rise" or rng:NextNumber() < luck
	w.vel, w.slide = Vector3.zero, d * (SHOVE * much / mass)
	w.way, w.legs, w.leg, w.target = nil, {}, 1, nil
	w.t = 0
	if falls then
		w.shock, w.thrown = 0, -1
		w.state, w.mood = "down", "hunt"
		w.burst = rng:NextNumber(1.7, 2.9)
		return "down"
	end
	w.state, w.mood, w.thrown = "stagger", "hunt", 0
	w.burst = (if w.kind == "resident" then 0.95 else 0.72) + 0.25 * much
	w.cool = math.max(w.cool, 0.3)
	return "stagger"
end

local MOODS: { [string]: number } = { idle = 1, curious = 2, hunt = 3, attack = 4, bash = 5 }
local STATES: { [string]: number } = { still = 1, wander = 2, curious = 3, hunt = 4, attack = 5, bash = 6, climb = 7, knock = 8, stagger = 9, down = 10, rise = 11, dead = 12 }
local send = 0

-- One of them, for one frame
local function live(w: Infected, dt: number)
	w.think -= dt
	if w.think <= 0 then
		local every = 0.16
		w.think += every
		if w.state ~= "down" and w.state ~= "rise" and w.state ~= "stagger" then
			think(w, every)
		end
	end
	step(w, dt)
end

local MOST = 50 -- in one packet: anything over 900 bytes is thrown away on the way

function Brain.step(dt: number)
	clock += dt
	for _, s in Openings.all do
		s.crowd = 0
	end
	for _, w in Brain.all do
		if w.way and w.state == "bash" then
			w.way.crowd += 1
		end
	end
	for _, w in Brain.all do
		if not w.dead then
			local ok, err = (xpcall :: any)(live, debug.traceback, w, dt)
			if not ok then
				-- its own affair, not everybody else's; and if it can't be got going again, it goes
				w.faults += 1
				Brain.fault(string.format("%s in cell %d, %s: %s", w.kind, w.cell, w.state, tostring(err)))
				if w.faults > 120 then
					Brain.remove(w)
				end
			end
		end
	end
	-- where they all are, fifteen times a second
	send += dt
	if send >= 1 / 15 then
		send = 0
		local list: { Infected } = {}
		for _, w in Brain.all do
			if not w.dead then
				table.insert(list, w)
			end
		end
		for first = 1, #list, MOST do
			local n = math.min(MOST, #list - first + 1)
			local b = buffer.create(4 + n * 16)
			buffer.writef32(b, 0, workspace:GetServerTimeNow() % 4096)
			for i = 1, n do
				local w: Infected = list[first + i - 1]
				local o = 4 + (i - 1) * 16
				buffer.writeu16(b, o, w.id)
				buffer.writei16(b, o + 2, math.clamp(math.round(w.pos.X * 32), -32768, 32767))
				buffer.writei16(b, o + 4, math.clamp(math.round(w.pos.Y * 32), -32768, 32767))
				buffer.writei16(b, o + 6, math.clamp(math.round(w.pos.Z * 32), -32768, 32767))
				local v = w.real
				buffer.writei8(b, o + 8, math.clamp(math.round(v.X * 6), -127, 127))
				buffer.writei8(b, o + 9, math.clamp(math.round(v.Z * 6), -127, 127))
				buffer.writeu8(b, o + 10, math.round((math.atan2(w.face.X, w.face.Z) / (2 * math.pi) % 1) * 255))
				buffer.writeu8(b, o + 11, (MOODS[w.mood] or 1) * 16 + (STATES[w.state] or 2))
				-- what it's looking at, as a direction
				local d = if w.look_ then w.look_ - w.pos - Vector3.new(0, 5, 0) else w.face
				buffer.writeu8(b, o + 12, math.round((math.atan2(d.X, d.Z) / (2 * math.pi) % 1) * 255))
				buffer.writeu8(b, o + 13, if w.look_ then 1 else 0)
				buffer.writeu8(b, o + 14, math.round(math.clamp(w.hp / w.k.hp, 0, 1) * 255))
				buffer.writeu8(b, o + 15, math.round(w.limp * 255))
			end
			Net.Herd:FireAllClients(b)
		end
	end
end

-- From outside: nothing lying on the floor can be talked onto its feet
function Brain.become(w: Infected, state: string, mood: string?)
	if not w.dead and w.state ~= "down" and w.state ~= "rise" then
		become(w, state, mood)
	end
end
Brain.hash = Hash

return Brain
