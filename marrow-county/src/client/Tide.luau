--!strict
--!optimize 2
-- The sea, on your side of it. How high it stands comes from the clock, so it's the same for everyone and nothing has to be
-- sent; the water itself is moved here, a piece at a time, whichever's furthest out of true to look at. Then the waves:
-- each one a line of foam that comes in, goes over, runs up the beach and drags back down it, when you hear it do it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Land = require(Shared:WaitForChild("Land"))
local Sea = require(Shared:WaitForChild("Sea"))
local Ear = require(script.Parent.Ear)
local Quality = require(script.Parent.Quality)

-- how high it is, how far off the nearest edge of it and where that is, and how much of a noise it's making
local Tide = { level = 0, near = 1e3, edge = Vector3.zero, surf = 0, time = 0 }

type Piece = { x: number, z: number, nx: number, nz: number, mid: Vector3, at: number, own: { { number } }? }
type Post = { at: Vector3, out: Vector3, wall: boolean, high: { number }, lag: number, long: number, edge: number, line: number, for_: number, last: number, d: number, joined: boolean }
type Strip = { part: Part, decal: Decal, shown: number }
type Float = { model: Instance, home: CFrame, rest: number, draft: number, much: number, lie: CFrame, song: string, seed: number, was: number, next: number }

local EDGE = "rbxassetid://106345795777180"
local LAP = 0.24 -- how much of the picture fades at either end: each strip runs that far into the next
local STEP = 4 -- studs between one height and the next, out from the shore
local BACK = 16 -- and how far up the beach they start
local terrain = workspace.Terrain
local abs, min, max, clamp, sin = math.abs, math.min, math.max, math.clamp, math.sin

local pieces: { Piece } = {}
local posts: { Post } = {}
local crests: { [number]: Strip }, washes: { [number]: Strip } = {}, {}
local floats: { [Instance]: Float } = {}
local spray: ParticleEmitter, spot: Part
local clock, tick, look, sums = 0, 0, 0, 0
local looks = -1
local ready = false

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- The water ---------------------------------------------------------------------------------------------------------------

local function write(p: Piece, level: number)
	local all: { { { number } } } = {}
	if p.own then
		for i, column in p.own do
			local low, high = table.create(p.nz, 0), table.create(p.nz, 0)
			for k, own in column do
				local top = if own > 5e3 then own - 1e4 else max(own, level)
				low[k], high[k] = clamp((top + 4) / 4, 0, 1), clamp(top / 4, 0, 1)
			end
			all[i] = { low, high }
		end
	else
		-- the same all over: the same two rows will do for every one of them
		local rows = { table.create(p.nz, clamp((level + 4) / 4, 0, 1)), table.create(p.nz, clamp(level / 4, 0, 1)) }
		for i = 1, p.nx do
			all[i] = rows
		end
	end
	terrain:WriteVoxelChannels(Region3.new(Vector3.new(p.x, -4, p.z), Vector3.new(p.x + p.nx * 4, 4, p.z + p.nz * 4)), 4, { LiquidOccupancy = all } :: any)
	p.at = level
end

local function divide()
	local s = Land.SEA
	for x = s.x0, s.x1 - 1, 64 do
		for z = s.z0, s.z1 - 1, 64 do
			local nx, nz = min(16, (s.x1 - x) / 4), min(16, (s.z1 - z) / 4)
			local sea, other = false, false
			for i = 0, 4 do
				for k = 0, 4 do
					local w = Land.water(x + 0.5 + nx * i * 0.98, z + 0.5 + nz * k * 0.98, 0)
					if w == 0 then
						sea = true
					elseif w > -100 then
						other = true
					end
				end
			end
			if sea then
				local own: { { number } }? = nil
				if other then
					-- the creek comes out here, and has a level of its own
					local mine: { { number } } = {}
					for i = 1, nx do
						mine[i] = {}
						for k = 1, nz do
							local cx, cz = x + (i - 0.5) * 4, z + (k - 0.5) * 4
							local a = Land.water(cx, cz, -1e3)
							mine[i][k] = if Land.water(cx, cz, 50) == 50 then a else a + 1e4
						end
					end
					own = mine
				end
				table.insert(pieces, { x = x, z = z, nx = nx, nz = nz, mid = Vector3.new(x + nx * 2, 0, z + nz * 2), at = 0, own = own })
			end
		end
	end
