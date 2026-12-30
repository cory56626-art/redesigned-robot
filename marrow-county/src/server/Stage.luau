--!strict
-- What a street's made of, whichever street it is: boards with writing on, pavements, lamps, signs that swing, poles with
-- lines between them, steps, porches, and buildings nobody can get into.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Shared = ReplicatedStorage.Shared
local Draw = require(Shared.Draw)
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Plan = require(Shared.Plan)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)

local Stage = { WALK = 0.35 } -- how much higher the pavement is than the street

local M = Enum.Material
local part, words = Build.part, Build.words
local PALE, IRON = Color3.fromRGB(104, 101, 94), Color3.fromRGB(34, 34, 36)
local SODIUM = Color3.fromRGB(255, 158, 74)
local CHALK = Color3.fromRGB(220, 217, 203)

export type At = (u: number, v: number, y: number?, turn: number?) -> CFrame

-- Says where things are from a place: u east of it, v south of it, y above whatever ground there is there
function Stage.at(o: Vector3): At
	return function(u: number, v: number, y: number?, turn: number?): CFrame
		local x, z = o.X + u, o.Z + v
		return CFrame.new(x, Land.height(x, z) + (y or 0), z) * CFrame.Angles(0, math.rad(turn or 0), 0)
	end
end

function Stage.rgb(c: { number }, k: number?): Color3
	local m = k or 1
	return Color3.new(math.clamp(c[1] * m, 0, 1), math.clamp(c[2] * m, 0, 1), math.clamp(c[3] * m, 0, 1))
end

-- a painted board, lettered on one side
function Stage.board(cf: CFrame, w: number, h: number, back: Color3, text: string, ink: Color3, font: string?): BasePart
	local b = part(Build.folders.Dress, Vector3.new(w, h, 0.16), cf, M.WoodPlanks, back, { solid = false, surface = "wood" })
	words(b, Enum.NormalId.Back, text, { font = font, color = ink, size = UDim2.fromScale(0.9, 0.84), pos = UDim2.fromScale(0.05, 0.08), clear = 0.08, far = 130 })
	return b
end

-- words with nothing behind them
function Stage.scrawl(cf: CFrame, w: number, h: number, text: string, tilt: number?, kind: string?)
	local b = part(Build.folders.Dress, Vector3.new(w, h, 0.04), cf, M.Wood, Color3.new(), { clear = 1, solid = false, shadow = false, name = "Words" })
	words(b, Enum.NormalId.Back, text, { kind = kind or "brush", color = CHALK, clear = 0.1, rot = tilt, px = 40, far = 90 })
end

-- something heavy, left standing. The infected go round it
function Stage.stand(name: string, cf: CFrame, scale: number?, pool: string?): BasePart
	local p = Build.furnish(name, cf, scale, true, pool)
	Footing.block(cf, p.Size * 0.96)
	return p
end

function Stage.post(cf: CFrame, w: number, h: number, material: Enum.Material?, color: Color3?): BasePart
	return part(Build.folders.Dress, Vector3.new(w, h, w), cf * CFrame.new(0, h / 2, 0), material or M.Wood, color or Color3.fromRGB(62, 52, 43), { surface = "wood" })
end

