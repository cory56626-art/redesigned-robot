--!strict
-- The Sawyer's hands, and what comes off them. Nothing's in them: there's only the air at the ends of his fingers going round,
-- and sawdust. Point and flick, and there's a cut from there to whatever's in front; put his arm across, and it's a wide one.
-- What he's cut keeps a hot line in it for a while. What it did to them is for the server to say (server/Sawyer).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Rules = require(Shared:WaitForChild("Sawyer"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Aim = require(script.Parent.Aim)
local Blaze = require(script.Parent.Blaze)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Others = require(script.Parent.Others)
local Paths = require(script.Parent.Paths)
local Quality = require(script.Parent.Quality)

type Strip = { p: BasePart, t: number, life: number, grow: number, from: CFrame, long: number, size: Vector3, clear: number, live: boolean }
type Kerf = { where: string, tilt: number, p: BasePart, t: number }
type Bar = { p: BasePart, light: PointLight, sparks: ParticleEmitter, t: number, path: { from: Vector3, to: Vector3, secs: number, t: number }?, hiss: any }

local Sawyer = { hot = 0, seized = 0, cuts = 0, drawing = nil :: number? } -- drawing: how long he's been at it

local UP = Vector3.yAxis
local sin, pi, clamp, min, max, random = math.sin, math.pi, math.clamp, math.min, math.max, math.random
local BIRCH, HOT, WHITE, DUST = Color3.fromRGB(246, 232, 204), Color3.fromRGB(255, 122, 38), Color3.fromRGB(255, 244, 222), Color3.fromRGB(206, 176, 128)
local folder: Folder
local clock = 0
local last = -9 -- when the saw last went into anything
local due = 0
local pressed: number? = nil -- since when the big button's been down
local armed = false -- a bar to draw, instead of a cut
local let = false -- and let go of before it was ready: so it goes the moment it is
local side = 1 -- which way the last one lay, and which hand it was
local strips: { Strip } = {}
local kerfs: { [number]: { Kerf } } = {}
local bars: { [Player]: Bar } = {}
type Hand = { disc: BasePart, teeth: { BasePart } }
local discs: { [Player]: { L: Hand, R: Hand, light: PointLight, smoke: ParticleEmitter, up: number } } = {}
local scars: { { p: BasePart, t: number } } = {}
local nextScar = 1
-- what each arm's doing: where it is along it, and what it is
local move: { kind: string, hand: string, t: number, tilt: number, way: Vector3 }? = nil

local function part(name: string, size: Vector3, color: Color3, clear: number): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Transparency, p.Size = Enum.Material.Neon, color, clear, size
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CFrame = CFrame.new(0, -400, 0)
	p.Parent = folder
	return p
end

-- A frame looking along way, rolled over by tilt
local function along(at: Vector3, way: Vector3, tilt: number): CFrame
	return CFrame.lookAlong(at, way, if math.abs(way.Y) > 0.97 then Vector3.xAxis else UP) * CFrame.Angles(0, 0, tilt)
end

-- What it looks like ------------------------------------------------------------------------------------------------------------

local function strip(from: CFrame, size: Vector3, grow: number, life: number, clear: number, color: Color3)
	local s: Strip? = nil
	for _, x in strips do
		if not x.live then
			s = x
			break
		end
	end
	if not s then
		if #strips >= 64 then
			return
		end
		s = { p = part("Cut", Vector3.one, BIRCH, 1), t = 0, life = 0, grow = 0, from = from, long = 0, size = size, clear = 0, live = false }
		table.insert(strips, s :: Strip)
	end
	local x = s :: Strip
	x.t, x.life, x.grow, x.from, x.size, x.clear, x.live = 0, life, grow, from, size, clear, true
	x.p.Color = color
end

-- hot: the hotter it's running, the more of it there is to see
local function shade(hot: number): Color3
	return BIRCH:Lerp(HOT, clamp(hot * 1.1 - 0.15, 0, 0.85))
end

-- A long thin one, from there to there; and where it ends, what it's done: a line struck clean across whatever that is
local function line(from: Vector3, way: Vector3, far: number, tilt: number, hot: number, struck: boolean?)
	local at = along(from + way * 1.6, way, tilt)
	strip(at, Vector3.new(0.2, 0.008, far - 1.6), 0.04, 0.14, 0.72, shade(hot))
	strip(at, Vector3.new(0.035, 0.035, far - 1.6), 0.03, 0.1, 0.2, WHITE)
	if struck ~= false then
		local over = along(from + way * (far - 0.35), way, tilt) * CFrame.Angles(0, pi / 2, 0) * CFrame.new(0, 0, 1.5)
		strip(over, Vector3.new(0.03, 0.05, 3), 0.05, 0.2, 0, WHITE)
		strip(over, Vector3.new(0.02, 0.19, 3), 0.05, 0.16, 0.6, shade(hot + 0.3))
	end
