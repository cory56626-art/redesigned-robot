--!strict
-- Puts up a building from its drawing: walls with a skin on each side, linings and trim, floors, a roof, doors and
-- windows that work, and the furniture. Also the terrain and the wood.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Plan = require(Shared.Plan)
local Land = require(Shared.Land)
local Hash = require(Shared.Hash)

local Build = {}

local Kit = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")

local world = Instance.new("Folder")
world.Name = "World"
local folders: { [string]: Folder } = {}
for _, name in { "Shell", "Openings", "Dress", "Plants", "Trunks", "Items", "Bodies" } do
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = world
	folders[name] = f
end
Build.world = world
Build.folders = folders
Build.nowhere = Instance.new("Folder") -- somewhere to finish things before anyone can see them

local M = Enum.Material

local function rgb(c: { number }, k: number?): Color3
	local m = k or 1
	return Color3.new(math.clamp(c[1] * m, 0, 1), math.clamp(c[2] * m, 0, 1), math.clamp(c[3] * m, 0, 1))
end

export type Look = { solid: boolean?, shape: string?, clear: number?, shadow: boolean?, loss: number?, surface: string?, name: string? }

local function part(parent: Instance, size: Vector3, cf: CFrame, material: Enum.Material, color: Color3, o: Look?): BasePart
	local look: Look = o or {}
	local p: BasePart
	if look.shape == "wedge" then
		p = Instance.new("WedgePart")
	else
		local b = Instance.new("Part")
		if look.shape == "cylinder" then
			b.Shape = Enum.PartType.Cylinder
		elseif look.shape == "ball" then
			b.Shape = Enum.PartType.Ball
		end
		p = b
	end
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	p.CanCollide = look.solid ~= false
	p.CanQuery = look.solid ~= false
	p.CastShadow = look.shadow ~= false
	p.Transparency = look.clear or 0
	p.AudioCanCollide = false
	if look.loss then
		p:SetAttribute("Loss", look.loss)
	end
	if look.surface then
		p:SetAttribute("Surface", look.surface)
	end
	if look.name then
		p.Name = look.name
	end
	p.Parent = parent
	return p
end
Build.part = part

-- A model from the kit, standing on its own bottom at a place
function Build.prop(name: string, at: CFrame, scale: number?, parent: Instance?): BasePart
	local from = Kit:FindFirstChild(name)
	if not from then
		error("no such prop: " .. name)
	end
	local p = from:Clone() :: MeshPart
	local k = scale or 1
	if k ~= 1 then
		p.Size *= k
	end
	p.CFrame = at * CFrame.new(0, p.Size.Y / 2, 0)
	p.Parent = parent or folders.Dress
	return p
end

local FACE: { [string]: number } = { n = 0, s = math.pi, e = -math.pi / 2, w = math.pi / 2 }

-- What each piece of furniture is underfoot and under a hammer, and what might be in it
local FURNITURE: { [string]: { surface: string, search: string?, hide: boolean? } } = {
	sofa = { surface = "cloth" }, armchair = { surface = "cloth" }, bed = { surface = "cloth" }, daybed = { surface = "cloth" }, trashbag = { surface = "cloth", search = "scrap" }, box = { surface = "carpet", search = "scrap" },
	woodstove = { surface = "metal" }, stove = { surface = "metal" }, fridge = { surface = "metal", search = "kitchen" }, bath = { surface = "metal" }, toilet = { surface = "tile" }, tv = { surface = "wood" }, microwave = { surface = "metal" }, metalshelf = { surface = "metal", search = "hardware" },
	barrel = { surface = "metal" }, barrel2 = { surface = "metal" }, generator = { surface = "metal" }, vise = { surface = "metal" }, car = { surface = "metal", search = "car" }, propane = { surface = "metal" }, toolbox = { surface = "metal", search = "hardware" },
	counter = { surface = "wood", search = "kitchen" }, drawers = { surface = "wood", search = "house" }, dresser = { surface = "wood", search = "house" }, nightstand = { surface = "wood", search = "bedside" }, crate = { surface = "wood", search = "hardware" }, crate2 = { surface = "wood", search = "hardware" },
	shelves = { surface = "wood", search = "bathroom" }, bookshelf = { surface = "wood" }, mailbox = { surface = "metal", search = "scrap" }, knot = { surface = "set" }, tyre = { surface = "carpet" }, rags = { surface = "cloth" },
}

