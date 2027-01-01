--!strict
--!optimize 2
-- The people you came with. Each device says where its eyes and hands are; the walking, the leaning, the boots on the
-- boards and the panting are worked out here, so a friend is a body with weight and not a marker that slides about.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Look = require(Shared.EquipmentLook)
local Outfit = require(Shared.Outfit)
local Abed = require(Shared:WaitForChild("Abed"))
local Crew = require(Shared:WaitForChild("Crew"))
local Bolted = require(Shared:WaitForChild("Bolted"))
local Guns = require(Shared:WaitForChild("Guns"))
local Hash = require(Shared:WaitForChild("Hash"))
local Craft = require(Shared:WaitForChild("Craft"))
local Hull = require(Shared:WaitForChild("Hull"))
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Chalk = require(script.Parent.Chalk)
local Dressed = require(script.Parent.Dressed)
local Ear = require(script.Parent.Ear)
local Glare = require(script.Parent.Glare)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Herd = require(script.Parent.Herd)
local Lodge = require(script.Parent.Lodge)
local Quality = require(script.Parent.Quality)
local Tide = require(script.Parent.Tide)
local Weed = require(script.Parent.Weed)
local Worn = require(script.Parent.Worn)

export type Mate = {
	lit: boolean?, -- there's a light on them somewhere
	player: Player, model: Model, root: BasePart, seat: number, look: string, mesh: MeshPart, w: Walker.Walker,
	said: Crew.State?, left: CFrame, right: CFrame, much: { number }, curl: { number }, crouch: number, pitch: number, effort: number,
	pos: Vector3, vel: Vector3, was: Vector3, since: number,
	kit: string?, kitLeft: string?, kitSlung: string?, otherRest: { any }, -- how well made it all is, and what's been bolted on to it
	heldLeft: string, other: BasePart?, otherAt: CFrame, -- what's in their left hand, if that's a gun as well
	held: string, tool: BasePart?, toolAt: CFrame, tied: number, rest: { { part: BasePart, at: CFrame, loose: boolean } }, pin: CFrame, grip: CFrame, torch: BasePart?, watch: BasePart?, pack: BasePart?, chalk: Chalk.Chalk?, lamp: Part, beam: SpotLight, spill: PointLight, glare: Glare.Glare,
	turn: number, bend: number, limp: number, -- the swing; and once they've fallen, how flat what they held is lying
	round: number, hind: boolean, -- how far round their hips are from the way they're facing, and whether that's going backwards
	boot: { t: number, at: Vector3 }?, -- the foot they're bringing down on something
	fell: boolean, thud: number?, taken: boolean, dist: number, breath: number, out: boolean, tag: BillboardGui, name: TextLabel, seen: boolean, check: number, shown: number,
	-- on the floor but not gone: how many seconds they've got, how far somebody's got them up, and the arms they're crawling on
	down: boolean, secs: number, helped: number?, haul: number, go: number,
	stroke: number, ladder: BasePart?, rung: number, -- swimming, or hand over hand up something
	air: boolean, rise: number, -- nothing under them, and how fast they're going up or (less than nothing) down
	suit: Dressed.Suit, said_: string, slung: string?, cap: boolean?, -- what they've got on, and how it was put
	bed: CFrame?, blanket: BasePart?, -- lying down: where their eyes are
	aboard: boolean?, -- sat in the boat
}

local Others = {
	all = {} :: { [Player]: Mate }, count = 0,
	-- the floor in front of that seat in the boat, and where somebody's hands are if they're busy in it (Boat)
	berth = (function(_seat: number): CFrame? return nil end) :: (number) -> CFrame?,
	busy = (function(_seat: number): { CFrame }? return nil end) :: (number) -> { CFrame }?,
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local clamp, min, max, exp, pi = math.clamp, math.min, math.max, math.exp, math.pi

-- how far the fingers close for each of Crew.POSES
local CURL = { relax = 0.5, grip = 1.25, fat = 0.95, fist = 1.55, flat = 0.06, splay = 0.18, hook = 0.85, pinch = 1, trigger = 1.05, pull = 1.2, ready = 1.05, draw = 1.2 } :: { [string]: number }
-- where a tool sits in the right hand that grips it, and a torch in the left
local INHAND = Items.INHAND
local TORCH = Hands.grasp("L", Vector3.zero, UP, -Vector3.zAxis, 0.07):Inverse()

local folder: Folder
local clock, look, send = 0, 0, 0
local LOCAL = Players.LocalPlayer
local LIFT = 3.2 -- how long it takes to get somebody up; the server's figure too

local function ground(from: Vector3, down: number): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, -UP * down, Body.params)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide = false, false, false, false
	p.CastShadow = Quality.level.shadows
end

local function feetOf(root: BasePart, crouch: number): Vector3
	return root.Position - UP * Crew.stand(crouch)
end

local function gone(m: Mate)
	m.mesh:Destroy()
	m.lamp:Destroy()
	if m.pack then m.pack:Destroy() end
	Dressed.drop(m.suit)
	if m.chalk then Chalk.drop(m.chalk) end
	Glare.gone(m.glare)
	if m.tool then
		m.tool:Destroy()
	end
	if m.other then
		m.other:Destroy()
	end
	if m.torch then
		m.torch:Destroy()
	end
	if m.watch then
		m.watch:Destroy()
	end
	m.tag:Destroy()
	if m.blanket then
		m.blanket:Destroy()
	end
	if Others.all[m.player] == m then
		Others.all[m.player] = nil
	end
