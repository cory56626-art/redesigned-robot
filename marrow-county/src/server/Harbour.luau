--!strict
-- What stands along the harbour: the wall it's built behind, the slipway, the pier and what people left standing on it,
-- the boats, and the street between the sheds. x runs east and z runs south, out to sea.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Draw = require(Shared.Draw)
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Plans = require(Shared.Plans)
local Shore = require(Shared.Shore)
local Slip = require(Shared.Slip)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)
local Stage = require(script.Parent.Stage)

local Harbour = {}

local M = Enum.Material
local part, words = Build.part, Build.words
local board, scrawl, stand, post = Stage.board, Stage.scrawl, Stage.stand, Stage.post
local at = Stage.at(Vector3.zero)
local ROAD, SERIF = Draw.ROAD, Draw.SERIF

local DECK = 7 -- how high the quay is, and the pier
local FACE = 301.2 -- how far out the wall is
local MUD = -4.2 -- where the bottoms of things are
local STONE, COPING, WEED = Color3.fromRGB(92, 90, 85), Color3.fromRGB(118, 115, 107), Color3.fromRGB(44, 50, 40)
local TAR, GREY, IRON, RUST = Color3.fromRGB(38, 35, 32), Color3.fromRGB(116, 110, 100), Color3.fromRGB(36, 37, 39), Color3.fromRGB(92, 56, 40)
local COLD = Color3.fromRGB(198, 228, 208) -- the harbour's own lamps
local PIER = { x = 478, z0 = 300, z1 = 432, wide = 10, head0 = 461, head1 = 495, out = 446 }
Harbour.PIER = PIER

local dull: Build.Look = { solid = false, shadow = false }

local function dress(size: Vector3, cf: CFrame, material: Enum.Material, color: Color3, o: Build.Look?): BasePart
	return part(Build.folders.Dress, size, cf, material, color, o)
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k))
end

-- An iron ladder down a wall. top: the edge it hangs from, looking out from the wall; deep: how far down it goes
local function rungs(top: CFrame, deep: number)
	for s = -1, 1, 2 do
		-- each side goes on up, and bends over on to the stone, so there's something to hold as you go over
		dress(Vector3.new(0.16, deep + 2.3, 0.16), top * CFrame.new(s * 0.78, (2.3 - deep) / 2, -0.5), M.CorrodedMetal, RUST, dull)
		dress(Vector3.new(0.16, 0.16, 1.5), top * CFrame.new(s * 0.78, 2.3, 0.17), M.CorrodedMetal, RUST, dull)
		dress(Vector3.new(0.16, 2.3, 0.16), top * CFrame.new(s * 0.78, 1.15, 0.84), M.CorrodedMetal, RUST, dull)
	end
	for i = 0, math.floor(deep / 1.1) do
		dress(Vector3.new(1.5, 0.14, 0.14), top * CFrame.new(0, -0.35 - i * 1.1, -0.5), M.CorrodedMetal, RUST, dull)
	end
	local use = dress(Vector3.new(2.2, deep + 1, 1.4), top * CFrame.new(0, -deep / 2, -0.5), M.Metal, RUST, { clear = 1, solid = false, shadow = false, name = "Ladder" })
	use:SetAttribute("Use", "ladder")
	use:SetAttribute("Top", (top * CFrame.new(0, 0, 1.9)).Position)
	use:SetAttribute("Edge", (top * CFrame.new(0, 0, -1.35)).Position)
	use:SetAttribute("Deep", deep)
	use:SetAttribute("Out", top.LookVector)
	CollectionService:AddTag(use, "Use")
end

Harbour.rungs = rungs

-- One of the harbour's lamps: a tarred post, an enamel shade, and a light like nothing that ever came out of the mains
local function lamp(cf: CFrame, lit: number, tall: number?, lean: number?)
	local h = tall or 9.4
	local p = cf * CFrame.Angles(0, 0, lean or 0)
	dress(Vector3.new(0.42, h, 0.42), p * CFrame.new(0, h / 2, 0), M.Wood, TAR, { surface = "wood" })
	Footing.tree(cf.Position, 0.4)
	dress(Vector3.new(0.12, 0.12, 2.3), p * CFrame.new(0, h - 0.5, -1), M.Metal, IRON, dull)
	dress(Vector3.new(0.1, 0.1, 1.5), p * CFrame.new(0, h - 1, -0.55) * CFrame.Angles(0.8, 0, 0), M.Metal, IRON, dull)
	local head = p * CFrame.new(0, h - 0.75, -2) * CFrame.Angles(0, 0, math.pi / 2)
	dress(Vector3.new(0.3, 1.7, 1.7), head, M.Metal, Color3.fromRGB(52, 70, 60), { shape = "cylinder", solid = false })
	dress(Vector3.new(0.42, 0.7, 0.7), head * CFrame.new(0.28, 0, 0), M.Metal, IRON, { shape = "cylinder", solid = false, shadow = false })
	if lit > 0 then
		local bulb = dress(Vector3.one * 0.62, head * CFrame.new(-0.24, 0, 0), M.Neon, COLD, { shape = "ball", solid = false, shadow = false, name = "Bulb" })
		Stage.glow(bulb, COLD, 38, lit)
	end
end
Harbour.lamp = lamp

-- The wall ----------------------------------------------------------------------------------------------------------------

-- From one place to another, with its face on the right as you go. In lengths, each its own shade: dry stone at the top,
-- and black with weed as far up as the tide comes. top: how high it is, where there's something standing on it
local function wall(x0: number, z0: number, x1: number, z1: number, top: number?)
	local from, to = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
	local way = (to - from).Unit
	local face = CFrame.fromMatrix(from, way, Vector3.yAxis)
	local whole = (to - from).Magnitude
	local n = math.max(1, math.round(whole / 13))
	local long = whole / n
	local up = top or DECK
	for i = 1, n do
		local at_ = face * CFrame.new((i - 0.5) * long, 0, 0)
		local a, b = Hash.at(131, math.floor(at_.X + at_.Z * 3), 1), Hash.at(131, math.floor(at_.X + at_.Z * 3), 2)
		dress(Vector3.new(long, up - 3, 1.7), at_ * CFrame.new(0, (up + 3) / 2, -0.85 + (a - 0.5) * 0.12), M.Cobblestone, shade(STONE, 0.88 + 0.24 * b), { surface = "stone", name = "Quay" })
		dress(Vector3.new(long, 3.1 - MUD, 1.8), at_ * CFrame.new(0, (3.1 + MUD) / 2, -0.82 + (a - 0.5) * 0.12), M.Cobblestone, shade(WEED, 0.85 + 0.3 * a), { surface = "stone", name = "Quay" })
		if not top then
			dress(Vector3.new(long - 0.09, 0.55, 2.3), at_ * CFrame.new(0, up + 0.06 + (b - 0.5) * 0.06, -1.05), M.Concrete, shade(COPING, 0.9 + 0.2 * a), { surface = "stone", name = "Coping" })
		end
	end
	if not top then
		Footing.deck(face * CFrame.new(whole / 2, up, -1.05), Vector3.new(whole, 0.6, 2.4))
	end
end

local function flags(x0: number, z0: number, x1: number, z1: number, step: number)
	Stage.pave(Vector3.new(0, 6.6, 0), x0, z0, x1, z1, 0.4, step, Color3.fromRGB(99, 97, 91))
end

-- nothing walks off it that knows it's there
local function edge(x0: number, x1: number)
	Nav.addEdge(CFrame.new((x0 + x1) / 2, DECK, FACE - 0.4), Vector3.new(x1 - x0, 2, 1.4))
end

-- a timber to take the knocks, a tyre on a rope, a bollard to tie up to
local function furniture()
	for i = 0, 11 do
		local x = 431 + i * 12.4
		if math.abs(x - PIER.x) > 8 and x < 563 and i ~= 1 then
			local h = Hash.at(140, i)
			dress(Vector3.new(0.9, 9.6, 0.8), CFrame.new(x, 2.2, FACE + 0.4) * CFrame.Angles(0, 0, (h - 0.5) * 0.05), M.Wood, TAR, { surface = "wood" })
			if h > 0.35 then
				local y = 4.4 + h
				Build.prop("tyre", CFrame.new(x + 4.4, y, FACE + 0.36), 1.15)
				dress(Vector3.new(0.09, DECK - y + 0.6, 0.09), CFrame.new(x + 4.4, (DECK + y + 1.6) / 2, FACE + 0.3), M.Fabric, GREY, dull)
			end
		end
	end
	for i, x in { 446, 465, 491, 517, 540, 560 } do
		stand("bollard", CFrame.new(x, DECK + 0.3, FACE - 1.9) * CFrame.Angles(0, i * 1.3, 0), 0.82, "")
	end
	rungs(CFrame.new(467, DECK + 0.3, FACE) * CFrame.Angles(0, math.pi, 0), 9.4)
	rungs(CFrame.new(528, DECK + 0.3, FACE) * CFrame.Angles(0, math.pi, 0), 9.4)
	rungs(CFrame.new(562, DECK + 0.3, FACE) * CFrame.Angles(0, math.pi, 0), 9.4)
