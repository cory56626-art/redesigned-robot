--!strict
-- What the infected want. Each is a light thing: where it is, what it heard, what it's sure of. Players' devices build
-- the bodies and work out the steps. Nothing here cheats: they only know what reached their ears and eyes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Nav = require(Shared.Nav)
local Moves = require(Shared.Moves)
local Land = require(Shared.Land)
local Net = require(Shared.Net)
local Hash = require(Shared.Hash)
local Lessons = require(Shared.Lessons)
local Terms = require(Shared.Terms)
local Plates = require(Shared.Plates)
local Traits = require(Shared.Traits)
local Noise = require(script.Parent.Noise)
local Footing = require(script.Parent.Footing)
local Openings = require(script.Parent.Openings)

export type Kind = {
	hp: number, walk: number, run: number, sight: number, hearing: number, wake: number, memory: number, poise: number,
	damage: number, reach: number, wind: number, rest: number, bash: number, bashEvery: number, radius: number, blade: number, turn: number,
	blind: boolean?,
	low: boolean?, -- it's on its belly, and never anything else
	apart: boolean?, -- it hears nothing, and what goes on with the rest of them is nothing to it
	ears: boolean?, -- (but for the horn)
	firm: boolean?, -- nothing puts it on the floor till it's dead
	blunt: number?, -- what a blunt thing does to it, as `blade` is for an edge
	shot: number?, -- how much of a bullet it notices
	lives: boolean?, -- it lives in the house: it knows the doors, and goes one way with its eyes on another
	heavy: boolean?, -- it can't get up over a sill
	tall: boolean?, -- too big for a window; and when it's after somebody it's as quick as it wants to be (pace)
	quick: number?, -- how hard it can push off: studs a second, every second
	tame: boolean?, -- it isn't after anybody, and never was
}

local KINDS: { [string]: Kind } = {
	-- quick, wild, short attention
	fresh = { hp = 72, walk = 4.4, run = 14.5, sight = 74, hearing = 5, wake = 9, memory = 5, poise = 42, damage = 13, reach = 4.3, wind = 0.45, rest = 0.7, bash = 13, bashEvery = 0.85, radius = 0.9, blade = 1, turn = 7 },
	-- half set: slow, deaf to nothing, doesn't forget
	resident = { hp = 135, walk = 2.9, run = 5.6, sight = 34, hearing = 0, wake = 6, memory = 22, poise = 78, damage = 22, reach = 4.7, wind = 0.62, rest = 1.1, bash = 24, bashEvery = 1.35, radius = 1, blade = 0.6, turn = 3 },
	-- skull and shoulders grown over with plate. Slow, until it isn't
	crusted = { hp = 190, walk = 2.3, run = 3.9, sight = 28, hearing = 4, wake = 8, memory = 26, poise = 150, damage = 28, reach = 4.7, wind = 0.7, rest = 1.2, bash = 48, bashEvery = 2.2, radius = 1.15, blade = 0.45, turn = 2.2 },
	-- blind. It goes by what comes up through its hands
	dowser = { hp = 104, walk = 3.6, run = 10, sight = 0, hearing = 0, wake = 2, memory = 9, poise = 40, damage = 17, reach = 5.4, wind = 0.42, rest = 0.55, bash = 10, bashEvery = 0.62, radius = 0.85, blade = 1, turn = 6, blind = true },
	-- it came in with the tide, under the weed. What it does is in Strand
	wrack = { hp = 120, walk = 2, run = 2.5, sight = 0, hearing = 99, wake = 99, memory = 0, poise = 64, damage = 11.5, reach = 4.6, wind = 0.3, rest = 0.5, bash = 0, bashEvery = 9, radius = 1, blade = 1, turn = 5, low = true, apart = true },
	-- a tree, as far as you'd know. What it does, and when, is in Copse
	stander = { hp = 250, walk = 3, run = 6.4, sight = 60, hearing = 99, wake = 99, memory = 8, poise = 120, damage = 26, reach = 5.6, wind = 0.95, rest = 1.3, bash = 0, bashEvery = 9, radius = 0.95, blade = 1.9, blunt = 0.7, shot = 0.75, turn = 2.2, apart = true, firm = true },
	-- it's in the wall. What brings it out, and what it's after, is in Lodgers
	lodger = { hp = 70, walk = 4.4, run = 14.5, sight = 60, hearing = 99, wake = 99, memory = 8, poise = 26, damage = 13, reach = 4.4, wind = 0.5, rest = 0.55, bash = 0, bashEvery = 9, radius = 0.8, blade = 1.1, turn = 9, apart = true, lives = true },
	doorman = { hp = 900, walk = 2.3, run = 4.1, sight = 30, hearing = 2, wake = 0, memory = 40, poise = 420, damage = 46, reach = 6.2, wind = 0.95, rest = 1.7, bash = 150, bashEvery = 1.9, radius = 1.9, blade = 0.3, shot = 0.6, turn = 1.5 },
	-- it was a goat. What it hears, and what it does about it, and what its legs will stand, is in Wendigos
	wendigo = { hp = 640, walk = 8, run = 28, sight = 30, hearing = 99, wake = 99, memory = 12, poise = 190, damage = 34, reach = 6.4, wind = 0.7, rest = 0.8, bash = 165, bashEvery = 1.35, radius = 1.35, blade = 1, turn = 5.5, apart = true, firm = true, tall = true, quick = 44 },
	-- one of the search party. What it does with its light, and without it, is in Searchers
	searcher = { hp = 98, walk = 7, run = 17, sight = 44, hearing = 4, wake = 9, memory = 7, poise = 48, damage = 17, reach = 4.5, wind = 0.45, rest = 0.65, bash = 16, bashEvery = 0.8, radius = 0.9, blade = 1, turn = 7, apart = true, ears = true },
	-- it's up a tree. What it does there, and what fetches it down, is in Climbers
	climber = { hp = 80, walk = 5, run = 18.5, sight = 70, hearing = 99, wake = 99, memory = 6, poise = 46, damage = 14, reach = 4.4, wind = 0.4, rest = 0.6, bash = 13, bashEvery = 0.8, radius = 0.9, blade = 1, turn = 9, quick = 46, apart = true, ears = true },
	-- all it has is what it's heard you do. What it does with that is in Repeaters
	repeater = { hp = 64, walk = 6.4, run = 18, sight = 60, hearing = 99, wake = 99, memory = 5, poise = 34, damage = 13, reach = 4.5, wind = 0.5, rest = 0.6, bash = 0, bashEvery = 9, radius = 0.85, blade = 1.1, turn = 9, quick = 44, apart = true, ears = true },
	-- he has the bell, and the others go where it goes. Where that is, and what he does if he feels you, is in Bellwethers
	bellwether = { hp = 170, walk = 3.4, run = 5, sight = 16, hearing = 99, wake = 99, memory = 4, poise = 150, damage = 32, reach = 6.4, wind = 0.8, rest = 1.6, bash = 0, bashEvery = 9, radius = 2.2, blade = 0.5, turn = 2.4, apart = true, ears = true, heavy = true },
	-- a goat. What it minds, and what comes of it when it's bitten, is in Goats. (It lives in no house; but it goes the way it's looking)
	goat = { hp = 58, walk = 3.4, run = 20, sight = 26, hearing = 99, wake = 99, memory = 4, poise = 30, damage = 0, reach = 2, wind = 0.5, rest = 0.5, bash = 0, bashEvery = 9, radius = 0.95, blade = 1.2, turn = 7, apart = true, lives = true, quick = 62, tame = true },
	-- a wild or tamed dog. Behaviour, taming, orders, wounds and persistence are in Dogs
	dog = { hp = 95, walk = 7.5, run = 18.5, sight = 48, hearing = 99, wake = 99, memory = 6, poise = 36, damage = 14, reach = 3.2, wind = 0.32, rest = 0.65, bash = 0, bashEvery = 9, radius = 0.9, blade = 1, turn = 8, apart = true, lives = true, quick = 64, tame = true },
}

-- Where it's to stand, which way it faces there, and until when; where it was before that, and whether it was lying in wait
-- there; and whether it's on its way back
export type Bed = { at: Vector3, face: Vector3 }
export type Shift = { at: Vector3, face: Vector3, till: number, bed: Bed?, home: Vector3, off: boolean }
-- What gave somebody away to it: which sort of noise and how loud, or the sight of them; and from how far off
export type Woke = { who: Player, what: string, level: number, far: number, last: number }
-- What a Wrack was lying under, and still has on it: which heap, how big, and where it was
export type Wears = { name: string, size: number, at: CFrame }
-- Something burning red, whose hand it's in or came from, and whether it's gone out
export type Light = { at: Vector3, by: Player?, held: boolean, out: boolean }
-- The horn: what it's gone to stand and look at, how near to that it's to get (on that side of it), how deep it'll go in, and
-- till when. way: there's a path down first. on: it's heard it
export type Call = { at: Vector3, to: Vector3, till: number, deep: number, way: { Vector3 }?, on: boolean }
export type Infected = {
	id: number, kind: string, look: string, seed: number, k: Kind,
	pos: Vector3, vel: Vector3, face: Vector3, mood: string, state: string, t: number,
	hp: number, shock: number, dead: boolean, cell: number, limp: number,
	arms: { number }, lame: boolean, -- how far gone each arm is, left then right: at 1 it only hangs there; and it's been down on that leg
	legs: { Nav.Leg }, leg: number, repath: number, target: Vector3?, interest: number,
	prey: Player?, seen: number, sure: number, think: number, burst: number, cool: number, strikeAt: number, struck: boolean, stuck: number, stuckAt: Vector3, tries: number, over: number, slim: number, aside: Vector3?, peer: number,
	way: Openings.State?, bashAt: number, knocks: number, home: Vector3, drift: Vector3?, leave: boolean, siege: boolean, swell: boolean?, look_: Vector3?, slide: Vector3, voiced: number, carrying: any?, held: string?, lit: boolean, passing: boolean, passed: number, faults: number, real: Vector3,
	post: number?, came: number, -- the Doorman: the house he's come to, and when he got in
	thrown: number, -- seconds since it was shoved, while it could still be thrown against something; -1 otherwise
	wait: number, -- somebody else is at its prey: it circles until then
	plates: Plates.Set?, -- what's left of what's grown over it
	rush: number, heading: Vector3, blocked: number, -- a Crusted: when it may next go over, which way it's going, and how long something's been in its way
	wet: number, ashore: boolean, leap: number, -- how much water it's standing in, whether it's on its way out of it, and till when it isn't minding where it puts its feet
	fall: number?, from: number, -- nothing under it: how fast it's going down, and where from
	shift: Shift?, -- the whistle's gone, and it's on its way to work
	woke: Woke?,
	wears: Wears?,
	known: Lessons.Known?, -- what it's learnt from the ones before it
	cowed: number, nerve: number, dared: number, -- somebody's got a gun on it: till when it's keeping its head down for that, how much longer it'll stand for it, and till when it's past caring
	lured: number, -- till when what it's heard matters more to it than what it can see
	dodge: number, shaky: number, missed: boolean, -- when it'll next throw itself to one side; till when its feet aren't under it; and whether that last swing met anything
	called: Call?, roused: boolean?, -- it's been called down to the water, and that's all there is; or somebody's seen to it that it isn't
	light: Light?, torn: number, -- a flare it's gone to look at; and till when it won't be drawn off you by one again
	queued: boolean?, -- it's in a line, waiting for the boat (Queue)
	led: any?, beat: number, -- it's following a bell, or getting over it (Flock); and whose steps it's walking in: nobody's, his, or yours
	companion: boolean?, squeeze: boolean?, latch: Openings.State?, -- companions only, nil for wild animals
	soft: boolean?, -- and it's quiet about doors
	reeling: number?, -- somebody's turned its arm aside: till when it's wide open
	borne: Vector3?, pinned: number?, -- a dog's got it by the arm (Lunge), and there's nothing it can do till that lets go
	game: any?, -- something it's after that isn't any of you (Goats)
	pace: number, -- a Stander: how fast it's coming, when it is
	aloft: ((Infected, number) -> ())?, perch: { any }?, -- a Climber: what lives for it while it's off the ground, and the tree it's on (which sort, the foot of it, how big, and the crown)
	fled: boolean?, -- it's seen what else is about, and it's off
	dark: boolean?, -- a Searcher: its light's out
	felt: Vector3?, feltAt: number, pokes: number, vague: number, numb: number, -- a Dowser: the last thing it felt, when, how many more times it'll poke about there, how unsure it is of the spot, and till when it can't feel anything
}