end

local function meet(player: Player, model: Model, root: BasePart)
	local which = (model:GetAttribute("Look") or "a") :: string
	local people = (ReplicatedStorage :: any).Kit.People
	local from = people:FindFirstChild("survivor_" .. which) or people.survivor_a
	local mesh = from:Clone() :: MeshPart
	mesh.Name = "friend"
	plain(mesh)
	mesh.Parent = folder
	local at = feetOf(root, 0)
	local face = root.CFrame.LookVector * FLAT
	face = if face.Magnitude > 0.1 then face.Unit else -Vector3.zAxis
	local me: Mate? = nil
	local w = Walker.new(Rig.read(mesh), "person", 11 + (model:GetAttribute("Seat") or 1) :: number * 37, at, face, function(from: Vector3, down: number): (Vector3?, Vector3?)
		if me and me.said and me.said.swimming then
			return Vector3.new(from.X, me.pos.Y, from.Z), UP -- treading water
		end
		return ground(from, down)
	end)
	local lamp = Instance.new("Part")
	lamp.Name = "Lamp"
	lamp.Size = Vector3.one * 0.1
	lamp.Transparency = 1
	plain(lamp)
	lamp.CastShadow = false
	local beam = Instance.new("SpotLight")
	beam.Angle, beam.Range, beam.Brightness, beam.Color, beam.Face, beam.Shadows = 50, 55, 0, Color3.fromRGB(255, 226, 176), Enum.NormalId.Front, false
	beam.Parent = lamp
	local spill = Instance.new("PointLight")
	spill.Range, spill.Brightness, spill.Color, spill.Shadows = 9, 0, Color3.fromRGB(255, 226, 186), false
	spill.Parent = lamp
	lamp.Parent = folder
	local torch: BasePart? = nil
	local t = (ReplicatedStorage :: any).Kit.Props:FindFirstChild("torch")
	if t then
		local p = t:Clone() :: BasePart
		plain(p)
		p.Transparency = 1
		p.Parent = folder
		torch = p
	end
	local watch: BasePart? = nil
	local face_ = (ReplicatedStorage :: any).Kit.Props:FindFirstChild("watch")
	if face_ then
		local p = face_:Clone() :: BasePart
		plain(p)
		p.CastShadow = false
		p.Size *= 1.1 -- (their cuffs are thicker than the ones you see on yourself)
		p.Parent = folder
		watch = p
	end
	-- their name, for when you look straight at them
	local tag = Instance.new("BillboardGui")
	tag.Name = "Who"
	tag.Size = UDim2.fromOffset(220, 22)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 3.35, 0)
	tag.AlwaysOnTop = true
	tag.LightInfluence = 0
	tag.MaxDistance = 70
	tag.ResetOnSpawn = false
	tag.Adornee = mesh
	local name = Instance.new("TextLabel")
	name.Size = UDim2.fromScale(1, 1)
	name.BackgroundTransparency = 1
	name.Text = player.DisplayName
	name.FontFace = Font.new("rbxasset://fonts/families/SpecialElite.json")
	name.TextSize = 15
	name.TextColor3 = Color3.fromRGB(226, 220, 204)
	name.TextStrokeColor3 = Color3.new(0, 0, 0)
	name.TextTransparency, name.TextStrokeTransparency = 1, 1
	name.Parent = tag
	tag.Parent = LOCAL:WaitForChild("PlayerGui")
	local m: Mate = {
		player = player, model = model, root = root, seat = (model:GetAttribute("Seat") or 1) :: number, look = which, mesh = mesh, w = w,
		said = nil, left = CFrame.new(-0.6, -1.1, -0.8), right = CFrame.new(0.6, -1.1, -0.8), much = { 0, 0 }, curl = { 0.5, 0.5 }, crouch = 0, pitch = 0, effort = 0,
		pos = at, vel = Vector3.zero, was = at, since = 0,
		kit = nil, kitLeft = nil, kitSlung = nil, otherRest = {}, heldLeft = "", other = nil, otherAt = CFrame.identity,
		held = "", tool = nil, toolAt = CFrame.identity, tied = 0, rest = {}, pin = CFrame.identity, grip = CFrame.identity, torch = torch, watch = watch, lamp = lamp, beam = beam, spill = spill, glare = Glare.new(lamp),
		turn = 0, bend = 0, limp = 0, round = 0, hind = false,
		boot = nil, fell = false, thud = nil, taken = false, dist = (at - Body.feet).Magnitude, breath = 0, out = false, tag = tag, name = name, seen = false, check = 0, shown = 0,
		down = false, secs = 0, helped = nil, haul = 0, go = 0, air = false, rise = 0, stroke = 0, ladder = nil, rung = 0,
		bed = nil, blanket = nil, suit = Dressed.new("friend", folder), said_ = "",
	}
	me = m
	Others.all[player] = m
	Walker.step(w, 1 / 60, { pos = at, vel = Vector3.zero, face = face, mood = "person", since = 0, jaw = 0 }, true)
end

