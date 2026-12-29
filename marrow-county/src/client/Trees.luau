--!strict
--!optimize 2
-- The trees nearest you lean with the wind, each on its own time but all of them to the same gusts, which come through the
-- wood from the west. Whatever's standing among them and isn't one gets it wrong.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Trunks = require(Shared:WaitForChild("Trunks"))
local Body = require(script.Parent.Body)
local Settings = require(script.Parent.Settings)
local Quality = require(script.Parent.Quality)
local Sky = require(script.Parent.Sky)
local Diagnostics = require(script.Parent.Diagnostics)
local Undergrowth = require(script.Parent.Undergrowth)

type Tree = { part: BasePart, foot: CFrame, up: CFrame, seed: number, tall: number, much: number, wanted: boolean, d: number, flex: number }

local MANY = { 5, 8, 12, 18, 26 } -- how many, for each step of Quality
-- A separate limit keeps the grass at your feet from using up the
-- whole tree budget. Stiffer plants turn less than the long ferns.
local LOW = { 0, 5, 10, 18, 24 }
local FLEX: { [string]: number } = { tuft = 1, fern = 0.78, thicket = 0.38 }
local REACH = 95
local WAY = Vector3.new(0.894, 0, 0.447) -- the way the wind goes, wherever it's going
local OVER = Vector3.yAxis:Cross(WAY) -- and what a tree turns about, to lean that way
local Trees = { WAY = WAY, OVER = OVER, new = true }
local min, max, sin = math.min, math.max, math.sin

local all: { Tree } = {}
local scrub: { Tree } = {}
local moving: { Tree } = {}
local parts: { BasePart }, to: { CFrame } = {}, {}
local clock, sortIn = 0, 0

-- Everything that comes two ways: the way it's grown now, all needles and bark, and the plain one it was before. They're the
-- same height, and stood the same, so it's only ever the look of it that changes
local both: { MeshPart } = {}
local turn = 0
local asked = false

local function dress(p: MeshPart)
	local rs = ReplicatedStorage :: any
	local to = (if Trees.new then rs.Woods else rs.Kit.Props):FindFirstChild(p.Name) :: MeshPart
	local skin = p:FindFirstChildOfClass("SurfaceAppearance")
	if Trees.new == (skin ~= nil) then
		return
	end
	p:ApplyMesh(to)
	p.TextureID = to.TextureID
	if skin then
		skin:Destroy()
	else
		(to :: any).Skin:Clone().Parent = p
	end
end

-- by: somebody's said so, and it isn't to be changed back behind their back
function Trees.wear(new: boolean, by: boolean?)
	asked = asked or by == true
	Trees.new = new
	turn = #both
end