function Build.furnish(name: string, at: CFrame, scale: number?, solid: boolean?): BasePart
	local p = Build.prop(name, at, scale)
	local about = FURNITURE[name]
	p:SetAttribute("Surface", if about then about.surface else "wood")
	p.CanQuery = true
	if solid then
		-- a plain box does the bumping; the model only has to look right
		local s = p.Size
		local box = part(folders.Dress, Vector3.new(s.X * 0.94, s.Y * (if name == "bed" then 0.5 elseif name == "chair" or name == "chair2" then 0.62 else 0.96), s.Z * 0.94), p.CFrame * CFrame.new(0, if name == "bed" then -s.Y * 0.25 elseif name == "chair" or name == "chair2" then -s.Y * 0.19 else 0, 0), M.Wood, Color3.new(), { clear = 1, shadow = false, name = "Block" })
		box.CanQuery = false
	end
	if about and about.search then
		p:SetAttribute("Use", "search")
		p:SetAttribute("Pool", about.search)
		CollectionService:AddTag(p, "Use")
	end
	return p
end

local DOOR_HEAD, ARCH_HEAD, WINDOW_HEAD, SILL = 7, 7.3, 7.2, 2.9

export type Opening = {
	id: number, house: number, kind: string, model: Model, pos: Vector3, normal: Vector3, a: number, b: number, width: number, sill: number, head: number,
	cf: CFrame, -- at floor height in the middle of the gap, looking along -normal
	leaf: BasePart?, glass: BasePart?, colour: Color3, ajar: number,
}