local function hold(m: Mate, what: string, kit: string?)
	m.held, m.kit = what, kit
	if m.tool then
		m.tool:Destroy()
		m.tool = nil
	end
	m.rest = {}
	local item = Items.all[what]
	local from = item and item.mesh and (ReplicatedStorage :: any).Kit.Props:FindFirstChild(item.mesh)
	if item and from then
		local p = from:Clone() :: BasePart
		plain(p)
		p.Parent = folder
		m.tool = p
		m.toolAt = Items.offset(item, p.Size.Y)
		if item.gun then
			Look.finish(p,what)
			m.pin=CFrame.identity
			m.rest=Look.trim(p,what,item.gun.whole) :: any
		end
		if item.made then
			m.rest = Craft.dress(p, what, m.tied // 1, (ReplicatedStorage :: any).Kit.Props)
			m.pin = Craft.pin(what, p.Size.Y)
		end
		for _, x in Bolted.on(p, what, kit) do
			table.insert(m.rest, x)
		end
	end
end

-- And what's in their other hand, if there's something in that as well: a small gun, always
local function holdLeft(m: Mate, what: string, kit: string?)
	m.heldLeft, m.kitLeft, m.otherRest = what, kit, {}
	if m.other then
		m.other:Destroy()
		m.other = nil
	end
	local item = Items.all[what]
	local from = item and item.gun and item.mesh and (ReplicatedStorage :: any).Kit.Props:FindFirstChild(item.mesh)
	if item and item.gun and from then
		local p = from:Clone() :: BasePart
		plain(p)
		p.Parent = folder
		m.other, m.otherAt = p, Guns.wrist(item.gun, "L"):Inverse() * CFrame.new(item.gun.whole)
		m.otherRest = Bolted.on(p, what, kit)
	end
end

-- Where the end of it is, if it's one that has an end. It hangs off it, once it's working loose
local function ends(m: Mate)
	local t = m.tool
	if t and #m.rest > 0 then
		local lean = t.CFrame * m.pin * Craft.lean(m.tied % 1, math.sin(clock * 17) * min(1, m.vel.Magnitude * 0.05)) * m.pin:Inverse()
		for _, x in m.rest do
			x.part.CFrame = (if x.loose then lean else t.CFrame) * x.at
			x.part.Transparency, x.part.CastShadow = t.Transparency, t.CastShadow
		end
	end
end

local function headOf(m: Mate): CFrame
	return m.w.pose.Head or CFrame.new(m.pos + UP * 5.5)
end
Lodge.headOf = function(p: Player): CFrame?
	local m = Others.all[p]
	return if m then headOf(m) * CFrame.new(0, 0.38, -0.12) else nil
end

-- What they do that isn't a step or a breath
local function heard(seat: number, kind: string, at: Vector3, level: number)
	local m: Mate? = nil
	for _, o in Others.all do
		if o.seat == seat then
			m = o
		end
	end
	if not m then
		return
	end
	local head = headOf(m).Position
	if kind == "swing" then
		local item = Items.all[m.held] or Items.all.fists
		Ear.play(item.whoosh, head - UP, { vol = 0.6, hush = true })
	elseif kind == "hit" then
		-- a wall, a door, a tree: whatever they were swinging at. Bodies speak for themselves
		local d = at - head
		local hit = if d.Magnitude > 0.1 then Body.cast(head, d + d.Unit * 0.7) else nil
		if hit and (hit.Position - at).Magnitude < 1.2 then
			local s = Surfaces.of(hit.Material, hit.Instance)
			local power = clamp((level - 60) / 22, 0.2, 1)
			Fx.impact(hit.Position, hit.Normal, s, power)
			Ear.play(s.hit, hit.Position, { vol = 0.4 + 0.75 * power, hush = true })
		end
	elseif kind == "ring" then
		Ear.play("HandBell", if m.tool then m.tool.Position else head - UP, { vol = 1, hush = true })
	elseif kind == "gasp" then
		Ear.play("Gasp", head, { vol = 1, hush = true })
		m.breath, m.out = 0.5, true
	elseif kind == "cough" then
		Ear.play(if level < 60 then "DryCough" else "Cough", head, { vol = 1, hush = true })
	elseif kind == "voice" and level > 68 then
		-- shouting, on purpose: it carries
		Ear.play("Pain", head, { vol = 1.3, pitch = 1.1, near = 14, far = 260 })
	elseif kind == "voice" then
		Ear.play(if level > 58 then "Pain" else "Grunt", head, { vol = 0.8, hush = true })
	elseif kind == "thicket" then
		Ear.play("Thicket", at, { vol = 0.7, hush = true })
	elseif kind == "twig" then
		Ear.play("TwigSnap", at, { vol = 0.7, hush = true })
	elseif kind == "land" then
		Ear.play("Land", at, { vol = clamp((level - 44) / 26, 0.3, 1), hush = true })
	elseif kind == "body" then
		Ear.play("Cloth", at, { vol = 0.7, hush = true })
	elseif kind == "item" then
		Ear.play(if level > 36 then "Rattle" else "Switch", head - UP, { vol = 0.4, hush = true })
	elseif kind == "stomp" then
		m.boot = { t = 0, at = at }
		Ear.play("Cloth", m.pos + UP * 3, { vol = 0.6, hush = true })
	elseif kind == "hurt" then
		local d = (m.pos - at) * FLAT
		local way = if d.Magnitude > 0.05 then d.Unit else UP
		Walker.shove(m.w, "chest", way * clamp(level * 0.5, 5, 16), 0.45)
		Fx.blood(m.pos + UP * 4.2, way, 0.7, "you")
		Ear.play("HitFlesh", m.pos + UP * 4.2, { vol = 0.9 })
	end
end

function Others.start()
	folder = workspace:WaitForChild("World"):WaitForChild("Bodies") :: Folder
	Net.Crew.OnClientEvent:Connect(function(seat: any, what: any, at: any, level: any)
		if typeof(what) == "buffer" then
			for _, m in Others.all do
				if m.seat == seat then
					m.said = Crew.read(what) or m.said
				end
			end
		elseif type(what) == "string" and typeof(at) == "Vector3" and type(level) == "number" then
			heard(seat, what, at, level)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local m = Others.all[player]
		if m then
			gone(m)
		end
	end)
	-- one of them's got hold of an ankle: whichever's nearer to it
	Weed.theirs = function(p: Player, by: Vector3): Vector3?
		local m = Others.all[p]
		if not m or m.fell or m.w.pts then
			return nil
		end
		local a, b = m.w.feet[1].at, m.w.feet[2].at
		return (if (a - by).Magnitude < (b - by).Magnitude then a else b) + UP * 0.5
	end
	-- when what's left of them gets up, it starts from where they're lying
	Herd.lying = function(which: string, at: Vector3): Walker.Walker?
		for _, m in Others.all do
			if m.fell and not m.taken and "survivor_" .. m.look == which and (m.pos - at).Magnitude < 12 then
				m.taken = true
				m.mesh.Transparency = 1
				if m.other then
					m.other.Transparency = 1
				end
				if m.tool then
					m.tool.Transparency = 1
					ends(m)
				end
				return m.w
			end
		end
		return nil
	end;
	(Quality.changed :: BindableEvent).Event:Connect(function()
		for _, m in Others.all do
			m.mesh.CastShadow = Quality.level.shadows
			if m.other then
				m.other.CastShadow = Quality.level.shadows
			end
			if m.tool then
				m.tool.CastShadow = Quality.level.shadows
			end
		end
	end)
end

local function breathing(m: Mate, dt: number)
	local e = m.effort
	if m.fell or (m.said and m.said.held) or m.dist > 60 then
		return
	end
	local v = m.vel.Magnitude
	local rate = 0.22 + 0.72 * min(1, e)
	if v > 9 then
		rate = rate * 0.3 + v / (1.3 + 0.255 * v) / 4 * 0.7
	end
	m.breath += dt * rate
	local n = clamp(math.floor(e * 3.4), 0, 3)
	if not m.out and m.breath >= 0.45 then
		m.out = true
		if e > 0.22 then
			Ear.play("Out" .. n, headOf(m).Position, { vol = 0.15 + 0.85 * min(1, e) ^ 1.25, hush = true })
		end
		if m.dist < 45 then
			local h = headOf(m)
			Fx.breathe(CFrame.lookAlong((h * CFrame.new(0, 0.25, -0.2)).Position, h.LookVector), min(1, 0.3 + e), 0.8, m.vel)
		end
	elseif m.breath >= 1 then
		m.breath -= 1
		m.out = false
		if e > 0.3 then
			Ear.play("In" .. n, headOf(m).Position, { vol = 0.1 + 0.7 * min(1, e) ^ 1.3, hush = true })
		end
	end
end

local function boots(m: Mate)
	for _, s in m.w.steps do
		if m.dist < 95 then
			local hit = workspace:Raycast(s.at + UP * 0.6, -UP * 1.6, Body.params)
			local surface = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
			local v = m.vel.Magnitude
			local vol = clamp(0.2 + v * 0.055, 0.2, 1.05) * (1 - 0.55 * m.crouch) * (0.6 + 0.4 * s.weight)
			Ear.play(surface.step, s.at, { vol = vol, hush = true })
			if v > 9 then
				Ear.play("Cloth", s.at + UP * 3, { vol = 0.35, hush = true })
			end
			if surface.name == "wood" and math.random() < 0.13 then
				Ear.play("FloorCreak", s.at, { vol = 0.4, hush = true })
			end
			if m.dist < 40 and v > 6 and (surface.name == "dirt" or surface.name == "leaves" or surface.name == "gravel") then
				Fx.dust(s.at, UP, surface.dust, 0.1, 0.2)
			end
		end
	end
end

-- A name, faintly, when you look right at them
local function named(m: Mate, dt: number, headAt: Vector3, eye: Vector3, ahead: Vector3)
	m.check -= dt
	if m.check <= 0 then
		m.check = 0.25
		local d = headAt - eye
		m.seen = m.dist < 62 and d.Magnitude > 0.1 and ahead:Dot(d.Unit) > 0.965 and Body.cast(eye, d * 0.97) == nil
	end
	m.shown += ((if m.seen and not m.fell then 1 else 0) - m.shown) * min(1, dt * 6)
	m.tag.Enabled = m.shown > 0.02
	m.name.TextTransparency = 1 - 0.85 * m.shown
	m.name.TextStrokeTransparency = 1 - 0.5 * m.shown
end

-- On their back, in a bed, with a blanket over them
local function lying(m: Mate, at: CFrame, dt: number)
	local rig = m.w.rig
	if m.bed ~= at then
		m.bed = at
		Ear.play("Cloth", at.Position, { vol = 0.9 })
		Ear.play("BedCreak", at.Position, { vol = 0.8, delay = 0.2 })
		if m.blanket then
			m.blanket:Destroy()
			m.blanket = nil
		end
		local long = (m.model:GetAttribute("BedLong") or 1) :: number
		local from = (ReplicatedStorage :: any).Kit.Props:FindFirstChild("blanket")
		if from and long > 0.7 then
			local b = from:Clone() :: MeshPart
			plain(b)
			b.Size *= Vector3.new(1.04, 1.12, long)
			b.CFrame = Abed.blanket(at, long) * CFrame.new(0, b.Size.Y / 2, 0)
			b.Parent = m.mesh.Parent
			m.blanket = b
		end
	end
	-- (asleep, or as good as)
	m.breath = (m.breath + dt * 0.21) % 1
	m.vel, m.effort = Vector3.zero, 0
	Abed.lie(rig, at, math.sin(m.breath * 2 * pi), 0.35 * Hash.wander(clock * 0.05, m.seat * 7), if m.blanket then 0 else 1)
	local world, ix, pose = rig.world, rig.index, m.w.pose
	pose.Pelvis, pose.Chest, pose.Head = world[ix.Pelvis], world[ix.Chest], world[ix.Head]
	if m.tool then
		m.tool.Transparency = 1
		ends(m)
	end
	if m.other then
		m.other.Transparency = 1
	end
	if m.torch then
		m.torch.Transparency = 1
	end
	m.beam.Brightness, m.spill.Brightness = 0, 0
end

-- and what they've got on, once they're where they are. Whatever was on them when they fell stays on them
local function dressed(m: Mate)
	local said = (m.model:GetAttribute("Worn") or "") :: string
	local slung = m.model:GetAttribute("Slung") :: string?
	local kit = m.model:GetAttribute("KitSlung") :: string?
	if not m.fell and (said ~= m.said_ or slung ~= m.slung or kit ~= m.kitSlung) or m.suit.for_ ~= m.w.rig then
		m.said_, m.slung, m.kitSlung = said, slung, kit
		local on = Outfit.read(said)
		m.cap = on.head ~= nil and Outfit.all[on.head].lamp == true
		Dressed.set(m.suit, m.w.rig, on, m.look, slung, kit)
	end
	if not m.taken then
		m.mesh.Transparency = if m.suit.bare then 1 else 0
	end
	Dressed.step(m.suit, not m.taken and m.dist < 260)
end

local function step(m: Mate, dt: number, eye: Vector3, ahead: Vector3)
	local w = m.w
	local root = m.root
	local s = m.said
	-- fell: the attribute says which way
	local push = m.model:GetAttribute("Fell")
	-- or something's got them by the leg, and it's off with them
	local by = m.model:GetAttribute("Towed") :: number?
	if (push or by) and not m.fell then
		m.fell = true
		m.thud = clock + (if by then 0.8 else 0.45)
		Walker.drop(w, if push then (push :: Vector3) * 1.1 else Vector3.zero)
		Ear.play("Pain", headOf(m).Position, { vol = if by then 1.2 else 0.9 })
	elseif m.fell and not push and not by and not m.taken then
		-- and back up again
		m.fell, m.thud = false, nil
		m.was = feetOf(root, m.crouch)
		Walker.getUp(w, m.was)
		Ear.play("Cloth", m.pos + UP * 2, { vol = 1 })
		Ear.play("Gasp", headOf(m).Position, { vol = 0.6 })
	end
	local secs = m.model:GetAttribute("Down") :: number?
	m.down, m.secs = secs ~= nil, secs or 0
	if m.down and m.model:GetAttribute("Helped") then
		if not m.helped then
			m.helped = 0
			Walker.getUp(w, m.pos)
		end
		m.helped = min(1, m.helped :: number + dt / (LIFT * ((m.model:GetAttribute("Quick") or 1) :: number)))
	elseif m.helped then
		m.helped = nil
		if m.fell then
			Walker.drop(w) -- they've been let go of
		end
	end
	if m.thud and clock > m.thud then
		m.thud = nil
		Ear.play("BodyFall", m.pos + UP, { vol = 0.9 })
	end
	local ease = 1 - exp(-dt * 14)
	if s and m.down then
		m.crouch += (s.crouch - m.crouch) * ease
	elseif s and not m.fell then
		m.crouch += (s.crouch - m.crouch) * ease
		m.pitch += (s.pitch - m.pitch) * ease
		m.effort += (s.effort - m.effort) * min(1, dt * 3)
		-- a swing is over in a few messages, so follow those closely and anything slower smoothly
		local quick = 1 - exp(-dt * (if (s.right.Position - m.right.Position).Magnitude > 0.35 then 30 else 17))
		m.left = m.left:Lerp(s.left, quick)
		m.right = m.right:Lerp(s.right, quick)
		m.turn += (s.turn - m.turn) * (1 - exp(-dt * 26))
		m.bend += (s.bend - m.bend) * (1 - exp(-dt * 26))
	end
	local aboard = m.model:GetAttribute("Aboard") :: number?
	local berth = if aboard and not by and (not m.fell or m.down) then Others.berth(aboard) else nil
	if not m.fell or m.down or by then
		local at = if berth then berth.Position else feetOf(root, m.crouch)
		if (berth ~= nil) ~= (m.aboard == true) then
			m.aboard, m.was = berth ~= nil, at
		end
		local v = (at - m.was) / max(dt, 1 / 240)
		m.was = at
		if v.Magnitude < 60 then
			m.vel = m.vel:Lerp(v * FLAT, min(1, dt * 11))
			m.rise += (v.Y - m.rise) * min(1, dt * 25)
		end
		m.pos = at
	else
		m.vel *= exp(-dt * 8)
	end
	m.dist = (m.pos - eye).Magnitude
	m.since += dt
	local pts, old = w.pts, w.old
	if by and pts and old then
		-- all of them goes where the middle of them's gone, and the one foot goes where that is
		local off = m.pos + UP * 0.6 - pts[1]
		off = if off.Magnitude > 9 then off else off * min(1, dt * 14)
		for i in pts do
			pts[i] += off
			old[i] += off
		end
		local hand = Herd.hand(by)
		if hand then
			pts[14] += (hand - pts[14]) * min(1, dt * 20)
			old[14] = pts[14]
		end
		w.rest, w.asleep = 0, false
	end

	local bed = m.model:GetAttribute("Bed") :: CFrame?
	if bed and not m.fell then
		lying(m, bed, dt)
		dressed(m)
		named(m, dt, headOf(m).Position, eye, ahead)
		return
	elseif m.bed then
		-- up off it: they're stood at the side of it
		m.bed = nil
		w.r += Vector3.new(99, 0, 0)
		Ear.play("Cloth", m.pos + UP * 2, { vol = 1 })
		Ear.play("BedCreak", m.pos + UP, { vol = 0.8 })
		if m.blanket then
			m.blanket:Destroy()
			m.blanket = nil
		end
	end

	local facing = root.CFrame.LookVector * FLAT
	facing = if facing.Magnitude > 0.1 then facing.Unit else -Vector3.zAxis
	local yaw = math.atan2(-facing.X, -facing.Z)
	local turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(m.pitch, 0, 0)

	-- which hands are holding on to something
	local poses = if s then s.poses else { 0, 0 }
	for k = 1, 2 do
		local on = if poses[k] > 0 and not m.fell then 1 else 0
		-- (all the way on is all the way on: one that slipped and caught hold again every frame had everything they held trembling)
		m.much[k] = if on > 0 then min(1, m.much[k] + dt * 6) else max(0, m.much[k] - dt * 5)
		local want = CURL[Crew.POSES[poses[k]] or "relax"] or 0.5
		m.curl[k] += (want - m.curl[k]) * min(1, dt * 14)
	end

	local boot = m.boot
	if boot then
		boot.t += dt
		if boot.t > Walker.STAMPED or m.fell then
			m.boot = nil
		end
	end
	-- crouching folds the legs and the back both
	local afloat = s ~= nil and s.swimming and not m.fell and not berth
	w.t.crouch = 0.955 - 0.40 * m.crouch - (if afloat then 0.12 else 0)
	w.t.hunch = 0.08 + 0.62 * m.crouch + 0.3 * m.bend + (if afloat then 0.12 else 0)
	-- nobody goes sideways square on. The hips go some of the way round to where they're off to (or away from it, going
	-- backwards), and from the waist up they're facing what they were facing
	local round = 0
	local quick = m.vel.Magnitude
	if quick > 1.5 and not m.fell and not m.down and not boot and not afloat and not (s and s.ladder) then
		local off = math.atan2(-m.vel.X, -m.vel.Z) - yaw
		off = (off + pi) % (2 * pi) - pi
		m.hind = math.abs(off) > (if m.hind then 1.8 else 2.05)
		if m.hind then
			off -= math.sign(off) * pi
		end
		round = clamp(off * 0.75, -0.8, 0.8) * min(1, (quick - 1.5) / 3) * (1 - min(1, math.abs(m.turn)))
	end
	m.round += (round - m.round) * min(1, dt * 9)
	-- a swing comes from the hips: wound back, the shoulders go round with it, and through
	w.t.twist = m.turn * 0.95 - m.round

	-- the hands are measured from the eyes; hang that frame on the shoulders it belongs to, a little lower than you'd hold
	-- it in front of your own face
	local chest = w.pose.Chest
	local grip: { CFrame }? = nil
	if chest and (m.much[1] > 0 or m.much[2] > 0) then
		local ix = w.rig.index
		local a, b = w.rig.world[ix.UpArmL], w.rig.world[ix.UpArmR]
		local mid = (a.Position + b.Position) / 2
		local from = CFrame.new(mid) * CFrame.Angles(0, m.turn * 1.05, 0) * turn * CFrame.new(0, 0.94 - 0.42 * (1 - 0.6 * m.crouch), -0.06)
		grip = { from * m.left, from * m.right }
	end
	if berth and not m.fell and aboard then
		-- (an oar, or the tiller)
		local on = Others.busy(aboard)
		if on then
			grip = on
			m.much[1], m.much[2] = min(1, m.much[1] + dt * 11), min(1, m.much[2] + dt * 11)
			m.curl[1], m.curl[2] = 1.25, 1.25
		end
	end
	local headAt = headOf(m).Position
	-- hand over hand along the floor
	local crawl: Walker.Crawl? = nil
	if m.down and not m.helped then
		local v = m.vel.Magnitude
		m.go += ((if v > 0.4 then 1 else 0) - m.go) * min(1, dt * 5)
		m.haul = (m.haul + v * dt / 2.8) % 1
		if m.go > 0.03 then
			crawl = { u = m.haul, go = m.go } :: Walker.Crawl
		end
	else
		m.go = 0
	end
	-- on a ladder: which one, and how far down it
	local rungs: number? = nil
	if s and s.ladder and not m.fell then
		local on = m.ladder
		if not on then
			local far = 5
			for _, p in CollectionService:GetTagged("Use") do
				if p:IsA("BasePart") and p:GetAttribute("Use") == "ladder" then
					local d = ((p:GetAttribute("Edge") :: Vector3 - m.pos) * FLAT).Magnitude
					if d < far then
						on, far = p, d
					end
				end
			end
			m.ladder = on
		end
		if on then
			rungs = (on:GetAttribute("Edge") :: Vector3).Y - m.pos.Y
			local n = math.floor(rungs :: number / 1.1)
			if n ~= m.rung then
				m.rung = n
				Ear.play("Rung", m.pos, { vol = 0.6, hush = true })
			end
		end
	else
		m.ladder = nil
	end
	-- off the edge of something, or on the way over it. Running down stairs or a bank isn't that: the ground's never far off, and
	-- the steeper it is the further it can be under the middle of them
	if m.fell or m.down or afloat or rungs or berth then
		m.air = false
	else
		local floor, normal = ground(m.pos + UP * 1.2, 6)
		local gap = if floor and normal then m.pos.Y - floor.Y - 2 * (1 - normal.Y) else 9
		m.air = s ~= nil and s.climbing or gap > (if m.air then 0.25 else 0.7) and m.rise < (if m.air then -2 else -5)
	end
	Walker.step(w, dt, {
		pos = m.pos, vel = m.vel, face = (CFrame.Angles(0, m.round, 0) * facing), look = headAt + turn.LookVector * 14, mood = "person", since = m.since,
		boot = m.boot, crawl = crawl, help = m.helped, rungs = rungs, sit = if berth and not m.down then Hull.SEAT - Hull.FLOOR else nil, kick = if afloat then m.stroke else nil, air = m.air or nil, grip = grip, much = m.much, curl = m.curl, jaw = if m.effort > 0.55 then 0.12 + 0.16 * math.sin(m.breath * 2 * pi) else 0,
	}, true)
	if afloat then
		local before = m.stroke
		m.stroke += dt * (0.16 + 0.085 * m.vel.Magnitude)
		if (m.stroke - 0.3) % 1 < (before - 0.3) % 1 and m.vel.Magnitude > 1 then
			Ear.play("Stroke", m.pos + UP * 4, { vol = 0.7, hush = true })
			Tide.splash(m.pos + UP * 4.7 + facing * 1.6, 0.12)
		end
	elseif not m.fell and not rungs and not berth then
		boots(m)
	end
	breathing(m, dt)

	-- what they're carrying
	local held = (m.model:GetAttribute("Held") or "") :: string
	local tied = (m.model:GetAttribute("Tied") or 0) :: number
	local kit = m.model:GetAttribute("Kit") :: string?
	if held ~= m.held or kit ~= m.kit or tied // 1 ~= m.tied // 1 then
		m.tied = tied
		hold(m, held, kit)
	end
	m.tied = tied
	local with = (m.model:GetAttribute("HeldLeft") or "") :: string
	local kitLeft = m.model:GetAttribute("KitLeft") :: string?
	if with ~= m.heldLeft or kitLeft ~= m.kitLeft then
		holdLeft(m, with, kitLeft)
	end
	local ix = w.rig.index
	local right, left = w.rig.world[ix.HandR], w.rig.world[ix.HandL]
	if m.model:GetAttribute("WovenPack") and not m.taken and not m.fell and not m.blanket then
		if not m.pack then
			local pack=(ReplicatedStorage :: any).Kit.Props.wovenpack:Clone() :: BasePart
			plain(pack)
			pack.Parent=folder
			m.pack=pack
		end
		local back=w.rig.world[ix.Chest]
		m.pack.CFrame=back*CFrame.new(0,.1,.78)
	elseif m.pack then
		m.pack:Destroy()
		m.pack=nil
	end
	dressed(m)
	-- and what the Set's done to their arms
	local set = m.model:GetAttribute("Set") or 0
	if set > 0 and not m.taken then
		local c = m.chalk or Chalk.new(folder)
		m.chalk = c
		Chalk.set(c, set, function(name: string): CFrame?
			local i = ix[name]
			return if i then w.rig.world[i] else nil
		end, not m.blanket)
	elseif m.chalk then
		Chalk.drop(m.chalk)
		m.chalk = nil
	end
	m.limp = if m.fell then min(1, m.limp + dt * 2.2) else 0
	if m.tool and not m.taken then
		m.tool.CFrame = Walker.lay(right * INHAND, m.limp * m.limp) * m.toolAt
	end
	-- neither hand's free for it in the water, or on a ladder
	local busy = afloat or rungs ~= nil
	if m.tool and not m.taken then
		m.tool.Transparency = if busy then 1 else 0
		ends(m)
	end
	if m.other and not m.taken then
		m.other.CFrame = left * m.otherAt
		m.other.Transparency = if busy or m.fell then 1 else 0
		for _, x in m.otherRest do
			x.part.CFrame, x.part.Transparency = m.other.CFrame * x.at, m.other.Transparency
		end
	end
	local cap = m.cap == true -- it's on their hat
	local lit = s ~= nil and s.light and not m.fell and (cap or not afloat)
	m.lit = lit
	local two = (Items.all[m.held] or Items.all.fists).second ~= nil and m.held ~= "" or m.other ~= nil
	local torch = left * TORCH
	m.grip = torch
	if m.watch then
		m.watch.CFrame = Rig.cuff(w.rig, "L") * CFrame.new(0, 0, -0.013)
		m.watch.Transparency = if m.taken or m.dist > 70 then 1 else 0
	end
	if m.torch then
		m.torch.CFrame = torch * Items.offset(Items.all.torch, m.torch.Size.Y)
		m.torch.Transparency = if lit and not two and not busy and not cap then 0 else 1
	end
	if lit then
		if cap then
			m.lamp.CFrame = CFrame.new((headOf(m) * CFrame.new(0, 0.44, -0.74)).Position) * turn
		elseif two or busy then
			m.lamp.CFrame = (chest or CFrame.new(m.pos + UP * 4)) * CFrame.new(-0.3, 0.1, -0.6)
			m.lamp.CFrame = CFrame.new(m.lamp.Position) * turn
		else
			m.lamp.CFrame = CFrame.lookAlong((torch * CFrame.new(0, 0.66, 0)).Position, torch.YVector)
		end
		m.beam.Brightness, m.spill.Brightness = 3, 0.3
	else
		m.beam.Brightness, m.spill.Brightness = 0, 0
	end
	Glare.step(m.glare, m.lamp, if lit then 1 else 0, eye)

	named(m, dt, headAt, eye, ahead)
