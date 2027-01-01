--!strict
-- You: legs, weight, and where your head is. The camera rides on a body that takes real steps. Each footfall decides
-- the bob, the sound, the noise others hear and what the phone does in your hands, all from the same moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abed = require(Shared:WaitForChild("Abed"))
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Sea = require(Shared:WaitForChild("Sea"))
local Spring = require(Shared:WaitForChild("Spring"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Wrack = require(Shared:WaitForChild("Wrack"))
local Learned = require(script.Parent.Learned)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)
local Tide = require(script.Parent.Tide)
local Touch = require(script.Parent.Touch)
local Worn = require(script.Parent.Worn)

export type Ledge = { edge: Vector3, normal: Vector3, land: Vector3, height: number, over: boolean, low: boolean }
export type Step = { at: Vector3, side: number, weight: number, surface: Surfaces.Surface }
-- line: the middle of the rungs, level with the top of them. at: how far below that your soles are. still: 0..1, how long
-- you've been stopped on it; holds: which rung each hand and foot would settle on if you did
export type Ladder = {
	line: Vector3, stand: Vector3, out: Vector3, deep: number, at: number, v: number, rung: number, still: number,
	holds: { [number]: { which: number, high: number, on: number } },
}
type Climb = { t: number, T: number, from: Vector3, mid: Vector3, to: Vector3, low: boolean, ladder: Ladder? }
-- You're on the end of somebody's arm. from: where you were; sill: the bottom of what you're going out through; out: which way
-- that is; land: where you come down; by: where it is, and where its hand is, once it's off with you; at: where you've got to
type Tow = { t: number, from: Vector3, sill: Vector3, out: Vector3, land: Vector3, by: () -> (Vector3?, Vector3?), at: Vector3, v: Vector3, gone: number, next: number, through: boolean }

-- Somewhere to sit that moves. at: the floor in front of it, whichever way that's tipped; from: where you were; u: how far into
-- it you've got; yaw: which way it was pointing, last time you looked
export type Seat = { at: () -> CFrame, from: Vector3, u: number, yaw: number? }

local Body = {
	alive = false, model = nil :: Model?, root = nil :: BasePart?, humanoid = nil :: Humanoid?, crown = nil :: BasePart?,
	aiming = false, -- a gun, at somebody or something
	cf = CFrame.new(0, 20, 344), yaw = 0, pitch = 0, fov = 68, narrow = 0, narrowed = 68, -- narrow: how closely you're looking at something, 0..1, and how much of the world that leaves
	feet = Vector3.zero, vel = Vector3.zero, speed = 0, accel = Vector3.zero,
	crouched = false, crouch = 0, phase = 0, side = 1, steps = {} :: { Step }, surface = Surfaces.all.dirt, grounded = true, water = 0,
	effort = 0, strain = 0, sprinting = false, winded = false, held = false, -- how hard you're working; seconds before you can start getting your breath back; whether it's held
	set = 0, raw = false, stayed = false, -- the Set: how far it's got; a wound that could still be washed out; and whether it's being held where it is
	deft = 1, locked = false, tread = 0, -- how quick that's left your hands; whether they've shut; how much harder you come down on your feet (dB). TheSet says
	hurts = {} :: { [string]: number }, gash = nil :: string?, -- where on you it is, and where it's bleeding from
	hp = 100, poultice = false, bleed = 0, food = 1, water_ = 1, ankle = 0, arm = 0, pain = 0, daze = 0, dying = 0,
	climb = nil :: Climb?, ladder = nil :: Ladder?, loss = 0, push = Vector3.zero, crowd = Vector3.zero, frozen = 0, still = 0,
	fallen = false, low = 0, haul = 0, lifted = 0, settle = 0, -- down and can't get up; how far down your head has got; how hard you're dragging yourself along; how far somebody's got you up
	stoop = 0, stooped = 0, mark = nil :: Vector3?, -- how far down you want your head, how far it's got (studs), and what you're doing down there
	out = 0, outed = 0, -- and how far forward, to get your hands nearer to something
	lean = nil :: { at: Vector3, normal: Vector3 }?, leaning = 0, brace = 0, braced = 0, against = 1, breath = 0, -- holding a door shut, how far into it you've got, and which side of you is on it: 1 hands, -1 back
	puddle = 0, -- how much water's lying where you are, 0..1. Rain says
	swimming = false, afloat = 0, stroke = 0, cold = 0, -- out of your depth; how far into it your body's got; where your arms are, in strokes; how cold you are
	leash = nil :: (() -> Vector3?)?, startled = 0, sag = 0, strain_ = 0, -- where something's got your foot; how lately; how far down it's got you; and how hard you're pulling
	gripped = 0, -- 1: something's got you by the head
	bed = nil :: { at: CFrame, from: Vector3, u: number, up: boolean }?, -- lying on something: where your eyes are once you're down; where they were; how far down you've got; and whether you're on the way up again
	aloft = nil :: { v: Vector3, fast: number }?, -- off the ground altogether, going wherever you look: only for trying the game out (Command)
	seat = nil :: Seat?, seated = 0, -- sat down in something that goes about with you in it; and how far down you've got
	tow = nil :: Tow?, -- something's got you, and it's leaving, and so are you
	light = false, fear = 0,
	stepped = Instance.new("BindableEvent"), landed = Instance.new("BindableEvent"),
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local sin, cos, pi, clamp, min, max, abs, exp = math.sin, math.cos, math.pi, math.clamp, math.min, math.max, math.abs, math.exp

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
Body.params = params

local kick, kickv = Vector3.zero, Vector3.zero -- pitch, yaw, roll
local bump, bumpv = Vector3.zero, Vector3.zero
local footY, footV = 0, 0
local fallV, airTime = 0, 0
local lastVel = Vector3.zero
local clock = 0
local loud = 0
local sentCrouch, sentLight, sentAim = false, false, false
local listenYaw = 0
local riseV, under = 0, false
local glanceX, glanceY = 0, 0
local early = 0 -- how much of a step there is to hurry through, having been knocked
local RUNG = 1.1 -- between one and the next

local function heading(yaw: number): Vector3
	return Vector3.new(-sin(yaw), 0, -cos(yaw))
end
Body.heading = heading

local function cast(from: Vector3, d: Vector3): RaycastResult?
	return workspace:Raycast(from, d, params)
end
Body.cast = cast

-- Tells the server (and so everything with ears) about a sound you made
function Body.noise(kind: string, level: number, carry: number, at: Vector3?)
	Net.Noise:FireServer(kind, at or (Body.feet + UP), level, carry)
	loud = max(loud, level)
end

-- One the server's already heard about
function Body.heard(level: number)
	loud = max(loud, level)
end

-- How loud you've just been, for anything that wants to show it. Falls away by itself.
function Body.loudness(): number
	return loud
end

-- A knock to the head and shoulders: pitch (+ up), yaw, roll in radians a second
function Body.jolt(x: number, y: number, z: number)
	kickv += Vector3.new(x, y, z)
end
function Body.dip(v: number)
	bumpv += Vector3.new(0, -v, 0)
end

function Body.born(model: Model, at: CFrame)
	Body.model = model
	local root = model:WaitForChild("HumanoidRootPart", 20) :: BasePart
	local h = model:WaitForChild("Humanoid", 20) :: Humanoid
	Body.root, Body.humanoid = root, h
	Body.crown = model:WaitForChild("Crown", 5) :: BasePart
	params.FilterDescendantsInstances = { model, workspace:FindFirstChild("Fx"), (workspace :: any).World.Bodies } :: { Instance }
	for _, s in { "Climbing", "Swimming", "Seated", "FallingDown", "Ragdoll", "Flying", "Jumping", "PlatformStanding", "StrafingNoPhysics" } do
		pcall(function()
			h:SetStateEnabled((Enum.HumanoidStateType :: any)[s], false)
		end)
	end
	Body.bed, Body.seat, Body.seated = nil, nil, 0
	local look = at.LookVector
	Body.yaw, Body.pitch = math.atan2(-look.X, -look.Z), 0
	Body.feet = at.Position
	footY, footV, fallV = at.Position.Y, 0, 0
	Body.alive, Body.dying, Body.effort, Body.climb, Body.ladder, Body.crouched, Body.crouch, Body.vel, Body.push, Body.pain, Body.daze, Body.loss = true, 0, 0, nil, nil, false, 0, Vector3.zero, Vector3.zero, 0, 0, 0
	Body.ankle, Body.arm, Body.bleed, Body.stoop, Body.stooped, Body.mark, Body.brace, Body.braced = 0, 0, 0, 0, 0, nil, 0, 0
	Body.out, Body.outed = 0, 0
	Body.fallen, Body.low, Body.haul, Body.lifted = false, 0, 0, 0
	Body.swimming, Body.afloat, Body.cold, riseV, under = false, 0, 0, 0, false
	Body.leash, Body.startled, Body.sag, Body.strain_, Body.gripped = nil, 0, 0, 0, 0
	Body.aloft, Body.tow = nil, nil
	glanceX, glanceY = 0, 0
	kick, kickv, bump, bumpv = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
end

-- Out of your depth, or back in it
local function swim(on: boolean)
	local h = Body.humanoid :: Humanoid
	Body.swimming = on
	if on then
		h:SetStateEnabled(Enum.HumanoidStateType.Physics, true)
		h:ChangeState(Enum.HumanoidStateType.Physics)
		Body.crouched, Body.lean, Body.brace = false, nil, 0
	else
		h:ChangeState(Enum.HumanoidStateType.Running)
		h:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
		fallV, airTime = 0, 0
	end
end

-- Back on your own feet, or in the air, after being on something
local function off(vel: Vector3)
	local root, h = Body.root :: BasePart, Body.humanoid :: Humanoid
	Body.climb, Body.ladder, Body.aloft, Body.tow, Body.seat = nil, nil, nil, nil, nil
	root.CanCollide = true
	h:ChangeState(Enum.HumanoidStateType.Running)
	h:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
	Body.vel = vel
	fallV, airTime = 0, 0
end

-- Your legs go, and they're not coming back by themselves
function Body.fall()
	if (Body.climb or Body.ladder or Body.aloft or Body.tow) and Body.root and Body.humanoid then
		off(Vector3.zero)
	end
	Body.fallen, Body.crouched, Body.haul, Body.lifted = true, true, 0, 0
	Body.lean, Body.brace, Body.settle = nil, 0, 0.8
	Body.jolt(0.8, (math.random() - 0.5) * 1.5, 2.2)
end

-- Loses its footing: shoved that way, unable to steer for a moment
function Body.stumble(dir: Vector3, much: number)
	if Body.fallen then
		-- nothing to lose your footing with
		Body.push += dir * FLAT * (2 * much)
		Body.jolt(0.8 * much, 0, -0.8 * much)
		Ear.play("Cloth", nil, { vol = 0.8 })
		return
	end
	Body.push += dir * FLAT * (7 * much)
	Body.loss = max(Body.loss, 0.18 + 0.34 * much)
	local r = Vector3.new(cos(Body.yaw), 0, -sin(Body.yaw))
	local s, f = dir:Dot(r), dir:Dot(heading(Body.yaw))
	Body.jolt(-f * 2.2 * much, -s * 1.2 * much, -s * 2.6 * much)
	Body.dip(2.6 * much)
	early = 0.4
	Ear.play("Cloth", nil, { vol = 0.8 })
	if much > 0.7 then
		Ear.play("Grunt", nil, { vol = 0.7 })
	end
	Body.noise("step", 58, 0.6)
end

function Body.struck(damage: number, from: Vector3)
	local d = (Body.feet - from) * FLAT
	d = if d.Magnitude > 0.05 then d.Unit else -heading(Body.yaw)
	local much = clamp(damage / 22, 0.35, 1.8)
	if Body.ladder and much > 0.5 then
		Body.letGo()
	end
	Body.stumble(d, much)
	Body.pain = min(1, Body.pain + 0.35 + damage / 60)
	local side = d:Dot(Vector3.new(cos(Body.yaw), 0, -sin(Body.yaw)))
	Body.jolt((math.random() - 0.3) * 3 * much, -side * 3.4 * much, side * 3 * much)
	if damage > 28 then
		Body.daze = min(1, Body.daze + 0.8)
	end
	Haptics.play("hurt", min(1, 0.5 + much * 0.4))
end

-- Something in front that could be climbed onto or over
function Body.ledge(): Ledge?
	if not Body.root then
		return nil
	end
	local feet, f = Body.feet, heading(Body.yaw)
	local hit: RaycastResult? = nil
	for _, h in { 0.9, 1.9, 2.7, 3.8 } do
		local r = cast(feet + UP * h, f * 3.1)
		if r and abs(r.Normal.Y) < 0.7 and (not hit or r.Distance < hit.Distance) then
			hit = r
		end
	end
	if not hit then
		return nil
	end
	local into = -(hit.Normal * FLAT)
	into = if into.Magnitude > 0.2 then into.Unit else f
	if into:Dot(f) < 0.45 then
		return nil
	end
	local over = hit.Position + into * 0.5
	local roof = cast(feet + UP * 3, UP * 3.8)
	local reach = min(6.4, if roof then roof.Position.Y - feet.Y - 0.1 else 9)
	local start = Vector3.new(over.X, feet.Y + reach, over.Z)
	-- the space above it has to be open from here
	local eye = feet + UP * (reach - 0.05)
	if cast(eye, start - eye) then
		return nil
	end
	local top = cast(start, -UP * (reach - 0.9))
	if not top then
		return nil
	end
	local height = top.Position.Y - feet.Y
	if height < 1.35 or height > 5.7 then
		return nil
	end
	local up = top.Position + UP * 0.12
	local edge = Vector3.new(hit.Position.X, top.Position.Y, hit.Position.Z)
	local right = into:Cross(UP)
	local function blocked(y0: number, d0: number, d1: number, ys: { number }): boolean
		for _, dy in ys do
			for _, s in { -0.45, 0, 0.45 } do
				if cast(Vector3.new(edge.X, y0 + dy, edge.Z) + right * s + into * d0, into * (d1 - d0)) then
					return true
				end
			end
		end
		return false
	end
	local function room(at: Vector3, back: boolean, tall: boolean): boolean
		if cast(at + UP * 0.2, UP * (if tall then 5.2 else 2.6)) then
			return false
		end
		for _, dy in { 0.55, 1.45, 2.2 } do
			local p = at + UP * dy
			if cast(p, right * 0.8) or cast(p, -right * 0.8) or cast(p, into * 0.85) or (back and cast(p, -into * 0.75)) then
				return false
			end
		end
		if tall then
			for _, dy in { 3.3, 4.3 } do
				local p = at + UP * dy
				if cast(p, right * 0.65) or cast(p, -right * 0.65) or cast(p, into * 0.75) or (back and cast(p, -into * 0.65)) then
					return false
				end
			end
		end
		return true
	end
	if cast(up, UP * 2.6) or blocked(top.Position.Y, -0.45, 1.5, { 0.45, 1.35, 2.2 }) then
		return nil
	end
	-- is there a far side to come down on, with nothing solid in between?
	local far = edge + into * 2.7
	if not blocked(top.Position.Y, -0.45, 3.45, { 0.45, 1.35, 2.2 }) then
		local down = cast(far + UP * 0.8, -UP * (height + 7))
		if down and top.Position.Y - down.Position.Y > 1 and room(down.Position, true, false) then
			local low = not room(down.Position, true, true)
			return { edge = edge, normal = -into, land = down.Position, height = height, over = true, low = low }
		end
	end
	-- otherwise, only onto the object itself if there's solid footing and room for the body
	local land = top.Position + into * 0.75
	local seat = cast(land + UP * 0.5, -UP * 1.2)
	if not seat or abs(seat.Position.Y - top.Position.Y) > 0.6 then
		return nil
	end
	if blocked(top.Position.Y, -0.45, 2.15, { 0.45, 1.35, 2.25 }) or not room(seat.Position, false, false) then
		return nil
	end
	local low = not room(seat.Position, false, true) or blocked(top.Position.Y, -0.2, 2.15, { 3.1, 4.1, 4.7 })
	return { edge = edge, normal = -into, land = seat.Position, height = height, over = false, low = low }
end

-- Your body stops being the engine's to push about
local function take()
	local root, h = Body.root :: BasePart, Body.humanoid :: Humanoid
	root.CanCollide = false
	if Body.crown then
		Body.crown.CanCollide = false
	end
	h:SetStateEnabled(Enum.HumanoidStateType.Physics, true)
	h:ChangeState(Enum.HumanoidStateType.Physics)
end

function Body.startClimb(l: Ledge)
	local root, h = Body.root, Body.humanoid
	if not root or not h or Body.climb or Body.ladder or Body.aloft or Body.tow or Body.seat then
		return
	end
	local T = (0.5 + l.height * 0.105 + Body.effort * 0.25 + Body.arm * 0.35) * Learned.sum.climb
	local rise = Vector3.new(l.edge.X, l.edge.Y + 1.5, l.edge.Z) - l.normal * 0.15
	Body.swimming = false
	Body.climb = { t = 0, T = T, from = root.Position, mid = rise, to = l.land + UP * (if l.low then 1.55 else 2.95), low = l.low, ladder = nil }
	Body.effort = min(1.2, Body.effort + 0.05 + l.height * 0.028)
	take()
	Ear.play("Cloth", nil, { vol = 1 })
	Ear.play("HandOnWood", l.edge, { vol = 0.8 })
	if l.height > 3 then
		Ear.play("Grunt", nil, { vol = 0.5, delay = 0.1 })
	end
	Body.noise("body", 46, 0.6, l.edge)
	Haptics.play("press", 0.8)
end

local function climbing(dt: number)
	local c = Body.climb :: Climb
	local root = Body.root :: BasePart
	c.t += dt
	local u = min(1, c.t / c.T)
	-- up on the arms, a knee over, then down the other side
	local a = clamp(u / 0.58, 0, 1)
	local b = clamp((u - 0.5) / 0.5, 0, 1)
	a = 1 - (1 - a) * (1 - a)
	b = b * b * (3 - 2 * b)
	local rise = Vector3.new(c.from.X + (c.mid.X - c.from.X) * a * a, c.from.Y + (c.mid.Y - c.from.Y) * a, c.from.Z + (c.mid.Z - c.from.Z) * a * a)
	local p = rise:Lerp(c.to, b)
	if c.ladder then
		-- round to face it by the time you're on it, and by degrees: from the top of one that's right round
		local to = math.atan2(c.ladder.out.X, c.ladder.out.Z)
		local was = clamp((c.t - dt) / c.T, 0, 1)
		local now, before = u * u * (3 - 2 * u), was * was * (3 - 2 * was)
		Body.yaw += ((to - Body.yaw + pi) % (2 * pi) - pi) * (if before < 1 then min(1, (now - before) / (1 - before)) else 1)
	end
	root.CFrame = CFrame.new(p) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	Body.feet = p - UP * (0.95 + (2 - 1.4 * Body.crouch))
	footY, footV = Body.feet.Y, 0
	local tuck = if c.ladder then 0 elseif u < 0.75 then min(1, u * 3) else (if c.low then 1 else max(0, (1 - u) * 4))
	Body.crouch += (tuck - Body.crouch) * min(1, dt * 16)
	Body.vel = Vector3.zero
	if u >= 1 and c.ladder then
		Body.climb, Body.ladder = nil, c.ladder
	elseif u >= 1 then
		off(heading(Body.yaw) * 2)
		if c.low then
			Body.crouched = true
		end
		Body.dip(1.8)
		Body.jolt(-0.8, 0, (math.random() - 0.5) * 0.6)
		Body.phase = math.floor(Body.phase) + 0.98
	end
end

-- Iron rungs ----------------------------------------------------------------------------------------------------------

-- Onto a ladder: over the edge from the top of it, or at whatever height you've got to it from below
function Body.grab(p: BasePart)
	local root = Body.root
	if not root or not Body.humanoid or Body.climb or Body.ladder or Body.aloft or Body.tow or Body.seat or Body.fallen then
		return
	end
	local out, edge, deep = p:GetAttribute("Out") :: Vector3, p:GetAttribute("Edge") :: Vector3, p:GetAttribute("Deep") :: number
	local line = edge - out * 0.85
	local from = line.Y - Body.feet.Y
	local at = clamp(from, 1.7, deep + 0.4)
	local l: Ladder = { line = line, stand = p:GetAttribute("Top") :: Vector3, out = out, deep = deep, at = at, v = 0, rung = 0, still = 1, holds = {} }
	local to = line + out * 1.15 + UP * (2.95 - at)
	local above = from < 1
	Body.swimming, Body.crouched = false, false
	Body.climb = { t = 0, T = if above then 1 else 0.45, from = root.Position, mid = if above then line + out * 1.25 + UP * 2.7 else root.Position:Lerp(to, 0.6), to = to, low = false, ladder = l }
	take()
	Ear.play("Cloth", nil, { vol = 0.8 })
	Ear.play("Rung", line, { vol = 0.6 })
	Body.noise("step", 44, 0.4, line)
	Haptics.play("press", 0.8)
end

-- For trying the game out (Command). Somewhere else, all at once: feet there, looking that way
function Body.put(at: CFrame)
	local root = Body.root
	if not root or not Body.humanoid or not Body.alive then
		return
	end
	local flying = Body.aloft
	if Body.climb or Body.ladder or Body.swimming or Body.seat then
		Body.swimming = false
		off(Vector3.zero)
	end
	Body.aloft = flying
	local look = at.LookVector
	Body.yaw, Body.pitch = math.atan2(-look.X, -look.Z), 0
	Body.feet, Body.vel, Body.push, Body.crouched = at.Position, Vector3.zero, Vector3.zero, false
	footY, footV, fallV, airTime = at.Position.Y, 0, 0, 0
	root.CFrame = CFrame.new(at.Position + UP * 2.95) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = Vector3.zero
end

-- and up off the ground, through walls and all, that many studs a second. With no number, back down on to whatever's below
function Body.soar(fast: number?)
	local root = Body.root
	if not root or not Body.humanoid then
		return
	elseif Body.aloft then
		if fast then
			Body.aloft.fast = fast
			return
		end
		local p = root.Position
		off(Vector3.zero)
		local floor = cast(p, -UP * 600)
		local y = if floor then floor.Position.Y else Land.height(p.X, p.Z)
		Body.put(CFrame.new(p.X, y + 0.1, p.Z) * CFrame.Angles(0, Body.yaw, 0))
	elseif fast and Body.alive and not Body.fallen and not Body.bed then
		Body.climb, Body.ladder, Body.seat, Body.swimming, Body.crouched, Body.lean, Body.brace = nil, nil, nil, false, false, nil, 0
		Body.aloft = { v = Vector3.zero, fast = fast }
		take()
	end
end

local function flying(dt: number)
	local a = Body.aloft :: { v: Vector3, fast: number }
	local root = Body.root :: BasePart
	local look = CFrame.Angles(0, Body.yaw, 0) * CFrame.Angles(Body.pitch, 0, 0)
	local move = Input.move / 0.62 -- (as far as a key goes)
	local rise = (if Input.down.climb or Input.down.rise then 1 else 0) - (if Input.down.crouch or Input.down.sink then 1 else 0)
	local want = look.LookVector * move.Y + look.RightVector * move.X + UP * rise
	if want.Magnitude > 1 then
		want = want.Unit
	end
	a.v += (want * a.fast * (if Input.run then 2.5 else 1) - a.v) * min(1, dt * 7)
	local p = root.Position + a.v * dt
	p = Vector3.new(clamp(p.X, Land.MIN.X, Land.MAX.X), clamp(p.Y, -40, 400), clamp(p.Z, Land.MIN.Z, Land.MAX.Z))
	root.CFrame = CFrame.new(p) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	Body.feet = p - UP * 2.95
	footY, footV, fallV, airTime = Body.feet.Y, 0, 0, 0
	Body.vel, Body.grounded, Body.water = Vector3.zero, false, 0
	Body.crouch += (0 - Body.crouch) * min(1, dt * 10)
end

-- Off your feet, out through there, and away over the ground on your back
function Body.drag(sill: Vector3, out: Vector3, by: () -> (Vector3?, Vector3?))
	local root = Body.root
	if not root or not Body.humanoid or not Body.alive or Body.aloft then
		return
	end
	local from = Body.feet
	Body.climb, Body.ladder, Body.swimming, Body.crouched, Body.lean, Body.brace, Body.bed, Body.leash, Body.seat = nil, nil, false, false, nil, 0, nil, nil, nil
	Body.push, Body.vel, Body.crowd = Vector3.zero, Vector3.zero, Vector3.zero
	local over = sill + out * 2.7
	local floor = cast(over + UP * 1.5, -UP * 14)
	Body.tow = { t = 0, from = from, sill = sill, out = out, land = if floor then floor.Position else over - UP * 1.5, by = by, at = from, v = Vector3.zero, gone = 0, next = 1.2, through = false }
	take()
	Body.jolt(-3.4, (math.random() - 0.5) * 3, (math.random() - 0.5) * 3)
end

-- Sitting down in something that's going somewhere --------------------------------------------------------------------------------

function Body.sit(at: () -> CFrame)
	if not Body.root or not Body.humanoid or not Body.alive or Body.tow then
		return
	end
	local from = Body.feet
	Body.climb, Body.ladder, Body.aloft, Body.swimming, Body.lean, Body.brace, Body.leash = nil, nil, nil, false, nil, 0, nil
	Body.vel, Body.push, Body.crowd = Vector3.zero, Vector3.zero, Vector3.zero
	if not Body.fallen then
		Body.crouched = false
	end
	Body.seat = { at = at, from = from, u = 0, yaw = nil }
	take()
	Ear.play("Cloth", nil, { vol = 0.9 })
end

-- Up, and out of it: over the side to there. Nowhere, and it's wherever you happen to be
function Body.rise(to: Vector3?)
	local root = Body.root
	if not Body.seat or not root then
		return
	end
	if not to then
		off(Vector3.zero)
		return
	end
	Body.seat = nil
	local from = root.Position
	local on = to + UP * 2.95
	local high = max(from.Y, on.Y) + 0.7
	Body.climb = { t = 0, T = 0.8 + Body.arm * 0.3, from = from, mid = Vector3.new((from.X + on.X) / 2, high, (from.Z + on.Z) / 2), to = on, low = false, ladder = nil }
	Body.effort = min(1.2, Body.effort + 0.06)
	Ear.play("Cloth", nil, { vol = 1 })
end

local function sat(dt: number)
	local s = Body.seat :: Seat
	local root = Body.root :: BasePart
	local cf = s.at()
	local look = cf.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	if s.yaw then
		-- (it turns, and you go round with it)
		Body.yaw += (yaw - s.yaw + pi) % (2 * pi) - pi
	end
	s.yaw = yaw
	s.u = min(1, s.u + dt / 0.55)
	local k = s.u * s.u * (3 - 2 * s.u)
	local at = s.from:Lerp(cf.Position, k) + UP * (1.3 * sin(pi * k) * clamp((cf.Position - s.from).Magnitude / 3, 0, 1))
	root.CFrame = CFrame.new(at + UP * 2.95) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	Body.feet = at
	footY, footV, fallV, airTime = at.Y, 0, 0, 0
	Body.vel, Body.push, Body.grounded, Body.water = Vector3.zero, Vector3.zero, true, 0
	under = false
	Body.crouch += ((if Body.crouched then 1 else 0) - Body.crouch) * min(1, dt * 9)
end

-- It's let go. way: how hard it threw you, and where
function Body.cut(way: Vector3?)
	local t, root = Body.tow, Body.root
	if not t or not root or not Body.humanoid then
		return
	end
	-- not on the far side of something from it
	local by = t.by()
	local at = t.at
	if by then
		local hit = cast(by + UP * 2.4, (at - by) * FLAT)
		if hit then
			at = hit.Position - ((at - by) * FLAT).Unit * 1.4
		end
	end
	local floor = cast(Vector3.new(at.X, t.at.Y + 4, at.Z), -UP * 30)
	local y = if floor then floor.Position.Y else Land.height(at.X, at.Z)
	Body.feet = Vector3.new(at.X, y, at.Z)
	root.CFrame = CFrame.new(Body.feet + UP * 2.95) * CFrame.Angles(0, Body.yaw, 0)
	off(Vector3.zero)
	root.AssemblyLinearVelocity = Vector3.zero
	footY, footV = y, 0
	Body.push = way or Vector3.zero
	Body.loss = max(Body.loss, 0.85) -- (it takes you a moment to find your feet)
	Body.jolt(1.6, (math.random() - 0.5) * 2, 2.6 * (if math.random() < 0.5 then 1 else -1))
	Body.dip(5)
end

local PULLED, OVER = 0.4, 0.34 -- how long it takes from where you were to the wall; and from there to the ground outside
local ROPE = 2.7 -- how far your middle is from its hand

local function towed(dt: number)
	local t = Body.tow :: Tow
	local root = Body.root :: BasePart
	local was = t.at
	t.t += dt
	local by, hand = t.by()
	if not by or not Body.alive then
		Body.cut()
		return
	end
	local at: Vector3
	if t.t < PULLED then
		-- not all at once: and then all at once
		local u = (t.t / PULLED) ^ 1.7
		at = t.from:Lerp(t.sill, u) + UP * (0.5 * sin(pi * u))
	elseif t.t < PULLED + OVER then
		local u = (t.t - PULLED) / OVER
		at = t.sill:Lerp(t.land, u) + UP * (max(0, t.sill.Y - t.land.Y) * (u - u * u) + 0.15 * (1 - u))
		if not t.through then
			t.through = true
			Body.jolt(2.4, (math.random() - 0.5) * 2, 3 * (if math.random() < 0.5 then 1 else -1))
			Ear.play("HitWood", t.sill + UP, { vol = 0.9 })
			Ear.play("Cloth", nil, { vol = 1 })
			Haptics.play("hurt", 0.9)
		end
	else
		if t.gone == 0 then
			-- and down
			t.gone = 0.01
			Body.jolt(3, (math.random() - 0.5) * 2, (math.random() - 0.5) * 3)
			Ear.play("BodyFall", nil, { vol = 1 })
			Haptics.play("land", 1)
		end
		-- as if you were on a rope
		local on = hand or (by - t.out * 1.2)
		local d = (on - was) * FLAT
		local far = max(0, d.Magnitude - ROPE)
		local go = if far > 0 then d.Unit * min(far, 34 * dt) else Vector3.zero
		at = was + go
		t.gone += go.Magnitude
		local floor = cast(at + UP * 2.2, -UP * 7)
		local y = if floor then floor.Position.Y else was.Y
		at = Vector3.new(at.X, was.Y + (y - was.Y) * min(1, dt * 16), at.Z)
		if floor and t.gone > t.next then
			-- you find every stone there is
			t.next = t.gone + 1.4 + 2.2 * math.random()
			local s = Surfaces.of(floor.Material, floor.Instance)
			Body.surface = s
			Body.jolt((math.random() - 0.6) * 1.6, (math.random() - 0.5) * 1.8, (math.random() - 0.5) * 2.6)
			Body.dip(1.4 + math.random())
			Ear.play("WeedDrag", nil, { vol = 0.5 })
			Ear.play("Cloth", nil, { vol = 0.7 })
			Haptics.play("drag", 0.8)
		end
	end
	if t.t < 0.75 then
		-- your head goes back, and there it is
		local d = by + UP * 9 - Body.cf.Position
		local flat = (d * FLAT).Magnitude
		local k = min(1, dt * 10)
		if flat > 0.5 then
			Body.yaw += clamp((math.atan2(-d.X, -d.Z) - Body.yaw + pi) % (2 * pi) - pi, -1.6, 1.6) * k
		end
		Body.pitch += (clamp(math.atan2(d.Y, max(flat, 3)), -0.2, 0.7) - Body.pitch) * k
	end
	t.at = at
	t.v = t.v:Lerp((at - was) / max(dt, 1 / 240), min(1, dt * 12))
	root.CFrame = CFrame.new(at + UP * 2.95) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = t.v * FLAT
	Body.feet = at
	footY, footV, fallV, airTime = at.Y, 0, 0, 0
	Body.vel, Body.grounded, Body.water = Vector3.zero, false, 0
	Body.crouch += (0 - Body.crouch) * min(1, dt * 10)
end

function Body.letGo()
	local l = Body.ladder
	if l then
		off(l.out * 1.4)
	end
end

-- Rungs down from the top, for whichever of them it is, and how far it's gone from the one to the next
local function between(l: Ladder, which: number, high: number): (number, number)
	local c = (l.at - high - 0.35) / (2 * RUNG) + which / 2
	local n = math.floor(c)
	local e = clamp((c - n - 0.62) / 0.38, 0, 1)
	e = e * e * (3 - 2 * e)
	return 2 * (n + e) - which, e
end
local function nearest(l: Ladder, which: number, high: number): number
	local j, e = between(l, which, high)
	return j + 2 * (math.round(e) - e)
end

-- Which rung a hand or a foot is on: each holds one while your weight goes two, and then goes for the next but one. which:
-- 0 or 1, for the two of them turn about. high: how far above your soles it likes to be. Also how far off the iron it is,
-- and how nearly it's on one of the rails at the top instead
function Body.rungAt(l: Ladder, which: number, high: number): (Vector3, number, number)
	local j, e = between(l, which, high)
	local hold = l.holds[high * 10 + which]
	if not hold then
		hold = { which = which, high = high, on = nearest(l, which, high) }
		l.holds[high * 10 + which] = hold
	end
	-- stop half way through a reach and you finish it: nobody hangs there with a hand in the air
	j += (hold.on - j) * l.still
	-- above the last of them there are the two sides to hold, which go on up
	return l.line + UP * min(1.9, -0.35 - j * RUNG), sin(pi * e) * (1 - l.still), clamp(-j, 0, 1)
end

local function clinging(dt: number)
	local l = Body.ladder :: Ladder
	local root = Body.root :: BasePart
	local go = if Body.alive and Body.frozen <= 0 then Input.move.Y else 0
	local want = if abs(go) < 0.12 then 0 else go * (if go > 0 then 4.4 else 5.4) * (1 - 0.45 * clamp((Body.effort - 0.7) / 0.3, 0, 1)) * (1 - 0.45 * Body.arm)
	l.v += (want - l.v) * min(1, dt * 9)
	l.at = clamp(l.at - l.v * dt, 0.6, l.deep + 0.6)
	l.still += ((if abs(l.v) < 0.35 then 1 else 0) - l.still) * min(1, dt * 10)
	for _, hold in l.holds do
		hold.on += (nearest(l, hold.which, hold.high) - hold.on) * min(1, dt * 12)
	end
	Body.effort = min(1.1, Body.effort + dt * max(0, l.v) * 0.022)
	-- your neck only goes round so far
	local face = math.atan2(l.out.X, l.out.Z)
	Body.yaw = face + clamp((Body.yaw - face + pi) % (2 * pi) - pi, -1.9, 1.9)
	local p = l.line + l.out * 1.15 + UP * (2.95 - l.at)
	root.CFrame = CFrame.new(p) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	Body.feet = p - UP * 2.95
	footY, footV = Body.feet.Y, 0
	Body.vel, Body.grounded = Vector3.zero, false
	Body.crouch += (0 - Body.crouch) * min(1, dt * 10)
	local n = math.floor(l.at / RUNG)
	if n ~= l.rung then
		l.rung = n
		local quick = clamp(abs(l.v) / 4.4, 0.25, 1)
		Ear.play("Rung", l.line - UP * l.at, { vol = 0.25 + 0.6 * quick * quick, pitch = 0.95 + 0.1 * math.random() })
		Body.noise("step", if quick < 0.6 then 38 else 49, if quick < 0.6 then 0.3 else 0.7)
		Body.jolt(-0.12 * quick, 0, (if n % 2 == 0 then 0.35 else -0.35) * quick)
		Haptics.play("step", 0.5 * quick)
	end
	local top = Land.water(p.X, p.Z, Sea.now())
	if l.v > 0.3 and l.at <= 1.1 then
		-- over the top
		Body.ladder = nil
		Body.climb = { t = 0, T = 0.75, from = p, mid = l.line + l.out * 0.5 + UP * 2.6, to = l.stand + UP * 2.95, low = false, ladder = nil }
		Ear.play("Cloth", nil, { vol = 0.8 })
	elseif l.v < -0.3 and (cast(p, -UP * 3.15) or top - Body.feet.Y > 4.35) then
		Body.letGo()
	end
end

local function footfall(weight: number, dt: number)
	local s = Body.surface
	local right = Vector3.new(cos(Body.yaw), 0, -sin(Body.yaw))
	local at = Body.feet + right * (0.32 * Body.side) + Body.vel * 0.06
	local bad = Body.ankle > 0.12 and Body.side == -1
	if Body.ankle > 0.12 and Body.side == 1 then
		weight *= 1 + 0.5 * Body.ankle -- the good foot comes down hard
	end
	table.insert(Body.steps, { at = at, side = Body.side, weight = weight, surface = s })
	local quiet = if Body.crouched then 0.42 else 1
	local v = Body.speed
	-- decibels at a metre: a careful step 34, a walk 46, a run 60
	local level = (if v < 5 then 31 + v * 1.1 elseif v < 8 then 42 + (v - 5) * 2 else 50 + (v - 8) * 1.25) + s.loud + (weight - 1) * 5 - (if Body.crouched then 5 else 0) + Body.tread
	local vol = clamp(0.16 + v * 0.055, 0.15, 1.05) * quiet * weight
	Ear.play(s.step, nil, { vol = vol, pitch = 0.94 + 0.06 * min(1, v / 10) })
	if Body.water > 0.25 then
		Ear.play("StepWater", nil, { vol = 0.35 + 0.5 * min(1, Body.water / 2) })
		if Body.water < 3 and v > 6 then
			Tide.splash(at + UP * Body.water, 0.16)
		end
		level = max(level, 54)
	end
	if v > 9 then
		Ear.play("Cloth", nil, { vol = 0.3 })
	end
	if Body.tread > 1.5 then
		Ear.play("PlateTink", nil, { vol = 0.03 * Body.tread * quiet, pitch = 0.6 })
	end
	if Body.puddle > 0.3 and Body.water <= 0.25 and s.name ~= "wood" and s.name ~= "moss" and s.name ~= "carpet" then
		Ear.play("StepWater", nil, { vol = (0.12 + 0.28 * min(1, v / 14)) * Body.puddle, pitch = 1.15 })
	end
	-- old boards complain, now and then, under a careful foot most of all
	if s.name == "wood" and math.random() < (if Body.crouched then 0.1 else 0.16) then
		Ear.play("FloorCreak", nil, { vol = 0.35 + 0.35 * weight })
		level += 5
	end
	if s.name == "leaves" and v > 4 and math.random() < (if v > 9 then 0.13 else 0.05) then
		Ear.play("TwigSnap", nil, { vol = 0.6 })
		level += 9
	end
	Body.noise("step", level, s.carry * (if Body.crouched then 0.5 else 1), at);
	(Body.stepped :: BindableEvent):Fire(s, vol, at)
	local m = Settings.motion
	local run = clamp((v - 8) / 8, 0, 1)
	Body.jolt(-(0.05 + 0.16 * run) * weight * m, 0, -Body.side * (0.03 + 0.1 * run) * m - (if bad then -0.35 * Body.ankle else 0) * m)
	if bad then
		Body.dip(1.5 * Body.ankle * m)
		if Body.ankle > 0.5 and math.random() < 0.3 then
			Ear.play("Pain", nil, { vol = 0.25 })
		end
	end
	-- (your own feet, only when they're giving you away: what's under your hands ought to be other people's)
	if v > 10 or s.loud > 6 then
		Haptics.play(if s.loud > 8 then "stomp" else "step", clamp(vol * 0.6, 0.2, 0.75))
	end
end

function Body.step(dt: number)
	table.clear(Body.steps)
	clock += dt
	loud = max(0, loud - dt * 60)
	local root, h = Body.root, Body.humanoid
	if not root or not h or not root.Parent then
		return
	end
	local motion = Settings.motion
	Body.pain = max(0, Body.pain - dt * 0.45)
	Body.daze = max(0, Body.daze - dt * 0.12)
	Body.loss = max(0, Body.loss - dt)
	Body.frozen = max(0, Body.frozen - dt)

	-- where you're looking --------------------------------------------------------------------------------
	if Body.alive then
		local slow = 1 - 0.45 * Body.leaning
		Body.yaw -= Input.look.X * slow
		Body.pitch = clamp(Body.pitch + Input.look.Y * slow, -1.38, 1.35)
		if Body.settle > 0 then
			-- your chin's on the ground: you're looking along it, whatever you were looking at
			Body.settle -= dt
			Body.pitch += (0.02 - Body.pitch) * min(1, dt * 7)
		end
		local bed = Body.bed
		if bed and bed.u >= 1 then
			-- on your back, with your head on a pillow
			local foot = math.atan2(-bed.at.LookVector.X, -bed.at.LookVector.Z)
			Body.yaw = foot + clamp((Body.yaw - foot + pi) % (2 * pi) - pi, -1.35, 1.35)
			Body.pitch = clamp(Body.pitch, -0.22, 1.25)
		end
	end
	local fwd = heading(Body.yaw)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)

	-- standing, crouching ----------------------------------------------------------------------------------
	-- one switch, whether it's a key, a controller or the button on the glass that flips it
	if Body.fallen then
		Body.crouched = true
	elseif Input.pressed.crouch and Input.enabled and not Body.bed then
		if Body.ladder then
			Body.letGo()
		elseif not Body.climb and not Body.aloft and not Body.tow then
			Body.crouched = not Body.crouched
		end
	elseif Input.run and Body.crouched and Input.move.Y > 0.4 then
		Body.crouched = false
	end
	local on = Body.climb ~= nil or Body.ladder ~= nil or Body.aloft ~= nil or Body.tow ~= nil or Body.seat ~= nil -- up something, or on the way
	if not Body.crouched and Body.crouch > 0.1 and not on then
		-- something overhead?
		if cast(Body.feet + UP * 1.2, UP * 4.4) then
			Body.crouched = true
		end
	end
	Touch.lit.crouch, Touch.lit.light = Body.crouched, Body.light
	if not on then
		local k = 1 - exp(-dt * (if Body.crouched then 9 else 7))
		local before = Body.crouch
		Body.crouch += ((if Body.crouched then 1 else 0) - Body.crouch) * k
		if abs(before - Body.crouch) > 1e-3 or h.HipHeight ~= 2 - 1.4 * Body.crouch then
			h.HipHeight = 2 - 1.4 * Body.crouch
		end
		if Body.crown then
			local solid = Body.crouch < 0.35
			if Body.crown.CanCollide ~= solid then
				Body.crown.CanCollide = solid
			end
		end
	end

	-- the ground --------------------------------------------------------------------------------------------
	local hip = h.HipHeight + root.Size.Y / 2
	local at = root.Position
	local top = Land.water(at.X, at.Z, Sea.now())
	if Body.climb then
		climbing(dt)
	elseif Body.ladder then
		clinging(dt)
		Body.water = max(0, top - Body.feet.Y)
		under = Body.water > 0.9
	elseif Body.aloft then
		flying(dt)
	elseif Body.tow then
		towed(dt)
	elseif Body.seat then
		sat(dt)
	elseif Body.swimming then
		Body.grounded = false
		footY, footV = at.Y - hip, 0
		Body.feet = Vector3.new(at.X, footY, at.Z)
		Body.water = max(0, top - footY)
		local bed = cast(at, -UP * 9)
		if bed and top - bed.Position.Y < 3.7 or Body.fallen or top < -100 then
			swim(false)
		end
	else
		local floor = cast(at, -UP * (hip + 1.6))
		local onto = floor and floor.Position.Y or -1e6
		local gap = at.Y - hip - onto
		local up = root.AssemblyLinearVelocity.Y
		if floor and gap < 0.55 then
			if not Body.grounded then
				Body.grounded = true
				local v = -fallV - 7 * min(3, max(0, top - onto)) -- (water breaks it, if there's enough)
				if v > 9 then
					local w = clamp(v / 24, 0.3, 2)
					Ear.play("Land", nil, { vol = clamp(v / 26, 0.25, 1.1) })
					Body.surface = Surfaces.of(floor.Material, floor.Instance)
					footfall(1 + w * 0.5, dt)
					Body.dip(v * 0.13)
					Body.jolt(-v * 0.035, 0, (math.random() - 0.5) * v * 0.02)
					Body.noise("land", 46 + v * 0.8 + Body.surface.loud, 0.8)
					Haptics.play("land", clamp(v / 30, 0.3, 1))
					if v > 30 then
						Net.Act:FireServer("fall", v)
						Body.stumble(fwd, clamp((v - 26) / 16, 0.4, 1.4))
						Ear.play("Pain", nil, { vol = 0.7 })
					end;
					(Body.landed :: BindableEvent):Fire(v)
				end
			end
			airTime, fallV = 0, 0
			Body.surface = Surfaces.of(floor.Material, floor.Instance)
			local y = onto
			-- (your feet find the bottom a good way above where they were kicking. You come up onto them, you're not thrown)
			footY, footV = Spring.num(footY, footV, y, 5.5 - 4 * Body.afloat, 1, dt)
			if abs(footY - y) > 2.2 then
				footY, footV = y, 0
			end
		else
			airTime += dt
			if airTime > 0.09 then
				Body.grounded = false
			end
			fallV = min(fallV, up)
			footY = at.Y - hip
			footV = up
		end
		Body.feet = Vector3.new(at.X, footY, at.Z)
		Body.water = max(0, top - footY)
		local wet = Body.water > 0.9
		if wet and not under and up < -7 then
			-- in you go
			local much = clamp(-up / 26, 0.3, 1.2)
			Ear.play("Splash", nil, { vol = 0.5 + 0.5 * much })
			Tide.splash(Vector3.new(at.X, top, at.Z) + heading(Body.yaw) * 1.4, 0.5 * much)
			Body.noise("splash", 58 + 14 * much, 0.2)
			Body.jolt(0.5 * much, 0, (math.random() - 0.5) * much)
			Haptics.play("land", 0.6 * much)
		end
		under = wet
		if Body.water > 4.15 and Body.alive and not Body.fallen and (not floor or top - onto > 4.1) then
			swim(true)
			riseV = clamp(up * 0.5, -14, 0)
			Ear.play("InCold", nil, { vol = 0.9 })
		end
	end
	Body.afloat += ((if Body.swimming then 1 else 0) - Body.afloat) * min(1, dt * 4)

	-- getting about -----------------------------------------------------------------------------------------
	local move = Input.move
	local m = min(1, move.Magnitude)
	if not Body.alive or Body.frozen > 0 or on or Body.brace > 0 or Body.bed then -- your feet are busy holding a door shut
		m = 0
	end
	local wish = Vector3.zero
	Body.sprinting = false
	-- run right out and you're spent till you've got a little of it back: not off and on again every other frame
	Body.winded = Body.effort >= (if Body.winded then 0.9 else 1)
	if m > 0.02 then
		local dir = (fwd * move.Y + right * move.X)
		dir = dir.Unit
		local ahead = dir:Dot(fwd)
		local top
		if Body.swimming then
			-- in all your clothes
			top = (if Input.run and Body.effort < 1 then 7 else 4.8 * min(1, m / 0.6)) * (1 - 0.3 * Body.cold)
		elseif Body.fallen then
			top = 4.1 * Body.haul -- an arm's length at a time
		elseif Body.crouched then
			top = 4.6 * min(1, m / 0.62) * Learned.sum.low
		elseif Input.run and ahead > 0.5 and not Body.winded and Body.ankle < 0.55 then
			top = 16.5 - 3.5 * clamp((Body.effort - 0.7) / 0.3, 0, 1)
			Body.sprinting = true
		else
			-- creep, walk, jog, by how far the thumb is
			top = if m < 0.3 then m / 0.3 * 3.2 elseif m < 0.62 then 3.2 + (m - 0.3) / 0.32 * 3.3 else 6.5 + (m - 0.62) / 0.38 * 5
			if Input.run then
				top = max(top, if Body.winded and ahead > 0.5 and Body.ankle < 0.55 then 11 else 8.5)
			end
		end
		top *= if ahead < -0.3 then 0.7 elseif ahead < 0.5 then 0.86 else 1
		top *= 1 - 0.42 * Body.ankle
		top *= if Body.swimming then 1 else 1 - 0.56 * min(1, Body.water / 3.4)
		top *= 1 - 0.3 * Body.daze
		top *= 1 - Worn.sum.slow
		if Body.leash then
			top = min(top, 4.5)
			Body.sprinting = false
		elseif Body.gripped > 0 then
			top = min(top, 3.8) -- blind, and with something on your back
			Body.sprinting = false
		end
		if Body.leaning > 0.3 then
			top = min(top, 1.2)
		end
		-- uphill costs you
		local n = cast(at, -UP * (hip + 1.5))
		if n then
			local climb = -(n.Normal * FLAT):Dot(dir)
			top *= 1 - clamp(climb, 0, 0.7) * 0.6
		end
		wish = dir * top
	end
	if Body.loss > 0 then
		wish *= 0.25
	end
	local dv = wish - Body.vel
	local rate = (if wish.Magnitude > Body.vel.Magnitude then 28 else 38) * (if Body.loss > 0 then 0.35 else 1) * (if Body.grounded then 1 else 0.25)
	if Body.swimming then
		rate = 6
		-- past the headlands there's a current, and it brings you back in
		local out = max(0, Body.feet.Z - 610) / 40
		Body.push = Vector3.new(0, 0, -5.5 * out * out)
	end
	Body.vel += if dv.Magnitude > rate * dt then dv.Unit * rate * dt else dv
	Body.push *= exp(-dt * 5)
	-- they're solid, and they push back
	local crowd = Body.crowd
	if crowd.Magnitude > 0.05 then
		local out = crowd.Unit
		Body.vel += out * max(0, -Body.vel:Dot(out)) * 0.85
	end
	local going = Body.vel + Body.push + crowd
	local foot = if Body.leash then Body.leash() else nil
	if foot then
		-- as far as your leg goes, and the last of that's not easy
		local off = (Body.feet - foot) * FLAT
		local d = off.Magnitude
		if d > 0.02 then
			local out = off / d
			local taut = clamp((d - 0.35 * Wrack.LEASH) / (0.65 * Wrack.LEASH), 0, 1)
			going -= out * (max(0, going:Dot(out)) * taut + max(0, d - Wrack.LEASH) * 9)
		end
	end
	if Body.swimming then
		-- your head's out of it, and not a lot else
		local lift = 0.13 * sin(clock * 1.7) + 0.1 * sin(Body.stroke * 2 * pi)
		local y, w = Spring.num(at.Y, riseV, top - 1.72 + lift, 0.85, 0.66, dt)
		riseV = clamp(w, -16, 9)
		root.AssemblyLinearVelocity = Vector3.new(going.X, clamp((y - at.Y) / max(dt, 1 / 240), -16, 9), going.Z)
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(at) * CFrame.Angles(0, Body.yaw, 0)
		local before = Body.stroke
		Body.stroke += dt * (0.16 + 0.085 * Body.speed)
		if (Body.stroke - 0.3) % 1 < (before - 0.3) % 1 and Body.speed > 1 then
			local hard = clamp(Body.speed / 7, 0.3, 1)
			Ear.play("Stroke", nil, { vol = 0.35 + 0.5 * hard, pitch = 0.92 + 0.12 * hard })
			Body.noise("swim", 44 + 12 * hard, 0.1)
			Tide.splash(Vector3.new(at.X, top, at.Z) + heading(Body.yaw) * 2, 0.1 * hard)
			Body.jolt(0.25 * hard, 0, (if math.floor(Body.stroke) % 2 == 0 then 0.2 else -0.2) * hard)
		end
	elseif not on then
		local s = going.Magnitude
		h.WalkSpeed = s
		h:Move(if s > 0.05 then going / s else Vector3.zero, false)
		local rot = CFrame.Angles(0, Body.yaw, 0)
		if root.CFrame.LookVector:Dot(fwd) < 0.99999 then
			root.CFrame = CFrame.new(root.Position) * rot
		end
	end
	-- what it's really managing, against walls and through brush
	local real = root.AssemblyLinearVelocity * FLAT
	Body.speed += (min(going.Magnitude, real.Magnitude + 0.5) - Body.speed) * min(1, dt * 14)
	Body.still = if Body.speed < 0.6 and not on then Body.still + dt else 0
	local acc = (going - lastVel) / max(dt, 1 / 240)
	lastVel = going
	Body.accel = Body.accel:Lerp(if acc.Magnitude > 60 then acc.Unit * 60 else acc, min(1, dt * 10))

	-- feet ----------------------------------------------------------------------------------------------------
	local v = Body.speed
	if Body.fallen or not Body.grounded or on then
		early = 0
	end
	if Body.fallen then
		Body.phase = math.floor(Body.phase)
	elseif (v > 0.7 or early > 0) and Body.grounded and not on then
		local long = (1.3 + 0.255 * v) * (if Body.crouched then 0.86 else 1) * (1 - 0.22 * Body.ankle)
		local hurry = if Body.ankle > 0.12 and Body.side == -1 then 1 + 0.7 * Body.ankle else 1
		local before = math.floor(Body.phase)
		-- (knocked, the foot that's in the air comes down early. Quickly, but it's still got to get there: everything about you
		-- goes by where you are in a step, and if that jumps then your legs, your arms and your eyes all do)
		local sooner = min(early, dt * 4)
		early -= sooner
		Body.phase += v / long * hurry * dt + sooner
		if math.floor(Body.phase) > before then
			Body.side = -Body.side
			early = 0
			footfall(1, dt)
		end
	elseif Body.phase % 1 > 0.02 and Body.phase % 1 < 0.98 then
		-- the last foot comes down, or goes back to where it was
		local comes = Body.phase % 1 > 0.35
		local to = if comes then math.ceil(Body.phase) else math.floor(Body.phase)
		if abs(to - Body.phase) > dt * 3 then
			Body.phase += (if comes then 3 else -3) * dt
		else
			Body.phase = to
			if comes then
				Body.side = -Body.side
				-- (if there's something for it to come down on)
				if Body.grounded and not on and not Body.swimming then
					footfall(0.55, dt)
				end
			end
		end
	elseif Body.phase % 1 >= 0.98 then
		-- it's as good as down, and the next one's the other foot
		Body.phase, Body.side = math.ceil(Body.phase), -Body.side
	end
	-- running on empty over rough ground
	if Body.sprinting and Body.effort > 0.9 and Body.grounded and math.random() < dt * (0.22 + 0.5 * Body.ankle) then
		Body.stumble((fwd + right * (math.random() - 0.5)).Unit, 0.75)
	end

	-- the head ------------------------------------------------------------------------------------------------
	local walk, run = clamp(v / 6.5, 0, 1), clamp((v - 8) / 8, 0, 1)
	local f = Body.phase % 1
	local up = -cos(2 * pi * f) * 0.078 * walk * (1 - run) - cos(2 * pi * (f - 0.38)) * 0.17 * run
	local stance = Body.side
	local sway = stance * sin(pi * f) * (0.05 * walk + 0.05 * run)
	local roll = -sway * 0.12
	if Body.ankle > 0.12 and stance == -1 then
		up -= sin(pi * f) * 0.2 * Body.ankle * walk
		roll += sin(pi * f) * 0.05 * Body.ankle * walk
	end
	-- standing isn't still: breath and balance
	local calm = 1 - walk
	local puff = sin(Body.breath)
	up += puff * (0.012 + 0.03 * min(1, Body.effort)) * (1 - 0.5 * run)
	local drift = Hash.wander(clock * 0.31, 5) * 0.02 * calm
	kick, kickv = Spring.vec(kick, kickv, Vector3.zero, 3.4, 0.5, dt)
	bump, bumpv = Spring.vec(bump, bumpv, Vector3.zero, 2.6, 0.62, dt)
	kick = Vector3.new(clamp(kick.X, -0.5, 0.5), clamp(kick.Y, -0.5, 0.5), clamp(kick.Z, -0.5, 0.5))
	bump = Vector3.new(0, clamp(bump.Y, -1.4, 0.6), 0)
	-- leaning into a turn, back from a stop
	local side = Body.accel:Dot(right)
	local lean = -clamp(side * 0.0011, -0.035, 0.035)
	local nod = -clamp(Body.accel:Dot(fwd) * 0.0008, -0.03, 0.03)
	local swim = Body.daze * 0.09
	local tremble = max(0, Body.effort - 0.75) * 0.006

	-- an ear to the wall
	local toWall = Vector3.zero
	Body.leaning += ((if Body.lean then 1 else 0) - Body.leaning) * min(1, dt * 5)
	local tilt, turn = 0, 0
	if Body.lean then
		local n = Body.lean.normal * FLAT
		local d = (Body.lean.at - (Body.feet + UP * 5)) * FLAT
		toWall = -n.Unit * max(0, (-d:Dot(n.Unit)) - 0.75)
		-- turn whichever cheek is nearer
		local s = if (-n):Dot(right) > 0 then 1 else -1
		listenYaw += (s - listenYaw) * min(1, dt * 6)
	end
	tilt = -listenYaw * 0.2 * Body.leaning
	turn = listenYaw * 0.5 * Body.leaning
	local held = if Body.held then 1 else 0

	Body.braced += (Body.brace - Body.braced) * min(1, dt * 9)
	Body.stooped += (min(Body.stoop, 2.95 - 2.3 * Body.crouch) - Body.stooped) * min(1, dt * (if Body.stoop > Body.stooped then 17 else 6.5))
	Body.outed += (Body.out - Body.outed) * min(1, dt * (if Body.out > Body.outed then 9 else 6))
	Body.seated += ((if Body.seat then 1 else 0) - Body.seated) * min(1, dt * 7)
	local height = 5.3 - max(2.3 * Body.crouch, 1.75 * Body.seated) - Body.stooped - 0.35 * Body.braced * (1 - Body.crouch)
	Body.startled = max(0, Body.startled - dt)
	Body.sag += ((if Body.leash then 0.45 + 0.55 * min(1, Body.startled * 2) + 0.25 * Body.strain_ else 0) - Body.sag) * min(1, dt * (if Body.startled > 0 then 14 else 5))
	height -= 0.85 * Body.sag * (1 - Body.crouch) * (1 - Body.low)
	Body.low += ((if Body.fallen then 1 - 0.5 * Body.lifted elseif Body.tow then 1 else 0) - Body.low) * min(1, dt * (if Body.fallen or Body.tow then 7 else 3))
	height += (1.15 + 0.12 * Body.haul - height) * Body.low
	-- your eyes go to what your hands and feet are doing, and come back
	local gx, gy = 0, 0
	local mark = if Body.alive then (if foot and Body.startled > 0 then foot + UP * 0.3 else Body.mark) else nil
	if mark then
		local d = mark - (Body.feet + UP * height)
		local flat = (d * FLAT).Magnitude
		gx = clamp(math.atan2(d.Y, max(flat, 0.4)) - Body.pitch, -0.8, 0.3) * 0.72
		if flat > 0.5 then
			gy = clamp((math.atan2(-d.X, -d.Z) - Body.yaw + pi) % (2 * pi) - pi, -0.6, 0.6) * 0.7
		end
	end
	local swift = min(1, dt * (if mark then 13 else 6))
	glanceX += (gx - glanceX) * swift
	glanceY += (gy - glanceY) * swift
	local seen = 0.45 + 0.55 * motion
	local fall = 0
	if not Body.alive then
		-- down on your side
		Body.dying = min(1, Body.dying + dt * 0.8)
		local e = Body.dying * Body.dying * (3 - 2 * Body.dying)
		height += (0.7 - height) * e
		fall = e
	end
	local tip, list = 0, 0
	if Body.seat then
		-- it goes over a bit, and you go with it, most of the way
		local u = Body.seat.at().UpVector
		tip, list = -math.asin(clamp(u:Dot(fwd), -1, 1)) * 0.7 * motion, -math.asin(clamp(u:Dot(right), -1, 1)) * 0.7 * motion
	end
	local eye = Body.feet + UP * (height + (up + drift) * motion + bump.Y) + right * (sway * motion) + toWall * Body.leaning + Body.heading(Body.yaw) * Body.outed
	local bed = Body.bed
	if bed then
		local k = clamp(bed.u, 0, 1)
		k = k * k * (3 - 2 * k)
		eye = Abed.path(if bed.up then eye else bed.from:Lerp(eye, k), bed.at, k)
	else
		-- don't put your head through anything. What's over it keeps it down, and what's beside it only keeps it from going that
		-- way: a tree you're brushing past isn't a ceiling. Both come on by degrees, so nothing jumps
		local neck = Body.feet + UP * (height - 0.3)
		local rise = eye.Y - neck.Y
		local over = cast(neck, UP * max(0.1, rise + 0.3))
		if over then
			rise = min(rise, max(over.Distance - 0.3, over.Distance * 0.4))
		end
		local out = (eye - neck) * FLAT
		local far = out.Magnitude
		if far > 0.001 then
			local by = cast(neck + UP * rise, out / far * (far + 0.25))
			if by then
				out *= max(0, by.Distance - 0.25) / far
			end
		end
		eye = neck + UP * rise + out
	end
	Body.cf = CFrame.new(eye)
		* CFrame.Angles(0, Body.yaw + glanceY * seen + kick.Y * motion + turn + Hash.wander(clock * 0.6, 9) * swim, 0)
		* CFrame.Angles(clamp(Body.pitch + glanceX * seen, -1.45, 1.45) + (kick.X + nod) * motion + Hash.wander(clock * 0.5, 11) * swim + Hash.wander(clock * 9, 3) * tremble - 0.12 * Body.leaning - 0.13 * Body.low, 0, 0)
		* CFrame.Angles(tip, 0, 0)
		* CFrame.Angles(0, 0, (roll + kick.Z + lean) * motion + tilt + list + Hash.wander(clock * 0.37, 13) * swim * 1.4 + 1.25 * fall + (0.16 + 0.05 * Hash.wander(clock * 0.5, 21)) * Body.low)
	local fov = 68 + 5 * clamp((v - 11) / 5, 0, 1) - 5 * held - 7 * Body.leaning - 6 * Body.pain * 0.5
	fov += (Body.narrowed - fov) * Body.narrow
	Body.fov += (fov - Body.fov) * min(1, dt * 6)

	-- keep the server's idea of you up to date
	local light = Body.light
	if Body.crouched ~= sentCrouch or light ~= sentLight or Body.aiming ~= sentAim then
		sentCrouch, sentLight, sentAim = Body.crouched, light, Body.aiming
		Net.Act:FireServer("me", Body.crouched, light, Body.aiming)
	end
end

return Body
