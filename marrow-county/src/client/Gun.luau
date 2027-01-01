--!strict
-- A gun in your hands: bringing it up, letting it off, getting the next one round to the barrel, feeding it, and talking
-- it round when it won't. What it does is worked out here, at once, from the same sums the server has (shared/Guns); all
-- the server's told is what you did.
--
-- Whatever your hands are busy with is a little piece of script that takes as long as it takes (`job`). It moves the
-- parts of the gun (open, slide, lift...) and sends each hand from one place on it to another (`send`).
--
-- Two small ones can be out at once, one in each hand. The one press lets the right one off, and then the left. To see to
-- them they come up in your right hand one after the other, with the other out of the way, and are fed like any other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Look = require(Shared.EquipmentLook)
local Bolted = require(Shared:WaitForChild("Bolted"))
local Guns = require(Shared:WaitForChild("Guns"))
local Hash = require(Shared:WaitForChild("Hash"))
local Rig = require(Shared:WaitForChild("Rig"))
local Spring = require(Shared:WaitForChild("Spring"))
local Barrel = require(script.Parent.Barrel)
local Body = require(script.Parent.Body)
local Diagnostics = require(script.Parent.Diagnostics)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Quiver = require(script.Parent.Quiver)
local Settings = require(script.Parent.Settings)
local Shots = require(script.Parent.Shots)
local Worn = require(script.Parent.Worn)

type One = Barrel.One
type Bag = { tools: { any }, hand: number, counts: { [string]: number }, pair: { number }? }
type Place = (at: CFrame) -> (CFrame, string) -- given where the gun is: where the wrist goes, and what the fingers do
type Arm = {
	side: string, from: Place, to: Place, k: number, rate: number, -- on its way from one to the other
	want: number, lent: number, fade: number, -- whether it's the gun's at all just now, and how far it's come over to that
	rel: CFrame, pose: string, -- where it is now, from the gun
}
type Poses = { carry: CFrame, run: CFrame, hip: CFrame, load: CFrame, dump: CFrame?, clear: CFrame }

local Gun = {
	right = Barrel.new(), left = Barrel.new(), -- one in each hand, if there is one. What's true of the right's true of Gun, for whoever asks
	two = false, -- there is
	g = nil :: Guns.Gun?, live = 0, spent = 0, jam = 0, pocket = 0, known = false,
	busy = "", -- what your hands are in the middle of: cycle, late, clear, load
	aimed = 0, up = false, -- how far it's come up to your eye, and whether that's where you want it
	said = Instance.new("BindableEvent"), -- (what), for whoever's got something to say about it
	arrow = nil :: ((from: Vector3, way: Vector3, power: number, blunt: boolean) -> ())?, -- one on its way, for whoever sees to arrows (Bow)
}
local R, L = Gun.right, Gun.left
local M = R -- the one your hands are seeing to, which is in the right hand while they do

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, clamp, min, max, abs = math.sin, math.cos, math.clamp, math.min, math.max, math.abs
local random = math.random

-- In the camera's axes, from your eye to the middle of the grip
local POSES: { [string]: Poses } = {
	gun38 = {
		carry = CF(0.42, -0.62, -1.1) * A(-0.28, 0.12, 0), run = CF(0.44, -0.66, -0.9) * A(0.8, 0.12, 0.1), hip = CF(0.25, -0.4, -1.2) * A(0.03, 0.05, 0),
		load = CF(0.17, -0.45, -1.0) * A(-0.5, 0.12, 0.2), dump = CF(0.1, -0.34, -1.0) * A(0.95, 0.35, 0.2), clear = CF(0.14, -0.4, -1.05) * A(0.12, 0.4, 0.3),
	},
	gun12 = {
		carry = CF(0.34, -0.66, -0.6) * A(-0.1, 0.24, 0.04), run = CF(0.3, -0.8, -0.6) * A(0.5, 0.75, 0.25), hip = CF(0.27, -0.52, -0.92) * A(0.04, 0.05, 0),
		load = CF(0.22, -0.52, -0.7) * A(0.3, 0.5, -0.95), clear = CF(0.24, -0.52, -0.82) * A(0.12, 0.3, 0.2),
	},
	pipe38 = {
		carry = CF(0.42, -0.62, -1.1) * A(-0.28, 0.12, 0), run = CF(0.44, -0.66, -0.9) * A(0.8, 0.12, 0.1), hip = CF(0.25, -0.4, -1.2) * A(0.03, 0.05, 0),
		load = CF(0.16, -0.46, -1.0) * A(-0.12, 0.32, 0.22), clear = CF(0.14, -0.4, -1.05) * A(0.12, 0.4, 0.3),
	},
	flaregun = {
		carry = CF(0.42, -0.62, -1.1) * A(-0.28, 0.12, 0), run = CF(0.44, -0.66, -0.9) * A(0.8, 0.12, 0.1), hip = CF(0.25, -0.42, -1.2) * A(0.05, 0.05, 0),
		load = CF(0.16, -0.46, -1.0) * A(-0.12, 0.32, 0.22), clear = CF(0.14, -0.4, -1.05) * A(0.12, 0.4, 0.3),
	},
	nailgun = {
		carry = CF(0.42, -0.62, -1.1) * A(-0.28, 0.12, 0), run = CF(0.44, -0.66, -0.9) * A(0.8, 0.12, 0.1), hip = CF(0.27, -0.44, -1.2) * A(0.03, 0.05, 0),
		load = CF(0.2, -0.36, -1.02) * A(0.5, 0.35, 0.3), clear = CF(0.16, -0.4, -1.05) * A(0.2, 0.45, 0.3),
	},
	lever = {
		carry = CF(0.34, -0.66, -0.6) * A(-0.1, 0.24, 0.04), run = CF(0.3, -0.8, -0.6) * A(0.5, 0.75, 0.25), hip = CF(0.27, -0.52, -0.92) * A(0.04, 0.05, 0),
		load = CF(0.16, -0.5, -0.8) * A(0.16, 0.3, 0.55), clear = CF(0.22, -0.52, -0.82) * A(0.12, 0.3, 0.2),
	},
	crossbow = {
		carry = CF(0.36, -0.7, -0.62) * A(-0.08, 0.2, 0.06), run = CF(0.32, -0.84, -0.6) * A(0.45, 0.6, 0.2), hip = CF(0.27, -0.56, -0.92) * A(0.04, 0.05, 0),
		load = CF(0.18, -0.56, -0.78) * A(-0.08, 0.2, 0.12), dump = CF(0.14, -0.8, -0.85) * A(-0.35, 0.12, 0.04), clear = CF(0.2, -0.56, -0.82) * A(0.1, 0.26, 0.2),
	},
	rifle = {
		carry = CF(0.34, -0.68, -0.6) * A(-0.1, 0.24, 0.04), run = CF(0.3, -0.8, -0.6) * A(0.5, 0.75, 0.25), hip = CF(0.27, -0.55, -0.92) * A(0.04, 0.05, 0),
		load = CF(0.14, -0.6, -0.86) * A(0.16, 0.24, 0.12), clear = CF(0.2, -0.56, -0.86) * A(0.12, 0.26, 0.2),
	},
}
-- How much a thumb's forgiven, looking down the sights and not (radians)
local Aim = require(script.Parent.Aim)
local STOW = CF(0.42, -1.5, -0.75) * A(-0.9, 0.1, 0) -- out of the way, while the other one's seen to
local APART, UNLIKE = V(0.15, -0.02, 0), CF(0.02, -0.035, 0.05) * A(0.03, -0.03, 0.05) -- with one in each hand: how much further out they're held; and nobody's two hands are the same
local ELBOW, LEAN = V(0.8, -0.6, 0), 0.15
local RAISE, TAP = 0.2, 0.18 -- how long the big button's held before that means you're aiming; and how short a pull on the other one is a shove
local STAY = 0.75 -- how long it stays up after a shot from the glass

local clock = 0
local bag: Bag? = nil -- the last the server said about any of it
local leftWrist = CFrame.identity
local out, leftRest, rightRest = 0, CFrame.identity, CFrame.identity -- how far up the left one's come; and where they both are, in the camera's axes
local follow: number? = nil -- when the left one goes, the right one having gone

local job: thread?, stop = nil, false
local work, workTo, workAt, workGoal = 0, 0, CFrame.identity, CFrame.identity
local level, levelTill = 0, -1e3
local held, pressed, pending, lowerAt = false, -1e3, nil :: number?, nil :: number?
local eager = false -- you want them to go off as soon as your hands are back where they should be
local due, idle = false, 0 -- it's been fired since it was last seen to; and how long your hands have had nothing to do
local raised, raisedAt, fired = false, -1e3, false -- the other button
local inFingers: string? = nil
local hipSway = Vector3.zero
local hadG: Guns.Gun? = nil
local upAt = -1e3 -- when it came up to your eye

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- Your two hands --------------------------------------------------------------------------------------------------------

local function nowhere(at: CFrame): (CFrame, string)
	return at, "relax"
end
local function newArm(side: string): Arm
	return { side = side, from = nowhere, to = nowhere, k = 1, rate = 1, want = 0, lent = 0, fade = 5, rel = CFrame.identity, pose = "relax" }
