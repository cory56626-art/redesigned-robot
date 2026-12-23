--!strict
-- A hollow wall being knocked in: what comes away in lumps, what comes away as dust; and the papered hatch at the foot of
-- it, which lifts for whatever's going under it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Hollow = require(Shared:WaitForChild("Hollow"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)

type Hatch = { part: BasePart, at: CFrame, lift: number, v: number, want: number, hold: number, moved: boolean }

local Plaster = { hatches = {} :: { [number]: Hatch } }

local random = math.random
local lump: Part

function Plaster.start()
	lump = Instance.new("Part")
	lump.TopSurface, lump.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local function add(x: Instance)
		if x:IsA("BasePart") then
			local s = Hollow.HATCH
			Plaster.hatches[(x:GetAttribute("Hollow") or 0) :: number] = { part = x, at = x.CFrame * CFrame.new(0, -s.Y / 2, Hollow.DEEP + s.Z * 0.2), lift = 0, v = 0, want = 0, hold = 0, moved = false }
		end
	end
	for _, x in CollectionService:GetTagged("Hatch") do
		add(x)
	end
	CollectionService:GetInstanceAddedSignal("Hatch"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Hatch"):Connect(function(x: Instance)
		Plaster.hatches[(x:GetAttribute("Hollow") or 0) :: number] = nil
	end)
end

-- These pieces of it have come away. out: the way it faces; through: that's the rest of it down
function Plaster.fall(at: Vector3, out: Vector3, gone: { CFrame }, size: Vector3, color: Color3, material: Enum.Material, through: boolean)
	lump.Color, lump.Material = color, material
	local wood = material == Enum.Material.WoodPlanks or material == Enum.Material.Wood
	for i, cf in gone do
		-- a slab breaks across, and across again
		local cuts = if #gone > 3 then 2 else 3
		local y = -size.Y / 2
		for k = 1, cuts do
			local h = if k == cuts then size.Y / 2 - y else size.Y / cuts * (0.75 + random() * 0.5)
			local w = size.X * (0.6 + random() * 0.4)
			Fx.fall(lump, Vector3.new(w, math.max(0.2, h - 0.04), size.Z), cf * CFrame.new((random() - 0.5) * (size.X - w), y + h / 2, -0.08) * CFrame.Angles((random() - 0.5) * 0.2, 0, (random() - 0.5) * 0.3), out * (1.5 + random() * 3), not wood and random() < 0.6)
			y += h
		end
		if i <= 4 then
			Fx.dust(cf.Position, out, if wood then Color3.fromRGB(122, 100, 74) else Color3.fromRGB(196, 190, 178), if through then 1.5 else 1.1, 1.4)
		end
	end
	Fx.bits(at, out, 8, 11, 0.8, Vector3.new(0.3, 0.06, 0.16), if wood then Color3.fromRGB(128, 104, 76) else Color3.fromRGB(188, 182, 170), if wood then Enum.Material.Wood else Enum.Material.Plaster)
	Ear.play(if wood then "BoardBreak" else "PlasterHit", at, { vol = 1 })
	if through then
		Ear.play("PlasterFall", at, { vol = 1, delay = 0.08 })
	end
	local near = (Body.cf.Position - at).Magnitude
	if near < 14 then
		Haptics.play("land", (if through then 1 else 0.6) * (1 - near / 14))
	end
end

-- What a swing's for, looking at one of them from no further off than this: whichever lump of it's nearest to where you're
-- looking, and some way in behind it, so that you'll have stepped up to it by the time it lands. tool: how long that is
function Plaster.reach(cam: CFrame, far: number, tool: number): Vector3?
	local deep = 0.5 + 1.25 * math.max(0, 1.25 - tool)
	for id, h in Plaster.hatches do
		if (h.at.Position - cam.Position).Magnitude > far + 5 then
			continue
		end
		local eye, look = h.at:PointToObjectSpace(cam.Position), h.at:VectorToObjectSpace(cam.LookVector)
		local face = -Hollow.DEEP
		if look.Z < 0.35 or eye.Z > face then
			continue
		end
		local d = (face - eye.Z) / look.Z
		local on = eye + look * d
		if d > far or math.abs(on.X) > Hollow.WIDE / 2 + 0.5 or on.Y < -0.4 or on.Y > Hollow.TOP + 1.5 then
			continue
		end
		local best, least = nil :: Vector3?, 99
		for _, x in (h.part.Parent :: Instance):GetChildren() do
			if x.Name == "Hollow" and x:GetAttribute("Hollow") == id then
				local c = h.at:PointToObjectSpace((x :: BasePart).Position)
				local s = (x :: BasePart).Size / 2 - Vector3.new(0.25, 0.25, 0)
				local near = Vector3.new(math.clamp(on.X, c.X - s.X, c.X + s.X), math.clamp(on.Y, c.Y - s.Y, c.Y + s.Y), face)
				local m = (Vector2.new(near.X, near.Y) - Vector2.new(on.X, on.Y)).Magnitude
				if m < least then
					best, least = near, m
				end
			end
		end
		if best then
			return h.at * (best + (best - eye).Unit * deep) -- (straight on through it, as you see it)
		end
	end
	return nil
end

-- Something's under one of them, for so long; much: how far up it's pushed
function Plaster.lift(id: number, much: number, secs: number)
	local h = Plaster.hatches[id]
	if h then
		h.want, h.hold = much, secs
	end
end

function Plaster.step(dt: number)
	local t = os.clock()
	for id, h in Plaster.hatches do
		h.hold -= dt
		if h.hold <= 0 then
			h.want = 0
		end
		if h.want > 0 or h.lift > 0.002 or math.abs(h.v) > 0.01 then
			-- card, hung from a strip of paper: it comes up as it's pushed, and drops back and flaps
			h.v += ((h.want - h.lift) * (if h.want > h.lift then 90 else 46) - h.v * (if h.want > h.lift then 13 else 3.4)) * dt
			h.lift += h.v * dt
			if h.lift < 0 then
				if h.v < -1.2 then
					Ear.play("HatchFlap", h.at.Position, { vol = math.min(1, -h.v / 5) })
				end
				h.lift, h.v = 0, -h.v * 0.32
			end
			h.part.CFrame = Hollow.hatch(h.at, h.lift + (if h.want > 0 then 0.02 * Hash.wander(t * 3, id) else 0))
			h.moved = true
		elseif h.moved then
			h.lift, h.v, h.moved = 0, 0, false
			h.part.CFrame = Hollow.hatch(h.at, 0)
		end
	end
end

return Plaster
