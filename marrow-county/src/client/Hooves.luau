--!strict
--!optimize 2
-- Anything on hooves, from where you are. The server says where it is and what it's about, and Beast works out every step it
-- takes; how each of them holds itself is its own business (Wendigo). What's in here is what goes between: how much room
-- there is over it, what its feet are coming down on, and what that sounds like, and feels like if you're near enough.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Beast = require(Shared:WaitForChild("Beast"))
local Bellwether = require(Shared:WaitForChild("Bellwether"))
local Dog = require(Shared:WaitForChild("Dog"))
local Goat = require(Shared:WaitForChild("Goat"))
local Land = require(Shared:WaitForChild("Land"))
local Heap = require(Shared:WaitForChild("Heap"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Wendigo = require(Shared:WaitForChild("Wendigo"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hides = require(script.Parent.Hides)
local Haptics = require(script.Parent.Haptics)
local Tide = require(script.Parent.Tide)
local Toll = require(script.Parent.Toll)

-- as much of one of Herd's as there's any call for here
type One = {
	id: number, kind: string, pos: Vector3, vel: Vector3, yaw: number, mood: string, state: number, since: number, jaw: number, limp: number, dist: number, level: number,
	companion: boolean?, deck: CFrame?, beat: number, down: boolean, dead: boolean, seen: boolean, seed: number, w: any, mesh: MeshPart,
}
export type Kind = {
	plan: Beast.Plan, mode: (h: Hoof) -> string,
	need: number, -- how close to it you can stand
	bulk: { { any } }, -- and to the rest of it, wherever that's got to: which bone, where on that, how near
	shapes: { { any } }, marks: { string }, -- how thick it is, and where, the way Herd has it; and what's worth swinging at
	hard: { [string]: boolean }, bleeds: string, -- which bits of it are stone; and who else bleeds like the rest
	tread: string, hand: string?, fall: string, -- what it sounds like
	weight: number, far: number, -- how much of that comes up through the ground, and how far off you'd hear it
	stoops: boolean, -- it has to mind its head
	tame: boolean, -- it isn't after anybody. What's wrong with one of these isn't its legs; it's how far gone to stone it is
	canine: boolean?, -- dog: uses Coat_<coat> textures and skips goat bells/stone effects
}
export type Hoof = {
	one: One, body: Beast.Body, kind: Kind, clock: number,
	rising: string?, rose: number, -- it's getting up, and how: "rise", or "born" if it never was up before
	died: number?, thud: number?, thumped: number, -- when it did; when it'll hit the ground; when it last did that
	room: number, tight: number, open: number, feel: number, -- how much there is over it and either side, for how long there's been nothing, and when it next looks
	dug: number, gone: number, -- how much of the ground's come up with it; and how far it's come since you last heard it put a foot down, if it's too far off to be seen doing it
	-- a hole in a wall it's at (what it's about there; where the bottom of it is, which way's out, how high it goes; when that
	-- was, and how long before its hand's through), and whoever it's got hold of
	wall: { what: string, sill: Vector3, out: Vector3, high: number, t: number, secs: number }?, holds: Player?, tapped: number,
	deck: CFrame?, -- where what it's standing on was, a moment ago (a dog in a boat)
	grab: { what: string, foe: any, t: number, secs: number, side: number }?, -- a dog, and what it's got its teeth in (Lunge)
	bitten: boolean, rung: number, chew: number, was: string, -- it's got its other coat on; when its bell last went, and when it last had a mouthful; and what it was about, a moment ago
}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local BORN = 3.6 -- how long it is coming up out of the ground
local clamp, min, sin, cos = math.clamp, math.min, math.sin, math.cos
local random = math.random
local noticed: { [string]: number } = {} -- what you've just seen one do, and when
local me = Players.LocalPlayer

local function heading(yaw: number): Vector3
	return Vector3.new(sin(yaw), 0, cos(yaw))
end

local function ground(from: Vector3, down: number): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, -UP * down, Body.params)
	if hit and hit.Instance.Name == "FallenBell" then
		-- (that's his own, and it's him that's under it)
		return Vector3.new(from.X, Land.height(from.X, from.Z), from.Z), UP
	elseif hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- or whatever it's standing on that isn't the ground: the bottom of a boat
local function footing(o: One): Beast.Ground
	return function(from: Vector3, down: number): (Vector3?, Vector3?)
		local d = o.deck
		if d then
			local n = d.YVector
			return Vector3.new(from.X, d.Y - ((from - d.Position) * Vector3.new(1, 0, 1)):Dot(n) / n.Y, from.Z), n
		end
		return ground(from, down)
	end
end

local Hooves = {}

local KINDS: { [string]: Kind } = {
	wendigo = {
		plan = Wendigo.plan, need = 2.7, stoops = true, tame = false,
		bulk = { { "Head", Vector3.new(0, -0.7, -0.8), 2.3 }, { "Chest", Vector3.new(0, 1.6, -0.4), 2.5 }, { "Spine", Vector3.new(0, 0.6, 0), 2.2 } },
		shapes = {
			{ "head", "Head", Vector3.new(0, -0.55, -1.1), 0.72, 0.2 }, { "chest", "Spine", "Neck", 1, 0 }, { "belly", "Pelvis", "Spine", 0.8, 0 },
			{ "armL", "UpArmL", "LoArmL", 0.32, -0.12 }, { "armL", "LoArmL", "HandL", 0.28, -0.12 }, { "armR", "UpArmR", "LoArmR", 0.32, -0.12 }, { "armR", "LoArmR", "HandR", 0.28, -0.12 },
			{ "legL", "ThighL", "CalfL", 0.5, 0.08 }, { "legL", "CalfL", "FootL", 0.38, 0.08 }, { "legL", "FootL", "HoofL", 0.34, 0.08 },
			{ "legR", "ThighR", "CalfR", 0.5, 0.08 }, { "legR", "CalfR", "FootR", 0.38, 0.08 }, { "legR", "FootR", "HoofR", 0.34, 0.08 },
		},
		marks = { "CalfL", "CalfR", "FootL", "FootR", "Chest", "Head", "Pelvis" },
		-- what's grown through it is all up the front of it. There's nothing on its legs but skin
		hard = { chest = true, belly = true, armL = true, armR = true }, bleeds = "stander",
		tread = "WendigoHoof", hand = "WendigoClaw", fall = "WendigoFall", weight = 1, far = 620,
		mode = function(h: Hoof): string
			local mood = h.one.mood
			if mood == "creep" then
				return if h.one.state == 15 and h.wall then "wait" else "stalk"
			elseif mood == "loom" or mood == "clutch" then
				return if h.one.state ~= 15 then (if mood == "clutch" then "haul" else "stalk") elseif not h.wall then "stalk" elseif mood == "loom" then "peer" else "reach"
			end
			return if mood == "attack" then "strike" elseif mood == "bash" or mood == "rear" then mood elseif mood == "stalk" or mood == "creep" then "stalk" elseif mood == "curious" or mood == "froze" then "listen" else "still"
		end,
	},
	bellwether = {
		plan = Bellwether.plan, need = 3, stoops = false, tame = false,
		bulk = { { "HandL", Vector3.zero, 1.5 }, { "HandR", Vector3.zero, 1.5 }, { "Spine", Vector3.new(0, 0.6, 0), 2.9 }, { "CalfL", Vector3.zero, 1.6 }, { "CalfR", Vector3.zero, 1.6 } },
		-- (the bell's most of it, and that's as thick as it's high. His head's hung down in the middle of that)
		shapes = {
			{ "head", "Head", Vector3.new(0, 0.5, 0), 0.42, 0 }, { "chest", "Spine", Vector3.new(0, 1.9, 0.9), 2, 0.1 },
			{ "armL", "UpArmL", "LoArmL", 0.75, 0 }, { "armL", "LoArmL", "HandL", 0.6, 0 }, { "armR", "UpArmR", "LoArmR", 0.75, 0 }, { "armR", "LoArmR", "HandR", 0.6, 0 },
			{ "legL", "ThighL", "CalfL", 0.75, 0 }, { "legL", "CalfL", "FootL", 0.65, 0 }, { "legL", "FootL", "HoofL", 0.55, 0 },
			{ "legR", "ThighR", "CalfR", 0.75, 0 }, { "legR", "CalfR", "FootR", 0.65, 0 }, { "legR", "FootR", "HoofR", 0.55, 0 },
		},
		marks = { "Spine", "Head", "Chest" },
		hard = { armL = true, armR = true, legL = true, legR = true }, bleeds = "resident",
		tread = "StoneFoot", hand = "StoneFoot", fall = "TollSlam", weight = 0.55, far = 190,
		mode = function(h: Hoof): string
			return Toll.mode(h.one.id) or "still"
		end,
	},
	goat = {
		plan = Goat.plan, need = 1.3, stoops = false, tame = true,
		bulk = { { "Chest", Vector3.zero, 1.35 }, { "Pelvis", Vector3.zero, 1.3 }, { "Head", Vector3.new(0, 0.1, -0.2), 1 } },
		shapes = {
			{ "head", "Head", Vector3.new(0, 0.1, -0.5), 0.3, 0.16 }, { "head", "Neck", "Head", 0.26, 0 }, { "chest", "Spine", "Neck", 0.5, 0 }, { "belly", "Pelvis", "Spine", 0.5, 0 },
			{ "armL", "UpArmL", "LoArmL", 0.2, 0 }, { "armL", "LoArmL", "HandL", 0.15, 0 }, { "armR", "UpArmR", "LoArmR", 0.2, 0 }, { "armR", "LoArmR", "HandR", 0.15, 0 },
			{ "legL", "ThighL", "CalfL", 0.25, 0 }, { "legL", "CalfL", "FootL", 0.16, 0 }, { "legR", "ThighR", "CalfR", 0.25, 0 }, { "legR", "CalfR", "FootR", 0.16, 0 },
		},
		marks = { "Chest", "Pelvis", "Head" },
		hard = {}, bleeds = "fresh",
		tread = "GoatHoof", fall = "BodyFall", weight = 0.06, far = 85,
		mode = function(h: Hoof): string
			local mood = h.one.mood
			return if mood == "work" then "graze" elseif mood == "curious" then "alert" elseif mood == "rear" or mood == "clutch" or mood == "loom" then mood elseif mood == "attack" then "strike" elseif mood == "hunt" then "flee" else "still"
		end,
	},
	dog = {
		plan = Dog.plan, need = 1.2, stoops = false, tame = true, canine = true,
		bulk = { { "Chest", Vector3.zero, 1.2 }, { "Pelvis", Vector3.zero, 1.1 }, { "Head", Vector3.new(0, 0.1, -0.2), 0.9 } },
		shapes = {
			{ "head", "Head", Vector3.new(0, 0.1, -0.45), 0.32, 0.15 }, { "head", "Neck", "Head", 0.28, 0 }, { "chest", "Spine", "Neck", 0.52, 0 }, { "belly", "Pelvis", "Spine", 0.48, 0 },
			{ "armL", "UpArmL", "LoArmL", 0.2, 0 }, { "armL", "LoArmL", "HandL", 0.15, 0 }, { "armR", "UpArmR", "LoArmR", 0.2, 0 }, { "armR", "LoArmR", "HandR", 0.15, 0 },
			{ "legL", "ThighL", "CalfL", 0.24, 0 }, { "legL", "CalfL", "FootL", 0.16, 0 }, { "legR", "ThighR", "CalfR", 0.24, 0 }, { "legR", "CalfR", "FootR", 0.16, 0 },
		},
		marks = { "Chest", "Pelvis", "Head" },
		hard = {}, bleeds = "fresh",
		tread = "DogPaw", fall = "BodyFall", weight = 0.03, far = 55,
		mode = function(h: Hoof): string
			local mood = h.one.mood
			local grab = h.grab
			if grab then return if grab.what == "leap" then "lunge" elseif grab.what == "drag" then "haul" else "hang" end
			if mood == Dog.SLEEP and h.one.companion then return "sleep" end
			if mood == Dog.SIT then return "sit" end
			if mood == "root" or mood == "creep" then return "scent" end
			if mood == "curious" then return "listen" end
			if mood == "hunt" then return "pursue" end
			return if mood == "work" then "lick" elseif mood == "rear" then "bark" elseif mood == "clutch" then "happy" elseif mood == "loom" then "warn" elseif mood == "attack" then "strike" elseif mood == "cower" then "flee" elseif mood == "stalk" then "heel" else "still"
		end,
	},
}
Hooves.kinds = KINDS

local flock: { [Hoof]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- every one there is that isn't after anybody
local fetched: { [string]: boolean } = {} -- the sheets that have been sent for

-- What one of them's made from, if it's one of these at all
function Hooves.from(kind: string, look: string): Instance?
	local beasts = if KINDS[kind] then ReplicatedStorage:FindFirstChild("Beasts") else nil
	if not beasts then
		return nil
	end
	if kind == "dog" then
		local breed = Dog.parseLook(look)
		return beasts:FindFirstChild("dog_" .. breed) or beasts:FindFirstChild(look)
	end
	return beasts:FindFirstChild(look)
end

-- What the rest of the game thinks it's looking at. It knows bodies by a Walker, and this isn't one, but it's got a head, a
-- chest and two feet in all the same places
function Hooves.stand(rig: Rig.Rig, pos: Vector3): any
	return {
		rig = rig, x = pos * FLAT, v = Vector3.zero, yaw = 0, steps = {}, taps = {}, pose = {}, feet = { { at = pos }, { at = pos } }, weak = { 0, 0 },
		t = { mass = 1 }, pts = nil, old = nil, floor = {}, rise = 0, supine = false, asleep = false, plunging = false, splash = nil, sea = 0,
	}
end

-- state: how it was when you first heard of it
function Hooves.new(o: One, state: string): Hoof
	local kind = KINDS[o.kind]
	local face = heading(o.yaw)
	local h: Hoof = {
		one = o, body = Beast.new(o.w.rig, kind.plan, o.seed % 9973, o.pos, face, footing(o)), kind = kind, clock = 0, rising = if state == "rise" and not kind.tame then "born" else nil, rose = 0,
		died = nil, thud = nil, thumped = -9, room = 99, tight = 0, open = 0, feel = 0, dug = 0, gone = 0, bitten = false, rung = -9, chew = 0, was = "still",
		wall = nil, holds = nil, tapped = 0,
	}
	if kind.canine then
		local coat = (o :: any).look
		if type(coat) == "string" then
			local _, c = Dog.parseLook(coat)
			local sheet = o.mesh:GetAttribute("Coat_" .. c)
			if type(sheet) == "string" then
				o.mesh.TextureID = sheet
				Hides.put(o.mesh)
			end
		end
	elseif kind.tame then
		flock[h] = true
		local sheet = o.mesh:GetAttribute("Bitten")
		if type(sheet) == "string" and not fetched[sheet] then
			-- there'll be no time to go and get it when it's wanted
			fetched[sheet] = true
			task.spawn(function()
				pcall(function()
					ContentProvider:PreloadAsync({ sheet } :: { any })
				end)
			end)
		end
	end
	local mode = if state == "dead" then "dead" elseif state == "down" then "down" elseif h.rising then "born" else "still"
	Beast.step(h.body, 1 / 60, { pos = o.pos, vel = Vector3.zero, face = face, mode = if state == "dead" then "still" else mode, jaw = 0, near = 1 })
	if state == "dead" then
		h.died = -99
		Beast.lie(h.body)
	elseif h.rising then
		Ear.play("WendigoBorn", o.pos + UP, { vol = 1 })
		-- and out of the way with what it's coming up through
		for g in flock do
			local heap = g.body.heap
			if heap and (g.one.pos - o.pos).Magnitude < 7 then
				local at = o.pos + UP * 0.8
				Heap.burst(heap, o.pos, 17)
				Fx.blood(at, UP, 1.6, "fresh")
				Fx.blood(at, -face, 1.2, "fresh")
				Fx.bits(at, UP * 1.3, 14, 19, 0.9, Vector3.new(0.2, 0.09, 0.17), Fx.CHALK, Enum.Material.Slate)
				Ear.play("SetCrack", at, { vol = 1, pitch = 0.75 })
				Ear.play("HitFleshHard", at, { vol = 0.9, pitch = 0.8 })
			end
		end
	end
	Hooves.told(h)
	return h
end

-- the rest of the game knows bodies by these
function Hooves.told(h: Hoof)
	local w, b = h.one.w, h.body
	local world, ix = w.rig.world, w.rig.index
	w.pose.Pelvis, w.pose.Chest, w.pose.Head = world[ix.Pelvis], world[ix.Chest], world[ix.Head]
	w.x, w.v = b.at * FLAT, b.v
	w.feet[1].at, w.feet[2].at = b.at, b.at
end

-- Is there nobody holding it up?
function Hooves.flat(h: Hoof): boolean
	return h.body.heap ~= nil
end

-- Where it is, you can't be. How far you'd have to go to be out of it, and which way. There's not much of it at your
-- height till it's down on its hands; and then there's nothing else
function Hooves.crowd(h: Hoof, feet: Vector3): Vector3
	local k, b = h.kind, h.body
	local out = Vector3.zero
	local function off(at: Vector3, need: number)
		local d = (feet - at) * FLAT
		local m = d.Magnitude
		if m < need and m > 0.01 and need - m > out.Magnitude then
			out = d / m * (need - m)
		end
	end
	if not h.one.down then
		off(h.one.pos, k.need)
	end
	if not b.heap then
		local world, ix = b.rig.world, b.rig.index
		for _, s in k.bulk do
			local at = (world[ix[s[1]]] :: CFrame) * s[2]
			if at.Y - feet.Y < 6.6 and at.Y > feet.Y - 1 then
				off(at, s[3])
			end
		end
	end
	return out
end

-- What there is of it to hit, just now. An arm that's only hanging there is no shield: it swings out of the way of whatever's
-- coming. It has to be standing on it
local loose: { [string]: { { any } } } = {}
for name, k in KINDS do
	local list = {}
	for _, s in k.shapes do
		if not k.plan.hands or (s[1] ~= "armL" and s[1] ~= "armR") then
			table.insert(list, s)
		end
	end
	loose[name] = list
end
function Hooves.shapes(h: Hoof): { { any } }
	return if h.one.down or h.body.four < 0.5 then loose[h.one.kind] else h.kind.shapes
end

-- Who it bleeds like, there
function Hooves.bleeds(h: Hoof, hard: boolean): string
	return if hard then "crusted" else h.kind.bleeds
end

-- What happens to it ------------------------------------------------------------------------------------------------------------

-- Hit, there. push: as hard as whatever it was pushes, studs a second; how: how good a swing it was, 0 to 1
function Hooves.hurt(h: Hoof, where: string, push: Vector3, how: number)
	Beast.hurt(h.body, where, push, how * clamp(push.Magnitude / 20, 0.5, 1.5))
end

-- Off its feet. If that's the last of it, it goes over; if it isn't, it's still got its hands
function Hooves.fall(h: Hoof, push: Vector3)
	local b = h.body
	local flat = push * FLAT
	b.way = if flat.Magnitude > 0.5 then flat.Unit else b.way
	h.rising = nil
	if not b.heap then
		h.thud = 0.36
	end
end

-- It's at a window, or a door. "peer": only looking. "reach": there's an arm coming through it. "snatch": and it's got somebody
function Hooves.wall(h: Hoof, what: string, sill: Vector3, out: Vector3, high: number, a: any)
	h.wall = { what = what, sill = sill, out = out, high = high, t = h.clock, secs = if type(a) == "number" then a else 0 } -- (wait: secs is how wide it is, and which side of it it's on)
	h.holds = if what == "snatch" then a else nil
	h.tapped = h.clock + 0.9
end

-- Where it is, and once it's off with somebody, where its hand is
function Hooves.grip(h: Hoof): (Vector3?, Vector3?)
	local o = h.one
	if not h.holds or o.dead or o.down then
		return nil, nil
	end
	local world, ix = h.body.rig.world, h.body.rig.index
	local off = h.kind.mode(h) == "haul"
	return o.pos, if off then ((world[if (h.body.mark.arm or 1) < 0 then ix.HandL else ix.HandR] :: CFrame) * CFrame.new(0, 0.5, 0)).Position else nil
end

-- A dog's off the ground at something, or it's got hold of it, or it's let go
function Hooves.grab(h: Hoof, what: string, secs: number, side: number, foe: any)
	h.grab = if what == "off" then nil else { what = what, foe = foe, t = h.clock, secs = secs, side = side }
	if what == "leap" and not h.body.heap then
		Beast.hop(h.body, 1.15, secs + 0.05)
	end
end

-- Between a dog's teeth
function Hooves.jaw(h: Hoof): CFrame
	return (h.body.rig.world[h.body.rig.index.Head] :: CFrame) * CFrame.new(0, -0.08, -0.78)
end

-- the arm of it that's got you, and which way that runs
function Hooves.arm(h: Hoof): (Vector3, Vector3)
	local world, ix = h.body.rig.world, h.body.rig.index
	local side = if (h.body.mark.arm or 1) < 0 then "L" else "R"
	local a, b = (world[ix["LoArm" .. side]] :: CFrame).Position, (world[ix["Hand" .. side]] :: CFrame).Position
	local d = b - a
	return b - (if d.Magnitude > 0.1 then d.Unit * 0.5 else Vector3.zero), if d.Magnitude > 0.1 then d.Unit else UP
end

-- Whoever that is, and about where the middle of them is
local function held(h: Hoof): Vector3?
	local who = h.holds
	if not who then
		return nil
	elseif who == me then
		-- (by whatever's nearest to it, and that isn't your face: as you go over, that's your legs)
		local tow = Body.tow
		return if tow then Body.feet + tow.out * (2.1 * Body.low) + UP * (1.1 - 0.6 * Body.low) else Body.feet + UP * 1.1
	end
	local root = if who.Character then who.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	return if root then root.Position - UP * 1.6 else nil
end

-- There's nothing under it at all
function Hooves.tumble(h: Hoof, vel: Vector3)
	h.rising, h.thud = nil, nil
	if not h.body.heap then
		h.body.v = vel * FLAT
		Beast.drop(h.body, vel * 0.3, 0.3)
	end
end

-- It isn't hurt. Something frightened it, and every bit of it's gone stiff at once
function Hooves.faint(h: Hoof)
	local b = h.body
	h.rising = nil
	if not b.heap then
		local side = heading(h.one.yaw):Cross(UP) * (if h.one.seed % 2 == 0 then 1 else -1)
		Beast.drop(b, side * 5, 9)
		h.thud = 0.42
	end
end

-- And up again. Not if there's nothing left to get up on
function Hooves.up(h: Hoof)
	if h.kind.tame then
		h.rising, h.thud = nil, nil
		h.body.at = h.one.pos
		Beast.rise(h.body, 1.1)
		return
	end
	h.rising, h.rose, h.thud = if h.one.limp > 0.98 then nil else "rise", 0, nil
	if h.body.heap then
		h.body.at = h.one.pos
		Beast.rise(h.body, 1.5)
	end
end

-- One of its legs isn't what it was. how: 0 to 1, and at 1 there's no standing on it. now: it's only just happened
function Hooves.leg(h: Hoof, where: string, how: number, now: boolean)
	local o, b = h.one, h.body
	local k = if where == "legL" then 1 else 2
	local l = b.legs[k]
	l.bad = how
	if not now or o.level == 4 then
		return
	end
	local world = b.rig.world
	local at = (world[l.mid].Position + world[l.low].Position) / 2
	if how >= 1 then
		Beast.buckle(b, l.s, 1.1)
		Ear.play("LegCrack", at, { vol = 1 })
		Ear.play("SetCrack", at, { vol = 0.8, pitch = 0.8 })
		Fx.impact(at, -b.way, Surfaces.all.set, 1.2)
		Fx.dust(at, -b.way, Fx.CHALK, 1.3, 1.6)
		Fx.bits(at, UP * 0.5 - b.way, 12, 15, 0.8, Vector3.new(0.22, 0.09, 0.2), Fx.CHALK, Enum.Material.Slate)
		Fx.blood(at, b.way, 1.2, h.kind.bleeds)
		if o.dist < 30 then
			local n = 1 - o.dist / 30
			Body.jolt(-0.5 * n, (random() - 0.5) * 0.8 * n, (random() - 0.5) * 0.8 * n)
			Haptics.play("hurt", 0.4 + 0.5 * n)
		end
	else
		Ear.play("LegCrack", at, { vol = 0.35 + 0.35 * how, pitch = 1.25 - 0.2 * how })
	end
end

-- Every frame -------------------------------------------------------------------------------------------------------------------

-- What's over it, and what's either side: where it is, where it's just been, and where it's about to be
local function feel(h: Hoof)
	local o, b = h.one, h.body
	local at = b.at
	local way = if b.speed > 1.5 and b.v.Magnitude > 0.5 then b.v.Unit else heading(o.yaw)
	local side = Vector3.new(-way.Z, 0, way.X)
	local room, tight = 99, 0
	for i, d in { 0, 3.2 + 0.36 * b.speed, -3.4 } do
		local up = workspace:Raycast(at + way * d + UP * 4, UP * 11, Body.params)
		if up then
			room = min(room, up.Position.Y - at.Y)
		end
		local by = at + way * (if i == 2 then 2.4 else d * 0.7) + UP * 2.2
		if tight == 0 and workspace:Raycast(by, side * 2.5, Body.params) and workspace:Raycast(by, side * -2.5, Body.params) then
			tight = 1
		end
	end
	h.tight = tight
	if room < h.room or room < 13 then
		h.room, h.open = room, 0
	else
		-- (one gap in a roof isn't the sky)
		h.open += 1
		if h.open > 3 then
			h.room = room
		end
	end
end

-- Whoever that's meant for
local function prey(o: One): Vector3?
	local at = o.pos + heading(o.yaw) * 4
	local best: Vector3?, far = nil, 9
	if Body.alive then
		local d = ((Body.feet - at) * FLAT).Magnitude
		if d < far then
			best, far = Body.feet + UP * 3.6, d
		end
	end
	for _, p in Players:GetPlayers() do
		local root = if p ~= me and p.Character then p.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			local d = ((root.Position - at) * FLAT).Magnitude
			if d < far then
				best, far = root.Position + UP * 0.5, d
			end
		end
	end
	return best
end

local SHAKES = 130 -- how far off the ground's still shaking when one of its feet comes down
local KICKS: { [string]: boolean } = { dirt = true, leaves = true, gravel = true, mud = true, sand = true, moss = true }

-- All of it, coming down
local function crash(h: Hoof, at: Vector3, hard: number)
	local o, k = h.one, h.kind
	if h.clock - h.thumped < 0.16 then
		return
	end
	local first = h.clock - h.thumped > 3
	h.thumped = h.clock
	Ear.play(if first then k.fall else "BodyFall", at, { vol = (if first then 1 else 0.7) * (0.4 + 0.6 * hard), pitch = if first then nil else 0.85 })
	if o.dist < 70 then
		local hit = workspace:Raycast(at + UP * 1.5, -UP * 4, Body.params)
		local s = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
		Fx.dust((if hit then hit.Position else at) + UP * 0.1, UP, s.dust, (if first then 1.6 else 0.7) * hard * (0.4 + 0.6 * k.weight), 0.8 * hard)
	end
	if k.weight > 0.5 and o.dist < 60 and first then
		local n = (1 - o.dist / 60) * hard
		Body.jolt(1.1 * n, (random() - 0.5) * 0.6 * n, (random() - 0.5) * 1.2 * n)
		Haptics.play("land", 0.3 + 0.7 * n)
	end
end

local function patter(h: Hoof)
	local o, k, b = h.one, h.kind, h.body
	for _, t in b.taps do
		if t.thud then
			crash(h, t.at, t.hard)
			continue
		elseif o.dist > k.far then
			continue
		end
		local hit = workspace:Raycast(t.at + UP * 0.6, -UP * 1.6, Body.params)
		local s = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
		local wet = Tide.over(t.at)
		if wet > 0.12 then
			s = Surfaces.all.water
			if o.dist < 80 then
				Tide.splash(t.at + UP * wet, 0.08 + 0.4 * t.hard * k.weight)
			end
			Ear.play("Splash", t.at, { vol = 0.15 + 0.5 * t.hard * k.weight, pitch = 1.1 })
		end
		local wood = s.name == "wood" or s.name == "pier"
		if o.mood == "creep" then
			-- not a sound. Unless there's boards under it, and there's nothing it can do about those
			if wood and random() < 0.25 then
				Ear.play("FloorCreak", t.at, { vol = 0.4, pitch = 0.82 })
			end
			continue
		end
		local on = if wood then "Wood" elseif s.soft > 0.35 then "Soft" else "Hard"
		if t.hind or not k.hand then
			-- (it can't put one down quietly, not that size. The most it can do is not put many down)
			Ear.play(k.tread .. on, t.at, { vol = if k.weight > 0.5 then 0.62 + 0.48 * t.hard else 0.45 + 0.65 * t.hard, hush = o.dist > 240 })
		else
			Ear.play(k.hand .. (if on == "Soft" then on else "Hard"), t.at, { vol = 0.5 + 0.5 * t.hard, plain = true })
		end
		if k.tame and not k.canine and b.speed > 1.2 and h.clock - h.rung > (if b.speed > 9 then 0.17 else 0.46) then
			h.rung = h.clock
			Ear.play("GoatBell", o.mesh, { vol = 0.3 + 0.6 * clamp(b.speed / 16, 0, 1), pitch = 0.92 + 0.16 * (o.seed % 11) / 11 })
		end
		if wood and random() < 0.12 + 0.3 * k.weight then
			Ear.play("FloorCreak", t.at, { vol = 0.4 + 0.5 * k.weight, pitch = 1 - 0.15 * k.weight })
		end
		local much = t.hard * k.weight * (if t.hind then 1 else 0.55)
		if o.dist < SHAKES and much > 0.2 then
			local n = (1 - o.dist / SHAKES) ^ 1.6 * much
			Body.jolt((random() - 0.5) * 1.8 * n, 0, (random() - 0.5) * 1.4 * n)
			Body.dip(1.2 * n)
			Haptics.play("stomp", 0.08 + 0.92 * n)
		end
		if o.dist < 70 and b.speed > 3 and KICKS[s.name] then
			Fx.dust(t.at, UP, s.dust, 0.1 + 0.35 * much, 0.2 + 0.7 * much)
			if b.speed > 12 and t.hind and k.weight > 0.5 and o.dist < 45 then
				-- it's not particular what it leaves behind it
				Fx.bits(t.at + UP * 0.1, UP * 0.7 - b.v.Unit, 3, 13, 0.35, Vector3.new(0.2, 0.12, 0.2), s.dust, Enum.Material.Ground)
			end
		end
		-- palms on the wall: you feel it before you hear it
		if Body.leaning > 0.5 and o.dist < 60 and k.weight > 0.3 then
			local a, c = Acoustics.houseAt(o.pos + UP * 2), Acoustics.houseAt(Body.feet + UP * 2)
			if a and (a == c or not c) then
				Haptics.play("tap", clamp((1 - o.dist / 60) * (0.5 + t.hard) * 1.6 * k.weight, 0.25, 1), 0.06)
			end
		end
	end
end

-- Further off than there's any call to draw it. That's no further than you'd hear it
function Hooves.far(h: Hoof, dt: number)
	local o, k = h.one, h.kind
	local v = o.vel.Magnitude
	if k.weight < 0.5 or o.dead or o.down or v < 1 or o.dist > k.far or o.mood == "creep" then
		return
	end
	local run = v > 10
	h.gone += v * dt
	if h.gone > (if run then 8.8 else 4.2) then
		-- (two at a time, if it's running)
		h.gone = 0
		Ear.play(k.tread .. "Soft", o.pos, { vol = if run then 1.1 else 0.85, hush = true, plain = true })
		if run then
			Ear.play(k.tread .. "Soft", o.pos, { vol = 1, hush = true, plain = true, delay = 0.07 })
		end
	end
end

-- Coming up out of the ground, there's a good deal of ground comes up with it
local function dig(h: Hoof, dt: number)
	local o, t = h.one, h.rose
	if o.dist > 90 or o.level > 2 then
		return
	end
	local world, ix = h.body.rig.world, h.body.rig.index
	local dirt = Surfaces.all.mud.dust
	local base = o.pos + UP * 0.2
	local function throw(at: Vector3, n: number, hard: number)
		Fx.bits(at, UP * 1.6, n, hard, 0.7, Vector3.new(0.34, 0.2, 0.3), dirt, Enum.Material.Ground)
		Fx.dust(at, UP, dirt, 0.25 * n / 5, 0.5)
	end
	local function due(n: number, at: number): boolean
		if h.dug < n and t > at then
			h.dug = n
			return true
		end
		return false
	end
	if due(1, 0.06) then
		throw(base + heading(o.yaw) * 0.9, 9, 24)
	elseif due(2, 0.66) then
		throw(base + heading(o.yaw + 1.2) * 1.2, 8, 21)
	elseif due(3, 0.98) then
		throw(base, 12, 19)
	elseif due(4, 1.25) or due(5, 1.5) or due(6, 1.75) then
		throw(base + heading(random() * 6.3) * 1.2, 8, 15)
	end
	if t > 1.9 and t < 2.8 and random() < dt * 22 then
		-- and it shakes the rest of it off
		local at = world[ix.Chest].Position:Lerp(world[ix.Head].Position, random())
		Fx.bits(at, heading(random() * 6.3) + UP * 0.4, 2, 14, 0.5, Vector3.new(0.18, 0.1, 0.16), dirt, Enum.Material.Ground)
		if random() < 0.3 then
			Fx.blood(at, heading(random() * 6.3), 0.4, "fresh")
		end
	end
end

-- One that isn't after anybody, and what's happening to it
local function mild(h: Hoof, mode: string)
	local o, b = h.one, h.body
	if o.limp > 0 and not h.bitten then
		h.bitten = true
		local sheet = o.mesh:GetAttribute("Bitten")
		if type(sheet) == "string" then
			o.mesh.TextureID = sheet
			Hides.put(o.mesh)
		end
	end
	if mode == "flee" and h.was ~= "flee" and h.was ~= "clutch" and not b.heap and o.dist < 110 then
		-- straight up in the air, the lot of them, and then off
		Beast.hop(b, 0.35 + 0.5 * random(), 0.34 + 0.1 * random())
	elseif mode == "graze" or mode == "rear" then
		if h.clock - h.rung > 1.6 and o.dist < 70 and random() < 0.006 then
			h.rung = h.clock
			Ear.play("GoatBell", o.mesh, { vol = 0.24, pitch = 0.92 + 0.16 * (o.seed % 11) / 11 })
		end
		if h.clock > h.chew and h.was == mode and b.speed < 0.5 and o.dist < 34 then
			h.chew = h.clock + 0.9 + 1.5 * random()
			Ear.play("Graze", b.eye, { vol = 0.6 + 0.4 * random() })
		end
	end
	h.was = mode
	for _, at in b.pops do
		if o.dist < 90 then
			Ear.play("SetCrack", at, { vol = 0.35 + 0.3 * random(), pitch = 1.15 + 0.35 * random() })
			Fx.dust(at, UP, Fx.CHALK, 0.35, 0.5)
			Fx.bits(at, UP, 3, 9, 0.8, Vector3.new(0.11, 0.05, 0.1), Fx.CHALK, Enum.Material.Slate)
			Fx.blood(at, UP * 0.7 + heading(random() * 6.3) * 0.6, 0.3, "fresh")
		end
	end
	if o.seen and not o.dead then
		if o.limp > 0 and o.dist < 60 then
			noticed.bitten = os.clock()
		elseif o.limp == 0 and mode == "alert" and o.dist < 45 then
			noticed.goats = os.clock()
		end
	end
end

-- look: what it's got its eye on. hit: how long before whatever it's swinging gets there
function Hooves.pose(h: Hoof, dt: number, look: Vector3?, hit: number?)
	local o, b, k = h.one, h.body, h.kind
	h.clock += dt
	if o.dead then
		h.died, h.rising = h.died or h.clock, nil
	elseif h.rising == "born" then
		h.rose += dt
		h.rising = if h.rose < BORN then "born" else nil
	elseif h.rising then
		h.rose += dt
		if o.state ~= 11 and h.rose > 0.6 then
			h.rising = nil
		end
	elseif o.state == 11 and not o.down and o.limp < 0.98 and not k.tame then
		Hooves.up(h)
	end
	if o.kind == "wendigo" and (o.seen or h.holds == me) and not o.dead then
		if h.holds == me then
			noticed.hauled = os.clock()
		elseif (o.mood == "loom" or o.mood == "clutch" or o.mood == "hunt") and o.dist < 70 and Acoustics.houseAt(Body.feet + UP * 2) then
			noticed.window = os.clock()
		elseif o.dist < 120 and (o.mood == "hunt" or o.mood == "attack") then
			noticed.wendigo = os.clock()
		elseif o.dist < 80 and o.mood == "curious" then
			noticed.hark = os.clock()
		end
	end
	local floored = o.limp > 0.98 and not h.rising and not k.tame
	local mode = if o.dead then "dead" elseif o.down then "down" elseif h.rising then h.rising :: string else k.mode(h)
	if floored and mode ~= "dead" and mode ~= "strike" and mode ~= "bash" then
		mode = "down" -- it's still coming. It's just not coming on its legs
	end
	local grab = h.grab
	if grab then
		if o.dead or o.down or h.clock - grab.t > grab.secs + 1.2 or (grab.foe and grab.foe.dead and grab.what ~= "drag") then
			h.grab, grab = nil, nil
		elseif grab.foe then
			-- it's got its eye on what it's got hold of
			local w = grab.foe.w
			local arm = if grab.side > 0 then "HandR" else "HandL"
			look = if grab.what == "leap" then grab.foe.pos + UP * 4 else (w.rig.world[w.rig.index[arm]] :: CFrame).Position
		end
	end
	h.feel -= dt
	if k.stoops and h.feel <= 0 and not b.heap and not o.dead then
		h.feel = if o.level <= 2 then 0.09 else 0.3
		feel(h)
	end
	local up, rock, tongue = 0, 0, 0
	if k.plan == Bellwether.plan then
		up, rock, tongue = Toll.how(o.id)
		hit = if mode == "rear" then up else hit
		look = if mode == "broken" and hit then prey(o) or look else look
	elseif mode == "strike" or mode == "rear" and not k.tame then
		look = prey(o) or look
	elseif mode == "bash" then
		look = nil -- it's the door it's looking at
	end
	local wall = h.wall
	if mode == "reach" and wall then
		hit = wall.secs - (h.clock - wall.t)
		look = held(h) or (wall.sill - wall.out * 5 + UP * 2)
	elseif mode == "peer" and wall and o.dist < 60 and h.clock > h.tapped then
		-- one claw, on the glass. It isn't knocking
		h.tapped = h.clock + (if random() < 0.55 then 0.16 + 0.1 * random() else 0.9 + 1.1 * random())
		Ear.play("TapGlass", wall.sill + UP * (0.5 * wall.high), { vol = 0.8 + 0.4 * random(), pitch = 0.7 + 0.1 * random() })
	elseif wall and mode ~= "haul" and mode ~= "reach" and mode ~= "peer" and mode ~= "wait" and h.clock - wall.t > 1 then
		h.wall, wall = nil, nil
	end
	if k.canine then
		if o.seen and not o.dead and o.dist < 48 then
			noticed.dogWild = os.clock()
		end
		if not o.dead and not o.down and o.dist < 28 and h.clock > h.chew then
			if mode == "lick" then
				h.chew = h.clock + 1.8 + 1.6 * random()
				Ear.play("DogLick", b.eye, { vol = 0.48 + 0.25 * random(), pitch = 0.94 + 0.12 * random() })
			elseif (mode == "still" or mode == "heel" or mode == "happy") and (b.speed < 0.6 or b.speed > 7) and random() < 0.42 then
				h.chew = h.clock + (if b.speed > 7 then 1.6 + 1.2 * random() else 4.2 + 4.5 * random())
				Ear.play("DogIdle", b.eye, { vol = if b.speed > 7 then 0.58 else 0.34, pitch = 0.92 + 0.16 * (o.seed % 11) / 11 })
			else
				h.chew = h.clock + 1.4
			end
		end
	elseif k.tame then
		mild(h, mode)
		look = if mode == "loom" or mode == "clutch" or mode == "graze" then nil else look
	end
	if o.dead and not b.heap and h.clock - (h.died :: number) > 6 then
		-- nobody was there to see it
		Beast.step(b, dt, { pos = o.pos, vel = Vector3.zero, face = heading(o.yaw), mode = "still", jaw = 0, near = 4 })
		Beast.lie(b)
	end
	local deck = o.deck
	if deck then
		if h.deck and not b.heap then
			Beast.carried(b, deck * h.deck:Inverse())
		end
		look = if look and (look - b.eye).Magnitude < 3 then nil else look
	end
	h.deck = deck
	Beast.step(b, dt, {
		pos = o.pos, vel = if o.down or o.dead then Vector3.zero else o.vel, face = heading(o.yaw), mode = mode, look = look, room = if k.stoops then h.room else nil, tight = h.tight,
		hit = hit, jaw = o.jaw, near = o.level, floored = floored, stone = if k.tame and not k.canine then o.limp else nil,
		sill = if wall then wall.sill else nil, out = if wall then wall.out else nil, high = if wall then wall.high else nil, broad = if wall and mode == "wait" then wall.secs else 3.2, hand = if mode == "reach" then held(h) else nil,
		beat = if o.beat > 0 and not o.dead then Toll.beats[o.beat].at else nil, rock = rock, tongue = tongue,
	})
	Hooves.told(h)
	if h.rising == "born" then
		dig(h, dt)
	end
	if mode == "rear" and k.weight > 0.5 and k.plan ~= Bellwether.plan and o.dist < SHAKES and b.since > 0.45 and b.since < 2.5 then
		-- when it screams, it's not only your ears that know about it
		local n = (1 - o.dist / SHAKES) ^ 1.3 * min(2, dt * 60)
		Body.jolt((random() - 0.5) * 0.42 * n, (random() - 0.5) * 0.16 * n, (random() - 0.5) * 0.42 * n)
	end
	if h.thud then
		h.thud -= dt
		if (h.thud :: number) <= 0 then
			h.thud = nil
			if not (o.dead and k.plan.topple > 0 and b.tilt) then
				crash(h, (o.w.rig.world[o.w.rig.index.Pelvis] :: CFrame).Position, if o.dead then 0.8 else 0.6)
			end
		end
	end
	patter(h)
end

-- What it might be time you were told
function Hooves.tips(): { string }
	local list = {}
	for name, at in noticed do
		if os.clock() - at < 1.5 then
			table.insert(list, name)
		end
	end
	return list
end

return Hooves
