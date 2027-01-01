--!strict
-- Ellery Landing, out of doors: the jetty, the road that goes away from it, the gate across the river, and what's been left about.
-- And the river you come up to get to it: what's drowned in it, what's jammed in it, and what somebody's put up on posts.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Draw = require(Shared.Draw)
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)
local Harbour = require(script.Parent.Harbour)
local Stage = require(script.Parent.Stage)

local Landing = {}

local M = Enum.Material
local part = Build.part
local board, scrawl, stand, post = Stage.board, Stage.scrawl, Stage.stand, Stage.post
local at = Stage.at(Vector3.zero)
local SERIF, TYPED = Draw.SERIF, Draw.TYPED

local DECK = (Land :: any).QUAY :: number -- the top of the jetty
local GATE = (Land :: any).GATE :: number
local TAR, GREY, IRON, RUST = Color3.fromRGB(38, 35, 32), Color3.fromRGB(112, 107, 97), Color3.fromRGB(40, 41, 42), Color3.fromRGB(84, 56, 42)
local STONE, WEED, PAINT = Color3.fromRGB(86, 86, 80), Color3.fromRGB(46, 52, 41), Color3.fromRGB(150, 145, 126)
local OLD: { Color3 } = { Color3.fromRGB(116, 110, 99), Color3.fromRGB(104, 99, 90), Color3.fromRGB(124, 117, 105), Color3.fromRGB(95, 91, 84) }
-- the jetty: out from the bank, and then a head across the end of it for the ferry to lie along
local JETTY = { x0 = -66, x1 = -34, z0 = 1.5, z1 = 10.5, head0 = -36, head1 = -25, out0 = -11, out1 = 25 }
Landing.JETTY = JETTY
Landing.moor = Vector3.new(JETTY.head1, DECK, 7) -- the middle of the side of it you'd tie up to

local dull: Build.Look = { solid = false, shadow = false }
local function dress(size: Vector3, cf: CFrame, material: Enum.Material, color: Color3, o: Build.Look?): BasePart
	return part(Build.folders.Dress, size, cf, material, color, o)
end
local function shade(c: Color3, k: number): Color3
	return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
