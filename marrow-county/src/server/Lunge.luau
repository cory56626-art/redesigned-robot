--!strict
-- What a dog does about something too big to worry at the ankles. It gets a run at it and leaves the ground, and then one of
-- two things happens. Either it's all of it on top of the thing's chest, and down it goes, and the dog has hold of it and is
-- hauling it off across the floor before it can get up; or it's got an arm, in its teeth, and it's hanging on. While it is,
-- whatever that belongs to can't lift a hand to anybody. It doesn't last, and it isn't safe.
local Kind = require(game:GetService("ReplicatedStorage").Shared.Dog)
local Nav = require(game:GetService("ReplicatedStorage").Shared.Nav)
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local Noise = require(script.Parent.Noise)
local Brain = require(script.Parent.Brain)
local Footing = require(script.Parent.Footing)

-- weight: 0 a cur to 1 a mastiff. trust: how much it thinks of you. bite, nerve: how good it is at it. fit: how whole it is
export type Dog = { weight: number, trust: number, bite: number, nerve: number, fit: number, quiet: number }
export type Go = {
	w: Brain.Infected, foe: Brain.Infected, dog: Dog, what: string, -- "leap", "arm" or "drag"
	plan: string, -- what it's going for
	t: number, secs: number, from: Vector3, side: number, dir: Vector3, -- dir: which way out from it the dog is, once it has it
	way: Vector3, nip: number, moved: number, reach: number, -- reach: from the middle of it to the middle of the dog, once it has it by the arm
}

local Lunge = {
	on = {} :: { [number]: Go }, -- by the dog's number
	held = {} :: { [number]: number }, -- and which dog's got hold of it, by theirs
	luck = nil :: number?, -- (for trying it out: a number from 0 to 1 instead of chance)
}

