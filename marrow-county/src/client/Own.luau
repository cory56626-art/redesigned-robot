--!strict
--!optimize 2
-- What you see of yourself when you look down: jumper, trousers, boots. The feet are the ones the footsteps, the bob and
-- the noise come from: each lands on its beat, where the ground is, and stays put until the weight has gone past it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rig"))
local Walker = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Dressed = require(script.Parent.Dressed)
local Hands = require(script.Parent.Hands)
local Weed = require(script.Parent.Weed)
local Worn = require(script.Parent.Worn)

type Foot = { at: Vector3, normal: Vector3, yaw: number, from: Vector3, fromYaw: number, to: Vector3, move: number, lifted: boolean,
	show: Vector3, turn: number, tip: number, up: Vector3, -- where it is, whatever it's doing
	swung: number?, fromTip: number?, boot: Vector3? }

local Own = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local sin, cos, pi, clamp, min, max, abs = math.sin, math.cos, math.pi, math.clamp, math.min, math.max, math.abs

local rig: Rig.Rig?
local worn = ""
local folder: Folder
local suit: Dressed.Suit? = nil
local legA, legB, ankle, hipX, hipY, neckUp, chestUp = 1.46, 1.53, 0.25, 0.39, -0.06, 1.18, 0.73
local feet: { Foot } = {} -- left, right
local lastSide = 1
local lead = Vector3.zero -- how far ahead of you, and which way, a foot's landing
local got = 0 -- which one something's got hold of

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

local function onto(p: Vector3): (Vector3, Vector3)
	local hit = Body.cast(Vector3.new(p.X, Body.feet.Y + 1.7, p.Z), -UP * 4)
	if hit then
		return hit.Position, hit.Normal
	end
	return Vector3.new(p.X, Body.feet.Y, p.Z), UP
end

function Own.dress(look: string)
	if look == worn then
		return
	end
	local people = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("People")
	local from = people:FindFirstChild("you_" .. look) or people:FindFirstChild("you_a")
	if not from then
		return
	end
	folder = workspace:WaitForChild("World"):WaitForChild("Bodies") :: Folder
	if rig then
		rig.mesh:Destroy()
	end
	local mesh = from:Clone() :: MeshPart
	mesh.Name = "you"
	mesh.Anchored = true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.CastShadow, mesh.AudioCanCollide = false, false, false, false, false
	mesh.LocalTransparencyModifier = 1
	mesh.Parent = folder
	worn = look
	local r = Rig.read(mesh)
	local h, ix = r.home, r.index
	hipX = abs(h[ix.ThighR].Position.X)
	hipY = h[ix.ThighR].Position.Y - h[ix.Pelvis].Position.Y
	legA = (h[ix.CalfR].Position - h[ix.ThighR].Position).Magnitude
	legB = (h[ix.FootR].Position - h[ix.CalfR].Position).Magnitude
	ankle = h[ix.FootR].Position.Y + r.floor
	chestUp = (h[ix.Chest].Position - h[ix.Pelvis].Position).Magnitude
	-- the collar is the top of the model; the neck's joint is just under it
	neckUp = r.floor - h[ix.Chest].Position.Y + 0.04
	rig = r
	table.clear(feet)
end

local function plant(at: Vector3, yaw: number): Foot
	local p, n = onto(at)
	return { at = p, normal = n, yaw = yaw, from = p, fromYaw = yaw, to = p, move = 1, lifted = false, show = p, turn = yaw, tip = 0, up = n }
end

-- where it's got you, if anything has
function Own.ankle(): Vector3?
	local foot = feet[got] :: any
	return if foot and foot.show then foot.show + UP * 0.5 else nil
end
Weed.yours = Own.ankle

