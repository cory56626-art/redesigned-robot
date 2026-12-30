--!strict
--!optimize 2
-- What you see and hear of the gulls. Whether one's on its post is the server's business, so that it's the same bird for
-- everybody; where it goes when it isn't is only for looking at.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Ear = require(script.Parent.Ear)
local Quality = require(script.Parent.Quality)
local Sky = require(script.Parent.Sky)

type Gull = {
	post: BasePart?, home: Vector3, seed: number,
	wing: BasePart?, span: Vector3, pos: Vector3, vel: Vector3, bank: number, beat: number, work: number,
	up: number, coming: boolean, cry: number, mid: Vector3, wide: number, high: number, way: number, small: number, shape: number,
}

local Gulls = { up = nil :: ((Vector3) -> ())? } -- up: called with what put one up, when it's near enough to matter

local all: { Gull } = {}
local by: { [Instance]: Gull } = {}
local clock, frame = 0, 0
local FLAT = Vector3.new(1, 0, 1)
local wings: MeshPart? = nil

local function made(post: BasePart?, home: Vector3, seed: number): Gull
	local h = Hash.at(seed, 71)
	local out = Vector3.new(math.clamp(home.X, 360, 600), 0, math.max(home.Z, 318) + 34 + 40 * Hash.at(seed, 72))
	return {
		post = post, home = home, seed = seed, wing = nil, span = Vector3.one, pos = home, vel = Vector3.zero, bank = 0, beat = 0, work = 0, up = 0, coming = false,
		cry = 4 + h * 20, mid = out, wide = 26 + 30 * Hash.at(seed, 73), high = math.max(home.Y, 8) + 17 + 22 * h, way = if Hash.at(seed, 74) < 0.5 then -1 else 1, small = 0.86 + 0.2 * Hash.at(seed, 75), shape = 9,
	}
end

local function aloft(g: Gull)
	local kit = wings
	if not g.wing and kit then
		local w = kit:Clone() :: BasePart
		w.Name = "Wings"
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
		g.span = kit.Size * g.small
		w.Size = g.span
		g.shape = 9
		w.CFrame = CFrame.new(g.pos)
		w.Parent = workspace.Terrain
		g.wing = w
	end
end

local function hide(g: Gull, away: boolean)
	local p = g.post
	if p then
		p.LocalTransparencyModifier = if away then 1 else 0
	end
end