end
local left, right = newArm("L"), newArm("R")

-- to: somewhere on the gun, or nothing, and it goes back to what it'd be doing without one
local function send(a: Arm, to: Place?, secs: number)
	local rate = 1 / max(secs, 0.03)
	a.fade = rate
	if not to then
		a.want = 0
		return
	end
	if a.lent > 0.02 then
		local rel, pose = a.rel, a.pose
		a.from = function(at: CFrame): (CFrame, string)
			return at * rel, pose
		end
	else
		a.from = to
	end
	a.to, a.k, a.rate, a.want = to, 0, rate, 1
end

local function where(a: Arm, at: CFrame): (CFrame, string)
	local k = smooth(a.k)
	local w1, p1 = a.from(at)
	local w2, p2 = a.to(at)
	local w = w1:Lerp(w2, k)
	-- hands travel in a curve, not a line
	local far = (w2.Position - w1.Position).Magnitude
	w += Body.cf:VectorToWorldSpace(V(0, -0.1, 0.06)) * (min(1, far) * sin(k * math.pi))
	a.rel, a.pose = at:ToObjectSpace(w), if k > 0.55 then p2 else p1
	return w, a.pose
end

-- A hand closed round something. In the gun's own axes: which part of it; which way the thumb points; which way the hand
-- lies across it; and half how thick it is
local function bar(side: string, at: () -> Vector3, along: Vector3, way: Vector3, thick: number, pose: string): Place
	return function(gun: CFrame): (CFrame, string)
		return Rig.grasp(side, gun * at(), gun:VectorToWorldSpace(along.Unit), gun:VectorToWorldSpace(way.Unit), thick), pose
	end
end
-- What the hand on the grip is doing. A small one, your finger's down the side of it until you mean it
local function finger(g: Guns.Gun, o: One): string
	return if g.fore then (if o.squeeze > 0.04 then "pull" else "trigger") elseif o.squeeze > 0.04 then "draw" else "ready"
end
-- And one laid flat against it. out: which way that side of it faces; fingers: which way they point
local function flat(side: string, at: () -> Vector3, out: Vector3, fingers: Vector3): Place
	return function(gun: CFrame): (CFrame, string)
		return Hands.palm(side, gun * at(), gun:VectorToWorldSpace(out.Unit), gun:VectorToWorldSpace(fingers.Unit)), "flat"
	end
end
-- Down beside your hip, where the pocket is
local function pocket(side: string): Place
	local s = if side == "L" then -1 else 1
	return function(_gun: CFrame): (CFrame, string)
		local you = CF(Body.cf.Position) * A(0, Body.yaw, 0)
		return Hands.palm(side, you * V(0.5 * s, -1.62, -0.42), you:VectorToWorldSpace(V(0.9 * s, 0.1, -0.4).Unit), you:VectorToWorldSpace(V(-0.1 * s, -0.9, -0.42).Unit)), "hook"
	end
end

-- The revolver's cylinder, and what it's hung on, wherever that's got to
local AXLE = V(0, 0.1833, 0)
local function crane(o: One): CFrame
	return CF(-0.02 * o.open, 0.11, 0) * A(0, 0, 1.47 * o.open) * CF(0, -0.11, 0)
end
local function chamber(o: One, i: number): CFrame
	-- the middle of a round that's all the way in
	local a = math.pi / 2 + (i + o.spin) * math.pi / 3
	return crane(o) * CF(0.044 * cos(a), AXLE.Y + 0.044 * sin(a), -0.2063)
end
-- A barrel that tips, and the hole at the back of it
local function tipped(o: One, g: Guns.Gun): CFrame
	local h = g.hinge or Vector3.zero
	return CF(h) * A(-0.85 * o.open, 0, 0) * CF(-h)
end
-- The lever, and the hand that's working it. It comes down and away from you, and the top of the thing slides back over
local function swung(o: One, g: Guns.Gun): CFrame
	local h = g.hinge or Vector3.zero
	return CF(h) * A(0.95 * o.slide, 0, 0) * CF(-h)
end
-- A string between two arms: where the middle of it is, and the end of each arm of it (s: 1, the right one)
local SPRUNG, HOOK, ROOT, ARM, SPREAD = V(0, 0.1815, -1.59), V(0, 0.1815, -0.6307), V(0.0477, 0.1137, -1.7527), V(0.8507, 0.1137, -1.606), 0.4
local function drawn(o: One): number
	return if o.live > 0 then 1 else o.open
end
local function limb(o: One, s: number): CFrame
	local h = V(ROOT.X * s, ROOT.Y, ROOT.Z)
	return CF(h) * A(0, -SPREAD * drawn(o) * s, 0) * CF(-h)
end
-- The rifle's bolt handle
local function knob(): Vector3
	local a = 1.3 * M.lift
	return V(0.131 * cos(a) + 0.091 * sin(a), 0.231 + 0.131 * sin(a) - 0.091 * cos(a), -0.497 + 0.33 * M.slide)
end

-- A round between finger and thumb, on its way in. fingers, palm: which way they point, and which way it faces, as you look at
-- it while you're loading: turned to you, so you see what you're doing. by: where along the round they have it
type Feed = { side: string, hand: CFrame }
local function between(gun: string, side: string, fingers: Vector3, palm: Vector3, by: number): Feed
	local y = fingers.Unit
	local z = (palm - y * palm:Dot(y)).Unit
	local turn = POSES[gun].load.Rotation:Inverse() * CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
	return { side = side, hand = CF(V(0, 0, by) - turn * V(if side == "L" then -0.07 else 0.07, 0.361, 0.234)) * turn }
end
local FEED: { [string]: Feed } = {
	pipe38 = between("pipe38", "L", V(0.74, 0.12, -0.66), V(0.42, 0.34, 0.84), 0.045),
	flaregun = between("flaregun", "L", V(0.74, 0.12, -0.66), V(0.42, 0.34, 0.84), 0.09),
	nailgun = between("nailgun", "L", V(0.5, 0.75, -0.42), V(0.6, -0.1, 0.8), 0.02),
	gun38 = between("gun38", "L", V(0.74, 0.12, -0.66), V(0.42, 0.34, 0.84), 0.045),
	gun12 = between("gun12", "L", V(0.7, 0.42, -0.58), V(0.6, 0.1, 0.8), 0.06),
	lever = between("lever", "R", V(-0.8, 0.1, -0.55), V(-0.45, -0.1, 0.88), 0.045),
	crossbow = between("crossbow", "L", V(0.8, -0.35, -0.45), V(0.3, 0.2, 0.92), 0.55),
	rifle = between("rifle", "R", V(-0.78, -0.12, -0.6), V(-0.5, 0.05, 0.86), 0.07),
}
-- where it is, in the gun's axes, its nose toward -Z
local function feedAt(g: Guns.Gun): CFrame
	if g.works == "wheel" then
		return CF((chamber(M, 0) * CF(0, 0, 0.24 * (1 - M.push))).Position)
	elseif g.works == "single" then
		return tipped(M, g) * CF(g.port + V(0, 0, 0.34 * (1 - M.push)))
	elseif g.works == "strip" then
		-- up the slot in the bottom of it, behind the others
		return CF(0, -0.3 + 0.34 * M.push, -0.16 - 0.24 * M.push) * A(0.75, 0, 0)
	elseif g.works == "lever" then
		return CF(0.17 - 0.13 * M.push, 0.106, -0.38 - 0.16 * M.push) * A(0, 0.55 * (1 - M.push) + 0.1, 0) -- in at the side of it
	elseif g.works == "cross" then
		-- down on to it from over the top, with its tail against the string
		return CF(-0.1 * (1 - M.push), 0.2 + 0.2 * (1 - M.push), -1.5 + 0.16 * (1 - M.push)) * A(0.12 * (1 - M.push), -0.1 * (1 - M.push), 0)
	elseif g.works == "pump" then
		return CF(0, -0.05 + 0.1 * M.push, -0.5 - 0.17 * M.push) * A(0.22 * (1 - M.push), 0, 0)
	end
	return CF(0.01, 0.4 - 0.17 * M.push, -0.57) * A(-0.1 * (1 - M.push), 0, 0)
end
local function feeding(g: Guns.Gun): Place
	local f = FEED[g.pattern or g.name]
	return function(gun: CFrame): (CFrame, string)
		return gun * feedAt(g) * f.hand, "round"
	end
end

local FORE: { [string]: Place } = {
	gun12 = bar("L", function(): Vector3
		return V(0, 0.077, -1.2 + 0.348 * M.slide)
	end, V(-0.35, 0, -0.94), V(0.9, 0.18, -0.34), 0.085, "fat"),
	rifle = bar("L", function(): Vector3
		return V(0, 0.075, -1.1)
	end, V(-0.35, 0, -0.94), V(0.9, 0.18, -0.34), 0.085, "fat"),
}
FORE.lever = bar("L", function(): Vector3
	return V(0, 0.07, -1.08)
end, V(-0.35, 0, -0.94), V(0.9, 0.18, -0.34), 0.075, "fat")
FORE.crossbow = bar("L", function(): Vector3
	return V(0, 0.08, -1.0)
end, V(-0.35, 0, -0.94), V(0.9, 0.18, -0.34), 0.08, "fat")
local LOOP: Place = function(gun: CFrame): (CFrame, string)
	local g = M.g
	return if g then gun * swung(M, g) * Guns.wrist(g) else gun, "trigger"