end

-- And a wide one, round in front of him: an edge, and a little of the air behind it
local function fan(from: Vector3, way: Vector3, tilt: number, hot: number, flip: number)
	local at = along(from, way, tilt)
	local n = 15
	local step = 2 / n
	local long = 6.8 * step * 1.1
	for i = 1, n do
		local u = (i - 0.5) / n
		local cf = at * CFrame.Angles(0, (1 - 2 * u) * flip, 0) * CFrame.new(0, 0, -6.8)
		local full = sin(pi * u) ^ 0.6 -- (it comes to a point, both ends)
		-- (it goes round: the far end of it's a moment behind)
		strip(cf, Vector3.new(long, 0.02 + 0.045 * full, 0.05), -0.006 * i, 0.15, 0.02, WHITE)
		strip(cf * CFrame.new(0, 0, 0.3 * full), Vector3.new(long, 0.01, 0.6 * full), -0.006 * i, 0.2, 0.62, shade(hot))
	end
end

-- What's left in a wall
local function scar(at: Vector3, normal: Vector3, way: Vector3, tilt: number, long: number)
	local s = scars[nextScar]
	if not s then
		s = { p = part("Scar", Vector3.one, HOT, 1), t = 99 }
		scars[nextScar] = s
	end
	nextScar = nextScar % 14 + 1
	local right = along(at, way, tilt).RightVector
	right -= normal * right:Dot(normal)
	right = if right.Magnitude > 0.1 then right.Unit else normal:Cross(UP)
	s.p.Size = Vector3.new(long, 0.05, 0.04)
	s.p.CFrame = CFrame.fromMatrix(at, right, normal:Cross(right))
	s.t = 0
end

local function sound(kind: string, at: Vector3?, hot: number)
	if kind == "rip" then
		Ear.play("WhooshLight", at, { vol = 1, pitch = 1.75 + 0.15 * random() })
		Ear.play("SawStroke", at, { vol = 0.3 + 0.3 * hot, pitch = 2.5 + 0.3 * random() })
	else
		Ear.play("WhooshHeavy", at, { vol = 1, pitch = 1.3 + 0.1 * random() })
		Ear.play("SawStroke", at, { vol = 0.55 + 0.35 * hot, pitch = 1.5 + 0.15 * random() })
	end
end

-- Cutting -----------------------------------------------------------------------------------------------------------------------

local function able(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.climb and not Body.ladder and not Body.swimming and Body.afloat < 0.3 and Body.gripped <= 0 and not Body.aloft
		and not Caught.by and not Body.locked and Hands.shoving == 0 and not Hands.stomping and not Hands.ending and not Hands.flare and Input.enabled
end

local function heat(much: number)
	Sawyer.hot = min(1.3, Sawyer.hot + much)
	last = clock
	if Sawyer.hot >= 1 then
		Sawyer.hot, Sawyer.seized = Rules.AFTER, Rules.SEIZED
		Ear.play("Grind", nil, { vol = 0.9, pitch = 0.62 })
		Ear.play("GunStrain", nil, { vol = 1, pitch = 0.6 })
		Haptics.play("clang", 1)
		Hud.note("SEIZED. Shove, and keep off them till it frees", 2.6)
	end
end

-- Whoever that goes through, and what it ends in: no further than the first wall. hits, and the wall
local function through(from: Vector3, way: Vector3, far: number): ({ { id: number, where: string, at: Vector3, d: number } }, RaycastResult?)
	local hit = Body.cast(from, way * far)
	local stop = if hit then hit.Distance + 0.3 else far
	local out = {}
	for _, h in Herd.shot(from, way, far) do
		if h.d < stop then
			table.insert(out, h)
		end
	end
	return out, hit
end

local function met(hit: RaycastResult, way: Vector3, tilt: number, power: number, wide: number)
	local s = Surfaces.of(hit.Material, hit.Instance)
	Fx.impact(hit.Position, hit.Normal, s, power)
	Fx.dust(hit.Position, hit.Normal, DUST, 0.3 * power, 0.7 * power)
	Ear.play(s.hit, hit.Position, { vol = 0.3 + 0.4 * power, pitch = 1.3 })
	if s.name == "metal" or s.name == "stone" then
		Ear.play("HitMetal", hit.Position, { vol = 0.25, pitch = 1.7 })
	end
	if hit.Instance.Name ~= "Glass" and hit.Instance.Anchored and s.name ~= "water" then
		scar(hit.Position, hit.Normal, way, tilt, wide)
	end
end

-- Which hand: the other one, if there's nothing in that
local function hand(): string
	return if side > 0 and Hands.free.L and not Hands.wanted("L", "saw") then "L" else "R"
end

local function rip()
	local sum = Paths.sum
	due = clock + Rules.every(sum)
	side = -side
	Sawyer.cuts += 1
	local cam, reach = Body.cf, Rules.reach(sum)
	local from = cam.Position
	local way = Aim.shot(from, cam.LookVector, 0)
	local got, wall = through(from, way, reach)
	if #got == 0 then
		-- (close to, whoever's all but in front of him's who he means)
		local thumb = Input.device == "touch"
		local at = Herd.target(from, cam.LookVector, 10, if thumb then 0.3 else 0.16, 0.04)
		if at then
			way = (at - from).Unit
			got, wall = through(from, way, reach)
		end
	end
	local tilt = (0.35 + 0.5 * random()) * side
	local most = 1 + sum.through
	local hits = {}
	for i = 1, min(#got, most) do
		local h = got[i]
		hits[i] = { h.id, h.where }
		Herd.sawn(h.id, h.where, way * 5, if i == 1 then 0.55 else 0.4, h.at)
	end
	local far = if #got >= most then got[most].d elseif wall then wall.Distance else reach
	local h = hand()
	move = { kind = "rip", hand = h, t = 0, tilt = tilt, way = way }
	local off = (cam * CFrame.new(if h == "L" then -0.3 else 0.3, -0.34, -1.2)).Position
	local to = from + way * far - off
	line(off, to.Unit, to.Magnitude, tilt, Sawyer.hot, #hits > 0 or wall ~= nil)
	sound("rip", nil, Sawyer.hot)
	Haptics.play(if #hits > 0 then "hit" else "tap", if #hits > 0 then 0.55 else 0.5)
	Body.jolt(0.12, -0.25 * side, 0.2 * side)
	Body.heard(Rules.loud(Rules.RIP.loud, Sawyer.hot))
	local on, at = nil, nil
	if wall and #hits < most then
		met(wall, way, tilt, 0.5, 0.9)
		on, at = wall.Instance, wall.Position
	end
	Net.Act:FireServer("path", "rip", way, hits, on, at, far, tilt % pi)
	heat(Rules.ripHeat(sum))
end

local function cross()
	local sum, C = Paths.sum, Rules.CROSS
	due = clock + C.every
	side = -side
	Sawyer.cuts += 1
	local cam = Body.cf
	local from, way = cam.Position, cam.LookVector
	-- the one he's looking at, wherever he's looking at it; and then whoever's to either side
	local hits, seen = {}, {}
	local at = Herd.target(from, way, C.reach, 0.45, 0.04)
	local got = (through(from, if at then (at - from).Unit else way, C.reach))
	if got[1] then
		table.insert(hits, { got[1].id, got[1].where })
		seen[got[1].id] = true
	end
	for _, o in Herd.front(from, way, C.reach) do
		if #hits < C.most and not seen[o.id] then
			local to = Herd.chest(o.id)
			if to and not Body.cast(from, (to - from) * 0.9) then
				seen[o.id] = true
				table.insert(hits, { o.id, "chest" })
			end
		end
	end
	local tilt = 0.32 * side
	local hot = Sawyer.hot
	move = { kind = "cross", hand = "R", t = 0, tilt = tilt, way = way }
	fan((cam * CFrame.new(0, -0.55, 0.6)).Position, way, tilt, hot, side)
	sound("cross", nil, hot)
	for i, h in hits do
		local p = Herd.part(h[1], h[2]) or Herd.chest(h[1])
		if p then
			Herd.sawn(h[1], h[2], way * 11, 0.95 * C.carry ^ (i - 1), p)
		end
	end
	Haptics.play(if #hits > 0 then "hit" else "press", if #hits > 0 then 1 else 0.7)
	Body.jolt(0.35, -0.9 * side, 0.7 * side)
	Body.heard(Rules.loud(C.loud, hot))
	local on, where = nil, nil
	if #hits == 0 then
		local wall = Body.cast(from, way * C.reach)
		if wall then
			met(wall, way, tilt, 1, 2.2)
			on, where = wall.Instance, wall.Position
		end
	end
	Net.Act:FireServer("path", "cross", way, hits, on, where, tilt % pi)
	heat(Rules.crossHeat(sum))
end

-- A bar of steel ----------------------------------------------------------------------------------------------------------------

local function bar(who: Player): Bar
	local b = bars[who]
	if b then
		return b
	end
	local p = part("Bar", Vector3.new(0.1, 0.16, 0.16), HOT, 0)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 170, 92), 26, 0, Quality.level.shadows
	light.Parent = p
	local k = Quality.level.grit
	local sparks = Fx.emitter(p, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 46 * k, Size = Fx.seq(0, 0.12, 1, 0.02), Transparency = Fx.seq(0, 0, 0.8, 0.2, 1, 1), Lifetime = NumberRange.new(0.25, 0.7),
		Speed = NumberRange.new(2, 7), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -14, 0), LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(WHITE, HOT) })
	local n: Bar = { p = p, light = light, sparks = sparks, t = 0, path = nil, hiss = Ear.loop("FlareBurn", p.Position, { vol = 0.6, pitch = 0.7, fade = 0.2 }) }
	bars[who] = n
	return n
end
local function undo(who: Player)
	local b = bars[who]
	if b then
		bars[who] = nil
		b.sparks.Enabled = false
		b.light.Brightness = 0
		b.p.Transparency = 1
		b.hiss:stop(0.2)
		task.delay(0.8, function()
			b.p:Destroy()
		end)
	end
end
local function shape(b: Bar, cf: CFrame, k: number)
	-- it comes up through red and orange to white
	b.p.Size = Vector3.new(0.12 + 2.5 * k, 0.085, 0.085)
	b.p.CFrame = cf
	b.p.Color = if k < 0.6 then Color3.fromRGB(190, 52, 18):Lerp(HOT, k / 0.6) else HOT:Lerp(WHITE, (k - 0.6) / 0.4)
	b.light.Brightness = 0.3 + 1.3 * k
	b.hiss:set(0.3 + 0.5 * k, 0.6 + 0.5 * k, cf.Position)
end

local function put()
	-- never mind
	armed, let = false, false
	if Sawyer.drawing then
		Sawyer.drawing = nil
		Hands.letGo("bar")
		undo(Players.LocalPlayer)
		Net.Act:FireServer("path", "drop")
	end
end

local function throw()
	local cam, me = Body.cf, Players.LocalPlayer
	local from = cam.Position
	local way = Aim.shot(from, cam.LookVector, 0)
	local got, wall = through(from, way, Rules.BURN.far)
	if #got == 0 then
		-- (it's a thing you throw, and not a line: near enough to somebody's at them, and not between their legs and away)
		local at = Herd.lead(from, way, 0.09, true)
		if at and (at - from).Magnitude < Rules.BURN.far - 4 and not Body.cast(from, (at - from) * 0.97) then
			way = (at - from).Unit
			got, wall = through(from, way, Rules.BURN.far)
		end
	end
	local to = if got[1] then got[1].at elseif wall then wall.Position else from + way * Rules.BURN.far
	local b = bar(me)
	local d = (to - from).Magnitude
	local stop = if d > 1 then to - (to - from).Unit * 0.6 else to
	b.path = { from = (cam * CFrame.new(0, -0.3, -1.4)).Position, to = stop, secs = max(0.02, d / Rules.BURN.speed), t = 0 }
	Sawyer.drawing, armed, let = nil, false, false
	Hands.letGo("bar")
	move = { kind = "throw", hand = "R", t = 0, tilt = 0, way = way }
	Ear.play("WhooshHeavy", nil, { vol = 1, pitch = 0.9 })
	Haptics.play("shot", 0.6)
	Body.jolt(0.9, 0, 0.3)
	Net.Act:FireServer("path", "throw", way, to)
	heat(min(Rules.BURN.heat * Paths.sum.heat, 2))
	Paths.done()
	due = clock + 0.45
end

-- At the bar: a hand to each end of it, and it gets longer
local function atBar(): CFrame
	local k = clamp((Sawyer.drawing or 0) / Rules.BURN.wind, 0, 1)
	local shake = 0.006 + 0.012 * k
	return Body.cf * CFrame.new((random() - 0.5) * shake, -0.42 + 0.1 * k + (random() - 0.5) * shake, -1.75) * CFrame.Angles(0.1, 0, 0.1)
end
local function draw()
	if not able() or Sawyer.seized > 0 then
		return
	end
	Sawyer.drawing = 0
	let = false
	Ear.play("FlareStrike", nil, { vol = 0.8, pitch = 0.7 })
	Haptics.play("press", 1)
	Net.Act:FireServer("path", "draw")
	for s, n in { L = -1, R = 1 } :: { [string]: number } do
		Hands.reach(s, "bar", function()
			local k = clamp((Sawyer.drawing or 0) / Rules.BURN.wind, 0, 1)
			local cf = atBar()
			return Hands.grasp(s, (cf * CFrame.new(n * (0.16 + 0.72 * k), 0, 0)).Position, cf.RightVector, cf.LookVector, 0.06)
		end, "hook", 0.16, 12)
	end
end

-- What the hands do about it: from drawn back to all the way out, and home
local function pose(s: string): CFrame
	local m = move
	local cam = Body.cf
	local n = if s == "L" then -1 else 1
	if m and m.kind ~= "throw" and m.hand ~= s then
		m = nil
	end
	if not m and not (s == "R" and pressed and not armed) then
		-- up, and ready for the next one
		local at = cam * CFrame.new(n * 0.6, -0.66 + 0.012 * sin(clock * 2.1 + n), -1.3)
		local y = cam:VectorToWorldSpace(Vector3.new(-n * 0.22, 0.34, -0.9).Unit)
		local x = cam:VectorToWorldSpace(Vector3.new(0.94, n * 0.3, 0)).Unit
		x = (x - y * x:Dot(y)).Unit
		return CFrame.fromMatrix(at.Position - y * 0.3, x, y, x:Cross(y))
	elseif not m then
		-- held back, with the button down
		local k = if pressed then clamp((clock - pressed) / Rules.CROSS.hold, 0, 1) else 0
		local at = cam * CFrame.new(0.5 - 0.95 * k * (if side > 0 then 1 else -0.35), -0.42 + 0.12 * k, -1.15) * CFrame.Angles(0, 0.5 * k * side, 0)
		return CFrame.fromMatrix(at.Position - at.LookVector * 0.3, at.RightVector, at.LookVector, at.RightVector:Cross(at.LookVector)) * CFrame.Angles(0, -pi / 2 * n, 0)
	elseif m.kind == "rip" then
		local k = min(1, m.t / 0.06)
		local out = CFrame.new(Vector3.new(n * 0.62, -0.62, -0.95):Lerp(Vector3.new(n * 0.26, -0.3, -1.95), k))
		local at = cam * out
		local y = (cam.LookVector:Lerp(m.way, 0.8)).Unit
		local x = along(Vector3.zero, y, m.tilt).RightVector
		return CFrame.fromMatrix(at.Position - y * 0.3, x, y, x:Cross(y))
	elseif m.kind == "cross" then
		local k = min(1, m.t / 0.13)
		local a = (-1.15 + 2.3 * k) * m.tilt / math.abs(m.tilt)
		local base = along(cam.Position - UP * 0.35, cam.LookVector, m.tilt) * CFrame.Angles(0, -a, 0)
		local at = base * CFrame.new(0, 0, -1.55)
		local y = at.LookVector
		local x = at.RightVector
		return CFrame.fromMatrix(at.Position - y * 0.3, x, y, x:Cross(y))
	end
	-- and the throw: both of them, flat out in front
	local k = min(1, m.t / 0.09)
	local at = cam * CFrame.new(Vector3.new(n * 0.5, -0.4, -1.2):Lerp(Vector3.new(n * 0.34, -0.2, -2), k))
	return Hands.palm(s, at.Position, cam.LookVector, UP)
end

-- The air at the ends of his fingers: a blade going round that you can't quite see, and the light catching the teeth of it.
-- up: they're up, and ready to be used. Hanging at his sides there's nothing to it, unless it's hot
local function toothed(): Hand
	local disc = part("Spin", Vector3.new(0.01, 0.3, 0.3), BIRCH, 1) :: Part
	disc.Shape = Enum.PartType.Cylinder
	local teeth = {}
	for i = 1, 3 do
		teeth[i] = part("Spin", Vector3.new(0.05, 0.008, 0.008), WHITE, 1)
	end
	return { disc = disc, teeth = teeth }
end
local function spin(who: Player, L: CFrame, R: CFrame, hot: number, seized: boolean, up: boolean, dt: number)
	local d = discs[who]
	if not d then
		local l, r = toothed(), toothed()
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = HOT, 9, 0, false
		light.Parent = r.disc
		local smoke = Fx.emitter(r.disc, { Texture = Fx.DUST, Rate = 9 * Quality.level.grit, Size = Fx.seq(0, 0.15, 1, 1), Transparency = Fx.seq(0, 1, 0.15, 0.75, 1, 1), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(0.6, 1.6),
			SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, 2, 0), Color = ColorSequence.new(Color3.fromRGB(190, 184, 174)), LightInfluence = 1 })
		smoke.Enabled = false
		d = { L = l, R = r, light = light, smoke = smoke, up = 0 }
		discs[who] = d
	end
	local want = if seized then 0 elseif up then 1 else clamp(hot * 1.5 - 0.3, 0, 0.6)
	d.up += clamp(want - d.up, -dt * 5, dt * 8)
	local wide = 0.085 + 0.06 * hot + 0.005 * sin(clock * 47)
	local flick = 0.03 * sin(clock * 61) + 0.02 * sin(clock * 97)
	for s, cf in { L = L, R = R } :: { [string]: CFrame } do
		local h: Hand = (d :: any)[s]
		-- (flat with the hand, just off the ends of them: there's your blade)
		local at = cf * CFrame.new(0, 0.52, 0)
		h.disc.CFrame = at * CFrame.Angles(0, pi / 2, 0)
		h.disc.Size = Vector3.new(0.008, wide * 2, wide * 2)
		h.disc.Color = shade(hot)
		h.disc.Transparency = 1 - d.up * clamp(0.3 * hot + flick * hot * 2, 0, 1) -- (cold, there is no seeing it)
		for i, t in h.teeth do
			t.CFrame = at * CFrame.Angles(0, 0, (if s == "L" then -1 else 1) * clock * 31 + i * 2 * pi / 3) * CFrame.new(0, wide, 0)
			t.Color = WHITE:Lerp(HOT, clamp(hot, 0, 1))
			t.Transparency = 1 - d.up * (0.28 + 0.6 * hot)
		end
	end
	d.light.Brightness = if seized then 0 else max(0, hot - 0.35) * 1.6
	d.smoke.Enabled = seized or hot > 0.82
end
local function still(who: Player)
	local d = discs[who]
	if d then
		discs[who] = nil
		for _, h in { d.L, d.R } do
			h.disc:Destroy()
			for _, t in h.teeth do
				t:Destroy()
			end
		end
	end
end

-- Kerfs -------------------------------------------------------------------------------------------------------------------------

local function unscore(id: number)
	for _, k in kerfs[id] or {} do
		k.p:Destroy()
	end
	kerfs[id] = nil
end
local function score(id: number, n: number, where: string?, tilt: number?)
	if n <= 0 or not where then
		unscore(id)
		return
	end
	local list = kerfs[id] or {}
	kerfs[id] = list
	while #list >= n do
		(table.remove(list, 1) :: Kerf).p:Destroy()
	end
	while #list < n do
		-- (three in the same place would be one)
		table.insert(list, { where = where, tilt = (tilt or 0) + #list * 0.5, p = part("Kerf", Vector3.one, HOT, 0.1), t = -#list * 0.1 })
	end
end

local function hotLines(dt: number)
	for id, list in kerfs do
		local o = Herd.all[id]
		if not o or o.dead then
			unscore(id)
			continue
		end
		for i, k in list do
			k.t += dt
			local cf, size = Herd.ring(id, k.where)
			if cf and size and o.dist < 120 then
				-- (a line across whichever side of it you can see)
				local y = cf.YVector
				local to = Body.cf.Position - cf.Position
				to -= y * to:Dot(y)
				local z = if to.Magnitude > 0.05 then to.Unit else cf.ZVector
				local deep = (math.abs(z:Dot(cf.XVector)) * size.X + math.abs(z:Dot(cf.ZVector)) * size.Z) / 2
				local across = math.abs(z:Dot(cf.ZVector)) * size.X + math.abs(z:Dot(cf.XVector)) * size.Z
				k.p.Size = Vector3.new(across * 0.92, 0.055, 0.07)
				k.p.CFrame = CFrame.fromMatrix(cf.Position + z * (deep + 0.03) + y * ((i - (#list + 1) / 2) * 0.3), y:Cross(z), y, z) * CFrame.Angles(0, 0, sin(k.tilt) * 0.55)
				k.p.Color = WHITE:Lerp(HOT, clamp(k.t * 2, 0, 1))
				k.p.Transparency = 0.12 + 0.18 * (0.5 + 0.5 * sin(clock * 7 + i)) + clamp((k.t - Rules.KEEP + 3) / 3, 0, 1) * 0.5
			else
				k.p.Transparency = 1
			end
		end
	end
end

-- Told --------------------------------------------------------------------------------------------------------------------------

local function mate(who: Player): any
	for _, m in Others.all do
		if m.player == who then
			return m
		end
	end
	return nil
end
local function theirs(m: any, s: string): CFrame
	return m.w.rig.world[m.w.rig.index["Hand" .. s]]
end

local HEAR: { [string]: (...any) -> () } = {}
function HEAR.sawheat(hot: number, secs: number)
	-- (his own hands are a moment ahead of it. Only if they've got it wrong)
	if secs > 0.05 and Sawyer.seized <= 0 then
		Sawyer.seized = secs
	elseif secs <= 0 and Sawyer.seized > 0 and Sawyer.seized > Rules.SEIZED - 1.2 then
		Sawyer.seized = 0
	end
	if math.abs(hot - Sawyer.hot) > 0.12 then
		Sawyer.hot = hot
	end
end
function HEAR.kerf(id: number, n: number, where: string?, tilt: number?)
	score(id, n, where, tilt)
end
function HEAR.felled(id: number, way: Vector3, by: Player)
	unscore(id)
	local at = Herd.chest(id)
	if at then
		Ear.play("TreeBreak", at, { vol = 0.55, pitch = 1.35 })
		Fx.dust(at - UP * 1.5, UP, DUST, 1.1, 1.2)
		if by == Players.LocalPlayer then
			Haptics.play("knock", 0.9)
		end
	end
end
function HEAR.sawburst(at: Vector3, wide: number, by: Player)
	undo(by)
	Blaze.burst(at, wide)
end
function HEAR.saw(who: Player, what: string, a: any, b: any, c: any)
	if who == Players.LocalPlayer then
		if what == "no" then
			undo(who)
			if Sawyer.drawing then
				Sawyer.drawing = nil
				Hands.letGo("bar")
				Paths.done()
			end
		elseif what == "cross" then
			-- (a blow caught, and sent back with something on it)
			side = -side
			move = { kind = "cross", hand = "R", t = 0, tilt = 0.3 * side, way = a }
			fan((Body.cf * CFrame.new(0, -0.55, 0.6)).Position, a, 0.3 * side, Sawyer.hot, side)
			sound("cross", nil, Sawyer.hot)
			Haptics.play("hit", 1)
		end
		return
	end
	local m = mate(who)
	if not m then
		return
	end
	local from = theirs(m, "R").Position
	if what == "rip" then
		line(from, a, b, c, 0.3, b < 39)
		sound("rip", from, 0.3)
	elseif what == "cross" then
		fan(m.pos + UP * 4.4, a, c, 0.3, 1)
		sound("cross", from, 0.3)
	elseif what == "draw" then
		bar(who).t = 0
		Ear.play("FlareStrike", from, { vol = 0.8, pitch = 0.7 })
	elseif what == "drop" then
		undo(who)
	elseif what == "throw" then
		local x = bar(who)
		x.path = { from = from, to = b, secs = max(0.02, (b - from).Magnitude / Rules.BURN.speed), t = 0 }
		Ear.play("WhooshHeavy", from, { vol = 1, pitch = 0.9 })
	elseif what == "seized" then
		Ear.play("Grind", from, { vol = 0.8, pitch = 0.62 })
	end
end

-- Every frame -------------------------------------------------------------------------------------------------------------------

local function step(dt: number)
	clock += dt
	local me = Players.LocalPlayer
	local mine = Paths.on and Paths.known ~= nil and (Paths.known :: any).id == "sawyer"
	if mine then
		if Sawyer.seized > 0 then
			Sawyer.seized = max(0, Sawyer.seized - dt)
			if Sawyer.seized <= 0 then
				Ear.play("WhooshLight", nil, { vol = 0.6, pitch = 1.2 })
				Haptics.play("tap", 0.6)
			end
		end
		Sawyer.hot = Rules.cool(Sawyer.hot, clock - last, dt)
		local d = Sawyer.drawing
		if d then
			d += dt
			Sawyer.drawing = d
			Input.pace = min(Input.pace, Rules.BURN.slow)
			if not able() then
				put()
				Paths.done()
			elseif d >= Rules.BURN.wind and (let or d > 8) then
				throw()
			else
				shape(bar(me), atBar(), clamp(d / Rules.BURN.wind, 0, 1))
			end
		end
		local m = move
		if m then
			m.t += dt
			if m.t > (if m.kind == "cross" then 0.24 elseif m.kind == "throw" then 0.2 else 0.15) then
				move = nil
			end
		end
		-- (they stay up for a moment after, unless there's something else for them to do)
		local up = clock - last < 2.4 and Sawyer.seized <= 0 and not d and not Hud.menu and able()
		for _, s in { "L", "R" } do
			local want = (m ~= nil and move ~= nil and (m.hand == s or m.kind == "throw")) or (s == "R" and pressed ~= nil and not armed and clock - (pressed :: number) > 0.1 and Sawyer.seized <= 0)
			if want or (up and Hands.free[s] and not Hands.wanted(s, "saw")) then
				Hands.reach(s, "saw", function()
					return pose(s)
				end, "flat", if m then 0.045 elseif want then 0.12 else 0.2, 0.12)
			end
		end
		if Hands.name == "" and Body.alive and Hands.visible then
			spin(me, Hands.bone("HandL"), Hands.bone("HandR"), Sawyer.hot, Sawyer.seized > 0, up or m ~= nil or pressed ~= nil, dt)
		else
			still(me)
		end
	elseif discs[me] then
		still(me)
	end
	-- and anybody else who's one
	for who in discs do
		if who ~= me and not mate(who) then
			still(who)
		end
	end
	for _, m in Others.all do
		if m.model and m.model:GetAttribute("Path") == "sawyer" and not m.fell and (m.model:GetAttribute("Held") or "") == "" then
			spin(m.player, theirs(m, "L"), theirs(m, "R"), 0.2, false, true, dt)
		elseif m.player and discs[m.player] then
			still(m.player)
		end
	end
	for who, b in bars do
		b.t += dt
		local p = b.path
		if p then
			p.t += dt
			local k = clamp(p.t / p.secs, 0, 1)
			shape(b, CFrame.new(p.from:Lerp(p.to, k)) * CFrame.Angles(p.t * 26, clock, 0), 1)
			if p.t > p.secs + 0.6 then
				undo(who) -- (and nobody's said where it came down)
			elseif k >= 1 then
				b.p.Transparency = 1
			end
		elseif who ~= me then
			local m = mate(who)
			if m then
				local l, r = theirs(m, "L").Position, theirs(m, "R").Position
				local d = r - l
				shape(b, CFrame.fromMatrix((l + r) / 2, if d.Magnitude > 0.05 then d.Unit else Vector3.xAxis, UP), clamp(b.t / Rules.BURN.wind, 0, 1))
			else
				undo(who)
			end
		end
	end
	for _, s in strips do
		if s.live then
			s.t += dt
			-- (grow below nothing: it isn't there yet)
			local late = if s.grow < 0 then -s.grow else 0
			local t = s.t - late
			if t > s.life then
				s.live = false
				s.p.Transparency = 1
			elseif t >= 0 then
				local k = if s.grow > 0 then clamp(t / s.grow, 0.05, 1) else 1
				local z = s.size.Z * k
				local thin = 1 - 0.6 * t / s.life
				s.p.Size = Vector3.new(if s.size.X < s.size.Z then s.size.X * thin else s.size.X, s.size.Y * thin, z)
				s.p.CFrame = s.from * CFrame.new(0, 0, if s.grow > 0 then -z / 2 else 0)
				s.p.Transparency = s.clear + (1 - s.clear) * (t / s.life) ^ 1.3
			else
				s.p.Transparency = 1
			end
		end
	end
	for _, s in scars do
		if s.t < 20 then
			s.t += dt
			local k = clamp(s.t / 2.2, 0, 1)
			s.p.Color = HOT:Lerp(Color3.fromRGB(24, 20, 17), k)
			s.p.Material = if k < 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			s.p.Transparency = clamp((s.t - 16) / 4, 0, 1)
		end
	end
	hotLines(dt)
end

-- Hooked up ---------------------------------------------------------------------------------------------------------------------

Paths.does.sawyer = {
	press = function()
		if armed or Sawyer.drawing then
			if not Sawyer.drawing then
				draw()
			end
			pressed, let = clock, false
			return
		end
		if Sawyer.seized > 0 then
			Haptics.play("tap", 0.5)
			Ear.play("GunClick", nil, { vol = 0.5, pitch = 0.7 })
			return
		end
		pressed = clock
	end,
	release = function()
		if Sawyer.drawing then
			pressed, let = nil, true
			return
		end
		local since = pressed
		pressed = nil
		if not since or not able() or clock < due - 0.02 or Sawyer.seized > 0 then
			return
		end
		if clock - since >= Rules.CROSS.hold then
			cross()
		else
			rip()
		end
	end,
	pick = function(what: string): boolean
		if what ~= "burn" or Sawyer.seized > 0 or not able() then
			return false
		end
		armed, let, pressed = true, false, nil
		Hud.note("Hold, and let go to throw it", 1.8)
		return true
	end,
	cancel = function()
		pressed = nil
		put()
	end,
	word = function(): string
		if Sawyer.seized > 0 then
			return "SEIZED"
		elseif Sawyer.drawing then
			return if (Sawyer.drawing :: number) >= Rules.BURN.wind then "THROW" else "DRAWING"
		elseif armed then
			return "BURN"
		end
		return if pressed and clock - (pressed :: number) >= Rules.CROSS.hold then "CROSS" else "RIP"
	end,
	hot = function(): (number, number)
		return Sawyer.hot, Sawyer.seized
	end,
	turned = function(on: boolean)
		Sawyer.hot, Sawyer.seized, pressed, armed = 0, 0, nil, false
		if not on then
			still(Players.LocalPlayer)
		end
	end,
	told = function(what: string, ...: any)
		if what == "cold" then
			Sawyer.hot, Sawyer.seized = 0, 0
		elseif HEAR[what] then
			HEAR[what](...)
		end
	end,
	step = step,
}

function Sawyer.start()
	folder = Instance.new("Folder")
	folder.Name = "Sawyer"
	folder.Parent = workspace
end

return Sawyer