local Brain = { dread = nil :: Vector3?, all = {} :: { [number]: Infected }, count = 0, KINDS = KINDS, killed = Instance.new("BindableEvent"), levels = {} :: Lessons.Levels, aggression = 1, patience = 1, harm = 1, dark = 0, most = 5, gunMost = 10, still = false, swell = false, horn = false } -- swell: it's one of those nights (Swell). horn: it's going (Horn). most: how many can be on their feet in one place before a noise stops getting anyone else up. still: the test panel's stopped every one of them where it is. dread: where there's something even they won't go near (Wendigos)

-- set by the main script: who can be seen and where, how visible they are, and what to do when they're hit
Brain.players = function(): { { player: Player, pos: Vector3, eye: Vector3, visible: number, cell: number, alive: boolean, vel: Vector3, crouch: boolean, light: boolean, flare: boolean, aiming: boolean, gaze: Vector3, hushed: number? } }
	return {}
end
Brain.hurt = function(_player: Player, _by: Infected, _damage: number, _from: Vector3, _how: string?) end
Brain.fault = function(_what: string) end
-- kinds that live some other way than the rest of them do, and what lives for them
Brain.own = {} :: { [string]: (Infected, number) -> () }
-- and the ones that get about like the rest, but have something else on their minds
Brain.minds = {} :: { [string]: (Infected, number) -> () }
-- and the ones it isn't all the same to where you hit. Given where, how hard, and what of it goes to knock it about: what
-- those come to, for one like that; and what's become of it, if that's been settled already
Brain.blows = {} :: { [string]: (Infected, string, number, number, Player?) -> (number, number, string?) }
-- and what it does to one of those when something small comes down on it that wouldn't hurt a cat (Toss)
Brain.knocks = {} :: { [string]: (Infected, Player) -> () }
-- and what the ordinary ones do about something else they could be eating. True if that's all there is to think about
Brain.chase = function(_w: Infected, _dt: number): boolean
	return false
end

-- and what they do when they're following a bell. The same
Brain.follow = function(_w: Infected, _dt: number): boolean
	return false
end

-- and when they're waiting in line for something. The same
Brain.queue = function(_w: Infected, _dt: number): boolean
	return false
end