-- A stretch of pavement in slabs, no two quite level
local slabs = 0
function Stage.pave(o: Vector3, u0: number, v0: number, u1: number, v1: number, up: number?, step: number?, tint: Color3?)
	local along = u1 - u0 > v1 - v0
	local len, wide = if along then u1 - u0 else v1 - v0, if along then v1 - v0 else u1 - u0
	local n = math.max(1, math.round(len / (step or 13)))
	local top = up or Stage.WALK
	local tone_ = tint or PALE
	for i = 1, n do
		slabs += 1
		local h, tone = Hash.at(slabs, 1), 0.9 + 0.2 * Hash.at(slabs, 2)
		local m = (i - 0.5) / n * len
		local c = Vector3.new(o.X + (if along then u0 + m else (u0 + u1) / 2), o.Y + top - 0.3 + (h - 0.5) * 0.07, o.Z + (if along then (v0 + v1) / 2 else v0 + m))
		local size = if along then Vector3.new(len / n - 0.07, 0.6, wide) else Vector3.new(wide, 0.6, len / n - 0.07)
		part(Build.folders.Dress, size, CFrame.new(c) * CFrame.Angles((Hash.at(slabs, 3) - 0.5) * 0.006, 0, (Hash.at(slabs, 4) - 0.5) * 0.006), M.Concrete, Color3.new(tone_.R * tone, tone_.G * tone, tone_.B * tone), { shadow = false, surface = "stone", name = "Slab" })
	end
	Footing.deck(CFrame.new(o.X + (u0 + u1) / 2, o.Y + top - 0.3, o.Z + (v0 + v1) / 2), Vector3.new(u1 - u0, 0.6, v1 - v0))
end

