--!strict
-- What stands in the streets of Tallow between the buildings: the pavements, the lamps, what was driven this far and left,
-- the places you can't get into, and the churchyard. u is east of the middle of the crossroads and v is south of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Tallow = require(Shared.Tallow)
local Acoustics = require(Shared.Acoustics)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local Stage = require(script.Parent.Stage)

local Town = {}

local M = Enum.Material
local part, words = Build.part, Build.words
local WALK = Stage.WALK
local PALE, WORN, IRON = Color3.fromRGB(104, 101, 94), Color3.fromRGB(150, 128, 62), Color3.fromRGB(34, 34, 36)
local AMBER = Color3.fromRGB(255, 176, 58)
local ROAD, SERIF = "rbxasset://fonts/families/HighwayGothic.json", "rbxasset://fonts/families/Merriweather.json"

local at = Stage.at(Land.TOWN)
local board, scrawl, stand, post, glow, sways, hung = Stage.board, Stage.scrawl, Stage.stand, Stage.post, Stage.glow, Stage.sways, Stage.hung

local function pave(u0: number, v0: number, u1: number, v1: number, up: number?, step: number?)
	Stage.pave(Land.TOWN, u0, v0, u1, v1, up, step)
end

local function lamp(u: number, v: number, turn: number, lit: number, lean: number?)
	Stage.lamp(at(u, v, WALK, turn), lit, lean)
end

local function streets()
	-- pavements: Main Street's, then Mill Street's
	for _, s in { -1, 1 } do
		local v0, v1 = if s < 0 then -15 else 9, if s < 0 then -9 else 15
		pave(-138, v0, -8, v1)
		pave(8, v0, 138, v1)
		local u0, u1 = if s < 0 then -14 else 8, if s < 0 then -8 else 14
		pave(u0, -68, u1, -15) -- as far as the hill, and no further into it
		pave(u0, 15, u1, 112)
	end
	-- the ground between the pavement and the fronts that stand back from it
	pave(-127, 15, -91, 40, 0.16, 12)
	-- the middle of the road, what's left of it
	for i = -11, 11 do
		if math.abs(i) > 1 then
			local a = Hash.at(71, i + 20)
			if a > 0.2 then
				part(Build.folders.Dress, Vector3.new(5.2, 0.04, 0.42), at(i * 11.6, 0, 0.03), M.SmoothPlastic, WORN, { solid = false, shadow = false, clear = 0.25 + a * 0.4, name = "Line" })
			end
		end
	end
	for i = 2, 8 do
		local a = Hash.at(72, i)
		part(Build.folders.Dress, Vector3.new(0.42, 0.04, 5.2), at(0, i * 11.6, 0.03), M.SmoothPlastic, WORN, { solid = false, shadow = false, clear = 0.25 + a * 0.45, name = "Line" })
		if i < 7 then
			part(Build.folders.Dress, Vector3.new(0.42, 0.04, 5.2), at(0, -i * 11.6, 0.03), M.SmoothPlastic, WORN, { solid = false, shadow = false, clear = 0.3 + a * 0.4, name = "Line" })
		end
	end
	-- where people used to cross
	for _, u in { -11, 11 } do
		for k = -3, 3 do
			local a = Hash.at(73, k + 4, u + 12)
			if a > 0.25 then
				part(Build.folders.Dress, Vector3.new(4.4, 0.04, 1.2), at(u, k * 2.5, 0.03), M.SmoothPlastic, Color3.fromRGB(150, 148, 140), { solid = false, shadow = false, clear = 0.35 + a * 0.35, name = "Line" })
			end
		end
	end

	-- lamps down the north side, and two up Mill Street
	lamp(-128, -9.8, 0, 0, 0.05)
	lamp(-86, -9.8, 0, 1.5)
	lamp(-50, -9.8, 0, 0)
	lamp(-15, -9.8, 0, 1.8)
	lamp(47, -9.8, 0, 1.4, -0.04)
	lamp(91, -9.8, 0, 0, 0.09)
	lamp(128, -9.8, 0, 1.5)
	lamp(-9, -44, 90, 1.5)
	lamp(9, -76, 90, 0, 0.06)
	lamp(9, 46, 90, 1.4)
	lamp(-9, 88, 90, 0)
	-- the lines come in with the county road and go out to the south
	Stage.lines({ at(-133, 10.2, -1.2, 90), at(-89, 10.2, -1.2, 90), at(-44.5, 10.2, -1.2, 90), at(-13.4, 12.6, -1.2, 60), at(-13.4, 50, -1.2, 0), at(-13.4, 94, -1.2, 0) })