-- Builds one house and returns its ways in and out. id numbers it for sound and for the map.
function Build.house(id: number, plan: Plan.Blueprint, built: Plan.Built, ground: number): (CFrame, { Opening })
	local cf = CFrame.new(plan.x, ground + plan.base, plan.z) * CFrame.Angles(0, math.rad(plan.turn), 0)
	local shell = Instance.new("Folder")
	shell.Name = plan.name
	shell.Parent = folders.Shell
	local H = plan.height
	local siding = (M :: any)[plan.sidingMaterial or "WoodPlanks"] :: Enum.Material
	local trim = rgb(plan.trim)

	local function put(size: Vector3, at: CFrame, material: Enum.Material, color: Color3, o: Look?): BasePart
		return part(shell, size, cf * at, material, color, o)
	end
	-- a box given by where it starts and ends
	local function span(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, material: Enum.Material, color: Color3, o: Look?): BasePart?
		if x1 - x0 < 0.02 or y1 - y0 < 0.02 or z1 - z0 < 0.02 then
			return nil
		end
		return put(Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), material, color, o)
	end

	-- floors and ceilings
	for i, r in plan.rooms do
		local tone = 0.92 + 0.16 * Hash.at(id, i, 3)
		local f = span(r.x0, -0.45, r.z0, r.x1, 0, r.z1, (M :: any)[r.floor], rgb(r.floorColor, tone)) :: BasePart
		f.Name = "Floor"
		if not r.open then
			span(r.x0, H, r.z0, r.x1, H + 0.35, r.z1, M.Plaster, Color3.new(0.46, 0.45, 0.41), { loss = 14 })
		end
	end
	-- the footings
	local x0, z0, x1, z1 = built.x0, built.z0, built.x1, built.z1
	local stone = Color3.new(0.33, 0.32, 0.30)
	local deep = -plan.base - 2.5
	span(x0 - 0.45, deep, z0 - 0.45, x1 + 0.45, -0.4, z0 + 0.6, M.Cobblestone, stone)
	span(x0 - 0.45, deep, z1 - 0.6, x1 + 0.45, -0.4, z1 + 0.45, M.Cobblestone, stone)
	span(x0 - 0.45, deep, z0 + 0.6, x0 + 0.6, -0.4, z1 - 0.6, M.Cobblestone, stone)
	span(x1 - 0.6, deep, z0 + 0.6, x1 + 0.45, -0.4, z1 - 0.6, M.Cobblestone, stone)

	-- walls: each side is its own skin, cut round the gaps
	for wi, w in built.walls do
		local along = w.along == "x"
		local len = if along then w.x1 - w.x0 else w.z1 - w.z0
		-- (t along the wall, y up, n across it) to the house's own space
		local function bit(t0: number, y0: number, n0: number, t1: number, y1: number, n1: number, material: Enum.Material, color: Color3, o: Look?)
			if along then
				span(w.x0 + t0, y0, w.z0 + n0, w.x0 + t1, y1, w.z0 + n1, material, color, o)
			else
				span(w.x0 + n0, y0, w.z0 + t0, w.x0 + n1, y1, w.z0 + t1, material, color, o)
			end
		end
		for side = -1, 1, 2 do
			local ri = if side < 0 then w.neg else w.pos
			local room = plan.rooms[ri]
			local outside = room == nil
			local thick = if outside then 0.4 else 0.28
			local n0, n1 = if side < 0 then -thick else 0, if side < 0 then 0 else thick
			local material = if outside then siding elseif room.wallMaterial then (M :: any)[room.wallMaterial] else M.Plaster
			local color = if outside then rgb(plan.siding, 0.94 + 0.1 * Hash.at(id, wi, 5)) else rgb(room.wall)
			local loss = if w.neg == 0 or w.pos == 0 then (if outside then 15 else 9) else 9
			local extra = if outside then 0.4 else 0
			local look: Look = { loss = loss }
			local at = -extra
			local top = if outside then H + 0.4 else H -- the outer skin runs up behind the eaves
			for _, s in w.spans do
				local g = plan.gaps[s.gap]
				local sill = if g.kind == "window" then (g.sill or SILL) else 0
				local head = g.head or (if g.kind == "window" then WINDOW_HEAD elseif g.kind == "arch" then ARCH_HEAD else DOOR_HEAD)
				bit(at, 0, n0, s.t0, top, n1, material, color, look)
				bit(s.t0, head, n0, s.t1, top, n1, material, color, look)
				bit(s.t0, 0, n0, s.t1, sill, n1, material, color, look)
				at = s.t1
			end
			bit(at, 0, n0, len + extra, top, n1, material, color, look)
			-- skirting board, and a moulding under the ceiling
			if room and not room.open then
				local b0, b1 = if side < 0 then n0 - 0.07 else n1, if side < 0 then n0 else n1 + 0.07
				at = 0
				local function board(t0: number, t1: number)
					bit(t0, 0, b0, t1, 0.5, b1, M.Wood, trim, { solid = false, shadow = false })
				end
				for _, s in w.spans do
					local g = plan.gaps[s.gap]
					if g.kind ~= "window" then
						board(at, s.t0 - 0.4)
						at = s.t1 + 0.4
					end
				end
				board(at, len)
				bit(0, H - 0.22, b0, len, H, b1, M.Wood, trim, { solid = false, shadow = false })
			end
		end
	end
	-- corner boards
	for _, c in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 } } do
		local sx, sz = if c[1] == x0 then -1 else 1, if c[2] == z0 then -1 else 1
		put(Vector3.new(0.5, H, 0.5), CFrame.new(c[1] + sx * 0.2, H / 2, c[2] + sz * 0.2), M.Wood, trim, { solid = false })
	end

	-- the roof: a ridge along x
	local pitch = math.rad(plan.roofPitch)
	local half = (z1 - z0) / 2
	local over = 1.5
	local rise = math.tan(pitch) * half
	local ridge = H + 0.3 + rise
	local zc, xc = (z0 + z1) / 2, (x0 + x1) / 2
	local slope = (half + over) / math.cos(pitch)
	for side = -1, 1, 2 do
		local mid = CFrame.new(xc, ridge - math.tan(pitch) * (half + over) / 2 + 0.2, zc + side * (half + over) / 2) * CFrame.Angles(side * pitch, 0, 0)
		put(Vector3.new(x1 - x0 + 2.6, 0.36, slope + 0.1), mid, M.RoofShingles, rgb(plan.roof), { loss = 18 })
		put(Vector3.new(x1 - x0 + 2.7, 0.5, 0.2), CFrame.new(xc, ridge - math.tan(pitch) * (half + over) + 0.02, zc + side * (half + over)), M.Wood, trim, { solid = false })
		for _, x in { x0, x1 } do
			local face = if side < 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			put(Vector3.new(0.5, rise, half + 0.4), CFrame.new(x + (if x == x0 then -0.15 else 0.15), H + 0.3 + rise / 2, zc + side * (half + 0.4) / 2) * face, siding, rgb(plan.siding, 0.95), { shape = "wedge", loss = 15 })
		end
	end
	put(Vector3.new(x1 - x0 + 2.6, 0.3, 0.9), CFrame.new(xc, ridge + 0.42, zc), M.RoofShingles, rgb(plan.roof, 0.85), { solid = false })

	-- the ways in and out
	local openings: { Opening } = {}
	for _, p in built.portals do
		local g = plan.gaps[p.gap]
		local along = p.along == "x"
		local sill = if g.kind == "window" then (g.sill or SILL) else 0
		local head = g.head or (if g.kind == "window" then WINDOW_HEAD elseif g.kind == "arch" then ARCH_HEAD else DOOR_HEAD)
		-- a frame in the gap: X along the wall, Z across it toward the +side
		local at = CFrame.new(p.x, 0, p.z) * (if along then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0))
		local world_ = cf * at
		local w = g.w
		local function inn(size: Vector3, off: CFrame, material: Enum.Material, color: Color3, o: Look?): BasePart
			return part(shell, size, world_ * off, material, color, o)
		end
		-- which way is indoors along this frame's Z
		local zpos = if along then p.b else p.a -- turning a quarter swaps the sides over
		local zneg = if along then p.a else p.b
		local thickPos, thickNeg = if zpos == 0 then 0.4 else 0.28, if zneg == 0 then 0.4 else 0.28
		local lining = thickPos + thickNeg + 0.06
		local mid = (thickPos - thickNeg) / 2
		local dull: Look = { solid = false, shadow = false }
		for s = -1, 1, 2 do
			inn(Vector3.new(0.1, head - sill, lining), CFrame.new(s * (w / 2 - 0.05), (head + sill) / 2, mid), M.Wood, trim, dull)
			for _, face in { thickPos + 0.05, -thickNeg - 0.05 } do
				inn(Vector3.new(0.42, head - sill + (if g.kind == "window" then 0.5 else 0.3), 0.1), CFrame.new(s * (w / 2 + 0.17), (head + sill) / 2 + (if g.kind == "window" then 0 else 0.15), face), M.Wood, trim, dull)
			end
		end
		for _, face in { thickPos + 0.06, -thickNeg - 0.06 } do
			inn(Vector3.new(w + 0.95, 0.45, 0.12), CFrame.new(0, head + 0.2, face), M.Wood, trim, dull)
			if g.kind == "window" then
				inn(Vector3.new(w + 0.9, 0.16, 0.36), CFrame.new(0, sill - 0.06, face + math.sign(face) * 0.12), M.Wood, trim, dull)
			end
		end
		inn(Vector3.new(w, 0.1, lining), CFrame.new(0, head - 0.05, mid), M.Wood, trim, dull)
		if g.kind == "window" then
			inn(Vector3.new(w, 0.1, lining), CFrame.new(0, sill + 0.05, mid), M.Wood, trim, dull)
		elseif g.kind == "door" then
			inn(Vector3.new(w, 0.06, lining), CFrame.new(0, 0.02, mid), M.Wood, rgb(plan.trim, 0.7), dull)
		end

		local model = Instance.new("Model")
		local oid = id * 100 + p.gap
		model.Name = tostring(oid)
		local normal = (cf * CFrame.new(p.nx, 0, p.nz)).Position - cf.Position
		local o: Opening = {
			id = oid, house = id, kind = g.kind, model = model, pos = (world_ * CFrame.new(0, (sill + head) / 2, 0)).Position, normal = normal.Unit,
			a = if p.a == 0 then 0 else id * 100 + p.a, b = if p.b == 0 then 0 else id * 100 + p.b, width = w, sill = sill, head = head, cf = world_, leaf = nil, glass = nil,
			colour = rgb(g.colour or plan.trim), ajar = g.open or 0,
		}
		if g.kind == "door" then
			-- it opens inward, away from the +Z side when that's outdoors
			local inward = if zpos == 0 then -1 else 1
			local leaf = part(model, Vector3.new(w - 0.24, head - 0.16, 0.2), world_ * CFrame.new(0, head / 2 - 0.02, 0), M.Wood, o.colour, { name = "Leaf", loss = 13, surface = "wood" })
			o.leaf = leaf
			model:SetAttribute("Shut", leaf.CFrame)
			model:SetAttribute("Swing", inward)
			for _, q in { { -0.25, 0.27, 0.36 }, { 0.25, 0.27, 0.36 }, { -0.25, -0.2, 0.42 }, { 0.25, -0.2, 0.42 } } do
				part(model, Vector3.new((w - 0.24) * 0.36, (head - 0.16) * q[3], 0.27), leaf.CFrame * CFrame.new(q[1] * (w - 0.24) * 0.96, q[2] * (head - 0.16), 0), M.Wood, Color3.new(o.colour.R * 0.86, o.colour.G * 0.86, o.colour.B * 0.86), { name = "Panel", solid = false, shadow = false })
			end
			part(model, Vector3.new(0.26, 0.26, 0.26), leaf.CFrame * CFrame.new(w / 2 - 0.46, -0.35, 0.24), M.Metal, Color3.new(0.38, 0.33, 0.22), { name = "Knob", shape = "ball", solid = false, shadow = false })
			part(model, Vector3.new(0.26, 0.26, 0.26), leaf.CFrame * CFrame.new(w / 2 - 0.46, -0.35, -0.24), M.Metal, Color3.new(0.38, 0.33, 0.22), { name = "Knob", shape = "ball", solid = false, shadow = false })
		elseif g.kind == "window" then
			local h = head - sill
			local y = (head + sill) / 2
			local sash = rgb(plan.trim, 1.08)
			for s = -1, 1, 2 do
				part(model, Vector3.new(0.16, h - 0.1, 0.16), world_ * CFrame.new(s * (w / 2 - 0.16), y, 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
			end
			for _, k in { -0.5, 0, 0.5 } do
				part(model, Vector3.new(w - 0.3, 0.15, 0.17), world_ * CFrame.new(0, y + k * (h - 0.25), 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
			end
			part(model, Vector3.new(0.09, h - 0.2, 0.12), world_ * CFrame.new(0, y, 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
			if not g.broken then
				o.glass = part(model, Vector3.new(w - 0.3, h - 0.2, 0.06), world_ * CFrame.new(0, y, 0), M.Glass, Color3.new(0.46, 0.51, 0.50), { name = "Glass", clear = 0.62, loss = 9, shadow = false, surface = "glass" })
			else
				Build.shards(model, world_, w, sill, head)
			end
		end
		model:SetAttribute("Id", oid)
		model:SetAttribute("Kind", g.kind)
		model:SetAttribute("House", id)
		model:SetAttribute("Width", w)
		model:SetAttribute("Sill", sill)
		model:SetAttribute("Head", head)
		model:SetAttribute("At", world_)
		model:SetAttribute("Normal", o.normal)
		model:SetAttribute("A", o.a)
		model:SetAttribute("B", o.b)
		model.Parent = folders.Openings
		if g.kind ~= "arch" then
			CollectionService:AddTag(model, "Use")
			model:SetAttribute("Use", g.kind)
		end
		table.insert(openings, o)
	end

	-- furniture
	for i, d in plan.dress do
		local yaw = (if d.face then FACE[d.face] else 0) + math.rad(d.turn or 0)
		local at = cf * CFrame.new(d.x, d.y or 0, d.z) * CFrame.Angles(0, yaw, 0)
		if d.tilt then
			at *= CFrame.Angles(math.rad(d.tilt[1]), math.rad(d.tilt[2]), math.rad(d.tilt[3]))
		end
		local p = Build.furnish(d.prop, at, d.scale, d.solid)
		p:SetAttribute("Spot", i)
	end
	return cf, openings
end

-- what's left in a frame when the glass goes
function Build.shards(model: Model, at: CFrame, w: number, sill: number, head: number)
	local color = Color3.new(0.55, 0.6, 0.6)
	for i = 1, 9 do
		local a, b, c = Hash.at(i, sill * 10, 1), Hash.at(i, w * 10, 2), Hash.at(i, 7, 3)
		local h = 0.35 + 0.8 * a
		local bottom = i % 3 ~= 0
		local x = (b - 0.5) * (w - 0.8)
		local cf = at * CFrame.new(x, if bottom then sill + 0.15 + h / 2 else head - 0.15 - h / 2, 0) * CFrame.Angles(if bottom then 0 else math.pi, if c > 0.5 then math.pi / 2 else -math.pi / 2, 0)
		part(model, Vector3.new(0.05, h, 0.25 + 0.4 * c), cf, M.Glass, color, { name = "Shard", shape = "wedge", solid = false, clear = 0.45, shadow = false })
	end
	-- and all over the floor on both sides, where it'll crunch
	for s = -1, 1, 2 do
		local f = part(model, Vector3.new(w + 0.6, 0.03, 2.2), at * CFrame.new(0, 0.03, s * 1.5), M.Glass, color, { name = "Crunch", clear = 1, shadow = false, surface = "glass" })
		f.CanCollide = false
		for i = 1, 5 do
			local a, b = Hash.at(i, s + 3, 4), Hash.at(i, s + 3, 5)
			part(model, Vector3.new(0.03, 0.14 + 0.18 * a, 0.1 + 0.2 * b), at * CFrame.new((a - 0.5) * w, 0.03, s * (0.6 + b * 1.8)) * CFrame.Angles(0, a * 6, math.pi / 2), M.Glass, color, { name = "Bit", shape = "wedge", solid = false, clear = 0.4, shadow = false })
		end
	end
end

-- The ground, written straight into the terrain
function Build.terrain(pause: () -> ())
	local terrain = workspace.Terrain
	terrain:Clear()
	local tones: { [Enum.Material]: Color3 } = {
		[M.LeafyGrass] = Color3.fromRGB(88, 72, 50), [M.Grass] = Color3.fromRGB(66, 74, 46), [M.Ground] = Color3.fromRGB(80, 66, 51), [M.Mud] = Color3.fromRGB(62, 51, 40), [M.Rock] = Color3.fromRGB(92, 91, 88), [M.Limestone] = Color3.fromRGB(92, 87, 80),
	}
	for m, c in tones do
		terrain:SetMaterialColor(m, c)
	end
	terrain.WaterColor = Color3.fromRGB(46, 52, 48)
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.25
	terrain.WaterWaveSize = 0.05
	terrain.WaterWaveSpeed = 6
	local lo, hi = Land.MIN, Land.MAX
	local y0, y1 = -12, 112
	local ny = (y1 - y0) / 4
	local chunk = 32
	for cx = lo.X, hi.X - 1, chunk * 4 do
		for cz = lo.Z, hi.Z - 1, chunk * 4 do
			local nx, nz = math.floor(math.min(chunk, (hi.X - cx) / 4)), math.floor(math.min(chunk, (hi.Z - cz) / 4))
			local mats: { { { Enum.Material } } }, occ: { { { number } } }, wet: { { { number } } } = {}, {}, {}
			for i = 1, nx do
				local mx: { { Enum.Material } }, ox: { { number } }, lx: { { number } } = {}, {}, {}
				for j = 1, ny do
					mx[j], ox[j], lx[j] = {}, {}, {}
				end
				for k = 1, nz do
					local x, z = cx + (i - 0.5) * 4, cz + (k - 0.5) * 4
					local h = Land.height(x, z)
					local m = Land.material(x, z)
					for j = 1, ny do
						local base = y0 + (j - 1) * 4
						-- measured on Roblox's servers: ground lies two studs above the bottom of its last cell, plus what fills it; water doesn't
						local o = math.clamp((h - 2 - base) / 4, 0, 1)
						local l = math.clamp((Land.WATER - base) / 4, 0, 1)
						mx[j][k] = if o > 0 then (if h - base > 10 then M.Rock else m) else M.Air
						ox[j][k] = o
						lx[j][k] = if o < 1 then l else 0
					end
				end
				mats[i], occ[i], wet[i] = mx, ox, lx
			end
			local region = Region3.new(Vector3.new(cx, y0, cz), Vector3.new(cx + nx * 4, y1, cz + nz * 4))
			local ok = pcall(function()
				terrain:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occ, LiquidOccupancy = wet } :: any)
			end)
			if not ok then
				terrain:WriteVoxels(region, 4, mats, occ)
			end
			pause()
		end
	end
end

function Build.plants(pause: () -> ())
	local n = 0
	for _, t in Land.plants() do
		n += 1
		if n % 120 == 0 then
			pause()
		end
		local small = t.kind == "fern" or t.kind == "tuft" or t.kind == "thicket"
		local p = Build.prop(t.kind, CFrame.new(t.at) * CFrame.Angles(0, t.yaw, 0) * CFrame.Angles((Hash.at(n, 8) - 0.5) * 0.05, 0, (Hash.at(n, 9) - 0.5) * 0.05), t.scale, folders.Plants)
		p.CastShadow = not small
		if t.kind == "rock1" then
			p.CanCollide, p.CanQuery = true, true
			p:SetAttribute("Surface", "stone")
			p.CFrame *= CFrame.new(0, -p.Size.Y * 0.3, 0)
		elseif not small then
			local r = (if string.sub(t.kind, 1, 4) == "pine" then 3.0 elseif string.sub(t.kind, 1, 4) == "snag" then 2.0 else 1.0) * t.scale
			part(folders.Trunks, Vector3.new(r, 18, r), CFrame.new(t.at + Vector3.new(0, 8, 0)) * CFrame.Angles(0, t.yaw, 0), M.Wood, Color3.new(0.2, 0.16, 0.12), { clear = 1, shadow = false, name = "Trunk", surface = "wood" })
		end
	end
	return n
end

return Build
