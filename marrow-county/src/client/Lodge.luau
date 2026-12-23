--!strict
--!optimize 2
-- Lodgers, from where you are. Nearly all of the time there's nothing to see: a wall, and if you put your ear to it, somebody
-- breathing when you do. Then a flap of paper at the foot of it, and fingers on the boards behind you. If it gets to you, the
-- last thing you see is the room, in slices, through somebody else's hands.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Hash = require(Shared:WaitForChild("Hash"))
local Lodger = require(Shared:WaitForChild("Lodger"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Plaster = require(script.Parent.Plaster)
local Sky = require(script.Parent.Sky)

-- as much of one of Herd's as there's any call for here
type One = {
	id: number, pos: Vector3, vel: Vector3, yaw: number, stare: number?, mood: string, state: number, since: number, hitAt: number?, jaw: number, dist: number, down: boolean, dead: boolean, seed: number, w: Walker.Walker, mesh: MeshPart,
}
export type Guest = {
	one: One, body: Lodger.Body,
	place: number, hole: CFrame, -- the wall it's in, or was last in, or is making for
	what: string?, t: number, secs: number, from: number, u: number, -- what it's doing about that; how far out of it it was, and is
	holds: Player?, seen: number, -- whose eyes it's got its hands over; and when you last had it in front of you
	sigh: number, sighs: number, -- when it next lets a breath go, and how many more it's good for
}

local Lodge = {
	all = {} :: { [Guest]: boolean },
	saw = -99, took = -99, went = -99, -- when you last saw one; when one last had hold of you; and when you last saw one go into a wall
	near = 1e9, heard = -99, -- how far off the nearest one's wall is, with it in there; and when you last heard it breathing
	-- where somebody else's head is. Others fills this in
	headOf = nil :: ((p: Player) -> CFrame?)?,
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PEEK = 0.3 -- as far out as it comes to have a look
local clamp, min, max, sin, pi, abs = math.clamp, math.min, math.max, math.sin, math.pi, math.abs
local random = math.random
local clock = 0
local me = Players.LocalPlayer

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function heading(yaw: number): Vector3
	return Vector3.new(sin(yaw), 0, math.cos(yaw))
end

local function ground(from: Vector3, down: number): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, -UP * down, Body.params)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- The wall that's nearest to somewhere, of those with a front to them still
local function nearest(at: Vector3): (number, CFrame?)
	local best, far, cf = 0, 2.5, nil :: CFrame?
	for id, h in Plaster.hatches do
		local d = (h.at.Position - at).Magnitude
		if d < far then
			best, far, cf = id, d, h.at
		end
	end
	return best, cf
end

function Lodge.new(o: One): Guest
	local place, at = nearest(o.pos)
	local face = heading(o.yaw)
	local g: Guest = {
		one = o, body = Lodger.new(o.w.rig, o.seed % 9973, o.pos, face, ground), place = place, hole = at or CFrame.lookAlong(o.pos, face),
		what = nil, t = 0, secs = 0, from = 0, u = 0, holds = nil, seen = -99, sigh = 0, sighs = 0,
	}
	Lodge.all[g] = true
	return g
end

-- In the wall, with the front still on it: there's nothing of it to be drawn, or heard, or pushed against
function Lodge.tucked(g: Guest): boolean
	local o = g.one
	return not o.dead and not o.down and o.w.pts == nil and o.mood == "root" and g.what == nil and Plaster.hatches[g.place] ~= nil
end

-- Out and about, and nothing's to let on that it is: not the birds, not your heart, not your elbow
function Lodge.shy(g: Guest): boolean
	local o = g.one
	return not o.dead and not o.down and g.seen < clock - 4 and (o.mood == "creep" or o.mood == "rear" or o.mood == "root" or o.mood == "clutch" or g.what ~= nil)
end

-- Its hands over your eyes -----------------------------------------------------------------------------------------------------

type Veil = { rig: Rig.Rig, t: number, off: number?, pull: number, grip: number, wrists: { [string]: CFrame }, side: number }
local veil: Veil? = nil

local NAMES = { "Index", "Middle", "Ring", "Pinky" }

local function unveil()
	local v = veil
	if v then
		v.rig.mesh:Destroy()
	end
	veil = nil
	Sky.shut = 0
end

local function cover(seed: number)
	unveil()
	local from = (ReplicatedStorage :: any).Kit.People:FindFirstChild("arms_lodger")
	if not from then
		return
	end
	local mesh = from:Clone() :: MeshPart
	mesh.Name = "arms"
	mesh.Anchored = true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.AudioCanCollide, mesh.CastShadow = false, false, false, false, false
	mesh.Parent = workspace:WaitForChild("World"):WaitForChild("Bodies")
	veil = { rig = Rig.read(mesh), t = 0, off = nil, pull = 0, grip = 0, wrists = {}, side = if seed % 2 == 0 then 1 else -1 }
end

local function blind(dt: number)
	local v = veil
	if not v then
		return
	end
	v.t += dt
	local come = smooth(v.t / 0.19)
	if v.off then
		v.off += dt
		come = 1 - smooth(v.off / 0.26)
		if v.off > 0.26 then
			unveil()
			return
		end
	else
		v.pull += (Caught.progress - v.pull) * min(1, dt * 7)
		v.grip = max(0, v.grip - dt * 2.4)
	end
	local rig = v.rig
	local ix, joints = rig.index, rig.joints
	local cam = Body.cf
	local slip = v.pull * (0.75 + 0.25 * sin(clock * 11)) * (1 - 0.4 * v.grip)
	-- what light there is comes in between the fingers
	Sky.shut = come * (0.85 - 0.35 * slip)
	local chest = cam * CFrame.new(0, -0.87, 1.07)
	rig.mesh.CFrame = chest * rig.home[ix.Chest]:Inverse()
	Rig.carry(rig, ix.Chest)
	for _, side in { "L", "R" } do
		local s = if side == "L" then -1 else 1
		local n = s * v.side -- one hand's a little above the other, and its fingers go between the other's
		local tremble = 0.006 * Hash.wander(clock * 7, 20 + s) + 0.012 * v.grip * Hash.wander(clock * 19, 30 + s)
		local shut = Vector3.new(s * (0.76 + 0.3 * slip), -0.07 + 0.05 * n + tremble - 0.05 * slip, -0.4 + tremble - 0.05 * slip)
		local wide = Vector3.new(s * 1.35, -0.5, -0.1)
		local at = wide:Lerp(shut, come) + Vector3.new(0, 0, -0.3) * sin(come * pi) * (if v.off then 0.5 else 1)
		local y = Vector3.new(-s * (0.93 - 0.3 * slip), 0.1 - 0.05 * n + 0.22 * slip, -0.3 - 0.3 * slip):Lerp(Vector3.new(-s * 0.25, 0.5, -0.8), 1 - come).Unit
		local z = Vector3.new(-s * 0.18, 0.04, 1)
		z = (z - y * z:Dot(y)).Unit
		local wrist = cam * CFrame.fromMatrix(at, y:Cross(z), y, z)
		v.wrists[side] = wrist
		-- the arm goes back past your ear
		Rig.carry(rig, ix["Clav" .. side])
		local up, lo, hand = ix["UpArm" .. side], ix["LoArm" .. side], ix["Hand" .. side]
		local sh = (rig.world[ix["Clav" .. side]] * joints[up].rest).Position
		local fold = cam:VectorToWorldSpace(Vector3.new(s, -0.15, 0.4))
		local elbow, got = Rig.reach(sh, wrist.Position, joints[lo].rest.Position.Magnitude, joints[hand].rest.Position.Magnitude, fold)
		local out = -(elbow - (sh + got) / 2)
		out = if out.Magnitude > 0.03 then out else -fold
		Rig.put(rig, up, Rig.aim(sh, elbow, out))
		local lower = Rig.aim(elbow, got, out)
		local across = lower:VectorToObjectSpace(wrist.XVector)
		Rig.put(rig, lo, lower * CFrame.Angles(0, clamp(math.atan2(-across.Z, across.X), -2, 2) * 0.5, 0))
		Rig.put(rig, hand, CFrame.new(got) * wrist.Rotation)
		for k = 1, 4 do
			local spread = (2.5 - k) * (0.13 + 0.07 * slip) * s
			for j = 1, 3 do
				local bend = (if j == 1 then 0.1 else 0.16) + 0.1 * v.grip + 0.05 * Hash.wander(clock * 1.7, k * 5 + j + s) - 0.1 * slip
				Rig.carry(rig, ix[NAMES[k] .. side .. j], CFrame.Angles(bend, 0, if j == 1 then spread else 0))
			end
		end
		for j = 1, 3 do
			Rig.carry(rig, ix["Thumb" .. side .. j], CFrame.Angles(0.05 + 0.08 * v.grip, 0, if j == 1 then 0.25 * s else 0))
		end
	end
end

local EYES: Caught.Hold = {
	secs = 1.7, label = "ITS HANDS ARE OVER YOUR EYES", tugs = { "Cloth", "LodgerJoint" }, free = "LodgerHiss",
	-- somewhere to get hold of it
	wrist = function(side: string): (Vector3, Vector3)
		local v = veil
		local cf = if v then v.wrists[side] else nil
		local at = cf or Body.cf * CFrame.new(if side == "L" then -0.8 else 0.8, -0.2, -0.5)
		return at.Position - at.YVector * 0.05, at.YVector
	end,
}

-- What the server's told you about it --------------------------------------------------------------------------------------------

-- Something it's doing at a wall: having a look, coming out, going in, coming through
function Lodge.hatch(g: Guest, place: number, what: string, secs: number)
	local o = g.one
	local h = Plaster.hatches[place]
	g.place = place
	if h then
		g.hole = h.at
	end
	if what == "hiss" then
		local at = (g.hole * CFrame.new(0, 3, -1.3)).Position
		Ear.play("LodgerHiss", at, { vol = 1 })
		Ear.play("LodgerJoint", at, { vol = 0.8, delay = 0.12 })
		return
	end
	g.from = if what == "in" or what == "burst" then 0 else g.u
	g.what, g.t, g.secs = what, 0, max(secs, 0.05)
	if what == "peek" then
		Plaster.lift(place, 0.4, secs + 0.5)
		Ear.play("HatchLift", (g.hole * CFrame.new(0, 0.6, -1.3)).Position, { vol = 0.7 })
	elseif what == "out" then
		Plaster.lift(place, 1, secs * 0.92)
		Ear.play("HatchLift", (g.hole * CFrame.new(0, 0.6, -1.3)).Position, { vol = 1 })
		Ear.play("LodgerJoint", (g.hole * CFrame.new(0, 1, -1.3)).Position, { vol = 0.6, delay = secs * 0.5 })
	elseif what == "shut" then
		Plaster.lift(place, 0, 0)
	elseif what == "in" then
		Plaster.lift(place, 1, secs * 0.86)
		Ear.play("HatchLift", (g.hole * CFrame.new(0, 0.6, -1.3)).Position, { vol = 1, pitch = 1.2 })
		if clock - g.seen < 3 then
			Lodge.went = clock
		end
	elseif what == "burst" then
		Ear.play("LodgerShriek", (g.hole * CFrame.new(0, 4, -1)).Position, { vol = 1.1, delay = 0.12 })
		if o.dist < 22 then
			Body.jolt(-1.4, 0, (random() - 0.5) * 1.6)
			Haptics.play("hurt", 1 - o.dist / 30)
		end
	end
end

function Lodge.seize(g: Guest, who: Player)
	local o = g.one
	g.holds, g.what = who, nil
	if who ~= me then
		Ear.play("LodgerClutch", o.pos + UP * 5, { vol = 0.9 })
		return
	end
	Lodge.took = clock
	cover(o.seed)
	Ear.play("LodgerClutch", nil, { vol = 1 })
	Caught.seize(o.id, function(): Vector3?
		return if Lodge.all[g] and not o.dead and g.holds == me then o.pos else nil
	end, EYES)
end

function Lodge.loose(g: Guest)
	if g.holds == me and veil then
		(veil :: Veil).off = 0
		g.seen = clock -- there's no mistaking that
	end
	g.holds = nil
end

-- It's tightened up on you
function Lodge.press()
	if veil then
		(veil :: Veil).grip = 1
	end
end

function Lodge.gone(g: Guest)
	if g.holds == me then
		Caught.loose("gone")
		unveil()
	end
	Lodge.all[g] = nil
end

-- It was lying about, and it's getting up: all at once, from wherever its hands and feet happen to be
function Lodge.rise(g: Guest)
	local o = g.one
	local w = o.w
	if w.pts then
		Lodger.take(g.body, o.pos)
		w.pts, w.old, w.rise, w.asleep = nil, nil, 0, false
	end
	Ear.play("LodgerJoint", o.pos + UP, { vol = 1 })
end

-- Every frame ------------------------------------------------------------------------------------------------------------------

-- Whoever it's stood behind
local function before(o: One): CFrame?
	local face = heading(o.yaw)
	local at = o.pos + face * Lodger.BEHIND
	if ((Body.feet - at) * FLAT).Magnitude < 3 and Body.alive then
		return Body.cf
	end
	local headOf = Lodge.headOf
	if headOf then
		for _, p in Players:GetPlayers() do
			local cf = if p ~= me then headOf(p) else nil
			if cf and ((cf.Position - at) * FLAT).Magnitude < 3 then
				return cf
			end
		end
	end
	return nil
end

-- Whoever's lying down near there: where their eyes are, looking along themselves at their feet
function Lodge.pillow(at: Vector3): CFrame?
	local best: CFrame?, far = nil, 6
	for _, p in Players:GetPlayers() do
		local bed = if p.Character then p.Character:GetAttribute("Bed") else nil
		if typeof(bed) == "CFrame" then
			local d = ((bed.Position - at) * FLAT).Magnitude
			if d < far then
				best, far = bed, d
			end
		end
	end
	return best
end

local function patter(g: Guest)
	local o = g.one
	if o.dist > 60 then
		return
	end
	local house, mine = Acoustics.houseAt(o.pos + UP * 2), Acoustics.houseAt(Body.feet + UP * 2)
	for _, t in g.body.taps do
		local hit = workspace:Raycast(t.at + UP * 0.6, -UP * 1.6, Body.params)
		local s = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
		-- on anything soft there's next to nothing to hear
		local hard = t.hard * clamp(0.35 + s.carry, 0.3, 1.1)
		Ear.play(if t.hand then "LodgerPat" else "LodgerPad", t.at, { vol = 0.3 + 0.7 * hard, pitch = 0.94 + 0.12 * random() })
		if s.name == "wood" and random() < 0.07 then
			Ear.play("FloorCreak", t.at, { vol = 0.22 + 0.2 * hard })
		end
		-- and what comes through the boards, if you're stood on the same ones
		if house and mine and house == mine and o.dist < 20 and s.carry > 0.25 and t.hand then
			Haptics.play("step", clamp((1 - o.dist / 20) * (0.35 + 0.65 * hard), 0.2, 1), 0.05)
		end
	end
	if o.mood == "creep" and random() < 0.004 then
		Ear.play("LodgerJoint", o.pos + UP * 1.6, { vol = 0.3 })
	end
end

-- However it's holding itself. False: it isn't, it's only a body on a floor
function Lodge.pose(g: Guest, dt: number): boolean
	local o = g.one
	local w = o.w
	if w.pts then
		return false
	end
	g.t += dt
	if g.what and g.t > g.secs + (if g.what == "peek" then 0.6 else 0) then
		if g.what == "in" or g.what == "shut" or g.what == "peek" then
			g.u = 0
		end
		g.what = nil
	end
	local mood, what, k = o.mood, g.what, clamp(g.t / max(g.secs, 0.05), 0, 1)
	local mode: string, u: number? = "crawl", nil
	local face = heading(o.yaw)
	local look: Vector3? = nil
	if o.stare then
		local head = o.pos + UP * 3
		look = head + heading(o.stare) * 12 + UP * 1.5
		local d = (Body.cf.Position - head) * FLAT
		if d.Magnitude < 60 and abs((math.atan2(d.X, d.Z) - o.stare + pi) % (2 * pi) - pi) < 0.4 then
			look = Body.cf.Position
		end
	end
	if what == "peek" then
		g.u += (PEEK - g.u) * min(1, dt * 4)
		mode, u = "out", g.u
	elseif what == "shut" then
		g.u = g.from * (1 - k)
		mode, u = "out", g.u
	elseif what == "out" then
		g.u = g.from + (1 - g.from) * k
		mode, u = "out", g.u
	elseif what == "in" then
		mode, u = "in", k
	elseif what == "burst" then
		mode = if k < 0.24 then "fold" else "rear"
	elseif mood == "root" then
		-- sat in what's left of its wall
		mode, g.u = "fold", 0
		if o.dist < 15 then
			look = Body.cf.Position
		end
		if not Plaster.hatches[g.place] then
			g.hole = CFrame.lookAlong(o.pos, face)
		end
	elseif mood == "froze" then
		mode = "still"
	elseif mood == "rear" or mood == "clutch" then
		mode = mood
	elseif mood == "attack" then
		mode = "swipe"
	end
	local head: CFrame? = nil
	if mood == "loom" then
		-- whoever's lying there
		head = Lodge.pillow(o.pos)
		mode = if head then "over" else "rear"
	end
	if mode == "clutch" then
		local who = g.holds
		head = if who == me then Body.cf elseif who and Lodge.headOf then Lodge.headOf(who) else before(o)
	elseif mode == "rear" and what ~= "burst" then
		head = before(o)
	end
	local body = g.body
	Lodger.step(body, dt, {
		pos = o.pos, vel = o.vel, face = face, mode = mode, look = look, hole = if u or mode == "fold" then g.hole else nil, u = u, head = head,
		pull = if veil and g.holds == me then (veil :: Veil).pull elseif mode == "clutch" then 0.35 + 0.35 * sin(clock * 2.1) else nil,
		hit = if o.hitAt and mode == "swipe" then o.hitAt - clock else nil, jaw = o.jaw,
	})
	-- (you can't see what's behind you, and it's got its head in the way of your own)
	o.mesh.LocalTransparencyModifier = if g.holds == me then 1 else 0
	-- the rest of the game knows bodies by these
	local world, ix = w.rig.world, w.rig.index
	w.pose.Pelvis, w.pose.Chest, w.pose.Head = world[ix.Pelvis], world[ix.Chest], world[ix.Head]
	w.x, w.v = body.at * FLAT, body.v
	w.feet[1].at, w.feet[2].at = body.at, body.at
	patter(g)
	return true
end

-- Is it in front of you, and near enough or lit enough to be made out?
local function shown(g: Guest): boolean
	local o = g.one
	local cf = Body.cf
	local d = o.pos + UP * 1.6 - cf.Position
	if d.Magnitude > 70 or d.Unit:Dot(cf.LookVector) < 0.72 or not (Body.light or Sky.dark < 0.6 or d.Magnitude < 9) then
		return false
	end
	return Body.cast(cf.Position, d * 0.95) == nil
end

-- Breathing, in the wall. When you do; and a moment after you've stopped
local function breathe(g: Guest)
	local at = (g.hole * CFrame.new(0, 3.1, -1.2)).Position
	local far = (at - Body.cf.Position).Magnitude
	Lodge.near = min(Lodge.near, far)
	if far > 26 then
		return
	end
	local ear = if Body.leaning > 0.5 then clamp(1.25 - far / 22, 0, 1) else 0
	-- with your ear to something in the same house you'll hear it. Without, you've to be stood right by it, and not moving
	local vol = if ear > 0 then 0.35 + 0.65 * ear elseif far < 6.5 and Body.speed < 0.6 then 0.16 * (1 - far / 9) else 0
	if vol <= 0 then
		g.sigh = 0
		return
	end
	if g.sigh > 0 and clock > g.sigh then
		g.sigh = if g.sighs > 0 then clock + 2.6 else 0
		g.sighs -= 1
		Ear.play("LodgerBreath", at, { vol = vol, pitch = 0.92 + 0.08 * random() })
		if ear > 0 then
			Lodge.heard = clock
			Haptics.play("breath", 0.35 + 0.65 * ear, 0.5)
		end
	elseif not Body.held then
		-- (sin of it falls while you're breathing out)
		local going = math.cos(Body.breath) < 0 and sin(Body.breath) > 0
		if going and g.sigh == 0 then
			g.sigh, g.sighs = clock + 0.4 + 0.15 * random(), 1
		end
	end
end

function Lodge.step(dt: number)
	clock = os.clock()
	Lodge.near = 1e9
	for g in Lodge.all do
		local o = g.one
		if o.dead then
			continue
		elseif Lodge.tucked(g) then
			breathe(g)
		elseif o.dist < 75 and shown(g) then
			g.seen, Lodge.saw = clock, clock
		end
	end
	blind(dt)
end

-- What there is to say about them, if anything's just made it worth saying
function Lodge.tips(): { string }
	local list = {}
	if veil and not (veil :: Veil).off then
		table.insert(list, "eyes")
		return list
	end
	if clock - Lodge.went < 6 then
		table.insert(list, "lodger")
	elseif clock - Lodge.took < 40 and clock - Lodge.took > 6 then
		table.insert(list, "hush")
	end
	if clock - Lodge.heard < 1.5 then
		table.insert(list, "hollow")
	end
	return list
end

return Lodge