end

-- Stone steps down the outside of it, to where the skiffs used to tie up
local function steps()
	local x0, z = 420.4, FACE + 2.3
	local function block(x: number, long: number, top: number, i: number)
		local wet = top < 3.2
		local p = dress(Vector3.new(long, top - MUD, 4.6), CFrame.new(x, (top + MUD) / 2, z), M.Cobblestone, if wet then shade(WEED, 1 + 0.25 * Hash.at(150, i)) else shade(STONE, 0.95 + 0.2 * Hash.at(150, i)), { surface = "stone", name = "Steps", shadow = i % 3 == 0 })
		Footing.deck(p.CFrame, p.Size)
	end
	block(x0 + 3, 6.4, DECK, 0)
	for i = 1, 14 do
		block(x0 + 6.2 + (i - 0.5) * 1.08, 1.09, DECK - i * 0.6, i)
	end
	-- the side you can fall off
	Nav.addEdge(CFrame.new(x0 + 9, 4, z + 2.5), Vector3.new(18.4, 2, 0.4))
	for _, x in { x0 + 0.6, x0 + 5.8 } do
		post(CFrame.new(x, DECK, z + 2), 0.34, 3.2, M.Metal, IRON)
	end
	local pole = CFrame.new(x0 + 5.8, DECK, z + 2)
	Build.prop("lifebuoy", pole * CFrame.new(0, 1.2, 0.3), 1)
	-- and how high the sea is, painted on it. The numbers are feet, once
	local gauge = CFrame.new(x0 + 8.4, 0, FACE + 0.14)
	dress(Vector3.new(1.1, 9.4, 0.16), gauge * CFrame.new(0, 1.9, 0), M.WoodPlanks, Color3.fromRGB(176, 171, 152), { solid = false })
	for k = -2, 6 do
		local ink = if k % 2 == 0 then Color3.fromRGB(38, 36, 33) else Color3.fromRGB(112, 34, 28)
		dress(Vector3.new(0.6, 0.12, 0.04), gauge * CFrame.new(-0.24, k, 0.1), M.SmoothPlastic, ink, dull)
		local n = dress(Vector3.new(0.6, 0.72, 0.02), gauge * CFrame.new(0.2, k + 0.46, 0.1), M.SmoothPlastic, Color3.new(), { clear = 1, solid = false, shadow = false })
		words(n, Enum.NormalId.Back, tostring((k + 2) * 2), { font = ROAD, color = ink, clear = 0.05, px = 60, far = 60 })
	end
end

-- Down which they came out of the shed, and up which nothing's come since
local function slipway()
	local a, b = Vector3.new(402, 7, 295), Vector3.new(402, -1.55, 348.5)
	local run = CFrame.lookAt((a + b) / 2, b)
	local long = (b - a).Magnitude
	for i = 1, 9 do
		local h = Hash.at(160, i)
		local s = dress(Vector3.new(13.6, 0.7, long / 9 - 0.08), run * CFrame.new((h - 0.5) * 0.2, -0.28 + (h - 0.5) * 0.08, long / 2 - (i - 0.5) * long / 9), M.Concrete, if i > 4 then shade(WEED, 1.35 + 0.2 * h) else shade(STONE, 0.9 + 0.2 * h), { surface = "stone", name = "Slip" })
		Footing.deck(s.CFrame, s.Size)
	end
	for s = -1, 1, 2 do
		dress(Vector3.new(0.28, 0.3, long + 16), run * CFrame.new(s * 2.5, 0.2, -3), M.CorrodedMetal, RUST, dull)
		-- its walls, going down with it
		for i = 1, 4 do
			local h = Hash.at(161, i, s + 2)
			dress(Vector3.new(1.5, 6, 10.3), run * CFrame.new(s * -7.7, -2.15 + h * 0.08, long / 2 - 6.4 - (i - 1) * 10.4), M.Cobblestone, if i > 2 then shade(WEED, 1.1 + 0.25 * h) else shade(STONE, 0.8 + 0.2 * h), { surface = "stone" })
		end
		Nav.addEdge(CFrame.new(402 + s * 7.8, 4, 314), Vector3.new(1.4, 2, 36))
	end
	for i = 0, 5 do
		dress(Vector3.new(6.6, 0.34, 0.7), run * CFrame.new(0, 0.06, long / 2 - 3 - i * 8), M.Wood, TAR, { solid = false, shadow = false })
	end
	-- the winch she'd be drawn up with, and the wire paid out and gone
	local winch = at(402, 293.4, 0.1, 180)
	stand("winch", winch * CFrame.new(-8.6, 0, -1.4), 1, "")
end

-- The pier ----------------------------------------------------------------------------------------------------------------

local OLD: { Color3 } = { Color3.fromRGB(122, 115, 104), Color3.fromRGB(110, 104, 94), Color3.fromRGB(131, 124, 111), Color3.fromRGB(100, 95, 87) }

-- Boards across something, in lengths, no two the same
local function planks(x0: number, x1: number, z0: number, z1: number, step: number, seed: number)
	local n = math.max(1, math.round((z1 - z0) / step))
	local long = (z1 - z0) / n
	for i = 1, n do
		local a, b = Hash.at(seed, i, 1), Hash.at(seed, i, 2)
		dress(Vector3.new(x1 - x0 + (a - 0.5) * 0.4, 0.34, long - 0.1), CFrame.new((x0 + x1) / 2 + (b - 0.5) * 0.16, DECK - 0.17 + (a - 0.5) * 0.05, z0 + (i - 0.5) * long) * CFrame.Angles(0, (b - 0.5) * 0.012, 0), M.WoodPlanks, OLD[1 + math.floor(b * 4) % 4], { surface = "pier", name = "Pier", shadow = i % 2 == 0 })
	end
	Footing.deck(CFrame.new((x0 + x1) / 2, DECK - 0.17, (z0 + z1) / 2), Vector3.new(x1 - x0, 0.34, z1 - z0))
end

local function pile(x: number, z: number, up: number, seed: number)
	local lean = CFrame.Angles((Hash.at(seed, 1) - 0.5) * 0.05, 0, (Hash.at(seed, 2) - 0.5) * 0.05)
	local cf = CFrame.new(x, 0, z) * lean * CFrame.Angles(0, 0, math.pi / 2)
	dress(Vector3.new(up + 5, 1.15, 1.15), cf * CFrame.new((up - 5) / 2, 0, 0), M.Wood, shade(TAR, 1.25), { shape = "cylinder", surface = "wood", name = "Pile" })
	dress(Vector3.new(7.6, 1.34, 1.34), cf * CFrame.new(-1.3 + Hash.at(seed, 3) * 0.5, 0, 0), M.Slate, shade(WEED, 0.8 + 0.3 * Hash.at(seed, 4)), { shape = "cylinder", solid = false, shadow = false })
	Footing.tree(Vector3.new(x, 0, z), 0.65)
end