end
-- It isn't there till you're close (River, on everybody's own side of it)
local function looms(p: BasePart): BasePart
	CollectionService:AddTag(p, "Looms")
	return p
end
local function ground(x: number, z: number, up: number?): Vector3
	return Vector3.new(x, Land.height(x, z) + (up or 0), z)
end

-- The jetty -----------------------------------------------------------------------------------------------------------------

-- Boards across it, no two the same; and something to stand on
local function planks(x0: number, x1: number, z0: number, z1: number, along: boolean, seed: number)
	local long = if along then x1 - x0 else z1 - z0
	local n = math.max(1, math.round(long / 3.4))
	for i = 1, n do
		local a, b = Hash.at(seed, i, 1), Hash.at(seed, i, 2)
		local m = (i - 0.5) / n * long
		local size = if along then Vector3.new(long / n - 0.1, 0.34, z1 - z0 + (a - 0.5) * 0.4) else Vector3.new(x1 - x0 + (a - 0.5) * 0.4, 0.34, long / n - 0.1)
		local c = if along then Vector3.new(x0 + m, 0, (z0 + z1) / 2) else Vector3.new((x0 + x1) / 2, 0, z0 + m)
		dress(size, CFrame.new(c.X, DECK - 0.17 + (a - 0.5) * 0.05, c.Z) * CFrame.Angles(0, (b - 0.5) * 0.012, 0), M.WoodPlanks, shade(OLD[i % 4 + 1], 0.86 + 0.24 * b), { surface = "wood", name = "Jetty" })
	end
	Footing.deck(CFrame.new((x0 + x1) / 2, DECK - 0.17, (z0 + z1) / 2), Vector3.new(x1 - x0, 0.34, z1 - z0))
end

local function pile(x: number, z: number, up: number, seed: number)
	local lean = CFrame.Angles((Hash.at(seed, 1) - 0.5) * 0.06, 0, (Hash.at(seed, 2) - 0.5) * 0.06)
	local foot = Land.height(x, z) - 1.5
	local cf = CFrame.new(x, 0, z) * lean * CFrame.Angles(0, 0, math.pi / 2)
	dress(Vector3.new(up - foot, 1.15, 1.15), cf * CFrame.new((up + foot) / 2, 0, 0), M.Wood, shade(TAR, 1.25), { shape = "cylinder", surface = "wood", name = "Pile" })
	dress(Vector3.new(2.2, 1.3, 1.3), cf * CFrame.new(-0.6, 0, 0), M.Slate, shade(WEED, 0.8 + 0.3 * Hash.at(seed, 4)), { shape = "cylinder", solid = false, shadow = false })
	Footing.tree(Vector3.new(x, 0, z), 0.65)
end

local function jetty()
	local J = JETTY
	planks(J.x0, J.head0, J.z0, J.z1, true, 311)
	planks(J.head0, J.head1, J.out0, J.out1, false, 312)
	for i = 0, 4 do
		local x = -40 - i * 5.4
		for s = -1, 1, 2 do
			pile(x, 6 + s * 4.9, if (i + s) % 3 == 0 then DECK + 2.6 else DECK - 0.4, 320 + i * 2 + s)
		end
		dress(Vector3.new(0.7, 0.7, 9.4), CFrame.new(x, DECK - 0.9, 6), M.Wood, TAR, { solid = false })
	end
	for i, z in { J.out0 + 0.6, -2, 15, J.out1 - 0.6 } do
		for k, x in { J.head0 + 0.6, J.head1 - 0.5 } do
			pile(x, z, if (i + k) % 2 == 0 then DECK + 3 else DECK - 0.3, 340 + i * 2 + k)
		end
		dress(Vector3.new(J.head1 - J.head0, 0.7, 0.7), CFrame.new((J.head0 + J.head1) / 2, DECK - 0.9, z), M.Wood, TAR, { solid = false })
	end
	-- a timber along the face of it to take the knocks, and tyres on ropes
	dress(Vector3.new(0.6, 1.2, J.out1 - J.out0), CFrame.new(J.head1 + 0.2, DECK - 0.9, (J.out0 + J.out1) / 2), M.Wood, TAR, { surface = "wood", name = "Fender" })
	for i, z in { -7.6, 3, 12, 21 } do
		Build.prop("tyre", CFrame.new(J.head1 + 0.72, -0.1 + Hash.at(350, i) * 0.5, z) * CFrame.Angles(0, math.pi / 2, 0), 1.1)
		dress(Vector3.new(0.09, 2, 0.09), CFrame.new(J.head1 + 0.62, DECK - 0.4, z), M.Fabric, GREY, dull)
	end
	for i, z in { -8.4, 7, 22 } do
		stand("bollard", CFrame.new(J.head1 - 1.7, DECK, z) * CFrame.Angles(0, i, 0), 0.8, "")
	end
	-- a kerb down each side of the walk, where there's any left
	for _, r in { { -1, -63, -52 }, { -1, -47, -37 }, { 1, -63, -41 } } do
		dress(Vector3.new(r[3] - r[2], 0.5, 0.5), CFrame.new((r[2] + r[3]) / 2, DECK + 0.25, 6 + r[1] * 4.3), M.Wood, OLD[4], { surface = "wood" })
	end
	Nav.addLink(1, nil, { Vector3.new(J.x0 - 4, 0, 6), Vector3.new(J.x0 + 2, 0, 6), Vector3.new(J.head0 + 4, 0, 6), Vector3.new(J.head0 + 5.5, 0, 6) }, function(p: Vector3): boolean
		return p.Y > DECK - 3 and (if p.X > J.head0 then p.X < J.head1 and p.Z > J.out0 and p.Z < J.out1 else p.X > J.x0 - 1 and p.Z > J.z0 and p.Z < J.z1)
	end, nil, true)
	-- somebody still sees to the lamps
	Harbour.lamp(CFrame.new(J.head0 + 1.4, DECK, J.out0 + 1.6) * CFrame.Angles(0, -math.pi / 2, 0), 1.3, 8.4)
	Harbour.lamp(CFrame.new(-50, DECK, 9.9), 0, 8, 0.06)
	Harbour.lamp(CFrame.new(-69, Land.height(-69, 12.6), 12.6), 1.2, 9)
	-- what's been left on it
	stand("crate2", CFrame.new(J.head0 + 2.6, DECK, 20) * CFrame.Angles(0, 0.2, 0), 1)
	Build.furnish("barrel", CFrame.new(J.head0 + 2.4, DECK, 16.2), 1, true)
	Build.prop("coil", CFrame.new(J.head1 - 3.6, DECK, 19.4), 0.9)
	Build.prop("lifebuoy", CFrame.new(J.head0 + 1, DECK + 1.3, -2) * CFrame.Angles(0, math.pi / 2, 0), 1)
	local ladder = CFrame.new(J.head1, DECK, 15) * CFrame.Angles(0, -math.pi / 2, 0)
	Harbour.rungs(ladder, 6)
	Harbour.rungs(CFrame.new(-45, DECK, J.z1) * CFrame.Angles(0, math.pi, 0), 5)
end

-- What they were all told, at the head of it ----------------------------------------------------------------------------------
local function signs()
	local s = CFrame.new(ground(-71, -2.4)) * CFrame.Angles(0, -math.pi / 2 + 0.2, 0) -- looking back up the road at whoever's waiting
	for k = -1, 1, 2 do
		post(s * CFrame.new(k * 2.7, -0.4, 0), 0.36, 7.8)
	end
	board(s * CFrame.new(0, 5.7, 0.26), 6.2, 3.1, PAINT, "BOAT FOR THE COAST\n6 AM  TUESDAY\nONE CASE EACH", Color3.fromRGB(44, 38, 34), SERIF)
	dress(Vector3.new(5.6, 1.6, 0.16), s * CFrame.new(-0.1, 3.1, 0.26) * CFrame.Angles(0, 0, 0.03), M.WoodPlanks, OLD[2], dull)
	scrawl(s * CFrame.new(-0.1, 3.1, 0.38), 5.2, 1.4, "FORM ONE LINE", -2, "chalk")
	-- and for anybody coming the other way, on the end of the jetty
	local e = CFrame.new(JETTY.head1 - 0.8, DECK, -9.4) * CFrame.Angles(0, math.pi / 2, 0)
	post(e * CFrame.new(0, 0, 0), 0.4, 6.6)
	board(e * CFrame.new(0, 5.6, 0.3), 5.4, 1.5, Color3.fromRGB(30, 46, 39), "ELLERY LANDING", Color3.fromRGB(206, 198, 172), SERIF)
	board(e * CFrame.new(0, 4.1, 0.3) * CFrame.Angles(0, 0, -0.04), 4.2, 1, PAINT, "TIE UP. BE QUICK.", Color3.fromRGB(44, 38, 34), TYPED)
	-- which way's which
	local f = CFrame.new(ground(-84, -6.4)) * CFrame.Angles(0, 0.5, 0)
	post(f, 0.34, 7)
	for i, r in { { "WAITING ROOM", 0.35 }, { "LOCK", -0.5 }, { "FERRY SHED", 2.7 } } do
		board(f * CFrame.Angles(0, r[2] :: number, 0) * CFrame.new(1.5, 6.8 - i * 0.85, 0.2), 3.4, 0.7, PAINT, r[1] :: string, Color3.fromRGB(44, 38, 34), SERIF)
	end
end

-- The road, and what came down it and stopped ------------------------------------------------------------------------------------
local function road()
	stand("handtruck", at(-77, 15, 0, 30), 1)
	Build.furnish("box", at(-78.6, 17, 0, 12), 1, false, "luggage")
	Build.furnish("box", at(-76.6, 18.3, 0, 50), 1.1, false, "scrap")
	local function car(name: string, x: number, z: number, turn: number, tint: Color3?): BasePart
		local p = Build.furnish(name, at(x, z, 0.02, turn), 1, true)
		local low = math.cos(math.rad(turn)) ^ 2 > 0.5
		Nav.addBlock(CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn), 0), Vector3.new(p.Size.X, 6, p.Size.Z))
		if tint and low then
			p.Color = tint
		end
		return p
	end
	-- they'd all come as far as they could and walked the rest
	car("sedan1", -186, 25, 72)
	car("pickup", -212, 36, 96)
	car("sedan2", -238, 25, 80)
	car("bus", -272, 30, 66)
	board(at(-258.6, 41.4, 5.6, 66), 5, 1.2, PAINT, "ELLERY COUNTY SCHOOLS", Color3.fromRGB(44, 38, 34), SERIF)
	-- beyond that the hill's come down
	for i, r in { { "boulder1", -318, 4, 0.6 }, { "boulder2", -322, 16, 2.1 }, { "boulder3", -314, 24, 4 }, { "boulder1", -326, -6, 3.1 }, { "rubble", -309, 12, 1.3 } } do
		local p = Build.furnish(r[1] :: string, CFrame.new(ground(r[2] :: number, r[3] :: number, -0.8)) * CFrame.Angles(0, r[4] :: number, 0), 1 + 0.18 * (i % 3), true, "")
		Nav.addBlock(CFrame.new(p.Position), p.Size)
	end
	local s = at(-302, 20.6, 0, 92)
	post(s, 0.36, 6)
	board(s * CFrame.new(0, 5, 0.26), 4.6, 1.9, PAINT, "ROAD CLOSED\nUSE THE RIVER", Color3.fromRGB(44, 38, 34), SERIF)
	Stage.lines({ at(-96, 17, -1), at(-136, 12, -1), at(-176, 24, -1), at(-218, 46, -1), at(-262, 48, -1) })
	stand("bench", at(-118, 13.6, 0, 180), 1)
	stand("utility", at(-90.6, -19, 0, 20), 0.9, "")