end
local STRING = bar("L", function(): Vector3
	return SPRUNG:Lerp(HOOK, M.open) + V(0, 0.02, 0)
end, V(-1, 0, 0), V(0, 0.55, -0.83), 0.03, "fat") -- fingers over the string
local CUP = bar("L", function(): Vector3
	return V(-0.02, -0.035, -0.05)
end, V(0, 0.95, -0.3), V(0.35, -0.25, -0.9), 0.12, "fat")
local WHEEL = bar("L", function(): Vector3
	return (crane(M) * CF(0, AXLE.Y, -0.3)).Position
end, V(0.05, 0.4, -0.9), V(0.75, -0.6, -0.25), 0.075, "fat") -- round the cylinder, from the left and over the top
local ROD = flat("L", function(): Vector3
	return (crane(M) * CF(0, AXLE.Y, -0.47)).Position
end, V(0, 0, -1), V(0.4, 0.9, 0))
local SHUT = flat("L", function(): Vector3
	return (crane(M) * CF(-0.07, AXLE.Y, -0.3)).Position
end, V(-1, 0, 0), V(0, 0.75, -0.66))
local TIP = bar("L", function(): Vector3
	local g = M.g
	return if g then tipped(M, g) * V(0, g.muzzle.Y - 0.01, g.muzzle.Z * 0.62) else Vector3.zero
end, V(-0.2, 0.1, -0.95), V(0.8, -0.5, -0.2), 0.07, "fat") -- round the barrel of one that tips
local NOSE = bar("L", function(): Vector3
	return V(0, 0.2, -0.5 + 0.06 * M.slide)
end, V(0, 0.9, -0.4), V(0.75, -0.3, -0.5), 0.05, "fat")
local KNOB = bar("R", knob, V(-0.1, 0.9, 0.42), V(-0.5, -0.05, -0.86), 0.03, "knob")
local POCKET = { L = pocket("L"), R = pocket("R") } :: { [string]: Place }

-- What's in it --------------------------------------------------------------------------------------------------------------

local function did(what: string, after: number)
	Barrel.did(M, M == L, what, after)
end
-- Where the one you're seeing to is: it's in your right hand, whichever it is
local function mine(): CFrame
	local r, g = R.g, M.g
	return if M == R or not r or not g then Hands.frame else Hands.frame * Guns.wrist(r) * Guns.wrist(g):Inverse()
end
-- What anybody asking about "the gun" is told
local function tally()
	Gun.g, Gun.live, Gun.spent, Gun.jam, Gun.pocket, Gun.known = R.g, R.live, R.spent, R.jam, R.pocket, R.known
end

local function noise(level: number)
	Body.noise("item", level, 0)
end

-- What your hands are doing about it -------------------------------------------------------------------------------------

local function pause(secs: number)
	local t = 0
	while t < secs do
		t += coroutine.yield() :: number
	end
end
local function over(secs: number, f: (k: number) -> ())
	local t = 0
	while t < secs do
		t = min(secs, t + (coroutine.yield() :: number))
		f(smooth(t / secs))
	end
end
local function start(name: string, f: () -> ())
	Gun.busy, stop = name, false
	job = coroutine.create(f)
end
-- Something a gun does that takes no hands, if there's one in each: then the two of them see to it apart
local function go(o: One, name: string, f: () -> ())
	if Gun.two then
		o.doing, o.turn = name, coroutine.create(f)
	else
		start(name, f)
	end
end

-- Where it's held meanwhile
local function pose(at: CFrame)
	if work < 0.02 then
		workAt = at
	end
	workGoal, workTo = at, 1
end

-- Both hands back where they live
local function settle(secs: number)
	local g = M.g
	send(right, nil, secs)
	send(left, if g then FORE[g.pattern or g.name] else nil, secs)
	workTo = 0
end

-- Whatever that was, it's over, and the gun's as it would be
local function abandon()
	job, Gun.busy, pending, follow, inFingers = nil, "", nil, nil, nil
	due, eager = true, false
	M = R
	for _, o in { R, L } do
		o.doing, o.turn = "", nil
		Barrel.shut(o)
	end
	settle(0.15)
end

local CASE = { pump = "shell12", bolt = "case762", strip = "nailone", lever = "case38" }
local function hull(g: Guns.Gun, mesh: string)
	-- out to the right, up, and back over your shoulder
	local at = mine() * CF(g.port)
	Shots.throw(mesh, at, at:VectorToWorldSpace(V(7 + 3 * random(), 7 + 3 * random(), 1 + 2 * random())) + Body.vel)
end

-- The pump, or the bolt, there and back. what: whatever's thrown out on the way
local function rack(g: Guns.Gun, what: string?, quick: number)
	if g.works == "strip" then
		over(0.12 * quick, function(k: number)
			M.slide = max(M.slide, k)
		end)
		if what then
			hull(g, what)
		end
		Haptics.play("rack", 0.6)
		over(0.12 * quick, function(k: number)
			M.slide = 1 - k
		end)
		return
	end
	if g.works == "lever" then
		send(right, LOOP, 0.05)
		Ear.play("LeverDown", nil, {})
		noise(52)
		over(0.12 * quick, function(k: number)
			M.slide = max(M.slide, k)
		end)
		Haptics.play("rack", 0.7)
		if what then
			hull(g, what)
		end
		pause(0.03 * quick)
		Ear.play("LeverUp", nil, {})
		over(0.12 * quick, function(k: number)
			M.slide = 1 - k
		end)
		M.recv += V(-0.5, 0, 0.5)
		send(right, nil, 0.08)
		return
	end
	if g.works == "pump" then
		Ear.play("PumpBack", nil, {})
		noise(56)
		over(0.13 * quick, function(k: number)
			M.slide = max(M.slide, k)
		end)
		Haptics.play("rack", 0.8)
		if what then
			hull(g, what)
		end
		pause(0.05 * quick)
		Ear.play("PumpOn", nil, {})
		over(0.14 * quick, function(k: number)
			M.slide = 1 - k
		end)
		M.recv += V(-0.7, 0, 0.8)
		return
	end
	send(right, KNOB, 0.15 * quick)
	pause(0.14 * quick)
	Ear.play("BoltUp", nil, {})
	noise(54)
	over(0.1 * quick, function(k: number)
		M.lift = max(M.lift, k)
	end)
	Ear.play("BoltBack", nil, {})
	over(0.13 * quick, function(k: number)
		M.slide = max(M.slide, k)
	end)
	Haptics.play("rack", 0.8)
	if what then
		hull(g, what)
	end
	pause(0.05 * quick)
	Ear.play("BoltOn", nil, {})
	over(0.14 * quick, function(k: number)
		M.slide = 1 - k
	end)
	Ear.play("BoltDown", nil, {})
	over(0.09 * quick, function(k: number)
		M.lift = 1 - k
	end)
	Haptics.play("tap", 0.8)
	send(right, nil, 0.13 * quick)
	pause(0.12 * quick)
end

-- After one's gone off: what's between you and the next
local function cycle(o: One, g: Guns.Gun, what: string)
	if g.works == "wheel" then
		over(0.11, function(k: number)
			o.spin = math.floor(o.spin + 0.001) + k * 0.999
		end)
		o.spin = math.floor(o.spin + 0.5)
		Ear.play("CylTick", nil, { vol = 0.6 })
		pause(max(0, g.every - 0.13))
		return
	elseif g.works == "single" then
		pause(g.every)
		return
	elseif g.works == "strip" then
		-- its nose goes back, and the next one's shoved up behind it
		over(0.05, function(k: number)
			o.slide = 0.6 * k
		end)
		if what == "stick" then
			o.slide = 0.3
			Ear.play("GunStrain", nil, { pitch = 1.25 })
			noise(50)
			Haptics.play("clang", 0.5)
			Gun.said:Fire("stick")
			return
		end
		over(0.1, function(k: number)
			o.slide = 0.6 * (1 - k)
		end)
		pause(max(0, g.every - 0.15))
		return
	end
	if g.works == "cross" then
		-- the string's home, and it hums about it
		over(0.05, function(k: number)
			o.open = 1 - k
		end)
		over(0.3, function(k: number)
			o.open = 0.05 * (1 - k) * sin(k * 40)
		end)
		o.open = 0
		pause(max(0, g.every - 0.35))
		return
	end
	pause(if g.works == "lever" then 0.09 else 0.16)
	if what == "stick" then
		-- it starts back, and that's as far as it goes
		if g.works == "bolt" then
			send(right, KNOB, 0.15)
			pause(0.15)
			over(0.08, function(k: number)
				M.lift = k
			end)
		end
		Ear.play("GunStrain", nil, {})
		noise(52)
		over(0.09, function(k: number)
			M.slide = 0.3 * k
		end)
		Haptics.play("clang", 0.6)
		Gun.said:Fire("stick")
		pause(0.1)
		if g.works == "bolt" then
			send(right, nil, 0.14)
		end
		return
	end
	rack(g, CASE[g.works], 1)
