--!strict
-- The Set, from the inside. What it gives you: you hear them walk, through walls, and every footfall's a pale ring on the
-- floor where it came down. One that's standing still makes none. What it takes: your hands, a bit at a time, and then you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("TheSet"))
local Body = require(script.Parent.Body)
local Chalk = require(script.Parent.Chalk)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)

local TheSet = {
	near = 0, -- how many of them you can hear just now that you can't see
	tip = Instance.new("BindableEvent"), -- something worth saying, once
}

local UP = Vector3.yAxis
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- a ring's flat on its face
local PALE = Color3.fromRGB(226, 221, 204)
local MOST = 6 -- as many of them as you can pick out at once
type Ring = { ring: CylinderHandleAdornment, sole: CylinderHandleAdornment, at: number, big: number, faint: number }
local rings: { Ring } = {}
local nextRing = 0
local clock, sortIn = 0, 0
local heard: { [number]: boolean } = {}
local lockIn, warned, lockedFor = 30, false, 0
local chalk: Chalk.Chalk? = nil

local function disc(folder: Instance): CylinderHandleAdornment
	local c = Instance.new("CylinderHandleAdornment")
	c.Adornee = workspace.Terrain
	c.AlwaysOnTop = true
	c.ZIndex = 0
	c.Height = 0.03
	c.Color3 = PALE
	c.Transparency = 1
	c.Visible = false
	c.Parent = folder
	return c
end

function TheSet.start()
	local folder = Instance.new("Folder")
	folder.Name = "Footfalls"
	folder.Parent = workspace:WaitForChild("World"):WaitForChild("Bodies")
	for i = 1, 24 do
		rings[i] = { ring = disc(folder), sole = disc(folder), at = -99, big = 1, faint = 1 }
	end
	Herd.footfall = TheSet.heard
end

-- Which of them there are to hear: the nearest few, that you can't just look at
local function listen()
	table.clear(heard)
	TheSet.near = 0
	local far = Rules.ears(Body.set)
	if far <= 0 or not Body.alive then
		return
	end
	local list = {}
	for id, o in Herd.all do
		if not o.dead and not o.companion and o.dist < far and not (o.hoof and o.hoof.kind.tame) then
			table.insert(list, { id = id, dist = o.dist, at = o.pos })
		end
	end
	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	local eye = Body.cf.Position
	for _, x in list do
		if TheSet.near >= MOST then
			break
		end
		local to = x.at + UP * 3.6 - eye
		if workspace:Raycast(eye, to, Body.params) then
			heard[x.id] = true
			TheSet.near += 1
		end
	end
end

-- One of them's put its foot down
function TheSet.heard(id: number, at: Vector3, weight: number, heavy: boolean, dist: number)
	if not heard[id] then
		return
	end
	nextRing = nextRing % #rings + 1
	local r = rings[nextRing]
	r.at, r.big = clock, (if heavy then 1.7 else 1) * (0.75 + 0.35 * math.min(1.6, weight)) * (1 + dist / 70)
	r.faint = 0.42 + 0.3 * math.clamp(dist / Rules.ears(Body.set), 0, 1)
	local cf = CFrame.new(at + UP * 0.06) * FLAT
	r.ring.CFrame, r.sole.CFrame = cf, cf
	r.ring.Visible, r.sole.Visible = true, true;
	(TheSet.tip :: BindableEvent):Fire("set_ears")
end

local function ripple()
	for _, r in rings do
		if r.sole.Visible then
			local t = clock - r.at
			if t > 1.7 then
				r.ring.Visible, r.sole.Visible = false, false
				continue
			end
			-- out from under the foot, and gone; and where the foot was, a while longer
			local u = math.min(1, t / 0.8)
			local out = r.big * (0.3 + 1.25 * (1 - (1 - u) * (1 - u)))
			r.ring.Radius, r.ring.InnerRadius = out, math.max(0, out - 0.13 * r.big)
			r.ring.Transparency = r.faint + (1 - r.faint) * u
			r.sole.Radius = 0.3 * r.big
			r.sole.Transparency = math.min(1, r.faint + 0.08 + (1 - r.faint) * (t / 1.7))
		end
	end
end

-- They shut, and they won't open. There's a creak first, and time to finish what you're at
local function locks(dt: number)
	local every, secs = Rules.locks(Body.set)
	lockedFor = math.max(0, lockedFor - dt)
	if not every or Body.fallen or Body.bed or not Body.alive then
		lockIn, warned = math.max(lockIn, 20), false
		return
	end
	lockIn = math.min(lockIn, every * 1.3) - dt
	if lockIn < 1 and not warned then
		warned = true
		Ear.play("SetCrack", nil, { vol = 0.4, pitch = 1.5 })
		Haptics.play("tap", 0.7)
	elseif lockIn <= 0 then
		warned = false
		lockIn, lockedFor = every * (0.7 + 0.6 * math.random()), secs
		Ear.play("HitSet", nil, { vol = 0.35, pitch = 1.3 })
		Haptics.play("nail", 0.8);
		(TheSet.tip :: BindableEvent):Fire("set_locks")
	end
end

function TheSet.step(dt: number)
	clock += dt
	local k = if Body.alive then Body.set else 0
	locks(dt)
	Body.locked = lockedFor > 0
	Body.deft = if lockedFor > 0 then 0 else Rules.deft(k)
	Body.tread = Rules.loud(k)
	-- and everything comes through a wall more easily than it did
	Ear.marrow = math.clamp((k - Rules.FELT) * 6, 0, 1) * 0.55
	sortIn -= dt
	if sortIn <= 0 then
		sortIn = 0.3
		listen()
	end
	ripple()
	if k > 0.1 or chalk then
		if not chalk then
			chalk = Chalk.new(workspace.World.Bodies)
		end
		Chalk.set(chalk :: Chalk.Chalk, k, Hands.bone, Hands.visible and Body.alive)
	end
end

-- What's worth saying about it
function TheSet.tips(bag: { [string]: number }): { string }
	local k = Body.set
	local jug = (bag.vinegar or 0) > 0
	if Body.raw and jug then
		return { "set_raw" }
	elseif k > 0.84 then
		return { "set_last" }
	elseif k > 0.2 and not Body.stayed then
		return { if jug then "set_jug" else "set_none" }
	end
	return {}
end

return TheSet