end

-- Where they're stood: the first of them where the boards begin, and all the rest behind, back up the road; each with a case
Landing.line = {} :: { Vector3 }
do
	local on = Land.road
	local left = 15 -- (from the bank)
	for i = 1, #on - 1 do
		local a, b = on[i], on[i + 1]
		local long = ((b - a) * Vector3.new(1, 0, 1)).Magnitude
		while left < long and #Landing.line < 14 do
			local p = a:Lerp(b, left / long)
			local n = #Landing.line + 1
			local side = ((b - a) * Vector3.new(1, 0, 1)).Unit:Cross(Vector3.yAxis)
			p += side * (Hash.at(430, n) - 0.5) * 0.9
			table.insert(Landing.line, ground(p.X, p.Z))
			left += 5.6 + Hash.at(431, n) * 1.3
		end
		left -= long
	end
end
local function cases()
	for n, p in Landing.line do
		local before = Landing.line[n - 1] or p + Vector3.xAxis
		local way = ((before - p) * Vector3.new(1, 0, 1)).Unit
		local side = way:Cross(Vector3.yAxis) * (if n % 3 == 0 then -1 else 1)
		local at_ = p + side * (2.3 + 0.3 * Hash.at(432, n)) - way * 0.3
		Build.furnish(if n % 5 == 0 then "box" else "suitcase", CFrame.lookAlong(ground(at_.X, at_.Z), side) * CFrame.Angles(0, (Hash.at(433, n) - 0.5) * 0.6, 0), 0.9 + 0.2 * Hash.at(434, n), true, "luggage")
	end