function Trees.start()
	Undergrowth.start()
	local woods = ReplicatedStorage:WaitForChild("Woods")
	for _, p in workspace:WaitForChild("World"):GetDescendants() do
		if p:IsA("MeshPart") and woods:FindFirstChild(p.Name) and p:FindFirstChild("Skin") then
			table.insert(both, p)
		end
	end
	-- whatever can't keep up has the plain ones, and keeps them
	Quality.changed.Event:Connect(function(i: number)
		if i == 1 and Trees.new and not asked then
			Diagnostics.note("trees", "the plain ones")
			Trees.wear(false)
		end
	end)
	local kit = (ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props") :: any)
	for _, p in workspace:WaitForChild("World"):WaitForChild("Plants"):GetChildren() do
		local flex = FLEX[p.Name] or 0
		if p:IsA("BasePart") and (flex > 0 or Trunks[p.Name]) then
			-- it leans from the foot of its trunk, which isn't under the middle of it
			local wood = Trunks[p.Name]
			local k = p.Size.Y / kit[p.Name].Size.Y
			local half = CFrame.new(if wood then -wood.x * k else 0, p.Size.Y / 2, if wood then -wood.z * k else 0)
			table.insert(if flex > 0 then scrub else all, { part = p, flex = flex, foot = p.CFrame * half:Inverse(), up = half, seed = p.Position.X * 0.31 + p.Position.Z * 0.17, tall = p.Size.Y, much = 0, wanted = false, d = 1e9 })
		end
	end
end

-- What there is of a gust there just now, 0 to 1 and a bit. One gets to a tree before it gets to the next
function Trees.gust(at: Vector3): (number, number)
	local t = clock - (at.X * WAY.X + at.Z * WAY.Z) / 34
	return 0.5 + 0.5 * Hash.wander(t * 0.16, 3) + 0.2 * Hash.wander(t * 0.43, 8), t
end

-- How far something this tall and rooted there is leaning just now, in radians, the way the wind's going
function Trees.lean(at: Vector3, tall: number, seed: number): number
	local gust, t = Trees.gust(at)
	local blow = Sky.wind.Magnitude
	local own = 1.5 * (50 / max(tall, 20)) ^ 0.5 * (0.92 + 0.16 * (seed % 1)) -- how fast it goes to and fro by itself
	return (0.0035 + 0.017 * blow) * max(gust, 0.1) + (0.0032 + 0.0085 * blow) * (0.35 + 0.65 * gust) * sin(t * own + seed * 2.1)
end

-- Both a stander and a cut pine pivot at the foot, accelerating under
-- gravity. The enemy keeps its own landing, rebound and attack events.
function Trees.tip(a:number, v:number, dt:number):(number,number)
	v+=9.2*sin(max(a,.06))*dt
	return a+v*dt,v
end

local Ear=require(script.Parent.Ear)
local Fx=require(script.Parent.Fx)
local up=Vector3.yAxis
local falling: { {part:BasePart,base:CFrame,root:Vector3,way:Vector3,a:number,v:number,limit:number,landed:number,wait:number} }={}

function Trees.fell(crown:BasePart?, root:Vector3, way:Vector3, length:number)
	Ear.play("FloorCreak",root+up*3,{vol=1.2,pitch=.72})
	Ear.play("TreeBreak",root+up*3,{vol=1.15,delay=.5})
	if not crown or (Body.feet-root).Magnitude>260 then
		Ear.play("TreeFall",root+way*7,{vol=1.15,delay=1.65})
		return
	end
	local copy=crown:Clone()
	copy.Transparency,copy.LocalTransparencyModifier=0,0
	copy.Anchored,copy.CanCollide,copy.CanTouch,copy.CanQuery=true,false,false,false
	copy.Parent=workspace:FindFirstChild("Fx") or workspace
	local hit=Body.cast(root+way*length+up*6,-up*15)
	local rise=if hit then hit.Position.Y-root.Y else 0
	table.insert(falling,{part=copy,base=copy.CFrame,root=root,way=way,a=.02,v=.22,
		limit=math.pi/2-math.atan2(rise+.7,length),landed=0,wait=.5})
end

local function falls(dt:number)
	for i=#falling,1,-1 do
		local t=falling[i]
		if t.wait>0 then
			t.wait-=dt
			local tremble=.006*sin(t.wait*63)
			t.part.CFrame=CFrame.new(t.root)*CFrame.fromAxisAngle(up:Cross(t.way),tremble)*CFrame.new(-t.root)*t.base
			continue
		end
		if t.landed>0 then
			t.landed+=dt
			t.part.LocalTransparencyModifier=math.clamp((t.landed-.5)/2,0,1)
			if t.landed>=2.5 then t.part:Destroy() table.remove(falling,i) end
			continue
		end
		t.a,t.v=Trees.tip(t.a,t.v,dt)
		if t.a>=t.limit then
			t.a,t.landed=t.limit,.001
			local d=Body.feet-t.root
			local near=1-(d-t.way*math.clamp(d:Dot(t.way),0,22)).Magnitude/40
			if near>0 and Settings.motion>0 then Body.jolt(.32*near,0,.25*near) end
			Ear.play("TreeFall",t.root+t.way*7,{vol=1.2})
			Ear.play("Stump",t.root,{vol=.5,delay=.13})
			for j=1,5 do
				local at=t.root+t.way*(j*2.6)
				Fx.dust(at,up,Color3.fromRGB(74,66,55),1.2,.8)
				Fx.bits(at+up*.6,up,4,9,1,Vector3.new(.24,.04,.16),Color3.fromRGB(146,108,69),Enum.Material.Wood)
			end
		end
		t.part.CFrame=CFrame.new(t.root)*CFrame.fromAxisAngle(up:Cross(t.way),t.a)*CFrame.new(-t.root)*t.base
	end
end

local function selectNear(plants: { Tree }, reach: number, budget: number, eye: Vector3, look: Vector3)
	local near: { Tree } = {}
	for _, t in plants do
		t.wanted = false
		if budget == 0 then continue end
		local d = (t.foot.Position - eye) * Vector3.new(1, 0, 1)
		local m = d.Magnitude
		if m < reach and t.part.Parent and t.part.Transparency < 1 and (m < 14 or d:Dot(look) > m * 0.25) then
			t.d = m
			table.insert(near, t)
		end
	end
	table.sort(near, function(a: Tree, b: Tree)
		return a.d < b.d
	end)
	for i = 1, min(#near, budget) do
		local t = near[i]
		t.wanted = true
		if t.much == 0 then
			t.much = 0.001
			table.insert(moving, t)
		end
	end
end

-- Gusts skim the verge ahead of the heavier branches. The tips bend
-- quickly, then settle under the weight of the water on them.
local function ripple(t: Tree): number
	local gust, phase = Trees.gust(t.foot.Position)
	local air = Sky.wind.Magnitude
	local flutter = sin(phase * 3.6 + t.seed) + 0.36 * sin(phase * 6.1 - t.seed)
	return t.flex * (0.48 + 0.52 * Settings.motion) * (1 - 0.25 * Sky.rain)
		* (0.018 + 0.083 * air) * (0.26 + 0.74 * gust) * (1 + flutter * 0.65)
end

function Trees.step(dt: number)
	falls(dt)
	for _ = 1, min(turn, 40) do
		if both[turn].Parent then
			dress(both[turn])
		end
		turn -= 1
	end
	Undergrowth.step(dt, Trees.new)
	clock += dt
	sortIn -= dt
	if sortIn <= 0 then
		sortIn = 0.6
		local eye, look = Body.cf.Position, Body.cf.LookVector
		selectNear(all, REACH, MANY[Quality.index], eye, look)
		selectNear(scrub, 34, LOW[Quality.index], eye, look)
	end
	if #moving == 0 then
		return
	end
	table.clear(parts)
	table.clear(to)
	for i = #moving, 1, -1 do
		local t = moving[i]
		-- (they start and leave off gently, or you'd see it happen)
		t.much = if t.wanted then min(1, t.much + dt * 0.7) else max(0, t.much - dt * 0.7)
		if not t.part.Parent then
			table.remove(moving, i)
			t.much = 0
			continue
		end
		if t.flex > 0 then t.part.CastShadow = Quality.index >= 4 and t.much > 0 end
		local a = (if t.flex > 0 then ripple(t) else Trees.lean(t.foot.Position, t.tall, t.seed)) * t.much
		local across = 0.3 * a * sin(clock * 0.9 + t.seed)
		table.insert(parts, t.part)
		table.insert(to, CFrame.new(t.foot.Position) * CFrame.fromAxisAngle(OVER, a) * CFrame.fromAxisAngle(WAY, across) * t.foot.Rotation * t.up)
		if t.much == 0 then
			table.remove(moving, i)
		end
	end
	workspace:BulkMoveTo(parts, to, Enum.BulkMoveMode.FireCFrameChanged)
end

return Trees