end

-- Letting it off ----------------------------------------------------------------------------------------------------------

-- Both the crosshair and the shot follow the iron sights as they settle.
function Gun.sight(g: Guns.Gun): Vector3
	local bore = (Hands.cf * V(0,g.sight,g.muzzle.Z)).Unit
	return V(0,0,-1):Lerp(bore,smooth(Gun.aimed)).Unit
end

local function letOff(o: One, what: string)
	local g = o.g
	if not g then
		return
	end
	local cam = Body.cf
	local k = smooth(Gun.aimed)
	if g.power then
		-- it's an arrow. It'll drop, and there's nothing to hear
		local way = Aim.shot(cam.Position, cam:VectorToWorldSpace(Gun.sight(g)), k, g.power)
		local blunt = select(4, Guns.read(o.load)) > 0
		o.load, o.rev, o.acted, o.wear, o.open, o.squeeze = 0, o.rev + 1, clock, max(0.02, o.wear - 1 / g.life), 1, 0.16
		Barrel.read(o)
		if Gun.arrow then
			Gun.arrow(cam.Position, way, g.power, blunt)
		end
		Ear.play("BowTwang", nil, {})
		o.recv += V(g.kick.Y * 1.35, g.kick.Z * (random() - 0.5), g.kick.X * 1.35)
		Body.jolt(0.5, 0, 0.1 * (random() - 0.5))
		Haptics.play("shot", 0.4)
		Body.heard(g.loud)
		levelTill = clock + 0.9
		fired = true
		Gun.said:Fire("fired")
		return
	end
	local way, help = Aim.shot(cam.Position,cam:VectorToWorldSpace(Gun.sight(g)),k)
	local loose = g.spread + (g.loose * (1-k) + (if Gun.two then Guns.WIDE else 0)) * (1-.4*help)
	Diagnostics.note("aim", string.format("%s%s %s, helped %.0f%%", g.name, if o == L then " (left)" else "", if k > 0.5 then "sights up" else "from the hip", 100 * help))
	local loud = Barrel.fire(o, g, o == L, what, if o == L then L.frame else Hands.frame, way, loose)
	Haptics.play("shot", if loud < 95 then 0.35 elseif g.fore then 1 else 0.75)
	Body.heard(loud)
	levelTill = clock + 0.9
	fired = true
	Gun.said:Fire("fired")
end

local function able(): boolean
	return Body.alive and not Body.fallen and not Body.bed and Body.gripped <= 0 and Body.afloat < 0.3 and not Body.swimming and not Body.ladder and not Body.climb and not Body.aloft
		and Hands.item.gun ~= nil and Hands.item.gun == Gun.g and Hands.up > 0.6 and Hands.shoving <= 0 and Hands.stomping == nil and Hands.flail <= 0.3 and not Hands.wanted("R", "")
end

local function click(o: One, g: Guns.Gun)
	Ear.play("GunClick", nil, {})
	noise(40)
	Haptics.play("tap", 0.8)
	o.squeeze, o.ham = 0.16, 0
	o.recv += V(-0.5, 0, 0)
	levelTill = clock + 0.6
	if g.works == "wheel" and (Gun.busy == "" or Gun.two) then
		go(o, "cycle", function()
			cycle(o, g, "click")
		end)
	end
end

-- The trigger, all the way back
local function pull(o: One)
	local g = o.g
	if not g or g.fault then return end
	due, idle = true, 0
	if o.live < 1 then
		click(o, g)
		o.known = true
		Gun.said:Fire(if o.pocket > 0 then "empty" else "out")
		return
	end
	local function snap(what: string)
		Barrel.did(o, o == L, "snap", Guns.after(g, o.load, what, o.seed, o.rev))
	end
	local what = Guns.pull(g, o.wear, o.seed, o.rev, o.load)
	if what == "dud" then
		o.dudIn = true
		if g.works == "wheel" then
			o.wheel[-math.floor(o.spin + 0.5) % 6 + 1] = "spent"
		end
		snap(what)
		click(o, g)
		Gun.said:Fire(if g.works == "wheel" then "dudwheel" elseif g.works == "single" then "dudone" else "dud")
	elseif what == "bind" then
		snap(what)
		Ear.play("GunStrain", nil, {})
		noise(46)
		Haptics.play("creak", 0.7)
		o.squeeze = 0.3
		o.recv += V(-0.9, 0.5, 0)
		levelTill = clock + 0.6
		Gun.said:Fire("bind")
	elseif what == "late" then
		-- a click; and then, while you're looking at it
		local wait = Guns.late(o.seed, o.rev)
		click(o, g)
		go(o, "late", function()
			pause(wait)
			letOff(o, "late")
			Gun.said:Fire("late")
			cycle(o, g, "late")
		end)
	else
		o.dudIn = false
		letOff(o, what)
		go(o, "cycle", function()
			cycle(o, g, what)
		end)
	end
end

-- Would it go off, if you asked it to?
local function ready(o: One): boolean
	return o.g ~= nil and o.g.fault == nil and o.jam == 0 and o.live > 0
end

-- One in each hand, and the one press: the right, and then the left; or whichever of them will. The first time one of them
-- won't you hear that too, and it's seen to as soon as your hands have nothing else to do
local function tries(o: One): boolean
	return ready(o) or o.jam == 0 and o.live < 1 and not o.known
end
local function pullBoth()
	local r, l = tries(R), tries(L) and out > 0.9
	due, idle = true, 0
	if r then
		pull(R)
	end
	if l and r then
		follow = clock + Guns.APART
	elseif l then
		pull(L)
	elseif not r then
		pull(if R.live < 1 then R else L)
	end
end

-- Clearing it ---------------------------------------------------------------------------------------------------------------