end

-- Somebody had a camp up under the trees, and saw what there was to see from it -----------------------------------------------------
local function camp()
	local c = Vector3.new(-226, 0, 84)
	local function here(x: number, z: number, turn: number?): CFrame
		return at(c.X + x, c.Z + z, 0, turn)
	end
	stand("firepit", here(0, 0), 1, "")
	stand("cot", here(-6.4, -1, 12), 1)
	Build.prop("blanket", here(-3, 6.2, 70), 1)
	stand("crate2", here(3.6, 5.8, 40), 1)
	stand("stool", here(3.8, -1.4, 250), 1)
	Build.furnish("suitcase", here(-4.6, 4, 30), 1, true, "luggage")
	Build.prop("lantern", here(4, 1.8), 1.1)
	local b = here(1.4, -6.6, 0)
	post(b * CFrame.new(-1.7, 0, 0), 0.24, 3.8)
	post(b * CFrame.new(1.7, 0, 0), 0.24, 3.8)
	dress(Vector3.new(4, 2.3, 0.14), b * CFrame.new(0, 2.7, 0.2), M.WoodPlanks, OLD[1], dull)
	scrawl(b * CFrame.new(0, 2.7, 0.3), 3.8, 2.1, "9 DAYS. THEY HAVEN'T\nSAT DOWN ONCE.\nDON'T LET THEM SEE\nTHE BOAT GO", 1, "chalk")
