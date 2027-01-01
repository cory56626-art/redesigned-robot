--!strict
-- The boat, on your side of it. The server says where she is a dozen times a second, and how much of her there is; here she's
-- put together out of that, goes where she's going in between, and rocks. Then what you can do to her, and in her: what's
-- next to go on, the tiller, the oars, over the side; what's drifting down on you; and what's got hold of the side of her.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Day = require(Shared:WaitForChild("Day"))
local Hash = require(Shared:WaitForChild("Hash"))
local Hull = require(Shared:WaitForChild("Hull"))
local Items = require(Shared:WaitForChild("Items"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Rig = require(Shared:WaitForChild("Rig"))
local Sea = require(Shared:WaitForChild("Sea"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Learned = require(script.Parent.Learned)
local Others = require(script.Parent.Others)
local Quality = require(script.Parent.Quality)
local River = require(script.Parent.River)
local Sky = require(script.Parent.Sky)
local Tide = require(script.Parent.Tide)

local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
local sin, cos, pi, abs, min, max, clamp, exp = math.sin, math.cos, math.pi, math.abs, math.min, math.max, math.clamp, math.exp
local ME = Players.LocalPlayer
local PALE, CHALK = Color3.fromRGB(198, 202, 200), Color3.fromRGB(214, 212, 202)

type Piece = { part: BasePart, at: CFrame, what: string, full: Vector3?, cut: boolean? }
type Log = { it: Instance, part: BasePart, seed: number }
type Clung = { mesh: MeshPart, w: Walker.Walker, side: number, z: number, was: number, up: number, off: number?, t: number, seed: number }
type Choice = any

local Boat = {
	model = nil :: Instance?, cf = Hull.STOCKS, phase = "stocks", fit = Hull.fresh(), name = "", cracks = 0, hold = 0,
	x = Hull.SLIP, z = Hull.STOCKS.Z, yaw = pi, v = 0, w = 0, afloat = 0,
	seat = nil :: number?, who = {} :: { [number]: number }, -- which place is yours; and whose each of them is, by UserId
	out = nil :: { at: Vector3, dry: boolean }?, -- where you'd be if you got out
	near = 1e9, rowing = 0, sculling = false, steer = 0, lost = false, aground = false, skipped = false,
}

local folder: Folder
local pieces: { Piece } = {}
local oars: { Piece } = {}
local tiller: Piece?, lamp: Piece?, glow: PointLight? = nil, nil, nil
local transom: BasePart? = nil
local drawing: { paint: () -> () }? = nil
local clock, heard, jumped, sentAt, outIn, creakIn, slapIn, groundAt = 0, 0, 0, 0, 0, 3, 1, -99
local lastAt, lastWay = Vector3.zero, Vector3.zero
local drawn = ""
local ahead_: { fit: Hull.Fit, counts: { [string]: number }, tools: { any }, till: number, was: string }? = nil -- how it'll be once the server's heard
local logs: { [Instance]: Log } = {}
local clung: { [number]: Clung } = {}
local water: Ear.Loop? = nil
local pale: Frame? = nil
local white = 0
local raised = -1 -- how far up the mast is, and then the sail
local strokes = { 0, 0, 0, 0 } -- where everybody's oar is, in strokes
local pulling = { 0, 0, 0, 0 }
local worth: { [string]: boolean } = {} -- what's come up that somebody'd want telling about
local hush = 0 -- seconds since you last did anything else with your hands

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide = false, false, false, false
	p.CastShadow = Quality.level.shadows
end

local function prop(name: string): BasePart?
	local from = (ReplicatedStorage :: any).Kit.Props:FindFirstChild(name)
	if not from then
		return nil
	end
	local p = from:Clone() :: BasePart
	p.Name = name
	plain(p)
	p.Parent = folder
	return p
end

-- What there is of her --------------------------------------------------------------------------------------------------------

local function add(what: string, mesh: string, at: CFrame, list: { Piece }?): Piece?
	local p = prop(mesh)
	if not p then
		return nil
	end
	local x: Piece = { part = p, at = at * CFrame.new(0, p.Size.Y / 2, 0), what = what }
	table.insert(list or pieces, x)
	return x
end

local function strip(size: Vector3, at: CFrame, color: Color3)
	local p = Instance.new("Part")
	p.Name = "Mark"
	p.Size, p.Color, p.Material = size, color, Enum.Material.Wood
	plain(p)
	p.CastShadow = false
	p.Parent = folder
	table.insert(pieces, { part = p, at = at, what = "mark" })
end

-- Where the nth of them went: a split, with daylight through it
local SPLITS = { Vector3.new(-2.5, 1.75, 2.1), Vector3.new(2.5, 1.5, -0.4), Vector3.new(-2.15, 1.6, -3.4), Vector3.new(2.2, 1.8, 5.2), Vector3.new(-2.55, 1.35, -0.7), Vector3.new(1.75, 1.7, -5) }
local function split(i: number): Vector3
	return SPLITS[(i - 1) % #SPLITS + 1]
end

-- Her name, across the back of her, a letter at a time: whoever painted it did
local function paintName()
	if transom then
		transom:Destroy()
		transom = nil
	end
	if Boat.name == "" then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Name"
	p.Size, p.Transparency = Vector3.new(3.1, 0.62, 0.05), 1
	plain(p)
	p.CastShadow = false
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize, g.LightInfluence, g.MaxDistance = Vector2.new(310, 62), 1, 120
	-- half of it each side of the rudder: where there's a gap in it, if it's anywhere near the middle
	local all: { number } = {}
	for _, code in utf8.codes(Boat.name) do
		table.insert(all, code)
	end
	local n = #all
	local half = math.ceil(n / 2)
	for i, code in all do
		if code == 32 and abs(i - (n + 1) / 2) <= max(1, n * 0.2) then
			half = i
		end
	end
	local wide = min(0.445 / max(half - (if all[half] == 32 then 1 else 0), n - half, 1), 0.1)
	for i, code in all do
		local x = if i <= half then 0.445 - wide * (half - i + (if all[half] == 32 then 0 else 1)) else 0.555 + wide * (i - half - 1)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(wide * 1.5, 1)
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(x + 0.5 * wide, 0.5 + 0.07 * (Hash.at(i, code, 5) - 0.5))
		l.Rotation = 7 * (Hash.at(i, code, 7) - 0.5)
		l.FontFace = Font.new("rbxasset://fonts/families/PatrickHand.json", Enum.FontWeight.Bold)
		l.TextSize = clamp(wide * 620, 20, 50) * (0.95 + 0.1 * Hash.at(i, code, 3))
		l.TextColor3 = Color3.fromRGB(216, 208, 184)
		l.TextTransparency = 0.1 + 0.16 * Hash.at(i, code, 9)
		l.Text = utf8.char(code)
		l.Parent = g
	end
	g.Parent = p
	p.Parent = folder
	transom = p
end

local function build()
	for _, x in pieces do
		x.part:Destroy()
	end
	for _, x in oars do
		x.part:Destroy()
	end
	table.clear(pieces)
	table.clear(oars)
	tiller, lamp, glow = nil, nil, nil
	local fit, parts = Boat.fit, Hull.PARTS
	if fit.planks >= 12 and fit.tar >= 3 then
		add("hull", parts.hull.mesh, CFrame.new(parts.hull.at))
	else
		add("frame", parts.frame.mesh, CFrame.new(parts.frame.at))
		for i = 1, fit.planks do
			local x = add("plank", "boat_plank" .. i, CFrame.new(Hull.PLANKS[i]))
			if x and i <= fit.tar * Hull.STRAKE then
				x.part.Color = Color3.fromRGB(92, 84, 76) -- (it's the wood that shows, and not much of that)
			end
		end
	end
	tiller = add("tiller", parts.tiller.mesh, Hull.TILLER)
	if fit.mast > 0 then
		add("mast", parts.mast.mesh, CFrame.new(Hull.STEP + parts.mast.at))
		-- and the same, lying down the length of her: it's too tall for the door
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Size, p.Material, p.Color = "Spar", Enum.PartType.Cylinder, Vector3.new(13.4, 0.36, 0.36), Enum.Material.Wood, Color3.fromRGB(126, 104, 78)
		plain(p)
		p.Parent = folder
		table.insert(pieces, { part = p, at = CFrame.new(0, 6.7, 0) * CFrame.Angles(0, 0, pi / 2), what = "spar" })
	end
	if fit.sail > 0 then
		if fit.mast > 0 then
			add("sail", parts.sail.mesh, CFrame.new(Hull.STEP + UP * Hull.YARD + parts.sail.at))
		end
		-- rolled up in the bottom of her till there's something to haul it up
		add("furl", parts.furl.mesh, CFrame.new(Vector3.new(-1.25, Hull.SEAT + 0.12, 1)) * CFrame.Angles(0, pi / 2, 0) * CFrame.new(parts.furl.at))
	end
	if fit.lamp > 0 then
		lamp = add("lamp", parts.lamp.mesh, CFrame.new(Hull.STERN + parts.lamp.at))
		if lamp then
			local l = Instance.new("PointLight")
			l.Range, l.Brightness, l.Color, l.Shadows = 24, 0, Color3.fromRGB(255, 196, 120), false
			l.Parent = lamp.part
			glow = l
		end
	end
	for i = 1, fit.oars do
		add("oar", parts.oar.mesh, CFrame.identity, oars)
	end
	for i = 1, Boat.cracks do
		local at = split(i)
		local s = math.sign(at.X)
		for k = 0, 2 do
			strip(Vector3.new(0.07, 0.07 + 0.05 * (k % 2), 1.5 - 0.4 * k), CFrame.new(at + Vector3.new(-s * 0.03, 0.1 * (k - 1), 0.28 * (k - 1))) * CFrame.Angles(0.1 * (k - 1), 0, 0), Color3.fromRGB(28, 23, 19))
		end
		strip(Vector3.new(0.09, 0.3, 0.12), CFrame.new(at + Vector3.new(0, 0.05, 0.6)) * CFrame.Angles(0.5, 0, 0.3 * s), Color3.fromRGB(150, 122, 84))
	end
	paintName()
end

-- What she's stood on, till somebody knocks it out from under her
local blocks: { BasePart } = {}
local function propped(up: boolean)
	if not up then
		for _, p in blocks do
			p:Destroy()
		end
		table.clear(blocks)
	elseif #blocks == 0 then
		local function block(size: Vector3, at: CFrame, shade: number)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Material = "Block", size, Enum.Material.Wood
			p.Color = Color3.fromRGB(118 * shade, 98 * shade, 74 * shade)
			plain(p)
			p.CFrame = Hull.STOCKS * at
			p.Parent = folder
			table.insert(blocks, p)
		end
		for i, z in { -5.2, 0.3, 6 } do
			block(Vector3.new(2.6, 0.72, 0.8), CFrame.new(0.1 * (i - 2), -1.2, z) * CFrame.Angles(0, 0.05 * (i - 2), 0), 0.8)
			block(Vector3.new(1.5, 0.84, 0.66), CFrame.new(-0.12 * (i - 2), -0.42, z) * CFrame.Angles(0, -0.07 * (i - 2), 0), 1)
		end
		-- and a shore each side, to keep her off her ear
		for s = -1, 1, 2 do
			for _, z in { -2.4, 3.6 } do
				block(Vector3.new(0.34, 3.3, 0.34), CFrame.new(s * 3, -0.1, z) * CFrame.Angles(0, 0, s * 0.42), 0.92)
			end
		end
	end
end

-- What the server's put on her
local function read(m: Instance)
	local packed = (m:GetAttribute("Fit") or "") :: string
	local name = (m:GetAttribute("Called") or "") :: string
	local cracks = (m:GetAttribute("Cracks") or 0) :: number
	Boat.hold = (m:GetAttribute("Hold") or 0) :: number
	local key = packed .. "|" .. name .. "|" .. cracks
	if key ~= drawn then
		drawn = key
		Boat.fit, Boat.name, Boat.cracks = Hull.unpack(packed), name, cracks
		build()
		if drawing then
			drawing.paint()
		end
	end
	local mine: number? = nil
	table.clear(Boat.who)
	for i = 1, #Hull.SEATS do
		local id = m:GetAttribute("Seat" .. i)
		if type(id) == "number" then
			Boat.who[i] = id
			if id == ME.UserId then
				mine = i
			end
		end
	end
	table.clear(Herd.riding)
	for i, at in Hull.DOGS do
		local id = m:GetAttribute("Dog" .. i)
		if type(id) == "number" then
			Herd.riding[id] = function(): CFrame
				return Boat.cf * CFrame.new(at)
			end
		end
	end
	return mine
end

-- Where she is ---------------------------------------------------------------------------------------------------------------------

function Boat.berth(seat: number): CFrame
	return Boat.cf * CFrame.new(Hull.SEATS[seat].at * FLAT + UP * Hull.FLOOR)
end

local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

local function sail(m: Instance, dt: number)
	local now = workspace:GetServerTimeNow()
	local phase = (m:GetAttribute("Phase") or "stocks") :: string
	local sea = Sea.now()
	local was = Boat.phase
	propped(phase == "stocks")
	if phase ~= was then
		Boat.phase = phase
		if phase == "out" then
			local p = Boat.cf.Position
			Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.w = p.X, p.Z, pi, if was == "going" then 16 else 0, 0
		end
	end
	if phase == "stocks" then
		Boat.cf, Boat.afloat = Hull.STOCKS, 0
		return
	elseif phase == "going" then
		local t = now - ((m:GetAttribute("Gone") or now) :: number)
		Boat.cf, Boat.afloat = Hull.going(t, sea), 0
		return
	end
	local at, way = (m:GetAttribute("At") or Vector3.zero) :: Vector3, (m:GetAttribute("Way") or Vector3.zero) :: Vector3
	if at ~= lastAt or way ~= lastWay then
		lastAt, lastWay, heard = at, way, clock
	end
	local age = min(clock - heard, 0.3)
	local mid = Hull.ahead(at.Y + way.Y * age / 2) * (way.X * age)
	local tx, tz, tyaw = at.X + mid.X, at.Z + mid.Z, at.Y + way.Y * age
	Boat.v += (way.X - Boat.v) * min(1, dt * 7)
	Boat.w += (way.Y - Boat.w) * min(1, dt * 7)
	local a = Hull.ahead(Boat.yaw)
	Boat.x += a.X * Boat.v * dt
	Boat.z += a.Z * Boat.v * dt
	Boat.yaw += Boat.w * dt
	local off = Vector3.new(tx - Boat.x, 0, tz - Boat.z)
	local jump = (m:GetAttribute("Jump") or 0) :: number
	if off.Magnitude > 14 or jump ~= jumped then
		jumped = jump
		Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.w = tx, tz, tyaw, way.X, way.Y
	else
		local k = min(1, dt * 4.5)
		Boat.x += off.X * k
		Boat.z += off.Z * k
		Boat.yaw += wrap(tyaw - Boat.yaw) * k
	end
	local cf, k = Hull.ride(Boat.x, Boat.z, Boat.yaw, sea)
	Boat.afloat = k
	-- never still, as long as she's on the water
	local t = now % 5000
	local swell = (0.4 + 0.6 * Tide.surf) * k
	local heel = clamp(Boat.w * Boat.v * 0.016, -0.05, 0.05) * k
	Boat.cf = CFrame.new(0, 0.07 * sin(t * 0.71) * swell, 0) * cf
		* CFrame.Angles((0.011 * sin(t * 0.83) + 0.0008 * Boat.v) * swell, 0, 0.022 * sin(t * 1.17 + 1) * swell - heel)
end

-- Her oars ----------------------------------------------------------------------------------------------------------------------------

local LONG, LOCK = 6.96, 4.45 -- how long one is, and how far up it the leather is

-- pin: what it turns on. way: outboard from there, down toward the blade
local function oarAt(pin: Vector3, way: Vector3): CFrame
	local y = -way
	local x = y:Cross(Vector3.zAxis)
	x = if x.Magnitude > 0.05 then x.Unit else Vector3.xAxis
	return CFrame.fromMatrix(pin + way * LOCK, x, y, x:Cross(y)) * CFrame.new(Hull.PARTS.oar.at)
end

local function pulled(seat: number, side: number): (CFrame, Vector3)
	local u = strokes[seat] % 1
	local fore = -0.52 * cos(2 * pi * u)
	local dip = 0.3 + 0.24 * smooth(sin(2 * pi * u) * 1.6)
	local pin = Vector3.new(side * 2.72, 2.5, Hull.SEATS[seat].at.Z - 1.25)
	local way = Vector3.new(side * cos(fore) * cos(dip), -sin(dip), sin(fore) * cos(dip))
	return oarAt(pin, way), pin - way * (LONG - LOCK - 0.3)
end

-- one of them over the back of her, going from side to side, for whoever's got nobody to row
local function sculled(seat: number): (CFrame, Vector3)
	local u = strokes[seat] % 1
	local pin = Vector3.new(-1.35, 2.75, 7.9)
	local way = Vector3.new(-0.42 + 0.34 * cos(2 * pi * u), -0.52 - 0.05 * sin(4 * pi * u), 0.8).Unit
	return oarAt(pin, way), pin - way * (LONG - LOCK - 0.35)
end

-- What's in the hands of whoever's in that seat, as far as she goes: on the wrist of each
local function busy(seat: number): { CFrame }?
	local fwd = Boat.cf.LookVector
	if seat == Hull.HELM then
		local r = Boat.cf * Hull.TILLER * CFrame.Angles(0, -0.5 * Boat.steer, 0)
		local at = r * Vector3.new(0, 2.84, -2.2)
		local left = Hands.grasp("L", at, -r.ZVector, UP, 0.07)
		if pulling[seat] > 0.5 then
			local _, grip = sculled(seat)
			left = Hands.grasp("L", Boat.cf * grip, UP, fwd, 0.08)
		end
		return { left, CFrame.new((Boat.berth(seat) * CFrame.new(0.55, 1.35, -1)).Position) * Boat.cf.Rotation * CFrame.Angles(-1.2, 0, 0) }
	elseif pulling[seat] > 0.5 then
		local _, l = pulled(seat, -1)
		local _, r = pulled(seat, 1)
		local right = Boat.cf.RightVector
		return { Hands.grasp("L", Boat.cf * l, right, fwd, 0.08), Hands.grasp("R", Boat.cf * r, -right, fwd, 0.08) }
	end
	return nil
end

local function row(dt: number)
	local rowers: { number } = {}
	for i = 1, 3 do
		local on = false
		if Boat.who[i] then
			if i == Boat.seat then
				on = Boat.rowing > 0
			else
				for m in Others.all do
					if m.UserId == Boat.who[i] then
						on = m.Character ~= nil and (m.Character :: Model):GetAttribute("Rowing") == true
					end
				end
			end
		end
		pulling[i] = if on then min(1, pulling[i] + dt * 4) else max(0, pulling[i] - dt * 4)
		if pulling[i] > 0 then
			local was = strokes[i]
			-- (let go of half way through, it's finished all the same)
			strokes[i] += dt * (if i == 1 then 0.75 else 0.62)
			table.insert(rowers, i)
			local u = strokes[i] % 1
			if math.floor(strokes[i]) > math.floor(was) or (i == 1 and u >= 0.5 and was % 1 < 0.5) then
				local at = Boat.cf * (if i == 1 then Vector3.new(-3, 0.4, 11) else Vector3.new(0, 0.4, Hull.SEATS[i].at.Z))
				Ear.play("Stroke", at, { vol = 0.75, pitch = 0.82 + 0.1 * math.random(), hush = true })
				Ear.play("RopeStretch", at, { vol = 0.3, pitch = 1.2, hush = true })
				if i == 1 then
					Tide.splash(Vector3.new(at.X, Tide.level, at.Z), 0.05)
				else
					for s = -1, 1, 2 do
						local b = Boat.cf * Vector3.new(s * 6.2, 0, Hull.SEATS[i].at.Z - 3)
						Tide.splash(Vector3.new(b.X, Tide.level, b.Z), 0.06)
					end
				end
				if i == Boat.seat then
					Haptics.play("step", 0.5)
					Body.jolt(0.12, 0, 0)
				end
			end
		end
	end
	local taken = { false, false }
	for _, i in rowers do
		if i == 1 then
			local o = oars[1]
			if o then
				o.part.CFrame = Boat.cf * sculled(1) * CFrame.new(0, o.part.Size.Y / 2, 0)
				taken[1] = true
			end
		else
			-- one of them's got both, or they've one each
			for k, s in { -1, 1 } do
				local o = oars[k]
				if o and not taken[k] and (#rowers < 2 or (i == 2) == (k == 1) or rowers[1] == 1) then
					o.part.CFrame = Boat.cf * (pulled(i, s)) * CFrame.new(0, o.part.Size.Y / 2, 0)
					taken[k] = true
				end
			end
		end
	end
	for k, o in oars do
		if not taken[k] then
			-- along the side of her, out of the way of everybody's feet
			o.part.CFrame = Boat.cf * CFrame.new(if k == 1 then 1.62 else 1.9, Hull.SEAT + 0.14, 4.1) * CFrame.Angles(-pi / 2, 0, 0) * CFrame.new(Hull.PARTS.oar.at + UP * (o.part.Size.Y / 2))
		end
	end
end

-- What's floating about ------------------------------------------------------------------------------------------------------------------

local function adrift()
	local from = workspace:FindFirstChild("Flotsam")
	if not from then
		return
	end
	for _, it in from:GetChildren() do
		if not logs[it] then
			local p = prop("log")
			if p then
				local long = (it:GetAttribute("Long") or 10) :: number
				local most = max(p.Size.X, p.Size.Y, p.Size.Z)
				p.Size *= Vector3.new(1, 1, 1) * (long / most)
				logs[it] = { it = it, part = p, seed = (it:GetAttribute("Yaw") or 0) :: number }
			end
		end
	end
	local now = workspace:GetServerTimeNow()
	for it, l in logs do
		if not it.Parent then
			l.part:Destroy()
			logs[it] = nil
			continue
		end
		local at, way, began = it:GetAttribute("From"), it:GetAttribute("Way"), it:GetAttribute("At")
		if typeof(at) == "Vector3" and typeof(way) == "Vector3" and type(began) == "number" then
			local t = now - began
			local p = at + way * t
			local yaw = l.seed + ((it:GetAttribute("Spin") or 0) :: number) * t
			local s = l.part.Size
			-- (however it was made, it's the long way of it that lies along the water)
			local lie = if s.Y > s.X and s.Y > s.Z then CFrame.Angles(0, 0, pi / 2) elseif s.Z > s.X then CFrame.Angles(0, pi / 2, 0) else CFrame.identity
			local low = Land.height(p.X, p.Z) + 0.5
			l.part.CFrame = CFrame.new(p.X, max(Tide.level - 0.12 + 0.09 * sin(now * 1.1 + l.seed * 5), low), p.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0.25 * sin(now * 0.6 + l.seed), 0, 0.03 * sin(now * 0.9 + l.seed * 3)) * lie
			if River.on then
				l.part.LocalTransparencyModifier = River.veil(((p - Body.cf.Position) * FLAT).Magnitude)
			end
		end
	end
end

-- What's got hold of her --------------------------------------------------------------------------------------------------------------------

local function unhand(i: number, c: Clung)
	c.mesh:Destroy()
	clung[i] = nil
end

local function hands(m: Instance, dt: number)
	for i = 1, 2 do
		local g = m:GetAttribute("Grip" .. i)
		local c: Clung? = clung[i]
		if typeof(g) == "Vector3" then
			if c and (c.off or c.side ~= g.X or c.z ~= g.Y) then
				unhand(i, c)
				c = nil
			end
			if not c then
				local people = (ReplicatedStorage :: any).Kit.People
				local look = if (math.floor(g.Y * 10) + i) % 2 == 0 then "wrack_deckhand" else "wrack_oilskin"
				local from = people:FindFirstChild(look) or people:FindFirstChild("fresh_fisher")
				local mesh = from:Clone() :: MeshPart
				mesh.Name = "clung"
				plain(mesh)
				mesh.Parent = folder
				local at = Boat.cf * Vector3.new(g.X * 3.5, -6, g.Y)
				local in_ = Boat.cf.RightVector * -g.X * FLAT
				local seed = math.floor(abs(g.Y) * 100) + i * 31
				c = {
					mesh = mesh, side = g.X, z = g.Y, was = 0, up = 0, off = nil, t = 0, seed = seed,
					w = Walker.new(Rig.read(mesh), "fresh", seed, at, in_.Unit, function(p: Vector3, _: number): (Vector3?, Vector3?)
						return Vector3.new(p.X, at.Y, p.Z), UP
					end),
				} :: Clung
				clung[i] = c
				Ear.play("Splash", Boat.cf * Vector3.new(g.X * 4, 0.5, g.Y), { vol = 0.5, pitch = 0.85 })
				Tide.splash(Boat.cf * Vector3.new(g.X * 4, 0.6, g.Y), 0.25)
				worth.grips = true
			end
			local now = c :: Clung
			if now.was ~= g.Z then
				now.was = g.Z
				if g.Z == 2 then
					Ear.play("HandOnWood", Boat.cf * Vector3.new(g.X * 2.5, 2.4, g.Y), { vol = 1, pitch = 0.8 })
					Ear.play("WrackAlert", Boat.cf * Vector3.new(g.X * 3.2, 1.6, g.Y), { vol = 0.8 })
				end
			end
		elseif c and not c.off then
			-- it's let go, or been made to
			c.off = 0
			Ear.play("Splash", Boat.cf * Vector3.new(c.side * 4, 0.5, c.z), { vol = 0.8 })
			Tide.splash(Boat.cf * Vector3.new(c.side * 4.4, 0.6, c.z), 0.6)
		end
		local now = clung[i]
		if now then
			now.t += dt
			if now.off then
				now.off += dt
				if now.off > 1.1 then
					unhand(i, now)
					continue
				end
			end
			local away = smooth((now.off or 0) / 0.8)
			now.up += ((if now.was == 2 then 1 else 0.72) - now.up) * min(1, dt * (if now.was == 2 then 5 else 1.7))
			local s = now.side
			local wide = if now.z < -2 then 2.5 - 0.22 * (-2 - now.z) else 2.55
			local heave = 0.14 * sin(now.t * 2.1 + now.seed)
			local at = Boat.cf * Vector3.new(s * (wide + 1.15 + 2.2 * away), 0, now.z) * FLAT + UP * (Boat.cf.Y - 6.1 + 4.75 * now.up + heave - 5 * away)
			local in_ = (Boat.cf.RightVector * -s * FLAT).Unit
			local along = Boat.cf.LookVector
			-- one hand along the top of the side of her; and the other's coming in over it
			local feel = if now.was == 2 then 0.75 + 0.5 * sin(now.t * 1.7) else 0
			local top = Boat.cf * Vector3.new(s * (wide - 0.05), 2.5, now.z)
			local r1 = top + along * 0.62 * s
			local r2 = top - along * 0.62 * s + in_ * feel + UP * (0.1 - 0.5 * max(0, feel - 0.4))
			local much = smooth((now.up - 0.45) / 0.3) * (1 - away)
			Walker.step(now.w, dt, {
				pos = at, vel = Vector3.zero, face = in_, look = at + in_ * 4 + UP * 6, mood = "hunt", since = now.t, jaw = 0.4 + 0.4 * sin(now.t * 3), kick = now.t * 0.4,
				grip = { Hands.palm("L", if s > 0 then r1 else r2, UP, in_), Hands.palm("R", if s > 0 then r2 else r1, UP, in_) }, much = { much, much }, curl = { 0.95, 0.6 },
			} :: any, true)
		end
	end
end

-- What you can do about any of it ----------------------------------------------------------------------------------------------------------------

local function needs(counts: { [string]: number }, tools: { any }): (string, string)
	local short: { string }, long: { string } = {}, {}
	for _, j in Hull.JOBS do
		local left = j.n - Boat.fit[j.key]
		if left > 0 then
			for _, c in j.cost do
				local lack = c.count * left - Items.have(counts, c.name)
				if lack > 0 then
					table.insert(short, Items.all[c.name].label)
					table.insert(long, lack .. " " .. string.lower(Items.all[c.name].label))
				end
			end
			if j.tool and not Hull.carrying(tools, j.tool) then
				table.insert(short, Items.all[j.tool].label)
				table.insert(long, "a " .. string.lower(Items.all[j.tool].label))
			end
			if j.hammer and not Hull.hammer(tools) then
				table.insert(short, "HAMMER")
				table.insert(long, "a hammer")
			end
		end
	end
	return table.concat(short, ", ", 1, min(2, #short)) .. (if #short > 2 then " …" else ""), table.concat(long, ", ")
end

local function work(eye: Vector3, bag: any): Choice
	local function how(): (Hull.Fit, { [string]: number }, { any })
		local a = ahead_
		if a and (clock > a.till or a.was ~= drawn) then
			ahead_, a = nil, nil
		end
		if a then
			return a.fit, a.counts, a.tools
		end
		return Boat.fit, bag().counts, bag().tools
	end
	local fit, counts, tools = how()
	local job = Hull.next(fit, counts, tools)
	local at = eye + (Boat.cf.Position + UP * 2 - eye).Unit * 3
	if not job then
		local b = bag()
		local short, long = needs(b.counts, b.tools)
		return {
			key = "boat", verb = "SHE WANTS", label = short, at = at, score = 0.7, low = true,
			start = function()
				Hud.hint("She still wants " .. long .. ".", 7, true)
			end,
		}
	end
	local c: any = { key = "boat", at = at, score = 0.55 }
	local function set(j: Hull.Job, n: number)
		c.job = j
		c.verb, c.hold = j.verb, j.secs * Learned.sum.secs
		c.label = if j.n > 1 then string.format("%s %d OF %d", j.label, n + 1, j.n) else j.label
	end
	set(job, fit[job.key])
	c.start = function()
		local j: Hull.Job = c.job
		Ear.play(if j.key == "tar" then "WeedCreak" elseif j.hammer then "TapWood" else "RopePull", at, { vol = 0.6 })
		if not Hands.reaching("boat") then
			for _, side in { "L", "R" } do
				local s = if side == "L" then -1 else 1
				Hands.reach(side, "boat", function()
					local look = Body.heading(Body.yaw)
					local right = Vector3.new(-look.Z, 0, look.X)
					local work_ = 0.12 * sin(clock * 7 + s)
					return Hands.palm(side, Body.cf.Position + look * 1.9 + right * (0.5 * s) + UP * (-1.15 + work_), -look, UP)
				end, if j.hammer then "fist" else "flat", 0.25, 999)
			end
		end
	end
	c.keep = function(): boolean
		if c.job.hammer then
			local beat = math.floor(clock * 3.2)
			if beat ~= c.beat then
				c.beat = beat
				Ear.play("Nail" .. beat % 3, at, { vol = 0.8 })
				Body.jolt(-0.25, 0, 0.1)
				Haptics.play("tap", 0.7)
			end
		end
		return Input.move.Magnitude < 0.5
	end
	c.done = function()
		local j: Hull.Job = c.job
		Net.Act:FireServer("boat", "work", j.key)
		-- as if it had been: the next one doesn't wait to hear
		local f0, n0, t0 = how()
		local f, n, t: { any } = table.clone(f0), table.clone(n0), table.clone(t0) :: any
		f[j.key] += 1
		for _, x in j.cost do
			n[x.name] = (n[x.name] or 0) - x.count
		end
		if j.tool then
			local k = Hull.carrying(t, j.tool)
			if k then
				table.remove(t, k)
			end
		end
		ahead_ = { fit = f, counts = n, tools = t, till = clock + 1.4, was = drawn }
		Ear.play(if j.hammer then "BoardPlace" else "HullSoft", at, { vol = 0.8 })
		Haptics.play("press", 0.9)
	end
	c.again = function(): boolean
		local f, n, t = how()
		local next_ = Hull.next(f, n, t)
		if next_ then
			set(next_, f[next_.key])
			return true
		end
		Hands.letGo("boat")
		return false
	end
	c.stop = function()
		Hands.letGo("boat")
	end
	return c
end

-- Her name ------------------------------------------------------------------------------------------------------------------------------------------

function Boat.christen()
	local kit = Hud.kit
	local p = kit.sheet("Boat", "Her name", 196)
	p.Position = UDim2.fromScale(0.5, 0.33) -- (there'll be a keyboard over the rest of it)
	kit.text(p, 15, kit.TYPED, { Position = UDim2.fromOffset(24, 50), Size = UDim2.new(1, -48, 0, 20), Text = "It goes on the back of her, for everybody to see.", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = kit.DIM })
	local box = kit.make("TextBox", p, {
		Name = "NameBox", Position = UDim2.fromOffset(24, 78), Size = UDim2.new(1, -48, 0, 42), BackgroundColor3 = Color3.fromRGB(224, 217, 200), BorderSizePixel = 0, FontFace = kit.TYPED,
		PlaceholderText = "What's she called?", Text = Boat.name, TextColor3 = Color3.fromRGB(44, 40, 34), PlaceholderColor3 = Color3.fromRGB(128, 120, 104), TextSize = 20, ClearTextOnFocus = false,
	})
	local function done()
		local name = string.match((string.gsub(box.Text, "[%c]", "")), "^%s*(.-)%s*$") or ""
		if name == "" then
			Hud.note("She wants a name with something in it.")
			return
		end
		Net.Act:FireServer("boat", "name", name)
		Hud.shut("Boat")
	end
	local b = kit.button(p, "PAINT IT ON", { Name = "Paint", Position = UDim2.new(0, 24, 1, -58), Size = UDim2.new(1, -48, 0, 44), BackgroundColor3 = kit.SIGN })
	b.Activated:Connect(done)
	box.FocusLost:Connect(function(enter: boolean)
		if enter then
			done()
		end
	end)
	if Input.device == "pad" then
		game:GetService("GuiService").SelectedObject = b
	elseif Input.device == "keys" then
		box:CaptureFocus()
	end
end

-- When there'll be enough water under her, where she is
function Boat.floats(): string?
	local sea = Sea.now()
	local short = Hull.shoal(Boat.x, Boat.z, Boat.yaw, sea)
	if Boat.phase ~= "out" or short <= 0.03 then
		return nil
	end
	local hours = Sea.when(Sky.day, Sky.hour, sea + short, false)
	if hours >= 13 then
		return "HIGH WATER"
	end
	return string.upper(Day.written((Sky.hour + hours) % 24))
end

-- How far you are from her, on the flat; and how high over her floor
local function off(at: Vector3): (number, number, Vector3)
	local l = Boat.cf:PointToObjectSpace(at)
	local wide = 2.6 * clamp((l.Z + 9.6) / 5, 0.25, 1)
	local near = Vector3.new(clamp(l.X, -wide, wide), 2, clamp(l.Z, -9, 9))
	local d = Vector3.new(l.X - near.X, 0, l.Z - near.Z).Magnitude
	return d, l.Y - Hull.FLOOR, Boat.cf * near
end

local function toward(eye: Vector3, look: Vector3, at: Vector3): number
	local d = at - eye
	return if d.Magnitude > 0.1 then look:Dot(d.Unit) else 1
end

local function opening(at: Vector3, score: number): Choice
	return {
		key = "hold", verb = "OPEN", label = string.format("THE HOLD  %d/%d", Boat.hold, Hull.PLACES), at = at, score = score,
		start = function()
			Net.Act:FireServer("boat", "open")
			Ear.play("HatchLift", at, { vol = 0.5, pitch = 1.3 })
		end,
	}
end

local function mending(at: Vector3, counts: { [string]: number }, score: number): Choice
	local lacks = Items.have(counts, "plank") < 1 or Items.have(counts, "nails") < 2
	return {
		key = "patch", verb = if lacks then "CRACKED" else "MEND", label = if lacks then "WANTS A PLANK, 2 NAILS" else "1 PLANK, 2 NAILS", at = at, score = score, hold = if lacks then nil else 2.4 * Learned.sum.secs,
		keep = if lacks then nil else function(): boolean
			local beat = math.floor(clock * 3)
			if beat % 2 == 0 and beat ~= groundAt then
				groundAt = beat
				Ear.play("Nail" .. beat % 3, at, { vol = 0.8 })
			end
			return Input.move.Magnitude < 0.5 or Boat.seat ~= nil
		end,
		done = if lacks then nil else function()
			Net.Act:FireServer("boat", "patch")
		end,
	}
end

-- Whatever there is to do about her from here, if there's anything. bag: what you've got, when it's asked for
function Boat.offer(eye: Vector3, look: Vector3, bag: () -> any): Choice?
	if not Boat.model or not Body.alive or Boat.phase == "going" and not Boat.seat then
		return nil
	end
	local best: Choice? = nil
	local function offer(c: Choice)
		if not best or c.score < (best :: any).score then
			best = c
		end
	end
	if Boat.seat then
		local hold = Boat.cf * Hull.HOLD
		local dot = toward(eye, look, hold)
		if dot > 0.86 then
			offer(opening(hold, 1.4 - dot))
		end
		for i = 1, Boat.cracks do
			local at = Boat.cf * split(i)
			dot = toward(eye, look, at)
			if dot > 0.9 and (at - eye).Magnitude < 8 then
				offer(mending(at, bag().counts, 1.42 - dot))
			end
		end
		for i, s in Hull.SEATS do
			local at = Boat.cf * (s.at + UP * 1.4)
			dot = toward(eye, look, at)
			-- (not from the tiller while she's going: they're all in front of you, and you've enough to look at)
			if i ~= Boat.seat and not Boat.who[i] and dot > 0.93 and not (Boat.seat == 1 and abs(Boat.v) > 1.5) then
				offer({
					key = "seat", verb = "MOVE TO", label = s.name, at = at, score = 1.5 - dot,
					start = function()
						Net.Act:FireServer("boat", "board", i)
					end,
				})
			end
		end
		return best
	end
	local far, over, near = off(Body.feet)
	if Boat.phase == "stocks" then
		if far > 3.6 or over < -4 or over > 5 then
			return nil
		end
		local dot = toward(eye, look * FLAT, Vector3.new(near.X, eye.Y, near.Z))
		if dot < 0.45 and far > 1 then
			return nil
		end
		if not Hull.finished(Boat.fit) then
			worth.first = true
			return work(eye, bag)
		end
		local stern = Boat.cf * (Hull.STERN + Vector3.new(0, 0, 0.4))
		if Boat.name == "" and not Boat.skipped or toward(eye, look, stern) > 0.9 and (stern - eye).Magnitude < 7 then
			return {
				key = "boat", verb = "PAINT", label = "HER NAME", at = stern, score = 0.5,
				start = function()
					Boat.skipped = true
					Boat.christen()
				end,
			}
		end
		return {
			key = "launch", verb = "LAUNCH HER", label = "KNOCK OUT THE BLOCKS", at = near, score = 0.5, hold = 1.5,
			start = function()
				Ear.play("TapWood", near, { vol = 0.9 })
			end,
			done = function()
				Net.Act:FireServer("boat", "launch")
				Ear.play("BoardBreak", near, { vol = 1 })
			end,
		}
	end
	-- she's a long way off, and nobody's in her: there's the winch
	if next(Boat.who) == nil and ((Body.feet - Hull.STOCKS.Position) * FLAT).Magnitude < 13 and Body.feet.Z < 292 and (Boat.cf.Position - Hull.STOCKS.Position).Magnitude > Hull.AWAY then
		local at = Hull.STOCKS.Position + UP
		if toward(eye, look, at) > 0.8 then
			return {
				key = "haul", verb = "HAUL IN", label = if Boat.name ~= "" then "THE " .. Boat.name else "THE BOAT", at = at, score = 0.6, hold = 3,
				start = function()
					Ear.play("Chain", at, { vol = 0.7 })
				end,
				done = function()
					Net.Act:FireServer("boat", "haul")
				end,
			}
		end
	end
	if far > 4.4 or over < -7 or over > 7.5 then
		return nil
	end
	local dot = toward(eye, look * FLAT, Vector3.new(near.X, eye.Y, near.Z))
	if dot < 0.35 and far > 1.2 then
		return nil
	end
	for i = 1, Boat.cracks do
		local at = Boat.cf * split(i)
		if toward(eye, look, at) > 0.93 and (at - eye).Magnitude < 7 and over < 4 then
			offer(mending(at, bag().counts, 0.4))
		end
	end
	local hold = Boat.cf * Hull.HOLD
	if toward(eye, look, hold) > 0.975 and (hold - eye).Magnitude < 7.5 then
		offer(opening(hold, 0.45))
	end
	for i, s in Hull.SEATS do
		if not Boat.who[i] then
			local when = Boat.floats()
			offer({
				key = "seat", verb = "GET IN", label = if when then "AFLOAT " .. when else s.name, at = near + UP * 1.2, score = 0.6,
				start = function()
					Net.Act:FireServer("boat", "board", i)
				end,
			})
			break
		end
	end
	return best
end

-- What she's still short of, and where there might be some: something to be getting on with. Nothing, once she's afloat
local FIND: { [string]: string } = {
	planks = "There's wood in every shed, tree and table.", tar = "The chandler sold it. Or cook it out of wood, at a campfire.", oars = "Make them, at a bench.",
	mast = "There's one in the shed. Or shape one, out of wood.", sail = "There's a big sheet of it hanging in the Orpheum, in Tallow. Or sew one.", rope = "Twist it out of plants, or find it.",
	lamp = "Scrap, a bottle and lamp oil.",
}
local WANT: { [string]: (number) -> string } = {
	planks = function(n) return string.format("She wants %d more plank%s, two nails to each, and a hammer.", n, if n == 1 then "" else "s") end,
	tar = function(n) return string.format("She wants %s of tar.", if n == 1 then "another tin" else n .. " tins") end,
	oars = function(n) return if n == 1 then "She wants another oar." else "She wants a pair of oars." end,
	mast = function() return "She wants a mast: a long pole." end,
	sail = function() return "She wants a sail." end,
	rope = function(n) return string.format("She wants %d more lengths of cord, for the rigging.", n) end,
	lamp = function() return "She wants a lamp on the back." end,
}
function Boat.goal(): (string?, string, string)
	if Boat.phase ~= "stocks" or not Boat.model then
		return nil, "", ""
	end
	for _, j in Hull.JOBS do
		local left = j.n - Boat.fit[j.key]
		if left > 0 then
			return "boat" .. j.key, "FINISH THE BOAT", "In the shed by the slipway. " .. WANT[j.key](left) .. " " .. FIND[j.key]
		end
	end
	return "launch", "LAUNCH HER", if Boat.name == "" then "She's finished. Give her a name, if you like, and knock out the blocks. They'll hear it all over the Slip." else "Knock out the blocks. They'll hear it all over the Slip."
end

-- What there is to push away from here: what's got hold of her, a log, or the bottom
function Boat.second(eye: Vector3, look: Vector3): { verb: string, act: () -> () }?
	local m = Boat.model
	if not m or not Boat.seat then
		return nil
	end
	local ahead = look * FLAT
	ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Body.heading(Body.yaw)
	local verb: string? = nil
	for i = 1, 2 do
		local g = m:GetAttribute("Grip" .. i)
		if typeof(g) == "Vector3" then
			local d = (Boat.cf * Vector3.new(g.X * 2.5, 2.4, g.Y) - eye) * FLAT
			if d.Magnitude < 6.3 and d.Unit:Dot(ahead) > 0.15 then
				verb = "SHOVE IT OFF"
			end
		end
	end
	if not verb then
		for _, l in logs do
			local d = (l.part.Position - eye) * FLAT
			if d.Magnitude < 9.6 and d.Unit:Dot(ahead) > 0.15 then
				verb = "SHOVE THE LOG"
			end
		end
	end
	if not verb and Boat.aground and Hull.shoal(Boat.x, Boat.z, Boat.yaw, Sea.now()) < 0.45 and abs(Boat.v) < 1 then
		verb = "PUSH OFF"
	end
	return if verb then {
		verb = verb,
		act = function()
			Hands.shove()
			Net.Act:FireServer("boat", "fend", ahead)
		end,
	} else nil
end

-- Somewhere to get out on to. Whichever way you're looking, if there's anywhere that way
local OUTS = { 0, 0.5, -0.5, 1, -1, 1.6, -1.6, 2.3, -2.3, pi }
local function landing(): { at: Vector3, dry: boolean }?
	local seat = Boat.seat
	if not seat then
		return nil
	end
	local from = Boat.berth(seat).Position
	local sea = Sea.now()
	local wet: Vector3? = nil
	for _, turn in OUTS do
		local way = Body.heading(Body.yaw + turn)
		for d = 2, 26, 0.5 do
			-- (over the bow of her, from the back, if that's what's on the beach)
			local p = from + way * d
			local far = off(p)
			if far > 5.4 then
				break
			elseif far > 1.35 then
				local eye = from + UP * 4.4
				local above = Vector3.new(p.X, from.Y + 6.4, p.Z)
				if not Body.cast(eye, above - eye) then
					local hit = Body.cast(above, -UP * 13)
					-- (a rock that's under the water's no good to anybody, nor one you'd go straight through)
					local solid = hit ~= nil and (hit.Instance:IsA("Terrain") or (hit.Instance :: BasePart).CanCollide)
					local floor = if hit and solid then hit.Position.Y else Land.height(p.X, p.Z)
					local deep = Land.water(p.X, p.Z, sea) - floor
					if hit and solid and (hit.Instance:IsA("Terrain") or floor > sea - 0.3) and hit.Normal.Y > 0.72 and floor - from.Y > -4.5 and floor - from.Y < 5.6 and deep < 2.4 and not Body.cast(hit.Position + UP * 0.4, UP * 4.8) then
						return { at = hit.Position, dry = true }
					elseif deep >= 2.4 and not wet then
						wet = Vector3.new(p.X, max(floor, sea - 4.2), p.Z)
					end
				end
			end
		end
	end
	return if wet then { at = wet, dry = false } else nil
end

-- what the climbing button says while you're sat in her
function Boat.way(): { verb: string, at: Vector3 }?
	local o = Boat.out
	if not Boat.seat or not o or Body.fallen or Body.climb then
		return nil
	elseif o.dry and abs(Boat.v) < 6 then
		return { verb = "GET OUT", at = o.at + UP * 2 }
	elseif not o.dry and abs(Boat.v) < 2.4 then
		return { verb = "JUMP IN", at = o.at + UP * 3 }
	end
	return nil
end

function Boat.leave(): boolean
	local o = Boat.out
	if not Boat.way() or not o then
		return false
	end
	Net.Act:FireServer("boat", "ashore", o.at)
	Boat.seat = nil
	outIn = 1 -- (and it's not to sit you down again before the server's heard)
	Hands.letGo("tiller")
	Hands.letGo("oars")
	Body.rise(o.at)
	return true
end

-- In her ------------------------------------------------------------------------------------------------------------------------------------------------

-- nobody in her but you
local function alone(): boolean
	for i in Boat.who do
		if i ~= Boat.seat then
			return false
		end
	end
	return true
end

local sent = { x = 9, y = 9, row = false }
local function helm(dt: number)
	local seat = Boat.seat :: number
	local can = Body.alive and not Body.fallen and Input.enabled and Body.frozen <= 0
	local move = if can then Input.move / 0.62 else Vector2.zero -- (as far as a key goes)
	move = if move.Magnitude > 1 then move.Unit else move
	local x, y = move.X, move.Y
	x = if abs(x) < 0.12 then 0 else x
	y = if abs(y) < 0.12 then 0 else y
	hush = if Input.down.use or Input.down.shove or Body.aiming or Hands.swing or Hands.shoving > 0 then 0 else hush + dt
	local free = hush > 0.35 and not Body.winded and Boat.fit.oars > 0
	local row_ = false
	if seat == Hull.HELM then
		row_ = free and Input.run and y > 0.3 and alone()
		Boat.steer += (x - Boat.steer) * min(1, dt * 6)
	elseif seat < 4 then
		row_ = free and y > 0.3
	end
	Boat.rowing = if row_ then 1 else 0
	if row_ then
		-- (half a minute of it, flat out, before you're spent)
		Body.effort = min(1.05, Body.effort + dt * 0.032)
		Body.strain = max(Body.strain, 0.4)
	end
	if seat == Hull.HELM or row_ or sent.row then
		sentAt -= dt
		if sentAt <= 0 or row_ ~= sent.row or abs(x - sent.x) > 0.35 or abs(y - sent.y) > 0.35 then
			sentAt = 0.1
			sent = { x = x, y = y, row = row_ }
			Net.Act:FireServer("boat", "steer", x, y, row_)
		end
	end
	-- your hands
	local steering = seat == Hull.HELM and not row_ and not Hands.item.second and not Hands.both and not (Hands.light and Hands.torch) and hush > 0.35 and not Body.fallen
	if steering and not Hands.reaching("tiller") then
		Hands.reach("L", "tiller", function()
			return (busy(Hull.HELM) :: { CFrame })[1]
		end, "grip", 0.3, 999)
	elseif not steering and Hands.reaching("tiller") then
		Hands.letGo("tiller")
	end
	if row_ and not Hands.reaching("oars") then
		for k, side in { "L", "R" } do
			Hands.reach(side, "oars", function()
				local on = busy(Boat.seat or 2)
				return if on then on[k] else Body.cf
			end, "grip", 0.25, 999)
		end
		Hands.benched = true
	elseif not row_ and Hands.reaching("oars") then
		Hands.letGo("oars")
		Hands.benched = false
	end
	-- hard on the bottom, and asking for more
	Boat.aground = Hull.shoal(Boat.x, Boat.z, Boat.yaw, Sea.now()) > 0.03
	if Boat.aground and seat == Hull.HELM and y > 0.3 and abs(Boat.v) < 0.6 and clock - groundAt > 9 then
		groundAt = clock
		local when = Boat.floats()
		Hud.note(if when then "She's on the mud. There'll be water under her at " .. string.lower(when) .. "." else "She's touching. Shove her off it.", 3.5)
	end
	-- and what's told
	if seat == Hull.HELM then
		worth.helm = true
		if Boat.v > 8 and alone() then
			worth.scull = true
		end
	elseif seat < 4 then
		worth.oars = true
	end
	if next(logs) ~= nil then
		worth.logs = true
	end
	if River.on and not River.lit and Body.feet.Z > 300 then
		worth.light = true
	end
	if Boat.cracks > 0 then
		worth.cracked = true
	end
end

-- Before anything asks where you are: where she is, and everything that goes with her
function Boat.move(dt: number)
	clock += dt
	local m = Boat.model
	if not m or not m.Parent then
		return
	end
	sail(m, dt)
	local mine = read(m)
	outIn -= dt
	if mine ~= Boat.seat and (mine == nil or outIn <= 0) and Body.alive then
		local had = Boat.seat
		Boat.seat = mine
		if mine then
			Body.sit(function(): CFrame
				return Boat.berth(Boat.seat or mine)
			end)
			Ear.play("HullKnock", Boat.cf.Position, { vol = 0.5 })
			if had == nil then
				Hud.note((if Boat.name ~= "" then "The " .. Boat.name .. ". " else "") .. "You've got " .. string.lower(Hull.SEATS[mine].name) .. ".", 2.4)
			end
		elseif Body.seat then
			Body.rise(nil)
		end
		Hands.letGo("tiller")
		if Hands.reaching("oars") then
			Hands.letGo("oars")
			Hands.benched = false
		end
		Boat.rowing = 0
	elseif mine and not Body.seat and not Body.climb and not Body.tow and Body.alive and outIn <= 0 then
		-- (they've been put back on their feet since, and she hasn't been told)
		Body.sit(function(): CFrame
			return Boat.berth(Boat.seat or mine)
		end)
	end
	if Boat.seat and not Body.alive then
		Boat.rowing = 0
	end
	if Boat.seat then
		helm(dt)
	else
		Boat.steer *= exp(-dt * 3)
	end
end

local function bubble(dt: number)
	-- she pushes some water about, and there's the sound of that
	local v = abs(Boat.v) * Boat.afloat
	local near = (Boat.cf.Position - Body.cf.Position).Magnitude < 70
	if near and v > 1 then
		water = water or Ear.loop("Trickle", Boat.cf.Position, { vol = 0.1, pitch = 0.6, fade = 0.8, near = 10, far = 70 });
		(water :: any):set(0.12 + 0.06 * v, 0.5 + 0.025 * v, Boat.cf * Vector3.new(0, 0.5, -6))
	elseif water then
		(water :: any):stop(1.5)
		water = nil
	end
	slapIn -= dt * (0.3 + v * 0.3)
	if slapIn < 0 and near and Boat.phase == "out" and Boat.afloat > 0.5 then
		slapIn = 1 + math.random()
		Ear.play(if math.random() < 0.6 then "StepWater" else "HullSoft", Boat.cf * Vector3.new(0, 1, -6 + 10 * math.random()), { vol = 0.14 + 0.02 * v, pitch = 0.7 + 0.2 * math.random(), hush = true })
		if v > 5 then
			Tide.splash(Boat.cf * Vector3.new(0, 0.5, -8.6), 0.02 + 0.005 * v)
		end
	end
	creakIn -= dt
	if creakIn < 0 and near then
		creakIn = 5 + 8 * math.random()
		if Boat.phase == "out" and Boat.afloat > 0.5 then
			Ear.play(if math.random() < 0.5 then "PierGroan" else "Halyard", Boat.cf * Vector3.new(0, 3, -2), { vol = 0.3, pitch = 1.2 + 0.2 * math.random(), hush = true })
		end
	end
end

local lookIn = 0
local function lookedIn(dt: number)
	lookIn -= dt
	if lookIn <= 0 then
		lookIn = 0.2
		Boat.out = landing()
	end
end

function Boat.step(dt: number)
	local m = Boat.model
	if not m or not m.Parent then
		return
	end
	local eye = Body.cf.Position
	local near = (Boat.cf.Position - eye).Magnitude
	Boat.near = near
	if Boat.seat then
		lookedIn(dt)
	else
		Boat.out = nil
	end
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for i, x in pieces do
		parts[i], cfs[i] = x.part, Boat.cf * x.at
	end
	-- up goes the mast, once she's clear of the door, and the sail after it
	local rise = if Boat.phase == "stocks" then 0 elseif Boat.phase == "out" then 1 elseif Boat.cf.Z > 303 then 0.9 else 0
	if raised < 0 or Boat.phase == "stocks" then
		raised = rise
	elseif raised < 1 then
		local was = raised
		raised = min(raised + dt / 2.6, rise)
		if was == 0 and raised > 0 then
			Ear.play("RopePull", Boat.cf.Position, { vol = 1 })
		elseif was < 0.5 and raised >= 0.5 then
			Ear.play("Halyard", Boat.cf * Vector3.new(0, 7, -3), { vol = 1 })
			Ear.play("Cloth", Boat.cf * Vector3.new(0, 7, -3), { vol = 1.2, pitch = 0.7 })
		end
	end
	local stood, hauled = smooth(raised * 2), smooth(raised * 2 - 1)
	for i, x in pieces do
		if x.what == "spar" then
			x.part.Transparency = if stood < 1 then 0 else 1
			cfs[i] = Boat.cf * CFrame.new(Hull.STEP) * CFrame.Angles(1.33 * (1 - stood), 0, 0) * x.at
		elseif x.what == "mast" then
			x.part.Transparency = if stood < 1 then 1 else 0
		elseif x.what == "furl" then
			x.part.Transparency = if hauled > 0 then 1 else 0
		elseif x.what == "sail" then
			-- (from the top of it down)
			x.part.Transparency = if hauled > 0 then 0 else 1
			if hauled < 1 or x.cut then
				x.full = x.full or x.part.Size
				local full = x.full :: Vector3
				x.cut = hauled < 1
				x.part.Size = Vector3.new(full.X, full.Y * max(0.06, hauled), full.Z)
				cfs[i] = Boat.cf * x.at * CFrame.new(0, (full.Y - x.part.Size.Y) / 2, 0)
			end
		end
	end
	if tiller then
		for i, x in pieces do
			if x == tiller then
				cfs[i] = Boat.cf * Hull.TILLER * CFrame.Angles(0, -0.5 * Boat.steer, 0) * CFrame.new(Hull.PARTS.tiller.at + UP * (x.part.Size.Y / 2))
			end
		end
	end
	if transom then
		table.insert(parts, transom)
		table.insert(cfs, Boat.cf * Hull.NAME)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	row(dt)
	adrift()
	hands(m, dt)
	bubble(dt)
	if glow then
		local want = if Boat.phase == "out" and next(Boat.who) ~= nil then clamp(Sky.dark * 1.4 + Sky.fog, 0, 1) else 0
		glow.Brightness += (want * 1.5 * (1 + 0.12 * Hash.wander(clock * 3, 4)) - glow.Brightness) * min(1, dt * 3)
	end
	-- the weather past the buoy, for whoever's out in it
	local thick = if River.on then River.thick elseif Boat.seat or Body.swimming then Hull.fog(Body.feet.X, Body.feet.Z) else 0
	Sky.fog += (thick - Sky.fog) * min(1, dt * (if River.on then 2.5 else 1.2))
	local lost = m:GetAttribute("Lost") == true and Boat.seat ~= nil
	white += clamp((if lost then 1 else 0) - white, -dt / 2.6, dt / 1.3)
	if pale then
		pale.BackgroundTransparency = 1 - smooth(white)
		pale.Visible = white > 0.002
	end
	-- nobody stays where she's going to be
	if Body.swimming and not Boat.seat and near < 16 then
		local l = Boat.cf:PointToObjectSpace(Body.feet)
		local wide = 3.2 * clamp((l.Z + 10) / 5, 0.2, 1)
		if abs(l.X) < wide and abs(l.Z) < 9.8 then
			Body.push = (Boat.cf.RightVector * (if l.X < 0 then -1 else 1) + Boat.cf.LookVector * (if l.Z < -6 then 0.5 else 0)) * FLAT * 7
		end
	end
end

-- On the wall of the shed ----------------------------------------------------------------------------------------------------------------------------------

-- Somebody had it all worked out, and wrote it up where they could see it
local function chalked()
	local p = Instance.new("Part")
	p.Name = "Drawing"
	p.Size, p.Transparency = Vector3.new(7.6, 4.4, 0.05), 1
	plain(p)
	p.CastShadow = false
	p.CFrame = CFrame.new(Hull.SLIP - 10.64, 7.45 + 5.4, 274 - 0.6) * CFrame.Angles(0, pi / 2, 0)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize, g.LightInfluence, g.MaxDistance = Vector2.new(760, 440), 1, 70
	local K = 2 -- (it's all drawn to half that)
	local function line(x0: number, y0: number, x1: number, y1: number, thick: number, seed: number): Frame
		local d = Vector2.new(x1 - x0, y1 - y0)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset((x0 + x1) / 2 * K, (y0 + y1) / 2 * K)
		f.Size = UDim2.fromOffset((d.Magnitude + thick * 0.6) * K, thick * (0.8 + 0.5 * Hash.at(seed, 3, 11)) * K)
		f.Rotation = math.deg(math.atan2(d.Y, d.X))
		f.BackgroundColor3, f.BorderSizePixel = CHALK, 0
		f.BackgroundTransparency = 0.24 + 0.3 * Hash.at(seed, 9, 4)
		f.Parent = g
		return f
	end
	-- her, from the side: the line of her, a mast, a sail, and not much idea of how to draw any of it
	local side = { { 196, 128 }, { 214, 150 }, { 250, 164 }, { 300, 166 }, { 344, 156 }, { 362, 134 } }
	local top = { { 196, 128 }, { 240, 138 }, { 300, 141 }, { 362, 134 } }
	local n = 0
	for _, path in { side, top } do
		for i = 2, #path do
			n += 1
			line(path[i - 1][1], path[i - 1][2], path[i][1], path[i][2], 3, n)
		end
	end
	for i, x in { 226, 252, 280, 308, 336 } do
		line(x, 140, x + 2, 160 + (if i == 3 then 4 else 0), 1.6, 20 + i)
	end
	line(246, 138, 248, 32, 3, 31)
	line(234, 46, 318, 30, 2.4, 32)
	line(318, 30, 322, 124, 2, 33)
	line(322, 124, 250, 126, 2, 34)
	line(234, 46, 250, 126, 2, 35)
	line(362, 134, 372, 170, 3, 36)
	local function words(x: number, y: number, size: number, text: string, turn: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position, l.Size = UDim2.fromOffset(x * K, y * K), UDim2.fromOffset(182 * K, (size + 4) * K)
		l.FontFace = Font.new("rbxasset://fonts/families/PatrickHand.json")
		l.TextSize, l.TextColor3, l.TextTransparency = size * K, CHALK, 0.16
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Rotation, l.Text = turn, text
		l.Parent = g
		return l
	end
	words(10, 6, 21, "WHAT SHE WANTS", -1.2)
	local rows: { { job: Hull.Job, label: TextLabel, out: { Frame } } } = {}
	for i, j in Hull.JOBS do
		local y = 12 + i * 24
		local turn = 2.4 * (Hash.at(i, 6, 2) - 0.5)
		local l = words(14 + 5 * Hash.at(i, 2, 2), y, 17, j.line, turn)
		local long = min(178, 7.3 * #j.line)
		local a, b = y + 13 + 4 * (Hash.at(i, 7, 7) - 0.5), y + 12 + 5 * (Hash.at(i, 8, 7) - 0.5)
		local mid = 12 + long * (0.4 + 0.2 * Hash.at(i, 5, 5))
		local out = { line(9, a, mid, (a + b) / 2 - 1.5, 2.6, 50 + i), line(mid, (a + b) / 2 - 1.5, 18 + long, b, 2.6, 70 + i) }
		table.insert(rows, { job = j, label = l, out = out })
	end
	local named = words(206, 182, 18, "", 1.4)
	local function paint()
		for _, r in rows do
			local did = Boat.fit[r.job.key]
			local all = did >= r.job.n
			r.label.Text = r.job.line .. (if did > 0 and not all then "  (" .. r.job.n - did .. " TO GO)" else "")
			r.label.TextTransparency = if all then 0.5 else 0.16
			for _, f in r.out do
				f.Visible = all
			end
		end
		named.Text = if Boat.name ~= "" then Boat.name elseif Hull.finished(Boat.fit) then "NEEDS A NAME" else ""
	end
	g.Parent = p
	p.Parent = folder
	drawing = { paint = paint }
	paint()
end

-- What the server says's just happened to her ------------------------------------------------------------------------------------------------------------------

function Boat.heard(what: string, ...: any)
	local at = Boat.cf.Position
	if what == "fit" then
		local key: string, n: number, by: Player?, all: boolean = ...
		local job = Hull.by[key]
		if by ~= ME then
			Ear.play(if job.hammer then "BoardPlace" else "HullSoft", at + UP * 2, { vol = 0.9 })
		end
		if all then
			Hud.hint("That's all of her. She wants a name, and the blocks knocking out. The whole harbour's going to hear that.", 8, true)
		elseif n >= job.n and (Body.feet - at).Magnitude < 60 then
			Hud.stamp(if key == "planks" then "PLANKED" elseif key == "tar" then "TARRED" elseif key == "oars" then "OARS ABOARD" elseif key == "mast" then "MAST UP" elseif key == "sail" then "SAIL ON" elseif key == "rope" then "RIGGED" else "LAMP HUNG")
		end
	elseif what == "named" then
		local name: string = ...
		Ear.play("WeedCreak", at, { vol = 0.3, pitch = 1.6 })
		Hud.stamp("THE " .. name)
	elseif what == "in" then
		Ear.play("Splash", Boat.cf * Vector3.new(0, 1, -7), { vol = 1.3, pitch = 0.7 })
		Ear.play("HullDrop", at, { vol = 1 })
		for i = -1, 1 do
			Tide.splash(Boat.cf * Vector3.new(i * 2.4, 0.6, -7), 1)
		end
		if Body.seat then
			Body.jolt(-1.4, 0, 0.5)
			Body.dip(5)
			Haptics.play("land", 1)
		end
		if (Body.feet - at).Magnitude < 160 then
			Hud.hint(if Boat.floats() then "She's down, and there's no water for her yet. And everybody heard." else "She floats. And everybody heard. Get in, or get ready.", 6, true)
		end
	elseif what == "knock" then
		local hard: number, cracked: boolean = ...
		Ear.play(if cracked then "BoardBreak" else "HullKnock", Boat.cf * Vector3.new(0, 1, -4), { vol = clamp(hard / 8, 0.35, 1.2), pitch = if cracked then 0.75 else 0.9 })
		if cracked then
			Ear.play("HullDrop", at, { vol = 0.9 })
			Fx.bits(Boat.cf * Vector3.new(0, 1.6, -7), UP, 9, 9, 0.7, Vector3.new(0.3, 0.05, 0.08), Color3.fromRGB(120, 96, 66), Enum.Material.Wood)
		end
		if Body.seat then
			local k = clamp(hard / 8, 0.2, 1.3)
			Body.jolt(-1.6 * k, (math.random() - 0.5) * k, (math.random() - 0.5) * 3 * k)
			Body.dip(3 * k)
			Haptics.play("land", min(1, k))
			if cracked then
				Hud.note(if Boat.cracks >= 2 then "That's another plank gone. She's getting slow." else "That's a plank gone. She'll be slower till it's mended.", 3)
			end
		end
	elseif what == "aground" then
		Ear.play("ShingleDrag", at, { vol = 0.9 })
		Ear.play("GroanBig", at, { vol = 0.35, pitch = 1.3 })
		if Body.seat then
			Body.jolt(-1, 0, 0.4)
			Body.dip(2.5)
			Haptics.play("land", 0.7)
		end
	elseif what == "patched" then
		Ear.play("BoardPlace", at + UP * 2, { vol = 0.9 })
		if Body.seat then
			Hud.note("That'll hold.", 2)
		end
	elseif what == "off" then
		local where: Vector3 = ...
		Ear.play("WrackHurt", where, { vol = 0.9 })
		Tide.splash(where, 0.7)
	elseif what == "log" then
		local where: Vector3 = ...
		Ear.play("HullKnock", where, { vol = 0.7, pitch = 1.1 })
		Tide.splash(Vector3.new(where.X, Tide.level, where.Z), 0.2)
	elseif what == "pushed" then
		Ear.play("ShingleDrag", at, { vol = 0.7, pitch = 1.1 })
		if Body.seat then
			Body.jolt(0.6, 0, 0.3)
		end
	elseif what == "took" then
		local name: string?, where: Vector3 = ...
		Ear.play("WrackIdle", where, { vol = 0.8 })
		if name and Items.all[name] then
			Ear.play("Rattle", at, { vol = 0.7 })
			Hud.note("It's had some " .. string.lower(Items.all[name].label) .. " out of the hold.", 3)
		end
	elseif what == "hauled" then
		Ear.play("Chain", Hull.STOCKS.Position, { vol = 1 })
		Ear.play("GroanBig", Hull.STOCKS.Position, { vol = 0.4 })
		Hud.note("She's back at the foot of the slip.", 3)
	elseif what == "round" then
		local river: boolean?, why: string? = ...
		if Body.seat then
			Hud.hint(
				if why == "tonight" then "It's put you out where you went in. Not tonight, then. Whatever's coming on a seventh night, it's you it's coming for."
					elseif why == "whose" then "It's put you out where you went in. It's not your boat, and it seems to know. Whoever's she is has to be in her."
					elseif why == "page" then "It's put you out where you went in. Somebody in her isn't being written down today, and they'd get there with nothing. Leave, and come in again."
					elseif river then "There's the river again. You never turned round. You'd swear to that."
					else "There's the Slip again. You never turned round. You'd swear to that.", 8, true)
		end
	elseif what == "spilt" then
		local name: string = ...
		if Items.all[name] and Body.seat then
			Hud.hint("That shook the hold open. There goes some " .. string.lower(Items.all[name].label) .. ", over the side.", 4, true)
		end
	elseif what == "woke" then
		local alone_: boolean = ...
		Hud.say(if alone_ then "You come round in the bottom of the boat, out in the river. What you were carrying is where you fell." else "You come round in the bottom of the boat. What you were carrying is where you fell.", 6)
	end
end

-- What's worth saying about any of it, the first time it comes up
function Boat.tips(): { string }
	local out = {}
	for name in worth do
		table.insert(out, "boat_" .. name)
	end
	table.sort(out)
	table.clear(worth)
	return out
end

function Boat.start()
	folder = Instance.new("Folder")
	folder.Name = "Afloat"
	folder.Parent = workspace:WaitForChild("World"):WaitForChild("Bodies")
	Others.berth = Boat.berth
	Others.busy = busy
	local function meet(m: Instance)
		Boat.model = m
		drawn = ""
		local a = m:GetAttribute("At")
		if typeof(a) == "Vector3" then
			Boat.x, Boat.yaw, Boat.z = a.X, a.Y, a.Z
		end
	end
	for _, m in CollectionService:GetTagged("Boat") do
		meet(m)
	end
	CollectionService:GetInstanceAddedSignal("Boat"):Connect(meet)
	if not River.on then
		chalked()
	end
	local g = Instance.new("ScreenGui")
	g.Name, g.IgnoreGuiInset, g.ResetOnSpawn, g.DisplayOrder = "Fog", true, false, -2
	local f = Instance.new("Frame")
	f.Size, f.BackgroundColor3, f.BorderSizePixel, f.BackgroundTransparency, f.Visible = UDim2.fromScale(1, 1), PALE, 0, 1, false
	f.Parent = g
	g.Parent = ME:WaitForChild("PlayerGui")
	pale = f
end

return Boat
