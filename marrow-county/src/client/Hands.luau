--!strict
--!optimize 2
-- Your hands and what's in them. Whatever you hold is a weight on the end of your arms: it lags when you turn, dips
-- when you land and has to be hauled round to swing. Hands follow the thing they grip, and leave it to reach for the world.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bolted = require(Shared:WaitForChild("Bolted"))
local Grades = require(Shared:WaitForChild("Grades"))
local Guns = require(Shared:WaitForChild("Guns"))
local Hash = require(Shared:WaitForChild("Hash"))
local Craft = require(Shared:WaitForChild("Craft"))
local Items = require(Shared:WaitForChild("Items"))
local Moves = require(Shared:WaitForChild("Moves"))
local Net = require(Shared:WaitForChild("Net"))
local Rig = require(Shared:WaitForChild("Rig"))
local Spring = require(Shared:WaitForChild("Spring"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Walker = require(Shared:WaitForChild("Walker"))
local Learned = require(script.Parent.Learned)
local Aim = require(script.Parent.Aim)
local Body = require(script.Parent.Body)
local Dressed = require(script.Parent.Dressed)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Lamplight = require(script.Parent.Lamplight)
local Stave = require(script.Parent.Stave)
local Settings = require(script.Parent.Settings)
local Worn = require(script.Parent.Worn)

type Finger = { number }
type Pose = { f: Finger, i: Finger?, t: Finger, spread: number }
type Reach = { key: string, at: () -> CFrame, pose: string, w: number, want: number, rate: number, left: number, fold: Vector3?, -- fold: where the elbow goes meanwhile, in the camera's axes
	to: Vector3?, seen: Vector3?, out: CFrame?, late: Vector3?, turned: CFrame?, t: number?, -- where it was after last time, as it is and as you see it; where your hand had got to; and how far behind that is
}
type Swing = {
	phase: string, t: number, theta: number, w: number, d: Vector3, power: number, hits: { [any]: boolean }, freeze: number, last: Vector3?, lastMid: Vector3?,
	target: Vector3?, nail: { at: Vector3, normal: Vector3, done: () -> () }?, top: number, struck: boolean, aim: Vector3?, plan: Vector3?,
	low: boolean, waited: number, -- at something on the floor; how long it's been held up while you got over it
	far: number?, -- something long: how far off what it's meant for is
	wall: boolean, -- it's meant for a wall, which isn't going anywhere
	charge: number, big: boolean, -- how much of you is behind it so far, 0 to 1; and whether that was all of it when it went
	mark: Herd.Mark?, -- who it's for, to go after them with
	brush: { got: Herd.Hit, way: Vector3, power: number }?, -- somebody else it's met on the way there
	through: number, lean: number, -- how many it's gone through on its way; and how much further round you may be brought to face them
}
-- Something with more to it than a handle (Gun): where it's to be, and what each hand's doing about it meanwhile
export type Hold = {
	rest: CFrame, -- in the camera's axes
	slack: number, -- how far your steps, your breath and turning round carry it off that
	elbow: Vector3?, -- which way your right elbow goes (in the camera's axes), to get in behind it
	lean: number, -- and how far you've come forward into it
	turn: number, -- how far round your left shoulder's come to it
	finger: string, -- what the hand on the grip looks like
	right: (at: CFrame) -> (CFrame, string), left: (at: CFrame) -> (CFrame, string), -- given where the gun is: a wrist, and the fingers
	rightK: number, leftK: number, -- and how far each has gone to that, from where it would be anyway
}
export type Stomp = { t: number, id: number, where: string, at: Vector3, power: number, landed: boolean, held: number }

local Hands = {
	slung = false, blunt = false,
	bowGrip = nil :: CFrame?, bowPull = 0,
	ringing = 0, -- how long since you rang what's in your hand, if it's that sort of thing
	item = Items.all.fists, name = "", kit = nil :: string?, -- kit: how well made it is, and what's been bolted on to it (Grades)
	 wear = 1, up = 0, cf = CFrame.identity, head = Vector3.zero,
	light = false, torch = true, swing = nil :: Swing?, shoving = 0, push = 1, stomping = nil :: Stomp?, ending = nil :: { t: number, secs: number, stab: boolean, long: boolean, bare: boolean }?, -- one that never knew: how far through that you are
	 busy = 0, visible = true, benched = false, tie = 2, -- benched: what you were holding's on the bench; tie: how the end of it's held on
	flail = 0, set = 0, -- set: you've just got all of you behind it (goes away again)
	guard = 0, turn = 0, -- how far up it is in front of you (Guard); and how long since you knocked something aside with it
	struck = Instance.new("BindableEvent"), -- (what, power) when a swing lands on the world
	spent = Instance.new("BindableEvent"), -- shoving with nothing left to do it with
	poses = { L = "relax", R = "relax" } :: { [string]: string }, -- what the fingers are doing, for the others to see
	free = { L = true, R = true } :: { [string]: boolean }, -- hanging loose, with nothing in it
	flare = nil :: { t: number, fling: number?, plain: boolean? }?, flareAt = CFrame.identity, -- a flare in your left hand: since when, and since when it's been on its way out of it (plain: or it's a tin, or a pebble)
	both = false, -- there's one in each of them, and nothing left over for the torch
	capAt = 1.9, -- how far out the light from the lamp on your hat begins
	jarred = 0, -- something's caught you on the head, and the lamp on it isn't sure about that. How long since, coming down to nothing
	hold = nil :: Hold?, frame = CFrame.identity, running = 0, -- what Gun wants; where the gun got to; and how much of a run you're at
	bend = nil :: { deep: number, at: Vector3?, out: number? }?, -- something low they're busy with, how far down to it that has you, and how far forward
}

local rig: Rig.Rig
local rest_: { { part: BasePart, at: CFrame, loose: boolean } }, pin = {}, CFrame.identity -- what's on the end of it, and what that turns on when it's loose
local tool: BasePart?, torchPart: BasePart?
local toolAt, torchAt, gripAt = CFrame.identity, CFrame.identity, CFrame.identity -- gripAt: the wrist, on a gun
local folder: Folder
local suit: Dressed.Suit? = nil -- and what's on over them
local wantName: string?, wantKit: string? = nil, nil
local alternate = 1
local clock = 0

local CAM = CFrame.identity
local off, offv = Vector3.zero, Vector3.zero -- where it is, compared with where it should be, in the camera's axes
local rot, rotv = Vector3.zero, Vector3.zero -- and how it's turned
local lastCam: CFrame? = nil
local bowPose, bowHand, lowerBow = CFrame.identity, CFrame.identity, 0
local wall = 0
local reaches: { [string]: { Reach } } = { L = {}, R = {} }
local fingers: { [string]: { number } } = { L = table.create(15, 0.3), R = table.create(15, 0.3) }
local pumping = 0
local stride = 0 -- which arm is forward: 1, the right; -1, the left
local torchUp = 0 -- and the torch, from your belt to where you hold it
local flung = 0 -- and a hand that's gone out to save you, on its way there
-- what's in your hand can be sent somewhere else altogether from one moment to the next: round to the other side, at somebody,
-- or back where it was with the swing half done. It still has to get there from where it's been
local shown: CFrame? = nil -- where it was, in the camera's axes
local late_, lateTurn, lateT, lateFor = Vector3.zero, CFrame.identity, 1, 1 -- how far behind it is, and for how much longer
local sent: { swing: Swing?, struck: boolean, way: Vector3? } = { swing = nil, struck = false, way = nil }
local fist = 0 -- how far a bare hand's gone from hanging there to hitting something
local again: { at: number, target: Vector3?, mark: Herd.Mark?, low: boolean, loose: boolean, wall: boolean }? = nil -- asked for another before the last one was over; loose: and let go
local choke = 0 -- how far something long's been drawn back through your hands, for want of room
local rest = CFrame.new(0.6, -0.62, -1.15)
local wrists: { [string]: CFrame } = {}

local UP = Vector3.yAxis
local sin, cos, pi, clamp, min, max, exp = math.sin, math.cos, math.pi, math.clamp, math.min, math.max, math.exp

-- each: how far the three joints of the fingers bend (first finger can differ), the thumb, and how spread they are
local POSES: { [string]: Pose } = {
	relax = { f = { 0.32, 0.5, 0.35 }, t = { 0.12, 0.2, 0.2 }, spread = 0.02 },
	grip = { f = { 0.95, 1.3, 0.75 }, i = { 0.85, 1.15, 0.7 }, t = { 0.5, 0.45, 0.5 }, spread = 0 },
	fat = { f = { 0.7, 0.95, 0.65 }, i = { 0.62, 0.9, 0.6 }, t = { 0.38, 0.35, 0.4 }, spread = 0.02 },
	fist = { f = { 1.35, 1.6, 1.0 }, t = { 0.55, 0.7, 0.7 }, spread = 0 },
	flat = { f = { 0.02, 0.08, 0.05 }, t = { -0.12, 0.05, 0.05 }, spread = 0.09 },
	splay = { f = { 0.1, 0.25, 0.2 }, t = { -0.25, 0.1, 0.1 }, spread = 0.17 },
	hook = { f = { 0.55, 1.0, 0.6 }, t = { 0.1, 0.2, 0.2 }, spread = 0.03 },
	pinch = { f = { 0.6, 0.8, 0.5 }, i = { 0.7, 0.75, 0.35 }, t = { 0.42, 0.35, 0.3 }, spread = 0 },
	trigger = { f = { 0.95, 1.3, 0.75 }, i = { 0.2, 0.62, 0.4 }, t = { 0.42, 0.5, 0.45 }, spread = 0 },
	round = { f = { 0.62, 0.95, 0.6 }, i = { 0.5, 0.66, 0.3 }, t = { 0.4, 0.3, 0.12 }, spread = 0 },
	knob = { f = { 0.8, 1.25, 0.7 }, i = { 0.72, 1.2, 0.6 }, t = { 0.3, 0.3, 0.3 }, spread = 0 },
	pull = { f = { 1.0, 1.35, 0.8 }, i = { 0.42, 1.0, 0.55 }, t = { 0.46, 0.55, 0.5 }, spread = 0 },
	-- a small gun: your finger along the side of it until there's something to shoot, and then in through the guard
	ready = { f = { 0.95, 1.3, 0.75 }, i = { -0.15, 0.06, 0.05 }, t = { 0.42, 0.5, 0.45 }, spread = 0 },
	draw = { f = { 1.0, 1.35, 0.8 }, i = { 0.24, 0.66, 0.5 }, t = { 0.46, 0.55, 0.5 }, spread = 0 },
}
local NAMES = { "Index", "Middle", "Ring", "Pinky" }

-- Something long: which way it points as you go along, and which way the knuckles of the hand behind it face
local POLE = Vector3.new(0.02, 0.5, -0.87).Unit
local function under(y: Vector3): Vector3
	local w = Vector3.new(-0.55, -0.8, 0)
	return (w - y * w:Dot(y)).Unit
end
local UNDER = under(POLE)

-- How each thing is carried when nothing's happening: where the leading hand is and which way the shaft points
local function carry(item: Items.Item): (CFrame)
	if item.name == "fists" then
		return CFrame.new(0.72, -1.15, -0.95) * CFrame.Angles(-0.6, 0.1, 0.25)
	elseif item.gun then
		return CFrame.new(0.42, -0.7, -0.9) * CFrame.Angles(-0.2, 0.15, 0)
	elseif item.thrust then
		-- pointing where you're going, and up out of the way of it
		return CFrame.fromMatrix(Vector3.new(0.55, -1.02, -0.45), POLE:Cross(-UNDER), POLE, -UNDER)
	elseif item.second then
		if item.mass > 3.5 then
			return CFrame.new(0.38, -0.86, -1.12) * CFrame.Angles(-0.75, 0.55, 0.9)
		end
		return CFrame.new(0.5, -0.74, -1.12) * CFrame.Angles(-0.4, 0.15, -0.3)
	end
	return CFrame.new(0.66, -0.64, -1.2) * CFrame.Angles(-0.42, 0.18, 0.16)
end

-- Whose arms these are: the same jumper and skin the others see on you
local worn = ""
function Hands.dress(look: string)
	if look == worn then
		return
	end
	local people = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("People")
	local from = people:FindFirstChild("arms_" .. look) or people:WaitForChild("arms_a")
	local mesh = from:Clone() :: MeshPart
	mesh.Name = "arms"
	mesh.Anchored = true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.CastShadow = false, false, false, false
	mesh.Parent = folder
	if worn ~= "" then
		rig.mesh:Destroy()
	end
	worn = look
	rig = Rig.read(mesh)
end

function Hands.start()
	folder = workspace:WaitForChild("World"):WaitForChild("Bodies") :: Folder
	local kit = ReplicatedStorage:WaitForChild("Kit")
	Hands.dress("a")
	Lamplight.start(folder)
	local t = kit:WaitForChild("Props"):FindFirstChild("torch")
	if t then
		local p = t:Clone() :: BasePart
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = folder
		torchPart = p
		torchAt = Items.offset(Items.all.torch, p.Size.Y)
	end
end

local function swap(name: string, on: string?)
	if tool then
		tool:Destroy()
		tool = nil
	end
	table.clear(rest_)
	Hands.name, Hands.kit = name, on
	Hands.item = Grades.item(name, on)
	local mesh = Hands.item.mesh
	local gun = Hands.item.gun
	if gun then
		gripAt = Guns.wrist(gun) -- (it's in pieces, and they're Gun's to put together)
	elseif name ~= "" and mesh then
		local from = (ReplicatedStorage :: any).Kit.Props:FindFirstChild(mesh)
		if from then
			local p = from:Clone() :: BasePart
			p.Name = mesh
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Parent = folder
			tool = p
			toolAt = Items.offset(Hands.item, p.Size.Y)
			if Hands.item.made then
				rest_ = Craft.dress(p, name, Hands.tie, (ReplicatedStorage :: any).Kit.Props)
				pin = Craft.pin(name, p.Size.Y)
			end
			for _, x in Bolted.on(p, name, on, true) do
				table.insert(rest_, x)
			end
		end
	end
	rest = carry(Hands.item)
end

-- How the end of it's tied on, if it's one of those
function Hands.tied(tie: number)
	if tie ~= Hands.tie then
		Hands.tie = tie
		if Hands.item.made then
			swap(Hands.name, Hands.kit)
		end
	end
end

-- The end's come off it, and this is what you're left holding
function Hands.shed(handle: string)
	swap(handle)
	wantName = nil
end

-- What should be in hand from now on. The old thing goes down out of sight and the new one comes up.
function Hands.equip(name: string, on: string?)
	if name ~= (wantName or Hands.name) then
		wantName, wantKit = name, on
		Hands.swing = nil
	elseif wantName then
		wantKit = on
	elseif on ~= Hands.kit then
		swap(name, on) -- (the same one, and something's been done to it)
	end
end

function Hands.reach(side: string, key: string, at: () -> CFrame, pose: string, time: number, hold: number, fold: Vector3?)
	for _, r in reaches[side] do
		if r.key == key then
			r.at, r.pose, r.want, r.left, r.rate, r.fold = at, pose, 1, hold, 1 / max(time, 0.05), fold
			return
		end
	end
	table.insert(reaches[side], { key = key, at = at, pose = pose, w = 0, want = 1, rate = 1 / max(time, 0.05), left = hold, fold = fold })
end

function Hands.letGo(key: string)
	for _, list in reaches do
		for _, r in list do
			if r.key == key then
				r.want = 0
			end
		end
	end
end

function Hands.reaching(key: string): boolean
	for _, list in reaches do
		for _, r in list do
			if r.key == key and r.want > 0 then
				return true
			end
		end
	end
	return false
end

-- whether anything but that has a use for this hand
function Hands.wanted(side: string, but: string): boolean
	for _, r in reaches[side] do
		if r.key ~= but and r.want > 0 then
			return true
		end
	end
	return false
end

-- how far along the way to it a hand is
function Hands.reached(key: string): number
	for _, list in reaches do
		for _, r in list do
			if r.key == key then
				return r.w
			end
		end
	end
	return 0
end

-- A palm laid on something. at: the point; out: which way the surface faces; up: which way the fingers point
function Hands.palm(side: string, at: Vector3, out: Vector3, up: Vector3): CFrame
	local z = -out.Unit
	local y = (up - z * up:Dot(z))
	y = if y.Magnitude > 0.05 then y.Unit else UP
	local x = y:Cross(z)
	return CFrame.fromMatrix(at + out * 0.07 - y * 0.3, x, y, z)
end

local grasp = Rig.grasp
Hands.grasp = grasp

-- Swinging ------------------------------------------------------------------------------------------------------

-- Where a swing has got to, as a frame for the thing being swung, in the camera's axes
local function arc(s: { theta: number, d: Vector3, aim: Vector3?, far: number? }, item: Items.Item, long: number): CFrame
	local F = Vector3.new(0, 0, -1)
	if s.aim then
		F = s.aim
	end
	if item.thrust then
		-- from back beside your hip, straight at it
		local e = clamp((s.theta + 1.6) / 2.6, 0, 1.06)
		local at = Vector3.new(0.62, -1.02, 0.2):Lerp(Vector3.new(0.3, -0.54, 0) + F * 1.3 * long, e)
		local y = (F * max(3.4, s.far or 9) - at).Unit
		local w = under(y)
		return CFrame.fromMatrix(at, y:Cross(-w), y, -w)
	end
	local d = s.d - F * s.d:Dot(F)
	d = d.Unit
	local th = s.theta
	-- the hands lead the head coming in and fall behind it going away
	local lag = if th < 0 then 1.05 * min(1, -th / 1.6) else -0.7 * min(1, th / 1.2)
	local ha = th + lag
	local two = item.second ~= nil
	local C = Vector3.new(if two then 0.12 else 0.34, -0.58, -0.35)
	local R = (if two then 0.72 else 0.86) * long
	local shaft = F * cos(th) + d * sin(th)
	local along = d * cos(th) - F * sin(th)
	local hand = C + (F * cos(ha) + d * sin(ha)) * R
	-- wound back, the hands come up beside the head rather than through it
	if th < -0.6 then
		local k = min(1, (-th - 0.6) / 1.2)
		hand += Vector3.new(0.22 * -math.sign(s.d.X + 1e-3) * k * (if two then 0.6 else 1), 0.34 * k, -0.5 * k)
	end
	local y = shaft.Unit
	local z = -along.Unit
	return CFrame.fromMatrix(hand, y:Cross(z), y, z)
end

-- A fist up beside your face, palm in, with the outside of your arm toward them
local function raised(side: string, at: Vector3): CFrame
	local s = if side == "R" then 1 else -1
	return CFrame.new(at) * CAM.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.4, 0.1 * s, 0.9 * s).Unit, Vector3.new(-0.2 * s, 0.97, -0.05).Unit)
end

local OVER = Vector3.new(-0.35, -0.94, 0)
-- how far round a swing has to have come before the walls can stop it. Anything it brushes sooner is beside or behind you,
-- and you pull your elbows in for that
local COMING = -0.62

-- Which way there's room for. Left to itself a swing comes back the other way each time, but in a corner, a hall or a
-- doorway that only knocks on the wall: then it comes from the other side, or straight down, whichever gets furthest.
-- (With nobody to hit, whatever's in the way is what the swing is for.)
-- big: with all of you behind it. Something heavy comes down on them; an edge goes round, as level as it can
local function room(target: Vector3?, big: boolean?): Vector3
	local item = Hands.item
	local side = if alternate > 0 then Vector3.new(-0.86, -0.5, 0) else Vector3.new(0.92, -0.28, 0)
	local other = if alternate > 0 then Vector3.new(0.92, -0.28, 0) else Vector3.new(-0.86, -0.5, 0)
	local over = item.mass > 3
	if big then
		local family = Moves.family(item)
		if family == "cleave" then
			side, other = Vector3.new(math.sign(side.X) * 0.97, -0.2, 0), Vector3.new(math.sign(other.X) * 0.97, -0.2, 0)
		end
		over = over or family == "crush"
	end
	if not target then
		return if over then OVER else side
	end
	local eye = CAM.Position
	local aim = CAM:PointToObjectSpace(target).Unit
	local best, far = side, -9
	for _, d in if over then { OVER, side, other } else { side, other, OVER, Vector3.new(0.12, 0.99, 0) } do
		local s: { theta: number, d: Vector3, aim: Vector3?, far: number? } = { theta = 0, d = d.Unit, aim = aim, far = nil }
		local got, last = 0, nil :: Vector3?
		for k = 0, 5 do
			s.theta = COMING + 0.13 * k
			local head = (CAM * arc(s, item, 1.12) * CFrame.new(0, item.head, 0)).Position
			if Body.cast(eye, head - eye) or (last and Body.cast(last, head - (last :: Vector3))) then
				break
			end
			got += 1
			last = head
		end
		if got > far then
			best, far = d.Unit, got
		end
		if got == 6 then
			break
		end
	end
	return best
end

-- Who that is, if it's anybody
local function whose(target: Vector3?, wall: boolean?): Herd.Mark?
	return if target and not wall then Herd.mark(target) else nil
end

-- low: it's on the floor. Then there's only one way to hit it, and that's to bend your back and bring it straight down.
-- wall: it's part of a wall, and it's the wall you mean to hit
function Hands.wind(swipe: Vector2, target: Vector3?, low: boolean?, wall: boolean?)
	if Hands.swing and Hands.swing.phase ~= "wind" and not Hands.swing.nail then
		again = { at = clock, target = target, mark = whose(target, wall), low = low == true, loose = false, wall = wall == true }
	end
	if Hands.swing or wantName or Hands.up < 0.6 or Body.climb or Body.ladder or Hands.stomping or Hands.ending or Hands.item.gun or Hands.item.bow or Hands.item.bell or (Hands.turn > 0 and Hands.turn < 0.2) then
		if Hands.turn > 0 then
			again = { at = clock, target = target, mark = whose(target, wall), low = low == true, loose = false, wall = wall == true } -- (as soon as it's come round)
		end
		return
	end
	again = nil
	local down = low == true
	local straight = Hands.item.thrust == true
	Hands.swing = { phase = "wind", t = 0, theta = -0.5, w = 0, d = Vector3.new(-1, 0, 0), power = 0, hits = {}, freeze = 0, last = nil, lastMid = nil, target = target, nail = nil, top = if straight then -1.6 elseif down then -2.4 else -1.95, struck = false, aim = nil, plan = if down or straight then OVER else room(target), low = down, waited = 0, far = nil, wall = wall == true, charge = 0, big = false, through = 0, lean = 0 }
	Ear.play("Cloth", nil, { vol = 0.35 })
	Body.effort = min(1.2, Body.effort + Hands.item.effort * 0.25)
end

function Hands.release(swipe: Vector2, target: Vector3?, low: boolean?, wall: boolean?)
	local s = Hands.swing
	if again then
		again.loose, again.target, again.mark, again.low, again.wall = true, target, whose(target, wall), low == true, wall == true
	end
	if not s or s.phase ~= "wind" or s.nail then
		return
	end
	Hands.set = 0
	-- a drag, a moving mouse or a pushed stick says which way; otherwise it comes back the other way each time
	local d
	s.low, s.wall = low == true, wall == true
	s.big = s.charge >= 0.9
	if s.low or Hands.item.thrust then
		d = OVER
	elseif swipe.Magnitude > 0.3 then
		d = Vector3.new(swipe.X, swipe.Y, 0).Unit
	else
		d = room(target, s.big and not s.wall)
	end
	alternate = if d.X < 0 then -1 else 1
	s.d = d
	s.target, s.mark = target, whose(target, wall);
	(s :: any).ready = true
	s.power = min(0.3, swipe.Magnitude * 0.18)
end

-- Drives a nail: straight back and straight down onto it
function Hands.tap(at: Vector3, normal: Vector3, power: number, done: () -> ())
	if (Hands.swing and not Hands.swing.nail) or wantName or Hands.up < 0.7 then
		return false
	end
	if Hands.swing and Hands.swing.phase ~= "follow" then
		return false
	end
	Hands.swing = { phase = "wind", t = 0, theta = 0, w = 0, d = Vector3.new(0, -1, 0), power = power, hits = {}, freeze = 0, last = nil, lastMid = nil, target = nil, nail = { at = at, normal = normal, done = done }, top = 0, struck = false, aim = nil, plan = nil, low = false, waited = 0, far = nil, wall = false, charge = 0, big = false, through = 0, lean = 0 }
	return true
end

-- How much of you there is to put behind something: it goes with your breath, and with a bad arm
local function might(): number
	return clamp(1.3 - 0.8 * Body.effort, 0.35, 1) * (1 - 0.35 * Body.arm)
end

-- something long, up across you with its back end going round; and the back end of it in somebody's face
local CROSS = CFrame.lookAlong(Vector3.new(0.5, -0.55, -0.78), Vector3.new(-0.78, 0.52, -0.35))
local BUTT = CFrame.lookAlong(Vector3.new(0.08, -0.48, -1.24), Vector3.new(-0.64, 0.2, 0.74))
local SHOVED, OUT = 0.13, 0.56 -- when the hands get there, and when they're back

-- Both hands out, with your weight behind them. It always buys you a few steps, and it always costs you some breath.
function Hands.shove(): boolean
	if Hands.shoving > 0 or Hands.stomping or Hands.ending or Body.climb or Body.ladder or Body.swimming or (Hands.swing and Hands.swing.phase == "strike") then
		return false
	end
	Hands.swing = nil
	Hands.shoving = 0.001
	Hands.push = might() * (if Body.sprinting then 1.18 else 1)
	if Body.effort > 0.92 then
		(Hands.spent :: BindableEvent):Fire()
	end
	Body.effort = min(1.2, Body.effort + 0.1)
	Body.strain = 0.8
	Ear.play("WhooshMid", nil, { vol = 0.35, pitch = 0.8 })
	Ear.play("Cloth", nil, { vol = 0.8 })
	if Hands.push > 0.55 then
		Ear.play("Grunt", nil, { vol = 0.3 + 0.35 * Body.effort, delay = 0.06 })
	end
	Body.noise("body", 46, 0.2)
	-- into it: enough of a step to reach whoever it's for
	local first = Herd.front(CAM.Position, CAM.LookVector, 5.8)[1]
	local far = if first then ((first.pos - Body.feet) * Vector3.new(1, 0, 1)).Magnitude else 3.6
	Body.push += Body.heading(Body.yaw) * clamp((far - 2.5) * 5.4, 2.5, 13)
	Body.jolt(-0.35, 0, 0)
	return true
end

-- Something's just come down on what you're holding up
function Hands.knocked(hard: number)
	offv += Vector3.new((math.random() - 0.5) * 2, -0.8, 3.4) * hard
	rotv += Vector3.new(2.6, (math.random() - 0.5) * 3, (math.random() - 0.5) * 4) * hard
end

-- One boot, straight down, on something that can't get out of the way
function Hands.stomp(id: number, where: string, at: Vector3): boolean
	if Hands.stomping or Hands.ending or Hands.shoving > 0.3 or Body.climb or Body.ladder or not Body.grounded or (Hands.swing and Hands.swing.phase == "strike") then
		return false
	end
	Hands.swing = nil
	Hands.shoving = 0
	Hands.stomping = { t = 0, id = id, where = where, at = at, power = might(), landed = false, held = 0 }
	Body.effort = min(1.2, Body.effort + 0.11)
	Body.strain = 0.8
	Ear.play("Cloth", nil, { vol = 0.8, pitch = 0.9 })
	-- a step in, until it's under your boot
	local flat = (at - Body.feet) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.1 then
		Body.push += flat.Unit * clamp((flat.Magnitude - 1.15) * 5.4, -3, 15)
	end
	Body.jolt(0.45, 0, -0.25)
	Net.Act:FireServer("boot", at)
	return true
end

-- Drawn back, and in; or up, and down
function Hands.end_(e: { t: number, secs: number, stab: boolean, long: boolean }, base: CFrame): CFrame
	local go = e.secs - 0.09
	local back = clamp(e.t / (go * 0.6), 0, 1)
	local on = clamp((e.t - go) / 0.09, 0, 1)
	local off = clamp((e.t - e.secs - 0.1) / 0.24, 0, 1)
	back, off = back * back * (3 - 2 * back), off * off * (3 - 2 * off)
	local up, down
	if e.long then
		up = CFrame.new(0.5, -0.72, -0.05) * CFrame.Angles(-1.3, 0.02, 0)
		down = CFrame.new(0.32, -0.6, -1.05) * CFrame.Angles(-1.44, 0.1, 0)
	elseif e.stab then
		up = CFrame.new(0.5, -0.78, -0.42) * CFrame.Angles(-1.15, 0.05, 0)
		down = CFrame.new(0.2, -0.52, -1.35) * CFrame.Angles(-1.4, 0.18, 0)
	else
		up = CFrame.new(0.46, 0.02, -0.62) * CFrame.Angles(0.75, 0, -0.25)
		down = CFrame.new(0.16, -0.34, -1.05) * CFrame.Angles(-1.05, 0.1, 0.2)
	end
	return base:Lerp(up, back):Lerp(down, on):Lerp(base, off)
end

local function stomping(dt: number)
	local s = Hands.stomping
	if not s then
		return
	end
	s.at = Herd.part(s.id, s.where) or s.at
	local far = ((s.at - Body.feet) * Vector3.new(1, 0, 1)).Magnitude
	if s.t >= 0.2 and not s.landed and far > 2.1 and s.held < 0.28 then
		-- not over it yet: the boot stays up while the rest of you gets there
		s.held += dt
		Body.push += ((s.at - Body.feet) * Vector3.new(1, 0, 1)).Unit * dt * 26
	else
		s.t += dt
	end
	if not s.landed and s.t >= Walker.STAMP then
		s.landed = true
		local met = Herd.stomp(s.id, s.where, CAM.LookVector, s.power)
		Body.dip(if met then 1.7 else 2.4)
		Body.jolt(-0.9 * s.power, 0, 0.55)
		offv += Vector3.new(0, -1.1, 0)
		rotv += Vector3.new(-1.2, 0, 0.6)
		Haptics.play(if met then "hit" else "land", 0.5 + 0.5 * s.power)
		if met then
			Body.noise("land", 58, 0.7, s.at)
			if s.power > 0.6 and Body.effort > 0.35 then
				Ear.play("Grunt", nil, { vol = 0.3 + 0.3 * Body.effort })
			end
		else
			Ear.play("Land", nil, { vol = 0.8 })
			Body.noise("land", 64, 0.8)
		end
	end
	if s.t > Walker.STAMPED then
		Hands.stomping = nil
	end
end

local stretch = Items.stretch

-- It's landed on somebody
local function land(s: Swing, got: Herd.Hit, way: Vector3, power: number)
	local item, head = Hands.item, Hands.head
	s.brush = nil
	if item.thrust and (got.at - head).Magnitude > 1.5 then
		power *= 0.35 -- it's past the point: that's only a stick in the ribs
	end
	s.hits[got.id] = true
	local big = if s.big then Moves.heavy(item) else nil
	-- a good edge with your weight behind it goes on through to whoever's next
	local on = big ~= nil and big.carry > 0 and s.through == 0 and not got.hard
	if s.through > 0 and big then
		power *= big.carry
	end
	s.struck = not on
	s.through += 1
	-- something that goes in point first sends them the way it's pointing, whatever the tip was doing just then: at full
	-- stretch, following somebody who's swaying, that was sideways, or back at you
	local dir = if item.thrust and not s.low then Hands.cf.YVector else way
	-- a level swing pushes level
	dir = Vector3.new(dir.X, dir.Y * 0.5, dir.Z)
	dir = if dir.Magnitude > 0.01 then dir.Unit else CAM.LookVector
	if not s.low then
		-- and it never fetches them towards you. A fist or a knife's on its way round again by the time it's in, and three
		-- slashes in four were pulling them onto you (and finding whatever's grown over their backs)
		local out = (got.at - CAM.Position) * Vector3.new(1, 0, 1)
		out = if out.Magnitude > 0.01 then out.Unit else Body.heading(Body.yaw)
		local along = dir:Dot(out)
		if along < 0.3 then
			dir = (dir + out * (0.3 - along)).Unit
		end
	end
	Herd.hit(got.id, got.where, dir, power, item, got.at, if big then s.through else nil)
	s.freeze = 0.028 + 0.03 * power + (if big then 0.03 else 0)
	local set = got.hard
	s.w *= if on then 0.85 elseif set then -0.22 elseif got.where == "head" then 0.45 else 0.3
	local felt = if big then 1.5 * power else power
	Body.jolt(-0.5 * felt * s.d.Y - 0.35 * felt, -s.d.X * 0.9 * felt, s.d.X * 0.7 * felt)
	Haptics.play(if set then "clang" else "hit", if big then 1 else 0.5 + 0.5 * power)
	if big then
		Ear.play("HitCloth", got.at, { vol = 0.9, pitch = 0.7 })
	end
	Body.noise("hit", (if set then 70 else 60) + 8 * power - (if big then big.hush else 0), 0.3, got.at);
	(Hands.struck :: BindableEvent):Fire("flesh", power)
end

local PAST = 0.15 -- by then it's come round as far as it's going to before it meets who it's for

local function impact(s: Swing, at: Vector3, way: Vector3, power: number)
	-- did it meet somebody, or something?
	local item = Hands.item
	local head = Hands.head
	local from = s.last or head
	local got: Herd.Hit? = nil
	if not s.struck then -- (one swing's for one of them, unless it's gone clean through)
		local mid = (toolAt and Hands.cf * CFrame.new(0, (item.head - choke) * 0.45, 0) or Hands.cf).Position
		local wide = if item.thrust then 0.42 elseif s.through > 0 then 1.15 else 0.62
		got = Herd.sweep(from, head, s.lastMid, mid, wide, s.hits, if item.thrust and not s.low then s.target else nil)
		local mark = s.mark
		if got and mark and got.id ~= mark.id and not item.thrust and not (s.big and Moves.heavy(item).carry > 0) then
			-- it isn't who you were swinging at. If it's going to get to them it only brushes past this one, and if it
			-- doesn't, this is who it hit
			local it = Herd.sweep(from, head, s.lastMid, mid, wide, s.hits, nil, mark.id)
			if it then
				got = it
			elseif s.theta < PAST and Herd.beside(got.id, mark, stretch(item) + 1.6) then
				s.brush = s.brush or { got = got, way = way, power = power }
				return
			end
		elseif not got and s.brush and s.theta >= PAST then
			got, way, power = s.brush.got, s.brush.way, s.brush.power
		end
	end
	if got then
		land(s, got, way, power)
		return
	end
	if s.target and s.theta < COMING then
		return
	end
	local eye = CAM.Position
	local d = head - from
	local hit = if d.Magnitude > 0.01 then Body.cast(from, d + d.Unit * 0.12) else nil
	if not hit then
		local r = head - eye
		hit = Body.cast(eye, r + r.Unit * 0.1)
	end
	if not hit and s.wall and s.target and s.theta > -0.1 then
		-- a short tool, or a hole already where the last one went in: the edge of that'll do
		hit = Body.cast(eye, s.target - eye)
	end
	if hit and s.brush then
		land(s, s.brush.got, s.brush.way, s.brush.power)
		return
	end
	if hit and not s.hits.world then
		s.hits.world = true
		s.struck = true
		local surface = Surfaces.of(hit.Material, hit.Instance)
		Fx.impact(hit.Position, hit.Normal, surface, power)
		Ear.play(surface.hit, hit.Position, { vol = 0.4 + 0.75 * power })
		if item.metal > 0 and (surface.name == "stone" or surface.name == "metal" or surface.name == "tile") then
			Ear.play("HitMetal", hit.Position, { vol = 0.35 * power, pitch = 1.25 / item.mass ^ 0.2 })
		end
		Body.noise("hit", 66 + 14 * power * (1 - 0.4 * surface.soft) + (if surface.name == "metal" then 6 else 0), if surface.carry > 0.4 then 1 else 0.3, hit.Position)
		s.freeze = 0.03
		s.w *= if surface.soft > 0.4 then 0.05 elseif surface.name == "wood" then -0.12 else -0.4
		Body.jolt(-0.5 * power, -s.d.X * 0.7 * power, s.d.X * 0.5 * power)
		Haptics.play(if surface.name == "metal" or surface.name == "stone" then "clang" else "hit", 0.4 + 0.5 * power)
		if s.through == 0 then -- (what's left of it after going into somebody doesn't cut anything down)
			(Hands.struck :: BindableEvent):Fire(hit.Instance, power, hit.Position, s.big)
		end
	end
end

-- Straight into the next, if you've asked for it already
local function onward()
	local more = again
	if more and (not more.loose or clock - more.at < 0.5) then
		-- (they'll have moved since you asked for it)
		more.target = (if more.mark then Herd.follow(more.mark) else nil) or more.target
		Hands.wind(Vector2.zero, more.target, more.low, more.wall)
		if more.loose then
			Hands.release(Vector2.zero, more.target, more.low, more.wall)
		end
	end
end

function Hands.long(): number
	return stretch(Hands.item)
end

local function swinging(dt: number, base: CFrame): CFrame?
	local s = Hands.swing
	if not s then
		return nil
	end
	local item = Hands.item
	s.t += dt
	local tired = max(0.25, (1 - 0.32 * clamp(Body.effort, 0, 1) - 0.3 * Body.arm) * max(Body.deft, 0.6))
	if Body.locked and s.phase == "wind" then
		s.t -= dt -- it's gone back, and there it stays
	end
	if s.mark and not s.struck then
		s.target = Herd.follow(s.mark) or s.target -- wherever they've got to
	end
	if s.nail then
		-- up, and down onto it
		local n = s.nail
		local at = CAM:PointToObjectSpace(n.at + n.normal * 0.1)
		local out = CAM:VectorToObjectSpace(n.normal)
		local y = Vector3.new(-0.42, 0.86, -0.2)
		y = (y - out * y:Dot(out)).Unit
		local z = out -- it strikes toward -Z, into the wood
		local on = CFrame.fromMatrix(at - y * item.head, y:Cross(z), y, z)
		local back = on * CFrame.Angles(0.95 + 0.25 * s.power, 0, 0) + out * 0.35 + Vector3.new(0.1, 0.18, 0)
		if s.phase == "wind" then
			local T = 0.12 / tired
			local u = min(1, s.t / T)
			if u >= 1 then
				s.phase, s.t = "strike", 0
			end
			return Hands.cf:Lerp(back, 1 - (1 - u) * (1 - u) * 0.4 - 0.6 * (1 - u))
		elseif s.phase == "strike" then
			local T = 0.075 / tired
			local u = min(1, s.t / T)
			if u >= 1 then
				s.phase, s.t = "follow", 0
				n.done()
				Haptics.play("nail", 1)
				Body.jolt(-0.35, 0.05, 0.08)
				Body.effort = min(1.2, Body.effort + item.effort * 0.5)
			end
			return back:Lerp(on, u * u)
		end
		local u = min(1, s.t / 0.22)
		if u >= 1 then
			Hands.swing = nil
		end
		return (on * CFrame.Angles(0.22 * sin(min(1, u * 2) * pi * 0.5), 0, 0)):Lerp(base, u * u)
	end
	if s.phase == "wind" then
		-- hauled back; the heavier it is the longer that takes
		local T = Moves.back(item) / tired
		local u = min(1, s.t / T)
		s.theta = -0.45 + (s.top + 0.45) * (1 - (1 - u) * (1 - u))
		if s.t > T then
			-- holding something heavy over your shoulder isn't free
			Body.effort = min(1.2, Body.effort + dt * 0.02 * item.mass)
			s.theta += sin(clock * 21) * 0.012 * item.mass * Body.effort
			if not (s :: any).ready then
				if s.charge == 0 and not s.low and not s.wall and not item.thrust then
					s.plan = room(s.target, true)
				end
				local was = s.charge
				s.charge = min(1, (s.t - T) * tired / Moves.CHARGE)
				if s.charge >= 1 and was < 1 then
					-- there. You can feel it's all of you now
					Hands.set = 1
					Haptics.play("tap", 1)
					Ear.play("Cloth", nil, { vol = 0.6, pitch = 0.75 })
				end
			end
			-- a little further back yet, and your shoulder round behind it
			s.theta -= 0.32 * s.charge * (2 - s.charge)
		end
		if s.low and s.target then
			-- the blow waits until you're over it
			local to = (s.target - Body.feet) * Vector3.new(1, 0, 1)
			local over = to.Magnitude - clamp(0.5 * stretch(item), 0.9, if item.thrust then 3.6 else 1.6)
			if (s :: any).ready and over > 0.25 and s.waited < 0.34 then
				s.waited += dt
				Body.push = to.Unit * min(13, 4 + over * 6)
				s.d = OVER
				return base:Lerp(arc(s, item, 1), 1 - (1 - u) * (1 - u))
			end
		end
		if (s :: any).ready and u > 0.72 then
			s.phase, s.t, s.w = "strike", 0, 0
			s.power += (0.55 + 0.45 * u) * (if Hands.flare and item.second then 0.7 else 1)
			local big = if s.big then Moves.heavy(item) else nil
			Ear.play(item.whoosh, nil, { vol = 0.4 + 0.35 * s.power + (if big then 0.25 else 0), pitch = (if big then 0.86 else 1.02) - 0.05 * Body.effort, delay = 0.05 })
			Body.noise("swing", 40 + 4 * item.mass - (if big then big.hush else 0), 0)
			Body.effort = min(1.2, Body.effort + Moves.cost(item, s.big) * Learned.sum.swing * (if big then Learned.sum.heavy else 1))
			if big then
				Body.strain = max(Body.strain, 0.8)
			end
			if (item.effort > 0.08 and Body.effort > 0.5) or (big and big.hush == 0) then
				Ear.play("Grunt", nil, { vol = 0.35 + 0.3 * Body.effort })
				Body.noise("voice", 52, 0)
			end
			local fwd = Body.heading(Body.yaw)
			local lunge = 3.5
			if s.low then
				Body.push *= 0.3
				lunge = 0
			elseif not s.target then
				-- a step into it: just enough to reach whatever's in front of you
				local front = Body.cast(CAM.Position, CAM.LookVector * 5)
				if front then
					lunge = clamp((front.Distance - 0.9 - item.head * 0.85) * 5.5, 0, 7)
				end
			else
				local to = (s.target :: Vector3) - CAM.Position
				local flat = to * Vector3.new(1, 0, 1)
				-- (you don't step up to something you've brought a pole for)
				lunge = if item.thrust then clamp((to.Magnitude - stretch(item) + 0.2) * 5.5, 0, 7) else clamp((flat.Magnitude - 2.2) * 5.5, 0, 11 + (if big then big.lunge else 0))
				fwd = if flat.Magnitude > 0.1 then flat.Unit else fwd
				s.lean = if Input.device == "touch" then 0.34 elseif Input.device == "pad" then 0.2 else 0
				s.lean *= Aim.strength()
			end
			Body.push += fwd * lunge
			Body.jolt(0, -s.d.X * 0.5, 0)
		end
		if not (s :: any).ready then
			s.d = s.plan or OVER
		end
		local a = arc(s, item, 1)
		local k = 1 - (1 - u) * (1 - u)
		return base:Lerp(a, k)
	elseif s.phase == "strike" then
		if s.freeze > 0 then
			s.freeze -= dt
			return arc(s, item, 1.12)
		end
		-- turning toward what it's meant for
		if s.target then
			local l = CAM:PointToObjectSpace(s.target)
			local u = l.Unit
			s.far = l.Magnitude
			local want = Vector3.new(0, 0, -1):Lerp(u, if item.thrust then 1 else 0.85).Unit
			s.aim = if s.aim then s.aim:Lerp(want, min(1, dt * 20)).Unit else want
			if s.lean > 0 and not s.wall and not s.low then
				-- and you come round after it a little, so that you're facing them for the next one
				local round = clamp(math.atan2(-l.X, -l.Z), -s.lean, s.lean)
				round *= min(1, dt * 9)
				Body.yaw += round
				s.lean -= math.abs(round)
			end
		end
		local steps = 3
		local h = dt / steps
		local full = 90 / item.mass ^ 0.55 * tired * s.power * (if item.thrust then 1.5 else 1)
		for _ = 1, steps do
			local a = if s.theta < 0.25 and not s.struck then full else -s.w * (if s.struck then 16 else 7)
			s.w += a * h
			s.theta += s.w * h
			local cf = CAM * arc(s, item, 1.12)
			Hands.cf = CAM:ToObjectSpace(cf)
			local head = (cf * CFrame.new(0, item.head - choke, 0)).Position
			local mid = (cf * CFrame.new(0, (item.head - choke) * 0.45, 0)).Position
			Hands.head = head
			if s.last and s.theta > -1.15 and s.theta < (if s.big then 1.14 else 1) and s.w > 2 and not s.hits.world then
				local way = head - (s.last :: Vector3)
				local best = 90 / item.mass ^ 0.55
				local power = clamp(s.w / math.sqrt(2 * best * 1.9), 0.25, 1) * (0.85 + 0.3 * min(1, s.power))
				if s.low then
					power = clamp(power * 1.3, 0.7, 1.15) -- all your weight's coming down with it
				end
				if way.Magnitude > 1e-3 then
					Hands.cf = CAM * arc(s, item, 1.12)
					impact(s, head, way.Unit, power)
				end
			end
			s.last, s.lastMid = head, mid
			if s.freeze > 0 then
				break
			end
		end
		if s.theta > 1.15 or s.w < 1.2 and s.t > 0.12 or s.theta < -1.3 and s.struck or s.t > 0.8 then
			s.phase, s.t = "follow", 0;
			(s :: any).from = arc(s, item, 1.12)
		end
		return arc(s, item, 1.12)
	end
	local T = Moves.after(item, s.big, s.struck or s.through > 0)
	local u = min(1, s.t / T)
	if u >= 1 then
		Hands.swing = nil
		onward()
	end
	-- its own weight carries it a little further before it comes back
	local from: CFrame = (s :: any).from
	local drift = if item.thrust then 0 else min(1, u * 3) * 0.1 * item.mass ^ 0.5
	local e = u * u * (3 - 2 * u)
	return (from * CFrame.Angles(-drift, 0, 0)):Lerp(base, e)
end

-- Everything, every frame -----------------------------------------------------------------------------------------

local function setFingers(side: string, pose: string, dt: number, tight: number)
	local p = POSES[pose] or POSES.relax
	local f = fingers[side]
	local k = 1 - exp(-dt * 15)
	local ix = rig.index
	local s = if side == "R" then 1 else -1
	for n = 1, 4 do
		local want = if n == 1 and p.i then p.i :: Finger else p.f
		for j = 1, 3 do
			local i = (n - 1) * 3 + j
			local t = want[j] * tight + (if pose == "relax" then 0.05 * Hash.wander(clock * 0.8, n * 7 + j) + 0.06 * n else 0)
			f[i] += (t - f[i]) * k
			local id = ix[NAMES[n] .. side .. j]
			local splay = if j == 1 then (2.4 - n) * p.spread * s else 0
			Rig.carry(rig, id, CFrame.Angles(f[i], 0, splay))
		end
	end
	for j = 1, 3 do
		local i = 12 + j
		f[i] += (p.t[j] - f[i]) * k
		Rig.carry(rig, ix["Thumb" .. side .. j], CFrame.Angles(f[i], 0, 0))
	end
end

-- Returns how far short of the wanted place the hand had to stop. to: which way the elbow goes, if it isn't where elbows go
local function arm(side: string, wrist: CFrame, chest: CFrame, pose: string, dt: number, tight: number, to: Vector3?, much: number, elbow: Vector3?): Vector3
	local ix = rig.index
	local s = if side == "R" then 1 else -1
	-- the shoulder goes with a long reach
	local clav = ix["Clav" .. side]
	Rig.carry(rig, clav)
	local up = ix["UpArm" .. side]
	local sh = (rig.world[clav] * rig.joints[up].rest).Position
	if to then
		sh += CAM:VectorToWorldSpace(Vector3.new(0, 0.38, -0.05)) * much -- an elbow that high takes the shoulder up with it
	end
	local d = wrist.Position - sh
	local a, b = 0.82, 0.82
	if d.Magnitude > (a + b) * 0.94 then
		sh += d.Unit * min(0.45, d.Magnitude - (a + b) * 0.94)
	end
	local fold = chest:VectorToWorldSpace(Vector3.new(s * 0.75, -0.62, 0.25))
	if elbow then
		fold = CAM:VectorToWorldSpace(elbow)
	end
	if to then
		fold = fold:Lerp(CAM:VectorToWorldSpace(to), much)
	end
	local elbow, got = Rig.reach(sh, wrist.Position, a, b, fold)
	local z = -((elbow - (sh + got) / 2))
	z = if z.Magnitude > 0.03 then z else -fold
	Rig.put(rig, up, Rig.aim(sh, elbow, z))
	local lower = Rig.aim(elbow, got, z)
	-- share the twist between the wrist and the forearm, so neither wrings
	local l = lower:VectorToObjectSpace(wrist.ZVector)
	local rl = lower:VectorToObjectSpace(wrist.XVector)
	local twist = math.atan2(rl.Z * -1, rl.X)
	if side == "L" then
		twist = math.atan2(l.X, l.Z)
	end
	twist = clamp(twist, -2, 2)
	Rig.put(rig, ix["LoArm" .. side], lower * CFrame.Angles(0, twist * 0.5, 0))
	Rig.put(rig, ix["Hand" .. side], CFrame.new(got) * wrist.Rotation)
	setFingers(side, pose, dt, tight)
	return got - wrist.Position
end

-- where each hand would be if it weren't reaching for anything, and what was in them then
local under: { [string]: { name: string, at: Vector3, off: Vector3, t: number } } = {
	L = { name = "", at = Vector3.zero, off = Vector3.zero, t = 1 },
	R = { name = "", at = Vector3.zero, off = Vector3.zero, t = 1 },
}

local function overlay(side: string, wrist: CFrame, pose: string, dt: number): (CFrame, string, number, Vector3?)
	local list = reaches[side]
	-- what you're holding can go away, or come back, while your hands are half way to something. They carry on from where they were
	local u = under[side]
	local now = CAM:PointToObjectSpace(wrist.Position)
	if u.name ~= Hands.name then
		u.name = Hands.name
		u.off, u.t = u.at - now, if #list > 0 then 0 else 1
	end
	if u.t < 1 then
		u.t = min(1, u.t + dt / 0.18)
		local off = u.off * (1 - u.t * u.t * (3 - 2 * u.t))
		now += off
		wrist += CAM:VectorToWorldSpace(off)
	end
	u.at = now
	local most, fold = 0, nil :: Vector3?
	for i = #list, 1, -1 do
		local r = list[i]
		r.left -= dt
		if r.left <= 0 then
			r.want = 0
		end
		r.w = if r.want > 0 then min(1, r.w + dt * r.rate) else max(0, r.w - dt * r.rate * 1.1)
		if r.w <= 0 and r.want <= 0 then
			table.remove(list, i)
		end
	end
	for _, r in list do
		local k = r.w * r.w * (3 - 2 * r.w)
		if k > 0 then
			local to = r.at()
			-- what it's for can be somewhere else all at once: the other end of the board, another board on the door, the next thing along.
			-- Your hand has to go there
			local seen = CAM:PointToObjectSpace(to.Position)
			if r.to and r.seen and r.out then
				local gap = min((to.Position - r.to).Magnitude, (seen - r.seen).Magnitude)
				if gap > 0.2 and gap > 18 * dt then
					r.late, r.turned, r.t = r.out.Position - to.Position, to.Rotation:Inverse() * r.out.Rotation, 0
				end
			end
			r.to, r.seen = to.Position, seen
			if r.t then
				r.t = min(1, r.t + dt * math.clamp(r.rate, 3.8, 8))
				local e = 1 - r.t * r.t * (3 - 2 * r.t)
				-- (up off it on the way, and not dragged along it)
				to = CFrame.new(to.Position + (r.late :: Vector3) * e + UP * (min(0.2, 0.12 * (r.late :: Vector3).Magnitude) * sin(r.t * pi))) * to.Rotation * CFrame.identity:Lerp(r.turned :: CFrame, e)
				if r.t >= 1 then
					r.t = nil
				end
			end
			r.out = to
			-- and if it's gone, it's gone: you're not left stretching after it
			local far = to.Position - wrist.Position
			if far.Magnitude > 3.2 then
				to -= far - far.Unit * 3.2
			end
			wrist = wrist:Lerp(to, k)
			-- hands travel in a curve, not a line
			wrist += CAM:VectorToWorldSpace(Vector3.new(0, 0.12 * sin(k * pi), 0.05 * sin(k * pi)))
			if k > 0.35 then
				pose = r.pose
			end
			most = max(most, k)
			fold = r.fold or fold
		end
	end
	return wrist, pose, most, fold
end

-- Swimming: both arms out in front, round and back, and tucked in again
local function paddle(side: string): CFrame
	local s = if side == "R" then 1 else -1
	local u = Body.stroke % 1
	local hard = clamp(Body.speed / 4, 0.25, 1)
	local function part(a: number, b: number): number
		local t = clamp((u - a) / (b - a), 0, 1)
		return t * t * (3 - 2 * t)
	end
	-- reaching, sweeping, tucking
	local out, back, home_ = part(0, 0.3), part(0.3, 0.68), part(0.68, 1)
	local at = Vector3.new(0.3, -1.05, -0.7):Lerp(Vector3.new(0.13, -0.78, -1.62), out):Lerp(Vector3.new(0.88, -1.0, -0.95), back):Lerp(Vector3.new(0.3, -1.05, -0.7), home_)
	at = Vector3.new(0.42, -0.98, -1):Lerp(at, hard) -- just keeping up, they only stir
	local flat = CFrame.new(CAM.Position) * CFrame.Angles(0, Body.yaw, 0)
	local lean = 0.75 * back * (1 - home_)
	return Hands.palm(side, flat * Vector3.new(at.X * s, at.Y, at.Z), flat:VectorToWorldSpace(Vector3.new(-lean * s, 1, 0).Unit), flat:VectorToWorldSpace(Vector3.new(-0.25 * s + 0.9 * lean * s, 0, -1).Unit))
end

function Hands.step(dt: number)
	clock += dt
	CAM = Body.cf
	if not Body.alive then
		Hands.shoving, Hands.stomping, Hands.swing, Hands.ending = 0, nil, nil, nil
	end
	local item = Hands.item
	local motion = 0.35 + 0.65 * Settings.motion

	-- putting one thing away and bringing up another
	if wantName then
		Hands.up = max(0, Hands.up - dt / 0.16)
		if Hands.up <= 0 then
			swap(wantName, wantKit)
			item = Hands.item
			wantName = nil
			if Hands.name ~= "" then
				Ear.play("Pickup", nil, { vol = 0.4 })
			end
		end
	elseif Body.swimming or Body.ladder then
		Hands.up = max(0, Hands.up - dt / 0.3)
	else
		Hands.up = min(1, Hands.up + dt / (if Hands.slung and item.bow then .15 else 0.2 + 0.05 * item.mass))
	end
	local gun = item.gun
	local hold = if gun then Hands.hold else nil
	local slack = if hold then hold.slack else 1

	-- the weight of it ----------------------------------------------------------------------------------------
	local cam = CAM.Rotation
	local turn = Vector3.zero
	if lastCam then
		local d = (lastCam :: CFrame):ToObjectSpace(cam)
		local x, y, z = d:ToOrientation()
		turn = Vector3.new(x, y, z) / max(dt, 1 / 240)
		if turn.Magnitude > 14 then
			turn = turn.Unit * 14
		end
	end
	lastCam = cam
	local m = item.mass
	local freq = clamp(4.4 / m ^ 0.62, 1.7, 5.4)
	local damp = clamp(0.5 + 0.06 * m, 0.5, 0.75)
	-- turning leaves it behind: it swings the other way and has to be brought round
	local reachy = 0.6 + item.head * 0.45
	rotv -= turn * (0.55 * min(1.4, 0.55 + 0.22 * m)) * min(1, dt * 30)
	offv += Vector3.new(turn.Y, -turn.X, 0) * (0.1 * reachy * min(1.6, 0.5 + 0.25 * m)) * min(1, dt * 30)
	local acc = CAM:VectorToObjectSpace(Body.accel)
	offv -= Vector3.new(acc.X, 0, acc.Z) * (0.011 * min(1.6, 0.6 + 0.25 * m)) * min(1, dt * 60)
	for _, st in Body.steps do
		local k = st.weight * clamp(Body.speed / 11, 0.25, 1.4) * motion
		offv += Vector3.new(st.side * 0.12 * k, -(0.35 + 0.16 * m) * k, 0)
		rotv += Vector3.new(-(0.5 + 0.35 * m) * k, 0, -st.side * 0.5 * k)
		if Hands.wear < 0.35 and Hands.name ~= "" and not gun and Body.speed > 3 then
			Ear.play("Rattle", nil, { vol = 0.25 * (1 - Hands.wear * 2.5) })
			Body.noise("item", 38 + 8 * (1 - Hands.wear * 2.5), 0)
		end
	end
	off, offv = Spring.vec(off, offv, Vector3.zero, freq, damp, dt)
	rot, rotv = Spring.vec(rot, rotv, Vector3.zero, freq, damp, dt)
	off = if off.Magnitude > 0.5 then off.Unit * 0.5 else off
	rot = if rot.Magnitude > 0.7 then rot.Unit * 0.7 else rot

	-- where it wants to be ---------------------------------------------------------------------------------------
	local v = Body.speed
	local walk = clamp(v / 6.5, 0, 1) * motion
	local run = if Body.sprinting then clamp((v - 9) / 6, 0, 1) else 0
	pumping += (run - pumping) * min(1, dt * 6)
	Hands.running = pumping
	-- (Body.side changes over with every step, so it's how far through this one that counts. Counting on past it as well turns it
	-- over twice, and then every step's a step with the same foot)
	local f = Body.phase % 1
	local s1, s2 = sin(pi * f) * Body.side, cos(2 * pi * f)
	-- your arms go with the other leg: this is the right one forward, and the left one back
	stride += (-cos(pi * f) * Body.side - stride) * min(1, dt * 30)
	local base = if hold then hold.rest else rest
	local bob = Vector3.new(s1 * 0.022, -math.abs(s2) * 0.006 - s2 * 0.013, 0) * walk
	local breathe = sin(Body.breath - 0.6) * (0.01 + 0.022 * min(1, Body.effort)) * (if Body.held then 0.2 else 1)
	local shake = max(0, Body.effort - 0.6) * 0.012 + Body.arm * 0.01 + max(0, 0.35 - Body.hp / 100) * 0.03 + max(0, Body.cold - 0.45) * 0.035 + (if Body.locked then 0.03 else 0) + max(0, 0.18 - Body.food) * 0.09
	local tremor = Vector3.new(Hash.wander(clock * 8, 1), Hash.wander(clock * 9, 2), Hash.wander(clock * 7, 3)) * shake
	base = CFrame.new((bob + Vector3.new(0, breathe, 0)) * slack + tremor * (0.3 + 0.7 * slack)) * base
	if gun then
		-- (how it's carried at a run is Gun's business; that it goes along with your arms isn't)
		base = CFrame.new(-stride * 0.05 * pumping, (-stride * 0.05 - math.abs(s2) * 0.04) * pumping, -stride * 0.07 * pumping) * base * CFrame.Angles(-stride * 0.09 * pumping, -stride * 0.07 * pumping, 0)
	elseif pumping > 0.01 then
		-- running: it goes low and swings with that arm
		local p = CFrame.new(rest.X + 0.05, rest.Y - 0.16 - stride * 0.1, rest.Z + 0.12 - stride * 0.2) * rest.Rotation * CFrame.Angles(-0.35 - stride * 0.22, 0.25, 0.35)
		base = base:Lerp(p, pumping * 0.85)
	end
	if Body.crouch > 0.01 then
		base = CFrame.new(-0.05 * Body.crouch * slack, 0.05 * Body.crouch * slack, 0.08 * Body.crouch * slack) * base
	end
	-- too close to a wall to hold it out
	local span = if gun then max(2.2, 1.1 - gun.muzzle.Z) else 2.6
	local ahead = Body.cast(CAM.Position, CAM.LookVector * span)
	local tight = if ahead then clamp((span - ahead.Distance) / (span * 0.65), 0, 1) else 0
	wall += (tight - wall) * min(1, dt * 9)
	if gun then
		-- a long barrel has to go up out of the way
		local k = wall * (0.25 + 0.75 * slack)
		base = CFrame.new(0.05 * k, -0.08 * k, 0.26 * k) * base * CFrame.Angles((if item.second then 0.95 else 0.6) * k, 0.4 * k, 0)
	else
		base = CFrame.new(0.06 * wall, -0.1 * wall, 0.42 * wall) * base * CFrame.Angles(0.5 * wall, 0, 0)
	end
	base = CFrame.new(0, -1.3 * (1 - Hands.up) * (1 - Hands.up), 0.2 * (1 - Hands.up)) * base
	if not Body.alive then
		base = CFrame.new(0, -1.5 * Body.dying, 0) * base
	end

	-- shoving: elbows in, then both arms straight out
	local thrust, cock = 0, 0
	if Hands.shoving > 0 then
		Hands.shoving += dt
		local t = Hands.shoving
		cock = if t < 0.06 then t / 0.06 else max(0, 1 - (t - 0.06) / 0.05)
		thrust = if t < 0.05 then 0 elseif t < SHOVED then (t - 0.05) / (SHOVED - 0.05) elseif t < 0.25 then 1 else max(0, 1 - (t - 0.25) / (OUT - 0.25))
		thrust = thrust * thrust * (3 - 2 * thrust)
		if t > OUT then
			Hands.shoving = 0
		end
		if t - dt < SHOVED and t >= SHOVED then
			local list = Herd.front(CAM.Position, CAM.LookVector, 5)
			if #list > 0 then
				local n = min(#list, 3)
				Body.effort = min(1.2, Body.effort + 0.05 + 0.03 * n)
				Herd.shoved(list, CAM.LookVector, Hands.push)
				local hard = list[1].kind == "doorman" or list[1].mood == "charge"
				Ear.play("HitCloth", CAM * Vector3.new(0, -0.6, -2.2), { vol = 0.7 + 0.4 * Hands.push })
				Ear.play("BodyFall", CAM * Vector3.new(0, -0.8, -2.4), { vol = 0.35 * Hands.push, pitch = 1.35 })
				Haptics.play(if hard then "clang" else "hit", 0.5 + 0.5 * Hands.push)
				-- what you push pushes you
				Body.push -= Body.heading(Body.yaw) * (if hard then 11 else 2.5)
				Body.jolt(if hard then 0.8 else 0.3, 0, (math.random() - 0.5) * 0.5)
				offv += Vector3.new(0, 0, if hard then 2.2 else 1.1)
			end
		end
		if gun and item.second then
			-- up across you, and then the other end of it round and into them
			base = base:Lerp(CROSS, max(cock * 0.8, thrust)):Lerp(BUTT, thrust)
		elseif gun then
			base = base:Lerp(CFrame.new(0.42, -0.5, -0.8 - 0.5 * thrust) * CFrame.Angles(0.9, 0.45, 0.3), max(cock * 0.7, thrust))
		else
			base = CFrame.new(-0.12 * thrust, 0.2 * thrust, 0.16 * cock - 0.34 * thrust) * base * CFrame.Angles(0.35 * thrust, 0, 0.7 * thrust)
		end
	end
	if Hands.ringing > 0 then
		-- up, and over to one side and back again, twice
		Hands.ringing += dt
		local t = Hands.ringing
		local k = max(0, 1 - t / 0.62)
		local a = sin(t * 2 * pi / 0.3) * k
		base = CFrame.new(-0.05 * a, 0.12 * min(1, t * 9) * k, -0.08 * k) * base * CFrame.Angles(0.1 * k, 0, 0.62 * a)
		if t > 0.62 or not item.bell then
			Hands.ringing = 0
		end
	end
	-- up in front of your face, and across it; and knocking something aside with it
	Hands.set = max(0, Hands.set - dt * 5)
	local ward, sweep = Hands.guard, 0
	if Hands.turn > 0 then
		Hands.turn += dt
		local t = Hands.turn
		sweep = if t < 0.07 then t / 0.07 elseif t < 0.17 then 1 else max(0, 1 - (t - 0.17) / 0.2)
		sweep = sweep * sweep * (3 - 2 * sweep)
		ward = max(ward, if t < 0.25 then min(1, t / 0.07) else max(0, 1 - (t - 0.25) / 0.12))
		if t >= 0.2 and t - dt < 0.2 then
			onward()
		end
		if t > 0.37 then
			Hands.turn = 0
		end
	end
	ward = ward * ward * (3 - 2 * ward)
	if ward > 0 and Hands.name ~= "" then
		local across
		if gun and item.second then
			across = CFrame.new(0.5, -0.62, -0.98) * CFrame.Angles(0.35, 1.2, 0.1)
		elseif gun then
			across = CFrame.new(0.3, -0.42, -0.95) * CFrame.Angles(0.8, 0.7, 0.4)
		elseif item.second then
			-- both hands on it, held off from you, and level
			across = CFrame.new(0.62, -0.5, -1.12) * CFrame.Angles(0.15, 0, 1.28)
		else
			across = CFrame.new(0.52, -0.66, -1.02) * CFrame.Angles(0.12, -0.25, 0.92)
		end
		-- (and round, and out of the way with it)
		across = CFrame.new(0.34 * sweep, 0.3 * sweep, -0.36 * sweep) * across * CFrame.Angles(-0.35 * sweep, 0, -1.25 * sweep)
		base = base:Lerp(across, ward)
	end
	if Hands.ending and not Hands.ending.bare then
		base = Hands.end_(Hands.ending, base)
	end
	stomping(dt)
	local boot = Hands.stomping
	if boot then
		-- arms out for balance while you're on one leg
		local k = if boot.t < 0.2 then boot.t / 0.2 else max(0, 1 - (boot.t - 0.2) / 0.3)
		base = CFrame.new(0.14 * k, 0.12 * k, 0.05 * k) * base * CFrame.Angles(0.18 * k, 0, -0.2 * k)
	end
	-- how far over all this has you bent, and what you're looking at while you do it
	Body.out = 0
	local sw = Hands.swing
	if sw and sw.low and sw.target then
		if sw.phase == "wind" then
			-- it may still be on its way down, or dragging itself off
			local _, _, now = Herd.floored(CAM.LookVector, 4.8)
			sw.target = now or sw.target
		end
		-- as far down as it takes for what you're holding to reach it
		local eyes = Body.feet.Y + 5.3 - 2.3 * Body.crouch
		local deep = max(0.6, eyes - (sw.target :: Vector3).Y - 0.84 * stretch(Hands.item))
		Body.stoop = deep * (if sw.phase == "wind" then (if (sw :: any).ready then 1 else 0.3) elseif sw.phase == "strike" then 1 else max(0, 0.7 - sw.t * 4))
		Body.mark = if sw.phase == "follow" and sw.t > 0.12 then nil else sw.target
	elseif boot then
		Body.stoop = if boot.t < 0.2 then 0.15 elseif boot.t < 0.46 then 0.7 else 0
		Body.mark = if boot.t < 0.46 then boot.at else nil
	elseif Hands.bend then
		Body.stoop, Body.mark, Body.out = Hands.bend.deep, Hands.bend.at, Hands.bend.out or 0
	else
		Body.stoop, Body.mark = 0, nil
	end

	local swung = swinging(dt, base)
	local to: CFrame
	if swung then
		to = swung
	else
		local k = if hold then 0.16 + 0.84 * slack else 1
		to = base * CFrame.Angles(rot.X * k, rot.Y * k, rot.Z * k) + off * k
	end
	local s = Hands.swing
	local struck = s ~= nil and not s.nail and (s.phase == "follow" or s.phase == "strike" and s.t > 0)
	local way = if s and not s.nail then s.d else nil
	if shown and (s ~= sent.swing or struck ~= sent.struck or way ~= sent.way) then
		local gap, turned = shown.Position - to.Position, to.Rotation:Inverse() * shown.Rotation
		if gap.Magnitude > 0.12 or select(2, turned:ToAxisAngle()) > 0.25 then
			-- (there's time to spare while you're holding it up, and next to none once it's on its way)
			late_, lateTurn, lateT, lateFor = gap, turned, 0, if s and s.phase == "wind" and not (s :: any).ready then 0.17 else 0.09
		end
	end
	sent.swing, sent.struck, sent.way = s, struck, way
	if lateT < 1 then
		lateT = min(1, lateT + dt / lateFor)
		local k = 1 - lateT * lateT * (3 - 2 * lateT)
		to = CFrame.new(to.Position + late_ * k) * to.Rotation * CFrame.identity:Lerp(lateTurn, k)
	end
	shown = to
	Hands.cf = to
	local held = CAM * (if swung then to * CFrame.Angles(rot.X * 0.25, rot.Y * 0.25, rot.Z * 0.25) else to)
	if not item.thrust then
		choke = 0
	elseif not (sw and sw.phase == "strike") then
		-- no room for the end of it: it comes back through your hands
		local hit = Body.cast(held.Position, held.YVector * (item.head + 0.6))
		local want = if hit then clamp(item.head + 0.6 - hit.Distance, 0, item.head - 0.9) else 0
		if sw and sw.target and sw.phase == "wind" then
			-- and drawn back far enough that the point's still in front of whoever it's for
			want = max(want, clamp(item.head + 0.9 - (sw.target - CAM.Position).Magnitude, 0, 1.8))
		end
		choke += (want - choke) * min(1, dt * (if want > choke then 26 else 7))
	end
	Hands.head = if gun then held * gun.muzzle else (held * CFrame.new(0, item.head - choke, 0)).Position

	-- shoulders: they turn with you, but not all the way up and down
	local pitch = Body.pitch
	local chest = CAM * CFrame.Angles(-pitch * 0.12, 0, 0) * CFrame.new(off.X * 0.2, -1.72 + 0.02 * breathe + 0.3 * Body.low, 0.2 - 0.4 * Body.low - (if hold then hold.lean else 0)) * CFrame.Angles(0, if hold then -hold.turn else 0, 0)
	rig.mesh.CFrame = chest * rig.home[rig.index.Chest]:Inverse()
	Rig.carry(rig, rig.index.Chest)

	-- hands
	local draw = if Hands.item.bow then Hands.bowGrip else nil
	if draw then
		-- Lift out of the carry pose, then ease back into it after release.
		local lift = math.min(1,Hands.bowPull*6)
		held = held:Lerp(draw,lift*lift*(3-2*lift))
		bowPose, lowerBow = CAM:ToObjectSpace(held), 1
	elseif lowerBow > 0 and Hands.item.bow and not Hands.flare and not Hands.benched then
		lowerBow = max(0,lowerBow-dt/.26)
		held = held:Lerp(CAM*bowPose,lowerBow*lowerBow*(3-2*lowerBow))
	else
		lowerBow = 0
	end
	local shaft, way = held.YVector, held.LookVector
	local bare = Hands.name == ""
	local rightWrist: CFrame, rightPose
	local flap = Hands.flail
	Hands.flail = max(0, flap - dt * 1.6)
	flung = min(flap, flung + dt / 0.1) -- (quick, but it does have to come up from somewhere)
	flap = flung
	if bare then
		local swingArm = stride * (0.1 * walk + 0.28 * pumping)
		local at = CAM * CFrame.new(0.62 - 0.1 * pumping, -1.12 + 0.3 * pumping + 0.06 * stride * walk, -0.85 - swingArm)
		if thrust > 0 or cock > 0 then
			at = at:Lerp(CAM * CFrame.new(0.46, -0.6, -0.62), cock):Lerp(CAM * CFrame.new(0.4, -0.4, -1.55), thrust)
		end
		if ward > 0 then
			at = at:Lerp(CAM * CFrame.new(0.2 + 0.5 * sweep, -0.3 + 0.1 * sweep, -0.98 - 0.25 * sweep), ward)
		end
		-- (it's got to get from your side to the swing and back again, or it's just there)
		fist += ((if swung then 1 else 0) - fist) * min(1, dt * (if swung then 24 else 12))
		at = at:Lerp(held, fist)
		rightWrist = CFrame.new(at.Position) * CAM.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.2, 0.95, 0.2).Unit, Vector3.new(-0.15, 0.25, -0.95).Unit)
		if thrust > 0.3 then
			rightWrist = rightWrist:Lerp(Hands.palm("R", at.Position, -CAM.LookVector, CAM.UpVector), thrust)
		end
		if ward > 0.01 then
			rightWrist = rightWrist:Lerp(raised("R", at.Position), ward * (1 - fist))
		end
		rightPose = if swung or ward > 0.3 then "fist" elseif thrust > 0.3 then "flat" elseif pumping > 0.4 then "fist" else "relax"
	elseif gun then
		rightWrist, rightPose = held * gripAt, if hold then hold.finger else "trigger"
		if hold and hold.rightK > 0 then
			local to, pose = hold.right(held)
			rightWrist = rightWrist:Lerp(to, hold.rightK)
			rightPose = if hold.rightK > 0.35 then pose else rightPose
		end
	else
		rightWrist = grasp("R", held.Position, shaft, way, 0.03)
		rightPose = "grip"
	end
	if Body.afloat > 0.02 then
		rightWrist, rightPose = rightWrist:Lerp(paddle("R"), Body.afloat), "flat"
	end
	local rw, rp, ro, rf = overlay("R", rightWrist, rightPose, dt)
	Hands.poses.R, Hands.free.R = rp, bare and not swung and thrust <= 0 and ro < 0.05
	if ro > 0.5 and not bare then
		-- the hand that holds it takes it along
		held = if rp == "grip" then held:Lerp(rw * (if gun then gripAt:Inverse() else Items.INHAND), min(1, ro * 2 - 1)) else CFrame.new(rw * Vector3.new(0, 0.3, 0.1)) * held.Rotation
	end
	local short = arm("R", rw, chest, rp, dt, 1, rf, ro, if hold then hold.elbow else nil)
	if not bare and not (hold and hold.rightK > 0.05) then
		held += short -- it never leaves the hand, however far back it's swung
	end

	-- Resolve the shoulder limit first. The stave, both ends of the
	-- string, arrow and fingertips must all use the same solved grip.
	Stave.show(folder, if Hands.visible and draw then held else nil, Hands.bowPull, Hands.name=="backedbow",Hands.slung,Hands.blunt)
	local leftWrist: CFrame, leftPose
	local two = item.second
	local fl = Hands.flare
	if fl then
		two = nil -- whatever else you've got, it's down to the one hand
	end
	local lent = if hold then hold.leftK else 0 -- how much of your left hand the gun has
	local hasTorch = Hands.torch and Hands.light and not Worn.lamp and not two and not Hands.both and lent < 0.35 and Body.afloat < 0.3 and not Body.ladder and not (Body.climb and Body.climb.ladder)
	-- up from your belt when you light it, and back down there when it's out, or when what's coming next wants both hands
	local next_ = if wantName then Items.all[wantName] else nil
	if two or fl or lent >= 0.35 then
		torchUp = 0
	elseif hasTorch and not (next_ and next_.second) then
		torchUp = min(1, torchUp + dt / 0.2)
	else
		torchUp = max(0, torchUp - dt / 0.16)
	end
	local torch: CFrame? = nil
	if draw then
		local nock = Stave.nock(held,Hands.bowPull)
		leftWrist = grasp("L",nock.Position,held.UpVector,CAM.RightVector*.78 + CAM.LookVector*.62,.014,.08)
		leftPose = "pinch"
		bowHand = CAM:ToObjectSpace(leftWrist)
	elseif two and not bare and not gun then
		local at = (held * CFrame.new(0, -(two :: number), 0)).Position
		if item.thrust then
			-- the one in front stays where it is, and the pole goes through it
			local by = CAM * Vector3.new(0.34, -0.6, -1.14) - held.Position
			at = held.Position + shaft * clamp(by:Dot(shaft), 0.35, 1.3)
		end
		leftWrist = grasp("L", at, shaft, way, 0.03)
		if lowerBow > 0 then
			local away = Vector3.new(-.12,-.16,.04)*sin(lowerBow*pi)
			leftWrist = leftWrist:Lerp(CAM*(bowHand+away),lowerBow)
		end
		leftPose = "grip"
	elseif fl then
		fl.t += dt
		local t = fl.t
		-- up from your pocket, across your thigh, and out where it won't drip on you
		local e = 1 - clamp(t / 0.24, 0, 1)
		local strike = if not fl.plain and t > 0.26 and t < 0.56 then sin((t - 0.26) / 0.3 * pi) else 0
		local fcf = CFrame.new(-0.84 + s1 * 0.03 * walk, -0.36 + breathe - 0.012 * s2 * walk - 0.16 * pumping - 0.7 * e * e - 0.2 * strike, -1.22 + 0.3 * wall + stride * 0.12 * pumping + 0.12 * strike)
			* CFrame.Angles(-0.3 + rot.X * 0.4 - 0.7 * strike + 0.4 * e, 0, 0.3 + rot.Z * 0.3 + 0.02 * s1 * walk)
		local f0 = fl.fling
		if f0 then
			f0 += dt
			fl.fling = f0
			-- back past your ear, and over
			local back = CFrame.new(-0.78, 0.02, -0.62) * CFrame.Angles(0.9, 0, 0.35)
			local over = CFrame.new(-0.32, -0.14, -1.62) * CFrame.Angles(-1.2, 0, 0.1)
			fcf = if f0 < 0.1 then fcf:Lerp(back, f0 / 0.1) elseif f0 < 0.2 then back:Lerp(over, (f0 - 0.1) / 0.1) else over:Lerp(CFrame.new(-0.62, -1.14, -0.85), clamp((f0 - 0.2) / 0.24, 0, 1))
			if f0 > 0.44 then
				Hands.flare = nil
			end
		end
		torch = CAM * fcf
		leftWrist = grasp("L", (torch :: CFrame).Position, (torch :: CFrame).YVector, CAM.LookVector * 0.75 - CAM.RightVector * 0.65, 0.07)
		leftPose = if f0 and f0 > 0.17 then "splay" else "fat"
	elseif torchUp > 0 then
		-- the light sways with your steps because the hand does
		local tcf = CFrame.new(-0.62 + s1 * 0.03 * walk, -0.56 + breathe - 0.012 * s2 * walk - 0.3 * pumping, -1.02 + 0.3 * wall + stride * 0.2 * pumping)
			* CFrame.Angles(-pi / 2 + rot.X * 0.6 + 0.03 - 0.3 * pumping + 0.012 * s2 * walk, 0, 0)
			* CFrame.Angles(rot.Z * 0.2, 0, rot.Y * 0.6 + 0.02 * s1 * walk)
		if thrust > 0 then
			tcf = CFrame.new(0.1 * thrust, 0.12 * thrust, -0.25 * thrust) * tcf
		end
		local low = (1 - torchUp) * (1 - torchUp)
		tcf = CFrame.new(0, -0.95 * low, 0.12 * low) * tcf
		torch = CAM * tcf
		leftWrist = grasp("L", (torch :: CFrame).Position, (torch :: CFrame).YVector, -CAM.UpVector * 0.4 + CAM.RightVector, 0.07)
		leftPose = "fat"
	else
		local swingArm = -stride * (0.1 * walk + 0.28 * pumping)
		local at = CAM * CFrame.new(-0.62 + 0.1 * pumping, -1.14 + 0.3 * pumping - 0.06 * stride * walk, -0.85 - swingArm)
		if thrust > 0 or cock > 0 then
			at = at:Lerp(CAM * CFrame.new(-0.46, -0.6, -0.62), cock):Lerp(CAM * CFrame.new(-0.4, -0.4, -1.55), thrust)
		end
		if ward > 0 and not gun then
			at = at:Lerp(CAM * (if bare then CFrame.new(-0.24 - 0.12 * sweep, -0.34, -1.05) else CFrame.new(-0.5, -0.34, -1.12)), ward)
		end
		leftWrist = CFrame.new(at.Position) * CAM.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.2, -0.95, -0.2).Unit, Vector3.new(0.15, 0.25, -0.95).Unit)
		if thrust > 0.3 then
			leftWrist = leftWrist:Lerp(Hands.palm("L", at.Position, -CAM.LookVector, CAM.UpVector), thrust)
		end
		if ward > 0.01 and not gun then
			leftWrist = leftWrist:Lerp(raised("L", at.Position), ward)
		end
		leftPose = if ward > 0.3 and not gun then "fist" elseif thrust > 0.3 then "flat" elseif pumping > 0.4 then "fist" else "relax"
	end
	if hold and lent > 0 then
		local to, pose = hold.left(held)
		leftWrist = leftWrist:Lerp(to, lent)
		leftPose = if lent > 0.35 then pose else leftPose
	end
	if flap > 0 then
		-- a hand flies out to save you
		local at = CAM * CFrame.new(-0.95 - 0.2 * sin(flap * 5), -0.35 + 0.25 * flap, -1.1)
		leftWrist = leftWrist:Lerp(CFrame.new(at.Position) * CAM.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.6, -0.3, 0.7).Unit, Vector3.new(-0.5, 0.6, -0.6).Unit), min(1, flap * 1.6))
		leftPose = "splay"
	end
	if Body.afloat > 0.02 then
		leftWrist, leftPose = leftWrist:Lerp(paddle("L"), Body.afloat), "flat"
	end
	local lw, lp, lo, lf = overlay("L", leftWrist, leftPose, dt)
	if torch and not fl and lo > 0.3 and (Hands.reaching("held") or Hands.reaching("drink") or Hands.reaching("field")) then
		torch = nil -- under your arm, for now
	end
	Hands.free.L = (bare or not two) and lent < 0.05 and torchUp <= 0 and not fl and thrust <= 0 and flap <= 0 and lo < 0.05
	if torch and lo > 0.05 then
		local by = leftWrist:ToObjectSpace(torch :: CFrame)
		torch = (lw * by):Lerp(torch :: CFrame, 0.35 * (1 - lo))
		if lo > 0.4 then
			lp = "fat"
		end
	end
	Hands.poses.L = lp
	local shortL = arm("L", lw, chest, lp, dt, 1, lf, lo)
	if torch then
		torch = (torch :: CFrame) + shortL
	end
	wrists.L, wrists.R = lw + shortL, rw + short -- where they really got to
	Hands.frame = held
	if hold and hold.rightK > 0.05 then
		wrists.R = held * gripAt -- (to anyone else, it's still in your hand)
	end

	-- the things themselves
	if tool then
		local made = Hands.item.made ~= nil
		local loose = if Hands.wear < 0.35 and not made then (0.35 - Hands.wear) * 0.06 else 0
		tool.LocalTransparencyModifier = if draw or not Hands.visible or Hands.benched or Body.afloat > 0.5 or Body.ladder or (Body.climb and Body.climb.ladder) then 1 else 0
		tool.CFrame = held * CFrame.new(0, -choke, 0) * toolAt * CFrame.Angles(0, 0, loose * sin(clock * 13) * min(1, rotv.Magnitude))
		if #rest_ > 0 then
			local lean = if not made then tool.CFrame else tool.CFrame * pin * Craft.lean(Hands.wear, sin(clock * 17) * min(1, rotv.Magnitude * 0.3)) * pin:Inverse()
			for _, x in rest_ do
				x.part.CFrame = (if x.loose then lean else tool.CFrame) * x.at
				x.part.LocalTransparencyModifier = tool.LocalTransparencyModifier
			end
		end
	end
	if fl then
		-- (the stick, and everything it's doing, is Flares' business)
		Hands.flareAt = (torch :: CFrame) * CFrame.new(0, -0.2, 0)
		torch = nil
	end
	local tp = torchPart
	if tp then
		if torch then
			tp.CFrame = (torch :: CFrame) * torchAt
			tp.Transparency = if Hands.visible then 0 else 1
		else
			tp.Transparency = 1
		end
	end
	local taped = item.lamp == true and Hands.up > 0.5 and Body.afloat < 0.5 and not Hands.benched -- there's one on the side of what you're holding
	local on = Hands.light and (Worn.lamp or taped or Hands.torch and not Hands.both and Body.afloat < 0.5)
	Hands.jarred = max(0, Hands.jarred - dt)
	if on and Worn.lamp then
		-- over your eyes, and a touch down, so that what you're looking at is in the middle of it. But it starts from past your
		-- hands, or it's whatever is in them that gets all of it; and short of a wall
		local wall = Body.cast(CAM.Position, CAM.LookVector * 2.3)
		local out = if wall then max(0.12, wall.Distance - 0.4) else 1.9
		Hands.capAt += (out - Hands.capAt) * (if out < Hands.capAt then 1 else min(1, dt * 12))
		local j = Hands.jarred
		local dead = j > 0.82 or j > 0.5 and j < 0.62 or j > 0.2 and j < 0.27
		Lamplight.step(CAM * CFrame.new(0, 0.36, -Hands.capAt) * CFrame.Angles(-0.02, 0, 0), if dead then 0.06 elseif j > 0 then 0.8 else 1, dt, true)
	elseif on and taped then
		-- it looks where you look, near enough, and it comes from where your hands are. It sways with them, and only a little: your
		-- arms go a long way round when you swing, and nobody wants the whole room going with them
		local wall = Body.cast(CAM.Position, CAM.LookVector * 2.3)
		local out = if wall then max(0.12, wall.Distance - 0.4) else 1.9
		Hands.capAt += (out - Hands.capAt) * (if out < Hands.capAt then 1 else min(1, dt * 12))
		Lamplight.step(CAM * CFrame.new(0.16, -0.16, -Hands.capAt) * CFrame.Angles(rot.X * 0.12, rot.Y * 0.12, 0), 1, dt, true)
	elseif on then
		local from: CFrame
		if torch then
			from = CFrame.fromMatrix((torch :: CFrame * CFrame.new(0, 0.66, 0)).Position, (torch :: CFrame).XVector, -(torch :: CFrame).ZVector, -(torch :: CFrame).YVector)
		else
			from = CAM * CFrame.new(-0.35, -1.0, -0.3) * CFrame.Angles(0.12 + rot.X * 0.3, rot.Y * 0.4, 0)
		end
		-- an old lamp and older batteries
		local flicker = 1 - 0.12 * max(0, Hash.wander(clock * 13, 44) - 0.55) * 2
		Lamplight.step(from, flicker, dt)
	else
		Lamplight.step(nil, 0, dt)
	end
	Body.light = on
	rig.mesh.LocalTransparencyModifier = if Hands.visible then 0 else 1
	local on = suit or Dressed.new("arms", folder)
	suit = on
	Dressed.set(on, rig, Worn.names)
	Dressed.step(on, Hands.visible)
end

function Hands.wrist(side: string): CFrame
	return wrists[side] or CAM
end

-- Any one bone of either, as it is this moment
function Hands.bone(name: string): CFrame
	local i = rig.index[name]
	return if i then rig.world[i] else CAM
end

-- Where something strapped round that wrist goes
function Hands.cuff(side: string): CFrame
	return Rig.cuff(rig, side)
end

return Hands
