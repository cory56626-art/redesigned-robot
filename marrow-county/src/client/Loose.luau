--!strict
-- What isn't fastened down. Run into a chair, shove it, hit it, shoot it, or have something come through it after you, and
-- over it goes; and then it's on the floor to be kicked. It really falls: it's the engine that does it, to a copy of our
-- own, on this screen only. Knocking one over can be heard, by whoever's listening.
-- Nothing you can search, use, or that has something standing on it: those stay put, where the server thinks they are
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Herd = require(script.Parent.Herd)
local Quality = require(script.Parent.Quality)
local Street = require(script.Parent.Street)

local UP = Vector3.yAxis
local min, max, random = math.min, math.max, math.random

-- how readily each of them goes: 1's a kitchen chair
local EASY: { [string]: number } = {
	chair = 1, chair2 = 1, chair3 = 0.9, stool = 1.1, barstool = 0.9, wheelchair = 0.6, bucket = 1.5, wetfloor = 1.6, oilcan = 1.6, jerrycan = 1, coil = 0.8, box = 1.2,
	trashbag = 0.8, suitcase = 1, fishbox = 0.8, cement = 0.3, lifebuoy = 1.2, creel = 0.8, toolbox = 0.7,
}
local MOVING = { 3, 6, 10, 14, 16 } -- how many can be on their way at once
local SETTLED, LONG = 0.5, 7 -- still for so long, and it's down; and it's down by then whatever

type Thing = {
	from: BasePart, -- the server's
	block: BasePart?, -- and the box that does the bumping for it
	mine: BasePart?, -- and ours, once it's been knocked
	easy: number, r: number, tall: number, at: Vector3, -- at: the middle of it
	hit: string, moving: boolean, t: number, still: number, last: number,
	stuck: boolean?, -- there's something on it (nil: nobody's looked)
}

local Loose = { new = true, all = {} :: { Thing } }
local near: { Thing } = {}
local clock, look, count = 0, 0, 0
local folder: Folder
local shoved = false

local function hide(q: Thing, away: boolean)
	q.from.Transparency = if away then 1 else 0
	q.from.CanQuery = not away
	if q.block then
		q.block.CanCollide = not away
		q.block.CanQuery = false
	end
end

-- Whether there's something standing on it: a lamp, as like as not
local function laden(q: Thing): boolean
	if q.stuck == nil then
		q.stuck = false
		local top, s = q.from.Position.Y + q.from.Size.Y / 2, q.from.Size
		for _, p in (q.from.Parent :: Instance):GetChildren() do
			if p ~= q.from and p ~= q.block and p:IsA("BasePart") and p.Transparency < 1 then
				local d = p.Position - q.from.Position
				if math.abs(d.X) < s.X * 0.6 and math.abs(d.Z) < s.Z * 0.6 and p.Position.Y - p.Size.Y / 2 > top - s.Y * 0.65 and p.Position.Y - p.Size.Y / 2 < top + 0.4 then
					q.stuck = true
					break
				end
			end
		end
	end
	return q.stuck :: boolean
end

-- Over it goes. push: how fast, and which way; where: the bit of it that was hit; mine: it was you
local function knock(q: Thing, push: Vector3, where: Vector3?, mine: boolean): boolean
	if not Loose.new or push.Magnitude < 0.5 or clock - q.last < 0.25 or laden(q) then
		return false
	end
	if not q.moving and count >= MOVING[Quality.index] then
		return false
	end
	local fresh = q.mine == nil
	local p: BasePart = q.mine or q.from:Clone()
	if fresh then
		for _, tag in p:GetTags() do
			p:RemoveTag(tag)
		end
		p.Name = "Knocked"
		p.CanQuery, p.CanTouch, p.CanCollide = false, false, true
		p.CollisionGroup = "Default"
		p.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.65, 0.12)
		p.Transparency = 0
		p.CFrame = q.from.CFrame + UP * 0.05
		Fx.clear(p)
		p.Parent = folder
		q.mine = p
		hide(q, true)
	end
	if not q.moving then
		q.moving = true
		count += 1
	end
	local v = push * q.easy
	local flat = Vector3.new(v.X, 0, v.Z)
	local speed = min(flat.Magnitude, 16)
	local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
	-- hit high and it tips; hit low and it's its feet that go
	local high = if where then math.clamp((where.Y - q.at.Y) / max(q.tall / 2, 0.3), -1, 1) else 0.45
	p.Anchored = false
	p.AssemblyLinearVelocity = way * speed * 0.62 + UP * (1.2 + speed * 0.16)
	p.AssemblyAngularVelocity = UP:Cross(way) * (speed * 0.42 * high) + UP * ((random() - 0.5) * speed * 0.5)
	q.t, q.still, q.last = 0, 0, clock
	local loud = min(1, speed / 9)
	Ear.play(q.hit, q.at, { vol = 0.35 + 0.5 * loud, pitch = 1.15 - 0.12 / q.easy })
	if mine then
		Body.noise("item", if fresh then 50 + 9 * loud else 42 + 8 * loud, 0.6, q.at)
	end
	return true