local function pier()
	local x0, x1 = PIER.x - PIER.wide / 2, PIER.x + PIER.wide / 2
	-- some of it went in the winter: most of the east side, for a couple of strides
	local h0, h1 = 386, 393.4
	planks(x0, x1, PIER.z0, h0, 4.4, 171)
	planks(x0, PIER.x + 0.4, h0, h1, 3.7, 172)
	planks(x1 - 1.1, x1, h0, h1, 7.4, 173)
	planks(x0, x1, h1, PIER.z1, 4.4, 174)
	planks(PIER.head0, PIER.head1, PIER.z1, PIER.out, 4.7, 175)
	for i = 1, 4 do
		-- what's left of what's gone
		local h = Hash.at(176, i)
		dress(Vector3.new(1.2 + h * 1.5, 0.3, 0.8), CFrame.new(PIER.x + 1 + h * 0.6, DECK - 0.26, h0 + i * 1.5) * CFrame.Angles(0, (h - 0.5) * 0.3, -0.12 - h * 0.2), M.WoodPlanks, OLD[i], dull)
	end
	-- what holds it up
	for i = 0, 11 do
		local z = PIER.z0 + 6 + i * 11.2
		for s = -1, 1, 2 do
			pile(PIER.x + s * 4.4, z, if (i + s) % 3 == 0 then DECK + 1.5 else DECK - 0.4, 180 + i * 2 + s)
		end
		dress(Vector3.new(10.4, 0.7, 0.7), CFrame.new(PIER.x, DECK - 1.25, z), M.Wood, TAR, { solid = false })
		for s = -1, 1, 2 do
			dress(Vector3.new(10.9, 0.4, 0.3), CFrame.new(PIER.x, 2.4, z + s * 0.5) * CFrame.Angles(0, 0, s * 0.72), M.Wood, shade(TAR, 0.8), dull)
		end
	end
	for _, x in { PIER.x - 4.2, PIER.x, PIER.x + 4.2 } do
		dress(Vector3.new(0.6, 0.8, PIER.z1 - PIER.z0), CFrame.new(x, DECK - 0.72, (PIER.z0 + PIER.z1) / 2), M.Wood, TAR, { solid = false })
	end
	for i, x in { PIER.head0 + 1.4, PIER.x - 9, PIER.x, PIER.x + 9, PIER.head1 - 1.4 } do
		for k, z in { PIER.z1 + 1, PIER.out - 1.2 } do
			pile(x, z, if (i + k) % 2 == 0 then DECK + 1.6 else DECK - 0.4, 220 + i * 3 + k)
		end
	end
	for _, z in { PIER.z1 + 0.6, (PIER.z1 + PIER.out) / 2, PIER.out - 0.6 } do
		dress(Vector3.new(PIER.head1 - PIER.head0, 0.8, 0.6), CFrame.new((PIER.head0 + PIER.head1) / 2, DECK - 0.72, z), M.Wood, TAR, { solid = false })
	end
	-- a kerb down each side, where there's any left
	for _, r in { { -1, 303, 352 }, { -1, 358, 432 }, { 1, 303, 330 }, { 1, 335, 384 }, { 1, 396, 432 } } do
		dress(Vector3.new(0.6, 0.55, r[3] - r[2]), CFrame.new(PIER.x + r[1] * 4.75, DECK + 0.27, (r[2] + r[3]) / 2), M.Wood, OLD[4], { surface = "wood" })
	end
	Nav.addLink(4, nil, { Vector3.new(PIER.x, 0, 296), Vector3.new(PIER.x, 0, h0 - 2), Vector3.new(PIER.x - 2.6, 0, h0 + 0.6), Vector3.new(PIER.x - 2.6, 0, h1 - 0.6), Vector3.new(PIER.x, 0, h1 + 2), Vector3.new(PIER.x, 0, PIER.z1 + 6) }, function(p: Vector3): boolean
		return p.Y > DECK - 3 and p.Z > PIER.z0 - 1 and p.Z < PIER.out and (if p.Z > PIER.z1 then p.X > PIER.head0 and p.X < PIER.head1 else math.abs(p.X - PIER.x) < PIER.wide / 2)
	end, nil, true)

	lamp(CFrame.new(PIER.x - 4.5, DECK, 326) * CFrame.Angles(0, -math.pi / 2, 0), 1.3, 8.6)
	lamp(CFrame.new(PIER.x - 4.5, DECK, 370) * CFrame.Angles(0, -math.pi / 2, 0), 0, 8.6, 0.07)
	lamp(CFrame.new(PIER.x - 4.5, DECK, 412) * CFrame.Angles(0, -math.pi / 2, 0), 1.3, 8.6, -0.04)
	lamp(CFrame.new(PIER.head1 - 1.2, DECK, PIER.out - 1.4), 1.4, 9)
	for i, x in { PIER.head0 + 4, PIER.x - 3, PIER.x + 7, PIER.head1 - 4 } do
		stand("bollard", CFrame.new(x, DECK, PIER.out - 1.6) * CFrame.Angles(0, i, 0), 0.78, "")
	end
	rungs(CFrame.new(PIER.x - 5, DECK, 352 + 3) * CFrame.Angles(0, math.pi / 2, 0), 9.2)
	rungs(CFrame.new(PIER.head0, DECK, 443) * CFrame.Angles(0, math.pi / 2, 0), 9.6)
	rungs(CFrame.new(PIER.x + 1.6, DECK, PIER.out) * CFrame.Angles(0, math.pi, 0), 3.6)
end