local FLAT = Vector3.new(1, 0, 1)
local MASS: { [string]: number } = { fresh = 1, resident = 1.5, crusted = 2.2, dowser = 0.9, wrack = 4, stander = 4, lodger = 0.6, doorman = 5, wendigo = 5, goat = 0.7, searcher = 1.1, dog = 0.8, repeater = 0.8, climber = 0.9, bellwether = 2 }
local SHOVE = 21 -- studs a second: two hands in the chest of a body of mass 1
local CHEST = 3.2 -- as far into the water as any of them will wade
local DROP = 2.6 -- further down than that and it isn't a step
local FALL = 40.9 -- how fast it picks up on the way (as Walker's loose bodies do)
local turns: { [Player]: number } = {} -- when each player may next be gone for
local nextId = 0
local clock = 0
local awe = 0 -- thunder: till when they've all stopped for it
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
Brain.turn = turn

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Include
sight.IgnoreWater = true
function Brain.setSight(list: { Instance })
	sight.FilterDescendantsInstances = list
end

local function clear(from: Vector3, to: Vector3, target: BasePart?): boolean
	local d = to - from
	local hit = workspace:Raycast(from, d, sight)
	local tries = 0
	while hit and (hit.Instance.Name == "Glass" or hit.Instance.Name == "Crunch") and tries < 3 do
		tries += 1
		local at = hit.Position + d.Unit * 0.15
		hit = workspace:Raycast(at, to - at, sight)
	end
	return hit == nil or hit.Instance == target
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

local function relatch(w: Infected)
	local door = w.latch
	if door then
		w.latch = nil
		if door.open == 1 and not next(door.brace) then Openings.swing(door, 0, if w.soft then -1 else 0) end
	end
end

-- stopped halfway through a doorway, wherever it has got to is where it is
local function settle(w: Infected)
	relatch(w)
	if w.passing then
		w.passing = false
		w.cell = Nav.near(w.pos)
	end
end

-- and round whatever's standing in each room on the way
local function detour(w: Infected, legs: { Nav.Leg }, from: number?, start: Vector3?): { Nav.Leg }
	local cell, at = from or w.cell, start or w.pos
	local out: { Nav.Leg } = {}
	for _, l in legs do
		if l.way then
			local way = l.way :: Nav.Way
			cell = if way.a == cell then way.b else way.a
		elseif cell ~= 0 then
			for _, p in Footing.round(at, l.at, cell, w.k.radius) do
				table.insert(out, { at = p, way = nil })
			end
		end
		table.insert(out, l)
		at = l.at
	end
	return out
end

-- Already stood in the doorway, or right up to it and square on, there's nothing to line up with: it doesn't back off first
local function squared(w: Infected, legs: { Nav.Leg }): { Nav.Leg }
	for i, l in legs do
		local way = l.way
		if way then
			local d = (w.pos - way.pos) * FLAT
			local out = d:Dot(way.normal)
			if i > 1 and math.abs(out) < 1.75 and (d - way.normal * out).Magnitude < math.max(0.35, way.width / 2 - w.k.radius) then
				return table.move(legs, i, #legs, 1, {})
			end
			break
		end
	end
	return legs
end

local function route(w: Infected, from: Vector3, to: Vector3): { Nav.Leg }
	-- the Doorman only knows one way into a house
	local polite = if w.kind == "doorman" and w.knocks < 3 and w.cell == 0 and Nav.cell(to) ~= 0 then Nav.front(from, to) else nil
	return polite or Nav.path(from, to, if w.kind == "fresh" then 1.3 elseif w.k.tall then 0.3 else 0.8, if w.kind == "doorman" or w.shift or w.called or w.led or w.k.lives or w.k.tall or w.k.heavy then "doors" else nil)
end

local function go(w: Infected, to: Vector3)
	local leg = w.legs[w.leg]
	local way = leg and leg.way
	if w.passing and way then
		-- Halfway through one. It goes on through and thinks again on the other side, unless what it's after now is back the
		-- way it came. (Starting over from the doorstep each time it had a thought, a slow one never got indoors at all.)
		local on = route(w, leg.at, to)
		local back = false
		for _, l in on do
			if l.way then
				back = l.way == way
				break
			end
		end
		if not back then
			local legs = { leg }
			for _, l in detour(w, on, if way.a == w.cell then way.b else way.a, leg.at) do
				table.insert(legs, l)
			end
			w.target, w.legs, w.leg, w.repath = to, legs, 1, 0
			return
		end
	end
	settle(w)
	w.target = to
	w.legs = squared(w, detour(w, route(w, w.pos, to)))
	w.leg = 1
	w.repath = 0
end
Brain.go = go

-- What one of them's like: its kind, what it's learnt, and what sort of a county it is
local function made(kind: string, known: Lessons.Known?, plates: Plates.Set?): Kind
	local k: Kind = Lessons.fit(KINDS[kind], known, plates)
	if k.tame or kind == "dog" then
		return k -- (a goat's a goat, and nobody's asked for a worse dog)
	end
	local quick, tough, keen, ears = Terms.k("quick"), Terms.k("tough"), Terms.k("keen"), Terms.ears()
	if quick ~= 1 or tough ~= 1 or keen ~= 1 then
		k = if k == KINDS[kind] then table.clone(k) else k
		k.run *= quick
		k.walk *= 1 + (quick - 1) * 0.5
		k.hp *= tough
		k.poise *= 1 + (tough - 1) * 0.5
		k.sight *= keen
		if k.hearing < 50 then -- (99's deaf, and stays it)
			k.hearing += ears
			k.wake = math.max(0, k.wake + ears)
		end
	end
	return k
end

function Brain.spawn(kind: string, look: string, at: Vector3, face: Vector3?, state: string?, held: string?, lit: boolean?, wears: Wears?): Infected
	nextId += 1
	local id = nextId
	local seed = rng:NextInteger(1, 60000)
	local known = Lessons.known(kind, seed, Brain.levels)
	local plates = Lessons.grown(known, Plates.grown(kind))
	local k = made(kind, known, plates)
	local cell = Nav.cell(at)
	local pos = Vector3.new(at.X, Footing.height(at), at.Z)
	local w: Infected = {
		id = id, kind = kind, look = look, seed = seed, k = k, pos = pos, vel = Vector3.zero, face = unit(face or Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))),
		mood = "idle", state = state or "wander", t = 0, hp = k.hp, shock = 0, dead = false, cell = cell, limp = 0, arms = { 0, 0 }, lame = false, legs = {}, leg = 1, repath = 0, target = nil, interest = 0,
		prey = nil, seen = 99, sure = 0, think = rng:NextNumber(0, 0.2), burst = 0, cool = 0, strikeAt = 0, struck = false, stuck = 0, stuckAt = pos, tries = 0, over = -1, slim = -1, aside = nil, peer = 0, way = nil, bashAt = 0, knocks = 0, home = pos, drift = nil, leave = false, siege = false, look_ = nil,
		slide = Vector3.zero, voiced = -99, carrying = nil, held = held, lit = lit or false, passing = false, passed = 0, faults = 0, real = Vector3.zero, post = nil, came = 0, thrown = -1, wait = 0,
		known = known, cowed = -1, nerve = 0, dared = -1, lured = -1, dodge = 0, shaky = -1, missed = false,
		led = nil, beat = 0, plates = plates, rush = clock + rng:NextNumber(1, 4), heading = Vector3.zAxis, blocked = 0, wet = 0, ashore = false, leap = -1, fall = nil, from = 0, shift = nil, wears = wears, light = nil, torn = -1, game = nil, pace = 0, felt = nil, feltAt = -99, pokes = 0, vague = 1, numb = 0,
	}
	Brain.all[id] = w
	Brain.count += 1
	if not k.apart then
		Noise.ears[id] = {
			pos = pos + Vector3.new(0, 5, 0), house = cell // 100, floor = k.hearing, feel = if k.blind then 0 else nil,
			hear = function(what, from, strength, who)
				Brain.hear(w, what, from, strength, who)
			end,
		}
	end
	Net.Tell:FireAllClients("spawn", id, kind, look, w.seed, pos, w.face, w.state, held, w.lit, w.plates, wears, known)
	return w
end

-- Whatever they've got to know since. Only the ones nobody's near enough to see it happen to; and a few at a time, because
-- everybody's machine has to dress each of them again
local pupils: { Infected }, apart = {}, 0
function Brain.relearn(far: number)
	table.clear(pupils)
	apart = far
	for _, w in Brain.all do
		table.insert(pupils, w)
	end
end

local function relearn(w: Infected)
	if w.dead or w.wears or w.aloft or w.state == "climb" or w.passing or Brain.all[w.id] ~= w then
		return
	end
	local known, was = Lessons.known(w.kind, w.seed, Brain.levels), w.known
	local same = true
	for _, l in Lessons.LIST do
		same = same and (known ~= nil and known[l.id]) == (was ~= nil and was[l.id])
	end
	if same then
		return
	end
	for _, p in Brain.players() do
		if ((p.pos - w.pos) * FLAT).Magnitude < apart then
			return
		end
	end
	w.known, w.plates = known, Lessons.grown(known, Plates.grown(w.kind))
	w.k = made(w.kind, known, w.plates)
	local ear = Noise.ears[w.id]
	if ear then
		ear.floor = w.k.hearing
	end
	Net.Tell:FireAllClients("spawn", w.id, w.kind, w.look, w.seed, w.pos, w.face, w.state, w.held, w.lit, w.plates, w.wears, known)
end

-- It's a different sort of county from now on, for the ones that are in it already as well
function Brain.resettle()
	for _, w in Brain.all do
		if not w.dead and not w.k.tame and w.kind ~= "dog" then
			local much = w.hp / w.k.hp
			w.k = made(w.kind, w.known, w.plates)
			if w.dark then
				w.k = table.clone(w.k)
				w.k.sight = 5 -- (Searchers)
			end
			w.hp = much * w.k.hp
			local ear = Noise.ears[w.id]
			if ear then
				ear.floor = w.k.hearing
			end
		end
	end
end

function Brain.describe(to: Player)
	for _, w in Brain.all do
		Net.Tell:FireClient(to, "spawn", w.id, w.kind, w.look, w.seed, w.pos, w.face, if w.dead then "dead" else w.state, if w.dead then nil else w.held, w.lit and not w.dead, w.plates, w.wears, w.known)
		if w.companion then Net.Tell:FireClient(to,"companion",w.id) end
		if w.perch and not w.dead then Net.Tell:FireClient(to, "perch", w.id, w.perch[1], w.perch[2], w.perch[3], w.perch[4], w.pos) end
	end
end

function Brain.remove(w: Infected)
	relatch(w)
	if Brain.all[w.id] then
		Brain.all[w.id] = nil
		Brain.count -= 1
		Noise.ears[w.id] = nil
		Net.Tell:FireAllClients("gone", w.id)
	end
end

-- Somewhere else entirely, with nothing on its mind. Only for when nobody could have seen it get there
function Brain.place(w: Infected, at: Vector3)
	w.aloft, w.perch = nil, nil
	w.pos = Vector3.new(at.X, Footing.height(at), at.Z)
	w.cell, w.passing = Nav.cell(at), false
	w.vel, w.slide, w.real = Vector3.zero, Vector3.zero, Vector3.zero
	w.wet, w.ashore, w.leap, w.fall, w.shift = 0, false, -1, nil, nil
	w.prey, w.sure, w.interest, w.look_ = nil, 0, 0, nil
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
	w.home, w.stuckAt, w.stuck = w.pos, w.pos, 0
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos, ear.house = w.pos + Vector3.new(0, 5, 0), w.cell // 100
	end
	Brain.become(w, "wander", "idle")
end

-- The first thing that gave them away is the one that counts, for as long as it's after them
local function gave(w: Infected, who: Player, what: string, level: number, far: number)
	local old = w.woke
	if old and old.who == who and clock - old.last < 25 then
		old.last = clock
	else
		w.woke = { who = who, what = what, level = level, far = far, last = clock }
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

local LOUD: { [string]: number } = { hammer = 1, bash = 0.25, glass = 1, door = 0.8, step = 1, swing = 0.8, breath = 1.1, cough = 1.2, gasp = 1.2, voice = 1.2, knot = 1.3, hit = 0.9, pry = 1, gun = 1.6, radio = 1, bell = 1, copy = 1.1, toll = 1, chime = 1 }

function Brain.hear(w: Infected, what: string, from: Vector3, strength: number, who: Player?)
	if w.dead or w.state == "down" or w.fled or w.called or w.led then
		return
	end
	local off = (w.pos - from).Magnitude
	-- A shot goes right across the county, but it doesn't say where it came from to everything that hears it. Rain, or walls
	-- round it, bring that in; and it's more in the air than in the ground
	local reach = if what == "gun" then (Noise.source - 104) * math.clamp(strength / 50, 0.35, 1) else 0
	if what == "gun" and Noise.source == 109 and off > 70 then return end
	if what == "gun" and off > reach * (if w.state == "still" and w.k.blind then 8 elseif w.k.blind then 15 else 25) then
		return
	end
	if w.k.blind then
		if who then
			gave(w, who, what, Noise.source, (from - w.pos).Magnitude)
		end
		Brain.feel(w, from, strength, who)
		return
	elseif w.state == "hold" or (w.game and what == "goat") then
		return -- that's only its supper
	end
	-- he's come to one house, and there's nothing for him anywhere else
	if w.post and (from - w.pos).Magnitude > 10 and (w.leave or Nav.cell(from) // 100 ~= w.post) then
		return
	end
	if what == "gun" and w.known and w.known.shot and off < 70 then
		w.nerve, w.dared = 7, -1 -- so there WAS something in it
	end
	local pull = strength * (LOUD[what] or 1)
	if w.state == "still" then
		if w.queued then
			-- it's lost to the world, and so are all the others. What you do right beside it, though; and the louder it is, the
			-- more of them that's beside. What the rest of them are at is nothing to it
			if (not who and (what == "bash" or what == "step" or what == "voice" or what == "hit")) or off > math.clamp((Noise.source - 50) * 0.75, 0, 46) then
				return
			end
		elseif pull < w.k.wake then
			return
		end
		-- not every one of them for streets around: when enough have got up for it, the rest leave it to them
		if what ~= "bell" and off > 28 and Nav.cell(from) // 100 ~= (if w.cell > 0 then w.cell // 100 else -1) then
			if what == "gun" and off > reach * 9 then
				return -- it's had guns go off all round it before now
			end
			local up = 0
			for _, o in Brain.all do
				if not o.k.tame and o.state ~= "still" and not o.dead and not o.leave and ((o.pos - from) * FLAT).Magnitude < 150 then
					up += 1
				end
			end
			if up >= (if what == "gun" then Brain.gunMost else Brain.most) then
				return
			end
		end
		become(w, "wander", "idle")
	end
	-- their own noise barely matters to them; it's how they gather, a few at a time
	if not who and what == "bash" and w.state == "hunt" then
		return
	end
	if w.known and w.known.none and what ~= "step" and what ~= "breath" and pull > 5 and w.state == "hunt" then
		-- all ears. Anything's worth going to see about, whoever it had its eye on
		local p = preyOf(w)
		if p and ((p.pos - from) * FLAT).Magnitude > 13 and ((p.pos - w.pos) * FLAT).Magnitude > w.k.reach + 2 then
			w.prey, w.sure, w.seen, w.interest, w.lured = nil, 0, 99, pull, clock + 4
			become(w, "curious", "curious")
			w.t, w.burst, w.look_ = 0, rng:NextNumber(0.2, 0.5), from
			go(w, from)
			return
		end
	end
	if pull <= w.interest or (w.shift and pull < 13) then
		return -- (it's got work to do)
	end
	w.interest = math.min(pull, 40)
	-- a faint sound gives a rough idea; a loud one gives you away exactly
	local d = (from - w.pos).Magnitude
	if who then
		gave(w, who, what, Noise.source, d)
	end
	local miss = d * math.clamp(0.3 - pull * 0.016, 0, 0.3)
	local at = from + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * miss
	w.look_ = at
	if w.state == "attack" or w.state == "climb" or w.state == "stagger" or w.state == "knock" or w.state == "charge" then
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

-- Both hands flat to the ground, and not a sound out of it. It's sharper like this than it ever is on the move
local function listen(w: Infected, secs: number)
	become(w, "curious", "curious")
	settle(w)
	w.t, w.burst = 0, secs
	w.target, w.legs, w.leg, w.way = nil, {}, 1, nil
end

-- Has it noticed anyone by eye?
local function look(w: Infected, dt: number)
	local best, score = nil, 0
	local back: number? = nil -- (they're behind it, and in no hurry)
	local eye = w.pos + Vector3.new(0, 5.2, 0)
	for _, p in Brain.players() do
		if p.alive then
			local d = p.eye - eye
			local far = d.Magnitude
			local reach = w.k.sight * p.visible
			if w.state == "hunt" then
				reach *= 1.35
			elseif clock < w.lured then
				reach *= 0.3
			elseif w.state == "still" then
				reach *= 0.5
			elseif w.shift then
				reach = math.min(reach * 0.5, 9) -- it'll walk right by you, if you let it
			elseif w.light and w.state == "curious" and not (w.light.held and w.light.by == p.player) then
				reach *= if w.t < 3 then 0.22 else 0.4 -- it's got something better to look at
			end
			if w.post and (w.leave or p.cell // 100 ~= w.post) then
				reach = math.min(reach, 7.5) -- not past the porch; and not on his way out, unless you're in it
			end
			if far < reach then
				local ahead = unit(d):Dot(w.face)
				if ahead > (if w.state == "hunt" then -0.2 else 0.25) or far < 5 then
					local s = (1 - far / reach) * (0.6 + 0.4 * math.max(0, ahead))
					local low = if ahead > -0.2 then nil elseif p.crouch == true then Moves.LOW elseif (p.vel * FLAT).Magnitude < 9 then Moves.UPRIGHT else nil
					if s > score and clear(eye, p.eye) then
						best, score, back = p, s, low
					end
				end
			end
		end
	end
	w.seen += dt
	if best then
		if w.state ~= "wander" and w.state ~= "curious" and w.state ~= "still" then
			back = nil
		end
		w.sure = math.min(1, w.sure + dt * (if back then back else 0.7 + score * 7) * (if w.state == "hunt" then 3 else 1))
		if back and w.sure < 0.35 then
			return -- there's nobody there. It'd swear to it
		end
		w.look_ = best.eye
		if w.sure > 0.55 then
			w.prey, w.seen = best.player, 0
			gave(w, best.player, if best.flare then "flare" elseif best.light and Brain.dark > 0.4 then "light" else "seen", 0, (best.eye - eye).Magnitude)
			if w.state ~= "hunt" and w.state ~= "attack" and w.state ~= "bash" and w.state ~= "climb" and w.state ~= "stagger" and w.state ~= "knock" then
				become(w, "hunt", "hunt")
				Net.Tell:FireAllClients("voice", w.id, "Alert")
			end
			if w.state == "hunt" then
				w.target = best.pos
			end
		elseif (w.state == "wander" and not w.shift) or w.state == "still" then
			become(w, "curious", "curious")
			w.burst = 1.5
			w.target, w.legs, w.leg = nil, {}, 1
		end
	else
		w.sure = math.max(0, w.sure - dt / w.k.memory)
	end
end

-- Something's come up through its hands
function Brain.feel(w: Infected, from: Vector3, strength: number, who: Player?)
	local s = w.state
	if clock < w.numb or (s == "still" and strength < w.k.wake) then
		return
	elseif not who and (s == "hunt" or strength <= w.interest) then
		return -- the rest of them, beating on something. It'll go along with that, but it's you it wants
	elseif s == "still" then
		become(w, "wander", "idle")
		w.burst = 3
		s = "wander"
	end
	-- it can place a heavy step to the inch. A faint one's no more than a direction
	local miss = ((from - w.pos) * FLAT).Magnitude * math.clamp(0.34 - strength * 0.015, 0.02, 0.34)
	local at = from + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * miss
	w.interest = math.min(strength, 40)
	w.felt, w.feltAt, w.pokes = at, clock, 1
	w.vague = math.clamp(1.2 - strength / 25, 0.2, 1)
	if who then
		w.prey, w.seen, w.sure = who, 0, 1
	end
	if s == "attack" or s == "climb" or s == "stagger" or s == "knock" or s == "rise" or s == "bash" then
		return
	elseif who and (strength > 6 or s == "hunt") then
		if s ~= "hunt" then
			become(w, "hunt", "hunt")
			if clock - w.voiced > 4 then
				w.voiced = clock
				Net.Tell:FireAllClients("voice", w.id, "Alert")
			end
			go(w, at)
		end
	elseif s == "curious" then
		w.burst = math.max(w.burst, w.t + 1.2) -- there was something. It goes on listening
	elseif s ~= "hunt" and not w.leave then
		listen(w, rng:NextNumber(1.4, 2.4))
	end
end

-- Somewhere else, near where it belongs; indoors it stays in its room
local function roam(w: Infected)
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
	if w.cell == 0 and not w.leave and Footing.deep(to, Land.height(to.X, to.Z)) > 1.2 then
		return -- not out there
	end
	if w.leave or Nav.cell(to) == w.cell then
		go(w, to)
	end
end

-- Nobody to be found, but the house is what it came for: to the knot, and then from room to room
local function besiege(w: Infected)
	local here = Nav.cell(w.home) // 100
	if not w.target and w.repath > 1.2 then
		local room = if w.cell // 100 == here then Nav.inside(here, rng:NextNumber(), rng:NextNumber()) else nil
		go(w, room or w.home)
	end
end

-- Draws back to strike
local function wind(w: Infected)
	if w.pinned or clock < (w.reeling or -1) then
		return
	end
	become(w, "attack", "attack")
	w.strikeAt, w.struck, w.missed = w.k.wind, false, false
	settle(w)
	w.legs, w.leg, w.target = {}, 1, nil
	Net.Tell:FireAllClients("wind", w.id, w.k.wind)
end
Brain.wind = wind

-- Somebody it's walked into, or laid a finger on. They're long fingers
local function touching(w: Infected): any?
	for _, p in Brain.players() do
		if p.alive and math.abs(p.pos.Y - w.pos.Y) < 4.5 then
			local d = (p.pos - w.pos) * FLAT
			local m = d.Magnitude
			local ahead = unit(d):Dot(w.face)
			local reach = if w.state ~= "curious" and w.state ~= "still" and ahead > 0.5 then 3.9 else 2.9
			if ahead < Moves.BEHIND and w.sure < Moves.WARY then
				reach = 1.4 -- (its hands are out in front of it. What's right behind it, it has to back into)
			end
			if m < reach and (p.cell == w.cell or clear(w.pos + Vector3.new(0, 4, 0), p.pos + Vector3.new(0, 1, 0))) then
				return p
			end
		end
	end
	return nil
end

-- a place somewhere round that one
local function about(at: Vector3, least: number, most: number): Vector3
	local a, r = rng:NextNumber(0, 6.283), rng:NextNumber(least, most)
	return at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

-- What a Dowser does. While it taps it's finding its way; when it stops, it's listening. It only ever runs at something
-- it can feel moving, and once that stops it's lost, and has to come and look for you with its hands.
local function grope(w: Infected, dt: number)
	w.interest = math.max(0, w.interest - dt * 1.6)
	w.repath += dt
	w.seen += dt
	w.sure = math.max(0, w.sure - dt / w.k.memory)
	local s = w.state
	if s == "attack" or s == "climb" or s == "knock" then
		return
	end
	local met = if clock < w.numb then nil else touching(w)
	if met then
		w.prey, w.seen, w.sure, w.felt, w.feltAt, w.pokes, w.vague = met.player, 0, 1, met.pos, clock, 2, 0.5
		if s == "still" then
			become(w, "hunt", "hunt")
		end
		if w.cool <= 0 then
			if turn(w, met.player) then
				wind(w)
				return
			end
			w.cool = 0.25
		end
	end
	local felt = w.felt
	if s == "wander" then
		w.mood = "idle"
		if w.siege then
			become(w, "hunt", "hunt")
			w.repath = 9
		elseif w.t > w.burst and not w.leave then
			listen(w, rng:NextNumber(1.5, 2.8))
		elseif not w.target then
			if felt and w.pokes > 0 then
				-- it was hereabouts
				w.pokes -= 1
				local to = about(felt, 3, 9)
				if Nav.cell(to) == w.cell then
					go(w, to)
				end
				if w.pokes == 0 then
					-- and it isn't now. Somewhere else, then
					w.home, w.felt = if w.cell == 0 then w.pos + unit(w.pos - felt) * 24 else w.pos, nil
				end
			else
				roam(w)
			end
		end
	elseif s == "curious" then
		w.mood = "curious"
		if w.t > w.burst then
			become(w, if w.siege then "hunt" else "wander", "idle")
			w.burst = rng:NextNumber(3, 6.5)
			w.repath = 9
			if felt then
				-- somewhere there. A footfall it hardly felt might have been anywhere round about
				local to = about(felt, 3 * w.vague, 10 * w.vague)
				go(w, if Nav.cell(to) == Nav.cell(felt) then to else felt)
			end
		end
	elseif s == "hunt" then
		w.mood = "hunt"
		if felt and clock - w.feltAt < 0.62 then
			if ((felt - w.pos) * FLAT).Magnitude < w.k.reach - 0.7 then
				if w.cool <= 0 then
					if not w.prey or turn(w, w.prey) then
						wind(w)
					else
						w.cool = 0.25
					end
				end
			elseif w.repath > 0.3 or not w.target then
				go(w, felt)
			end
		elseif w.siege and rng:NextNumber() > 0.03 then
			besiege(w)
		else
			-- it's stopped. So does it
			listen(w, rng:NextNumber(1.8, 3))
		end
	end
end

-- There's nothing like being hit for bringing you round
local function rouse(w: Infected, by: Player?)
	w.led, w.beat = nil, 0
	if w.called then
		w.called, w.roused = nil, true
		if by and w.state == "curious" then
			become(w, "hunt", "hunt")
			w.repath, w.look_ = 9, nil
		end
	end
end

-- The whistle's gone. That's in deeper than anything else they were: it knows the way, and it knows what its hands do when
-- it gets there. True if that's all there is to think about
local function labour(w: Infected, job: Shift): boolean
	local s = w.state
	if s == "curious" then
		return false -- something loud enough to be worth a look, shift or no shift
	elseif s ~= "work" and s ~= "wander" then
		if s ~= "bash" and s ~= "climb" and s ~= "still" then
			w.shift = nil -- there's you
		end
		return false
	elseif clock > job.till then
		-- that's it, and back to wherever it was
		w.shift = nil
		become(w, "wander", "idle")
		w.burst, w.target = 0, nil
		if w.siege or job.off then
			return false
		end
		w.shift = { at = if job.bed then job.bed.at else job.home, face = if job.bed then job.bed.face else w.face, till = clock + 200, bed = job.bed, home = job.home, off = true }
		w.repath = 9
		return true
	elseif s == "work" then
		return true
	end
	w.mood = "idle"
	local off = ((w.pos - job.at) * FLAT).Magnitude
	if off < 1.7 or (w.tries > 1 and w.cell == Nav.cell(job.at)) then -- (or behind whoever's in its way)
		settle(w)
		w.target, w.legs, w.leg, w.look_ = nil, {}, 1, nil
		if job.off then
			w.shift, w.home = nil, w.pos
			become(w, if job.bed then "still" else "wander", "idle")
		else
			become(w, "work", "work")
		end
	elseif w.target ~= job.at and w.repath > 0.8 then
		go(w, job.at)
	end
	return true
end

-- As near to that as it'll get on its feet: not over an edge, nor in past its waist
local function brink(w: Infected, to: Vector3, most: number?): Vector3
	if w.cell ~= 0 or Nav.cell(to) ~= 0 then
		return to
	end
	local d = (to - w.pos) * FLAT
	local n = math.ceil(d.Magnitude / 2)
	local last, y = w.pos, w.pos.Y
	for i = 1, n do
		local q = w.pos + d * (i / n)
		local h = Footing.height(Vector3.new(q.X, y, q.Z))
		if y - h > DROP or Footing.deep(q, h) > (most or 2.2) then
			break
		end
		last, y = q, h
	end
	return last
end

-- The horn's going. It isn't after anybody, it doesn't hear anything else and it wouldn't know you if it walked into you. It
-- goes down to the water, as near to that as it can get, and it stands there. True if that's all there is to think about
local function drawn(w: Infected, c: Call, dt: number): boolean
	local s = w.state
	w.repath += dt
	if s == "attack" or s == "climb" or s == "knock" then
		return true -- when it's finished what it was at
	elseif s == "bash" and c.on and w.way and Openings.shut(w.way :: Openings.State) then
		return true -- that's in between it and the water
	elseif not c.on or s ~= "curious" then
		settle(w)
		w.shift, w.light, w.prey, w.sure, w.seen, w.interest, w.way, w.aside = nil, nil, nil, 0, 99, 0, nil, nil
		w.target, w.legs, w.leg, w.tries, w.look_ = nil, {}, 1, 0, c.at
		become(w, "curious", "curious")
		-- its head comes round first, and then it's a while making up its mind; or it was on its way already
		w.t, w.burst, w.repath = 0, if c.on then 0.2 else rng:NextNumber(0.9, 3.2), 9
		c.on = true
		return true
	end
	w.mood, w.look_ = "curious", c.at
	if w.t < w.burst then
		return true
	end
	local way = c.way
	if way then
		if #way == 0 or w.tries > 3 then
			c.way = nil
		elseif not w.target then
			local next = way[1]
			if ((next - w.pos) * FLAT).Magnitude < 2.4 or Footing.deep(w.pos, w.pos.Y) > c.deep then
				table.remove(way, 1)
				if Footing.deep(w.pos, w.pos.Y) > c.deep then
					c.way, c.to = nil, w.pos
				end
			elseif w.repath > 0.5 then
				go(w, next)
			end
		end
		return true
	end
	local off = ((c.to - w.pos) * FLAT).Magnitude
	if off < 1.8 or w.tries > 3 then
		if w.target then
			settle(w)
			w.target, w.legs, w.leg = nil, {}, 1
		end
		if w.tries > 3 then
			c.to = w.pos -- (as good a place as any)
		end
	elseif w.repath > 1.7 then
		w.repath = 0
		-- indoors, or a long way inland, it goes by the roads
		local to = if w.cell == 0 and off < 230 and Land.country(w.pos) ~= "woods" and Land.country(w.pos) ~= "town" then brink(w, c.to, c.deep) else c.to
		if ((to - w.pos) * FLAT).Magnitude < 1.6 then
			settle(w)
			w.target, w.legs, w.leg = nil, {}, 1
		elseif not w.target or ((w.target - to) * FLAT).Magnitude > 3 then
			go(w, to)
		end
	end
	return true
end

-- There's a red light burning over there, and it knows what that means, or it did. True if that's all there is to think about
local function gaze(w: Infected, l: Light): boolean
	local s = w.state
	if s == "hunt" or s == "attack" or s == "charge" then
		w.light, w.torn = nil, clock + 7 -- there's you
		return false
	elseif s ~= "curious" then
		return false
	elseif l.out then
		-- and it goes on standing there a while, looking at where it was
		w.light, w.t, w.burst = nil, 0, rng:NextNumber(0.5, 3)
		if not w.siege then
			w.home = w.pos
		end
		settle(w)
		w.target, w.legs, w.leg = nil, {}, 1
		return false
	end
	w.mood, w.look_ = "curious", l.at
	local d = (w.pos - l.at) * FLAT
	local ring = 3.8 + (w.seed % 7) * 0.45
	if d.Magnitude < ring + 0.7 or w.tries > 2 then
		if w.target then
			settle(w)
			w.target, w.legs, w.leg, w.tries = nil, {}, 1, 0
		end
	elseif w.repath > 1.6 then
		w.repath = 0
		local to = brink(w, l.at + unit(d) * ring)
		if ((to - w.pos) * FLAT).Magnitude > 1.6 and (not w.target or ((w.target - to) * FLAT).Magnitude > 3) then
			go(w, to)
		end
	end
	return true
end

local function quick(w: Infected): boolean
	return w.known ~= nil and w.known.floor == true
end
local function clubbed(w: Infected): boolean
	return w.plates ~= nil and (w.plates.clubL or w.plates.clubR) ~= nil
end

-- Somebody has a gun on it, and it knows what those are. It keeps its head down and gets out from in front; and it's no
-- good at telling whether there's anything in it. That lasts as long as its nerve does, which isn't for ever
local function covered(w: Infected, dt: number): boolean
	if not w.known or not w.known.shot then
		return false
	end
	local calm = 3.6 + 3.4 * (w.seed % 97) / 97
	local on = nil
	if clock > w.dared then
		for _, p in Brain.players() do
			if p.alive and p.aiming then
				local d = w.pos + Vector3.new(0, 3, 0) - p.eye
				local far = d.Magnitude
				if far < 60 and far > w.k.reach + 0.4 and d:Dot(p.gaze) > 0 and (d - p.gaze * d:Dot(p.gaze)).Magnitude < 2.6 + far * 0.05 and clear(p.eye, w.pos + Vector3.new(0, 4, 0)) then
					on = p
					break
				end
			end
		end
	end
	if on then
		if clock > w.cowed + 6 then
			w.nerve = calm -- it's been a while
		end
		w.nerve -= dt
		if w.nerve <= 0 then
			-- it's had enough of that, bullets or no bullets
			w.dared, w.nerve, w.cowed = clock + 5, calm, -1
			Net.Tell:FireAllClients("voice", w.id, "Alert")
			return false
		end
		settle(w)
		w.legs, w.leg, w.target, w.repath = {}, 1, nil, 9
		w.cowed, w.look_ = clock + 0.5, on.eye
		if clock > w.dodge then
			w.dodge = clock + (if w.kind == "fresh" then rng:NextNumber(0.7, 1.5) else rng:NextNumber(1.6, 3))
			local d = unit(w.pos - on.pos)
			w.slide += Vector3.new(-d.Z, 0, d.X) * (if rng:NextNumber() < 0.5 then 1 else -1) * (if w.kind == "fresh" then 15 elseif w.kind == "resident" then 6 else 0)
		end
		return true
	end
	return clock < w.cowed
end

-- They've been shot at with something that takes its time getting there. So: over to one side, and then over to the other,
-- until it's close enough that there isn't room to
local WEAVE, STRAIGHT = 1.9, 15
local function weave(w: Infected, to: Vector3, d: number): Vector3
	if w.cell ~= 0 or w.wet > 1 or d < STRAIGHT or d > 75 then
		return to
	end
	local ahead = unit(to - w.pos)
	local side = if ((clock + (w.seed % 89) * 0.31) % WEAVE) < WEAVE / 2 then 1 else -1
	local at = w.pos + ahead * 9 + Vector3.new(-ahead.Z, 0, ahead.X) * (side * (if w.kind == "fresh" then 8 else 5.5))
	-- (not into a wall, nor off an edge, nor out of its depth)
	if Nav.cell(at) ~= 0 or Nav.close(at.X, at.Z, 2) or not clear(w.pos + Vector3.new(0, 2.4, 0), at + Vector3.new(0, 2.4, 0)) or brink(w, at) ~= at then
		return to
	end
	return at
end

-- One thought: what now?
-- There's not much left in there to be frightened with. But they know what that is, and they won't be where it is; so if
-- the road's suddenly empty, and there's one of them going past you as fast as it can go, it isn't you it's running from
local function afraid(w: Infected): boolean
	local at = Brain.dread
	local s = w.state
	local d = if at then ((w.pos - at) * FLAT).Magnitude else 1e9
	if not w.fled then
		if d > 52 or w.cell ~= 0 or w.kind == "doorman" or w.fall or w.wet > 1 or not (s == "wander" or s == "curious" or s == "hunt" or (s == "stalk" and w.game)) then
			return false
		end
		settle(w)
		w.fled, w.game, w.shift, w.light = true, nil, nil, nil
		w.prey, w.sure, w.seen, w.look_, w.way, w.target = nil, 0, 99, nil, nil, nil
	elseif not at or d > 78 or w.cell ~= 0 or s ~= "stalk" then
		w.fled = nil
		if s == "stalk" then
			settle(w)
			w.target, w.legs, w.leg = nil, {}, 1
			w.home = if w.siege then w.home else w.pos
			become(w, "wander", "idle")
			w.t, w.burst = 0, rng:NextNumber(4, 9)
		end
		return false
	end
	become(w, "stalk", "hunt")
	w.pace = w.k.run * 0.95
	if at and (not w.target or w.repath > 1.6) then
		-- whichever way's most of all not that way
		local out = unit(w.pos - at)
		local best, most = w.pos + out * 40, -1e9
		for i = -2, 2 do
			local a = i * 0.55 + rng:NextNumber(-0.2, 0.2)
			local to = w.pos + Vector3.new(out.X * math.cos(a) - out.Z * math.sin(a), 0, out.X * math.sin(a) + out.Z * math.cos(a)) * 40
			local score = -math.abs(i) - (if Nav.close(to.X, to.Z, 3) then 6 else 0) - (if Land.outside(to.X, to.Z) > 0 then 20 else 0)
			if score > most then
				best, most = to, score
			end
		end
		go(w, best)
	end
	return true
end

local function think(w: Infected, dt: number)
	if w.called and drawn(w, w.called :: Call, dt) then
		return
	end
	if w.led and Brain.follow(w, dt) then
		return
	end
	if w.queued and (Brain.queue(w, dt) or w.state == "still") then
		return -- (it's got its back to you, and somewhere to be)
	end
	if w.state ~= "hold" and not w.fled and not (w.game and w.game.grudge) then
		look(w, dt)
	end
	w.interest = math.max(0, w.interest - dt * 1.6)
	w.repath += dt
	if (w.fled or Brain.dread) and afraid(w) then
		return
	end
	if w.game and Brain.chase(w, dt) then
		return
	end
	if w.shift and labour(w, w.shift :: Shift) then
		return
	end
	if w.light and gaze(w, w.light) then
		return
	end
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
	if w.wet < 0.4 then
		w.ashore = false
	elseif w.wet > 1.5 and not w.ashore and (s == "wander" or s == "curious") then
		-- the tide's coming in round it
		w.ashore = true
		local dry = Land.ashore(w.pos)
		if not w.siege then
			w.home = dry
		end
		become(w, "wander", "idle")
		go(w, dry)
		return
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
			roam(w)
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
		if covered(w, dt) then
			w.mood = "cower"
			return
		end
		w.mood = "hunt"
		local p = preyOf(w)
		if p and w.seen < 0.6 then
			local d = ((p.pos - w.pos) * FLAT).Magnitude
			local same = p.cell == w.cell
			if w.kind == "crusted" and w.plates and same and clock > w.rush and d > 9.5 and d < 21 and math.abs(p.pos.Y - w.pos.Y) < 2.5 and w.face:Dot(unit(p.pos - w.pos)) > 0.9 and clear(w.pos + Vector3.new(0, 2.4, 0), p.pos + Vector3.new(0, 2.4, 0)) and turn(w, p.player) then
				-- all that weight on top, and it lets it go
				become(w, "charge", "charge")
				settle(w)
				w.legs, w.leg, w.target = {}, 1, nil
				w.heading, w.blocked, w.rush = unit(p.pos - w.pos), 0, clock + rng:NextNumber(8, 13)
				Net.Tell:FireAllClients("voice", w.id, "Charge")
				return
			elseif d < w.k.reach and math.abs(p.pos.Y - w.pos.Y) < 5.4 and (same or clear(w.pos + Vector3.new(0, 4, 0), p.pos + Vector3.new(0, 1, 0))) then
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
					wind(w)
					return
				end
			elseif clock < w.leap then
				return -- it's made up its mind
			elseif w.kind == "fresh" and same and w.cell == 0 and p.pos.Y < w.pos.Y - 4.5 and d < 30 and clock > w.leap + 2.5 then
				-- there's an edge between the two of you, and it hasn't noticed
				settle(w)
				w.leap = clock + 0.8 + d / w.k.run
				w.burst = 3
				w.legs, w.leg, w.target = { { at = p.pos * FLAT, way = nil } }, 1, p.pos
			elseif w.repath > (if same then 0.25 else 0.8) then
				go(w, if same and w.known and w.known.arrow then weave(w, p.pos, d) else p.pos)
			end
		elseif p and w.sure > 0.4 and w.kind ~= "fresh" and w.repath > 1.4 and p.cell == w.cell then
			go(w, p.pos)
		elseif w.siege then
			besiege(w)
		elseif w.sure <= 0.02 or (not w.target and w.seen > w.k.memory * 0.35) then
			become(w, "curious", "curious")
			w.burst = rng:NextNumber(0.5, 1.5)
		end
	end
end

-- (for the ones that have something else on their minds most of the time, and you the rest of it)
Brain.think = think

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
			if s and (w.shift or w.called or w.led or w.k.lives) and s.o.kind == "door" and Openings.shut(s) and not next(s.boards) and not next(s.brace) then
				-- it's come in by this one every day for twenty years, and its hand still knows where the handle is
				Openings.swing(s, 1, if w.soft then -1 else 0)
				if w.squeeze ~= nil and s.open == 1 then w.latch = s end
			end
			-- A companion can pass under a barricade. Never change the barrier or its path cost.
			local blocked = s and Openings.shut(s) and not (w.squeeze and s.o.kind == "door")
			if blocked and w.k.lives then
				-- somebody's seen to that one. It isn't going to make a noise about it
				w.target, w.legs, w.leg = nil, {}, 1
				return
			end
			if s and blocked then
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
				if s and not w.k.tame then Openings.trip(s) end
				become(w, "climb")
			end
		end
		local after = w.legs[w.leg + 1]
		local near = if leg.way then 0.7 elseif not after then (if w.companion then .4 else 1.2) elseif w.cell == 0 and not after.way then 1.5 else 0.7
		if d.Magnitude < near then
			w.aside, w.peer = nil, 0
			if leg.way then
				relatch(w)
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
			if w.cell == 0 and not w.passing then
				-- round whatever's been left standing in the street
				w.peer -= dt
				if w.aside and ((w.aside - w.pos) * FLAT).Magnitude < 0.8 then
					w.aside, w.peer = nil, 0
				end
				if w.peer <= 0 then
					w.aside, w.peer = Footing.skirt(w.pos, leg.at, w.k.tall), 0.4
				end
				if w.aside then
					d = (w.aside - w.pos) * FLAT
				end
			end
			want = d.Unit * speed
			if w.passing then
				w.passed += dt
				if w.passed > 6 then -- wedged: let it through
					w.pos = Vector3.new(leg.at.X, w.pos.Y, leg.at.Z)
				end
			end
		end
	end
	local accel = w.k.quick or if w.k.lives then 70 elseif w.kind == "fresh" or w.kind == "searcher" then 34 elseif w.k.firm then 22 elseif w.kind == "dowser" then 26 elseif w.kind == "resident" then 12 else 7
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

local function die(w: Infected, where: string, by: Player?, how: string?, floored: boolean?)
	relatch(w)
	if w.aloft then
		-- it's what's left of it that comes down, and that's where that'll be
		w.aloft, w.perch = nil, nil
		w.pos = Vector3.new(w.pos.X, Footing.height(Vector3.new(w.pos.X, w.pos.Y, w.pos.Z)), w.pos.Z)
	end
	w.dead, w.way, w.fall = true, nil, nil
	w.state, w.mood, w.t = "dead", "idle", 0
	w.vel, w.slide = Vector3.zero, Vector3.zero
	Noise.ears[w.id] = nil;
	(Brain.killed :: BindableEvent):Fire(w.id, where, by, how, floored == true)
end

-- The sea has it. There's nothing in them that floats
local function sink(w: Infected)
	Noise.emit(w.pos, 68, 0.1, nil, "splash")
	Net.Tell:FireAllClients("sunk", w.id)
	w.hp = 0
	die(w, "sea")
end

-- Nothing under it: over it goes, and down
local function plunge(w: Infected, floor: number, dt: number)
	local v: number = w.fall or 0
	if not w.fall then
		w.from = w.pos.Y
		settle(w)
		w.way, w.legs, w.leg, w.target, w.thrown, w.leap = nil, {}, 1, nil, -1, -1
		-- clear of whatever it's gone over
		local out = w.slide + w.vel
		w.slide = if out.Magnitude > 8 then out elseif out.Magnitude > 0.5 then out.Unit * 8 else w.face * 8
		w.vel, w.shock = Vector3.zero, 0
		w.state, w.mood, w.t, w.burst = "down", "hunt", 0, 99
		Net.Tell:FireAllClients("over", w.id, w.slide)
	end
	v += FALL * dt
	w.fall = v
	local y = w.pos.Y - v * dt
	if w.wet > CHEST and y < floor + w.wet then
		w.pos = Vector3.new(w.pos.X, floor + w.wet, w.pos.Z)
		sink(w)
	elseif y > floor then
		w.pos = Vector3.new(w.pos.X, y, w.pos.Z)
	else
		-- the water takes some of it out, if there's any
		local far = math.max(0, w.from - floor - w.wet * 1.4)
		w.pos = Vector3.new(w.pos.X, floor, w.pos.Z)
		w.fall, w.t, w.burst = nil, 0, rng:NextNumber(1.6, 2.6) + far * 0.12
		w.slide *= 0.3
		w.limp = math.min(1, w.limp + math.max(0, far - 3) * 0.07)
		w.hp -= math.max(0, far - 3.5) * 9 * math.sqrt(MASS[w.kind] or 1)
		Noise.emit(w.pos + Vector3.new(0, 1, 0), 60 + math.min(12, far), 0.9, nil, "hit")
		Net.Tell:FireAllClients("landed", w.id, math.clamp(far / 9, 0.2, 1), w.hp <= 0)
		if w.hp <= 0 then
			die(w, "legL")
		end
	end
end

-- Will it put a foot there? Not up a wall, not off an edge it can see, and not into water over its chest: unless it's
-- been thrown, or isn't thinking. And what it'd be standing on
local function may(w: Infected, p: Vector3, thrown: number): (boolean, number)
	local y = Footing.height(Vector3.new(p.X, w.pos.Y, p.Z))
	if y - w.pos.Y > DROP then
		return false, y
	elseif thrown > 5 or w.state == "charge" or clock < w.leap then
		return true, y
	elseif w.pos.Y - y > DROP then
		return false, y
	end
	-- (any more than that, a step at a time, and it'd walk itself under)
	local deep = Footing.deep(p, y)
	return deep < CHEST or w.ashore or deep < w.wet + 0.0005, y
end

-- A plate takes a blow. True if that was the end of it
function Brain.crack(w: Infected, name: string, much: number): boolean
	local set = w.plates
	if not set or not set[name] then
		return false
	end
	set[name] -= much
	if set[name] > 0 then
		return false
	end
	set[name] = nil
	w.shock += if Plates.scab(name) then 14 else 45
	w.k = made(w.kind, w.known, set) -- it's rid of whatever that was doing for it, and to it
	return true
end

-- Head first into something that didn't move
local function crash(w: Infected)
	local first = rng:NextInteger(1, 2)
	local gone: string? = nil
	for i = 0, 1 do
		local name = Plates.NAMES[(first + i) % 2 + 1]
		if w.plates and w.plates[name] then
			gone = if Brain.crack(w, name, 46) then name else nil
			break
		end
	end
	w.hp = math.max(1, w.hp - 12)
	w.vel, w.slide, w.blocked, w.shock, w.t = Vector3.zero, Vector3.zero, 0, 0, 0
	become(w, "down")
	w.burst = rng:NextNumber(2.4, 3.4)
	Net.Tell:FireAllClients("slammed", w.id, true, gone, w.heading)
	Noise.emit(w.pos + Vector3.new(0, 3, 0), 72, 0.9, nil, "hit")
end

-- Going, and there's no stopping it: not for you, nor for any of its own that are in the way
local TELL = 0.65 -- seconds of leaning into it first, bellowing. That's your time to pick a side
local function charge(w: Infected, dt: number)
	local p = preyOf(w)
	if p and w.t < 1.7 and ((p.pos - w.pos) * FLAT).Magnitude > 8 then
		-- it steers about as well as a falling tree, and over the last of it not at all
		local to = unit(p.pos - w.pos)
		local a, b = math.atan2(w.heading.X, w.heading.Z), math.atan2(to.X, to.Z)
		local most = (if w.t < TELL then 2.4 else 0.3) * dt
		a += math.clamp((b - a + math.pi) % (2 * math.pi) - math.pi, -most, most)
		w.heading = Vector3.new(math.sin(a), 0, math.cos(a))
	end
	w.vel = w.heading * (if w.t < TELL then 1.4 else math.min(13.5, 2.5 + (w.t - TELL) * 15))
	if w.t < TELL + 0.07 then
		return
	end
	local met = false
	for _, q in Brain.players() do
		local d = (q.pos - w.pos) * FLAT
		local on = d:Dot(w.heading)
		if q.alive and on > 0 and on < 3.6 and (d - w.heading * on).Magnitude < 2 and math.abs(q.pos.Y - w.pos.Y) < 4.5 and clear(w.pos + Vector3.new(0, 3, 0), q.pos + Vector3.new(0, 1, 0)) then
			met = true
			Brain.hurt(q.player, w, w.k.damage * Brain.aggression * Brain.harm, w.pos, "ram")
		end
	end
	for _, o in Brain.all do
		local d = (o.pos - w.pos) * FLAT
		if o ~= w and not o.dead and o.cell == w.cell and o.kind ~= "doorman" and not o.k.low and not o.k.firm and o.state ~= "down" and o.state ~= "rise" and d.Magnitude < 3 and unit(d):Dot(w.heading) > 0.3 then
			Net.Tell:FireAllClients("shoved", o.id, w.heading * 16, Brain.shoved(o, w.heading, 0.9, 0.75, nil), nil)
		end
	end
	if met or w.t > 2.4 then
		-- and then it has to find its feet again
		become(w, "stagger", "hunt")
		w.t, w.burst = 0, if met then 1.3 else 0.9
		w.slide = w.heading * 3
	end
end

local function ears(w: Infected) -- where it's hearing from, now
	local ear = Noise.ears[w.id]
	if ear then
		ear.pos = w.pos + Vector3.new(0, 5, 0)
		ear.house = w.cell // 100
		if ear.feel then
			ear.feel = if clock < w.numb or w.state == "down" or w.state == "rise" then -99 elseif w.state == "curious" then 7 elseif w.state == "wander" or w.state == "still" then -4 else 0
		end
	end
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
		speed = w.k.walk * (if w.shift then 1.4 elseif w.leave then 1.15 elseif w.felt or w.ashore then 1 else 0.62)
	elseif s == "stalk" then
		speed = w.pace
		faceTo = if w.look_ and speed > 0 and not w.k.lives then unit(w.look_ - w.pos) else nil
	elseif s == "work" and w.shift then
		faceTo = (w.shift :: Shift).face
	elseif s == "charge" then
		charge(w, dt)
		faceTo = w.heading
	elseif s == "curious" then
		speed = if w.t > w.burst and not w.k.blind then (if w.called then math.clamp(w.k.walk * 1.5, 3.6, 5.2) elseif w.light then math.min(w.k.run, 9) else w.k.walk) else 0
		if w.look_ and (speed == 0 or not w.target) then
			faceTo = unit(w.look_ - w.pos)
		end
	elseif s == "hunt" then
		speed = if w.k.tall then w.pace else w.k.run * Brain.aggression
		if clock < w.cowed then
			speed = 0
			local p = preyOf(w)
			faceTo = if p then unit(p.pos - w.pos) else nil
		elseif clock < w.wait then
			speed = w.k.walk * 0.7
		elseif w.k.blind and w.felt and clock - w.feltAt < 2.5 and ((w.felt :: Vector3 - w.pos) * FLAT).Magnitude < 4.2 then
			speed = 0 -- it's got fingers for the rest of the way
			faceTo = unit(w.felt :: Vector3 - w.pos)
		elseif w.k.blind and clock - w.feltAt > 1 then
			speed = w.k.walk * 1.2 -- nothing to run at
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
		if p and w.seen < 1 and not w.k.blind and ((p.pos - w.pos) * FLAT).Magnitude < 9 then
			faceTo = unit(p.pos - w.pos)
		end
	elseif s == "climb" then
		speed = if w.kind == "climber" then 7 elseif w.kind == "fresh" then 3 else 1.7
	elseif s == "attack" then
		local p = if w.k.blind then nil else preyOf(w)
		if w.k.blind and w.felt then
			-- where it last felt you, which needn't be where you are. It takes in most of what's in front of it
			local d = (w.felt - w.pos) * FLAT
			if w.t < w.strikeAt then
				faceTo = unit(d)
				if w.t > w.strikeAt - 0.16 and d.Magnitude > 4.4 then
					w.slide = d.Unit * 6
				end
			elseif not w.struck then
				w.struck = true
				for _, q in Brain.players() do
					local o = (q.pos - w.pos) * FLAT
					if q.alive and o.Magnitude < w.k.reach + 0.7 and math.abs(q.pos.Y - w.pos.Y) < 5 and w.face:Dot(unit(o)) > 0.05 and (q.cell == w.cell or clear(w.pos + Vector3.new(0, 4, 0), q.pos + Vector3.new(0, 1, 0))) then
						w.felt, w.feltAt, w.prey = q.pos, clock, q.player
						Brain.hurt(q.player, w, w.k.damage * Brain.aggression * Brain.harm, w.pos)
					end
				end
			end
		elseif p then
			local d = (p.pos - w.pos) * FLAT
			if w.t < w.strikeAt then
				faceTo = unit(d)
				-- throws itself forward at the end of the wind-up
				if w.t > w.strikeAt - 0.16 and d.Magnitude > 2.4 then
					w.slide = d.Unit * (if w.kind == "fresh" or w.kind == "climber" then 13 else 7)
				end
			end
			if not w.struck and w.t >= w.strikeAt then
				w.struck = true
				if d.Magnitude < w.k.reach + 1 - 0.5 * Brain.useless(w) and math.abs(p.pos.Y - w.pos.Y) < 5.4 and w.face:Dot(unit(d)) > 0.2 and (p.cell == w.cell or clear(w.pos + Vector3.new(0, 4, 0), p.pos + Vector3.new(0, 1, 0))) then
					Brain.hurt(p.player, w, w.k.damage * Moves.ARMS[Brain.useless(w) + 1] * Brain.aggression * Brain.harm, w.pos)
				else
					w.missed = true
				end
			end
		end
		if w.t > w.strikeAt + w.k.rest * (if w.missed and clubbed(w) then 2.4 else 1) then -- (it goes right round after them)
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
				local gone = Openings.bash(o, w.k.bash * Moves.LEAN[Brain.useless(w) + 1] * rng:NextNumber(0.8, 1.2), w.pos)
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
		if w.t > (if w.kind == "doorman" then 3.95 elseif w.kind == "crusted" then 3.7 elseif w.kind == "resident" then 2.9 elseif w.k.lives then 0.5 else 1.8) * (if quick(w) then Lessons.QUICK else 1) then
			w.shock = 0
			w.shaky = if quick(w) then clock + 4 else -1
			become(w, if w.prey then "hunt" else "curious", if w.prey then "hunt" else "curious")
			w.burst = 0.5
		end
	end
	if clock < awe and (s == "wander" or s == "curious") and not (w.shift or w.light) then
		speed = 0
	end
	if speed > 0 and (w.legs[w.leg] ~= nil) then
		walk(w, dt, speed * (1 - (if w.lame then 0.6 else 0.35) * w.limp) * (1 - 0.5 * math.min(1, w.wet / CHEST)))
	elseif w.state ~= "charge" then
		w.vel *= math.exp(-dt * 9)
	end
	-- nobody walks through anybody: it can get in your face, never inside it
	if s ~= "down" and s ~= "rise" and s ~= "charge" and s ~= "root" and s ~= "hold" and not w.passing then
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
	if s == "hold" then
		-- wherever whoever it's got hold of goes (Lodgers), and as fast
		w.slide, w.real = Vector3.zero, w.vel
		ears(w)
		return
	end
	-- knocked about. Something reeling backward has nothing to stop itself with
	local thrown = w.slide
	w.slide *= math.exp(-dt * (if w.fall then 1 elseif s == "stagger" then 4.5 else 6.5))
	local move = (w.vel + w.slide) * dt
	local r = w.k.radius
	local floor: number? = nil
	if move.Magnitude > 1e-4 or w.passing then
		local p = w.pos + move
		if not w.passing then
			if clock > w.over then
				p = Footing.clear(p, w.vel, w.cell, math.min(r, 1.05), w.k.tall) -- the widest of them shoulders furniture aside
			end
			for _, o in Brain.all do
				if o ~= w and not o.dead and o.cell == w.cell and not o.passing and not o.k.low and not (clock < w.slim and w.id < o.id) and not (o.led and o.led.flock and o.led.flock.leader == w) then
					local d = (p - o.pos) * FLAT
					local need = r + o.k.radius + 0.35
					local m = d.Magnitude
					if m < need and m > 0.01 then
						p += d / m * (need - m) * math.min(1, dt * 8)
					end
				end
			end
			p = Footing.confine(p, w.cell, r)
			if w.cell == 0 and not w.fall then
				local ok, y = may(w, p, thrown.Magnitude)
				if not ok then
					-- along it, then
					local a, b = Vector3.new(p.X, p.Y, w.pos.Z), Vector3.new(w.pos.X, p.Y, p.Z)
					if math.abs(p.X - w.pos.X) < math.abs(p.Z - w.pos.Z) then
						a, b = b, a
					end
					ok, y = may(w, a, 0)
					p = a
					if not ok then
						ok, y = may(w, b, 0)
						p = b
					end
				end
				if ok then
					floor = y
				else
					p = w.pos
				end
			end
		end
		w.pos = Vector3.new(p.X, w.pos.Y, p.Z)
	end
	local y = floor or Footing.height(w.pos)
	w.wet = if w.cell == 0 then Footing.deep(w.pos, y) else 0
	if w.fall or (w.cell == 0 and not w.passing and w.pos.Y - y > DROP) then
		plunge(w, y, dt)
	else
		w.pos += Vector3.new(0, (y - w.pos.Y) * math.min(1, dt * 9), 0)
		if w.wet > 4.9 then
			sink(w) -- it's come up over its head
		end
	end
	if w.dead then
		return
	end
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
			if (w.pos - w.stuckAt).Magnitude >= speed * 0.35 then
				w.tries = 0
			else
				w.tries += 1
				if w.tries > 3 and (s == "wander" or s == "curious" or s == "hunt" and w.seen > 1.5 and not w.k.blind) then
					arrive(w) -- as near as it's going to get
					w.tries = 0
				elseif w.target then
					w.over = clock + 1.8 -- over the top of it, then
					w.passing = false
					w.cell = Nav.near(w.pos)
					go(w, w.target)
					-- and if it's a doorway, with two of them in it and neither giving way: past whoever came after it
					local leg, after = w.legs[w.leg], w.legs[w.leg + 1]
					if w.tries > 1 and (leg and leg.way or after and after.way) then
						w.slim = clock + 1.8
					end
				end
			end
			w.stuck, w.stuckAt = 0, w.pos
		end
	end
	if w.state == "charge" and w.t > TELL + 0.3 then
		w.blocked = if ((w.pos - began) * FLAT):Dot(w.heading) < w.vel.Magnitude * dt * 0.4 then w.blocked + dt else 0
		if w.blocked > 0.03 then
			crash(w)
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
	local quickest = if w.k.tall then 34 else 26
	if w.borne then
		went += w.borne -- (Lunge moves these about itself)
	end
	w.real = w.real:Lerp(if went.Magnitude > quickest then went.Unit * quickest else went, math.min(1, dt * 14))
	ears(w)
end

-- How long it stops where it's fallen. A head like that takes some lifting; and some of them have learnt not to lie there
local function lies(w: Infected, lo: number, hi: number): number
	return (rng:NextNumber(lo, hi) + (if w.kind ~= "crusted" and Plates.top(w.plates) > 0 then 1.1 else 0)) * (if quick(w) then 0.4 else 1)
end

-- A blow has landed. push is studs a second for a body of mass 1. Returns what became of it.
function Brain.struck(w: Infected, where: string, damage: number, push: Vector3, impact: number, by: Player?, how: string?): string
	if by and w.companion then return "safe" end
	if w.dead then
		return "dead"
	end
	if w.led and w.led.flock and how ~= "quiet" and how ~= "fire" and how ~= "arrow" then
		w.led.flock.hit = true
	end
	rouse(w, by)
	local own, settled = Brain.blows[w.kind], nil :: string?
	if own then
		damage, impact, settled = own(w, where, damage, impact, by)
	end
	w.hp -= damage
	w.shock += impact
	w.slide += push * FLAT / (MASS[w.kind] or 1) * 0.55
	if not own and (where == "legL" or where == "legR") then
		w.limp = math.min(1, w.limp + damage / w.k.hp * 1.4)
		w.shock += impact * 0.5
		if w.limp >= Moves.LAME and not w.lame and Moves.ordinary(w.kind) then
			w.shock = math.max(w.shock, w.k.poise + 1) -- that leg won't hold it
		end
	end
	if not own and not w.k.blind and not w.k.low and (where == "armL" or where == "armR") then
		local k = if where == "armL" then 1 else 2
		w.arms[k] = math.min(1, w.arms[k] + damage / (w.k.hp * Moves.ARM))
	end
	if by then
		w.prey, w.sure, w.seen = by, 1, 0
	end
	if w.k.blind then
		-- its hands are all it has. Hit those, and for a while it hasn't even them
		if where == "armL" or where == "armR" then
			w.numb, w.felt, w.prey = clock + 4, nil, nil
			w.shock = math.max(w.shock, w.k.poise * 0.5)
		elseif clock >= w.numb then
			local p = preyOf(w)
			w.felt, w.feltAt, w.pokes, w.vague = if p then p.pos else w.felt, clock, 2, 0.4
		end
	end
	local fate = "hurt"
	if w.hp <= 0 then
		die(w, where, by, how or (if by then "struck" else nil), (w.state == "down" or w.state == "rise") and not w.k.low)
		fate = "dead"
	elseif settled then
		fate = settled
	elseif w.aloft then
		-- there's nothing up there to stagger about on. It's holding on, or it isn't
		w.slide = Vector3.zero
		if w.shock > w.k.poise then
			Brain.loose(w, push)
			w.burst = lies(w, 1.7, 3.2)
			fate = "down"
		end
	elseif w.k.low then
		-- it's down already. What a blow can do is make it let go
		if w.state ~= "still" and (damage >= 20 or w.shock > w.k.poise) then
			w.shock, w.t, w.burst = 0, 0, 1
			become(w, "stagger", "hunt")
			fate = "stagger"
		end
	elseif w.k.firm then
		if w.shock > w.k.poise * 0.38 and w.state ~= "root" and w.state ~= "stalk" then
			w.t, w.shock = 0, w.shock * 0.4
			become(w, "stagger", "hunt")
			w.burst = 0.75
			fate = "stagger"
		end
	elseif w.state == "down" or w.state == "rise" then
		w.state, w.t = "down", 0
		w.burst = lies(w, 1, 2)
		fate = "down"
	elseif w.shock > w.k.poise then
		w.shock = 0
		settle(w)
		become(w, "down")
		w.t = 0
		w.burst = lies(w, 1.7, 3.2)
		fate = "down"
	elseif w.shock > w.k.poise * 0.38 and w.state ~= "climb" and w.state ~= "knock" then
		w.t = 0
		settle(w)
		become(w, "stagger", if w.prey then "hunt" else nil)
		w.burst = 0.35 + 0.5 * math.min(1, w.shock / w.k.poise)
		w.way = nil
		fate = "stagger"
	end
	if fate == "down" and not own and (where == "legL" or where == "legR") then
		-- down on that leg, and it's never the same on it after
		w.lame, w.limp = true, math.max(w.limp, 0.85)
	end
	return fate
end

-- It's lost its grip. (There's nothing under it, and `step` sees to the rest)
function Brain.loose(w: Infected, way: Vector3)
	if not w.aloft then
		return
	end
	w.aloft, w.perch, w.shock = nil, nil, 0
	w.vel, w.slide = Vector3.zero, unit(way) * 6
	w.legs, w.leg, w.target, w.way = {}, 1, nil, nil
	w.stuck, w.stuckAt = 0, w.pos
	become(w, "down", "hunt")
	w.t = 0
end

-- Something's got hold of it. It stops whatever it was about, and stands there
function Brain.pin(w: Infected)
	if w.aloft then
		return
	end
	rouse(w)
	settle(w)
	w.way, w.legs, w.leg, w.target, w.vel = nil, {}, 1, nil, Vector3.zero
	become(w, "curious", "hunt")
	w.t, w.burst = 0, math.huge
end

-- Its arm's been knocked aside, and the rest of it has gone after. For that long there's nothing it can do about anything
function Brain.open(w: Infected, secs: number, way: Vector3)
	if w.dead or w.aloft or w.k.low or w.state == "down" or w.state == "rise" then
		return
	end
	rouse(w)
	settle(w)
	w.struck, w.missed = true, false
	w.way, w.legs, w.leg, w.target, w.vel = nil, {}, 1, nil, Vector3.zero
	become(w, "stagger", "hunt")
	w.t, w.burst, w.reeling = 0, secs, clock + secs
	w.cool = math.max(w.cool, secs)
	w.slide += way * FLAT * 8 / (MASS[w.kind] or 1)
end
-- Has it no idea there's anybody there?
function Brain.unaware(w: Infected): boolean
	return not w.dead and not w.fall and not w.passing and not w.companion and w.sure < Moves.WARY and w.reeling == nil
		and (w.state == "still" or w.state == "wander" or w.state == "curious" or w.state == "work" or (w.state == "stalk" and (w.led ~= nil or w.kind == "bellwether")))
end

-- Somebody's got an arm round it. secs: how long it is before it gets out of that, if nothing worse happens to it first
function Brain.grab(w: Infected, by: Player, secs: number)
	if w.aloft then
		return
	end
	rouse(w)
	settle(w)
	w.struck, w.missed = true, false
	w.way, w.legs, w.leg, w.target, w.vel, w.shift = nil, {}, 1, nil, Vector3.zero, nil
	become(w, "stagger", "curious")
	w.t, w.burst, w.cool = 0, secs, math.max(w.cool, secs)
	w.prey, w.sure, w.seen, w.look_ = by, 1, 0, nil
end

-- Whatever's just happened to it has stopped it in its tracks, for a moment
function Brain.reel(w: Infected, secs: number)
	if w.dead or w.aloft or w.k.low or w.state == "down" or w.state == "rise" then
		return
	end
	rouse(w)
	settle(w)
	w.struck, w.missed = true, false
	become(w, "stagger", "hunt")
	w.t, w.burst = 0, secs
end

-- It's burning, or as good as. True if that was the last of it
function Brain.scorch(w: Infected, much: number, by: Player?): boolean
	if not w.led then
		rouse(w) -- (and if it's behind a bell, it goes on walking)
	end
	w.hp -= much
	if w.hp <= 0 then
		die(w, "chest", by, "fire", false)
		return true
	elseif not w.aloft and (w.state == "still" or w.state == "root") then
		w.shift = nil
		become(w, "curious", "curious")
		w.t, w.burst = 0, 1
	end
	return false
end

-- How many of its arms are no use to it now
function Brain.useless(w: Infected): number
	return (if w.arms[1] >= 1 then 1 else 0) + (if w.arms[2] >= 1 then 1 else 0)
end

-- Is it still? spend: and that's it over with, if so
function Brain.wide(w: Infected, spend: boolean): boolean
	local is = clock < (w.reeling or -1)
	if is and spend then
		w.reeling = nil
	end
	return is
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
-- The more a Crusted has growing on it the less it can do to stay up; only don't try it from in front once it's running.
local LUCK: { [string]: number } = { fresh = 0.42, dowser = 0.46, resident = 0.2, crusted = 0.16, lodger = 0.7, searcher = 0.36, repeater = 0.55, climber = 0.42, bellwether = 0.24, doorman = 0 }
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
	if w.kind == "crusted" then
		c += 0.07 * Plates.top(w.plates)
	else
		c += 0.17 * Plates.top(w.plates) -- (and the others never had the neck for it)
		if w.k.heavy then
			c -= 0.16 -- it's all at the bottom of that one
		end
	end
	if clock < w.shaky then
		c += 0.5
	end
	local from = w.face:Dot(d) -- 1: pushed the way it's already facing
	c += if from > 0.5 then 0.3 elseif from > -0.35 then 0.15 else 0
	if w.state == "stagger" then
		c += 0.24
	elseif w.state == "charge" then
		c += 0.45
	elseif w.vel.Magnitude > 8 then
		c += 0.16
	elseif w.state == "attack" then
		c += 0.1
	end
	return (c + 0.3 * w.limp) * (0.3 + 0.7 * k)
end

-- Two hands in the chest. It always gives ground and always loses what it was doing. Whether it keeps its feet is a matter
-- of luck, and see above for that.
-- A falling trunk can flatten even a braced infected. The Wendigo
-- only loses its footing and never takes damage from this impact.
function Brain.topple(w: Infected, way: Vector3)
	rouse(w)
	if w.aloft then
		Brain.loose(w, way)
		w.burst = 2.8
		return
	end
	w.pinned = nil
	local stagger=w.kind=="wendigo"
	settle(w)
	w.slide,w.vel,w.shock=way*7, Vector3.zero,0
	w.way,w.legs,w.leg,w.target=nil,{},1,nil
	become(w,if stagger then "stagger" else "down","hunt")
	w.t,w.burst=0,if stagger then 1.2 else 2.8
end

function Brain.shoved(w: Infected, way: Vector3, much: number, luck: number, by: Player?): string
	if by and w.companion then return "safe" end
	if w.dead then
		return "dead"
	end
	rouse(w, by)
	if by then
		w.prey, w.sure, w.seen = by, 1, 0
	end
	local d = unit(way)
	local mass = MASS[w.kind] or 1
	if w.k.low then
		return "held"
	elseif w.k.firm or w.aloft then
		return "held"
	elseif w.kind == "doorman" or (w.state == "charge" and w.heading:Dot(d) < -0.45) then
		w.slide += d * (SHOVE * much / mass) * (if w.kind == "doorman" then 1 else 0.3)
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
		w.burst = lies(w, 1.7, 2.9)
		return "down"
	end
	w.state, w.mood, w.thrown, w.pinned = "stagger", "hunt", 0, nil
	w.burst = (if w.kind == "resident" or w.kind == "crusted" then 0.95 else 0.72) + 0.25 * much
	w.cool = math.max(w.cool, 0.3)
	return "stagger"
end

local MOODS: { [string]: number } = { idle = 1, curious = 2, hunt = 3, attack = 4, bash = 5, charge = 6, work = 7, root = 8, stalk = 9, creep = 10, froze = 11, rear = 12, clutch = 13, loom = 14, cower = 15 } -- (there's no room for a sixteenth: four bits each)
local STATES: { [string]: number } = { still = 1, root = 1, stalk = 2, wander = 2, curious = 3, hunt = 4, attack = 5, bash = 6, climb = 7, knock = 8, stagger = 9, down = 10, rise = 11, dead = 12, charge = 13, work = 14, hold = 15 }
local send = 0

-- One of them, for one frame
local function live(w: Infected, dt: number)
	local own = Brain.own[w.kind]
	if own then
		own(w, dt)
		return
	elseif w.aloft then
		w.aloft(w, dt)
		return
	end
	w.think -= dt
	if w.pinned then
		w.think = 0
	elseif w.think <= 0 then
		local mind = Brain.minds[w.kind]
		local every = if mind then 0.07 else 0.16
		w.think += every
		if w.state ~= "down" and w.state ~= "rise" and w.state ~= "stagger" and w.state ~= "charge" then
			if mind then
				mind(w, every)
			elseif w.k.blind then
				grope(w, every)
			else
				think(w, every)
			end
		end
	end
	step(w, dt)
end

local MOST = 50 -- in one packet: anything over 900 bytes is thrown away on the way

function Brain.step(dt: number)
	clock += dt
	Footing.tide()
	for _ = 1, math.min(2, #pupils) do
		relearn(table.remove(pupils) :: Infected)
	end
	for _, s in Openings.all do
		s.crowd = 0
	end
	for _, w in Brain.all do
		if w.way and w.state == "bash" then
			w.way.crowd += 1
		end
	end
	for _, w in Brain.all do
		if Brain.still then
			w.real = Vector3.zero
		elseif not w.dead then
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
				local v, fine = w.real, Net.fine(w.kind)
				buffer.writei8(b, o + 8, math.clamp(math.round(v.X * fine), -127, 127))
				buffer.writei8(b, o + 9, math.clamp(math.round(v.Z * fine), -127, 127))
				buffer.writeu8(b, o + 10, math.round((math.atan2(w.face.X, w.face.Z) / (2 * math.pi) % 1) * 255))
				buffer.writeu8(b, o + 11, (MOODS[w.mood] or 1) * 16 + (STATES[w.state] or 2))
				-- what it's looking at, as a direction
				local d = if w.look_ then w.look_ - w.pos - Vector3.new(0, 5, 0) else w.face
				buffer.writeu8(b, o + 12, math.round((math.atan2(d.X, d.Z) / (2 * math.pi) % 1) * 255))
				buffer.writeu8(b, o + 13, (if w.look_ and not w.k.blind then 1 else 0) + (if w.dark then 2 else 0) + (if w.arms[1] >= 1 then 4 else 0) + (if w.arms[2] >= 1 then 8 else 0) + w.beat * 16)
				buffer.writeu8(b, o + 14, math.round(math.clamp(w.hp / w.k.hp, 0, 1) * 255))
				buffer.writeu8(b, o + 15, math.round(w.limp * 255))
			end
			Net.Herd:FireAllClients(b)
		end
	end
end

-- To the line, for so many seconds, if it's in any state to go. bed: where it was lying in wait, and will again
function Brain.work(w: Infected, at: Vector3, face: Vector3, secs: number, bed: Bed?): boolean
	local s = w.state
	if w.dead or w.called or w.led or w.k.blind or w.k.apart or w.kind == "doorman" or w.fall or not (s == "still" or s == "wander" or s == "curious" or s == "bash" or (s == "hunt" and w.seen > 1.5)) then
		return false
	end
	settle(w)
	w.shift = { at = at, face = face, till = clock + secs, bed = bed, home = w.pos, off = false }
	w.prey, w.sure, w.interest, w.look_, w.way, w.leave = nil, 0, 0, nil, nil, false
	w.target, w.legs, w.leg, w.repath = nil, {}, 1, 9
	become(w, "wander", "idle")
	return true
end

-- What it came for has stopped, and so does it, right where it is, as if somebody had switched it off. A sound will start
-- it up again, or the sight of you close to. False if it's too busy to have noticed
function Brain.lull(w: Infected): boolean
	local s = w.state
	if w.dead or w.fall or not (s == "hunt" or s == "wander" or s == "curious" or s == "bash") or (s == "hunt" and w.cell == 0 and w.wet > 1.5) then
		return false
	end
	settle(w)
	w.prey, w.sure, w.seen, w.interest, w.look_, w.way = nil, 0, 99, 0, nil, nil
	w.target, w.legs, w.leg, w.aside = nil, {}, 1, nil
	become(w, "still", "idle")
	return true
end

-- The horn. Dowsers go by what comes up through the ground, and that's all in the air; and the Doorman's only ever come for
-- the one house. Is this one that goes? (called: where it goes to)
function Brain.heeds(w: Infected): boolean
	return not (w.dead or w.called or w.roused or w.k.blind or (w.k.apart and not w.k.ears) or w.k.tame or w.post or w.aloft or w.kind == "doorman")
end

-- That's the end of it. Where it is, it stands
function Brain.release(w: Infected)
	if w.called then
		w.called = nil
		w.t, w.burst = 0, rng:NextNumber(2, 4)
		if not w.dead and w.state == "curious" then
			settle(w)
			w.target, w.legs, w.leg, w.home, w.tries = nil, {}, 1, w.pos, 0
		end
	end
end

-- A red light. Can it see it from there, and has it anything it would sooner be doing? True if it's going
function Brain.show(w: Infected, l: Light, reach:number?): boolean
	local s = w.state
	if w.dead or w.called or w.led or w.k.blind or w.k.apart or w.post or w.shift or w.leave or w.fall or w.light or not (s == "hunt" or s == "wander" or s == "curious" or s == "bash" or s == "still") then
		return false
	end
	local far = ((l.at - w.pos) * FLAT).Magnitude
	if far > (reach or (if s == "still" then 26 else 48 + w.k.sight * 0.7 + 34 * Brain.dark)) or not clear(w.pos + Vector3.new(0, 5.2, 0), l.at + Vector3.new(0, 0.8, 0)) then
		return false
	end
	if s == "hunt" and w.prey and w.seen < 1.5 then
		-- it's got you, and it isn't giving you up for one that's in your own hand. One that's come down beside it, though
		local p = preyOf(w)
		local off = if p then ((p.pos - w.pos) * FLAT).Magnitude else 99
		if l.held or clock < w.torn or off < 7 or far > off + 7 or rng:NextNumber() > (if w.kind == "fresh" then 0.6 else 0.42) then
			return false
		end
	end
	settle(w)
	w.light, w.prey, w.sure, w.seen, w.way = l, nil, 0, 99, nil
	w.target, w.legs, w.leg, w.look_, w.tries = nil, {}, 1, l.at, 0
	become(w, "curious", "curious")
	-- its head comes round first
	w.t, w.burst, w.repath = 0, rng:NextNumber(0.25, 1.1), 9
	return true
end

-- Thunder. Every one of them that isn't after somebody stops dead, wherever it is, and lifts its head
function Brain.hush(secs: number)
	awe = math.max(awe, clock + secs)
end

-- Something that loud: every head comes round to it, and then goes back
function Brain.heed(w: Infected, at: Vector3)
	if w.dead or w.called or w.led or w.k.blind or w.k.apart or w.post or w.shift or w.leave or w.siege or (w.state ~= "wander" and w.state ~= "curious") then
		return
	end
	settle(w)
	w.look_, w.target, w.legs, w.leg = at, nil, {}, 1
	become(w, "curious", "curious")
	w.t, w.burst = 0, rng:NextNumber(2.5, 5)
end

-- From outside: nothing lying on the floor can be talked onto its feet
function Brain.become(w: Infected, state: string, mood: string?)
	if not w.dead and w.state ~= "down" and w.state ~= "rise" then
		become(w, state, mood)
	end
end
Brain.hash = Hash

return Brain