end

-- What was driven this far, and what was put in its way
local function wrecks()
	-- the last bus
	local bus = at(5, 1.4, 0.02, 71)
	stand("bus", bus)
	Nav.addBlock(bus, Vector3.new(9.4, 10, 33.6))
	scrawl(bus * CFrame.new(4.78, 3.3, -4) * CFrame.Angles(0, math.pi / 2, 0), 9, 1.7, "WE WAITED", 3)
	stand("sedan1", at(-37, -5.4, 0, 96))
	stand("sedan2", at(-70, 5.2, 0, -84))
	stand("pickup", at(38, 5.6, 0, 82))
	stand("sedan1", at(84, -4.6, 0, 61))
	stand("sedan2", at(3.8, 57, 0, 9))
	stand("car", at(-3.6, -40, 0, 184))
	-- nobody was to bring anything loud past here
	for i, k in { { -131, -6.4, 84 }, { -129.6, 0.3, 97 }, { -131.4, 6.6, 88 } } do
		stand("barrier", at(k[1], k[2], 0, k[3]))
		if i == 2 then
			scrawl(at(k[1] - 1.2, k[2], 1.4, k[3] - 180), 4.6, 2.1, "NO CARS\nNO HORNS\nNO BELL", 2)
		end
	end
	local gate = at(-142, 12.6, 0, -80)
	post(gate * CFrame.new(-3.6, -1, 0), 0.5, 8.4)
	post(gate * CFrame.new(3.6, -1, 0), 0.5, 8.4)
	board(gate * CFrame.new(0, 5.6, 0.3), 9, 3.4, Color3.fromRGB(58, 74, 62), "TALLOW\nTIMBER · LIME · FISH", Color3.fromRGB(206, 198, 172), SERIF)

	-- the light still goes, over the crossing
	local a, b = at(-10.4, -10.4, WALK), at(10.4, 10.4, WALK)
	for _, p in { a, b } do
		part(Build.folders.Dress, Vector3.new(0.5, 19, 0.5), p * CFrame.new(0, 9.5, 0), M.Metal, IRON, { surface = "metal" })
		Footing.tree(p.Position, 0.4)
	end
	local wa, wb = a.Position + Vector3.new(0, 18.6, 0), b.Position + Vector3.new(0, 18.6, 0)
	local dip = (wa + wb) / 2 - Vector3.new(0, 1.3, 0)
	for _, e in { wa, wb } do
		part(Build.folders.Dress, Vector3.new(0.07, 0.07, (e - dip).Magnitude), CFrame.lookAt((e + dip) / 2, e), M.Metal, IRON, { solid = false, shadow = false })
	end
	local stop = Build.prop("stoplight", CFrame.new(dip - Vector3.new(0, 4.6, 0)) * CFrame.Angles(0, 0.2, 0.05), 1)
	local blink = part(Build.folders.Dress, Vector3.new(1.5, 0.6, 1.5), stop.CFrame * CFrame.new(0, -0.1, 0), M.Neon, AMBER, { solid = false, shadow = false, name = "Blink", clear = 0.35 })
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = AMBER, 40, 1.3, false
	l:SetAttribute("Full", 1.3)
	l.Parent = blink
	CollectionService:AddTag(blink, "Blink")
	for _, p in { stop, blink } do
		sways(p, p.CFrame:PointToObjectSpace(dip), p.CFrame:VectorToObjectSpace(stop.CFrame.XVector), 0.13, if p == stop then "SignSwing" else "", nil, 61)
	end

	-- which street is which
	local corner = at(-15.2, 9.9, WALK)
	post(corner, 0.24, 10, M.Metal, IRON)
	board(corner * CFrame.new(0, 9.4, 0.2), 4.4, 0.9, Color3.fromRGB(38, 62, 48), "MAIN ST", Color3.fromRGB(214, 210, 190), ROAD)
	board(corner * CFrame.new(0.2, 8.4, 0) * CFrame.Angles(0, math.pi / 2, 0), 4.4, 0.9, Color3.fromRGB(38, 62, 48), "MILL ST", Color3.fromRGB(214, 210, 190), ROAD)