-- (the hands' part of it, one gun at a time)
local function unstick(g: Guns.Gun)
	pose(POSES[g.pattern or g.name].clear)
	if g.works == "wheel" then
		send(left, WHEEL, 0.2)
	elseif g.works == "bolt" then
		send(right, KNOB, 0.16)
	elseif g.works == "lever" then
		send(right, LOOP, 0.12)
	elseif g.works == "strip" then
		send(left, NOSE, 0.18)
	end
	pause(0.2)
	while M.jam > 0 and not stop do
		local last = M.jam == 1
		if last and g.works ~= "wheel" then
			Ear.play("GunFree", nil, {})
			did("rack", Guns.load(M.live, M.spent, 0, 1))
			if g.works == "bolt" then
				right.k, right.to = 1, KNOB
			end
			local what: string? = CASE[g.works]
			if M.dudIn then
				what = g.round or g.ammo
			end
			rack(g, what, 1.15)
			M.dudIn = false
			Gun.said:Fire("clear")
			break
		end
		-- a heave, and it gives a little
		Ear.play("GunStrain", nil, { pitch = 0.92 + 0.16 * random() })
		noise(50)
		Haptics.play("clang", 0.55)
		Body.effort = min(1.2, Body.effort + 0.02)
		did("rack", Guns.load(M.live, M.spent, M.jam - 1, 1))
		M.recv += V(1.6, 1.2 * (random() - 0.5), 1.8)
		if g.works == "wheel" then
			local base = M.spin
			over(0.12, function(k: number)
				M.spin = base + (if last then math.ceil(base + 0.01) - base else 0.14) * k
			end)
			if last then
				M.spin = math.floor(M.spin + 0.5)
				Ear.play("GunFree", nil, {})
				Ear.play("CylTick", nil, {})
				Gun.said:Fire("clear")
				pause(0.08)
				break
			end
		else
			local base = M.slide
			over(0.07, function(k: number)
				M.slide = base + 0.16 * k
			end)
			over(0.1, function(k: number)
				M.slide = base + 0.16 - 0.1 * k
			end)
		end
		pause(0.12) -- (and again, till it lets go. You've only to ask the once)
	end
end

-- Feeding it ------------------------------------------------------------------------------------------------------------------

local function wanting(g: Guns.Gun): boolean
	return not stop and M.pocket > 0 and M.live + M.spent < g.holds
end

-- To the pocket and back, for as many as there's room for: three at a time is what your fingers will hold
local function rounds(g: Guns.Gun, a: Arm)
	while wanting(g) do
		send(a, POCKET[a.side], 0.26)
		pause(0.25)
		Ear.play("RoundsPick", nil, {})
		pause(0.08)
		if g.works == "cross" then
			pause(0.12) -- (it's long)
		end
		inFingers, M.push = g.round or g.ammo, 0
		send(a, feeding(g), 0.27)
		pause(0.25)
		for i = 1, if g.fed then 1 else 3 do
			if not wanting(g) then
				break
			elseif i > 1 then
				-- the next one, up from under your other fingers
				over(0.1, function(k: number)
					M.push = 1 - k
				end)
				inFingers = g.round or g.ammo
				pause(0.03)
			end
			over(0.13, function(k: number)
				M.push = k
			end)
			Ear.play(if g.works == "strip" then "StripIn" elseif g.works == "cross" then "BowNock" elseif g.ammo == "round38" or g.works == "bolt" then "RoundIn" else "ShellIn", nil, {})
			noise(42)
			Haptics.play("press", 1)
			inFingers = nil
			if g.works == "wheel" then
				M.wheel[-math.floor(M.spin + 0.5) % 6 + 1] = "live"
			end
			local n = min(g.fed or 1, g.holds - M.live - M.spent, M.pocket)
			local had = bag
			local kind = if g.power and had then Quiver.pick(had.counts) else nil
			Barrel.did(M, M == L, "feed", Guns.load(M.live + n, M.spent, 0, if kind then (if kind == "blunts" then 1 else 0) else select(4, Guns.read(M.load))), nil, kind)
			table.insert(M.fed, { rev = M.rev, n = n })
			for _, o in { R, L } do
				if o.g and o.g.ammo == g.ammo then
					o.pocket -= n
				end
			end
			if g.works == "wheel" and wanting(g) then
				local base = math.floor(M.spin + 0.5)
				over(0.07, function(k: number)
					M.spin = base + k
				end)
			end
		end
		inFingers = nil
	end
end

local function fill(g: Guns.Gun)
	local P = POSES[g.pattern or g.name]
	Ear.play("Cloth", nil, { vol = 0.5 })
	pose(P.load)
	if g.works == "wheel" then
		M.spin = math.floor(M.spin + 0.5)
		send(left, WHEEL, 0.18)
		pause(0.15)
		Ear.play("CylOpen", nil, {})
		noise(46)
		over(0.15, function(k: number)
			M.open = k
		end)
		if M.spent > 0 then
			pose(P.dump or P.load)
			send(left, ROD, 0.2)
			pause(0.27)
			Ear.play("CasesFall", nil, {})
			noise(48)
			Haptics.play("tap", 0.9)
			M.recv += V(1.2, 0, 0.6)
			for i, x in M.wheel do
				if x == "spent" then
					local at = mine() * chamber(M, i - 1)
					Shots.throw("case38", at * CF(0, 0, 0.16), at:VectorToWorldSpace(V(random() - 0.5, random() - 0.5, 3.5 + random())) + Body.vel)
					M.wheel[i] = ""
				end
			end
			did("tip", Guns.load(M.live, 0, 0, select(4, Guns.read(M.load))))
			pause(0.2)
			pose(P.load)
			pause(0.06)
		end
		-- round to the first one with nothing in it
		for _ = 1, 6 do
			if M.wheel[-math.floor(M.spin + 0.5) % 6 + 1] == "" then
				break
			end
			M.spin += 1
		end
		rounds(g, left)
		send(left, SHUT, 0.17)
		pause(0.14)
		-- and round to one that's worth firing
		for _ = 1, 6 do
			if M.live == 0 or M.wheel[-math.floor(M.spin + 0.5) % 6 + 1] == "live" then
				break
			end
			M.spin -= 1
		end
		over(0.11, function(k: number)
			M.open = 1 - k
		end)
		Ear.play("CylClose", nil, {})
		noise(50)
		Haptics.play("tap", 1)
		M.recv += V(0.4, -1.1, 0)
	elseif g.works == "single" then
		send(left, TIP, 0.18)
		pause(0.17)
		Ear.play("TipDown", nil, {})
		noise(48)
		over(0.16, function(k: number)
			M.open = k
		end)
		Haptics.play("tap", 0.8)
		if M.spent > 0 then
			-- back over your thumb it comes
			local at = mine() * tipped(M, g) * CF(g.port + V(0, 0, 0.2))
			Shots.throw(if g.ammo == "round38" then "case38" else "shell12", at, at:VectorToWorldSpace(V(1.5 + random(), 3 + random(), 5 + 2 * random())) + Body.vel)
			did("tip", Guns.load(M.live, 0, 0, select(4, Guns.read(M.load))))
			M.recv += V(0.8, 0, 0.4)
			pause(0.14)
		end
		rounds(g, left)
		send(left, TIP, 0.16)
		pause(0.13)
		over(0.11, function(k: number)
			M.open = 1 - k
		end)
		Ear.play("TipUp", nil, {})
		noise(52)
		Haptics.play("tap", 1)
		M.recv += V(0.7, 0.5, 0)
	elseif g.works == "strip" then
		pause(0.12)
		rounds(g, left)
	elseif g.works == "lever" then
		local dry = M.live == 0
		pause(0.12)
		rounds(g, right)
		send(right, nil, 0.18)
		workTo = 0
		pause(0.17)
		if dry and M.live > 0 then
			rack(g, nil, 1)
		end
	elseif g.works == "cross" then
		if M.open < 0.9 then
			-- your boot in the end of it, and your back into it
			pose(P.dump or P.load)
			send(left, STRING, 0.26)
			pause(0.3)
			Ear.play("BowHaul", nil, {})
			noise(36)
			Body.effort = min(1.2, Body.effort + 0.06)
			over(0.85, function(k: number)
				M.open = k
			end)
			Ear.play("BowCatch", nil, {})
			noise(42)
			Haptics.play("tap", 1)
			M.recv += V(-0.6, 0, 0.3)
			pause(0.1)
		end
		pose(P.load)
		rounds(g, left)
		pause(0.08)
	elseif g.works == "pump" then
		local dry = M.live == 0
		pause(0.18)
		rounds(g, left)
		send(left, FORE[g.pattern or g.name], 0.2)
		workTo = 0
		pause(0.2)
		if dry and M.live > 0 then
			rack(g, nil, 1)
		end
	else
		send(right, KNOB, 0.16)
		pause(0.15)
		Ear.play("BoltUp", nil, {})
		noise(52)
		over(0.1, function(k: number)
			M.lift = k
		end)
		Ear.play("BoltBack", nil, {})
		over(0.13, function(k: number)
			M.slide = k
		end)
		rounds(g, right)
		send(right, KNOB, 0.2)
		pause(0.18)
		Ear.play("BoltOn", nil, {})
		noise(52)
		over(0.14, function(k: number)
			M.slide = 1 - k
		end)
		Ear.play("BoltDown", nil, {})
		over(0.09, function(k: number)
			M.lift = 1 - k
		end)
		Haptics.play("tap", 0.8)
	end
end

-- What needs doing to that one: clearing first, and then as many as it'll take
local function wants(o: One): string?
	local g = o.g
	if not g or g.fault then
		return nil
	elseif o.jam > 0 then
		return "jam"
	elseif o.pocket < 1 then
		return nil
	elseif o.live == 0 then
		return "empty"
	end
	return if o.live < g.holds then "short" else nil
end

local function clearing(g: Guns.Gun)
	start("clear", function()
		unstick(g)
		settle(0.2)
		pause(0.12)
	end)
end
local function loading(g: Guns.Gun)
	start("load", function()
		fill(g)
		settle(0.2)
		pause(0.14)
		Gun.said:Fire("loaded")
	end)
end
-- Both of them, one and then the other. The one you're not seeing to goes under your arm
local function overhaul()
	start("load", function()
		local worst = if not ready(R) and ready(L) then { R, L } elseif not ready(L) and ready(R) then { L, R } else { R, L }
		for _, o in worst do
			local g = o.g
			if g and wants(o) and not stop then
				if o ~= M then
					pose(STOW)
					pause(0.2)
					M = o
				end
				if o.jam > 0 then
					unstick(g)
				end
				if not stop and wants(o) then
					fill(g)
				end
			end
		end
		if M ~= R then
			settle(0.2)
			pose(STOW)
			pause(0.18)
			M = R
		end
		settle(0.2)
		pause(0.14)
		Gun.said:Fire("loaded")
	end)
end

-- Up against a board, and one nail in it
function Gun.nail(at: Vector3, out_: Vector3, done: () -> ()): boolean
	local g = R.g
	if not g or g.works ~= "strip" or Gun.busy ~= "" or R.turn or not able() then
		return false
	end
	local function against(back: number): CFrame
		local d = Body.cf:PointToObjectSpace(at + out_ * (0.03 + back))
		local way = Body.cf:VectorToObjectSpace(-out_)
		if d.Magnitude > 1.9 then
			d = d.Unit * 1.9 -- (as far as your arm'll go)
		end
		return CFrame.lookAlong(d, way, if abs(way.Y) > 0.9 then V(0, 0, 1) else V(0, 1, 0)) * CF(-g.muzzle)
	end
	start("nail", function()
		Gun.lower()
		pose(against(0.1))
		over(0.13, function()
			workGoal, work = against(0.1), max(work, 0.5)
		end)
		over(0.07, function(k: number)
			workGoal = against(0.1 * (1 - k))
		end)
		done()
		R.squeeze = 0.12
		R.recv += V(0.7, 0, 1.6)
		Haptics.play("nail", 1)
		Body.jolt(-0.2, 0.03, 0.04)
		cycle(R, g, "fire")
		settle(0.2)
		pause(0.05)
	end)
	return true
end
-- What's in it that'd do for a board
function Gun.nails(): number
	local g = R.g
	return if g and g.ammo == "nails" and R.jam == 0 then R.live else 0
end

-- What you want of it ---------------------------------------------------------------------------------------------------------

-- Is there anything your hands could usefully do to it? jam: it won't go; empty: it can't; short: it's not full. With one in
-- each hand there's no hurry while either of them will
function Gun.need(): string?
	if Gun.busy == "load" or Gun.busy == "clear" then
		return nil
	end
	local a = wants(R)
	if not Gun.two then
		return a
	end
	local b = wants(L)
	if ready(R) or ready(L) then
		return if a or b then "short" else nil
	end
	return if a == "jam" or b == "jam" then "jam" else a or b
end

-- See to it, whichever of those it is
function Gun.see(): boolean
	local g = R.g
	local need = Gun.need()
	if not g or not need or not able() or Gun.busy ~= "" or R.turn or L.turn then
		return false
	end
	Gun.lower()
	if Gun.two then
		overhaul()
	elseif need == "jam" then
		clearing(g)
	else
		loading(g)
	end
	return true
end

-- What the big button says
function Gun.word(): string?
	local g = R.g
	if not g then
		return nil
	elseif g.fault then
		return "INSPECT"
	elseif Gun.busy == "load" then
		return if not ready(R) and not (Gun.two and ready(L)) then "LOAD" elseif Gun.two then "FIRE" else "STOP"
	elseif Gun.two and (ready(R) or ready(L)) then
		return "FIRE"
	elseif R.jam > 0 or Gun.two and L.jam > 0 then
		return "CLEAR"
	elseif R.live == 0 and R.known then
		return if R.pocket > 0 or Gun.two and L.pocket > 0 then "LOAD" else "EMPTY"
	end
	return "FIRE"
end

function Gun.press()
	local g = R.g
	if g and g.fault then
		Gun.said:Fire(g.fault)
		return
	end
	if not g then
		return
	end
	held, pressed = true, clock
	if Gun.busy == "load" then
		if Gun.two and (ready(R) or ready(L)) then
			stop, eager = true, true -- (leave it, and let them have what there is)
		elseif ready(R) then
			stop, due = true, false -- that'll do
		end
		return -- (nothing in it yet: they want it to go off, and this is the quickest way there is)
	elseif Gun.busy == "clear" then
		return
	elseif Gun.two then
		if not ready(R) and not ready(L) and (R.known or R.jam > 0) and Gun.need() then
			Gun.see()
		else
			pending = clock -- (there's nothing to bring up to your eye, so there's nothing to wait for)
		end
		return
	elseif R.jam > 0 and Gun.busy == "" then
		if able() then
			clearing(g)
		end
		return
	elseif R.live == 0 and R.known and R.pocket > 0 then
		Gun.see()
		return
	end
	if Input.device ~= "touch" then
		pending = clock
	end
end

function Gun.release()
	if not held then
		return
	end
	held = false
	if Input.device == "touch" and Gun.g and not Gun.two and Gun.busy ~= "load" and Gun.busy ~= "clear" and clock - pressed < 30 and lowerAt ~= -1 then
		pending = clock
		if Gun.up then
			lowerAt = clock + STAY
		end
	end
	if lowerAt == -1 then
		lowerAt = nil
	end
end

-- The other button: up to your eye for as long as it's down
function Gun.raise()
	raisedAt, fired = clock, false
	if Gun.two then
		return -- (whichever of them would that be?)
	end
	raised = true
	if Gun.busy == "load" then
		stop = true
	end
end
-- true if that was only a tap, and what you wanted was to get somebody off you: which it takes a stock to do
function Gun.drop(): boolean
	raised = false
	return R.g ~= nil and not Gun.small() and clock - raisedAt < TAP and not fired and Gun.busy ~= "load"
end

-- One hand's enough for what you've got out
function Gun.small(): boolean
	return R.g ~= nil and (R.g :: Guns.Gun).fore == nil
end

-- Something else you've got would go with it, one in each hand
function Gun.partnered(b: Bag): boolean
	return Gun.small() and #Guns.partners(b.tools, b.hand) > 0
end

-- Down from your eye, whoever wanted it there
function Gun.lower()
	Gun.up, raised, pending = false, false, nil
	lowerAt = if held then -1 else nil -- (and letting go of the button now doesn't mean anything)
end

-- Something's happened that your hands have to stop for
function Gun.shaken()
	if Gun.busy == "load" or Gun.busy == "clear" then
		stop, due = true, true
	end
end

-- What the server says you've got, or your own hand's just gone to something else
function Gun.bag(b: Bag)
	bag = b
	local mine = b.tools[b.hand]
	local other = if mine then mine.mate else nil -- (if there's two of them, there's one for each hand)
	for _, o in { R, L } do
		if o.doing == "late" or o == R and Gun.busy == "late" then
			local t = if o == R then mine else other
			if o.g and (not t or t.name ~= (o.g :: Guns.Gun).name or (t.seed or 1) ~= o.seed) then
				letOff(o, "late") -- it was never going to wait for you to put it away
			end
		end
	end
	local new, with = Barrel.take(R, mine), Barrel.take(L, other)
	Gun.two = R.g ~= nil and L.g ~= nil
	if new or with then
		abandon()
		Gun.lower()
	end
	if new then
		level, levelTill = 0, -1e3
		out = 0
		if R.g and not R.g.fault and not Gun.two then
			Gun.said:Fire("hold")
		end
	end
	if Gun.two and (new or with) then
		Gun.said:Fire("pair")
	end
	for _, o in { R, L } do
		local g = o.g
		if g then
			local gone = 0
			for _, x in { R, L } do
				gone += if x.g and x.g.ammo == g.ammo then Barrel.fed(x) else 0
			end
			o.pocket = max(0, (b.counts[if g.power then Quiver.pick(b.counts) else g.ammo] or 0) - gone)
		end
	end
	tally()
end

-- Every frame, before your hands ----------------------------------------------------------------------------------------------

-- The same thing with the other hand
local function mirror(a: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a:GetComponents()
	return CF(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end
-- Back into you, and round the end of whatever's holding it
local function kicked(o: One, butt: number): CFrame
	local r = o.rec
	return CF(0, 0, butt + r.Z) * A(r.X, r.Y, r.Y * 0.4) * CF(0, 0, -butt)
end
-- Where that leaves the one in your left hand: as far from where it'd be as whatever's moving your right hand has moved that
local function leftFrame(gun: CFrame): CFrame
	local now = Body.cf:ToObjectSpace(gun)
	local by = now.Position - rightRest.Position
	return Body.cf * (CF(leftRest.Position + by - V(0, 1.5 * (1 - out) * (1 - out), 0)) * now.Rotation * rightRest.Rotation:Inverse() * leftRest.Rotation)
end

local wished = false
function Gun.step(dt: number)
	clock += dt
	Barrel.clock = clock
	local g = R.g
	if not g or Hands.item.gun ~= g then
		-- put away, or not out yet
		Body.aiming, Hands.both = false, false
		Gun.aimed = max(0, Gun.aimed - dt * 6)
		Input.calm, Input.pace = 1, 1
		hadG, out = nil, 0
		if not Hands.item.gun then
			Hands.hold = nil
		end
		return
	end
	local two = g.fore ~= nil
	local P = POSES[g.pattern or g.name]
	if hadG ~= g then
		hadG = g
		due = false
		left.lent, right.lent = 0, 0
		settle(0.2)
		left.lent = if two then 1 else 0
	end
	Barrel.believe(R)
	Barrel.believe(L)
	local ok = able()
	if not ok and Gun.busy ~= "" and Gun.busy ~= "cycle" and Gun.busy ~= "late" then
		if Hands.shoving > 0 or Hands.stomping or Hands.flail > 0.3 or not Body.alive or Body.fallen or Body.afloat >= 0.3 or Body.ladder or Body.climb or Body.aloft or Body.gripped > 0 then
			abandon()
		end
	end
	-- wanting to run, afresh, is wanting to be done with it
	if Input.wish and not wished and (Gun.busy == "load" or Gun.busy == "clear") then
		stop, due = true, true
	end
	wished = Input.wish

	-- up, or down
	local want = raised
	if Input.device == "touch" then
		if held and lowerAt ~= -1 and clock - pressed > RAISE and R.jam == 0 and Gun.busy ~= "load" and Gun.busy ~= "clear" then
			want, lowerAt = true, nil
		elseif lowerAt and (lowerAt :: number) > clock then
			want = true
		end
	end
	if not ok or g.fault or Gun.two or Gun.busy == "load" or Gun.busy == "clear" or Hands.flare or Hands.reaching("watch") or Hands.wanted("L", "") then
		want = false
	end
	local wasUp = Gun.up
	if want and not wasUp then
		upAt = clock
		Ear.play("GunUp", nil, { vol = 0.7 })
		if not two and not (Hands.light and not Worn.lamp) and not Hands.flare then
			send(left, CUP, 0.2)
		end
	elseif Gun.up and not want and not two and Gun.busy ~= "load" and Gun.busy ~= "clear" then
		send(left, nil, 0.22)
	end
	Gun.up = want
	if not two and want and Hands.light and not Worn.lamp and left.want > 0 then
		send(left, nil, 0.15) -- that hand's got the torch in it
	end
	Gun.aimed = clamp(Gun.aimed + (if want then dt / g.up else -dt / (g.up * 0.8)), 0, 1)
	if want and g.works == "wheel" and Gun.aimed > 0.7 and R.ham == 0 and Gun.busy == "" and R.live + R.spent > 0 and R.squeeze <= 0 then
		R.ham = 0.001
		Ear.play("HamBack", nil, {})
		noise(36)
		Haptics.play("press", 0.8)
	elseif not want and R.ham > 0 and Gun.busy == "" then
		R.ham = max(0, R.ham - dt * 8)
	elseif R.ham > 0 then
		R.ham = min(1, R.ham + dt * 11)
	end

	-- whatever they're in the middle of
	local j = job
	if j then
		local quick = if Gun.busy == "load" and M.g and M.g.quick then M.g.quick else 1 -- (they're there on the side of it, and not at the bottom of your pocket)
		local fine, err = coroutine.resume(j, dt * Body.deft / quick)
		if not fine then
			abandon()
			error(err)
		elseif coroutine.status(j) == "dead" and job == j then
			job, Gun.busy = nil, ""
		end
	end
	for _, o in { R, L } do
		local t = o.turn
		if t then
			local fine, err = coroutine.resume(t, dt * Body.deft)
			if not fine or coroutine.status(t) == "dead" and o.turn == t then
				o.doing, o.turn = "", nil
			end
			if not fine then
				error(err)
			end
		end
	end
	if held and R.jam > 0 and not Gun.two and Gun.busy == "" and pressed > R.stuckAt and ok then
		clearing(g) -- (you'd started in on it before your hands were free)
	end
	-- down, and nothing left in it: your hands see to that by themselves, unless you've told them to leave it
	if want or held or raised or Gun.busy ~= "" or not ok or Input.wish or Hands.guard > 0 or Hands.wanted("L", "") then
		idle = 0
	else
		idle += dt
	end
	if due and idle > 0.35 and not R.turn and not L.turn then
		due = false
		if Gun.need() == "empty" or Gun.two and (R.jam > 0 or L.jam > 0 or R.live < 1 and wants(R) or L.live < 1 and wants(L)) then
			Gun.see()
		end
	end
	-- and the trigger
	if eager and Gun.busy == "" then
		eager, pending = false, clock
	end
	local p = pending
	if p then
		if Gun.busy == "" and ok and (Gun.two or R.jam == 0) and not R.turn and not L.turn and not follow then
			levelTill = max(levelTill, clock + 0.3)
			if (level > 0.8 or Gun.aimed > 0.85) and (not Gun.two or out > 0.9 or not ready(L) or clock - p > 0.5) then
				pending = nil
				if Gun.two then
					pullBoth()
				else
					pull(R)
				end
			elseif clock - p > 0.7 then
				pending = nil
			end
		elseif clock - p > 0.32 then
			pending = nil
		end
	end
	if follow and clock >= (follow :: number) then
		follow = nil
		if Gun.two and ok and out > 0.9 and tries(L) and not L.turn then
			pull(L)
		end
	end
	R.squeeze, L.squeeze = max(0, R.squeeze - dt), max(0, L.squeeze - dt)
	-- the other one comes up when that hand's nothing else to do, and goes down out of the way when it has
	local seeing = Gun.busy == "load" or Gun.busy == "clear"
	local show_ = Gun.two and not seeing and not Hands.flare and not Hands.wanted("L", "") and Hands.flail <= 0.3 and Body.alive and Body.afloat < 0.3 and not Body.ladder and not Body.climb
	out = clamp(out + (if show_ then dt / 0.22 else -dt / 0.15), 0, 1)
	Hands.both = Gun.two

	-- where that puts it
	level = clamp(level + (if clock < levelTill and ok then dt / 0.075 else -dt / 0.3), 0, 1)
	work += (workTo - work) * Spring.ease(if workTo > work then 13 else 10, dt)
	if workTo == 0 and work < 0.01 then
		work = 0
	end
	workAt = workAt:Lerp(workGoal, Spring.ease(11, dt))
	for _, o in { R, L } do
		o.rec, o.recv = Spring.vec(o.rec, o.recv, Vector3.zero, if two then 3.6 else 4.6, 0.6, dt)
		o.rec = V(clamp(o.rec.X, -0.3, 0.7), clamp(o.rec.Y, -0.3, 0.3), clamp(o.rec.Z, -0.2, 0.5))
	end
	local aim = smooth(Gun.aimed)
	local at = P.carry:Lerp(P.run, smooth(clamp(Hands.running, 0, 1)))
	at = at:Lerp(P.hip, smooth(level))
	if Gun.two then
		at += APART * (1 - 0.6 * smooth(clamp(Hands.running, 0, 1)))
	end
	at = at:Lerp(workAt, clamp(work, 0, 1))
	-- it's never still. It goes with your breath, and your arms, and how cold they are; and holding your breath helps, for a bit
	local sway = 0.0042 + 0.013 * min(1, Body.effort) + 0.012 * Body.arm + 0.012 * max(0, Body.cold - 0.3) + 0.006 * Body.fear + 0.006 * clamp(Body.speed / 6, 0, 1.5)
	sway *= (if Body.held then 0.35 else 1) * (1 - 0.3 * Body.crouch) * (if two then 1 else 1.25) * (if not two and left.lent < 0.5 then 1.4 else 1)
	local sx = sway * (1.5 * Hash.wander(clock * 0.55, 31) + 0.5 * Hash.wander(clock * 1.7, 32))
	local sy = sway * (1.2 * Hash.wander(clock * 0.5, 33) + 0.4 * Hash.wander(clock * 1.9, 34) + 0.9 * sin(Body.breath - 0.4) * (if Body.held then 0 else 1))
	hipSway = V(sx, sy, 0)
	local sights = A(sy, sx, 0) * CF(0, -g.sight, -g.eye)
	at = at:Lerp(sights, aim)
	local butt = if two then 0.55 else 0.1
	leftRest = mirror(at) * UNLIKE * kicked(L, butt)
	at = at * kicked(if M == L then L else R, butt)
	rightRest = at

	left.k, right.k = min(1, left.k + dt * left.rate), min(1, right.k + dt * right.rate)
	left.lent += clamp(left.want - left.lent, -dt * left.fade, dt * left.fade)
	right.lent += clamp(right.want - right.lent, -dt * right.fade, dt * right.fade)
	Hands.hold = {
		rest = at, slack = (1 - 0.86 * aim) * (1 - 0.45 * clamp(work, 0, 1)) * (1 - 0.3 * level * (1 - aim)),
		elbow = (if two then ELBOW else V(0.75, -0.62, 0.25)):Lerp(V(0.3, -1, -0.1), if two then 0 else 0.7 * aim), lean = if two then LEAN * max(aim, level) else 0,
		turn = if two then 0.34 + 0.12 * max(aim, level) else 0.12 * aim,
		finger = finger(g, M),
		left = function(gun: CFrame): (CFrame, string)
			local other = L.g
			if out > 0 and other then
				leftWrist = leftFrame(gun) * Guns.wrist(other, "L")
				return leftWrist, finger(other, L)
			end
			return where(left, gun)
		end,
		right = function(gun: CFrame): (CFrame, string)
			return where(right, gun)
		end,
		leftK = if out > 0 then clamp(out / 0.25, 0, 1) elseif Hands.flare then 0 else smooth(left.lent), rightK = smooth(right.lent),
	}

	-- your head turns slower with it up, and slower again across somebody; and your feet mind what your hands are doing
	local calm = 1 + (g.narrow / 68 - 1) * aim
	if aim > 0.5 and Input.device ~= "keys" and Aim.strength() > 0 then
		local _, off = Herd.lead(Body.cf.Position, Body.cf.LookVector, 0.1, true)
		if off < 0.1 then
			calm *= 1 - .5*Aim.strength()
		end
	end
	local turn, tilt = Aim.follow(Body.cf.Position, Body.cf.LookVector, if Gun.up then aim else 0, clock - upAt, Input.look, dt)
	Body.yaw += turn
	Body.pitch = clamp(Body.pitch + tilt, -1.38, 1.35)
	Input.calm = calm
	Input.pace = if Gun.up then 0.55 elseif Gun.busy == "load" or Gun.busy == "clear" or level > 0.5 then 0.62 else 1
	tally()
end

-- And after them: the thing itself ---------------------------------------------------------------------------------------------

type Trim = { part: BasePart, at: CFrame, on: string } -- on: which piece of it that's fixed to
type Set = { trim: { Trim }, parts: { [string]: BasePart }, all: { BasePart }, there: boolean }
local sets: { [string]: Set } = {}
local props: any
local folder: Instance

local function piece(name: string): BasePart
	local p = props:WaitForChild(name):Clone() :: BasePart
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	return p
end

local SHORT = 0.76 -- (there isn't room for the whole of a bow's arrow on it, not to look at)
local LIMB = V(0.4455, 0.1137, -1.6866)
local BLUNT, SHARP = Color3.fromRGB(177, 126, 72), Color3.new(1, 1, 1)
local function make(key: string, g: Guns.Gun): Set
	local s: Set = { trim = {}, parts = {}, all = {}, there = false }
	local function add(key: string, name: string)
		local p = piece(name)
		s.parts[key] = p
		table.insert(s.all, p)
	end
	for _, x in g.pieces do
		add(x.name, x.name)
		Look.finish(s.parts[x.name],g.name)
		if x.name=="gun12_frame" then
			for _, t in Look.trim(s.parts[x.name], g.name, x.at) do
				table.insert(s.trim, { part = t.part, at = t.at, on = x.name })
			end
		end
	end
	local frame = g.pieces[1]
	local tips: Guns.Piece? = nil -- (what's on the end of a barrel goes with it)
	for _, x in g.pieces do
		tips = if string.sub(x.name, -4) == "_bar" then x else tips
	end
	for _, x in Bolted.on(s.parts[frame.name], g.name, g.kit, true, frame.at) do
		if tips and x.id == "bead" then
			table.insert(s.trim, { part = x.part, at = CF(frame.at - tips.at) * x.at, on = tips.name })
		else
			table.insert(s.trim, { part = x.part, at = x.at, on = frame.name })
		end
	end
	add("held", g.round or g.ammo)
	if g.works == "cross" then
		s.parts.held.Size *= SHORT
		add("on", "arrow")
		s.parts.on.Size *= SHORT
		add("limb1", "crossbow_limb")
		add("limb-1", "crossbow_limb")
		for _, k in { "cord1", "cord-1" } do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = k, V(0.013, 0.013, 1), Color3.fromRGB(150, 146, 138), Enum.Material.Metal
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			s.parts[k] = p
			table.insert(s.all, p)
		end
	end
	if g.works == "wheel" then
		for i = 1, 6 do
			add("live" .. i, "round38")
			add("spent" .. i, "case38")
		end
	end
	sets[key] = s
	return s
end

function Gun.start()
	props = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
	folder = workspace:WaitForChild("World"):WaitForChild("Bodies")
end

local NOWHERE = CF(0, -260, 0)

-- Something quiet on the end of it
local function showSleeve(o: One, seen: boolean)
	local g = o.g
	if not g or not seen or not o.suppressed or g.name ~= "gun38" then
		if o.sleeve then o.sleeve.Parent = nil end
		return
	end
	local part = o.sleeve or Instance.new("Part")
	if not o.sleeve then
		o.sleeve = part
		part.Name, part.Shape = "Sleeve", Enum.PartType.Cylinder
		part.Size, part.Color = V(.46,.139,.139), Color3.fromRGB(58,55,48)
		part.Material = Enum.Material.Metal
		part.Anchored, part.CanTouch, part.CanQuery, part.CanCollide = true, false, false, false
	end
	part.CFrame = o.frame * CF(g.muzzle) * CF(0,0,-.18) * A(0,math.pi/2,0)
	part.Parent = folder
end

-- Every part of it where it goes
local function lay(o: One, g: Guns.Gun, s: Set, away: boolean)
	for _, p in s.all do
		p.LocalTransparencyModifier = if away then 1 else 0
	end
	local gun = o.frame
	for _, x in g.pieces do
		local at = CF(x.at)
		if x.name == "gun38_cyl" then
			at = crane(o) * CF(AXLE) * A(0, 0, o.spin * math.pi / 3) * CF(-AXLE) * at
		elseif x.name == "gun38_arm" then
			at = crane(o) * at
		elseif x.name == "gun38_ham" then
			at = CF(0, 0.1613, -0.0862) * A(0.75 * (if o.squeeze > 0.12 then 0 else o.ham), 0, 0) * CF(0, -0.1613, 0.0862) * at
		elseif x.name == "gun12_pump" then
			at = CF(0, 0, 0.348 * o.slide) * at
		elseif x.name == "gun12_bolt" then
			at = CF(0, 0, 0.26 * o.slide) * at
		elseif x.name == "rifle_bolt" then
			at = CF(0, 0.231, 0.33 * o.slide) * A(0, 0, 1.3 * o.lift) * CF(0, -0.231, 0) * at
		elseif x.name == "rifle_cock" then
			at = CF(0, 0, 0.33 * o.slide) * at
		elseif x.name == "pipe38_bar" or x.name == "flaregun_bar" then
			at = tipped(o, g) * at
		elseif x.name == "lever_loop" then
			at = swung(o, g) * at
		elseif x.name == "lever_bolt" then
			at = CF(0, 0, 0.17 * o.slide) * at
		elseif x.name == "lever_ham" then
			at = CF(0, 0.1833, -0.1393) * A(if o.slide > 0.35 or o.live > 0 and o.squeeze <= 0.12 and o.jam == 0 then 0.55 else 0, 0, 0) * CF(0, -0.1833, 0.1393) * at
		elseif x.name == "nailgun_tip" then
			at = CF(0, 0, 0.075 * o.slide) * at
		end
		s.parts[x.name].CFrame = gun * at
	end
	for _,x in s.trim do
		x.part.CFrame=s.parts[x.on].CFrame*x.at
		x.part.LocalTransparencyModifier=if away then 1 else 0
	end
	if g.works == "wheel" then
		for i = 1, 6 do
			local on = if o.open > 0.05 then o.wheel[i] else ""
			local at = gun * chamber(o, i - 1)
			s.parts["live" .. i].CFrame = if on == "live" then at else NOWHERE
			s.parts["spent" .. i].CFrame = if on == "spent" then at * CF(0, 0, 0.0187) else NOWHERE
		end
	end
	if g.works == "cross" then
		local mid = SPRUNG:Lerp(HOOK, drawn(o))
		local flip = CF(0, LIMB.Y, 0) * A(0, 0, math.pi) * CF(0, -LIMB.Y, 0)
		for _, k in { 1, -1 } do
			local turn = limb(o, k)
			s.parts["limb" .. k].CFrame = gun * turn * (if k == 1 then CFrame.identity else flip) * CF(LIMB)
			local a, b = turn * V(ARM.X * k, ARM.Y, ARM.Z), mid
			local cord = s.parts["cord" .. k]
			cord.Size = V(0.013, 0.013, (b - a).Magnitude)
			cord.CFrame = gun * CFrame.lookAt((a + b) / 2, b)
		end
		s.parts.on.CFrame = if o.live > 0 then gun * CF(0, HOOK.Y + 0.018, HOOK.Z - 1.21 * SHORT) else NOWHERE
		local blunt = select(4, Guns.read(o.load)) > 0
		s.parts.on.Color = if blunt then BLUNT else SHARP
		s.parts.held.Color = if bag and Quiver.pick(bag.counts) == "blunts" then BLUNT else SHARP
	end
	local f = FEED[g.pattern or g.name]
	s.parts.held.CFrame = if inFingers and o == M then Hands.bone("Hand" .. f.side) * f.hand:Inverse() else NOWHERE
end

function Gun.show()
	local g = Hands.item.gun
	local away = not Hands.visible or Hands.benched or Body.afloat > 0.5 or Body.ladder ~= nil or (Body.climb ~= nil and Body.climb.ladder ~= nil)
	local using: { [string]: boolean } = {}
	for _, o in { R, L } do
		-- (the one in your right hand's whatever your right hand has, until it's been told otherwise)
		local which = if o == R then g else if g and Gun.two then L.g else nil
		local there = which ~= nil and (o == M or (if o == R then true else out > 0))
		if o == R and M == L then
			there = false -- under your arm
		end
		if which and there then
			if o == M then
				o.frame = mine()
			elseif o == R then
				o.frame = Hands.frame
			else
				local short = Hands.wrist("L").Position - leftWrist.Position -- (as far as your arm would go, and no further)
				o.frame = leftFrame(Hands.frame) + (if short.Magnitude < 0.5 and not Hands.wanted("L", "") then short else Vector3.zero)
			end
			local key = (if o == R then "right " else "left ") .. which.name .. (which.kit or "")
			using[key] = true
			local s = sets[key] or make(key, which)
			if not s.there then
				s.there = true
				for _, p in s.all do
					p.Parent = folder
				end
			end
			lay(o, which, s, away)
		end
		showSleeve(o, there and not away and o.g == which)
	end
	for key, s in sets do
		if s.there and not using[key] then
			s.there = false
			for _, p in s.all do
				p.Parent = nil
			end
		end
	end
	if not g then
		return
	end
	-- and the world narrows to what's at the other end of it
	local aim = smooth(Gun.aimed)
	Body.aiming = Gun.aimed > 0.5
	if aim > Body.narrow then
		Body.narrow, Body.narrowed = aim, g.narrow
	end
end

-- For anybody looking in from outside (the tests do)
function Gun.how(left_: boolean?): { [string]: any }
	local o = if left_ then L else R
	return { open = o.open, spin = o.spin, ham = o.ham, slide = o.slide, lift = o.lift, work = work, level = level, rec = o.rec, load = o.load, rev = o.rev, wear = o.wear, seed = o.seed, pending = pending ~= nil, fingers = inFingers, wheel = table.concat(o.wheel, ","), left = left.lent, right = right.lent, sway = hipSway, motion = Settings.motion, up = abs(o.rec.X), out = out, frame = o.frame, seeing = if M == L then "left" else "right" }
end

return Gun
