--!strict
-- Everything that stands on the land: the road and what's been left on it, the bridge, the farm, and what can be found.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Abed = require(Shared.Abed)
local Acoustics = require(Shared.Acoustics)
local County = require(Shared.County)
local Guns = require(Shared.Guns)
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Plan = require(Shared.Plan)
local Plans = require(Shared.Plans)
local Sea = require(Shared.Sea)
local Barrels = require(script.Parent.Barrels)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)
local Hollows = require(script.Parent.Hollows)
local Landing = require(script.Parent.Landing)
local Openings = require(script.Parent.Openings)
local Mine = require(script.Parent.Mine)
local Town = require(script.Parent.Town)
local Harbour = require(script.Parent.Harbour)

-- What's grown in a house: the whole of it, the part you can hit, what keeps you out from behind it, the cracks it came
-- up through, and where there's room to lie down once it's gone
export type Knot = { house: number, prop: BasePart, core: BasePart?, filler: BasePart?, clear: (() -> ())?, crack: { BasePart }, bed: CFrame, corner: CFrame, chest: BasePart? } -- chest: yours, once the house is
-- somebody who was here when it happened
export type Rest = { house: number, kind: string, look: string, at: Vector3, face: Vector3 }

local World = { start = CFrame.new(20, 20, 344), houses = {} :: { CFrame }, knots = {} :: { [number]: Knot }, rest = {} :: { Rest }, spares = {} :: { [string]: { mesh: string, at: CFrame, count: number } },
	ways = {} :: { [BasePart]: { cf: CFrame, size: Vector3, free: (() -> ())? } } } -- ways: what the infected walk round, for each bit of furniture there's any of

local part = Build.part
local M = Enum.Material
local OLD = Color3.fromRGB(104, 92, 78)
local DARK = Color3.fromRGB(62, 52, 43)

local function ground(x: number, z: number, up: number?): Vector3
	return Vector3.new(x, Land.height(x, z) + (up or 0), z)
end

-- Something that can be picked up, lying where it was left
function World.item(name: string, at: CFrame, count: number?): BasePart
	local p = Build.prop(name, CFrame.identity, 1, Build.folders.Items)
	p.CFrame = at
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = true
	p:SetAttribute("Use", "take")
	p:SetAttribute("Item", name)
	p:SetAttribute("Count", count or 1)
	CollectionService:AddTag(p, "Use")
	return p
end

-- A flame, just here, and the light it gives
local function burn(at: CFrame, range: number, bright: number)
	local flame = part(Build.folders.Dress, Vector3.new(0.13, 0.3, 0.13), at, M.Neon, Color3.fromRGB(255, 196, 112), { solid = false, shadow = false, name = "Flame", shape = "ball" })
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = range, bright, Color3.fromRGB(255, 178, 98), true
	l:SetAttribute("Full", bright)
	l.Parent = flame
	CollectionService:AddTag(flame, "Flame")
end

-- A lit lamp, standing here. bare: only the flame, where there's a lamp already
function World.lamp(at: CFrame, range: number, bright: number, bare: boolean)
	if not bare then
		Build.prop("oillamp", at, 1)
	end
	burn(at * CFrame.new(0, 1.05, 0), range, bright)
end

World.words = Build.words

local function lumber(size: Vector3, cf: CFrame, color: Color3?, solid: boolean?): BasePart
	return part(Build.folders.Dress, size, cf, M.Wood, color or OLD, { solid = solid ~= false, surface = "wood" })
end