local function flown(g: Gull)
	local from = (g.post and g.post:GetAttribute("From")) :: Vector3?
	local away = if from then (g.home - from) * FLAT else Vector3.new(0, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	hide(g, true)
	g.pos = g.home + Vector3.new(0, 1, 0)
	g.vel = away * 7 + Vector3.new(0, 7, 0)
	g.up, g.coming, g.work, g.cry = clock, false, 1, clock + 5 + math.random() * 14
	aloft(g)
	if from then
		Ear.play("Wings", g.home, { vol = 1 })
		Ear.play("Gull", g.home, { vol = 1, delay = 0.12 + math.random() * 0.2 })
		if Gulls.up and (g.home - Ear.pos).Magnitude < 110 then
			(Gulls.up :: any)(from)
		end
	end
end

function Gulls.start()
	local kit = (ReplicatedStorage :: any).Kit.Props
	wings = kit:FindFirstChild("gullup")
	local function add(x: Instance)
		if not x:IsA("BasePart") then
			return
		end
		local g = made(x, x.Position - Vector3.new(0, x.Size.Y / 2, 0), (x:GetAttribute("Seed") or 1) :: number)
		by[x] = g
		table.insert(all, g)
		if x:GetAttribute("There") == false then
			hide(g, true)
			g.pos, g.vel, g.up = g.mid + Vector3.new(g.wide, g.high, 0), Vector3.new(0, 0, 9), clock - 60
			aloft(g)
		end
		x:GetAttributeChangedSignal("There"):Connect(function()
			if x:GetAttribute("There") then
				g.coming = true
			else
				flown(g)
			end
		end)
	end
	for _, x in CollectionService:GetTagged("Gull") do
		add(x)
	end
	CollectionService:GetInstanceAddedSignal("Gull"):Connect(add)
	-- and a few with nothing to come down for
	for i = 1, 3 do
		local g = made(nil, Vector3.new(400 + i * 66, 10, 300), 300 + i)
		g.high += 12
		g.pos = g.mid + Vector3.new(g.wide, g.high, 0)
		g.up = clock - 60
		table.insert(all, g)
	end
end

function Gulls.step(dt: number)
	clock += dt
	local pos = Ear.pos
	if pos.X < 260 or pos.Z < 90 then
		return
	end
	local day = Sky.dark < 0.55
	local flying = 0
	frame += 1
	for i, g in all do
		local w = g.wing
		if not g.post then
			-- they go out to sea at dusk
			if day and not w and Quality.index > 1 then
				aloft(g)
			elseif not day and w then
				w:Destroy()
				g.wing = nil
			end
		end
		w = g.wing
		if not w then
			continue
		end
		flying += 1
		local t = clock - g.up
		local want: Vector3
		if g.coming then
			-- down on to its post, into the wind, slower and slower
			local to = g.home + Vector3.new(0, 0.7, 0) - g.pos
			local far = to.Magnitude
			if far < 1.1 then
				g.coming = false
				w:Destroy()
				g.wing = nil
				hide(g, false)
				Ear.play("Wings", g.home, { vol = 0.3, pitch = 1.1 })
				continue
			end
			want = to.Unit * math.clamp(far * 0.8, 2.4, 13)
			if far > 14 then
				want += Vector3.new(0, 1.6, 0)
			end
		else
			-- round and round, out over the water
			local arm = (g.pos - g.mid) * FLAT
			local r = math.max(arm.Magnitude, 0.1)
			local round = Vector3.new(-arm.Z, 0, arm.X) / r * g.way
			local lift = g.high + 3 * math.sin(clock * 0.23 + g.seed) - g.pos.Y
			want = (round + arm / r * math.clamp((g.wide - r) / 14, -1, 1)).Unit * (if t < 3 then 13 else 10.5) + Vector3.new(0, math.clamp(lift * 0.5, -2, if t < 4 then 7 else 2.6), 0)
		end
		g.vel = g.vel:Lerp(want, math.min(1, dt * (if g.coming then 1.8 else 1.1)))
		local side = g.vel:Cross(Vector3.yAxis)
		g.pos += g.vel * dt
		-- it works its wings when it's climbing or stopping, and the rest of the time it leans on the wind
		local work = if t < 3.4 then 1 elseif g.coming and (g.home - g.pos).Magnitude < 9 then 0.9 else math.clamp(g.vel.Y * 0.3 + 0.9 * (Hash.wander(clock * 0.3, g.seed) - 0.35), 0, 0.7)
		g.work += (work - g.work) * math.min(1, dt * 4)
		g.beat += dt * (13 + 11 * g.work)
		local lean = math.clamp((want - g.vel):Dot(if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis) * 0.16, -0.7, 0.7)
		g.bank += (lean - g.bank) * math.min(1, dt * 3)
		local d = (g.pos - pos).Magnitude
		-- (it's a speck by a hundred and twenty: it can go every other frame, and it needn't flap so finely)
		if d < 120 or (d < 330 and (frame + i) % 2 == 0) then
			local beat = math.sin(g.beat) * g.work
			-- (wings that go up and down, in a thing with no joints: narrower and deeper, and the body the other way)
			local shape = if d < 120 then beat else math.round(beat * 3) / 3
			if math.abs(shape - g.shape) > 0.02 then
				g.shape = shape
				w.Size = Vector3.new(g.span.X * (1 - 0.3 * math.abs(shape)), g.span.Y * (1 + 1.5 * math.max(0, shape)), g.span.Z)
			end
			w.CFrame = CFrame.lookAt(g.pos, g.pos + g.vel) * CFrame.new(0, 0.22 * beat, 0) * CFrame.Angles(0, 0, g.bank)
		end
		if clock > g.cry then
			g.cry = clock + 9 + math.random() * 30
			if day and d < 260 and not g.coming then
				Ear.play("Gull", w, { vol = 0.55 })
			end
		end
	end
	Gulls.count = flying
end
Gulls.count = 0

return Gulls