end

local function lots()
	stand("hydrant", at(-19, -10.4, WALK, 20))
	stand("hydrant", at(60, 10.2, WALK, 180))
	stand("bin", at(-50, 13.6, WALK, 180), 0.8)
	stand("bin", at(20, -13.4, WALK, 4), 0.8)
	stand("bin", at(96.6, 13.4, WALK, 176), 0.8)
	stand("utility", at(-46, -13.6, WALK, 0))
	stand("payphone", at(12.6, -13.8, WALK, 0) * CFrame.new(0, 2.6, 0), 1, "")
	post(at(12.6, -14.2, WALK), 0.4, 4.6, M.Metal, IRON)
	stand("bench", at(-40, -13.2, WALK, 180))
	stand("bench", at(55.4, 12.8, WALK, 0))
	stand("cart", at(-60, 7, 0, 40), 0.8, "")
	stand("wheelchair", at(24, 11.6, WALK, -40), 1, "")
	stand("suitcase", at(12, 5.4, 0, 30))
	Build.furnish("suitcase", at(-6, 9.2, WALK, 70) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.new(-0.6, 0, 0), 1, false)
	stand("suitcase", at(-9.4, 6, 0, 100), 0.9)
	-- the alleys, and what's behind
	for _, t in { { -86.4, -40, 92 }, { -49.8, -38, -90 }, { 95, -56, 10 }, { -44, 45, 90 }, { 96, 40, 86 } } do
		local bin = at(t[1], t[2], 0, t[3])
		-- there's no getting past one of these: it's round the other side of the building or not at all
		Nav.addBlock(bin, stand("dumpster", bin).Size)
	end
	local heap = at(48, -40, -0.15, 90)
	stand("rubble", heap)
	Nav.addBlock(heap, Vector3.new(10, 3, 7.6))
	Build.prop("rubble", at(-88, 30, -0.3, 30), 0.8)
	for _, t in { { -84, -52, 40 }, { -52, -53, 10 }, { -43.6, 36, 80 }, { 47, 30, 200 }, { 98, 22, 60 }, { 50.6, -34, 15 } } do
		Build.furnish("trashbag", at(t[1], t[2], 0, t[3]), 1.1, false)
	end
	for i, t in { { -120, -62, 0 }, { -111, -62, 4 }, { -102.4, -61.6, -3 }, { -72, -60, 2 }, { -63.6, -60.4, 0 }, { 30, -58, 0 }, { 38.6, -58.2, 3 }, { 60, 66, 2 }, { 69, 66.4, -2 }, { 78, 66, 0 }, { -78, 58, 1 }, { -69.4, 58.4, -2 }, { 40, 60, 90 }, { 40.4, 100, 90 }, { -48, 62, 90 }, { -48, 71, 88 } } do
		stand(if i % 2 == 0 then "fence1" else "fence2", at(t[1], t[2], -0.2, t[3]))
	end
	stand("pallet", at(-74, -50, 0, 10))
	stand("crate", at(-60, 54, 0, 30))
	stand("barrel2", at(-128.6, 47, 0, 0))
	stand("barrel2", at(-129, 50, 0, 40))
	stand("sedan2", at(-134, 60, -0.3, 200))
	stand("tyre", at(-127, 56, 0, 0), 1.2)
end