end

-- The nearest of them who's on the floor and could still be got up
function Others.down(): Mate?
	local best: Mate?, d = nil, 1e9
	for _, m in Others.all do
		if m.down and m.dist < d then
			best, d = m, m.dist
		end
	end
	return best
end

-- Somewhere to take hold of them by: under an arm, round the ribs, or by the belt
type Hold = { bone: string, by: Vector3 }
local HOLDS: { Hold } = {
	{ bone = "UpArmL", by = Vector3.zero }, { bone = "UpArmR", by = Vector3.zero },
	{ bone = "Chest", by = Vector3.new(-0.5, 0, 0) }, { bone = "Chest", by = Vector3.new(0.5, 0, 0) },
	{ bone = "Pelvis", by = Vector3.new(-0.48, 0.2, 0) }, { bone = "Pelvis", by = Vector3.new(0.48, 0.2, 0) },
}

-- Which two of those are nearest to where your own two hands would go
function Others.holds(m: Mate): { [string]: Hold }
	local ix, r = m.w.rig.index, m.w.rig.world
	local fwd = Body.heading(Body.yaw)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local mid = r[ix.Chest].Position:Lerp(r[ix.Pelvis].Position, 0.35)
	local out: { [string]: Hold } = {}
	for _, side in { "L", "R" } do
		local best, least = HOLDS[1], 1e9
		for i, h in HOLDS do
			local at = r[ix[h.bone]] * h.by
			local d = at - mid
			local cost = math.abs(d:Dot(right) - (if side == "L" then -0.55 else 0.55)) + 0.5 * d:Dot(fwd) - 0.3 * d.Y + (if i > 2 then 0.12 else 0)
			if out.L and (r[ix[out.L.bone]] * out.L.by - at).Magnitude < 0.45 then
				cost += 9
			end
			if cost < least then
				best, least = h, cost
			end
		end
		out[side] = best
	end
	return out