-- They'd been told there'd be a boat
local function queue()
	local n = 0
	for z = 311, 428, 7.6 do
		n += 1
		local a, b = Hash.at(190, n, 1), Hash.at(190, n, 2)
		if z < 382 or z > 397 then
			local cf = CFrame.new(PIER.x + 2.9 + a * 0.9, DECK, z + (b - 0.5) * 2) * CFrame.Angles(0, math.pi / 2 + (a - 0.5) * 0.9, 0)
			if n == 6 then
				stand("wheelchair", cf * CFrame.Angles(0, math.pi / 2, 0), 1, "")
			elseif n % 5 == 3 then
				Build.furnish("suitcase", cf * CFrame.new(0, 0.42, 0) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, -0.95, 0), 0.94, false, "luggage")
			else
				Build.furnish("suitcase", cf, 0.88 + b * 0.22, true, "luggage")
			end
			if b > 0.72 then
				Build.furnish("box", cf * CFrame.new(0.4, 0, 2.1) * CFrame.Angles(0, a * 3, 0), 0.8, false, "scrap")
			end
		end
	end
	-- two of them went over the side
	Build.furnish("suitcase", at(484.6, 351, 0.1, 40) * CFrame.Angles(0.3, 0, 1.2), 1, false, "luggage")
	Build.furnish("suitcase", at(486.4, 392, -0.3, 200) * CFrame.Angles(-0.2, 0, 0.4), 0.92, false, "luggage")
	Build.furnish("chair2", CFrame.new(PIER.x + 7, DECK, 438) * CFrame.Angles(0, math.pi - 0.2, 0), 1, true)
	Build.furnish("chair2", CFrame.new(PIER.x + 9.6, DECK, 438.6) * CFrame.Angles(0, math.pi + 0.3, 0), 1, true)
	Build.furnish("suitcase", CFrame.new(PIER.x + 12, DECK, 438.4) * CFrame.Angles(0, 0.4, 0), 1, true, "luggage")

	-- what they'd been told, at the head of it
	local s = CFrame.new(PIER.x + 6.6, DECK, 298.4) * CFrame.Angles(0, math.pi - 0.16, 0)
	for k = -1, 1, 2 do
		post(s * CFrame.new(k * 2.5, 0, 0), 0.34, 7.2)
	end
	board(s * CFrame.new(0, 5.4, 0.26), 5.8, 3, Color3.fromRGB(150, 145, 126), "BOAT FOR ELLERY\n6 AM  TUESDAY\nONE CASE EACH", Color3.fromRGB(44, 38, 34), SERIF)
	dress(Vector3.new(3.6, 0.16, 0.03), s * CFrame.new(0.9, 5.36, 0.36) * CFrame.Angles(0, 0, 0.06), M.SmoothPlastic, Color3.fromRGB(52, 40, 34), dull)
	dress(Vector3.new(5.5, 1.7, 0.16), s * CFrame.new(0.1, 2.9, 0.26) * CFrame.Angles(0, 0, -0.03), M.WoodPlanks, OLD[3], dull)
	scrawl(s * CFrame.new(0.1, 2.9, 0.38), 5.2, 1.5, "WEDS  THURS  FRI", 2, "chalk")
	dress(Vector3.new(3.1, 0.13, 0.03), s * CFrame.new(-0.8, 2.92, 0.4) * CFrame.Angles(0, 0, -0.05), M.SmoothPlastic, Color3.fromRGB(214, 211, 198), dull)
	-- and what somebody worked out afterwards
	local p = CFrame.new(PIER.x - 4.6, DECK, 304.4) * CFrame.Angles(0, math.pi, 0)
	scrawl(CFrame.new(PIER.x, DECK + 0.03, 306) * CFrame.Angles(-math.pi / 2, 0, math.pi) , 7.6, 3, "IT RINGS\nSTEP ON THE WAVES", 2)
	Build.prop("lifebuoy", p * CFrame.new(0, 2.2, 0), 1)
	post(p * CFrame.new(0, 0, -0.24), 0.4, 4.6)

	-- the bait hut
	local hut = CFrame.new(PIER.head0 + 5.4, DECK, 437.4)
	local boards, tin = Color3.fromRGB(74, 88, 84), Color3.fromRGB(98, 78, 64)
	dress(Vector3.new(8, 7.4, 7), hut * CFrame.new(0, 3.7, 0), M.WoodPlanks, boards, { surface = "wood", loss = 22, name = "Solid", outside = true })
	for k = -1, 1, 2 do
		dress(Vector3.new(9, 0.2, 4.4), hut * CFrame.new(0, 8.2, k * 1.95) * CFrame.Angles(k * 0.42, 0, 0), M.CorrodedMetal, tin, { solid = false })
		dress(Vector3.new(0.3, 1.8, 3.5), hut * CFrame.new(0, 8.1, k * 1.75) * (if k < 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)), M.WoodPlanks, boards, { shape = "wedge", solid = false, shadow = false })
	end
	Footing.block(hut, Vector3.new(8, 7, 7))
	local front = hut * CFrame.new(4.02, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	dress(Vector3.new(4.4, 2.6, 0.1), front * CFrame.new(0, 4.6, 0.02), M.SmoothPlastic, Color3.fromRGB(12, 13, 14), { solid = false, shadow = false, finish = "Glaze" })
	dress(Vector3.new(5, 0.22, 1.1), front * CFrame.new(0, 3.2, 0.5), M.Wood, GREY, { solid = false })
	for i = 1, 3 do
		dress(Vector3.new(5.4, 0.8, 0.14), front * CFrame.new(0.1, 3.4 + i * 0.86, 0.16) * CFrame.Angles(0, 0, (Hash.at(191, i) - 0.5) * 0.16), M.WoodPlanks, OLD[i], dull)
	end
	board(front * CFrame.new(0, 6.9, 0.2), 5.4, 1.1, Color3.fromRGB(150, 145, 126), "BAIT  ·  ICE  ·  WORMS", Color3.fromRGB(56, 44, 36), ROAD)
	stand("creels", CFrame.new(PIER.head0 + 9, DECK, 444.2 - 2) * CFrame.new(2, 0, -8.2), 0.72, "")
	Build.furnish("floats", front * CFrame.new(-2.9, 2.6, 0.7), 0.9, false)
	Build.furnish("fishbox", CFrame.new(PIER.head1 - 5, DECK, 434.6) * CFrame.Angles(0, 0.4, 0), 1.5, true, "")
	Build.furnish("fishbox", CFrame.new(PIER.head1 - 5.2, DECK + 1.2, 434.5) * CFrame.Angles(0, 0.7, 0), 1.5, false)
	Build.furnish("net1", CFrame.new(PIER.head1 - 5, DECK, 440) * CFrame.Angles(0, 1.1, 0), 0.84, true)
end

-- The boats ---------------------------------------------------------------------------------------------------------------

-- Says how something sits in the water: how far the middle of it is above the sea, how low it can go before it's on the
-- bottom, how far it rolls, which way it lies when it's dry, and what it sounds
local function afloat(m: PVInstance, draft: number, rest: number, much: number, lie: number?, song: string?)
	m:SetAttribute("Draft", draft)
	m:SetAttribute("Rest", rest)
	m:SetAttribute("Much", much)
	m:SetAttribute("Lie", lie or 0)
	m:SetAttribute("Song", song or "")
	CollectionService:AddTag(m, "Floats")
end

-- The Annie Gale, or one like her. cf is where the waterline would be, bow away. What you can stand on is plain boxes
local function trawler(cf: CFrame, name: string): Model
	local m = Instance.new("Model")
	m.Name = "Trawler"
	m.WorldPivot = cf
	Build.prop("trawler", cf * CFrame.new(0, -4.2, -0.8), 1, m)
	local function box(size: Vector3, x: number, y: number, z: number, surface: string?, turned: CFrame?)
		part(m, size, cf * CFrame.new(x, y, z) * (turned or CFrame.identity), M.Wood, TAR, { clear = 1, shadow = false, name = "Block", surface = surface or "wood" })
	end
	box(Vector3.new(10.4, 5.6, 31), 0, -0.9, 3.6, "pier")
	box(Vector3.new(6.4, 7.6, 8), 0, 0.4, -14.6)
	box(Vector3.new(9.2, 5.4, 6.4), 0, 0.7, -9)
	for s = -1, 1, 2 do
		box(Vector3.new(0.4, 2.1, 25), s * 5.3, 2.7, 6.6)
		box(Vector3.new(0.5, 7, 0.5), s * 3.6, 5.4, 17)
	end
	box(Vector3.new(9.6, 2.4, 0.5), 0, 2.9, 18.8)
	box(Vector3.new(6.5, 7, 6.3), 0, 5.4, -3.3)
	box(Vector3.new(3.8, 1.9, 1.7), 0, 2.8, 3, "metal")
	box(Vector3.new(0.7, 14, 0.7), 0, 8.8, 1.2)
	local hatch = part(m, Vector3.new(4.5, 0.9, 3.9), cf * CFrame.new(0, 2.3, 7.4), M.Wood, TAR, { clear = 1, shadow = false, name = "Hatch", surface = "wood" })
	hatch:SetAttribute("Use", "search")
	hatch:SetAttribute("Pool", "hold")
	CollectionService:AddTag(hatch, "Use")
	-- whose she was
	for s = -1, 1, 2 do
		local plate = part(m, Vector3.new(5, 0.9, 0.05), cf * CFrame.new(s * 4.1, 4.15, -12.4) * CFrame.Angles(0, s * (math.pi / 2 + 0.34), s * 0.12), M.Wood, TAR, { clear = 1, solid = false, shadow = false, name = "Words" })
		words(plate, Enum.NormalId.Back, name, { font = SERIF, color = Color3.fromRGB(178, 170, 142), clear = 0.08, px = 40, far = 120 })
	end
	local stern = part(m, Vector3.new(6, 1.7, 0.05), cf * CFrame.new(0, 2.3, 19.2), M.Wood, TAR, { clear = 1, solid = false, shadow = false, name = "Words" })
	words(stern, Enum.NormalId.Back, name .. "\nMARROW", { font = SERIF, color = Color3.fromRGB(178, 170, 142), clear = 0.08, px = 40, far = 120 })
	m.Parent = Build.folders.Dress
	return m
end

-- a rope from something that stays where it is to something that doesn't
local function rope(from: Vector3, to: Instance, there: Vector3, slack: number)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent = workspace.Terrain
	a.WorldCFrame = CFrame.fromMatrix(from, Vector3.new(0, -1, 0), Vector3.xAxis)
	b.Parent = to
	b.WorldCFrame = CFrame.fromMatrix(there, Vector3.yAxis, Vector3.xAxis)
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1 = a, b
	line.Width0, line.Width1, line.FaceCamera, line.Segments = 0.15, 0.15, true, 10
	line.CurveSize0, line.CurveSize1 = slack, slack
	line.Color, line.LightInfluence, line.Transparency = ColorSequence.new(Color3.fromRGB(96, 86, 68)), 1, NumberSequence.new(0)
	line.Parent = to
end

local function boats()
	-- she never went. High water puts her deck a step below the pier; low water lays her over against it
	local cf = CFrame.new(481, 1.7, 452.6) * CFrame.Angles(0, math.pi / 2, 0)
	local annie = trawler(cf, "ANNIE GALE")
	afloat(annie, 0, 1.75, 0.02, -0.075, "HullKnock")
	Footing.raft(cf * CFrame.new(0, 0, 3.6), Vector3.new(10.4, 1, 31), 1.9, 0, 1.75)
	local hull = annie:FindFirstChild("trawler") :: BasePart
	rope(Vector3.new(PIER.head0 + 4, DECK + 1.5, PIER.out - 1.6), hull, (cf * CFrame.new(-2.4, 4.6, -14.5)).Position, 1.6)
	rope(Vector3.new(PIER.head1 - 4, DECK + 1.5, PIER.out - 1.6), hull, (cf * CFrame.new(-4.6, 3.8, 15)).Position, 1.4)
	rope(Vector3.new(PIER.x + 7, DECK + 1.5, PIER.out - 1.6), hull, (cf * CFrame.new(-5.2, 3.7, 1.5)).Position, 0.8)
	-- the one that did. She got as far as the flats
	local gone = CFrame.new(577, -0.6, 402) * CFrame.Angles(0, -2.3, 0) * CFrame.Angles(0.05, 0, 0.44)
	trawler(gone, "PROVIDENCE")
	Footing.block(CFrame.new(577, 0, 402) * CFrame.Angles(0, -2.3, 0), Vector3.new(11, 8, 36))
	Nav.addBlock(CFrame.new(577, 0, 402) * CFrame.Angles(0, -2.3, 0), Vector3.new(11, 8, 36))
	-- and one that went a long time before any of this
	local ribs = at(424, 398, -1.1, 34)
	Build.prop("wreck", ribs * CFrame.Angles(0.04, 0, -0.1), 1).CanQuery = true
	Footing.block(ribs, Vector3.new(3, 3, 26))

	-- what the rest of them rowed in
	for i, b in { { 447, 311.4, 78, "skiff" }, { 468.4, 341, 8, "skiff2" }, { 531, 309.6, 96, "skiff" } } do
		local x, z = b[1] :: number, b[2] :: number
		local m = Instance.new("Model")
		m.Name = "Skiff"
		local floor = Land.height(x, z)
		local w = CFrame.new(x, floor + 0.85, z) * CFrame.Angles(0, math.rad(b[3] :: number), 0)
		m.WorldPivot = w
		Build.prop(b[4] :: string, w * CFrame.new(0, -0.75, 0), 1, m)
		part(m, Vector3.new(3.6, 1.1, 9.6), w * CFrame.new(0, 0, 0.4), M.Wood, TAR, { clear = 1, shadow = false, name = "Block", surface = "wood" })
		m.Parent = Build.folders.Dress
		afloat(m, 0, floor + 0.78, 0.05, if i == 2 then 0.2 else -0.16, "")
		if i == 1 then
			rope(Vector3.new(446, DECK + 1.4, FACE - 1.9), m:FindFirstChild("skiff") :: Instance, (w * CFrame.new(0, 1.4, -6.2)).Position, 2)
		elseif i == 2 then
			rope(Vector3.new(PIER.x - 4.6, DECK + 0.4, 338), m:FindFirstChild("skiff2") :: Instance, (w * CFrame.new(0, 1.4, -6.2)).Position, 1.6)
		end
	end
	-- turned over on the beach, for the winter
	local dry = at(377, 293, 2.5, 24) * CFrame.Angles(0, 0, math.pi - 0.06)
	local over = Build.prop("skiff2", dry, 1)
	over.CanCollide, over.CanQuery = true, true
	over:SetAttribute("Surface", "wood")
	Footing.block(over.CFrame, Vector3.new(4.6, 3, 12.6))

	-- out in the mouth of the bay, where the water never leaves it
	local spot = CFrame.new(446, 0, 548)
	local buoy = Build.prop("buoy", spot, 1.35)
	buoy.Name = "Buoy"
	afloat(buoy, buoy.Size.Y / 2 - 3.4, -6, 0.16, 0, "BuoyBell")
end

-- The street --------------------------------------------------------------------------------------------------------------

-- Nets hung to dry between poles, and never taken in
local NET = "rbxassetid://102312340753477"
function Harbour.net(cf: CFrame, w: number, h: number, blows: boolean): BasePart
	local n = dress(Vector3.new(w, h, 0.05), cf, M.Fabric, Color3.new(), { clear = 1, solid = false, shadow = false, name = "Net" })
	for _, f in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local d = Instance.new("Decal")
		d.Texture, d.Face = NET, f
		d.Parent = n
	end
	if blows then
		Stage.sways(n, Vector3.new(0, h / 2, 0), Vector3.xAxis, 0.12, "", "flap")
	end
	return n
end

local function racks()
	for i, r in { { 613, 246, 6, 11 }, { 626.4, 244.6, -4, 12 }, { 617, 236, 3, 13 }, { 627.6, 226.4, 84, 11 } } do
		local cf = at(r[1], r[2], -0.4, r[3])
		for s = -1, 1, 2 do
			dress(Vector3.new(0.36, 8.8, 0.36), cf * CFrame.new(s * r[4] / 2, 4.2, 0) * CFrame.Angles(0, 0, s * -0.03), M.Wood, GREY, { surface = "wood" })
			Footing.tree((cf * CFrame.new(s * r[4] / 2, 0, 0)).Position, 0.3)
		end
		dress(Vector3.new(r[4] + 1.6, 0.26, 0.26), cf * CFrame.new(0, 8.3, 0) * CFrame.Angles(0, 0, (Hash.at(200, i) - 0.5) * 0.06), M.Wood, GREY, { solid = false })
		if i == 2 then
			-- torn down at one end
			Harbour.net(cf * CFrame.new(-2, 4.9, 0.1) * CFrame.Angles(0, 0, 0.42), r[4] - 3, 6.4, true)
		else
			Harbour.net(cf * CFrame.new(0, 4.8, 0.1), r[4] - 0.6, 6.8, true)
		end
	end
end

local function street()
	flags(414, 289, 436, 299.2, 8)
	flags(436, 294, 459, 299.2, 8)
	for z = 270, 290, 9.8 do
		flags(459.6, z, 499.6, z + 9.7, 10)
	end
	flags(499.8, 292.4, 525, 299.2, 8)
	for z = 270, 290, 9.8 do
		flags(525.2, z, 565, z + 9.7, 10)
	end
	lamp(at(488, 250.6, 0, 180), 1.4)
	lamp(at(527, 250.4, 0, 180), 0, nil, 0.06)
	lamp(at(566, 250.6, 0, 180), 1.4)
	lamp(at(604, 250.2, 0, 180), 1.3, nil, -0.03)
	lamp(at(438.6, 257, 0, 40), 1.4)
	lamp(at(414.6, 297.4, 0.4, -90), 1.2)
	lamp(at(497, 297.8, 0.4, 0), 0, 9, -0.05)
	lamp(at(551, 273, 0.4, 0), 1.3)
	-- the lines come down with the road and go along behind the street
	Stage.lines({ at(441, 104, -1.2, 10), at(421.6, 152, -1.2, -10), at(437.6, 204, -1.2, -20), at(482, 247.6, -1.2, 60), at(526, 246.6, -1.2, 90), at(567, 246.6, -1.2, 90), at(603, 246.6, -1.2, 90) })

	-- half way down the hill, where you first see all of it
	local s = at(428.6, 172, -0.6, 160)
	for k = -1, 1, 2 do
		post(s * CFrame.new(k * 3.6, 0, 0), 0.5, 8.6)
	end
	local sea, paint = Color3.fromRGB(52, 70, 80), Color3.fromRGB(206, 202, 182)
	board(s * CFrame.new(0, 7.1, 0.32), 9.4, 2.7, sea, "THE SLIP", paint, SERIF)
	board(s * CFrame.new(-2.42, 5.05, 0.32), 4.56, 1.2, sea, "< CANNERY", paint, SERIF)
	board(s * CFrame.new(2.42, 5.05, 0.32), 4.56, 1.2, sea, "LIGHTHOUSE >", paint, SERIF)

	-- the crane, and what it last lifted
	stand("crane", CFrame.new(553, DECK, 295.4) * CFrame.Angles(0, math.pi + 0.34, 0), 1, "")
	stand("creels", CFrame.new(540, DECK, 277.4) * CFrame.Angles(0, 0.06, 0), 1, "")
	stand("creels", CFrame.new(556.4, DECK, 281) * CFrame.Angles(0, 1.5, 0), 0.94, "")
	stand("creel", CFrame.new(546.6, DECK, 285) * CFrame.Angles(0, 0.7, 0), 1.05, "")
	stand("net1", CFrame.new(533, DECK, 288.4) * CFrame.Angles(0, 0.3, 0), 1.06)
	stand("net2", CFrame.new(545, DECK, 291) * CFrame.Angles(0, 2.1, 0), 1)
	stand("anchor", CFrame.new(491.4, DECK, 277) * CFrame.Angles(0, 2.6, 0), 1.15, "")
	stand("toolcart", CFrame.new(530.6, DECK, 274.6) * CFrame.Angles(0, 0.2, 0), 1, "tools")
	stand("barrel2", CFrame.new(528, DECK, 280.6), 1)
	stand("barrel2", CFrame.new(530.2, DECK, 281.8) * CFrame.Angles(0, 1, 0), 1)
	stand("barrel2", at(500.4, 268.6, 0, 40), 1)
	stand("coil", CFrame.new(519, DECK, 297) * CFrame.Angles(0, 1, 0), 1, "")
	stand("coil", CFrame.new(469, DECK, 296.6) * CFrame.Angles(0, 3, 0), 1.1, "")
	for i, b in { { 561, 291, 0 }, { 561.2, 291, 1 }, { 559, 291.6, 0 }, { 506, 294.6, 0 }, { 506.2, 294.5, 1 }, { 506.1, 294.7, 2 }, { 503.4, 294.8, 0 }, { 474, 276, 0 }, { 474.3, 276.2, 1 } } do
		Build.furnish("fishbox", CFrame.new(b[1], DECK + b[3] * 1.24, b[2]) * CFrame.Angles(0, (Hash.at(201, i) - 0.5) * 0.7, 0), 1.5, b[3] == 0, "")
	end
	stand("pickup", at(481, 256.6, 0, 97), 1)
	stand("sedan1", at(537, 266.6, 0, 86), 1)
	stand("sedan2", at(446, 222, 0, 166), 1)
	stand("handtruck", CFrame.new(563.4, DECK, 276) * CFrame.Angles(0, 1.4, 0), 1, "")
	stand("bench", CFrame.new(464, DECK, 283) * CFrame.Angles(0, math.pi, 0), 1)
	stand("pallet", at(618, 262, 0, 12), 1)
	stand("tins", at(618, 262, 0.4, 12), 0.94, "tins")
	stand("pallet", at(624, 264, 0, -20), 1)
	stand("gastank", at(437.4, 238, 0, 30), 1.3, "")
	stand("propane", at(438.8, 240, 0, 0), 1.3)
	Build.furnish("trashbag", at(440, 246, 0, 80), 1.1, false)
	Build.furnish("tyre", at(419, 262, 0, 0), 1.1, false)
	stand("crate", at(521, 247, 0, 5), 1)
	stand("crate2", at(489.6, 246, 0, 80), 1, "")
	-- which way to go, and when
	local w = at(424.6, 254.6, 0, 180)
	post(w, 0.46, 9)
	board(w * CFrame.new(0, 8, 0.32), 6.6, 1.3, Color3.fromRGB(44, 58, 66), "SLIPWAY  >", Color3.fromRGB(196, 192, 172), ROAD)
	board(w * CFrame.new(0, 6.5, 0.32), 6.6, 1.3, Color3.fromRGB(44, 58, 66), "GANNET PT  >", Color3.fromRGB(196, 192, 172), ROAD)
	racks()

	for i, x in Slip.shut do
		Stage.shut(Stage.at(Land.SLIP), 10 + i, x)
	end
end

-- The cannery's own: its stack, with the whistle on it, and its name for the boats to read
local function works()
	local s = at(637.6, 286, -0.6)
	local n = 0
	for y = 0, 27, 9 do
		n += 1
		local w = 4 - n * 0.34
		dress(Vector3.new(9.1, w, w), s * CFrame.new(0, y + 4.5, 0) * CFrame.Angles(0, 0, math.pi / 2), M.CorrodedMetal, shade(RUST, 0.7 + 0.14 * (n % 2)), { shape = "cylinder", surface = "metal", name = "Stack" })
		dress(Vector3.new(0.4, w + 0.3, w + 0.3), s * CFrame.new(0, y + 9, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Metal, IRON, { shape = "cylinder", solid = false, shadow = false })
	end
	dress(Vector3.new(5.6, 1.6, 5.6), s * CFrame.new(0, 0.6, 0), M.Concrete, STONE, { surface = "stone" })
	Footing.tree(s.Position, 2.9)
	local pipe = s * CFrame.new(-2.2, 21, 0)
	dress(Vector3.new(0.3, 9, 0.3), pipe * CFrame.new(0, -4, 0), M.Metal, Color3.fromRGB(110, 78, 38), dull)
	dress(Vector3.new(1.6, 0.7, 0.7), pipe * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Metal, Color3.fromRGB(134, 100, 50), { shape = "cylinder", solid = false })
	Harbour.whistle = pipe.Position + Vector3.new(0, 1.4, 0)
	for k = 0, 2 do
		local a = k * 2.1 + 0.5
		local foot, up = s * Vector3.new(math.cos(a) * 11, 0.5, math.sin(a) * 9), s * Vector3.new(0, 25, 0)
		dress(Vector3.new(0.08, 0.08, (up - foot).Magnitude), CFrame.lookAt((up + foot) / 2, up), M.Metal, IRON, dull)
	end
end
Harbour.whistle = Vector3.zero

-- The foreman's own pull for it, and the board in the harbour office that says when you can walk to the Point. Works sees
-- to both
export type Place = { at: Vector3, face: Vector3 }
Harbour.line = {} :: { Place } -- where there's room to stand and work
Harbour.pull = nil :: any
Harbour.steam = nil :: any
Harbour.tides = nil :: any
Harbour.cannery = 0
local LINE = { { 1.4, 4.6 }, { 1.4, -4.2 }, { 1.4, -13 }, { 18.4, -4.2 }, { 18.4, -13 } } -- as they stand in the drawing
local function shift()
	local plan, cf = Stage.building(Slip.plots, "cannery")
	for id, p in Plans do
		if p == plan then
			Harbour.cannery = id
		end
	end
	for _, l in LINE do
		for s = -1, 1, 2 do
			for k = -1, 1 do
				table.insert(Harbour.line, { at = cf * Vector3.new(l[1] + k * 4.3 + s * 1.08, 0, l[2] + s * 3.85), face = cf:VectorToWorldSpace(Vector3.new(0, 0, -s)) })
			end
		end
	end
	-- up the wall by the front window, and a chain down from it
	local brass = Color3.fromRGB(134, 100, 50)
	local p = cf * CFrame.new(10.3, 0, 21.5)
	dress(Vector3.new(8.4, 0.22, 0.22), p * CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Metal, brass, { shape = "cylinder", solid = false, shadow = false })
	dress(Vector3.new(0.5, 0.62, 0.5), p * CFrame.new(0, 6.9, -0.1), M.Metal, brass, { solid = false, shadow = false })
	dress(Vector3.new(0.14, 0.14, 1.1), p * CFrame.new(0, 7, -0.6), M.Metal, IRON, { solid = false, shadow = false })
	dress(Vector3.new(0.07, 2.5, 0.07), p * CFrame.new(0, 5.7, -1.05), M.Metal, IRON, { solid = false, shadow = false })
	local grip = dress(Vector3.new(0.86, 0.21, 0.21), p * CFrame.new(0, 5, -1.05), M.Wood, Color3.fromRGB(120, 34, 26), { shape = "cylinder", solid = false, name = "Pull" })
	grip.CanQuery = true
	grip:SetAttribute("Use", "pull")
	grip:SetAttribute("Ready", true)
	grip:SetAttribute("Surface", "metal")
	CollectionService:AddTag(grip, "Use")
	Harbour.pull = grip
	board(p * CFrame.new(0, 8.15, 0.06) * CFrame.Angles(0, math.pi, 0), 2.7, 0.9, Color3.fromRGB(122, 32, 24), "SHIFT WHISTLE\nFOREMAN ONLY", Color3.fromRGB(214, 208, 188), ROAD)
	-- what comes out at the top when it goes
	local spout = dress(Vector3.new(1, 0.4, 1), CFrame.new(Harbour.whistle + Vector3.new(0, 0.6, 0)), M.Metal, IRON, { clear = 1, solid = false, shadow = false, name = "Steam" })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(214, 218, 222))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(0.3, 6), NumberSequenceKeypoint.new(1, 13) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.62), NumberSequenceKeypoint.new(1, 1) })
	e.Speed, e.SpreadAngle, e.Acceleration, e.Drag = NumberRange.new(20, 27), Vector2.new(9, 9), Vector3.new(3.4, 3, -1.2), 1.4
	e.Lifetime, e.Rate, e.RotSpeed, e.Rotation = NumberRange.new(3, 5), 22, NumberRange.new(-24, 24), NumberRange.new(0, 360)
	e.LightInfluence, e.Enabled = 1, false
	e.Parent = spout
	Harbour.steam = e

	local plan_, office = Stage.building(Slip.plots, "office")
	Stage.lantern(office * CFrame.new(3.6, 7.9, Stage.front(plan_)), true)
	local bunks, bunkhouse = Stage.building(Slip.plots, "bunkhouse")
	Stage.lantern(bunkhouse * CFrame.new(-4.2, 7.7, Stage.front(bunks)), false)
	local slate = board(office * CFrame.new(-0.9, 5.2, 1.36), 4.4, 3.5, Color3.fromRGB(38, 44, 42), "TIDES", Color3.fromRGB(216, 214, 202), "rbxasset://fonts/families/PatrickHand.json")
	Harbour.tides = slate:FindFirstChildWhichIsA("TextLabel", true)