local function pumps()
	-- the canopy at Dunmore's, and the two pumps under it
	local c = at(-109, 25.6, 0.16)
	part(Build.folders.Dress, Vector3.new(3.4, 0.5, 13), c * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.pi / 2, 0), M.Concrete, PALE, { surface = "stone" })
	stand("pump", c * CFrame.new(-3.4, 0.45, 0) * CFrame.Angles(0, 0, 0))
	stand("pump", c * CFrame.new(3.4, 0.45, 0) * CFrame.Angles(0, math.pi, 0))
	local red, cream = Color3.fromRGB(104, 34, 26), Color3.fromRGB(150, 143, 122)
	for s = -1, 1, 2 do
		part(Build.folders.Dress, Vector3.new(0.7, 11.4, 0.7), c * CFrame.new(s * 9.4, 5.7, 0), M.Metal, cream, { surface = "metal" })
		Footing.tree((c * CFrame.new(s * 9.4, 0, 0)).Position, 0.5)
	end
	local roof = c * CFrame.new(0, 12, 0) * CFrame.Angles(0, 0, 0.02)
	part(Build.folders.Dress, Vector3.new(26, 0.9, 14), roof, M.Metal, cream, { loss = 14 })
	part(Build.folders.Dress, Vector3.new(26.3, 0.5, 14.3), roof * CFrame.new(0, 0.05, 0), M.Metal, red, { solid = false })
	local sign = at(-90, 18, 0, 0)
	post(sign, 0.5, 15, M.Metal, IRON)
	board(sign * CFrame.new(0, 13, 0.35), 5, 3.6, red, "DUNMORE", Color3.fromRGB(214, 205, 176), ROAD)
	board(sign * CFrame.new(0, 13, -0.35) * CFrame.Angles(0, math.pi, 0), 5, 3.6, red, "DUNMORE", Color3.fromRGB(214, 205, 176), ROAD)
	board(sign * CFrame.new(0, 9.9, 0.35), 4.4, 1.9, cream, "REG  1.09\nNONE", Color3.fromRGB(40, 38, 34), ROAD)
end

