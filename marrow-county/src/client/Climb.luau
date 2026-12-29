--!strict
--!optimize 2
-- Climbers, from where you are. There's a tree, and there's a bit of it that moved. If you've an axe in it when you find
-- that out, you've about as long as it takes a pine to go over.
--
-- The server says which tree, and where it's got to. How it holds on is in shared Climber; once it's down it walks like
-- anybody, and Herd has it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Climber = require(Shared:WaitForChild("Climber"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)

-- as much of one of Herd's as there's any call for here
type One = {
	id: number, pos: Vector3, vel: Vector3, yaw: number, stare: number?, mood: string, seed: number, jaw: number, dist: number, level: number, down: boolean, dead: boolean, w: Walker.Walker,
}
export type Hold = {
	one: One, body: Climber.Body,
	mode: string?, t: number, -- up, coil, leap, land; nil, and it's on its feet
	kind: string, k: number, foot: CFrame, crown: BasePart?, -- the tree
	high: number, rise: number, way: number, -- how far up, how fast it's going there, and which way its head is
	from: Vector3, to: Vector3, hop: number, secs: number, face: Vector3, -- the jump
	scrape: number, -- how long since you last heard it
	was: { CFrame }?, off: number, -- how it was holding itself a moment ago (from where it was), and how long since
}

local Climb = {
	all = {} :: { [Hold]: boolean },
	came = -99, -- when one last came down near you
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BARK = Color3.fromRGB(74, 58, 44)
local clamp, min, max, abs, sin, cos, pi = math.clamp, math.min, math.max, math.abs, math.sin, math.cos, math.pi
local random = math.random

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function heading(yaw: number): Vector3
	return Vector3.new(sin(yaw), 0, cos(yaw))
end

function Climb.new(o: One): Hold
	local g: Hold = {
		one = o, body = Climber.new(o.w.rig, o.seed % 9973), mode = nil, t = 0, kind = "pine1", k = 1, foot = CFrame.identity, crown = nil,
		high = 0, rise = 0, way = 0, from = o.pos, to = o.pos, hop = 0, secs = 1, face = heading(o.yaw), scrape = 0, was = nil, off = 0,
	}
	Climb.all[g] = true
	return g
end

function Climb.gone(g: Hold)
	Climb.all[g] = nil
end

-- Up there, and nobody's done anything about it yet
function Climb.hid(g: Hold): boolean
	local o = g.one
	return g.mode == "up" and not o.dead and not o.down
end

-- Off the ground, however it comes to be
function Climb.aloft(g: Hold): boolean
	return g.mode ~= nil
end

-- The tree goes to and fro a little, and it goes with it
local function foot(g: Hold): CFrame
	local c = g.crown
	return if c and c.Parent then c.CFrame * CFrame.new(0, -c.Size.Y / 2, 0) else g.foot
end

-- From this into the next thing it does, without a jerk
local function keep(g: Hold)
	local o = g.one
	local list = {}
	for i, cf in o.w.rig.world do
		list[i] = cf - o.pos
	end
	g.was, g.off = list, 0
end

-- (once whatever it does next has been worked out)
function Climb.ease(g: Hold, dt: number)
	local was = g.was
	if not was then
		return
	end
	g.off += dt
	local u = smooth(g.off / Climber.BLEND)
	if u >= 1 or g.one.w.pts then
		g.was = nil
		return
	end
	local rig = g.one.w.rig
	local to, at = table.clone(rig.world), g.one.pos
	for i, cf in was do
		Rig.put(rig, i, (cf + at):Lerp(to[i], u))
	end
end

-- What the server's said ------------------------------------------------------------------------------------------------------

-- It's on that tree
function Climb.perch(g: Hold, kind: string, base: CFrame, k: number, crown: any, at: Vector3?)
	local o = g.one
	if not Climber.climbs(kind) then
		return
	end
	g.kind, g.k, g.foot = kind, k, base
	g.crown = if typeof(crown) == "Instance" and crown:IsA("BasePart") then crown else nil
	g.mode, g.t = "up", 0
	g.high, g.rise, g.way = Climber.find(kind, k, base:PointToObjectSpace(at or o.pos)), 0, 0
	if o.level < 4 and o.dist < 120 and o.w.pose.Pelvis then
		keep(g)
	end
	g.body.mode = "" -- (wherever its hands were, they're somewhere else now)
end

-- It's about to be off it
function Climb.coil(g: Hold)
	local o = g.one
	if g.mode ~= "up" then
		return
	end
	g.mode, g.t = "coil", 0
	Ear.play("TwigSnap", o.pos + UP * 3, { vol = 0.8 })
	Ear.play("LodgerJoint", o.pos + UP * 3, { vol = 0.7, hush = true })
	if o.dist < 80 then
		Fx.bits(o.pos + UP * 2, -UP, 9, 7, 0.9, Vector3.new(0.24, 0.04, 0.16), BARK, Enum.Material.Wood)
	end
end

-- And it is
function Climb.spring(g: Hold, from: Vector3, to: Vector3, hop: number, secs: number)
	local o = g.one
	local way = (to - from) * FLAT
	g.mode, g.t = "leap", 0
	g.from, g.to, g.hop, g.secs = from, to, hop, max(secs, 0.1)
	g.face = if way.Magnitude > 0.1 then way.Unit else heading(o.yaw)
	Ear.play("BarkGrip", from + UP * 3, { vol = 1 })
	Ear.play("Thicket", from + UP * 3, { vol = 1 })
	if o.dist < 80 then
		Fx.bits(from + UP * 1.5, -UP, 12, 9, 0.9, Vector3.new(0.28, 0.04, 0.18), BARK, Enum.Material.Wood)
	end
end

local function landed(g: Hold)
	local o = g.one
	g.mode, g.t = "land", 0
	local hit = Body.cast(g.to + UP * 1.5, -UP * 3)
	local s = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
	Ear.play("Land", g.to, { vol = 1.3, pitch = 0.9 })
	Ear.play(s.step, g.to, { vol = 1.2, pitch = 0.8 })
	Fx.dust(g.to + UP * 0.2, UP, s.dust, 1.2, 1)
	local far = (g.to - Body.feet).Magnitude
	if far < 26 then
		local k = 1 - far / 26
		Body.jolt((random() - 0.5) * 0.9 * k, 0, (random() - 0.5) * 0.7 * k)
		Haptics.play("land", 0.3 + 0.7 * k)
	end
	if far < 60 then
		Climb.came = os.clock()
	end
	o.w.upset = 0
end

-- The rest of the game knows a body by these
local function tell(g: Hold, at: Vector3, v: Vector3)
	local w = g.one.w
	local world, ix = w.rig.world, w.rig.index
	w.pose.Pelvis, w.pose.Chest, w.pose.Head = world[ix.Pelvis], world[ix.Chest], world[ix.Head]
	w.x, w.v = at * FLAT, v
	w.feet[1].at, w.feet[2].at = at, at
end

-- On its feet, where it is, and Walker's from now on
local function stand(g: Hold)
	local o = g.one
	local w = o.w
	local at, face = o.pos, heading(o.yaw)
	keep(g)
	g.mode = nil
	w.yaw, w.turn = math.atan2(-face.X, -face.Z), 0
	local right = Vector3.new(cos(w.yaw), 0, -sin(w.yaw))
	w.x, w.v, w.r, w.rv = at * FLAT, o.vel * FLAT, at * FLAT, o.vel * FLAT
	w.d, w.dv, w.q = Vector3.zero, Vector3.zero, Vector3.zero
	for i, f in w.feet do
		local p = at + right * (w.t.width / 2 * (if i == 1 then -1 else 1))
		local y = w.ground(p + UP * 1.5, 4)
		f.at = if y and abs(y.Y - at.Y) < 1.5 then y else p
		f.normal, f.yaw, f.down, f.left, f.lift, f.roll = UP, w.yaw, true, 0, 0, 0
	end
	w.z, w.vz = at.Y + (w.legA + w.legB + w.ankle) * w.t.crouch, 0
	w.walking = false
	local world, ix = w.rig.world, w.rig.index
	for i, a in w.arms do
		local side = if i == 1 then "L" else "R"
		a.e, a.w = world[ix["LoArm" .. side]].Position, world[ix["Hand" .. side]].Position
		a.pe, a.pw = a.e, a.w
	end
end

-- It's let go, or something's made it. What's left is only a body, and that's a long way up
function Climb.off(g: Hold): boolean
	local o = g.one
	if not g.mode then
		return false
	end
	g.mode, g.was = nil, nil
	if not o.w.pose.Pelvis then
		return false
	end
	o.w.at = o.pos
	return true
end

-- Every frame -----------------------------------------------------------------------------------------------------------------

local function grips(g: Hold, dt: number)
	local o = g.one
	g.scrape += dt
	if o.dist > 90 then
		return
	end
	for _, t in g.body.taps do
		if g.scrape > (if t.hand then 0.15 else 0.3) then
			g.scrape = 0
			Ear.play("BarkGrip", t.at, { vol = (if t.hand then 0.3 else 0.2) + 0.55 * t.hard, pitch = 0.92 + 0.16 * random() })
		end
		-- a bit of it comes away, and it's the only thing out here that's falling straight down
		if o.dist < 60 and random() < 0.25 + 0.5 * t.hard then
			Fx.bits(t.at, -UP, 1, 1.6, 0.8, Vector3.new(0.2, 0.03, 0.14), BARK, Enum.Material.Wood)
		end
	end
end

-- However it's holding on. False: it isn't, and it's Walker's business
function Climb.pose(g: Hold, dt: number): boolean
	local o = g.one
	local w = o.w
	if not g.mode or w.pts then
		return false
	end
	g.t += dt
	if g.mode == "coil" and g.t > Climber.CROUCH + 1.2 then
		g.mode = "up" -- (never heard the rest of it)
	elseif g.mode == "leap" and g.t >= g.secs then
		landed(g)
	elseif g.mode == "land" and g.t >= Climber.BEAT then
		stand(g)
		return false
	end
	local mode = g.mode :: string
	local look: Vector3? = nil
	local eye = Body.cf.Position
	if o.stare then
		-- whoever it's looking at; and if that might be you, it's you
		local head = o.pos + UP * 4.4
		local d = (eye - head) * FLAT
		if d.Magnitude < 80 and abs((math.atan2(d.X, d.Z) - o.stare + pi) % (2 * pi) - pi) < 0.4 then
			look = eye
		elseif mode ~= "land" then
			look = head + heading(o.stare) * 20 - UP * max(2, g.high * 0.8)
		end
	end
	if mode == "up" or mode == "coil" then
		local high, round = Climber.find(g.kind, g.k, g.foot:PointToObjectSpace(o.pos))
		if dt > 0 then
			g.rise += (clamp((high - g.high) / dt, -20, 20) - g.rise) * min(1, dt * 9)
		end
		g.high = high
		if mode == "up" then
			-- down's head first. It stops however it was going
			g.way = if g.rise < -1.2 then pi elseif g.rise > 1.2 then 0 else g.way
			if abs(g.rise) > 4 then
				look = nil -- it's busy
			end
		end
		Climber.step(g.body, dt, { mode = mode, base = foot(g), kind = g.kind, k = g.k, high = high, round = round, way = g.way, look = look, jaw = o.jaw, at = nil, u = nil, vel = nil })
		grips(g, dt)
		tell(g, o.pos, Vector3.zero)
	else
		local base = CFrame.lookAlong(g.to, if mode == "land" then heading(o.yaw) else g.face)
		local at, v, u = g.to, Vector3.zero, 1
		if mode == "leap" then
			u = clamp(g.t / g.secs, 0, 1)
			at = Climber.arc(g.from, g.to, g.hop, u)
			v = ((g.to - g.from) + UP * (4 * g.hop * (1 - 2 * u))) / g.secs
		end
		Climber.step(g.body, dt, { mode = mode, base = base, kind = g.kind, k = g.k, high = g.high, round = 0, way = 0, look = look, jaw = if mode == "leap" then 1 else o.jaw, at = at, u = u, vel = v })
		tell(g, at, v)
	end
	Climb.ease(g, dt)
	return true
end

-- What there is to say about it, once it's been and said it itself
function Climb.tips(): { string }
	local t = os.clock() - Climb.came
	return if t > 2.5 and t < 9 then { "climber" } else {}
end

return Climb