end

-- The beach and the bar -----------------------------------------------------------------------------------------------------

local function shore()
	-- whoever was here watched for lights out there, and kept one going themselves
	local camp = at(350, 292.6, 0, 20)
	stand("firepit", camp, 0.8)
	Build.furnish("chair2", at(346.4, 290.4, 0, -40), 1, true)
	Build.furnish("crate", at(353.6, 289.4, 0, 60), 1.1, true)
	Build.furnish("suitcase", at(355, 293.6, 0, 100), 0.9, true, "luggage")
	Build.furnish("net2", at(343, 296.6, -0.2, 10), 0.8, false)
	stand("log", at(349, 282, -0.6, 84), 0.5)
	-- the way over, and when it isn't one
	local s = at(368, 301, -0.5, 180 + 14)
	for k = -1, 1, 2 do
		post(s * CFrame.new(k * 2.8, 0, 0), 0.42, 8.4)
	end
	board(s * CFrame.new(0, 6.9, 0.3), 6.8, 2.2, Color3.fromRGB(150, 145, 126), "GANNET POINT\nCROSS AT LOW WATER ONLY", Color3.fromRGB(96, 28, 24), SERIF)
	board(s * CFrame.new(0, 5.1, 0.3), 6.8, 1.1, Color3.fromRGB(150, 145, 126), "TIDES AT THE HARBOUR OFFICE", Color3.fromRGB(44, 38, 34), SERIF)
	scrawl(s * CFrame.new(0.1, 3.7, 0.3), 5, 1, "COUNT THE WAVES", -3)
	dress(Vector3.new(5.6, 1.3, 0.14), s * CFrame.new(0.1, 3.7, 0.18) * CFrame.Angles(0, 0, 0.03), M.WoodPlanks, OLD[2], dull)
	-- withies, all the way over: when there's water round them it's coming in
	local line = Land.bar
	local n = 0
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local d = (b - a) * Vector3.new(1, 0, 1)
		for k = 0, math.floor(d.Magnitude / 26) do
			n += 1
			local p = a + d * math.min(1, k * 26 / d.Magnitude)
			local side = d.Unit:Cross(Vector3.yAxis) * (if n % 2 == 0 then 5.4 else -5.4)
			local h = Hash.at(214, n)
			local w = at(p.X + side.X, p.Z + side.Z, -1) * CFrame.Angles((h - 0.5) * 0.16, h * 6, (Hash.at(215, n) - 0.5) * 0.2)
			dress(Vector3.new(0.26, 11.4, 0.26), w * CFrame.new(0, 5.7, 0), M.Wood, TAR, { surface = "wood" })
			local rag = dress(Vector3.new(1.5, 0.8, 0.05), w * CFrame.new(0.85, 10.8, 0), M.Fabric, Color3.fromRGB(132, 54, 40), dull)
			Stage.sways(rag, Vector3.new(-0.75, 0, 0), Vector3.yAxis, 0.9, "")
		end
	end
	-- stones, at both ends of the bay and under the point
	for i, r in { { 316, 292, 1, 1.3 }, { 322, 304, 3, 0.9 }, { 330, 312, 2, 0.8 }, { 306, 300, 2, 1.4 }, { 668, 306, 1, 1.1 }, { 660, 322, 2, 0.8 }, { 674, 322, 3, 1 }, { 650, 340, 1, 0.7 }, { 642, 303, 2, 0.6 }, { 346, 503, 2, 0.7 }, { 384, 502, 1, 0.9 }, { 398, 506, 3, 0.8 }, { 411, 517, 2, 1 }, { 333, 513, 1, 0.8 }, { 325, 530, 3, 1.1 }, { 424, 537, 1, 1.3 }, { 420, 556, 3, 1.2 }, { 330, 566, 2, 1.3 }, { 404, 578, 1, 1.4 }, { 350, 580, 3, 1.4 } } do
		local h = Hash.at(216, i)
		local cf = at(r[1], r[2], -0.9 - h * 0.6, h * 360) * CFrame.Angles((Hash.at(217, i) - 0.5) * 0.3, 0, (Hash.at(218, i) - 0.5) * 0.3)
		Build.furnish("boulder" .. r[3], cf, r[4], true)
		Footing.tree(cf.Position, 3.4 * r[4])
	end