end

-- And that hand on it
function Others.hold(m: Mate, side: string, h: Hold): CFrame
	local at = m.w.rig.world[m.w.rig.index[h.bone]] * h.by
	local out = Body.cf.Position - at
	out = if out.Magnitude > 0.1 then out.Unit else UP
	return Hands.palm(side, at + out * 0.24, out, -out * FLAT + UP * 0.2)
end

-- Tells the others where your own eyes and hands are
local function tell(dt: number)
	send -= dt
	if send > 0 then
		return
	end
	local fast = Hands.swing ~= nil or Hands.shoving > 0 or Hands.stomping ~= nil
	send = 1 / (if fast then Crew.FAST else Crew.RATE)
	local at = CFrame.new(Body.feet + UP * Crew.eye(Body.crouch)) * CFrame.Angles(0, Body.yaw, 0) * CFrame.Angles(Body.pitch, 0, 0)
	local back = at:Inverse()
	local function pose(side: string): number
		return if Hands.free[side] and not Body.swimming then 0 else table.find(Crew.POSES, Hands.poses[side]) or 1
	end
	local s = Hands.swing
	local through = if s and not s.nail then clamp(s.theta / 1.6, -1, 1) else 0
	Net.Crew:FireServer(Crew.pack({
		crouched = Body.crouched, light = Hands.light and (Worn.lamp or Hands.item.lamp == true or Hands.torch and not Hands.both), climbing = Body.climb ~= nil, swimming = Body.swimming, ladder = Body.ladder ~= nil, held = Body.held, sprinting = Body.sprinting, listening = Body.leaning > 0.5,
		effort = Body.effort, pitch = Body.pitch, crouch = Body.crouch, poses = { pose("L"), pose("R") },
		left = back * Hands.wrist("L"), right = back * Hands.wrist("R"), turn = if s then -s.d.X * through else 0, bend = clamp((if s then -s.d.Y * through else 0) + 0.7 * Body.stooped + 0.42 * Body.braced * Body.against, -1, 1),
	}))
end

function Others.step(dt: number)
	clock += dt
	look -= dt
	if look <= 0 then
		look = 0.4
		local n = 0
		for _, p in Players:GetPlayers() do
			if p ~= LOCAL then
				n += 1
				local model = p.Character
				local m = Others.all[p]
				if m and (m.model ~= model or not m.root.Parent) then
					gone(m)
					m = nil
				end
				local root = model and model:FindFirstChild("HumanoidRootPart")
				if not m and model and model.Parent and root and root:IsA("BasePart") then
					meet(p, model, root)
				end
			end
		end
		Others.count = n
	end
	if Others.count == 0 then
		return
	end
	local eye, ahead = Body.cf.Position, Body.cf.LookVector
	for _, m in Others.all do
		if m.root.Parent then
			step(m, dt, eye, ahead)
		end
	end
	if Body.alive then
		tell(dt)
	end
end

return Others