local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
local HOLD, DRAG = 3.1, 2.9 -- seconds
local NEAR, FAR = 4.6, 11 -- how much of a run it wants
local rng = Random.new()
-- how hard each is to put over (nil: it can't be), and how likely it is to shake a dog off and hurt it
local OVER: { [string]: number } = { resident = 0.9, crusted = 0.62 }
local RISK: { [string]: number } = { resident = 0.15, crusted = 0.25, stander = 0.38, doorman = 0.42 }
local HAUL: { [string]: number } = { resident = 3.2, crusted = 2.3 } -- studs a second, for the heaviest dog

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Is it the sort of thing you'd want to take a run at?
function Lunge.big(foe: Brain.Infected): boolean
	return foe.kind == "crusted" or foe.kind == "doorman" or foe.kind == "stander" or (foe.kind == "resident" and foe.k.heavy == true)
end

local function clearFor(at: Vector3, cell: number, r: number): boolean
	return Nav.cell(at) == cell and (Footing.confine(at, cell, r) - at).Magnitude < 0.12 and (Footing.clear(at, Vector3.zero, cell, r) - at).Magnitude < 0.25
end

local function gap(w: Brain.Infected, foe: Brain.Infected): number
	return foe.k.radius + w.k.radius + 0.6
end

-- Round from the way it's facing by so much
local function round(face: Vector3, a: number): Vector3
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(face.X * c - face.Z * s, 0, face.X * s + face.Z * c)
end

-- Somewhere to be, beside one of its arms: which one, which way out from it that is, and how far. The length of its arm and
-- the front half of a dog, if there's room for all that
local function beside(w: Brain.Infected, foe: Brain.Infected): (number, Vector3?, number)
	local right = foe.face:Cross(UP)
	local first = if right:Dot(w.pos - foe.pos) >= 0 then 1 else -1
	for _, reach in { foe.k.radius + 2.9, foe.k.radius + 2.2, foe.k.radius + 1.6 } do
		for _, side in { first, -first } do
			for _, a in { 0.95, 0.6, 1.3 } do
				-- (turning by a positive angle goes to its right)
				local dir = round(foe.face, a * side)
				if dir:Dot(right) * side < 0 then
					dir = round(foe.face, -a * side)
				end
				if clearFor(foe.pos + dir * reach, foe.cell, 0.8) then
					return side, dir, reach
				end
			end
		end
	end
	return first, nil, 0
end

-- Is there room, and is it worth it? True if it's gone for it. close: never mind the run at it
function Lunge.try(w: Brain.Infected, foe: Brain.Infected, dog: Dog, close: boolean?): boolean
	if Lunge.on[w.id] or Lunge.held[foe.id] or not Lunge.big(foe) or foe.dead or w.passing or foe.passing or foe.fall or w.cell ~= foe.cell then
		return false
	end
	local s = foe.state
	if s == "down" or s == "rise" or s == "root" or s == "still" or s == "hold" or foe.wet > 1 then
		return false
	end
	local d = (foe.pos - w.pos) * FLAT
	local far = d.Magnitude
	if far < (if close then 1 else NEAR) or far > FAR or math.abs(foe.pos.Y - w.pos.Y) > 1.8 or not Brain.clear(w.pos + UP * 1.6, foe.pos + UP * 2.4) then
		return false
	elseif s == "charge" and foe.heading:Dot(-d.Unit) > 0.6 then
		return false -- it isn't stupid
	end
	for t = 0.25, 0.8, 0.25 do
		if not clearFor(w.pos:Lerp(foe.pos, t), w.cell, 0.7) then
			return false
		end
	end
	local side, dir, reach = beside(w, foe)
	if not dir then
		return false
	end
	local over = OVER[foe.kind]
	local chance = if over then Kind.topples(over, dog.weight, dog.trust, dog.fit, s == "stagger" or s == "charge") else 0
	local go: Go = {
		w = w, foe = foe, dog = dog, what = "leap", plan = if (Lunge.luck or rng:NextNumber()) < chance then "drag" else "arm",
		t = 0, secs = math.clamp(far / 25, 0.24, 0.42), from = w.pos, side = side, dir = dir, way = d.Unit, nip = 0, moved = 0, reach = reach,
	}
	Lunge.on[w.id], Lunge.held[foe.id] = go, w.id
	Net.Tell:FireAllClients("dogGrip", w.id, foe.id, "leap", go.secs, side)
	Net.Tell:FireAllClients("voice", w.id, "Attack")
	return true
end

-- Lets go, and gets out of the way. thrown: it was made to
local function off(go: Go, thrown: boolean)
	local w, foe = go.w, go.foe
	Lunge.on[w.id] = nil
	if Lunge.held[foe.id] == w.id then
		Lunge.held[foe.id] = nil
	end
	foe.pinned, foe.borne, w.borne = nil, nil, nil
	Net.Tell:FireAllClients("dogGrip", w.id, foe.id, "off", 0, go.side)
	if not foe.dead and foe.state == "curious" and go.what == "arm" then
		foe.cool = math.max(foe.cool, 0.7)
		Brain.become(foe, if foe.prey or foe.siege then "hunt" else "curious", "hunt")
		foe.burst, foe.repath = 0.6, 9
	end
	if w.dead or go.what == "leap" then
		return
	end
	local away = (w.pos - foe.pos) * FLAT
	away = if away.Magnitude > 0.1 then away.Unit else -w.face
	w.slide = away * (if thrown then 17 else 9)
	if thrown then
		Net.Tell:FireAllClients("shoved", w.id, away * 12, "hurt")
		Brain.struck(w, "chest", math.min(foe.k.damage * 0.55, w.k.hp * 0.2), away * 6, 0, nil)
	end
end

-- Whatever it's doing, it isn't any more
function Lunge.drop(w: Brain.Infected)
	local go = Lunge.on[w.id]
	if go then
		off(go, false)
	end
end

local function bite(go: Go, much: number)
	local foe, side = go.foe, if go.side > 0 then "armR" else "armL"
	local push = (go.w.pos - foe.pos) * FLAT
	push = if push.Magnitude > 0.1 then push.Unit * 2 else Vector3.zero
	-- (it isn't one of them the arm matters to: what's wrong with those is that they feel with them)
	local fate = Brain.struck(foe, side, go.dog.bite * Kind.bites(go.dog.weight) * much, push, 0, nil, "bite")
	Net.Tell:FireAllClients("struck", foe.id, side, push, 0.5, if fate == "dead" then fate else "hurt", true)
	Noise.emit(go.w.pos + UP * 1.8, 50 * go.dog.quiet, 0.25, nil, "hit")
end

-- It's got there
local function land(go: Go)
	local w, foe = go.w, go.foe
	local away = (foe.pos - go.from) * FLAT
	go.t, go.nip = 0, 0.15
	if go.plan == "drag" and OVER[foe.kind] and foe.state ~= "down" then
		Brain.topple(foe, if away.Magnitude > 0.1 then away.Unit else -foe.face)
		foe.slide *= 0.6
		go.what, go.secs = "drag", DRAG
		foe.burst = DRAG + 1.2
		Net.Tell:FireAllClients("shoved", foe.id, away.Unit * 13, "down")
		Net.Tell:FireAllClients("dogGrip", w.id, foe.id, "drag", DRAG, go.side)
		Noise.emit(foe.pos + UP, 66, 0.8, nil, "hit")
		return
	end
	go.what, go.secs = "arm", HOLD * (0.86 + 0.28 * go.dog.trust)
	foe.pinned = go.secs
	Brain.pin(foe)
	Net.Tell:FireAllClients("dogGrip", w.id, foe.id, "arm", go.secs, go.side)
	Noise.emit(foe.pos + UP * 2, 56, 0.4, nil, "hit")
end

local function near(from: Vector3, to: Vector3, most: number): Vector3
	local d = (to - from) * FLAT
	return if d.Magnitude > most then from + d.Unit * most else Vector3.new(to.X, from.Y, to.Z)
end

local function stand(w: Brain.Infected, at: Vector3)
	w.pos = Vector3.new(at.X, Footing.height(Vector3.new(at.X, w.pos.Y, at.Z)), at.Z)
end

-- How fast that took it, for whoever's watching
local function borne(w: Brain.Infected, was: Vector3, dt: number)
	w.borne = (w.borne or Vector3.zero):Lerp((w.pos - was) * FLAT / math.max(dt, 1 / 240), math.min(1, dt * 20))
end

-- from: whoever it belongs to, who it's hauling it away from
function Lunge.step(dt: number, from: (w: Brain.Infected) -> Vector3?)
	for _, go in Lunge.on do
		local w, foe, dog = go.w, go.foe, go.dog
		go.t += dt
		if w.dead or foe.dead or Brain.all[w.id] ~= w or Brain.all[foe.id] ~= foe or foe.fall or w.passing then
			off(go, false)
			continue
		end
		w.look_, w.vel = foe.pos + UP * 2, Vector3.zero
		local was, stood = w.pos, foe.pos
		if go.what == "leap" then
			local to = foe.pos + (if go.plan == "drag" then -(((foe.pos - go.from) * FLAT).Unit) * gap(w, foe) else go.dir * go.reach)
			stand(w, go.from:Lerp(to, math.min(1, go.t / go.secs)))
			borne(w, was, dt)
			if go.t >= go.secs then
				if foe.state == "down" or foe.state == "rise" then
					off(go, false) -- somebody else has seen to it
				else
					land(go)
				end
			end
			continue
		end
		go.nip -= dt
		if go.nip <= 0 then
			go.nip = 0.95 + 0.4 * dog.weight
			bite(go, if go.what == "arm" then 0.4 else 0.55)
			if Lunge.on[w.id] ~= go or foe.dead then
				off(go, false)
				continue
			end
		end
		if go.what == "arm" then
			if foe.state ~= "curious" or not foe.pinned then
				off(go, false) -- it's been knocked off its feet, or somebody's hit it hard enough to stop it on its own
				continue
			end
			-- set its feet and pull
			local tug = math.max(0, math.sin(go.t * 5.2)) * (0.5 + 0.7 * dog.weight)
			local p = foe.pos + go.dir * (tug * dt)
			if clearFor(p, foe.cell, math.min(foe.k.radius, 1.05)) then
				foe.pos = Vector3.new(p.X, foe.pos.Y, p.Z)
			end
			foe.look_ = foe.pos + round(go.dir, 0.9 * go.side) * 6 + UP * 4
			stand(w, near(w.pos, foe.pos + go.dir * go.reach, 9 * dt))
			borne(w, was, dt)
			if go.t > go.secs then
				off(go, (Lunge.luck or rng:NextNumber()) < (RISK[foe.kind] or 0) * (1.25 - 0.5 * dog.trust) / math.max(0.6, dog.nerve))
			end
		else
			if foe.state ~= "down" or go.t > go.secs then
				off(go, false)
				continue
			end
			foe.burst = math.max(foe.burst, foe.t + go.secs - go.t + 1.1) -- it isn't getting up from under that, whatever else hits it
			-- it's on its back. Hauls it off, backwards, whichever way's furthest from whoever it's looking after
			if go.moved <= 0 then
				local who = from(w)
				local away = if who then (foe.pos - who) * FLAT else -foe.face
				away = if away.Magnitude > 0.1 then away.Unit else -foe.face
				local best, most = away, -1
				for _, a in { 0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9 } do
					local dir, room = round(away, a), 0
					for m = 3, 11, 2 do
						local q = foe.pos + dir * m
						local y = Footing.height(Vector3.new(q.X, foe.pos.Y, q.Z))
						if not clearFor(q, foe.cell, 0.8) or math.abs(y - foe.pos.Y) > 2.6 or Footing.deep(q, y) > 0.6 then
							break
						end
						room = m
					end
					if room * (1 - math.abs(a) * 0.18) > most then
						best, most = dir, room * (1 - math.abs(a) * 0.18)
					end
				end
				go.way, go.moved = best, 0.001
			end
			local grip = 4 -- from the middle of it to its wrist, and the dog's on the other end of that
			local pace = (HAUL[foe.kind] or 2) * (0.62 + 0.38 * dog.weight) * (0.75 + 0.5 * math.max(0, math.sin(go.t * 6.5)))
			local lead = foe.pos + go.way * grip
			local there = near(w.pos, lead, 11 * dt)
			if clearFor(there, w.cell, 0.7) then
				stand(w, there)
			end
			if flat(w.pos, lead) < 0.7 and go.t > 0.25 then
				local p = foe.pos + go.way * (pace * dt)
				if clearFor(p + go.way * grip, foe.cell, 0.7) then
					go.moved += pace * dt
					foe.pos = Vector3.new(p.X, Footing.height(Vector3.new(p.X, foe.pos.Y, p.Z)), p.Z)
				end
			end
			borne(w, was, dt)
			borne(foe, stood, dt)
			w.look_ = foe.pos + UP * 0.6
		end
	end
end

return Lunge