end

-- The gate ------------------------------------------------------------------------------------------------------------------------
-- Two iron leaves between two piers of stone, as high as a house, and chained. Something's leant on it from above
local function gate()
	local z = GATE
	local x0, x1 = -50, 30
	for s, x in { x0 - 4, x1 + 4 } do
		local foot = -9
		for i = 0, 6 do
			local h = Hash.at(360 + s, i)
			local y = foot + 1.7 + i * 3.4
			dress(Vector3.new(12 - i * 0.3, 3.4, 9 - i * 0.3), CFrame.new(x + (h - 0.5) * 0.16, y, z), M.Cobblestone, if y < 1.4 then shade(WEED, 1 + 0.2 * h) else shade(STONE, 0.9 + 0.2 * h), { surface = "stone", name = "Pier" })
		end
		dress(Vector3.new(11.4, 0.8, 8.6), CFrame.new(x, foot + 24.1, z), M.Concrete, shade(STONE, 1.25), { surface = "stone" })
		Nav.addBlock(CFrame.new(x, 0, z), Vector3.new(12, 20, 9))
	end
	local wide = (x1 - x0) / 2
	local top = 11.6
	for s = -1, 1, 2 do
		local mid = (x0 + x1) / 2 + s * wide / 2
		-- (they don't quite meet: whatever it is has pushed the one of them)
		local leaf = CFrame.new(mid, 0, z + (if s > 0 then 0.9 else 0)) * CFrame.Angles(0, if s > 0 then -0.045 else 0, 0)
		for _, y in { -6.4, -1.2, 3.2, 7.4, top } do
			dress(Vector3.new(wide - 0.3, 0.8, 0.9), leaf * CFrame.new(0, y, 0), M.CorrodedMetal, shade(RUST, 0.8), { solid = false, surface = "metal" })
		end
		for i = 0, 13 do
			local x = -wide / 2 + 0.6 + i * (wide - 1.2) / 13
			local h = Hash.at(370 + s, i)
			dress(Vector3.new(0.42, top + 7 + (if i % 2 == 0 then 1.1 else 0.5), 0.42), leaf * CFrame.new(x, (top - 7) / 2 + 0.4, 0) * CFrame.Angles(0, 0, (h - 0.5) * 0.012), M.CorrodedMetal, shade(IRON, 0.9 + 0.5 * h), { solid = false, surface = "metal", shadow = i % 2 == 0 })
		end
		for k = 0, 1 do
			dress(Vector3.new(wide * 0.72, 0.6, 0.5), leaf * CFrame.new(0, 1 + k * 4.3, 0.3) * CFrame.Angles(0, 0, (if (k == 0) == (s > 0) then 1 else -1) * 0.25), M.CorrodedMetal, RUST, dull)
		end
		local block = dress(Vector3.new(wide, top + 10, 2), leaf * CFrame.new(0, (top - 8) / 2, 0), M.CorrodedMetal, Color3.new(), { clear = 1, shadow = false, name = "Gate", surface = "metal" })
		block:SetAttribute("Loud", true)
	end
	Nav.addBlock(CFrame.new((x0 + x1) / 2, 0, z), Vector3.new(x1 - x0, 20, 4))
	-- the chain on it, and more chain on that
	local c = CFrame.new((x0 + x1) / 2, 0, z + 1.3)
	for i = -7, 7 do
		for k = 0, 2 do
			dress(Vector3.new(0.62, 0.34, 0.2), c * CFrame.new(i * 0.5, 3.6 + k * 0.9 - 0.016 * (49 - i * i), 0.1) * CFrame.Angles(i % 2 * 1.5, 0, i * 0.03), M.Metal, shade(IRON, 1.3), dull)
		end
	end
	dress(Vector3.new(1.3, 1.5, 0.6), c * CFrame.new(0, 2.3, 0.3), M.Metal, Color3.fromRGB(110, 96, 58), { solid = false, name = "Padlock" })
	-- what's come down and been stopped by it, and the other way about
	for i, r in { { -34, 7, 0.2 }, { -18, 5.4, -0.3 }, { 6, 6.4, 0.5 }, { 19, 8, -0.15 } } do
		dress(Vector3.new(15 + i * 1.5, 1.7, 1.7), CFrame.new(r[1], 0.1, z - r[2]) * CFrame.Angles(0, r[3], 0.03 * i), M.Wood, shade(TAR, 1.5), { shape = "cylinder", solid = false })
	end
	-- the winch that worked it, and his board
	local w = CFrame.new(ground(-63, z + 14)) * CFrame.Angles(0, -math.pi / 2, 0)
	stand("winch", w, 1, "")
	local b = CFrame.new(ground(-66, z + 24)) * CFrame.Angles(0, -0.3, 0)
	for k = -1, 1, 2 do
		post(b * CFrame.new(k * 2.5, -0.4, 0), 0.36, 7)
	end
	board(b * CFrame.new(0, 5.2, 0.26), 5.8, 2.6, Color3.fromRGB(40, 48, 50), "ELLERY LOCK\nCLOSED TO ALL TRAFFIC\nBY ORDER", Color3.fromRGB(206, 198, 172), SERIF)
	scrawl(b * CFrame.new(0.2, 3.1, 0.3), 5, 1.2, "IT WANTS IT OPEN", 3)
	Harbour.lamp(CFrame.new(ground(-71, z + 20)) * CFrame.Angles(0, -math.pi / 2, 0), 1.2, 9)
	Stage.song(Vector3.new(-8, 2, z - 4), "TimberKnock", 21, "")
end

-- One of theirs that didn't get far ------------------------------------------------------------------------------------------------
local function bank()
	local s = CFrame.new(-58, 0.5, -92) * CFrame.Angles(0.06, 2.2, 0.35)
	stand("skiff", s, 1, "")
	Build.furnish("suitcase", CFrame.new(ground(-63.4, -88, 0.1)) * CFrame.Angles(0.2, 1, 1.3), 1, false, "luggage")
	Build.furnish("creel", at(-72, -60, 0, 30), 1, true)
	Build.furnish("fishbox", at(-71, -56.6, 0, 80), 1, true)
	stand("bench", at(-87, -44, 0, 270), 1)
	local b = at(-76.6, -112, 0, 290)
	post(b, 0.3, 5)
	board(b * CFrame.new(0, 4.2, 0.24), 3.2, 1.3, PAINT, "NO FISHING\nNO WADING", Color3.fromRGB(44, 38, 34), SERIF)
end

-- The river ------------------------------------------------------------------------------------------------------------------------

-- So far up it, and so far over from the middle (1's the landing's side), with which way it's going there
local function upriver(z: number, over: number): (Vector3, Vector3)
	local line = (Land :: any).river :: { Vector3 }
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		if a.Z >= z and b.Z < z then
			local way = (b - a).Unit
			return a:Lerp(b, (a.Z - z) / (a.Z - b.Z)) + Vector3.new(-1, 0, 0) * over, way
		end
	end
	return line[1], -Vector3.zAxis
end
Landing.upriver = upriver

-- What was on the banks before the banks moved. Each of them stands a way out from the middle, so there's always a road up past it
local SNAGS = { "snag1", "snag3", "snag2", "snag4", "snag5", "snag1", "snag4" }
local function drowned()
	local z = 1040
	local i = 0
	while z > 96 do
		i += 1
		local a, b, c = Hash.at(401, i, 1), Hash.at(401, i, 2), Hash.at(401, i, 3)
		local side = if i % 2 == 0 then 1 else -1
		local p = upriver(z, side * (15 + 21 * a))
		local low = Land.height(p.X, p.Z)
		if low < -1.2 then
			local name = SNAGS[i % #SNAGS + 1]
			local tall = Build.sizeOf(name).Y
			local cf = CFrame.new(p.X, math.max(low - 1, -2.6), p.Z) * CFrame.Angles((b - 0.5) * 0.34, c * 6.28, (c - 0.5) * 0.34)
			local tree = Build.prop(name, cf, if tall > 20 then 0.55 + 0.2 * b else 1 + 0.4 * b)
			tree.CanCollide, tree.CanQuery = false, false
			looms(tree)
			local wide = if tall > 20 then 1.9 else 2.8
			dress(Vector3.new(12, wide, wide), CFrame.new(p.X, 2, p.Z) * CFrame.Angles(0, 0, math.pi / 2), M.Wood, TAR, { shape = "cylinder", clear = 1, shadow = false, surface = "wood", name = "Snag" })
			Footing.tree(Vector3.new(p.X, 0, p.Z), wide / 2)
		end
		z -= 26 + 22 * b
	end
	-- and here and there half a raft of them, jammed against the bank
	for k, r in { { 930, 42 }, { 742, -40 }, { 585, 38 }, { 436, -39 }, { 300, 42 }, { 196, -38 } } do
		for n = 1, 3 do
			local p, way = upriver(r[1] - n * 2.6, r[2] + n * 1.3)
			local yaw = math.atan2(way.X, way.Z) + math.pi / 2 + (Hash.at(410, k, n) - 0.5) * 0.9
			looms(dress(Vector3.new(17 + 5 * Hash.at(411, k, n), 1.9, 1.9), CFrame.new(p.X, 0.15 + n * 0.3, p.Z) * CFrame.Angles(0, yaw, (Hash.at(412, k, n) - 0.5) * 0.12), M.Wood, shade(TAR, 1.35 + 0.3 * n), { shape = "cylinder", surface = "wood", name = "Jam" }))
		end
	end
end

-- What somebody's put up on posts, for whoever's coming. You see each of them about when you've forgotten the last
local SAID = {
	{ 1004, -23, "ELLERY  ½ MILE\nDEAD SLOW" }, { 818, 24, "KEEP RIGHT OF\nTHE TREES" }, { 640, -22, "IF THEY ARE STANDING\nLET THEM STAND" }, { 474, 21, "ELLERY  ¼ MILE\nSTOP YOUR ENGINE" }, { 330, -25, "NO ENGINE? GOOD" }, { 176, 24, "THEY COUNT\nTHE BOATS" },
}
local function posts()
	for i, r in SAID do
		local p, way = upriver(r[1] :: number, r[2] :: number)
		local foot = Land.height(p.X, p.Z)
		local cf = CFrame.lookAt(Vector3.new(p.X, 0, p.Z), Vector3.new(p.X, 0, p.Z) + way) * CFrame.Angles((Hash.at(420, i) - 0.5) * 0.1, 0, (Hash.at(421, i) - 0.5) * 0.14)
		looms(dress(Vector3.new(0.8, 8 - foot, 0.8), cf * CFrame.new(0, (8 + foot) / 2 - 0.6, 0), M.Wood, TAR, { surface = "wood", name = "Post" }))
		looms(dress(Vector3.new(0.84, 0.7, 0.84), cf * CFrame.new(0, 7.2, 0), M.Wood, Color3.fromRGB(186, 180, 160), dull))
		looms(board(cf * CFrame.new(0, 5.2, 0.5), 5.6, 2, PAINT, r[3] :: string, Color3.fromRGB(44, 38, 34), if i % 2 == 1 then SERIF else TYPED))
		Footing.tree(Vector3.new(p.X, 0, p.Z), 0.6)
		-- (a lantern on one, and another that somebody's been out to)
		if i == 1 or i == 4 or i == 6 then
			Stage.lantern(cf * CFrame.new(0, 7, 0.4), true)
		end
	end
end

-- Where there's a gull, if there is
Landing.perches = { high = { { -25.5, -9.4 }, { -35.4, 24.4 }, { -50, 1.1 }, { -102, -32 }, { -4, -182 }, { 34, -182 } }, low = {} :: { { number } } }

function Landing.raise(pause: () -> ())
	workspace:SetAttribute("Line", Landing.line[1])
	jetty()
	signs()
	road()
	cases()
	camp()
	pause()
	gate()
	bank()
	pause()
	drowned()
	posts()
	pause()
end

return Landing