function Own.step(dt: number)
	local r = rig
	if not r then
		return
	end
	local shown = Body.alive and Hands.visible and not Body.fallen and Body.low < 0.25 and not Body.bed and not Body.seat
	r.mesh.LocalTransparencyModifier = if shown then 0 else 1
	local garb = suit or Dressed.new("own", folder)
	suit = garb
	Dressed.set(garb, r, Worn.names)
	if not shown then
		Dressed.step(garb, false)
		table.clear(feet)
		return
	end
	local ix, home, joints = r.index, r.home, r.joints
	-- bending down is your back to begin with, and then your knees
	local c = max(Body.crouch, clamp((Body.stooped - 1) / 1.9, 0, 1))
	local yaw = Body.yaw
	local fwd = Vector3.new(-sin(yaw), 0, -cos(yaw))
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local v = Body.speed
	local down = clamp(-Body.pitch, 0, 1.4)

	-- your neck is behind your eyes, and further behind when you bend it to look down
	local back = 0.36 + 0.42 * clamp((down - 0.5) / 0.6, 0, 1) * (1 - 0.6 * c)
	local eye = Body.cf.Position
	local neck = Vector3.new(eye.X, eye.Y - 0.22, eye.Z) - fwd * back
	local run = clamp((v - 8) / 8, 0, 1)
	-- holding a door: leaning into it with one foot well back, or sat back against it with both out in front
	local into = Body.braced * Body.against
	local lean = 0.05 + 0.4 * c + 0.1 * run + 0.55 * min(1, Body.stooped / 1.4) * (1 - 0.6 * c) + 0.42 * Body.outed + (if into > 0 then 0.3 else 0.16) * into
	local chest = neck - (UP * cos(lean) + fwd * sin(lean)) * neckUp
	local low = lean * 0.85
	local hips = chest - (UP * cos(low) + fwd * sin(low)) * chestUp

	-- the feet ----------------------------------------------------------------------------------------------------
	local neutral = Body.feet - fwd * (0.1 + 0.5 * c + 0.75 * into)
	local toe = 0.13
	-- (where the foot is, not its last footprint: at a run that's further behind you than this every other step)
	if #feet < 2 or (feet[1].show - Body.feet).Magnitude > 9 then
		feet = { plant(neutral - right * 0.3, yaw + toe), plant(neutral + right * 0.3, yaw - toe) }
	end
	local moving = v > 0.7 and Body.grounded and not Body.climb
	local flat = Body.vel * FLAT
	local dir = if flat.Magnitude > 0.3 then flat.Unit else Vector3.zero
	local long = (1.3 + 0.255 * v) * (if Body.crouched then 0.86 else 1)
	-- how much of each step the foot is on the ground for, and how far ahead it lands
	local on = 1 - 0.58 * clamp((v - 5) / 9, 0, 1)
	-- (it comes round to a new way of going, or the foot that's in the air would jump there)
	lead += (dir * min(long * on * 0.5, 1.45) - lead) * min(1, dt * 14)
	local f = Body.phase % 1
	for k = 1, 2 do
		local foot = feet[k]
		local s = if k == 1 then -1 else 1
		if not moving then
			foot.swung = nil
		end
		local at, turn, pitch, normal = foot.at, foot.yaw, 0, foot.normal
		local ladder = Body.ladder
		if ladder then
			-- a rung each, turn about
			local rung, clear = Body.rungAt(ladder, k - 1, 0)
			local r = Vector3.new(ladder.out.Z, 0, -ladder.out.X)
			at = rung + r * (0.3 * s) + ladder.out * (0.42 + 0.3 * clear) + UP * 0.07
			turn, pitch, normal = math.atan2(ladder.out.X, ladder.out.Z), -0.25 * clear, UP
			foot.at, foot.yaw, foot.from, foot.move, foot.lifted = at, turn, at, 1, true
		elseif Body.swimming then
			-- kicking, out behind
			local k2 = sin(Body.stroke * 4 * pi + (if s > 0 then pi else 0))
			local far = clamp(v / 5, 0.15, 1)
			at = hips - UP * (legA + legB - 0.35 - 0.9 * far) - fwd * (1.9 * far - 0.55 * k2 * (0.4 + 0.6 * far)) + right * (s * hipX * 1.2)
			turn, pitch, normal = yaw, -1.2 * far, UP
			foot.at, foot.yaw, foot.from, foot.move, foot.lifted = at, yaw, at, 1, true
		elseif not Body.grounded or Body.climb then
			-- nothing under them
			at = hips - UP * (legA + legB - 0.45 - (if s > 0 then 0.5 else 0)) + fwd * (0.25 + 0.2 * s) + right * (s * hipX)
			turn, pitch, normal = yaw, -0.5, UP
			foot.at, foot.yaw, foot.from, foot.move, foot.lifted = at, yaw, at, 1, true
		elseif moving then
			local mine = Body.side == s
			local since = if mine then f else 1 + f
			if mine and (lastSide ~= s or foot.lifted and since < 0.25) then
				-- this is the one that has just come down
				local p, nrm = onto(neutral + right * (0.3 * s) + lead)
				foot.at, foot.normal, foot.yaw, foot.lifted, foot.swung = p, nrm, yaw - s * toe, false, nil
				at, turn, normal = p, foot.yaw, nrm
			elseif foot.move < 1 and not foot.lifted then
				-- you've set off while it was still shifting about
				foot.at, foot.normal = onto(foot.at)
				at, normal = foot.at, foot.normal
			end
			if since >= on then
				if not foot.swung then
					-- however late it leaves, it leaves from where it is
					foot.lifted, foot.from, foot.fromYaw, foot.swung = true, foot.at, foot.yaw, min(since, 1.98)
				end
				local u = clamp((since - foot.swung) / (2 - foot.swung), 0, 1)
				local left = (2 - since) * long / max(v, 1)
				local to = neutral + Body.vel * FLAT * left + right * (0.3 * s) + lead
				local g = onto(to)
				local e = smooth(u) * 0.7 + u * 0.3
				at = foot.from:Lerp(g, e) + UP * (sin(pi * u) ^ 0.8 * (0.24 + 0.03 * v) + run * 0.9 * sin(pi * u) * (1 - u))
				turn = foot.fromYaw + wrap(yaw - s * toe - foot.fromYaw) * smooth(u)
				pitch = -(0.7 + 0.4 * run) * sin(pi * min(1, u * 1.7)) * (1 - u) + 0.28 * smooth((u - 0.6) / 0.4)
				normal = UP
			else
				-- the heel comes up as you go past
				local behind = (Body.feet - foot.at):Dot(dir)
				pitch = -clamp((behind - 0.6) / 1.4, 0, 1) * 0.9
			end
			foot.move = 1
		else
			-- standing about: a foot shifts only when it has to, and only one at a time
			local spot = neutral + right * (0.3 * s) - fwd * (0.55 * s * max(0, into))
			local off = (foot.at - spot) * FLAT
			local other = feet[3 - k]
			if foot.lifted then
				-- it was in the air when you stopped, so that's where it comes down from: not from its last footprint
				foot.move, foot.from, foot.fromYaw, foot.fromTip = 0, foot.show, foot.turn, foot.tip
				foot.lifted = false
			elseif foot.move >= 1 and other.move >= 1 and (off.Magnitude > 0.42 or abs(wrap(yaw - s * toe - foot.yaw)) > 0.6) then
				foot.move, foot.from, foot.fromYaw, foot.fromTip = 0, foot.at, foot.yaw, 0
			end
			if foot.move < 1 then
				foot.move = min(1, foot.move + dt / 0.24)
				local g, nrm = onto(spot)
				local u = foot.move
				at = foot.from:Lerp(g, smooth(u)) + UP * (sin(pi * u) * 0.16)
				turn = foot.fromYaw + wrap(yaw - s * toe - foot.fromYaw) * smooth(u)
				pitch = -0.35 * sin(pi * u) + (foot.fromTip or 0) * (1 - smooth(u))
				foot.at, foot.yaw, foot.normal = at, turn, nrm
				normal = UP
			end
		end
		foot.show, foot.turn, foot.tip, foot.up = at, turn, pitch, normal
	end
	lastSide = Body.side
	-- the one that isn't yours to move, for the moment
	local by = if Body.leash then Body.leash() else nil
	if by then
		if got == 0 then
			got = if ((feet[1] :: any).show - by).Magnitude < ((feet[2] :: any).show - by).Magnitude then 1 else 2
		end
		local foot = feet[got] :: any
		local p = onto(by)
		p = foot.at:Lerp(p, min(1, dt * 16)) + UP * (0.1 * Body.strain_ * (0.5 + 0.5 * sin(os.clock() * 17)))
		foot.at, foot.from, foot.move, foot.lifted = p, p, 1, false
		foot.show, foot.tip, foot.turn, foot.up = p, 0.35 * Body.strain_, yaw, UP
	else
		got = 0
	end
	-- the boot that's on its way down onto something
	local boot = Hands.stomping
	if boot then
		local foot = feet[2] :: any
		if boot.t < 0.05 or not foot.boot then
			foot.boot = foot.show
		end
		foot.show, foot.tip = Walker.boot(boot.t, foot.boot, boot.at, fwd, foot.show)
		foot.turn, foot.up = yaw - toe, UP
	else
		(feet[2] :: any).boot = nil
	end

	-- hips and back -------------------------------------------------------------------------------------------------
	local swing = if moving then sin((f - 0.5) * pi) * Body.side else 0
	local facing = CFrame.Angles(0, yaw, 0)
	local pelvis = CFrame.new(hips) * facing * CFrame.Angles(-low * 0.6, -swing * 0.1, 0)
	r.mesh.CFrame = pelvis * home[ix.Pelvis]:Inverse()
	Rig.put(r, ix.Pelvis, pelvis * home[ix.Pelvis].Rotation)
	local spineAt = (r.world[ix.Pelvis] * joints[ix.Spine].rest).Position
	Rig.put(r, ix.Spine, CFrame.new(spineAt) * facing * CFrame.Angles(-low, 0, 0) * home[ix.Spine].Rotation)
	Rig.put(r, ix.Chest, CFrame.new(chest) * facing * CFrame.Angles(-lean, 0, 0) * home[ix.Chest].Rotation)
	for _, n in { "UpArmL", "UpArmR" } do
		if ix[n] then
			Rig.carry(r, ix[n])
		end
	end

	-- legs ----------------------------------------------------------------------------------------------------------
	for k = 1, 2 do
		local foot = feet[k] :: any
		local s = if k == 1 then -1 else 1
		local n = if k == 1 then "L" else "R"
		local hip = pelvis:PointToWorldSpace(Vector3.new(s * hipX, hipY, 0))
		local ff = Vector3.new(-sin(foot.turn), 0, -cos(foot.turn))
		local up: Vector3 = foot.up
		local level = ff - up * ff:Dot(up)
		level = if level.Magnitude > 0.1 then level.Unit else ff
		local tip: number = foot.tip
		local toeDir = level * cos(tip) + up * sin(tip)
		local upF = up * cos(tip) - level * sin(tip)
		local ball = foot.show + level * 0.42
		local heel = ball - toeDir * 0.52 + upF * ankle * 0.95
		local fold = (fwd + right * (s * (0.14 + 0.35 * c)) + UP * 0.25 * c).Unit
		local knee, stop = Rig.reach(hip, heel, legA, legB, fold)
		Rig.put(r, ix["Thigh" .. n], Rig.aim(hip, knee, fold))
		Rig.put(r, ix["Calf" .. n], Rig.aim(knee, stop, fold))
		Rig.put(r, ix["Foot" .. n], Rig.aim(stop, stop + toeDir * 0.7 - upF * 0.21, upF))
	end
	Dressed.step(garb, true)
end

return Own