end

-- Gannet Point: the light, which nobody's in, and the horn, which nobody's to touch
local function headland()
	local light = at(392, 548, -0.35, 0)
	Build.prop("lighthouse", light, 1)
	dress(Vector3.new(30, 10.6, 10.6), light * CFrame.new(0, 15, 0.4) * CFrame.Angles(0, 0, math.pi / 2), M.Concrete, STONE, { shape = "cylinder", clear = 1, shadow = false, surface = "stone", name = "Block", loss = 40 })
	Footing.tree(light.Position, 5.6)
	Nav.addBlock(light, Vector3.new(11, 20, 12))
	Harbour.light = (light * CFrame.new(0, 33, 0)).Position
	-- the horn's house, open to the sea
	local horn = CFrame.new(381, Land.height(381, 566), 566) * CFrame.Angles(0, math.pi, 0)
	dress(Vector3.new(12, 1.2, 11), horn * CFrame.new(0, 0.1, 0), M.Concrete, shade(STONE, 1.1), { surface = "stone" })
	Footing.deck(horn * CFrame.new(0, 0.1, 0), Vector3.new(12, 1.2, 11))
	stand("foghorn", horn * CFrame.new(0, 0.7, 0), 1.1)
	Harbour.horn = (horn * CFrame.new(0, 4, 0)).Position
	local back = horn * CFrame.new(0, 0.7, 5) -- where you come to it from
	board(back * CFrame.new(3.8, 3.6, 0), 3.6, 1.9, Color3.fromRGB(150, 145, 126), "FOG SIGNAL\nHEARD AT 20 MILES", Color3.fromRGB(44, 38, 34), SERIF)
	post(back * CFrame.new(3.8, -0.6, -0.2), 0.3, 5)
	scrawl(back * CFrame.new(3.8, 2.1, 0.1), 3.6, 1, "THEY COME TO IT", -4)
	stand("gastank", horn * CFrame.new(-4.6, 0.7, 3), 1.2, "")
	stand("gastank", horn * CFrame.new(-4.6, 0.7, 1.2) * CFrame.Angles(0, 0.4, 0), 1.2, "")
	-- a rail along the edge, most of which is still there
	for i = 0, 9 do
		local a = math.rad(200 - i * 24)
		local x, z = 372 + math.cos(a) * 38, 541 + math.sin(a) * 29
		if i ~= 4 and i ~= 7 and Land.height(x, z) > 13 then
			post(at(x, z, -0.6), 0.32, 4.2)
			local b = math.rad(200 - (i + 1) * 24)
			local x1, z1 = 372 + math.cos(b) * 38, 541 + math.sin(b) * 29
			if Land.height(x1, z1) > 13 then
				local p, q = Vector3.new(x, Land.height(x, z) + 3, z), Vector3.new(x1, Land.height(x1, z1) + 3, z1)
				for k = 0, 1 do
					dress(Vector3.new(0.1, 0.1, (p - q).Magnitude), CFrame.lookAt((p + q) / 2, q) * CFrame.new(0, -k * 1.4, 0), M.Metal, RUST, dull)
				end
			end
		end
	end
	lamp(at(363.6, 536, 0, 200), 0, 8.6, 0.05)
	stand("generator", at(377.6, 554, 0, 90), 1, "")
	-- what starts it: an iron post by the engine, with a box on it and a lever down the side
	local by = at(375.3, 552.9, 0, 180)
	post(by * CFrame.new(0, -0.6, 0), 0.3, 3.6, M.Metal, IRON)
	dress(Vector3.new(0.9, 1.15, 0.5), by * CFrame.new(0, 3.3, 0), M.Metal, Color3.fromRGB(92, 98, 88), { solid = false, surface = "metal" })
	board(by * CFrame.new(-0.15, 4.5, -0.05) * CFrame.Angles(-0.12, 0, 0), 1.9, 1.1, Color3.fromRGB(150, 145, 126), "ONE CAN\nPER WATCH", Color3.fromRGB(44, 38, 34), SERIF)
	-- and a tank to pour it into, on the other side
	dress(Vector3.new(1.1, 0.95, 0.95), by * CFrame.new(-0.95, 2.75, 0.05) * CFrame.Angles(0, math.pi / 2, 0), M.Metal, Color3.fromRGB(112, 44, 30), { shape = "cylinder", solid = false, surface = "metal" })
	dress(Vector3.new(0.16, 0.34, 0.34), by * CFrame.new(-0.95, 3.26, 0.05) * CFrame.Angles(0, 0, math.pi / 2), M.Metal, IRON, { shape = "cylinder", solid = false, shadow = false })
	dress(Vector3.new(0.12, 0.3, 0.3), by * CFrame.new(0.5, 3.3, 0.02), M.Metal, IRON, dull)
	-- (it turns on the pin: up is off, and it comes down towards you)
	local lever = dress(Vector3.new(0.13, 1.2, 0.13), by * CFrame.new(0.6, 3.3, 0.02) * CFrame.Angles(0.75, 0, 0) * CFrame.new(0, 0.6, 0), M.Metal, RUST, { solid = false, shadow = false, name = "Lever" })
	local knob = dress(Vector3.new(0.34, 0.34, 0.34), lever.CFrame * CFrame.new(0, 0.62, 0), M.SmoothPlastic, Color3.fromRGB(150, 40, 30), { solid = false, shadow = false, shape = "ball", name = "Knob" })
	lever.CanQuery = true
	lever:SetAttribute("Use", "horn")
	lever:SetAttribute("Ready", true)
	lever:SetAttribute("Surface", "metal")
	lever:SetAttribute("Pin", by * CFrame.new(0.6, 3.3, 0.02)) -- what it turns on; and where the can goes in
	lever:SetAttribute("Neck", by * CFrame.new(-0.95, 3.34, 0.05))
	local on = Instance.new("ObjectValue")
	on.Name, on.Value, on.Parent = "Knob", knob, lever
	CollectionService:AddTag(lever, "Use")
	Harbour.lever = lever
	-- an iron pipe from there to the horn, half in the grass
	local from, to = (by * CFrame.new(0, 0.2, 0)).Position, (horn * CFrame.new(-1.4, 0.9, 3.4)).Position
	dress(Vector3.new(0.24, 0.24, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), M.Metal, RUST, dull)
	-- and what comes out of the front of it
	local mouth = dress(Vector3.new(1.4, 1.4, 0.3), CFrame.lookAt(Harbour.horn, Harbour.horn + horn.LookVector) * CFrame.new(0, 0, -2.6), M.Metal, IRON, { clear = 1, solid = false, shadow = false, name = "Mouth" })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(206, 212, 216))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.3, 5), NumberSequenceKeypoint.new(1, 11) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Speed, e.SpreadAngle, e.Acceleration, e.Drag = NumberRange.new(26, 36), Vector2.new(11, 11), Vector3.new(2, 1.5, 0), 2.2
	e.Lifetime, e.Rate, e.RotSpeed, e.Rotation = NumberRange.new(1.6, 3), 26, NumberRange.new(-24, 24), NumberRange.new(0, 360)
	e.LightInfluence, e.EmissionDirection, e.Enabled = 1, Enum.NormalId.Front, false
	e.Parent = mouth
	CollectionService:AddTag(mouth, "HornMouth")
	stand("barrel2", at(376.6, 557.4, 0, 0), 1)
	Build.furnish("creel", at(349, 541, 0, 40), 1, true, "")
