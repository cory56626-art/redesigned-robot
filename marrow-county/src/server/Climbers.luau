--!strict
-- Climbers. From the second day on there's something up one or two of the big trees, near wherever anybody's working, and it
-- isn't hiding very well: it can't keep still. Every few seconds it goes up a bit, or down, or round the side away from
-- you, and that's your chance to see there's somebody up there. Leave the tree alone and it leaves you alone. Cut it down
-- and you've cut down where it lives: it's off it before it's gone over, and it lands next to you. Lose it after that, and
-- it goes up another one. Shoot it out of the tree and it's down there on its back; only wing it, and it comes to see who did.
--
-- Up there it doesn't walk, so none of Brain's walking is any use to it. This moves it, till it's on the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local County = require(Shared.County)
local Climber = require(Shared.Climber)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Copse = require(script.Parent.Copse)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Logging = require(script.Parent.Logging)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- mode: up (on a tree), coil (about to be off it), leap, land; ground, and off (on its way to another one).
-- high, round: where it is on the trunk, and toHigh, toRound where it's going; rest: how long till it can't keep still any longer;
-- side: which side of the tree from you it likes; who: whoever fetched it down; lost: how long since it had any idea of anybody
type Mind = {
	w: Brain.Infected, mode: string, t: number, hp: number,
	tree: Logging.Tree?, foot: CFrame, kind: string, k: number, top: number, bare: number,
	high: number, round: number, toHigh: number, toRound: number, rest: number, side: number, met: { [Player]: boolean },
	who: People.Person?, from: Vector3, to: Vector3, hop: number, secs: number, lost: number, look: number, alone: number,
}