-- The Orpheum: what hangs over its doors, and what's still showing
local function theatre()
	local _, cf = Stage.building(Tallow.plots, "orpheum")
	local gold, deep, cream, ink = Color3.fromRGB(128, 97, 44), Color3.fromRGB(88, 26, 22), Color3.fromRGB(188, 178, 146), Color3.fromRGB(26, 24, 22)
	local D, TALL = Build.folders.Dress, "rbxasset://fonts/families/Oswald.json"
	-- the marquee, over the pavement
	local z = 23.5
	local m = cf * CFrame.new(0, 11.3, z + 2.9)
	part(D, Vector3.new(26, 2.7, 5.8), m, M.Metal, deep, { surface = "metal", loss = 14 })
	for s = -1, 1, 2 do
		part(D, Vector3.new(26.5, 0.26, 6.2), m * CFrame.new(0, s * 1.42, 0.05), M.Metal, gold, { solid = false })
	end
	local face = part(D, Vector3.new(24, 2.2, 0.12), m * CFrame.new(0, 0, 2.94), M.SmoothPlastic, cream, { solid = false, shadow = false })
	words(face, Enum.NormalId.Back, "QUIET  PLEASE", { font = TALL, color = ink, size = UDim2.fromScale(0.92, 0.9), pos = UDim2.fromScale(0.04, 0.05), clear = 0.06, px = 30, far = 190 })
	for s = -1, 1, 2 do
		local side = part(D, Vector3.new(0.12, 2.2, 5), m * CFrame.new(s * 13.02, 0, 0), M.SmoothPlastic, cream, { solid = false, shadow = false })
		words(side, if s < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "EVERY\nNIGHT", { font = TALL, color = ink, size = UDim2.fromScale(0.86, 0.9), pos = UDim2.fromScale(0.07, 0.05), clear = 0.06, px = 30, far = 150 })
		-- what holds it up
		local a, b = (cf * CFrame.new(s * 11, 18.4, z)).Position, (m * CFrame.new(s * 11, 1.4, 2.4)).Position
		part(D, Vector3.new(0.14, 0.14, (a - b).Magnitude), CFrame.lookAt((a + b) / 2, a), M.Metal, IRON, { solid = false, shadow = false })
	end
	local strip = part(D, Vector3.new(20, 0.12, 0.5), m * CFrame.new(0, -1.62, 0.6), M.Neon, Color3.fromRGB(255, 206, 140), { solid = false, shadow = false, name = "Bulb" })
	glow(strip, Color3.fromRGB(255, 206, 140), 30, 1.3)
	-- its name, up the front, for the length of the street
	local blade = part(D, Vector3.new(0.6, 13.4, 2.7), cf * CFrame.new(-16.4, 20.4, z + 1.9), M.Metal, deep, { solid = false })
	part(D, Vector3.new(0.8, 0.3, 3), blade.CFrame * CFrame.new(0, 6.8, 0), M.Metal, gold, { solid = false, shadow = false })
	part(D, Vector3.new(0.8, 0.3, 3), blade.CFrame * CFrame.new(0, -6.8, 0), M.Metal, gold, { solid = false, shadow = false })
	for _, f in { Enum.NormalId.Left, Enum.NormalId.Right } do
		words(blade, f, "O\nR\nP\nH\nE\nU\nM", { font = TALL, color = Color3.fromRGB(214, 190, 128), size = UDim2.fromScale(0.8, 0.96), pos = UDim2.fromScale(0.1, 0.02), clear = 0.05, px = 26, far = 260 })
	end

	-- the picture. Nobody's changed it for weeks
	local screen = part(D, Vector3.new(24, 10, 0.12), cf * CFrame.new(0.6, 6.7, -16.42), M.SmoothPlastic, Color3.fromRGB(205, 208, 210), { solid = false, shadow = false, name = "Picture", surface = "cloth" })
	screen.CanQuery = true -- (you can get hold of it: it'd make somebody a sail)
	local wash = Instance.new("SurfaceLight")
	wash.Color, wash.Range, wash.Angle, wash.Brightness, wash.Shadows, wash.Face = Color3.fromRGB(196, 210, 235), 42, 110, 1.5, false, Enum.NormalId.Back
	wash:SetAttribute("Full", 1.5)
	wash.Parent = screen
	CollectionService:AddTag(screen, "Picture")
	for s = -1, 1, 2 do
		Build.prop(if s < 0 then "curtain1" else "curtain2", cf * CFrame.new(0.6 + s * 12.6, 0.7, -16.1) * CFrame.Angles(0, math.pi, 0), 2.05)
	end
	-- and the machine that shows it, high in the back wall
	part(D, Vector3.new(4, 2, 0.1), cf * CFrame.new(0.6, 10.7, 11.62), M.SmoothPlastic, Color3.fromRGB(12, 12, 13), { solid = false, shadow = false, finish = "Glaze" })
	part(D, Vector3.new(4.4, 0.2, 1.8), cf * CFrame.new(0.6, 9.6, 10.9), M.Wood, Color3.fromRGB(58, 44, 32), { solid = false })
	local machine = Build.prop("projector", cf * CFrame.new(0.6, 9.7, 10.8), 1.25)
	machine.Name = "Machine"
	CollectionService:AddTag(machine, "Reel")
	local lens, sheet = Instance.new("Attachment"), Instance.new("Attachment")
	lens.Parent, sheet.Parent = machine, screen
	lens.WorldPosition, sheet.WorldPosition = (cf * CFrame.new(0.6, 10.7, 9.4)).Position, (cf * CFrame.new(0.6, 6.7, -16.2)).Position
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = lens, sheet
	beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = 0.5, 17, true, 1
	beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(Color3.fromRGB(196, 210, 235)), 1, 0
	beam.Transparency = NumberSequence.new(0.9, 0.975)
	beam.Parent = machine
	local house = Acoustics.houseAt((cf * CFrame.new(0, 5, 0)).Position)
	table.insert(Noise.steady, { at = machine.Position, level = 66, house = if house then house.id else 0 })
end

-- What the wind has to play with
local function loose()
	hung(at(-60.4, -14.6, 8.6), 2.8, 2.3, Color3.fromRGB(150, 146, 128), "Rx", Color3.fromRGB(96, 28, 24), SERIF)
	hung(at(-20.6, -14.6, 8.4), 3, 1.8, Color3.fromRGB(104, 34, 26), "EAT", Color3.fromRGB(214, 205, 176), ROAD)
	hung(at(40.6, 14.6, 8.6, 180), 2.6, 2, Color3.fromRGB(150, 146, 128), "DR.", Color3.fromRGB(40, 60, 52), SERIF)
	-- somebody still sees to the lantern at the sheriff's, and to the one at the church. The other's been dry for weeks
	Stage.lantern(at(61.4, -14.6, 8.2), true)
	Stage.lantern(at(-55.2, 14.6, 8.2, 180), false)
	-- a sheet off the laundry's side, and one off the canopy at Dunmore's
	local tin = Color3.fromRGB(112, 92, 78)
	local a = part(Build.folders.Dress, Vector3.new(4.4, 7, 0.1), at(-13.35, 23, 3.4, 90), M.CorrodedMetal, tin, { solid = false, surface = "metal", name = "Tin" })
	sways(a, Vector3.new(0, 3.5, 0), -Vector3.xAxis, 0.42, "TinFlap", "flap")
	local b = part(Build.folders.Dress, Vector3.new(6, 0.1, 5), at(-100.4, 20.6, 12.7), M.CorrodedMetal, tin, { solid = false, surface = "metal", name = "Tin" })
	sways(b, Vector3.new(-3, 0, 0), Vector3.zAxis, 0.3, "TinFlap", "flap")
	-- the pole outside the sheriff's: half way up is where they left it
	local pole = at(50.8, -13, WALK)
	part(Build.folders.Dress, Vector3.new(27, 0.34, 0.34), pole * CFrame.new(0, 13.5, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Metal, Color3.fromRGB(128, 128, 122), { shape = "cylinder", surface = "metal" })
	part(Build.folders.Dress, Vector3.one * 0.7, pole * CFrame.new(0, 27.2, 0), M.Metal, Color3.fromRGB(128, 97, 44), { shape = "ball", solid = false, shadow = false })
	Footing.tree(pole.Position, 0.35)
	local rope = part(Build.folders.Dress, Vector3.new(0.07, 23, 0.07), pole * CFrame.new(0.42, 14.6, 0), M.Fabric, Color3.fromRGB(150, 142, 122), { solid = false, shadow = false, name = "Halyard" })
	sways(rope, Vector3.new(0, 11.5, 0), Vector3.zAxis, 0.014, "Halyard")
	local flag = part(Build.folders.Dress, Vector3.new(4.6, 2.9, 0.06), pole * CFrame.new(2.7, 14.4, 0), M.Fabric, Color3.fromRGB(46, 62, 52), { solid = false, name = "Flag" })
	for _, f in { Enum.NormalId.Front, Enum.NormalId.Back } do
		words(flag, f, "MARROW\nCOUNTY", { font = SERIF, color = Color3.fromRGB(178, 164, 118), size = UDim2.fromScale(0.7, 0.6), pos = UDim2.fromScale(0.15, 0.2), clear = 0.2, far = 110 })
	end
	sways(flag, Vector3.new(-2.4, 0, 0), Vector3.yAxis, 0.7, "")
end

local function churchyard()
	local church, cf = Stage.building(Tallow.plots, "church")
	Stage.lantern(cf * CFrame.new(5.4, 8.6, Stage.front(church)), true)
	Build.prop("steeple", cf * CFrame.new(0, church.height - 0.2, 17), 1)
	-- the rope comes down through the ceiling of the porch, by the way in to the pews and clear of the doors
	local rope = part(Build.folders.Dress, Vector3.new(0.17, 10.4, 0.17), cf * CFrame.new(3.3, church.height - 5.2, 14), M.Fabric, Color3.fromRGB(140, 122, 92), { solid = false, name = "Rope" })
	rope.CanQuery = true
	rope:SetAttribute("Use", "ring")
	rope:SetAttribute("Surface", "cloth")
	CollectionService:AddTag(rope, "Use")
	part(Build.folders.Dress, Vector3.new(0.34, 0.5, 0.34), cf * CFrame.new(3.3, church.height - 10.4, 14), M.Fabric, Color3.fromRGB(110, 60, 48), { solid = false, shadow = false })
	Town.bell = cf * Vector3.new(0, church.height + 20, 17)
	-- in rows, once
	local n = 0
	for _, side in { -1, 1 } do
		for row = 0, 2 do
			for k = 0, 2 do
				n += 1
				local h = Hash.at(91, n)
				if h > 0.12 then
					local g = at(side * (20 + k * 6.4 + (h - 0.5) * 1.6), -98 - row * 9.5 + (Hash.at(92, n) - 0.5) * 2, -0.15, 180 + (h - 0.5) * 26)
					stand(if h > 0.62 then "grave2" else "grave1", g * CFrame.Angles((Hash.at(93, n) - 0.5) * 0.3, 0, (h - 0.5) * 0.24))
				end
			end
		end
	end
	-- and the ones there wasn't time to cut a stone for
	for i = 0, 5 do
		local g = at(-24 - (i % 3) * 7, -132 - (i // 3) * 8, 0, (Hash.at(94, i) - 0.5) * 20)
		part(Build.folders.Dress, Vector3.new(3, 0.7, 6.4), g * CFrame.new(0, 0.05, 0), M.Ground, Color3.fromRGB(74, 60, 46), { shape = "cylinder", solid = false, clear = 1 })
		local mound = part(Build.folders.Dress, Vector3.new(6.4, 2.6, 2.6), g * CFrame.new(0, -0.7, 0) * CFrame.Angles(0, math.pi / 2, 0), M.Ground, Color3.fromRGB(70, 57, 44), { shape = "cylinder", surface = "dirt" })
		mound.CanCollide = false
		part(Build.folders.Dress, Vector3.new(0.3, 3, 0.16), g * CFrame.new(0, 1.2, -3.4) * CFrame.Angles(0, 0, (Hash.at(95, i) - 0.5) * 0.3), M.WoodPlanks, Color3.fromRGB(96, 84, 68), { solid = false })
		part(Build.folders.Dress, Vector3.new(1.5, 0.3, 0.14), g * CFrame.new(0, 2.0, -3.3) * CFrame.Angles(0, 0, (Hash.at(95, i) - 0.5) * 0.3), M.WoodPlanks, Color3.fromRGB(96, 84, 68), { solid = false })
	end
	stand("spade", at(-40, -141, 0.9, 40) * CFrame.Angles(0.2, 0, 0), 1, "")
end

-- The far end of Mill Street, where the road goes on down to the water. They closed it; somebody opened it again
local function south()
	for i, b in { { -6.6, 106, -12 }, { -9.4, 109.6, 64 }, { 7.4, 108.6, 38 } } do
		stand("barrier", at(b[1], b[2], 0, b[3]) * CFrame.Angles(0, 0, if i == 2 then 0.05 else 0))
	end
	local s = at(12.4, 102, 0, 180)
	post(s, 0.4, 9)
	board(s * CFrame.new(0, 7.6, 0.3), 6.4, 1.5, Color3.fromRGB(38, 62, 48), "THE SLIP  2", Color3.fromRGB(214, 210, 190), ROAD)
	board(s * CFrame.new(0, 5.9, 0.3), 6.4, 1.5, Color3.fromRGB(38, 62, 48), "GANNET PT  5", Color3.fromRGB(214, 210, 190), ROAD)
end

-- Where the county road leaves Harlan Road
local function junction()
	local x, z = 24, 101
	local p = CFrame.new(x, Land.height(x, z) - 0.6, z) * CFrame.Angles(0, 0.35, 0)
	post(p, 0.55, 9.4)
	local green, ink = Color3.fromRGB(58, 74, 62), Color3.fromRGB(206, 198, 172)
	board(p * CFrame.new(1.2, 8.3, 0.36), 7, 1.7, green, "TALLOW  1 >", ink, SERIF)
	board(p * CFrame.new(-1.0, 6.4, 0.36), 6.4, 1.5, green, "< HARLAN", ink, SERIF)
end

Town.bell = Vector3.zero

function Town.raise(pause: () -> ())
	for i, s in Tallow.shut do
		Stage.shut(at, i, s)
	end
	pause()
	Stage.entrances(Tallow.plots, { marsh = { -13, 13, 6.4, 0, 6 }, mill = { -7, 5, 5, -2, 4 } })
	streets()
	pause()
	wrecks()
	lots()
	pause()
	pumps()
	theatre()
	loose()
	churchyard()
	south()
	junction()
end

return Town