-- A light that comes up when the Hum does
function Stage.glow(bulb: BasePart, tone: Color3, range: number, lit: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = tone, range, lit, false
	l:SetAttribute("Full", lit)
	l.Parent = bulb
	CollectionService:AddTag(bulb, "Lamp")
end

-- A street lamp. The power's been off for weeks; some of them come on regardless
function Stage.lamp(where: CFrame, lit: number, lean: number?)
	local cf = where * CFrame.Angles(0, 0, lean or 0)
	Build.prop("streetlamp", cf, 1)
	part(Build.folders.Dress, Vector3.new(0.7, 9, 0.7), cf * CFrame.new(0, 4.5, 0), M.Metal, IRON, { clear = 1, shadow = false, name = "Block", surface = "metal" })
	Footing.tree(cf.Position, 0.45)
	if lit > 0 then
		-- the panes themselves: the glass in the model is painted on
		local bulb = part(Build.folders.Dress, Vector3.new(1.06, 1.02, 1.02), cf * CFrame.new(0, 11.02, 0) * CFrame.Angles(0, 0, math.pi / 2), M.Neon, SODIUM, { shape = "cylinder", solid = false, shadow = false, name = "Bulb", clear = 0.3 })
		Stage.glow(bulb, SODIUM, 46, lit)
	end
end

-- Something the wind has got hold of. It turns about a line through `hinge`, as far as `much`, and makes this noise doing it
-- (with: what it moves along with: the same number, the same wind. And it's smoother about it)
function Stage.sways(p: BasePart, hinge: Vector3, axis: Vector3, much: number, song: string, way: string?, with: number?)
	p.CanCollide, p.CanQuery = false, false
	p:SetAttribute("Hinge", hinge)
	p:SetAttribute("Axis", axis)
	p:SetAttribute("Much", much)
	p:SetAttribute("Song", song)
	p:SetAttribute("Way", way or "swing")
	if with then
		p:SetAttribute("Seed", with)
		p:SetAttribute("Smooth", true)
	end
	CollectionService:AddTag(p, "Sways")
end

-- Something that makes a noise every so often, `every` being about how many seconds apart. when: "wind", oftener the more
-- of it there is; "swell", as a big one goes over, if the sea's as high as `sea`; or nothing, whatever the weather
function Stage.song(at: Vector3, name: string, every: number, when: string?, vol: number?, sea: number?)
	local a = Instance.new("Attachment")
	a.Name = "Song"
	a:SetAttribute("Song", name)
	a:SetAttribute("Every", every)
	a:SetAttribute("When", when or "")
	a:SetAttribute("Vol", vol or 1)
	a:SetAttribute("Sea", sea or -99)
	a.Parent = workspace.Terrain
	a.WorldPosition = at
	CollectionService:AddTag(a, "Song")
end

-- A sign on a bracket, out over the pavement. at: where the bracket meets the wall, looking out from it
function Stage.hung(cf: CFrame, w: number, h: number, back: Color3, text: string, ink: Color3, font: string)
	part(Build.folders.Dress, Vector3.new(0.16, 0.16, w + 1.3), cf * CFrame.new(0, 0, (w + 1.3) / 2), M.Metal, IRON, { solid = false, shadow = false })
	part(Build.folders.Dress, Vector3.new(0.12, 0.12, 2.2), cf * CFrame.new(0, 0.7, 0.75) * CFrame.Angles(0.78, 0, 0), M.Metal, IRON, { solid = false, shadow = false })
	local b = part(Build.folders.Dress, Vector3.new(0.14, h, w), cf * CFrame.new(0, -0.35 - h / 2, 0.9 + w / 2), M.WoodPlanks, back, { solid = false, surface = "wood", name = "Hung" })
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		words(b, face, text, { font = font, color = ink, size = UDim2.fromScale(0.84, 0.8), pos = UDim2.fromScale(0.08, 0.1), clear = 0.08, far = 110 })
	end
	Stage.sways(b, Vector3.new(0, h / 2 + 0.3, 0), Vector3.zAxis, 0.34, "SignSwing")
end

-- A lantern on a bracket, for the wind to play with. at: where the bracket meets the wall, looking out from it. lit: somebody
-- still sees to it
local lanterns = 0
function Stage.lantern(cf: CFrame, lit: boolean)
	lanterns += 1
	local out = 2.1
	part(Build.folders.Dress, Vector3.new(0.14, 0.14, out + 0.2), cf * CFrame.new(0, 0, out / 2), M.Metal, IRON, { solid = false, shadow = false })
	part(Build.folders.Dress, Vector3.new(0.1, 0.1, 1.6), cf * CFrame.new(0, 0.55, 0.55) * CFrame.Angles(0.78, 0, 0), M.Metal, IRON, { solid = false, shadow = false })
	local tall = Build.sizeOf("lantern").Y
	local foot = cf * CFrame.new(0, -0.12 - tall, out - 0.1)
	local p = Build.prop("lantern", foot, 1)
	local top = (foot * CFrame.new(0, tall + 0.08, 0)).Position
	Stage.sways(p, p.CFrame:PointToObjectSpace(top), Vector3.xAxis, 0.24, "", nil, 100 + lanterns * 7)
	if lit then
		local flame = part(Build.folders.Dress, Vector3.new(0.13, 0.3, 0.13), p.CFrame * CFrame.new(0, -tall * 0.06, 0), M.Neon, Color3.fromRGB(255, 196, 112), { solid = false, shadow = false, name = "Flame", shape = "ball" })
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows = 24, 1.3, Color3.fromRGB(255, 178, 98), true
		l:SetAttribute("Full", 1.3)
		l.Parent = flame
		CollectionService:AddTag(flame, "Flame")
		Stage.sways(flame, flame.CFrame:PointToObjectSpace(top), flame.CFrame:VectorToObjectSpace(p.CFrame.XVector), 0.24, "", nil, 100 + lanterns * 7)
	end
end

-- Poles in a row, and the lines that sing between them
function Stage.lines(spots: { CFrame })
	local last: { Attachment }? = nil
	for i, spot in spots do
		local cf = spot * CFrame.Angles((Hash.at(8, i) - 0.5) * 0.06, 0, (Hash.at(9, i) - 0.5) * 0.06)
		local pole = Build.prop("pole", cf, 0.8)
		pole.CanCollide, pole.CanQuery = false, false
		part(Build.folders.Trunks, Vector3.new(1.1, 22, 1.1), cf * CFrame.new(0, 11, 0), M.Wood, IRON, { clear = 1, shadow = false, name = "Trunk", surface = "wood" })
		Footing.tree(cf.Position, 0.6)
		local ends: { Attachment } = {}
		for _, x in { -3.3, 3.3 } do
			local a = Instance.new("Attachment")
			a.Parent = pole
			a.WorldPosition = (pole.CFrame * CFrame.new(x, pole.Size.Y / 2 - 2.7, 0)).Position
			table.insert(ends, a)
		end
		if last then
			for k = 1, 2 do
				local from = (last :: { Attachment })[k]
				from.WorldAxis = Vector3.new(0, -1, 0)
				ends[k].WorldAxis = Vector3.new(0, 1, 0)
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = from, ends[k]
				b.Width0, b.Width1, b.FaceCamera, b.Segments = 0.09, 0.09, true, 10
				b.Color, b.LightInfluence, b.Transparency = ColorSequence.new(Color3.fromRGB(24, 24, 26)), 1, NumberSequence.new(0)
				b.CurveSize0, b.CurveSize1 = 5, 5
				b.Parent = pole
			end
		end
		last = ends
	end
end

export type Put = (size: Vector3, at: CFrame, material: Enum.Material, color: Color3, o: Build.Look?) -> BasePart

-- A window or a door that somebody shut for good: dark behind, planks across
function Stage.blind(put: Put, on: CFrame, w: number, h: number, planks: number, seed: number, trim: Color3)
	local dull: Build.Look = { solid = false, shadow = false }
	put(Vector3.new(w, h, 0.1), on * CFrame.new(0, h / 2, 0.06), M.SmoothPlastic, Color3.new(0.045, 0.05, 0.053), { solid = false, shadow = false, finish = "Glaze" })
	for s = -1, 1, 2 do
		put(Vector3.new(0.34, h + 0.3, 0.26), on * CFrame.new(s * (w / 2 + 0.1), h / 2, 0.1), M.Wood, trim, dull)
	end
	put(Vector3.new(w + 0.6, 0.4, 0.28), on * CFrame.new(0, h + 0.1, 0.1), M.Wood, trim, dull)
	for i = 1, planks do
		local a, b = Hash.at(seed, i, 1), Hash.at(seed, i, 2)
		put(Vector3.new(w + 0.7 + a * 0.6, 0.82, 0.16), on * CFrame.new((b - 0.5) * 0.4, h * (i - 0.5) / planks + (a - 0.5) * 0.3, 0.3) * CFrame.Angles(0, 0, (b - 0.5) * 0.2), M.WoodPlanks, Color3.new(0.30 + 0.1 * a, 0.255 + 0.08 * a, 0.195 + 0.06 * a), dull)
	end
end

-- One of the places you can't get into
function Stage.shut(at: At, i: number, s: Draw.Shut)
	local shop = s.front > 0
	local base = if shop then 0.55 else 1.2
	local cf = at(s.u, s.v, base, s.turn)
	local folder = Instance.new("Folder")
	folder.Name = "shut" .. i
	folder.Parent = Build.folders.Shell
	local function put(size: Vector3, where: CFrame, material: Enum.Material, color: Color3, o: Build.Look?): BasePart
		return part(folder, size, cf * where, material, color, o)
	end
	local H = if shop then 10 else 8.4
	local x, z = s.w / 2, s.d / 2
	local trim = Stage.rgb(s.trim)
	local plan: Plan.Blueprint = { name = folder.Name, x = 0, z = 0, turn = 0, base = base, height = H, rooms = {}, gaps = {}, dress = {}, siding = s.siding, trim = s.trim, roof = { 0.15, 0.15, 0.155 }, roofPitch = 38, sidingMaterial = if shop then "Brick" else "WoodPlanks", front = if shop then s.front else nil, upper = s.upper, sign = if s.sign then { text = s.sign, color = s.ink or { 0.8, 0.77, 0.67 }, back = s.back or { 0.1, 0.1, 0.1 } } else nil }
	local built: Plan.Built = { walls = {}, portals = {}, x0 = -x, z0 = -z, x1 = x, z1 = z }
	local skin = (M :: any)[plan.sidingMaterial] :: Enum.Material
	local top = if shop then H + 1.9 else H + 0.4
	put(Vector3.new(s.w + 1, top + 3, s.d + 1), CFrame.new(0, (top - 3) / 2, 0), skin, Stage.rgb(s.siding), { loss = 40, name = "Solid", outside = true })
	put(Vector3.new(s.w + 1.1, 1.2, s.d + 1.1), CFrame.new(0, -0.95, 0), M.Concrete, Color3.new(0.33, 0.32, 0.30), {})
	local face = z + 0.5
	if shop then
		put(Vector3.new(s.w + 1, s.front - top + 0.1, 0.5), CFrame.new(0, (s.front + top) / 2, z + 0.25), skin, Stage.rgb(s.siding), { loss = 21, outside = true })
		Build.frontage(put, plan, built, s.front)
		Stage.blind(put, CFrame.new(0, 0, face), 4, 7.2, 5, i * 10 + 1, trim)
		local wide = (s.w - 12) / 2
		for g = -1, 1, 2 do
			Stage.blind(put, CFrame.new(g * (3.6 + wide / 2), 2, face), wide, 6, if Hash.at(i, g + 3) > 0.5 then 6 else 4, i * 10 + 3 + g, trim)
		end
	else
		Build.gable(put, plan, built)
		Stage.blind(put, CFrame.new(-1, 0, face), 3.2, 7, 5, i * 10 + 1, trim)
		for _, w in { -x + 4, x - 5 } do
			Stage.blind(put, CFrame.new(w, 2.9, face), 3.6, 4.3, 3, i * 10 + 5 + w // 1, trim)
		end
		for g = -1, 1, 2 do
			for _, w in { -z / 2, z / 2 } do
				Stage.blind(put, CFrame.new(g * (x + 0.5), 2.9, w) * CFrame.Angles(0, g * math.pi / 2, 0), 3.4, 4.3, 3, i * 10 + 7 + g + w // 1, trim)
			end
		end
		for k = 1, 3 do
			put(Vector3.new(5, 0.8, 1.2), CFrame.new(-1, -base + base * (3 - k) / 3 - 0.4, face + (k - 0.5) * 1.1), M.Concrete, PALE, {})
		end
	end
	Nav.addBlock(cf, Vector3.new(s.w + 1, H, s.d + 1))
end

-- Steps up to a door that's higher than the ground outside it
function Stage.steps(folder: Instance, cf: CFrame, x: number, z: number, out: Vector3, base: number, wide: number, material: Enum.Material, color: Color3)
	local n = math.max(1, math.ceil(base / 0.55) - 1)
	for k = 1, n do
		local drop = base * k / (n + 1)
		local c = cf * CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z) - out) * CFrame.new(0, -drop - 0.5, (k - 0.5) * 1.15)
		part(folder, Vector3.new(wide, 1, 1.2), c, material, color, { surface = if material == M.Concrete then "stone" else "wood" })
		Footing.deck(c, Vector3.new(wide, 1, 1.2))
	end
end

-- A porch across the front of a house: from x0 to x1, this deep, with the way in at x
function Stage.porch(plan: Plan.Blueprint, cf: CFrame, front: number, x0: number, x1: number, deep: number, x: number, posts: number)
	local folder = Build.folders.Shell:FindFirstChild(plan.name) :: Folder
	local trim, wood = Stage.rgb(plan.trim), Color3.fromRGB(104, 94, 80)
	local z0, z1 = front + 0.4, front + 0.4 + deep
	local mid, w = (x0 + x1) / 2, x1 - x0
	local function put(size: Vector3, where: CFrame, material: Enum.Material, color: Color3, o: Build.Look?): BasePart
		return part(folder, size, cf * where, material, color, o)
	end
	local floor = put(Vector3.new(w, 0.3, deep), CFrame.new(mid, -0.17, (z0 + z1) / 2), M.WoodPlanks, wood, { surface = "wood", name = "Porch", loss = 10 })
	Footing.deck(floor.CFrame, floor.Size)
	put(Vector3.new(w, plan.base + 0.6, 0.2), CFrame.new(mid, -0.35 - (plan.base + 0.6) / 2, z1 - 0.25), M.WoodPlanks, Color3.fromRGB(58, 52, 45), { shadow = false })
	for i = 0, posts - 1 do
		local px = x0 + 0.5 + (w - 1) * i / (posts - 1)
		put(Vector3.new(0.46, 7.9, 0.46), CFrame.new(px, 3.9, z1 - 0.4), M.Wood, trim, { surface = "wood" })
	end
	put(Vector3.new(w, 0.4, 0.4), CFrame.new(mid, 7.7, z1 - 0.4), M.Wood, trim, { solid = false })
	put(Vector3.new(w + 1.4, 0.3, deep + 1.6), CFrame.new(mid, 8.5, (z0 + z1) / 2 + 0.2) * CFrame.Angles(0.16, 0, 0), M.RoofShingles, Stage.rgb(plan.roof), { loss = 14 })
	for _, r in { { x0, x - 2.6 }, { x + 2.6, x1 } } do
		local len, c = r[2] - r[1], (r[1] + r[2]) / 2
		if len > 1 then
			put(Vector3.new(len, 0.24, 0.32), CFrame.new(c, 2.8, z1 - 0.4), M.Wood, trim, { surface = "wood" })
			for i = 1, math.floor(len / 1.5) do
				put(Vector3.new(0.15, 2.6, 0.15), CFrame.new(r[1] + i * 1.5 - 0.6, 1.4, z1 - 0.4), M.Wood, trim, { solid = false, shadow = false })
			end
		end
	end
	Stage.steps(folder, cf, x, z1, Vector3.zAxis, plan.base, 5, M.WoodPlanks, wood)
end

-- What the doors that stand above the ground need outside them. porches: which houses have one, and what it's like
function Stage.entrances(plots: { Draw.Plot }, porches: { [string]: { number } })
	for _, p in plots do
		local plan = p.plan
		local cf = CFrame.new(plan.x, Land.height(plan.x, plan.z) + plan.base, plan.z) * CFrame.Angles(0, math.rad(plan.turn), 0)
		local folder = Build.folders.Shell:FindFirstChild(plan.name) :: Folder
		local built = Plan.derive(plan)
		local q = porches[plan.name]
		local porched = q ~= nil
		if q then
			Stage.porch(plan, cf, built.z1, q[1], q[2], q[3], q[4], q[5])
		end
		for _, q in built.portals do
			local g = plan.gaps[q.gap]
			if g.kind == "door" and (q.a == 0 or q.b == 0) then
				local out = Vector3.new(q.nx, 0, q.nz) * (if q.b == 0 then 1 else -1)
				if not (porched and q.gap == 1) and plan.base > 0.8 then
					local off = if plan.front then 0.5 else 0.42
					Stage.steps(folder, cf, q.x + out.X * off, q.z + out.Z * off, out, plan.base, g.w + (if plan.name == "church" then 4 else 1.4), M.Concrete, PALE)
				elseif plan.base > 0.3 and q.gap ~= 1 then
					-- a step at the back
					local c = cf * CFrame.new(q.x + out.X * 1.2, -0.75, q.z + out.Z * 1.2)
					part(folder, if q.nx ~= 0 then Vector3.new(1.6, 1, g.w + 1) else Vector3.new(g.w + 1, 1, 1.6), c, M.Concrete, PALE, { surface = "stone" })
				end
			end
		end
	end
end

-- one of the buildings, and where its middle is
-- how far out the front wall of it is
function Stage.front(plan: Plan.Blueprint): number
	local z = 0
	for _, r in plan.rooms do
		z = math.max(z, r.z1)
	end
	return z + 0.35
end

function Stage.building(plots: { Draw.Plot }, name: string): (Plan.Blueprint, CFrame)
	for _, p in plots do
		if p.plan.name == name then
			return p.plan, Plan.stand(p.plan, Land.height(p.plan.x, p.plan.z))
		end
	end
	error("no such building: " .. name)
end

return Stage