end

-- Anything that comes through: at, how it's moving, how wide it is, and how hard it has to be going
local function through(at: Vector3, v: Vector3, wide: number, least: number, mine: boolean)
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	if speed < 1.6 then
		return
	end
	for _, q in near do
		local d = q.at - at
		if d.Y > -1.5 and d.Y < 5 then
			local flat = Vector3.new(d.X, 0, d.Z)
			local gap = flat.Magnitude
			if gap < q.r + wide then
				local on = if gap > 0.1 then flat.Unit else v.Unit
				local into = v:Dot(on)
				if q.mine == nil then
					if into > least then
						knock(q, (on * 0.5 + v.Unit * 0.5) * into * 0.7, nil, mine)
					end
				elseif gap < q.r * 0.6 + 0.5 and into > 1.5 and clock - q.last > 0.6 then
					knock(q, (on * 0.7 + v.Unit * 0.3) * min(into, 9) * 0.55, q.at - UP, mine)
				end
			end
		end
	end
end

-- A blow, or a bullet, that landed there
local function struck(at: Vector3, normal: Vector3, power: number)
	for _, q in near do
		local d = at - q.at
		if Vector3.new(d.X, 0, d.Z).Magnitude < q.r + 0.25 and math.abs(d.Y) < q.tall / 2 + 0.3 then
			knock(q, normal * Vector3.new(-1, 0, -1) * (4 + 7 * power), at, false) -- (you've made the noise already)
			break
		end
	end
	Street.knock(at, power)
end

local function add(p: BasePart, blocks: { [string]: BasePart })
	local easy = EASY[p.Name]
	if not easy or p:HasTag("Use") or p:GetAttribute("Use") ~= nil or p.Transparency > 0.5 then
		return
	end
	local s = p.Size
	local b = blocks[string.format("%.1f %.1f", p.Position.X, p.Position.Z)]
	local surface = (Surfaces.all :: any)[p:GetAttribute("Surface") or "wood"] or Surfaces.all.wood
	table.insert(Loose.all, {
		from = p, block = if b and math.abs(b.Position.Y - p.Position.Y) < s.Y then b else nil, mine = nil, easy = easy, r = max(s.X, s.Z) / 2, tall = s.Y, at = p.Position,
		hit = surface.hit, moving = false, t = 0, still = 0, last = -9, stuck = nil,
	})
end

function Loose.start()
	folder = Instance.new("Folder")
	folder.Name = "Loose"
	folder.Parent = workspace
	local blocks: { [string]: BasePart } = {}
	local dress = workspace:WaitForChild("World"):WaitForChild("Dress"):GetChildren()
	for _, p in dress do
		if p:IsA("BasePart") and p.Name == "Block" then
			blocks[string.format("%.1f %.1f", p.Position.X, p.Position.Z)] = p
		end
	end
	for _, p in dress do
		if p:IsA("BasePart") then
			add(p, blocks)
		end
	end
	Fx.knock = struck
	-- (it's been taken apart; and there's another one there, days later)
	local world = (workspace :: any).World.Dress :: Folder
	world.ChildRemoved:Connect(function(x: Instance)
		for i, q in Loose.all do
			if q.from == x then
				if q.mine then
					q.mine:Destroy()
					hide(q, false)
				end
				if q.moving then
					count -= 1
				end
				table.remove(Loose.all, i)
				local k = table.find(near, q)
				if k then
					table.remove(near, k)
				end
				break
			end
		end
	end)
	world.ChildAdded:Connect(function(x: Instance)
		if x:IsA("BasePart") and EASY[x.Name] then
			task.defer(function()
				local here: { [string]: BasePart } = {}
				for _, b in world:GetChildren() do
					if b:IsA("BasePart") and b.Name == "Block" and (b.Position - x.Position).Magnitude < 4 then
						here[string.format("%.1f %.1f", b.Position.X, b.Position.Z)] = b
					end
				end
				add(x, here)
			end)
		end
	end)
	CollectionService:GetInstanceAddedSignal("Use"):Connect(function(x: Instance) -- (somebody's found a use for it)
		for i, q in Loose.all do
			if q.from == x then
				if q.mine then
					q.mine:Destroy()
					hide(q, false)
				end
				table.remove(Loose.all, i)
				break
			end
		end
	end)
end

-- One that's been knocked over, if that's what you're looking at: the server's, and ours
function Loose.aimed(eye: Vector3, look: Vector3, reach: number): (BasePart?, BasePart?)
	local best, from, mine = 0.34, nil :: BasePart?, nil :: BasePart?
	for _, q in near do
		local p = q.mine
		if p and not q.moving then
			local d = p.Position - eye
			local far = d.Magnitude
			if far < reach and far > 0.3 then
				local off = math.acos(math.clamp(d.Unit:Dot(look), -1, 1)) - math.atan(q.r * 0.6 / far)
				if off < best then
					best, from, mine = off, q.from, p
				end
			end
		end
	end
	return from, mine
end

-- Stood up again, all of them, and there they stay
function Loose.wear(new: boolean)
	Loose.new = new
	if not new then
		for _, q in Loose.all do
			if q.mine then
				q.mine:Destroy()
				q.mine, q.moving, q.at = nil, false, q.from.Position
				hide(q, false)
			end
		end
		count = 0
	end
end

function Loose.step(dt: number)
	clock += dt
	look -= dt
	if look <= 0 then
		look = 0.4
		table.clear(near)
		for _, q in Loose.all do
			if (q.at - Body.feet).Magnitude < 60 then
				table.insert(near, q)
			end
		end
	end
	if not Loose.new then
		return
	end
	if #near > 0 then
		if Body.alive and not Body.fallen and not Body.ladder and not Body.aloft then
			through(Body.feet, Body.vel, 1.5, 8.5, true) -- (at a walk you go round them)
			local on = Hands.shoving > 0.12
			if on and not shoved then
				local ahead = Vector3.new(Body.cf.LookVector.X, 0, Body.cf.LookVector.Z)
				ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Vector3.zAxis
				for _, q in near do
					local d = (q.at - Body.feet) * Vector3.new(1, 0, 1)
					if d.Magnitude < q.r + 3.4 and d:Dot(ahead) > d.Magnitude * 0.6 and math.abs(q.at.Y - Body.feet.Y - 1.5) < 3 then
						knock(q, ahead * 11, nil, true)
					end
				end
			end
			shoved = on
		end
		for _, o in Herd.all do
			if not o.dead and not o.down and o.dist < 60 then
				through(o.pos, o.vel, 1.1, 5, false)
			end
		end
	end
	if count > 0 then
		for _, q in Loose.all do
			local p = q.mine
			if q.moving and p then
				q.t += dt
				q.at = p.Position
				q.still = if p.AssemblyLinearVelocity.Magnitude < 0.35 and p.AssemblyAngularVelocity.Magnitude < 0.5 then q.still + dt else 0
				if q.at.Y < q.from.Position.Y - 40 then -- (through the floor, or off the end of the pier)
					p.Anchored, p.Transparency = true, 1
					q.moving, q.last, q.at = false, math.huge, q.from.Position
					count -= 1
				elseif q.still > SETTLED or q.t > LONG then
					p.Anchored = true
					q.moving = false
					count -= 1
				end
			end
		end
	end
end

return Loose