local Climbers = { all = {} :: { [number]: Mind }, most = nil :: number? } -- most: how many there ought to be, if it isn't to go by the day

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local LOOKS = { "resident_logger" }
local LEAST = 9 -- studs of bare trunk it wants to be able to get up, or it isn't worth the climb
local LOW = 7.5 -- and it never comes any further down than that of its own accord
local QUICK = 10.5 -- studs a second, up a tree. You'd not do that on the flat with an axe in your hand for long
local rng = Random.new()
local slow, sown, left, nextOne = 0, -1, 0, 0

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function around(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

-- on their feet, and here long enough to have got their bearings
local function fair(p: People.Person): boolean
	return p.alive and not p.down and not p.ghost and p.deep < 2.4 and People.all[p.player] == p and os.clock() - p.bornAt > 8
end

local function nearest(at: Vector3, within: number): (People.Person?, number)
	local best: People.Person?, far = nil, within
	for _, p in People.list do
		if p.alive and not p.ghost then
			local d = flat(p.pos, at)
			if d < far then
				best, far = p, d
			end
		end
	end
	return best, far
end

-- The trees -------------------------------------------------------------------------------------------------------------------

local function foot(t: Logging.Tree): CFrame
	return t.crown.CFrame * CFrame.new(0, -t.crown.Size.Y / 2, 0)
end

local function taken(t: Logging.Tree): boolean
	for _, m in Climbers.all do
		if m.tree == t then
			return true
		end
	end
	return false
end

-- Whether that's one it'd have
local function suits(t: Logging.Tree): boolean
	if t.day or not Climber.climbs(t.crown.Name) then
		return false
	end
	local _, bare = Climber.reach(t.crown.Name, t.k)
	return bare >= LEAST
end
Climbers.suits = suits

-- The nearest of them to there, or near enough: loose is how many studs' difference it doesn't mind about. off: no nearer to
-- anybody than that
function Climbers.near(at: Vector3, within: number, off: number, loose: number): Logging.Tree?
	local best: Logging.Tree?, least = nil, 1e9
	for _, t in Logging.trees do
		local d = flat(t.root, at)
		if d < within and suits(t) and math.abs(t.root.Y - at.Y) < 26 and not taken(t) then
			d += if loose > 0 then rng:NextNumber(0, loose) else 0
			if d < least and People.clear(t.root) > off then
				best, least = t, d
			end
		end
	end
	return best
end

local function claim(m: Mind, t: Logging.Tree)
	m.tree, m.foot, m.kind, m.k = t, foot(t), t.crown.Name, t.k
	m.top, m.bare = Climber.reach(m.kind, m.k)
end

-- Just off the bark, where it's got to
local function hang(m: Mind)
	local w = m.w
	local at, n = Climber.on(m.kind, m.k, m.high, m.round, Climber.OUT)
	w.pos = m.foot * at
	local out = m.foot:VectorToWorldSpace(n) * FLAT
	w.face = if out.Magnitude > 1e-3 then -out.Unit else w.face
end

-- Up it -----------------------------------------------------------------------------------------------------------------------

-- It can't keep still. Where to next?
local function shift(m: Mind, p: People.Person?, far: number)
	local least, most = math.min(LOW, m.bare), m.bare
	if p and far < 26 then
		least = math.min(most, math.max(least, most * 0.45)) -- (well out of the way of you)
	end
	if p then
		-- round the side of it, where there's a bit of trunk to get behind and the rest of it's sticking out against the sky
		local d = m.foot:PointToObjectSpace(p.pos)
		if rng:NextNumber() < 0.16 then
			m.side = -m.side
		end
		m.toRound = m.round + around(m.round, math.atan2(d.Z, d.X) + m.side * rng:NextNumber(1.05, 1.75))
	else
		m.toRound = m.round + rng:NextNumber(-2, 2)
	end
	-- (up or down, whichever there's more of to go; and never so little it might have been the wind)
	local by = rng:NextNumber(4, 9)
	local above, below = most - m.high, m.high - least
	if above < by and below < by then
		by = math.max(above, below)
	end
	m.toHigh = math.clamp(m.high + (if above >= by and (below < by or rng:NextNumber() < 0.5) then by else -by), least, most)
	m.rest = if p then rng:NextNumber(1.8, 4.6) else rng:NextNumber(4, 10)
end

-- Where to come down: next to them, where they'll see it, on the ground, and not where the tree's going
local function landing(m: Mind, p: People.Person?): Vector3
	local from = m.w.pos
	local under = m.foot.Position
	local goal, rings = under, { 5, 7 }
	if p then
		local d = flat(p.pos, under)
		if d < 27 then
			goal, rings = p.pos, { 6.2, 8 }
		else
			goal, rings = under + ((p.pos - under) * FLAT).Unit * 14, { 0.5, 4 }
		end
	end
	local t = m.tree
	local best: Vector3?, most = nil, -1e9
	for _, r in rings do
		for i = 0, 11 do
			local a = i * math.pi / 6 + rng:NextNumber(0, 0.4)
			local x, z = goal.X + math.cos(a) * r, goal.Z + math.sin(a) * r
			local y = Footing.height(Vector3.new(x, goal.Y + 1.5, z))
			local at = Vector3.new(x, y, z)
			if math.abs(y - goal.Y) > 5 or Nav.cell(at) ~= 0 or Nav.close(x, z, 2) or Footing.deep(at, y) > 2 or (Footing.clear(at, Vector3.zero, 0, 1.1) - at).Magnitude > 0.05 then
				continue
			end
			local score = -0.35 * flat(at, from) - 0.5 * r
			if p then
				score += 3.5 * ((at - p.pos) * FLAT).Unit:Dot((p.gaze * FLAT + p.gaze * 0.01).Unit)
				score -= if Brain.clear(p.eye, at + UP * 2.5) then 0 else 8
			end
			if t and t.day then
				local d = (at - t.root) * FLAT
				local on = d:Dot(t.way)
				score -= if on > -1 and (d - t.way * on).Magnitude < 4 then 9 else 0
			end
			if score > most then
				best, most = at, score
			end
		end
	end
	if best then
		return best
	end
	local out = -m.w.face * 3.4
	return Vector3.new(from.X + out.X, Footing.height(Vector3.new(from.X + out.X, under.Y + 1.5, from.Z + out.Z)), from.Z + out.Z)
end

-- That's done it. Down it comes
local function rouse(m: Mind, p: People.Person?, why: string)
	if m.mode ~= "up" then
		return
	end
	local w = m.w
	m.mode, m.t, m.who = "coil", 0, p
	w.look_ = if p then p.eye else nil
	w.state, w.mood = "stalk", "hunt"
	Net.Tell:FireAllClients("coil", w.id)
	Net.Tell:FireAllClients("voice", w.id, "Alert")
	Noise.emit(w.pos, 74, 0.4, nil, "voice")
	if p then
		Recorder.note(p.player, "climber", why)
	end
end
Climbers.rouse = rouse

local function face(w: Brain.Infected, to: Vector3)
	local d = (to - w.pos) * FLAT
	if d.Magnitude > 0.5 then
		w.face = d.Unit
	end
end

local function aloft(w: Brain.Infected, dt: number)
	local m = Climbers.all[w.id]
	if not m then
		Brain.loose(w, -w.face)
		return
	end
	local was = w.pos
	w.t += dt
	m.t += dt
	w.cool = math.max(0, w.cool - dt)
	w.shock = math.max(0, w.shock - dt * 22)
	w.vel, w.slide = Vector3.zero, Vector3.zero
	if m.mode == "up" then
		if w.hp < m.hp then
			-- that hurt, and it knows which way it came from
			m.hp = w.hp
			local by = if w.prey then People.all[w.prey] else nil
			rouse(m, if by and by.alive then by else (nearest(w.pos, 90)), "it was hurt, up its tree, and it's come down")
			return
		end
		if Brain.horn then
			-- it holds on where it is, and listens
			w.look_, w.prey, w.sure, w.seen = nil, nil, 0, 99
			w.state, w.mood = "root", "root"
			hang(m)
			return
		end
		local p, far = nearest(w.pos, 90)
		w.look_ = if p and far < 75 then p.eye else nil
		w.prey, w.sure, w.seen = nil, 0, 99
		m.rest -= dt
		if p and far < 58 and not m.met[p.player] and m.rest > 0 and fair(p) then
			-- the first it's seen of you: it's off up the tree
			m.met[p.player] = true
			shift(m, p, far)
			m.toHigh = math.min(m.bare, math.max(m.toHigh, m.high + 6))
		elseif m.rest <= 0 then
			shift(m, p, far)
		elseif p and far < 45 then
			-- and it keeps the tree between the two of you, or most of it, whichever way you go round
			local d = m.foot:PointToObjectSpace(p.pos)
			local off = around(math.atan2(d.Z, d.X), m.toRound)
			if math.abs(off) < 0.45 or math.abs(off) > 2.5 then
				m.toRound = m.toRound + around(m.toRound, math.atan2(d.Z, d.X) + m.side * 1.4)
			end
		end
		local up = m.toHigh - m.high
		local _, r = Climber.bole(m.kind, m.k, m.high + Climber.MID)
		local across = (m.toRound - m.round) * r
		local go = math.sqrt(up * up + across * across)
		local moving = go > 0.06
		if moving then
			local by = math.min(go, math.min(QUICK, 2.5 + go * 4) * dt)
			m.high += up / go * by
			m.round += across / go * by / r
		end
		w.state, w.mood = "root", if moving then "creep" else "root"
		hang(m)
	elseif m.mode == "coil" then
		local p = m.who
		w.look_ = if p and p.alive then p.eye else nil
		if m.t >= Climber.CROUCH then
			m.mode, m.t = "leap", 0
			m.from, m.to = w.pos, landing(m, p)
			local far = (m.to - m.from).Magnitude
			m.secs = math.clamp(0.4 + far * 0.017, 0.55, 0.95)
			m.hop = math.clamp(flat(m.from, m.to) * 0.1, 0.8, 2.4)
			w.perch, m.tree = nil, nil
			face(w, m.to)
			Net.Tell:FireAllClients("spring", w.id, m.from, m.to, m.hop, m.secs)
		else
			hang(m)
		end
	elseif m.mode == "leap" then
		local u = math.min(1, m.t / m.secs)
		w.pos = Climber.arc(m.from, m.to, m.hop, u)
		if u >= 1 then
			m.mode, m.t = "land", 0
			w.pos = m.to
			Noise.emit(w.pos + UP, 66, 0.6, nil, "hit")
		end
	elseif m.mode == "land" then
		local p = m.who
		if p and p.alive then
			local d = (p.pos - w.pos) * FLAT
			w.look_ = p.eye
			if d.Magnitude > 0.5 then
				local a, b = math.atan2(w.face.X, w.face.Z), math.atan2(d.X, d.Z)
				a += math.clamp(around(a, b), -w.k.turn * dt, w.k.turn * dt)
				w.face = Vector3.new(math.sin(a), 0, math.cos(a))
			end
		end
		if m.t >= Climber.BEAT then
			-- and it's on its feet
			m.mode, m.lost, m.hp = "ground", 0, w.hp
			w.aloft, w.fall = nil, nil
			w.cell, w.passing = Nav.cell(w.pos), false
			w.stuck, w.stuckAt, w.home, w.think = 0, w.pos, w.pos, 0
			w.legs, w.leg, w.target, w.way = {}, 1, nil, nil
			if p and p.alive then
				w.prey, w.sure, w.seen, w.repath, w.cool = p.player, 1, 0, 9, 0.1
				Brain.become(w, "hunt", "hunt")
			else
				Brain.become(w, "curious", "curious")
				w.burst = 1
			end
		end
	end
	local went = (w.pos - was) * FLAT / math.max(dt, 1 / 240)
	w.real = if went.Magnitude > 26 then went.Unit * 26 else went
end

-- Gets on. round: which side of it; high: how far up, if it's been there a while
local function mount(m: Mind, round: number, high: number)
	local w = m.w
	m.mode, m.t, m.hp, m.who, m.rest, m.alone = "up", 0, w.hp, nil, rng:NextNumber(2, 5), 0
	m.high, m.round, m.toHigh, m.toRound = high, round, high, round
	table.clear(m.met)
	w.legs, w.leg, w.target, w.way, w.passing = {}, 1, nil, nil, false
	w.prey, w.sure, w.look_, w.fall, w.shock = nil, 0, nil, nil, 0
	w.vel, w.slide, w.real = Vector3.zero, Vector3.zero, Vector3.zero
	w.cell, w.wet = 0, 0
	w.state, w.mood, w.t = "root", "root", 0
	w.aloft, w.perch = aloft, { m.kind, m.foot, m.k, (m.tree :: Logging.Tree).crown }
	hang(m)
	Net.Tell:FireAllClients("perch", w.id, m.kind, m.foot, m.k, (m.tree :: Logging.Tree).crown, w.pos)
end

-- On the ground --------------------------------------------------------------------------------------------------------------

-- It isn't staying down here
local function seek(m: Mind): boolean
	local w = m.w
	m.look = 1.2
	local t = Climbers.near(w.pos, 75, 13, 8)
	if not t then
		return false
	end
	claim(m, t)
	local mid, r = Climber.bole(m.kind, m.k, Climber.MID)
	local at = m.foot * mid
	local d = (w.pos - at) * FLAT
	local to = at + (if d.Magnitude > 0.1 then d.Unit else UP:Cross(t.way)) * (r + 1.5)
	m.mode, m.t = "off", 0
	w.look_, w.prey, w.interest = nil, nil, 0
	w.pace = w.k.run * 0.8
	Brain.become(w, "stalk", "hunt")
	Brain.go(w, Vector3.new(to.X, Footing.height(Vector3.new(to.X, w.pos.Y + 2, to.Z)), to.Z))
	return true
end

local function mind(w: Brain.Infected, dt: number)
	local m = Climbers.all[w.id]
	Brain.think(w, dt)
	if not m or w.aloft or w.dead then
		return
	elseif w.called then
		m.mode, m.tree, m.lost = "ground", nil, 0 -- trees are nothing to it either, just now
		return
	end
	m.t += dt
	m.look = math.max(0, m.look - dt)
	m.hp = w.hp
	if m.mode ~= "ground" and m.mode ~= "off" then
		m.mode, m.tree, m.t = "ground", nil, 0 -- it was knocked out of it
	end
	local t = m.tree
	if m.mode == "off" then
		if w.state ~= "stalk" or not t or t.day then
			-- seen somebody, or been hit, or there isn't a tree there now
			m.mode, m.tree = "ground", nil
			if w.state == "stalk" then
				Brain.become(w, "wander", "idle")
				w.target, w.legs, w.leg = nil, {}, 1
			end
			return
		end
		local mid, r = Climber.bole(m.kind, m.k, Climber.MID)
		if flat(w.pos, m.foot * mid) < r + w.k.radius + 1.9 then
			local d = m.foot:PointToObjectSpace(w.pos)
			mount(m, math.atan2(d.Z - mid.Z, d.X - mid.X), 0.3)
			m.toHigh, m.rest = rng:NextNumber(0.55, 1) * m.bare, 3
		elseif not w.target or m.t > 16 then
			m.mode, m.tree, m.look = "ground", nil, 4
			Brain.become(w, "wander", "idle")
			w.target, w.legs, w.leg = nil, {}, 1
		end
		return
	end
	-- it's got no use for the ground once there's nobody on it to go after
	m.lost = if w.state == "wander" or w.state == "curious" then m.lost + dt else 0
	if m.lost > 1.6 and m.look <= 0 and w.sure < 0.3 and not w.passing and not w.fled then
		seek(m)
	end
end

-- Where they are ---------------------------------------------------------------------------------------------------------------

function Climbers.add(t: Logging.Tree, high: number?, round: number?): Brain.Infected
	local w = Brain.spawn("climber", LOOKS[rng:NextInteger(1, #LOOKS)], t.root, nil, "root")
	local m: Mind = {
		w = w, mode = "up", t = 0, hp = w.hp, tree = nil, foot = CFrame.identity, kind = "", k = 1, top = 0, bare = 0, high = 0, round = 0, toHigh = 0, toRound = 0, rest = 0,
		side = if rng:NextNumber() < 0.5 then 1 else -1, met = {}, who = nil, from = w.pos, to = w.pos, hop = 0, secs = 1, lost = 0, look = 0, alone = 0,
	}
	Climbers.all[w.id] = m
	claim(m, t)
	mount(m, round or rng:NextNumber(-math.pi, math.pi), math.clamp(high or rng:NextNumber(math.min(LOW, m.bare), m.bare), 0, m.top))
	return w
end

-- Days there have been before this one. Nobody's met one on the first
local function days(): number
	return if Director.hour >= 5.5 then Director.day - 1 else math.max(0, Director.day - 2)
end

local function woods(p: Vector3): boolean
	local where = Land.country(p)
	return where == "woods" or where == "point" or where == "landing"
end

-- One of the trees somebody might come to next, that nobody's looking at
local function spot(): Logging.Tree?
	local who: { People.Person } = {}
	for _, p in People.list do
		if fair(p) and p.cell == 0 and woods(p.pos) then
			table.insert(who, p)
		end
	end
	if #who == 0 then
		return nil
	end
	local p = who[rng:NextInteger(1, #who)]
	local best: Logging.Tree?, least = nil, 1e9
	for _, t in Logging.trees do
		local d = flat(t.root, p.pos)
		if d > 24 and d < 100 and t.cut == 0 and woods(t.root) and suits(t) then
			d += rng:NextNumber(0, 40)
			if d < least and People.clear(t.root) > 24 then
				local alone = true
				for _, m in Climbers.all do
					alone = alone and flat(m.w.pos, t.root) > 38
				end
				if alone and not Copse.watcher(t.root + UP * 10) then
					best, least = t, d
				end
			end
		end
	end
	return best
end

local function sow(dt: number)
	local since = days()
	local living = 0
	for id, m in Climbers.all do
		local w = m.w
		if w.dead or not Brain.all[id] then
			Climbers.all[id] = nil
			continue
		end
		-- miles from anybody, it's no use to anybody. There'll be one nearer
		m.alone = if m.mode ~= "coil" and m.mode ~= "leap" and People.clear(w.pos) > 170 and not Copse.watcher(w.pos) then m.alone + dt else 0
		if m.alone > 20 then
			Climbers.all[id] = nil
			Brain.remove(w)
			left += 1
		else
			living += 1
		end
	end
	if since ~= sown then
		sown = since
		-- (Ellery's no size: one or two's plenty)
		left = math.max(0, (Climbers.most or (if County.land() ~= "coast" then math.min(since, 2) elseif since < 1 then 0 else math.min(since + 1, 4) + (#People.list - 1) // 2)) - living)
	end
	if left > 0 and Director.began ~= 0 and not Director.calm and os.clock() > nextOne then
		local t = spot()
		if t then
			left -= 1
			nextOne = os.clock() + rng:NextNumber(4, 12)
			Climbers.add(t)
		end
	end
end

function Climbers.start()
	Brain.minds.climber = mind
	-- an axe in its tree. It goes up out of the way, and then it comes down for a look
	Logging.chopped = function(t: Logging.Tree, p: People.Person)
		for _, m in Climbers.all do
			if m.tree == t and m.mode == "up" then
				local much = t.cut / t.cuts
				m.met[p.player] = true
				m.toHigh = math.clamp(if m.toHigh > m.high + 1 then m.high - 4 else m.high + rng:NextNumber(2.5, 5), math.min(LOW, m.bare), m.bare)
				m.toHigh += (math.min(LOW + 1, m.bare) - m.toHigh) * much * 0.6
				m.rest = rng:NextNumber(0.9, 1.7)
			end
		end
	end
	Logging.felled = function(t: Logging.Tree, p: People.Person)
		for _, m in Climbers.all do
			if m.tree == t then
				if m.mode == "up" then
					rouse(m, p, "there was one up that tree, and it's down")
				elseif m.mode == "off" then
					m.look = 0
				end
			end
		end
	end;
	(Brain.killed :: BindableEvent).Event:Connect(function(id: number)
		if Climbers.all[id] then
			Climbers.all[id] = nil
			nextOne = math.max(nextOne, os.clock() + 60)
		end
	end)
end

function Climbers.step(dt: number)
	slow += dt
	if slow > 0.5 and #People.list > 0 then
		sow(slow)
		slow = 0
	end
end

return Climbers
