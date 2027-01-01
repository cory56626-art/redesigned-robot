--!strict
-- Puts up a building from its drawing: walls with a skin on each side, linings and trim, floors, a roof, doors and
-- windows that work, and the furniture. Also the terrain and the wood.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Finish = require(Shared.Finish)
local Plan = require(Shared.Plan)
local Land = require(Shared.Land)
local Hash = require(Shared.Hash)
local Trunks = require(Shared.Trunks)
local Lettering = require(Shared.Lettering)

local Build = {woodlot={} :: {{at:Vector3,trunk:BasePart,crown:BasePart,k:number}}}

local Kit = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
local Woods = ReplicatedStorage:WaitForChild("Woods") -- (what grows; the kit has a plain one of each, by the same name)
Finish.sheen() -- before anybody has any of it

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

export type Look = { solid: boolean?, shape: string?, clear: number?, shadow: boolean?, loss: number?, surface: string?, name: string?, outside: boolean?, finish: string? }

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
	Finish.grain(p, look.outside)
	if look.finish then
		p.MaterialVariant = look.finish -- (Finish has them: "Glaze" is glass, and water that's stood)
	end
	p.Parent = parent
	return p
end
Build.part = part
Build.dressed = {} :: { [number]: BasePart } -- the furniture, by the house it's in and where it comes in the plan

-- A model from the kit, standing on its own bottom at a place
function Build.prop(name: string, at: CFrame, scale: number?, parent: Instance?): BasePart
	local from = Woods:FindFirstChild(name) or Kit:FindFirstChild(name)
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
	barrel = { surface = "metal" }, barrel2 = { surface = "metal" }, rainbarrel = { surface = "wood" }, generator = { surface = "metal" }, vise = { surface = "metal" }, benchkit = { surface = "wood" }, car = { surface = "metal", search = "car" }, propane = { surface = "metal" }, toolbox = { surface = "metal", search = "toolbox" },
	counter = { surface = "wood", search = "kitchen" }, drawers = { surface = "wood", search = "house" }, dresser = { surface = "wood", search = "house" }, nightstand = { surface = "wood", search = "bedside" }, crate = { surface = "wood", search = "hardware" }, crate2 = { surface = "wood", search = "hardware" },
	shelves = { surface = "wood", search = "bathroom" }, bookshelf = { surface = "wood" }, mailbox = { surface = "metal", search = "scrap" }, knot = { surface = "set" }, tyre = { surface = "carpet" }, rags = { surface = "cloth" },
	-- the town's
	counter2 = { surface = "wood", search = "till" }, register = { surface = "metal" }, gondola1 = { surface = "metal", search = "shelf" }, gondola2 = { surface = "metal", search = "leavings" }, freezer = { surface = "metal", search = "leavings" }, medcabinet = { surface = "wood", search = "drug" },
	display = { surface = "wood" }, rack = { surface = "metal", search = "hardware" }, nailbins = { surface = "wood", search = "nails" }, toolchest = { surface = "metal", search = "tools" }, lockers = { surface = "metal", search = "locker" }, desk = { surface = "metal", search = "desk" },
	desk2 = { surface = "wood" }, chair3 = { surface = "metal" }, cart = { surface = "metal", search = "hardware" }, seats = { surface = "cloth" }, pew = { surface = "wood" }, booth = { surface = "cloth" }, jukebox = { surface = "wood" }, exam = { surface = "cloth" }, cot = { surface = "cloth" },
	wheelchair = { surface = "metal" }, sedan1 = { surface = "metal", search = "car" }, sedan2 = { surface = "metal", search = "car" }, pickup = { surface = "metal", search = "car" }, bus = { surface = "metal" }, dumpster = { surface = "metal", search = "scrap" }, bin = { surface = "metal", search = "scrap" },
	suitcase = { surface = "cloth", search = "house" }, welder = { surface = "metal" }, pump = { surface = "metal" }, hydrant = { surface = "metal" }, streetlamp = { surface = "metal" }, utility = { surface = "metal" }, payphone = { surface = "metal" }, barrier = { surface = "stone" }, cement = { surface = "stone" },
	rubble = { surface = "stone" }, bell = { surface = "metal" }, reels = { surface = "metal" }, handtruck = { surface = "metal" }, stoplight = { surface = "metal" }, shutter = { surface = "metal" }, grave1 = { surface = "stone" }, grave2 = { surface = "stone" }, steeple = { surface = "wood" },
	-- the harbour's
	creel = { surface = "wood" }, creels = { surface = "wood" }, net1 = { surface = "cloth" }, net2 = { surface = "cloth" }, kelp1 = { surface = "leaves" }, kelp2 = { surface = "leaves" }, bollard = { surface = "metal" }, coil = { surface = "cloth" }, anchor = { surface = "metal" },
	crane = { surface = "metal" }, winch = { surface = "metal" }, foghorn = { surface = "metal" }, line = { surface = "metal", search = "line" }, tins = { surface = "metal", search = "tins" }, timeclock = { surface = "metal" }, oilskins = { surface = "cloth", search = "oilskins" }, retort = { surface = "metal" },
	bunks = { surface = "metal", search = "bunk" }, ice = { surface = "stone" }, floats = { surface = "metal" }, lifebuoy = { surface = "cloth" }, fishbox = { surface = "wood", search = "scrap" }, firepit = { surface = "stone" }, toolcart = { surface = "metal", search = "tools" }, gastank = { surface = "metal" },
	boulder1 = { surface = "stone" }, boulder2 = { surface = "stone" }, boulder3 = { surface = "stone" }, wreck = { surface = "wood" }, skiff = { surface = "wood" }, skiff2 = { surface = "wood" },
}
-- how much of its height gets in your way, for what you can see over or lean across
local LOW: { [string]: number } = { bed = 0.5, chair = 0.62, chair2 = 0.62, chair3 = 0.62, cot = 0.95, booth = 0.55, wheelchair = 0.6, exam = 0.9 }