-- where along the road (and which way it's going) at a given z
local function onRoad(z: number): (Vector3, Vector3)
	for i = 1, #Land.road - 1 do
		local a, b = Land.road[i], Land.road[i + 1]
		if (a.Z >= z and b.Z <= z) or (a.Z <= z and b.Z >= z) then
			local t = (z - a.Z) / (b.Z - a.Z)
			return a:Lerp(b, t), (b - a).Unit
		end
	end
	return Land.road[1], Vector3.new(0, 0, -1)
end
World.onRoad = onRoad
World.wayside = {} :: { Vector3 } -- where else there is to come round, if you'd got that far

local function bridge()
	-- where the road meets the water
	local best, at, dir = 1e9, Vector3.zero, Vector3.zero
	for z = 190, 230, 1 do
		local p, d = onRoad(z)
		local c = Land.near(Land.creek, p.X, p.Z)
		if c < best then
			best, at, dir = c, p, d
		end
	end
	local half = 19
	local a, b = at - dir * half, at + dir * half
	local ya, yb = Land.height(a.X, a.Z) + 0.12, Land.height(b.X, b.Z) + 0.12
	local A, B = Vector3.new(a.X, ya, a.Z), Vector3.new(b.X, yb, b.Z)
	local frame = CFrame.lookAt((A + B) / 2, B)
	local len = (B - A).Magnitude
	local wide = 9
	local n = math.floor(len / 1.2)
	for i = 1, n do
		local t = (i - 0.5) / n - 0.5
		-- three have gone, and one has split
		local gone = i == math.floor(n * 0.56) or i == math.floor(n * 0.56) + 1 or i == math.floor(n * 0.3)
		if not gone then
			local h = Hash.at(77, i)
			local short = i == math.floor(n * 0.56) + 2
			local w = if short then wide * 0.55 else wide + (Hash.at(77, i, 2) - 0.5) * 0.7
			local p = lumber(Vector3.new(w, 0.34, len / n - 0.09), frame * CFrame.new((Hash.at(77, i, 3) - 0.5) * 0.35 + (if short then -wide * 0.22 else 0), -0.17 + (h - 0.5) * 0.06, -t * len) * CFrame.Angles((h - 0.5) * 0.03, (Hash.at(77, i, 4) - 0.5) * 0.03, 0), Color3.fromRGB(92 + 26 * h, 82 + 22 * h, 70 + 18 * h))
			p.Name = "Plank"
		end
	end
	for s = -1, 1, 2 do
		lumber(Vector3.new(0.9, 1.1, len + 2), frame * CFrame.new(s * 3.1, -0.95, 0), DARK)
		for k = -1, 1 do
			local p = frame * CFrame.new(s * 3.2, 0, k * len * 0.3)
			local bottom = math.min(Land.height(p.X, p.Z) - 2, p.Y - 3)
			lumber(Vector3.new(0.95, p.Y - 1.4 - bottom, 0.95), CFrame.new(p.X, (p.Y - 1.4 + bottom) / 2, p.Z) * CFrame.Angles(0, 0.3, 0), DARK)
		end
		for k = 0, 4 do
			local z = (k / 4 - 0.5) * (len - 1.5)
			local broken = s == 1 and k == 2
			lumber(Vector3.new(0.42, if broken then 1.5 else 3.3, 0.42), frame * CFrame.new(s * (wide / 2 - 0.1), if broken then 0.7 else 1.6, z) * CFrame.Angles(0, 0, s * (if broken then -0.12 else 0.02)), OLD)
		end
		if s == -1 then
			lumber(Vector3.new(0.3, 0.5, len - 1), frame * CFrame.new(-wide / 2 + 0.1, 3.0, 0), OLD)
			lumber(Vector3.new(0.24, 0.42, len - 1), frame * CFrame.new(-wide / 2 + 0.1, 1.7, 0), OLD)
		else
			lumber(Vector3.new(0.3, 0.5, len * 0.44), frame * CFrame.new(wide / 2 - 0.1, 3.0, -len * 0.27), OLD)
			-- the other half hangs
			lumber(Vector3.new(0.3, 0.5, len * 0.3), frame * CFrame.new(wide / 2 + 0.2, 1.6, len * 0.24) * CFrame.Angles(0.2, 0, 0.1), OLD)
		end
	end
	Footing.deck(frame * CFrame.new(0, -0.17, 0), Vector3.new(wide, 0.34, len))
	World.bridge = frame
	Nav.addBridge(1, 2, frame, wide, len)
	Nav.addLink(2, 3, Land.pass, Land.passing)
	Nav.addLink(3, 4, Land.drop, Land.dropping)
	Nav.addLink(2, 4, Land.gorge, Land.gorging)
	do
		-- the bar, and the path up from the end of it
		local line: { Vector3 } = {}
		for _, p in Land.bar do
			if p.Z > 342 then -- it's only a beach before that, and you can come at it from either side
				table.insert(line, p)
			end
		end
		for i = 3, #Land.climb do
			table.insert(line, Land.climb[i])
		end
		Nav.addLink(4, 5, line, function(p: Vector3): boolean
			return p.Z > 340 and Land.side(p) == (if p.Z < 484 then 4 else 5) and p.Z < 540 and p.X < 384 and (if p.Z < 484 then Land.near(Land.bar, p.X, p.Z) < 7 else Land.near(Land.climb, p.X, p.Z) < 5)
		end, function(): boolean
			return Sea.now() > 1.4 -- over their chests in the middle of it
		end)
	end
end
World.bridge = CFrame.identity

local function road()
	-- the way out: gone under a slide, with a car left in front of it
	local p, d = onRoad(364)
	local at = CFrame.lookAt(ground(p.X, p.Z), ground(p.X, p.Z) + d)
	Build.furnish("car", at * CFrame.new(-1.2, 0.05, 3) * CFrame.Angles(0, 1.25, 0), 1, true)
	for i, r in { { "rock1", 5, 9, 0.4 }, { "rock2", -6, 10, 1.9 }, { "rock1", -11, 7, 2.6 }, { "rock2", 9, 6, 0.2 }, { "rock1", 0, 13, 1.2 } } do
		local q = at * CFrame.new(r[2] :: number, 0, r[3] :: number)
		local b = Build.prop(r[1] :: string, CFrame.new(ground(q.X, q.Z, -0.5)) * CFrame.Angles(0, r[4] :: number, 0), 1.5 + 0.3 * (i % 3))
		b.CanCollide, b.CanQuery = true, true
		b:SetAttribute("Surface", "stone")
		b:SetAttribute("Resource", "stone")
	end
	-- what somebody left for whoever came down here next
	do
		local spot = World.start * CFrame.new(3.7, 0, -10.5)
		local box = Build.furnish("crate2", CFrame.new(ground(spot.X, spot.Z)) * World.start.Rotation * CFrame.Angles(0, math.pi / 2 - 0.22, 0), 1, true)
		CollectionService:RemoveTag(box, "Use") -- there's nothing in it; it's what's on it that counts
		box:SetAttribute("Use", nil)
		local top = box.CFrame * CFrame.new(0, box.Size.Y / 2, 0)
		local flat = CFrame.Angles(math.pi / 2, 0, 0)
		World.item("crowbar", top * CFrame.new(0.25, 0.08, 0.5) * CFrame.Angles(0, 0.35, 0) * flat):SetAttribute("First", true)
		World.item("wrench", top * CFrame.new(0.1, 0.08, -1.1) * CFrame.Angles(0, -0.7, 0) * flat)
		World.item("spade", box.CFrame * CFrame.new(0.3, 1.0, 2.35) * CFrame.Angles(0.3, 0, 0))
		local plank = part(Build.folders.Dress, Vector3.new(0.1, 1.25, 2.7), box.CFrame * CFrame.new(-1.02, 0.06, 0.15) * CFrame.Angles(0.02, 0, -0.16), M.WoodPlanks, Color3.fromRGB(112, 98, 78), { solid = false, surface = "wood" })
		World.words(plank, Enum.NormalId.Left, "TAKE ONE\nGO QUIET", { kind = "brush", px = 90, clear = 0.03, size = UDim2.fromScale(0.92, 0.92), pos = UDim2.fromScale(0.04, 0.04) })
	end
	-- the county sign, with the only advice anyone had to give
	local s, sd = onRoad(316)
	local side = Vector3.new(-sd.Z, 0, sd.X)
	local c = s + side * 10
	local face = CFrame.lookAt(ground(c.X, c.Z, 4.6), ground(c.X, c.Z, 4.6) - sd * 10 - side * 3)
	for x = -1, 1, 2 do
		lumber(Vector3.new(0.5, 7.4, 0.5), face * CFrame.new(x * 3.2, -1.4, 0.35), DARK)
	end
	local board = part(Build.folders.Dress, Vector3.new(8.4, 3.6, 0.3), face * CFrame.Angles(0, 0, -0.035), M.WoodPlanks, Color3.fromRGB(58, 74, 62), { surface = "wood" })
	World.words(board, Enum.NormalId.Front, "MARROW COUNTY", { font = "rbxasset://fonts/families/Merriweather.json", color = Color3.fromRGB(206, 198, 172), size = UDim2.fromScale(0.86, 0.42), pos = UDim2.fromScale(0.07, 0.08), clear = 0.05 })
	World.words(board, Enum.NormalId.Front, "EST. 1871   ·   POP. 4,212", { font = "rbxasset://fonts/families/Merriweather.json", color = Color3.fromRGB(190, 184, 160), size = UDim2.fromScale(0.6, 0.12), pos = UDim2.fromScale(0.2, 0.5), clear = 0.15 })
	World.words(board, Enum.NormalId.Front, "IT LISTENS", { kind = "brush", size = UDim2.fromScale(0.72, 0.36), pos = UDim2.fromScale(0.14, 0.65), rot = -4, clear = 0.08 })

	-- the poles, and the lines that sing between them
	local last: { Attachment }? = nil
	for i = 0, 5 do
		local q, qd = onRoad(338 - i * 56)
		local out = Vector3.new(-qd.Z, 0, qd.X)
		local spot = q - out * 11
		local lean = (Hash.at(5, i) - 0.5) * 0.09
		local cf = CFrame.lookAt(ground(spot.X, spot.Z, -1.5), ground(spot.X, spot.Z, -1.5) + qd) * CFrame.Angles(lean, 0, lean * 0.7)
		local pole = Build.prop("pole", cf, 1)
		pole.CanCollide, pole.CanQuery = false, false
		part(Build.folders.Trunks, Vector3.new(1.3, 24, 1.3), cf * CFrame.new(0, 12, 0), M.Wood, DARK, { clear = 1, shadow = false, name = "Trunk", surface = "wood" })
		Footing.tree(spot, 0.7)
		local ends: { Attachment } = {}
		for _, x in { -4.1, 4.1 } do
			local a = Instance.new("Attachment")
			a.Parent = pole
			a.WorldPosition = (pole.CFrame * CFrame.new(x, pole.Size.Y / 2 - 3.4, 0)).Position
			table.insert(ends, a)
		end
		if last then
			for k = 1, 2 do
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = (last :: { Attachment })[k], ends[k]
				b.Width0, b.Width1 = 0.09, 0.09
				b.FaceCamera = true
				b.Segments = 12
				b.Color = ColorSequence.new(Color3.fromRGB(24, 24, 26))
				b.LightInfluence = 1
				b.Transparency = NumberSequence.new(0)
				-- sag: the curve handles point down
				local from = (last :: { Attachment })[k]
				from.WorldAxis = Vector3.new(0, -1, 0)
				ends[k].WorldAxis = Vector3.new(0, 1, 0)
				b.CurveSize0, b.CurveSize1 = 6, 6
				b.Parent = pole
			end
		end
		last = ends
	end

	-- a tree down across the road
	local l, ld = onRoad(152)
	local lcf = CFrame.lookAt(ground(l.X, l.Z), ground(l.X, l.Z) + ld) * CFrame.Angles(0, 0.12, 0)
	local log = Build.prop("log", lcf * CFrame.new(1, 0.1, 0), 1)
	log.CanCollide, log.CanQuery = false, false
	local trunk = part(Build.folders.Trunks, Vector3.new(24, 2.7, 2.7), CFrame.new((lcf * CFrame.new(1, 1.42, 0)).Position) * lcf.Rotation, M.Wood, DARK, { clear = 1, shadow = false, name = "Log", shape = "cylinder", surface = "wood" })
	trunk:SetAttribute("Climb", true)
	Footing.block(lcf * CFrame.new(1, 1.4, 0), Vector3.new(24, 2.7, 2.2))
	World.log = lcf

	-- the farm's own mailbox and what's piled round it
	local mb = Build.furnish("mailbox", CFrame.new(ground(9.5, 47, -0.3)) * CFrame.Angles(0, 1.45, 0.06), 1, true)
	for s = -1, 1, 2 do
		-- on the flat of the box, either side. The middle of the whole thing is well forward of the middle of that: its door hangs open
		local flat = part(Build.folders.Dress, Vector3.new(1.4, 0.36, 0.02), mb.CFrame * CFrame.new(0, -mb.Size.Y / 2, 0) * CFrame.new(s * 0.392 - 0.02, 3.79, 0.38) * CFrame.Angles(0, s * math.pi / 2, 0), M.Metal, Color3.new(), { clear = 1, solid = false, shadow = false })
		World.words(flat, Enum.NormalId.Back, "HARLAN", { kind = "stick", color = Color3.fromRGB(196, 190, 170), px = 100, far = 60 })
	end
end
World.log = CFrame.identity

local function porch(cf: CFrame)
	local D = Build.folders.Shell:FindFirstChild("harlan") :: Folder
	local function put(size: Vector3, at: CFrame, material: Enum.Material, color: Color3, o: any): BasePart
		return part(D, size, cf * at, material, color, o)
	end
	local floor = put(Vector3.new(22, 0.3, 6), CFrame.new(-1, -0.17, 18.4), M.WoodPlanks, OLD, { surface = "wood", name = "Porch", loss = 10 })
	Footing.deck(floor.CFrame, floor.Size)
	for i = 0, 3 do
		local x = -11.6 + i * 7.06
		put(Vector3.new(0.5, 8.1, 0.5), CFrame.new(x, 4, 21), M.Wood, Color3.fromRGB(126, 122, 108), { surface = "wood" })
	end
	put(Vector3.new(22, 0.4, 0.4), CFrame.new(-1, 7.9, 21), M.Wood, Color3.fromRGB(126, 122, 108), { solid = false })
	for i = 0, 3 do
		-- posts under it, and lattice gone
		put(Vector3.new(0.6, 3, 0.6), CFrame.new(-11.2 + i * 6.8, -1.8, 20.9), M.Wood, DARK, {})
	end
	-- railings, with a gap for the steps
	for _, r in { { -11.6, -1.2 }, { 4.2, 9.7 } } do
		local mid, len = (r[1] + r[2]) / 2, r[2] - r[1]
		put(Vector3.new(len, 0.26, 0.34), CFrame.new(mid, 2.9, 21), M.Wood, Color3.fromRGB(120, 116, 102), { surface = "wood" })
		for i = 0, math.floor(len / 1.4) do
			put(Vector3.new(0.16, 2.6, 0.16), CFrame.new(r[1] + 0.4 + i * 1.4, 1.5, 21), M.Wood, Color3.fromRGB(120, 116, 102), { solid = false, shadow = false })
		end
	end
	-- roof
	put(Vector3.new(23.4, 0.3, 7.6), CFrame.new(-1, 8.75, 18.6) * CFrame.Angles(0.16, 0, 0), M.RoofShingles, Color3.fromRGB(46, 44, 45), { loss = 14 })
	-- steps, front and back
	for i = 1, 3 do
		local h = 1.6 * (3 - i) / 3
		put(Vector3.new(5, 0.9, 1.3), CFrame.new(1.5, -1.6 + h - 0.45 + 0.02, 21.4 + (i - 0.5) * 1.2), M.WoodPlanks, OLD, { surface = "wood" })
		put(Vector3.new(4.4, 0.9, 1.2), CFrame.new(16.4, -1.6 + h - 0.45 + 0.02, -15.5 - (i - 0.5) * 1.1), M.Concrete, Color3.fromRGB(112, 110, 104), {})
	end
	-- on the bedroom door, small, low down
	local low = part(Build.folders.Dress, Vector3.new(1.7, 0.9, 0.02), cf * CFrame.new(-4.68, 3.2, -4) * CFrame.Angles(0, -math.pi / 2, 0) , M.Wood, Color3.new(), { clear = 1, solid = false, shadow = false })
	World.words(low, Enum.NormalId.Back, "dont knock", { px = 80, clear = 0.18 })
	-- and on the wall you walk toward from the front door
	local there = part(Build.folders.Dress, Vector3.new(3.7, 2.2, 0.02), cf * CFrame.new(0.8, 4.9, -5.6), M.Wood, Color3.new(), { clear = 1, solid = false, shadow = false })
	World.words(there, Enum.NormalId.Back, "< BEDROOM\nIT'S IN THE WALL", { px = 70, clear = 0.05 })
	-- somebody still fills the lamps
	World.lamp(cf * CFrame.new(-13.6, 1.93, 7.8), 24, 1.1, true)
	local stool = Build.furnish("stool", cf * CFrame.new(4.5, 0, 16.5) * CFrame.Angles(0, 0.4, 0), 1, true)
	World.lamp(stool.CFrame * CFrame.new(0, stool.Size.Y / 2, 0), 34, 1.7, false)
end

-- What the shed never quite runs out of
function World.spare(name: string)
	local s = World.spares[name]
	World.item(s.mesh, s.at, s.count):SetAttribute("Item", name)
end

local function farm(cf: CFrame, shed: CFrame)
	local F = Build.furnish
	F("bench", cf * CFrame.new(-7.6, 0, 16.6) * CFrame.Angles(0, math.pi, 0), 1, true)
	F("rocker", cf * CFrame.new(7.4, 0, 17.6) * CFrame.Angles(0, math.pi - 0.3, 0), 1, true)
	F("propane", CFrame.new(ground(23.6, -4.4)), 1.3, true)
	F("barrel", CFrame.new(ground(-22.6, 12)), 1, true)
	F("trashbag", CFrame.new(ground(24.2, -13)) * CFrame.Angles(0, 1, 0), 1, false)
	F("tyre", CFrame.new(ground(33, -20, -0.1)) * CFrame.Angles(0.2, 0.4, 0), 1, false)
	local stump = Build.prop("stump", CFrame.new(ground(23, 29, -0.25)) * CFrame.Angles(0, 0.7, 0), 1)
	stump.CanCollide, stump.CanQuery = true, true
	stump:SetAttribute("Surface", "wood")
	Footing.block(stump.CFrame, stump.Size * 0.8)
	-- left in it, mid-swing
	World.item("hatchet", CFrame.new(stump.Position + Vector3.new(0.3, stump.Size.Y / 2 + 0.42, 0.2)) * CFrame.Angles(-1.15, 0.6, 0))
	for i = 0, 4 do
		lumber(Vector3.new(0.7, 0.55, 1.9), CFrame.new(ground(27.6 + i * 0.75, 30.5 + (i % 2) * 0.5, 0.25)) * CFrame.Angles(0.1 * i, i * 1.3, 0), Color3.fromRGB(128, 104, 76), false)
	end
	-- the clothes are still out
	local a, b = ground(-30, -10), ground(-31, 9)
	for _, p in { a, b } do
		lumber(Vector3.new(0.4, 7.5, 0.4), CFrame.new(p + Vector3.new(0, 3.2, 0)), DARK)
	end
	lumber(Vector3.new(0.06, 0.06, (b - a).Magnitude), CFrame.lookAt((a + b) / 2 + Vector3.new(0, 6.6, 0), b + Vector3.new(0, 6.6, 0)), Color3.fromRGB(180, 178, 168), false)
	for i = 0, 2 do
		local c = a:Lerp(b, 0.22 + i * 0.25) + Vector3.new(0, 6.6, 0)
		local rag = Build.prop(if i == 1 then "curtain2" else "curtain1", CFrame.identity, 0.8)
		rag.CFrame = CFrame.lookAt(c, c + Vector3.new(1, 0, 0)) * CFrame.new(0, -rag.Size.Y / 2, 0) * CFrame.Angles(0.06 * i, 0, 0)
		rag.CanQuery = false
	end

	-- curtains, where there are any left
	for _, c in { { -14.6, 14.55, 0, 2.2 }, { 12.5, 14.55, 0, 2.2 }, { -9.5, -14.55, math.pi, 2.0 } } do
		for s = -1, 1, 2 do
			local k = Build.prop(if s < 0 then "curtain1" else "curtain2", CFrame.identity, 1.05)
			k.CFrame = cf * CFrame.new(c[1] + s * c[4], 7.7 - k.Size.Y / 2, c[2]) * CFrame.Angles(0, c[3], 0)
			k.CanQuery = false
		end
	end

	-- what's here to be found
	local I = World.item
	local flat = CFrame.Angles(math.pi / 2, 0, 0)
	-- somebody was boarding up the front, and got as far as the first nail
	I("hammer", cf * CFrame.new(-6.5, 2.22, 16.75) * CFrame.Angles(0, 0.9, 0) * flat):SetAttribute("Porch", true)
	I("nails", cf * CFrame.new(-8.5, 2.38, 16.6) * CFrame.Angles(0, 0.4, 0), 10)
	Openings.half(Openings.by[104], cf * Vector3.new(-7, 0, 20))
	World.spares = {
		hammer = { mesh = "hammer", at = shed * CFrame.new(1.4, 3.3, -4.4) * CFrame.Angles(0, 0.7, 0) * flat, count = 1 },
		nails = { mesh = "nails", at = shed * CFrame.new(3.4, 3.42, -4.9), count = 24 },
		plank = { mesh = "plank1", at = shed * CFrame.new(-5.8, 0.75, 2.9) * CFrame.Angles(0, 1.53, 0) * CFrame.Angles(1.35, 0, 0), count = 6 },
	}
	for name in World.spares do
		World.spare(name)
	end
	I("plank2", cf * CFrame.new(-9.5, 0.2, 20.1) * CFrame.Angles(1.45, 0.06, 0), 4):SetAttribute("Item", "plank")
	I("plank1", cf * CFrame.new(17.4, 0.2, 5.4) * CFrame.Angles(0, 1.5, 0) * CFrame.Angles(1.45, 0, 0), 4):SetAttribute("Item", "plank")
	I("nails", cf * CFrame.new(12.6, 3.42, 0.4), 12)
	I("rags", cf * CFrame.new(-12.4, 2.3, -3.4) * CFrame.Angles(0, 0.4, 0), 1)
	I("can_old", cf * CFrame.new(9.2, 2.05, -4.3), 1):SetAttribute("Item", "food")
	I("jug", cf * CFrame.new(5.1, 4.45, -13.5), 1):SetAttribute("Item", "water")
	I("bat", cf * CFrame.new(-19.2, 1.52, -13.9) * CFrame.Angles(0.12, 0, -0.1), 1)
	I("cassette", cf * CFrame.new(-3.6, 1.94, 13) * CFrame.Angles(math.pi / 2, 0, 0.3), 1):SetAttribute("Use", "")
end

export type Raised = { openings: { Build.Opening } }

-- A crack in one of the walls that meet where a knot has come up. from is the corner, along the way that wall runs from
-- it; points are how far along and how high
local function split(crack: { BasePart }, from: Vector3, along: Vector3, w0: number, w1: number, points: { { number } })
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local long = math.sqrt(dx * dx + dy * dy)
		local wide = w0 + (w1 - w0) * (i - 1) / math.max(1, #points - 2)
		local at = CFrame.fromMatrix(from + along * ((a[1] + b[1]) / 2) + Vector3.new(0, (a[2] + b[2]) / 2, 0), along, Vector3.yAxis) * CFrame.Angles(0, 0, -math.atan2(dx, dy))
		table.insert(crack, part(Build.folders.Dress, Vector3.new(wide, long + wide * 0.7, 0.05), at, M.Slate, Color3.fromRGB(13, 12, 12), { solid = false, shadow = false, name = "Crack" }))
	end
end

-- The knot, come up through the corner of a room. The crack it grew out of is behind it.
local function knot(house: number, cf: CFrame, spot: { number })
	local sx, sz = spot[3], spot[4]
	local corner = cf * CFrame.new(spot[1], 0, spot[2])
	local function out(x: number, y: number, z: number): CFrame
		return corner * CFrame.new(x * sx, y, z * sz)
	end
	local k = Build.furnish("knot", out(4.4, 0, 4.4) * CFrame.Angles(0, (house - 1) * 1.9, 0), 0.8, false)
	k.CanCollide, k.CanQuery = false, false
	k:SetAttribute("House", house)
	CollectionService:AddTag(k, "Knot")
	-- its arms you can push in among; the mass of it you can't, and that's the part that counts
	local core = part(Build.folders.Dress, Vector3.new(5.4, 4.2, 4.2), out(4.4, 2.7, 4.4) * CFrame.Angles(0, 0, math.pi / 2), M.Rock, Color3.new(), { clear = 1, shadow = false, name = "KnotCore", shape = "cylinder", surface = "set" })
	core:SetAttribute("House", house)
	-- nobody gets in behind it either
	local filler = part(Build.folders.Dress, Vector3.new(4.6, 5.2, 4.6), out(2.6, 2.6, 2.6), M.Rock, Color3.new(), { clear = 1, shadow = false, name = "Block" })
	filler.CanQuery = false
	local crack: { BasePart } = {}
	local back, side = cf:VectorToWorldSpace(Vector3.new(sx, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, sz))
	local a, b = out(0.28, 0, 0.30).Position, out(0.30, 0, 0.28).Position
	split(crack, a, back, 0.36, 0.07, { { 0, 0.4 }, { 0.24, 1.6 }, { 0.08, 2.6 }, { 0.5, 3.9 }, { 0.36, 4.9 }, { 0.92, 6.3 }, { 1.02, 7.5 } })
	split(crack, a, back, 0.17, 0.05, { { 0.5, 3.9 }, { 1.3, 4.35 }, { 1.7, 5.3 }, { 2.7, 5.6 } })
	split(crack, a, back, 0.15, 0.05, { { 0.24, 1.6 }, { 1.0, 1.95 }, { 1.5, 1.5 }, { 2.3, 1.8 } })
	split(crack, b, side, 0.32, 0.06, { { 0, 0.4 }, { 0.2, 1.4 }, { 0.05, 2.6 }, { 0.45, 3.5 }, { 0.92, 4.0 }, { 1.1, 5.0 }, { 1.9, 5.7 } })
	split(crack, b, side, 0.15, 0.05, { { 0.45, 3.5 }, { 0.3, 4.6 }, { 0.62, 5.8 }, { 0.5, 6.9 } })
	split(crack, b, side, 0.13, 0.05, { { 0.92, 4.0 }, { 1.8, 3.7 }, { 2.4, 3.0 } })
	local bed = out(8.4, 0, 7)
	World.knots[house] = { house = house, prop = k, core = core, filler = filler, clear = Footing.block(out(3.3, 2.6, 3.3), Vector3.new(6, 5.2, 6)), crack = crack, bed = CFrame.lookAt(bed.Position, bed.Position + side), corner = out(1.5, 0, 1.5) }
end

-- It gives way: a heap of rubble you can walk over, and nothing holding the corner
function World.fall(house: number)
	local it = World.knots[house]
	if not it then
		return
	end
	local k = it.prop
	local floor = k.CFrame * CFrame.new(0, -k.Size.Y / 2, 0)
	k.Size *= Vector3.new(1.04, 0.27, 1.04)
	k.CFrame = floor * CFrame.new(0, k.Size.Y / 2 - 0.12, 0) * CFrame.Angles(0, 0.5, 0)
	for _, p in { it.core, it.filler } :: { BasePart } do
		p:Destroy()
	end
	it.core, it.filler = nil, nil
	if it.clear then
		(it.clear :: () -> ())()
		it.clear = nil
	end
end

-- the nearest of these to a place, if there's one within reach of it
local function nearest(name: string, at: Vector3, range: number): BasePart?
	local best: BasePart?, far = nil, range
	for _, p in Build.folders.Dress:GetChildren() do
		if p.Name == name and p:IsA("BasePart") then
			local d = (p.Position - at).Magnitude
			if d < far then
				best, far = p, d
			end
		end
	end
	return best
end

-- Packed with rags and plaster; and it's somewhere to live now, with a chest that's yours and a lamp on it
-- Something's been put down where somebody may be stood: it lets them walk out of it before it's solid
local function ease(box: BasePart)
	local function on(): boolean
		for _, q in Players:GetPlayers() do
			local r = if q.Character then q.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if r then
				local d = box.CFrame:PointToObjectSpace(r.Position)
				if math.abs(d.X) < box.Size.X / 2 + 1.1 and math.abs(d.Z) < box.Size.Z / 2 + 1.1 then
					return true
				end
			end
		end
		return false
	end
	if on() then
		box.CanCollide = false
		task.spawn(function()
			while box.Parent and on() do
				task.wait(0.3)
			end
			box.CanCollide = true
		end)
	end
end

-- Anything in there you could lie down on, for somebody to lie down on
local function beds(house: number)
	for _, p in Build.folders.Dress:GetChildren() do
		if Abed.KINDS[p.Name] and p:IsA("BasePart") and Nav.near(p.Position) // 100 == house then
			p:SetAttribute("Bed", true)
			CollectionService:AddTag(p, "Use")
		end
	end
end

function World.pack(house: number)
	local it = World.knots[house]
	if not it then
		return
	end
	for i, p in it.crack do
		p.Color = Color3.fromRGB(168 - i * 2, 161 - i * 2, 146 - i * 2)
		p.Material = Enum.Material.Plaster
		p.Size = Vector3.new(p.Size.X * 1.5 + 0.22, p.Size.Y * 1.05, 0.09)
	end
	local chest = nearest("toolchest", it.bed.Position, 14)
	if chest then
		it.chest = chest
		chest:SetAttribute("Searched", nil)
		chest:SetAttribute("Use", "chest")
		local lamp = nearest("lantern", chest.Position, 6)
		if lamp then
			burn(lamp.CFrame * CFrame.new(0, -lamp.Size.Y * 0.06, 0), 18, 1.2)
		end
	end
	-- what came down is swept into the corner
	local k = it.prop
	local floor = k.Position.Y - k.Size.Y / 2
	k.Size *= Vector3.new(0.3, 0.4, 0.3)
	k.CFrame = CFrame.new(it.corner.X, floor + k.Size.Y / 2 - 0.05, it.corner.Z) * k.CFrame.Rotation
	-- and there's somewhere to lie down for as many as there are of you
	for _, x in Plans[house].berths or {} do
		local at = World.houses[house] * CFrame.new(x.x, 0, x.z) * CFrame.Angles(0, Plan.yaw(x), 0)
		Footing.block(at, Build.sizeOf(x.prop) * (x.scale or 1))
		local _, box = Build.furnish(x.prop, at, x.scale, true, "")
		if box then
			ease(box)
		end
	end
	beds(house)
end

-- What was left in a building, what was written on it, and who's still there
local WAY: { [string]: Vector3 } = { n = -Vector3.zAxis, s = Vector3.zAxis, e = Vector3.xAxis, w = -Vector3.xAxis }
local function outfit(house: number, plan: Plan.Blueprint, cf: CFrame)
	for _, it in plan.items or {} do
		local t = it.tilt or { 0, 0, 0 }
		local p = World.item(it.prop, cf * CFrame.new(it.x, it.y, it.z) * CFrame.Angles(0, math.rad(it.turn or 0), 0) * CFrame.Angles(math.rad(t[1]), math.rad(t[2]), math.rad(t[3])), it.count)
		if it.use == "" then
			CollectionService:RemoveTag(p, "Use")
			p:SetAttribute("Use", nil)
		elseif it.use then
			p:SetAttribute("Item", it.use)
		end
		if it.wear then
			p:SetAttribute("Wear", it.wear)
		end
		if it.load then
			p:SetAttribute("Load", Guns.load(it.load, 0, 0, 1))
		end
		if it.late then
			p:SetAttribute("Late", true) -- (it wasn't always here)
		end
		if plan.name=="sheriff" and it.prop=="gun38" then p:SetAttribute("Guarded",true) end
		if it.use=="mechanism" then p.Color=Color3.fromRGB(171,120,72) end
		if it.hook then
			-- (it's behind the coat, but for the end of it)
			part(Build.folders.Dress, Vector3.new(1.5, 0.36, 0.1), p.CFrame * CFrame.new(0, p.Size.Y / 2 + 0.02, 0.27), M.Wood, Color3.fromRGB(74, 52, 34), { solid = false })
			part(Build.folders.Dress, Vector3.new(0.1, 0.1, 0.4), p.CFrame * CFrame.new(0, p.Size.Y / 2 + 0.05, 0.05) * CFrame.Angles(0.3, 0, 0), M.Metal, Color3.fromRGB(96, 92, 84), { solid = false })
		end
		if it.hung then
			-- (under the barrel, and under the thin of the stock)
			for _, at in if it.prop == "lever" then { { -0.5, -0.04 }, { 1.12, -0.2 } } else { { -0.65, 0.05 }, { 0.75, -0.13 } } do
				part(Build.folders.Dress, Vector3.new(0.13, 0.13, 0.42), p.CFrame * CFrame.new(-0.02, at[2], at[1]) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0.18, 0, 0), M.Wood, Color3.fromRGB(74, 52, 34), { solid = false })
			end
		end
	end
	for _, w in plan.words or {} do
		local way = WAY[w.face]
		local at = cf * CFrame.new(w.x, w.y, w.z)
		local back = w.back
		local board = part(Build.folders.Dress, Vector3.new(w.w, w.h, 0.05), CFrame.lookAt(at.Position, at.Position - cf:VectorToWorldSpace(way)) * CFrame.Angles(0, 0, math.rad(if back then (w.tilt or 0) else 0)), M.WoodPlanks, if back then Color3.new(back[1], back[2], back[3]) else Color3.new(), { clear = if back then 0 else 1, solid = false, shadow = false, name = "Words" })
		local c = w.color
		Build.words(board, Enum.NormalId.Back, w.text, { color = if c then Color3.new(c[1], c[2], c[3]) else nil, font = w.font, clear = w.clear, rot = if back then 0 else (w.tilt or 0), size = UDim2.fromScale(0.92, 0.86), pos = UDim2.fromScale(0.04, 0.07), px = 60, far = 70 })
	end
	for _, r in plan.rest or {} do
		table.insert(World.rest, { house = house, kind = r.kind, look = r.look, at = cf * Vector3.new(r.x, 0, r.z), face = cf:VectorToWorldSpace(WAY[r.face]) })
	end
end

-- Where the land stops
local function strand()
	-- stood in the sand at the start of the way over, for whoever's next
	World.item("boathook", CFrame.new(ground(362.8, 299.4, 2)) * CFrame.Angles(0.07, 2.2, -0.1))
	-- and at the far end of it, by the horn, one that somebody set down and never lit
	World.item("flare", CFrame.new(Harbour.horn) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-0.7, -2.8, 4.7))
end

-- One left at the back of Dunmore's garage, behind the racks. There's always another (Horn)
local function can()
	for i, plan in Plans do
		if plan.name == "dunmore" then
			World.spares.fuel = { mesh = "jerrycan", at = World.houses[i] * CFrame.new(-5.9, 0.86, -12.4) * CFrame.Angles(0, 0.5, 0), count = 1 }
			World.spare("fuel")
		end
	end
end

function World.raise(pause: () -> ())
	Build.world.Parent = workspace
	Build.terrain(pause)
	local coast = County.land() == "coast"
	local p, d = onRoad(346)
	World.start = CFrame.lookAt(ground(p.X, p.Z), ground(p.X, p.Z) + d)
	if coast then
		-- along the road to Tallow, and down the one to the water
		for _, z in { 312, 276, 236, 196, 160, 124 } do
			table.insert(World.wayside, (onRoad(z)))
		end
		for _, q in { Vector3.new(96, 0, 84), Vector3.new(196, 0, 38), Vector3.new(290, 0, -14), Vector3.new(452, 0, 104), Vector3.new(434, 0, 160), Vector3.new(450, 0, 202) } do
			table.insert(World.wayside, ground(q.X, q.Z))
		end
	else
		World.start = CFrame.lookAt(ground(-72, 6), ground(-72, 6) * Vector3.new(1, 0, 1) + Vector3.new(-20, Land.height(-72, 6), 0))
		for _, q in { Vector3.new(-84, 0, -62), Vector3.new(-79, 0, -112), Vector3.new(-172, 0, 10), Vector3.new(-226, 0, 74), Vector3.new(-292, 0, 18) } do
			table.insert(World.wayside, ground(q.X, q.Z))
		end
	end
	local all: { Build.Opening } = {}
	for i, plan in Plans do
		Plan.settle(plan, Build.sizeOf)
		local built = Plan.derive(plan)
		local cf, openings = Build.house(i, plan, built, Land.height(plan.x, plan.z))
		World.houses[i] = cf
		Nav.addHouse(i, plan, built, cf)
		for _, o in openings do
			table.insert(all, o)
		end
		-- the box sound thinks of as indoors
		local lo, hi = Vector3.one * 1e6, Vector3.one * -1e6
		for _, x in { built.x0, built.x1 } do
			for _, z in { built.z0, built.z1 } do
				for _, y in { -0.6, plan.height + 0.4 } do
					local c = cf * Vector3.new(x, y, z)
					lo, hi = lo:Min(c), hi:Max(c)
				end
			end
		end
		table.insert(Acoustics.houses, { id = i, min = lo, max = hi })
		local shell = Build.folders.Shell:FindFirstChild(plan.name) :: Folder
		shell:SetAttribute("Id", i)
		shell:SetAttribute("Min", lo)
		shell:SetAttribute("Max", hi)
		-- the infected walk round furniture too
		for n, x in plan.dress do
			if x.solid then
				local from = (ReplicatedStorage:FindFirstChild("Kit") :: any).Props:FindFirstChild(x.prop) :: BasePart
				local at, size = cf * CFrame.new(x.x, 0, x.z) * CFrame.Angles(0, Plan.yaw(x), 0), from.Size * (x.scale or 1)
				World.ways[Build.dressed[i * 1000 + n]] = { cf = at, size = size, free = Footing.block(at, size) }
			end
		end
		Hollows.raise(i, plan, cf)
		outfit(i, plan, cf)
		pause()
	end
	Openings.start(all)
	Acoustics.setShell({ Build.folders.Shell, Build.folders.Openings } :: { Instance })
	for i, plan in Plans do
		-- what somebody had already nailed shut
		for k, g in plan.gaps do
			if g.boards then
				local s = Openings.by[i * 100 + k]
				Openings.nailed(s, s.o.pos + s.o.normal * math.sign(g.boards) * 3, math.abs(g.boards))
			end
		end
		if plan.knot then
			knot(i, World.houses[i], plan.knot)
		end
	end
	Barrels.raise(World.houses)
	if coast then
		road()
		bridge()
		porch(World.houses[1])
		farm(World.houses[1], World.houses[2])
		pause()
		Town.raise(pause)
		pause()
		Harbour.raise(pause)
		strand()
		can()
	else
		Landing.raise(pause)
		for i in Plans do
			beds(i) -- (nobody's going to be keeping a house here, so anybody can lie down in one)
		end
	end
	pause()
	Build.plants(pause, function(x: number, z: number): boolean
		return Nav.close(x, z, 1.6)
	end)
	for _, t in Build.folders.Trunks:GetChildren() do
		if t.Name == "Trunk" and t:IsA("BasePart") then
			Footing.tree(t.Position, t.Size.X / 2)
		end
	end
	-- keep every device's copy small: nothing here ever moves unless told to
	if coast then
		Mine.start()
		table.insert(World.rest,{house=0,kind="resident",look="resident_farmer",at=Vector3.new(536,19,-138),face=Vector3.zAxis})
	end
	Nav.survey(pause)
	workspace:SetAttribute("Raised", true)
end

return World