end
Harbour.light, Harbour.horn = Vector3.zero, Vector3.zero
Harbour.lever = nil :: any -- on the engine that works it (Horn sees to that)

-- What there is to hear, when there's nobody there to make any of it ----------------------------------------------------------

local function voices()
	local song = Stage.song
	-- the pier, with the swell leaning on it, and the lines that hold the Annie Gale
	for _, p in { { 473.6, 339.6 }, { 482.4, 373.2 }, { 473.6, 406.8 }, { 487, 444.8 } } do
		song(Vector3.new(p[1], 1.5, p[2]), "PierGroan", 11, "swell", 1, -1.6)
	end
	song(Vector3.new(PIER.head0 + 4, DECK + 1, PIER.out - 1.6), "RopeStretch", 7, "swell", 1, -0.5)
	song(Vector3.new(PIER.head1 - 4, DECK + 1, PIER.out - 1.6), "RopeStretch", 8, "swell", 1, -0.5)
	-- the Providence, every time there's water under her
	song(Vector3.new(577, 1.5, 402), "PierGroan", 9, "swell", 1.3, -0.8)
	song((CFrame.new(553, DECK, 295.4) * CFrame.Angles(0, math.pi + 0.34, 0) * CFrame.new(0, 9.4, -6)).Position, "Chain", 15, "wind", 0.8)
	-- the cannery's roof lets in what it lets in
	local _, cannery = Stage.building(Slip.plots, "cannery")
	for i, p in { { -14, -12 }, { 8, -17 }, { 25, 4 }, { -25, 3 }, { -12, 17 } } do
		song((cannery * CFrame.new(p[1], 0.3, p[2])).Position, "Drip", 2.6 + i * 1.1)
	end

	-- the mast they told the boats the weather from: a cone, point down, for a gale out of the south
	local mast = at(433.4, 290.6, 0.4, 0)
	dress(Vector3.new(27, 0.5, 0.5), mast * CFrame.new(0, 13.5, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Wood, Color3.fromRGB(150, 146, 134), { shape = "cylinder", surface = "wood" })
	dress(Vector3.new(9, 0.3, 0.3), mast * CFrame.new(0, 20.4, 0.36), M.Wood, Color3.fromRGB(150, 146, 134), dull)
	Footing.tree(mast.Position, 0.4)
	for s = -1, 1, 2 do
		local foot, up = mast * Vector3.new(s * 4, 0, 3.4), mast * Vector3.new(0, 20, 0)
		dress(Vector3.new(0.06, 0.06, (up - foot).Magnitude), CFrame.lookAt((up + foot) / 2, up), M.Metal, IRON, dull)
	end
	local rope_ = dress(Vector3.new(0.07, 18, 0.07), mast * CFrame.new(-3.9, 11, 0.36), M.Fabric, GREY, { solid = false, shadow = false, name = "Halyard" })
	Stage.sways(rope_, Vector3.new(0, 9, 0), Vector3.zAxis, 0.02, "Halyard")
	for i = 0, 4 do
		dress(Vector3.new(0.5, 0.5 + i * 0.52, 0.5 + i * 0.52), mast * CFrame.new(3.9, 14.6 + i * 0.56, 0.36) * CFrame.Angles(0, 0, math.pi / 2), M.Fabric, Color3.fromRGB(26, 26, 27), { shape = "cylinder", solid = false })
	end
	dress(Vector3.new(0.06, 3.4, 0.06), mast * CFrame.new(3.9, 18.8, 0.36), M.Fabric, GREY, dull)
	-- a sheet of the boat shed that's come off along its top
	local tin = dress(Vector3.new(0.1, 5.4, 4.2), at(413.3, 268, 7.2) * CFrame.Angles(0, 0, 0.02), M.CorrodedMetal, Color3.fromRGB(112, 100, 86), { solid = false, surface = "metal", name = "Tin" })
	Stage.sways(tin, Vector3.new(0, 2.7, 0), -Vector3.zAxis, 0.36, "TinFlap", "flap")
end

-- Where the gulls sit: on top of whatever's there, and out on the flats
Harbour.perches = {
	high = {
		{ 482.4, 328.4 }, { 482.4, 362 }, { 473.6, 418 }, { 469, 444.8 }, { 493.6, 433 }, { 499, 233 }, { 509, 233 }, { 419, 230 }, { 402, 266 }, { 451, 284 }, { 512, 284 }, { 584, 292 }, { 610, 292 }, { 551, 273 }, { 604, 250.2 }, { 433.4, 290.6 }, { 362, 552 },
	},
	low = { { 432, 388 }, { 436, 393 }, { 429, 401 }, { 420, 386 }, { 415, 403 }, { 508, 408 }, { 513, 404 }, { 548, 420 } },
}

function Harbour.raise(pause: () -> ())
	wall(413, FACE, 565.4, FACE)
	-- out round the cannery, which stands on more of it
	wall(565.4, FACE - 1.7, 565.4, 315.4, 6.55)
	wall(565.4, 315.4, 632.4, 315.4, 6.55)
	wall(632.4, 315.4, 632.4, FACE - 1.7, 6.55)
	wall(632.4, FACE, 641, FACE, 6.1)
	edge(413.4, 420)
	edge(427.4, 565.4) -- straight across the mouth of the pier: there's a way on to it that isn't found like that
	edge(632, 641)
	furniture()
	steps()
	slipway()
	pause()
	pier()
	queue()
	pause()
	boats()
	street()
	works()
	pause()
	shore()
	headland()
	while not Shore.fill(12) do
		pause()
	end
	voices()
	shift()
	Stage.entrances(Slip.plots, { bunkhouse = { -13, -1, 5, -7, 4 }, cottage = { -10, 0, 4.4, -5, 4 } })
end

return Harbour