Build.bumps = {} :: { [BasePart]: BasePart } -- the plain box that does the bumping, for whatever's got one
-- pool: what might be in it, if that isn't what's usually in one; "" for nothing
function Build.furnish(name: string, at: CFrame, scale: number?, solid: boolean?, pool: string?): (BasePart, BasePart?)
	local p = Build.prop(name, at, scale)
	local bump: BasePart? = nil
	local about = FURNITURE[name]
	if name:match("^boulder%d") then p:SetAttribute("Resource", "stone") end
	p:SetAttribute("Surface", if about then about.surface else "wood")
	p.CanQuery = true
	if solid then
		-- a plain box does the bumping; the model only has to look right
		local s = p.Size
		local tall = LOW[name] or 0.96
		local box = part(folders.Dress, Vector3.new(s.X * 0.94, s.Y * tall, s.Z * 0.94), p.CFrame * CFrame.new(0, if LOW[name] then -s.Y * (1 - tall) / 2 else 0, 0), M.Wood, Color3.new(), { clear = 1, shadow = false, name = "Block" })
		box.CanQuery = false
		bump = box
		Build.bumps[p] = box
	end
	if name == "benchkit" then
		p:SetAttribute("Use", "bench")
		CollectionService:AddTag(p, "Use")
	elseif name == "stove" then
		p:SetAttribute("Use", "stove")
		CollectionService:AddTag(p,"Heat")
		p:SetAttribute("Gas", 0)
		CollectionService:AddTag(p, "Use")
	end
	local holds = pool or (about and about.search) or ""
	if holds ~= "" then
		p:SetAttribute("Use", "search")
		p:SetAttribute("Pool", holds)
		CollectionService:AddTag(p, "Use")
	end
	return p, bump
end

-- How big something from the kit is
function Build.sizeOf(name: string): Vector3
	local from = Kit:FindFirstChild(name)
	if not from then
		error("no such prop: " .. name)
	end
	return (from :: BasePart).Size
end

export type Hand = { color: Color3?, font: string?, scale: number?, pos: UDim2?, size: UDim2?, rot: number?, clear: number?, px: number?, far: number?, kind: string? }

-- Words somebody left, on one face of a part
-- what sort of hand it's in, going by the type it'd be set in otherwise
local KIND: { [string]: string } = { PermanentMarker = "chalk", Merriweather = "serif", HighwayGothic = "road", SpecialElite = "typed", Oswald = "tall", PatrickHand = "live" } -- live: it's written over as the days go by, so it can't be a picture

-- Which picture it is: what it says, how, how big, and what it's on (tools/lettering.py draws them, and looks for them by this)
function Build.hand(on: BasePart, face: Enum.NormalId, text: string, o: Hand): (string, any)
	local s = on.Size
	local w = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then s.Z else s.X
	local h = if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then s.Z else s.Y
	local kind = o.kind or KIND[string.match(o.font or "PermanentMarker", "(%w+)%.json") or "PermanentMarker"] or "serif"
	-- a sign's painted all over; words on something else are only the words, and so's whatever's put on a sign after
	local board = on.Transparency < 0.5 and on.Name ~= "Flag" and (kind == "serif" or kind == "road" or kind == "tall")
	for _, d in on:GetChildren() do
		if d:IsA("Decal") and d.Face == face then
			board = false
		end
	end
	local ink, back = o.color, on.Color
	local key = string.format("%s|%s|%.1fx%.1f|%d%s", kind, text, w, h, math.round(o.rot or 0), if board then string.format("|%d,%d,%d", back.R * 255 + 0.5, back.G * 255 + 0.5, back.B * 255 + 0.5) else "")
	local size, pos = o.size or UDim2.fromScale(1, 1), o.pos or UDim2.fromScale(0, 0)
	return key, { key = key, kind = kind, text = text, w = w, h = h, rot = math.round(o.rot or 0), bg = board, col = ink and { ink.R, ink.G, ink.B } or nil, back = { back.R, back.G, back.B }, size = { size.X.Scale, size.Y.Scale }, pos = { pos.X.Scale, pos.Y.Scale } }