end

-- The edge of it ----------------------------------------------------------------------------------------------------------

local function post(at: Vector3, out: Vector3, wall: boolean)
	local high: { number } = {}
	table.insert(posts, { at = at, out = out, wall = wall, high = high, lag = 1.5 * Hash.wander(#posts * 0.23, 9), long = 0, edge = 0, line = 0, for_ = 1e3, last = -1, d = 1e3, joined = false })
end

local function stake()
	-- along the shore, every so often
	local line = Land.shore
	local left = 0
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local d = b - a
		local long = d.Magnitude
		local out = Vector3.new(-d.Z, 0, d.X) / long
		local at = left
		while at < long do
			local p = a + d * (at / long)
			if p.Z < 610 then
				post(p, out, p.X > 412 and p.X < 632 and p.Z < 304)
			end
			at += 11
		end
		left = at - long
	end
	-- and round the point
	local n = 28
	for i = 0, n do
		local a = -i / n * 6.2832
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		post(Land.POINT * Vector3.new(1, 0, 1) + Vector3.new(out.X * 52, 0, out.Z * 43), out, false)
	end
	for i, p in posts do
		local q = posts[i + 1]
		if q then
			p.long = (q.at - p.at).Magnitude
			p.joined = p.long < 20
		end
	end
end

local function strip(list: { [number]: Strip }, i: number, long: number, wide: number): Strip
	local s = list[i]
	if not s then
		local part = Instance.new("Part")
		part.Name = "Foam"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 1
		part.Size = Vector3.new(long / (1 - LAP), wide, 0.05)
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Front
		decal.Texture = EDGE
		decal.Transparency = 1
		decal.Parent = part
		s = { part = part, decal = decal, shown = 0 }
		list[i] = s
	end
	return s
end

local function heightAt(p: Post, o: number): number
	local u = clamp((o + BACK) / STEP + 1, 1, #p.high - 0.001)
	local i = math.floor(u)
	return p.high[i] + (p.high[i + 1] - p.high[i]) * (u - i)
end

-- how far out from its post the water's edge is at this level
local function edge(p: Post, level: number): number
	local first = if p.wall then 5 else 1
	for k = first, #p.high do
		if p.high[k] < level then
			if k == first then
				return if p.wall then 0.5 else -BACK
			end
			local a, b = p.high[k - 1], p.high[k]
			return (k - 2 + (a - level) / max(a - b, 0.01)) * STEP - BACK
		end
	end
	return 1e3
end

local function lay(s: Strip, a: Post, b: Post, oa: number, ob: number, wide: number, alpha: number)
	if alpha < 0.03 then
		if s.shown > 0 then
			s.shown = 0
			s.part.Parent = nil
		end
		return
	end
	local level = Tide.level
	local function at(p: Post, o: number): Vector3
		local y = if o > p.edge then level else heightAt(p, o)
		return p.at + p.out * o + Vector3.new(0, max(y, level) + 0.09, 0)
	end
	local f0, f1, b0, b1 = at(a, oa), at(b, ob), at(a, oa + wide), at(b, ob + wide)
	local up = ((f0 + f1) - (b0 + b1)).Unit
	local along = (f1 + b1) - (f0 + b0)
	local normal = along:Cross(up).Unit
	if normal.Y < 0 then
		normal = -normal
	end
	-- (its front's what faces the sky, so that the lip of it is towards the land)
	s.part.CFrame = CFrame.fromMatrix((f0 + f1 + b0 + b1) / 4, up:Cross(-normal), up, -normal)
	if s.shown == 0 then
		s.part.Parent = terrain
	end
	if abs(alpha - s.shown) > 0.015 then
		s.decal.Transparency = 1 - 0.92 * alpha
		s.shown = alpha
	end
end

type Wave = { at: number, big: number }
local waves: { [number]: Wave } = {}
local function wave(n: number): Wave
	local w = waves[n]
	if not w then
		local at, big = Sea.wave(n)
		w = { at = at, big = big }
		waves[n] = w
		waves[n - 8] = nil
	end
	return w
end

-- where the line of it is, off the edge, and how white; first the one that's coming, then the one that's been
local function ride(p: Post, t: number, n: number): (number, number, number, number, number)
	while wave(n + 1).at + p.lag <= t do
		n += 1
	end
	while wave(n).at + p.lag > t do
		n -= 1
	end
	local come, gone = wave(n + 1), wave(n)
	local togo, ago = come.at + p.lag - t, t - gone.at - p.lag
	local o1 = 1.5 + togo * (4.2 + 2 * come.big)
	local a1 = clamp(1 - togo / (2.4 + 2.6 * come.big), 0, 1) ^ 0.8 * (0.35 + 0.65 * come.big)
	local run = if p.wall then 0 else 1.5 + 7.5 * gone.big
	local up, down = 1.2 + 0.6 * gone.big, 3.8
	local r = if ago < up then 1 - (1 - ago / up) ^ 2 else max(0, 1 - ((ago - up) / down) ^ 1.5)
	local o2 = (if p.wall then 0.2 else 1.5) - (run + 1.5) * r
	local a2 = (0.3 + 0.7 * gone.big) * (if ago < up then 1 else clamp(1 - (ago - up) / (down + 0.6), 0, 1) ^ 1.3)
	return o1, a1, o2, a2, n
end

local function break_(p: Post, i: number, big: number)
	local at = p.at + p.out * p.edge + Vector3.new(0, Tide.level, 0)
	if (p.wall or i > #posts - 29) and big > 0.5 and p.d < 110 and Tide.level > -1.2 then
		-- it's got nowhere to go but up
		spot.CFrame = CFrame.new(at + Vector3.new(0, 0.5, 0))
		spray:Emit(math.floor(5 + 15 * big * Quality.level.grit))
		Ear.play("WaveSlap", at, { vol = 0.3 + 0.7 * big })
	elseif i % 4 == 0 and p.d < 170 then
		Ear.play("Breaker", at, { vol = 0.25 + 0.75 * big, pitch = 1.12 - 0.22 * big })
		if not p.wall and big > 0.35 then
			Ear.play("ShingleDrag", at, { vol = 0.3 + 0.6 * big, delay = 1.6 + big })
		end
	end
end

local function surf(t: number)
	local pos = Ear.pos
	local n = Sea.last(t)
	local nearest, d2 = nil :: Post?, 1e9
	for _, p in posts do
		if #p.high >= 14 and p.edge < 900 then
			local q = p.at + p.out * p.edge - pos
			p.d = math.sqrt(q.X * q.X + q.Z * q.Z)
			if p.d < d2 then
				nearest, d2 = p, p.d
			end
		else
			p.d = 1e3
		end
	end
	Tide.near = d2
	if nearest then
		Tide.edge = nearest.at + nearest.out * nearest.edge + Vector3.new(0, Tide.level, 0)
	end
	local reach = 60 + 26 * Quality.index
	local o1s: { number }, a1s: { number }, o2s: { number }, a2s: { number } = {}, {}, {}, {}
	for i, p in posts do
		if p.d < reach + 16 then
			-- a wave doesn't follow every nick in the edge
			local a, b = posts[i - 1], posts[i + 1]
			p.line = if p.wall then p.edge else (p.edge * 2 + (if a and a.joined and a.d < 900 then a.edge else p.edge) + (if b and p.joined and b.d < 900 then b.edge else p.edge)) / 4
			local k: number
			o1s[i], a1s[i], o2s[i], a2s[i], k = ride(p, t, n)
			if k ~= p.last then
				if p.last == k - 1 then
					break_(p, i, wave(k).big)
				end
				p.last = k
			end
		else
			p.last = -1
		end
	end
	for i, p in posts do
		local q = posts[i + 1]
		if p.joined and q and o1s[i] and o1s[i + 1] and abs(p.line - q.line) < 26 then
			local far = 1 - smooth((max(p.d, q.d) - reach * 0.7) / (reach * 0.3))
			lay(strip(crests, i, p.long, 4.5), p, q, p.line + o1s[i], q.line + o1s[i + 1], 4.5, (a1s[i] + a1s[i + 1]) / 2 * far)
			lay(strip(washes, i, p.long, 8), p, q, p.line + o2s[i], q.line + o2s[i + 1], 8, (a2s[i] + a2s[i + 1]) / 2 * far)
		else
			for _, list in { crests, washes } do
				local s = list[i]
				if s and s.shown > 0 then
					s.shown = 0
					s.part.Parent = nil
				end
			end
		end
	end
end

-- What floats on it -------------------------------------------------------------------------------------------------------

local function ride_(f: Float, t: number)
	local y = max(Tide.level + f.draft, f.rest)
	-- properly afloat, or with its keel on the mud
	local k = smooth((Tide.level + f.draft - f.rest) / 0.7)
	local swell = 0.35 + 0.65 * Tide.surf
	local a = f.much * k * swell
	local pitch, roll = sin(t * 0.83 + f.seed) * a, sin(t * 1.17 + f.seed * 2.3) * a * 1.5
	local cf = CFrame.new(f.home.X, y + sin(t * 0.71 + f.seed * 1.7) * 0.16 * k * swell, f.home.Z) * f.home.Rotation
	if k < 1 then
		cf = cf:Lerp(CFrame.new(f.home.X, f.rest, f.home.Z) * f.home.Rotation * f.lie, 1 - k)
	end
	cf *= CFrame.Angles(pitch, 0, roll)
	if f.model:IsA("Model") then
		f.model:PivotTo(cf)
	elseif f.model:IsA("BasePart") then
		f.model.CFrame = cf
	end
	if f.song ~= "" and k > 0.5 then
		-- it goes over far enough to catch the clapper
		if t > f.next and f.was < f.much * 0.5 and roll >= f.much * 0.5 or t > f.next and f.was > -f.much * 0.5 and roll <= -f.much * 0.5 then
			f.next = t + 0.8 + 2.4 * Hash.at(math.floor(t), 5)
			Ear.play(f.song, cf.Position + Vector3.new(0, 4, 0), { vol = 0.5 + 0.5 * swell })
		end
	end
	f.was = roll
end

local function afloat(x: Instance)
	local rest, draft = x:GetAttribute("Rest"), x:GetAttribute("Draft")
	if type(rest) == "number" and type(draft) == "number" and x:IsA("PVInstance") then
		floats[x] = {
			model = x, home = x:GetPivot(), rest = rest, draft = draft, much = (x:GetAttribute("Much") or 0.05) :: number, lie = CFrame.Angles(0, 0, (x:GetAttribute("Lie") or 0) :: number),
			song = (x:GetAttribute("Song") or "") :: string, seed = x:GetPivot().X * 0.37, was = 0, next = 0,
		}
	end
end

-- Something's gone into it
function Tide.splash(at: Vector3, much: number)
	spot.CFrame = CFrame.new(at)
	spray:Emit(math.ceil((2 + 26 * much) * Quality.level.grit))
end

-- And all of it -----------------------------------------------------------------------------------------------------------

function Tide.start()
	divide()
	stake()
	spot = Instance.new("Part")
	spot.Name = "Spray"
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.Transparency = true, false, false, false, 1
	spot.Size = Vector3.new(7, 0.2, 1)
	spray = Instance.new("ParticleEmitter")
	spray.Enabled = false
	spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
	spray.Color = ColorSequence.new(Color3.fromRGB(206, 214, 214))
	spray.LightInfluence = 1
	spray.LightEmission = 0
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.4, 2), NumberSequenceKeypoint.new(1, 3.4) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.62), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(0.7, 1.5)
	spray.Speed = NumberRange.new(7, 19)
	spray.SpreadAngle = Vector2.new(16, 24)
	spray.Acceleration = Vector3.new(0, -22, 0)
	spray.Rotation = NumberRange.new(0, 360)
	spray.RotSpeed = NumberRange.new(-50, 50)
	spray.Parent = spot
	spot.Parent = terrain
	for _, x in CollectionService:GetTagged("Floats") do
		afloat(x)
	end
	CollectionService:GetInstanceAddedSignal("Floats"):Connect(afloat)
	CollectionService:GetInstanceRemovedSignal("Floats"):Connect(function(x: Instance)
		floats[x] = nil
	end)
end

function Tide.step(dt: number)
	clock += dt
	local now = workspace:GetServerTimeNow()
	local t = now - ((workspace:GetAttribute("Began") or now) :: number)
	Tide.time, Tide.level, Tide.surf = t, Sea.level(t), Sea.surf(t)
	local pos = Ear.pos
	-- the worst of it first; and the first time through, all of it
	local slack = if Quality.index <= 2 then 2 else 1
	for _ = 1, if ready then 1 else 14 do
		local worst, most = nil :: Piece?, 1
		for _, p in pieces do
			local off = abs(p.at - Tide.level)
			if off > 0.015 then
				local x, z = p.mid.X - pos.X, p.mid.Z - pos.Z
				local bad = off / (slack * (0.022 + 0.0007 * max(0, math.sqrt(x * x + z * z) - 60)))
				if bad > most then
					worst, most = p, bad
				end
			end
		end
		if worst then
			write(worst, Tide.level)
		else
			ready = true
			break
		end
	end

	-- there's no such thing as a flat calm out here, but there is up the creek
	look -= dt
	if look <= 0 then
		look = 0.25
		local k = if pos.X > 200 and pos.Z > 150 then 1 - smooth((Land.inland(pos.X, pos.Z) - 30) / 110) else 0
		if abs(k - looks) > 0.02 or (k == 0) ~= (looks == 0) then
			looks = k
			terrain.WaterWaveSize = 0.05 + 0.3 * k
			terrain.WaterWaveSpeed = 6 + 5 * k
			terrain.WaterTransparency = 0.55 - 0.3 * k
			terrain.WaterReflectance = 0.25 + 0.2 * k
			terrain.WaterColor = Color3.fromRGB(46, 52, 48):Lerp(Color3.fromRGB(58, 70, 72), k)
		end
	end

	-- the shape of the shore's worked out one post at a time, starting as soon as you could see any of it
	if pos.X < 190 or pos.Z < 60 then
		Tide.near = max(1e3, Tide.near)
		return
	end
	sums += 1
	local left = if Quality.index <= 2 then 1 else 3
	for _, p in posts do
		local far = if p.at.X > 330 and p.at.Z > 480 then 14 else 49
		if #p.high < far then
			for k = #p.high + 1, far do
				local o = (k - 1) * STEP - BACK
				p.high[k] = Land.height(p.at.X + p.out.X * o, p.at.Z + p.out.Z * o)
			end
			left -= 1
			if left <= 0 then
				break
			end
		elseif abs(p.for_ - Tide.level) > 0.025 then
			p.for_ = Tide.level
			p.edge = edge(p, Tide.level)
		end
	end
	tick += dt
	if tick > (if Quality.index <= 2 then 0.03 else 0) then
		tick = 0
		surf(t)
		for _, f in floats do
			if (f.home.Position - pos).Magnitude < 90 + 60 * Quality.index then
				ride_(f, t)
			end
		end
	end
end

-- How much water there is over a place
function Tide.over(p: Vector3): number
	return max(0, Land.water(p.X, p.Z, Tide.level) - p.Y)
end

return Tide