end

-- Writes on the side of something
function Build.words(on: BasePart, face: Enum.NormalId, text: string, o: Hand)
	local key, x = Build.hand(on, face, text, o)
	local picture = if x.kind == "live" then nil else Lettering[key]
	if picture then
		local n = 0
		for _, d in on:GetChildren() do
			if d:IsA("Decal") then
				n += 1
			end
		end
		local d = Instance.new("Decal")
		d.Name = "Words"
		d.Face = face
		d.Texture = "rbxassetid://" .. picture
		d.ZIndex = 1 + n
		d.Parent = on
		if x.kind == "typed" then
			on.Transparency = 1 -- (the paper's in the picture, torn edges and all)
			on.CastShadow = false
		end
		return
	end
	-- nobody's drawn this one yet
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = o.px or 50
	g.LightInfluence = 1
	g.MaxDistance = o.far or 90
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = o.size or UDim2.fromScale(1, 1)
	l.Position = o.pos or UDim2.fromScale(0, 0)
	l.Rotation = o.rot or 0
	l.FontFace = Font.new(o.font or "rbxasset://fonts/families/PermanentMarker.json")
	l.TextColor3 = o.color or Color3.fromRGB(222, 218, 204)
	l.TextTransparency = o.clear or 0.12
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = text
	l.Parent = g
	g.Parent = on
end

local DOOR_HEAD, ARCH_HEAD, WINDOW_HEAD, SILL = 7, 7.3, 7.2, 2.9
local function headOf(g: Plan.Gap): number
	return g.head or (if g.kind == "window" then WINDOW_HEAD elseif g.kind == "arch" then ARCH_HEAD elseif g.kind == "bars" then 8 else DOOR_HEAD)
end

export type Opening = {
	id: number, house: number, kind: string, model: Model, pos: Vector3, normal: Vector3, a: number, b: number, width: number, sill: number, head: number,
	cf: CFrame, -- at floor height in the middle of the gap, looking along -normal
	leaf: BasePart?, glass: BasePart?, colour: Color3, ajar: number,
}

type Put = (size: Vector3, at: CFrame, material: Enum.Material, color: Color3, o: Look?) -> BasePart

-- A roof with its ridge along x, or along z if that's how it was drawn
function Build.gable(putting: Put, plan: Plan.Blueprint, built: Plan.Built)
	local H, x0, z0, x1, z1 = plan.height, built.x0, built.z0, built.x1, built.z1
	local quarter = CFrame.identity
	if plan.ridge == "z" then
		x0, z0, x1, z1 = -built.z1, built.x0, -built.z0, built.x1
		quarter = CFrame.Angles(0, math.pi / 2, 0)
	end
	local function put(size: Vector3, at: CFrame, material: Enum.Material, color: Color3, o: Look?): BasePart
		return putting(size, quarter * at, material, color, o)
	end
	local siding = (M :: any)[plan.sidingMaterial or "WoodPlanks"] :: Enum.Material
	local trim = rgb(plan.trim)
	local pitch = math.rad(plan.roofPitch)
	local half = (z1 - z0) / 2
	local over = 1.5
	local rise = math.tan(pitch) * half
	local ridge = H + 0.3 + rise
	local zc, xc = (z0 + z1) / 2, (x0 + x1) / 2
	local slope = (half + over) / math.cos(pitch)
	local over_ = (M :: any)[plan.roofMaterial or "RoofShingles"] :: Enum.Material
	for side = -1, 1, 2 do
		local mid = CFrame.new(xc, ridge - math.tan(pitch) * (half + over) / 2 + 0.2, zc + side * (half + over) / 2) * CFrame.Angles(side * pitch, 0, 0)
		put(Vector3.new(x1 - x0 + 2.6, 0.36, slope + 0.1), mid, over_, rgb(plan.roof), { loss = 18 })
		put(Vector3.new(x1 - x0 + 2.7, 0.5, 0.2), CFrame.new(xc, ridge - math.tan(pitch) * (half + over) + 0.02, zc + side * (half + over)), M.Wood, trim, { solid = false })
		for _, x in { x0, x1 } do
			local face = if side < 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			put(Vector3.new(0.5, rise, half + 0.4), CFrame.new(x + (if x == x0 then -0.15 else 0.15), H + 0.3 + rise / 2, zc + side * (half + 0.4) / 2) * face, siding, rgb(plan.siding, 0.95), { shape = "wedge", loss = 15, outside = true })
		end
	end
	put(Vector3.new(x1 - x0 + 2.6, 0.3, 0.9), CFrame.new(xc, ridge + 0.42, zc), over_, rgb(plan.roof, 0.85), { solid = false })
	if plan.beams then
		-- what holds it up, where there's no ceiling to hide it
		local n = math.max(2, math.round((x1 - x0) / plan.beams))
		local wood, plain: Look = Color3.new(0.17, 0.145, 0.12), { solid = false, shadow = false }
		local strut = Vector3.new(half / 2, rise / 2, 0).Magnitude
		for i = 1, n - 1 do
			local x = x0 + (x1 - x0) * i / n
			put(Vector3.new(0.5, 0.7, z1 - z0), CFrame.new(x, H + 0.1, zc), M.Wood, wood, plain)
			put(Vector3.new(0.4, rise, 0.4), CFrame.new(x, H + 0.3 + rise / 2, zc), M.Wood, wood, plain)
			for side = -1, 1, 2 do
				local foot = Vector3.new(x, H + 0.4, zc)
				put(Vector3.new(0.3, 0.4, strut), CFrame.lookAt(foot + Vector3.new(0, rise / 4, side * half / 4), foot) , M.Wood, wood, plain)
				put(Vector3.new(0.4, 0.5, slope - over), CFrame.new(x, ridge - math.tan(pitch) * half / 2 - 0.3, zc + side * half / 2) * CFrame.Angles(side * pitch, 0, 0), M.Wood, wood, plain)
			end
		end
	end
end

local GLASS = Color3.new(0.055, 0.062, 0.066)

-- A flat roof, and the face the building shows the street: a cornice, windows upstairs that nobody's behind, its name
function Build.frontage(put: Put, plan: Plan.Blueprint, built: Plan.Built, F: number)
	local H, x0, z0, x1, z1 = plan.height, built.x0, built.z0, built.x1, built.z1
	local W, xc, zc = x1 - x0, (x0 + x1) / 2, (z0 + z1) / 2
	local brick = (M :: any)[plan.sidingMaterial or "Brick"] :: Enum.Material
	local trim, dark = rgb(plan.trim), rgb(plan.siding, 0.8)
	local pale = Color3.new(0.40, 0.385, 0.35)
	local dull: Look = { solid = false }
	put(Vector3.new(W, 0.5, z1 - z0), CFrame.new(xc, H + 0.62, zc), M.Concrete, rgb(plan.roof), { loss = 18 })
	-- coping along the tops of the other three walls
	for _, x in { x0 - 0.22, x1 + 0.22 } do
		put(Vector3.new(0.75, 0.22, z1 - z0 + 0.9), CFrame.new(x, H + 2, zc), M.Concrete, pale, dull)
	end
	put(Vector3.new(W + 1.2, 0.22, 0.75), CFrame.new(xc, H + 2.01, z0 - 0.22), M.Concrete, pale, dull)
	-- the back of the false front, and what holds it up
	put(Vector3.new(W, F - H - 0.8, 0.3), CFrame.new(xc, (F + H + 0.8) / 2, z1 - 0.15), brick, dark, dull)
	-- cornice
	put(Vector3.new(W + 2, 0.7, 1.5), CFrame.new(xc, F + 0.05, z1 + 0.4), M.Wood, trim, dull)
	put(Vector3.new(W + 1.4, 0.55, 0.5), CFrame.new(xc, F - 0.85, z1 + 0.7), M.Wood, trim, dull)
	for _, x in { x0 - 0.02, x1 + 0.02 } do
		put(Vector3.new(1.1, F - 0.5, 0.3), CFrame.new(x, (F - 0.5) / 2, z1 + 0.62), brick, dark, dull)
	end
	-- upstairs
	local n = plan.upper or 0
	for i = 1, n do
		local x = x0 + W * (i - 0.5) / n
		local y = H + 2.6 + (F - H - 3.4) / 2
		local tall = math.min(4.4, F - H - 4.2)
		put(Vector3.new(2.7, tall, 0.12), CFrame.new(x, y, z1 + 0.5), M.SmoothPlastic, GLASS, { solid = false, shadow = false, finish = "Glaze" })
		put(Vector3.new(2.7, 0.14, 0.2), CFrame.new(x, y, z1 + 0.52), M.Wood, trim, { solid = false, shadow = false })
		put(Vector3.new(3.4, 0.34, 0.5), CFrame.new(x, y - tall / 2 - 0.1, z1 + 0.6), M.Concrete, pale, dull)
		put(Vector3.new(3.4, 0.55, 0.3), CFrame.new(x, y + tall / 2 + 0.2, z1 + 0.55), M.Concrete, pale, dull)
		local h = Hash.at(W * 7 + n, i, 4)
		if h < 0.4 then
			-- somebody up there didn't want to see out
			for k = 0, 1 do
				put(Vector3.new(3.3, 0.75, 0.12), CFrame.new(x, y - 0.9 + k * 1.7, z1 + 0.68) * CFrame.Angles(0, 0, (h - 0.2) * 0.8 * (k * 2 - 1)), M.WoodPlanks, Color3.new(0.34, 0.29, 0.23), { solid = false, shadow = false })
			end
		end
	end
	if plan.awning then
		local wide = W - 2.6
		put(Vector3.new(wide, 0.1, 4.4), CFrame.new(xc, 9.0, z1 + 2.55) * CFrame.Angles(0.36, 0, 0), M.Fabric, rgb(plan.awning), { solid = false })
		put(Vector3.new(wide, 0.85, 0.08), CFrame.new(xc, 7.85, z1 + 4.6), M.Fabric, rgb(plan.awning, 0.85), { solid = false })
	end
	local s = plan.sign
	if s then
		local wide = math.min(W - 4, 25)
		local board = put(Vector3.new(wide, 2.1, 0.3), CFrame.new(xc, H + 1.35, z1 + 0.75), M.WoodPlanks, rgb(s.back), { solid = false })
		Build.words(board, Enum.NormalId.Back, s.text, { font = s.font or "rbxasset://fonts/families/Merriweather.json", color = rgb(s.color), size = UDim2.fromScale(0.94, 0.74), pos = UDim2.fromScale(0.03, 0.13), clear = 0.06, px = 30, far = 170 })
	end
end

-- Builds one house and returns its ways in and out. id numbers it for sound and for the map.
function Build.house(id: number, plan: Plan.Blueprint, built: Plan.Built, ground: number): (CFrame, { Opening })
	local cf = CFrame.new(plan.x, ground + plan.base, plan.z) * CFrame.Angles(0, math.rad(plan.turn), 0)
	local front = plan.front -- a shop, if it has one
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
			local h = r.high or H
			span(r.x0, h, r.z0, r.x1, h + 0.35, r.z1, M.Plaster, if r.ceiling then rgb(r.ceiling) else Color3.new(0.46, 0.45, 0.41), { loss = 14 })
		end
	end
	-- the footings
	local x0, z0, x1, z1 = built.x0, built.z0, built.x1, built.z1
	local stone = Color3.new(0.33, 0.32, 0.30)
	local footing, out = if front then M.Concrete else M.Cobblestone, if front then 0.54 else 0.45
	local deep = -plan.base - 2.5
	span(x0 - out, deep, z0 - out, x1 + out, -0.4, z0 + 0.6, footing, stone)
	span(x0 - out, deep, z1 - 0.6, x1 + out, -0.4, z1 + out, footing, stone)
	span(x0 - out, deep, z0 + 0.6, x0 + 0.6, -0.4, z1 - 0.6, footing, stone)
	span(x1 - 0.6, deep, z0 + 0.6, x1 + out, -0.4, z1 - 0.6, footing, stone)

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
			local thick = if outside then (if front then 0.5 else 0.4) else 0.28
			local n0, n1 = if side < 0 then -thick else 0, if side < 0 then 0 else thick
			local material = if outside then siding elseif room.wallMaterial then (M :: any)[room.wallMaterial] else M.Plaster
			local color = if outside then rgb(plan.siding, 0.94 + 0.1 * Hash.at(id, wi, 5)) else rgb(room.wall)
			local loss = if w.neg == 0 or w.pos == 0 then (if outside then (if front then 21 else 15) else 9) else 9
			local extra = if outside then thick else 0
			local look: Look = { loss = loss, outside = outside }
			local at = -extra
			local top = if not outside then (room.high or H) elseif front then (if along and side > 0 and w.z0 > z1 - 0.1 then front else H + 1.9) else H + 0.4 -- the outer skin runs up behind the eaves
			for _, s in w.spans do
				local g = plan.gaps[s.gap]
				local sill = if g.kind == "window" then (g.sill or SILL) else 0
				local head = headOf(g)
				bit(at, 0, n0, s.t0, top, n1, material, color, look)
				bit(s.t0, head, n0, s.t1, top, n1, material, color, look)
				bit(s.t0, 0, n0, s.t1, sill, n1, material, color, look)
				at = s.t1
			end
			bit(at, 0, n0, len + extra, top, n1, material, color, look)
			-- skirting board, and a moulding under the ceiling
			if room and not room.open and not front then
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
	for _, c in (if front then {} else { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 } }) :: { { number } } do
		local sx, sz = if c[1] == x0 then -1 else 1, if c[2] == z0 then -1 else 1
		put(Vector3.new(0.5, H, 0.5), CFrame.new(c[1] + sx * 0.2, H / 2, c[2] + sz * 0.2), M.Wood, trim, { solid = false })
	end

	if front then
		Build.frontage(put, plan, built, front)
	else
		Build.gable(put, plan, built)
	end

	-- the ways in and out
	local openings: { Opening } = {}
	for _, p in built.portals do
		local g = plan.gaps[p.gap]
		local along = p.along == "x"
		local sill = if g.kind == "window" then (g.sill or SILL) else 0
		local head = headOf(g)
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
		local outer = if front then 0.5 else 0.4
		local thickPos, thickNeg = if zpos == 0 then outer else 0.28, if zneg == 0 then outer else 0.28
		local lining = thickPos + thickNeg + 0.06
		local mid = (thickPos - thickNeg) / 2
		local dull: Look = { solid = false, shadow = false }
		if front then
			-- set back in the brick: a plain frame, a stone sill and a stone lintel
			local tall, y = head - sill, (head + sill) / 2
			for s = -1, 1, 2 do
				inn(Vector3.new(0.24, tall, 0.34), CFrame.new(s * (w / 2 - 0.12), y, mid), M.Wood, trim, dull)
			end
			inn(Vector3.new(w, 0.24, 0.34), CFrame.new(0, head - 0.12, mid), M.Wood, trim, dull)
			local outward = if zpos == 0 then thickPos elseif zneg == 0 then -thickNeg else 0
			if g.kind == "window" then
				inn(Vector3.new(w, 0.24, 0.34), CFrame.new(0, sill + 0.12, mid), M.Wood, trim, dull)
				if outward ~= 0 then
					inn(Vector3.new(w + 0.8, 0.3, 0.62), CFrame.new(0, sill - 0.13, outward * 1.05), M.Concrete, Color3.new(0.40, 0.385, 0.35), dull)
				end
			end
			if outward ~= 0 then
				inn(Vector3.new(w + 1.2, 0.62, 0.14), CFrame.new(0, head + 0.3, outward + math.sign(outward) * 0.05), M.Concrete, Color3.new(0.40, 0.385, 0.35), dull)
			end
		end
		for s = -1, if front then -2 else 1, 2 do
			inn(Vector3.new(0.1, head - sill, lining), CFrame.new(s * (w / 2 - 0.05), (head + sill) / 2, mid), M.Wood, trim, dull)
			for _, face in { thickPos + 0.05, -thickNeg - 0.05 } do
				inn(Vector3.new(0.42, head - sill + (if g.kind == "window" then 0.5 else 0.3), 0.1), CFrame.new(s * (w / 2 + 0.17), (head + sill) / 2 + (if g.kind == "window" then 0 else 0.15), face), M.Wood, trim, dull)
			end
		end
		if not front then
			for _, face in { thickPos + 0.06, -thickNeg - 0.06 } do
				inn(Vector3.new(w + 0.95, 0.45, 0.12), CFrame.new(0, head + 0.2, face), M.Wood, trim, dull)
				if g.kind == "window" then
					inn(Vector3.new(w + 0.9, 0.16, 0.36), CFrame.new(0, sill - 0.06, face + math.sign(face) * 0.12), M.Wood, trim, dull)
				end
			end
			inn(Vector3.new(w, 0.1, lining), CFrame.new(0, head - 0.05, mid), M.Wood, trim, dull)
		end
		if g.kind == "window" and not front then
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
			if g.pane then
				-- mostly glass: a frame round it, a kick board, a bar to push
				leaf.Material, leaf.MaterialVariant, leaf.Color, leaf.Transparency, leaf.CastShadow = M.Glass, "", Color3.new(0.40, 0.45, 0.44), 0.6, false
				local lw, lh = w - 0.24, head - 0.16
				for s = -1, 1, 2 do
					part(model, Vector3.new(0.42, lh, 0.24), leaf.CFrame * CFrame.new(s * (lw / 2 - 0.21), 0, 0), M.Wood, o.colour, { name = "Panel", solid = false, shadow = false })
				end
				for _, q in { { 0.5, 0.5 }, { -0.5, 1.5 } } do
					part(model, Vector3.new(lw - 0.8, q[2], 0.24), leaf.CFrame * CFrame.new(0, q[1] * (lh - q[2]), 0), M.Wood, o.colour, { name = "Panel", solid = false, shadow = false })
				end
				part(model, Vector3.new(lw - 0.8, 0.16, 0.4), leaf.CFrame * CFrame.new(0, -0.3, 0), M.Metal, Color3.new(0.38, 0.33, 0.22), { name = "Panel", solid = false, shadow = false })
			end
			for _, q in (if front then {} else { { -0.25, 0.27, 0.36 }, { 0.25, 0.27, 0.36 }, { -0.25, -0.2, 0.42 }, { 0.25, -0.2, 0.42 } }) :: { { number } } do
				part(model, Vector3.new((w - 0.24) * 0.36, (head - 0.16) * q[3], 0.27), leaf.CFrame * CFrame.new(q[1] * (w - 0.24) * 0.96, q[2] * (head - 0.16), 0), M.Wood, Color3.new(o.colour.R * 0.86, o.colour.G * 0.86, o.colour.B * 0.86), { name = "Panel", solid = false, shadow = false })
			end
			part(model, Vector3.new(0.26, 0.26, 0.26), leaf.CFrame * CFrame.new(w / 2 - 0.46, -0.35, 0.24), M.Metal, Color3.new(0.38, 0.33, 0.22), { name = "Knob", shape = "ball", solid = false, shadow = false })
			part(model, Vector3.new(0.26, 0.26, 0.26), leaf.CFrame * CFrame.new(w / 2 - 0.46, -0.35, -0.24), M.Metal, Color3.new(0.38, 0.33, 0.22), { name = "Knob", shape = "ball", solid = false, shadow = false })
		elseif g.kind == "window" then
			local h = head - sill
			local y = (head + sill) / 2
			local sash = rgb(plan.trim, 1.08)
			if front then
				-- one bar up the middle, and one across if it's a small one
				part(model, Vector3.new(0.18, h - 0.3, 0.2), world_ * CFrame.new(0, y, 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
				if w < 5 then
					part(model, Vector3.new(w - 0.4, 0.16, 0.18), world_ * CFrame.new(0, y, 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
				end
			else
				for s = -1, 1, 2 do
					part(model, Vector3.new(0.16, h - 0.1, 0.16), world_ * CFrame.new(s * (w / 2 - 0.16), y, 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
				end
				for _, k in { -0.5, 0, 0.5 } do
					part(model, Vector3.new(w - 0.3, 0.15, 0.17), world_ * CFrame.new(0, y + k * (h - 0.25), 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
				end
				part(model, Vector3.new(0.09, h - 0.2, 0.12), world_ * CFrame.new(0, y, 0), M.Wood, sash, { name = "Sash", solid = false, shadow = false })
			end
			if not g.broken then
				local pane = part(model, Vector3.new(w - 0.3, h - 0.2, 0.06), world_ * CFrame.new(0, y, 0), M.SmoothPlastic, Color3.new(0.40, 0.45, 0.45), { name = "Glass", clear = 0.66, loss = 9, shadow = false, surface = "glass", finish = "Glaze" })
				-- (not the engine's own glass: you can't see rain through that, nor the sea)
				pane.Reflectance = 0.06
				if o.a == 0 or o.b == 0 then
					CollectionService:AddTag(pane, "Pane") -- there's weather on the other side of it
				end
				o.glass = pane
			else
				Build.shards(model, world_, w, sill, head)
			end
		elseif g.kind == "bars" then
			local h, y = head - sill, (head + sill) / 2
			local n = math.floor(w / 0.72)
			for i = 1, n do
				part(model, Vector3.new(0.14, h, 0.14), world_ * CFrame.new((i - 0.5) / n * w - w / 2, y, 0), M.Metal, Color3.new(0.17, 0.165, 0.16), { name = "Bar", solid = false })
			end
			for _, k in { -0.44, 0, 0.44 } do
				part(model, Vector3.new(w, 0.2, 0.2), world_ * CFrame.new(0, y + k * h, 0), M.Metal, Color3.new(0.17, 0.165, 0.16), { name = "Bar", solid = false, shadow = false })
			end
			-- nothing gets through but looks, and arms
			local stop = part(model, Vector3.new(w, h, 0.2), world_ * CFrame.new(0, y, 0), M.Metal, Color3.new(), { name = "Bars", clear = 1, shadow = false, loss = 0.5, surface = "metal" })
			stop.CanQuery = false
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
		if g.kind ~= "arch" and g.kind ~= "bars" then
			CollectionService:AddTag(model, "Use")
			model:SetAttribute("Use", g.kind)
		end
		table.insert(openings, o)
	end

	-- furniture
	local hasGas = Hash.at(id, 41, 7) < 0.55
	local tankPlaced = false
	for i, d in plan.dress do
		local yaw = (if d.face then FACE[d.face] else 0) + math.rad(d.turn or 0)
		local at = cf * CFrame.new(d.x, d.y or 0, d.z) * CFrame.Angles(0, yaw, 0)
		if d.tilt then
			at *= CFrame.Angles(math.rad(d.tilt[1]), math.rad(d.tilt[2]), math.rad(d.tilt[3]))
		end
		local p = Build.furnish(d.prop, at, d.scale, d.solid, d.pool)
		p:SetAttribute("Spot", i)
		Build.dressed[id * 1000 + i] = p
		if d.prop == "stove" then
			p:SetAttribute("Gas", if hasGas then 12 else 0)
			if hasGas and not tankPlaced then
				tankPlaced = true
				local dx0, dx1 = math.abs(d.x - built.x0), math.abs(built.x1 - d.x)
				local dz0, dz1 = math.abs(d.z - built.z0), math.abs(built.z1 - d.z)
				local best = math.min(dx0, dx1, dz0, dz1)
				local tx, tz = d.x, d.z
				if best == dx0 then
					tx = built.x0 - 3.2
				elseif best == dx1 then
					tx = built.x1 + 3.2
				elseif best == dz0 then
					tz = built.z0 - 3.2
				else
					tz = built.z1 + 3.2
				end
				local wp = cf:PointToWorldSpace(Vector3.new(tx, 0, tz))
				Build.furnish("propane", CFrame.new(wp.X, Land.height(wp.X, wp.Z), wp.Z), 1.25, true)
			end
		end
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
	Finish.ground()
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
					-- nobody will ever see over the tops of the hills
					local void = Land.outside(x, z) > 60
					local h = if void then -1e3 else Land.height(x, z)
					local m = if void then M.Air else Land.material(x, z)
					local sea = if void then -1e3 else Land.water(x, z, 0)
					for j = 1, ny do
						local base = y0 + (j - 1) * 4
						-- measured on Roblox's servers: ground lies two studs above the bottom of its last cell, plus what fills it; water doesn't
						local o = math.clamp((h - 2 - base) / 4, 0, 1)
						local l = math.clamp((sea - base) / 4, 0, 1)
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
	-- and past the end of the land, water
	local s = Land.SEA
	terrain:FillBlock(CFrame.new((s.x0 + s.x1) / 2, -6, (hi.Z + s.z1) / 2), Vector3.new(s.x1 - s.x0, 12, s.z1 - hi.Z), M.Water)
end

function Build.plants(pause: () -> (), built: (number, number) -> boolean)
	local n = 0
	for _, t in Land.plants(built) do
		n += 1
		if n % 120 == 0 then
			pause()
		end
		local small = t.kind == "fern" or t.kind == "tuft" or t.kind == "thicket"
		-- the trunk goes on the spot, and the rest of the tree wherever that puts it
		local wood = Trunks[t.kind]
		local off = if wood then CFrame.new(-wood.x * t.scale, 0, -wood.z * t.scale) else CFrame.identity
		local p = Build.prop(t.kind, CFrame.new(t.at) * CFrame.Angles(0, t.yaw, 0) * CFrame.Angles((Hash.at(n, 8) - 0.5) * 0.05, 0, (Hash.at(n, 9) - 0.5) * 0.05) * off, t.scale, folders.Plants)
		p.CastShadow = not small
		if t.kind == "fern" then -- (it stands higher than the model does)
			p.Size *= Vector3.new(0.85, 1.75, 0.85)
			p.CFrame *= CFrame.new(0, p.Size.Y / 2 * (1 - 1 / 1.75), 0)
		end
		if t.kind == "rock1" then
			p:SetAttribute("Resource", "stone")
			p.CanCollide, p.CanQuery = true, true
			p:SetAttribute("Surface", "stone")
			p.CFrame *= CFrame.new(0, -p.Size.Y * 0.3, 0)
		elseif not small then
			local r = (if string.sub(t.kind, 1, 4) == "pine" then 3.0 elseif string.sub(t.kind, 1, 4) == "snag" then 2.0 else 1.0) * t.scale
			local high = math.min(18, p.Size.Y + 0.5) -- (some of them aren't)
			local trunk = part(folders.Trunks, Vector3.new(r, high, r), CFrame.new(t.at + Vector3.new(0, high / 2 - 1, 0)) * CFrame.Angles(0, t.yaw, 0), M.Wood, Color3.new(0.2, 0.16, 0.12), { clear = 1, shadow = false, name = "Trunk", surface = "wood" })
			trunk:SetAttribute("Resource", "wood")
			table.insert(Build.woodlot,{at=t.at,trunk=trunk,crown=p,k=t.scale})
		end
	end
	return n
end

return Build
