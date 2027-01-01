--!strict
-- Fallen deadwood sticks beneath the pines and tough damp plant fibre beside undergrowth. Gathered quietly, and back again
-- after a few minutes once nobody is standing over the spot. Also completes hand-crafting out in the woods (Craft.HAND).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Craft = require(ReplicatedStorage.Shared.Craft)
local Grades = require(ReplicatedStorage.Shared.Grades)
local Skills = require(ReplicatedStorage.Shared.Skills)
local Items = require(ReplicatedStorage.Shared.Items)
local Land = require(ReplicatedStorage.Shared.Land)
local Net = require(ReplicatedStorage.Shared.Net)
local Bench = require(script.Parent.Bench)
local Build = require(script.Parent.Build)
local Brain = require(script.Parent.Brain)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Outfit = require(game:GetService("ReplicatedStorage").Shared.Outfit)
local Workshop = require(script.Parent.Workshop)
local Wardrobe = require(script.Parent.Wardrobe)
local Recorder = require(script.Parent.FlightRecorder)

local Campfires = require(script.Parent.Campfires)
local Mine = require(script.Parent.Mine)
local Logging = require(script.Parent.Logging)
local Director = require(script.Parent.Director)
local Forage = {}
local nodes: { { part: BasePart, readyAt: number } } = {}
local lastCraft: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local clock, scanIn = 0, 5
local RESPAWN = 240
local MAX_STICKS, MAX_FIBRE = 80, 80
local seams: { [BasePart]: { left: number, ready: number } } = {}
local lastSwing: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function farEnough(pos: Vector3, list: { Vector3 }, least: number): boolean
	for _, p in list do
		local dx, dz = p.X - pos.X, p.Z - pos.Z
		if dx * dx + dz * dz < least * least then
			return false
		end
	end
	return true
end

-- A stick is thinner than the difference between the height map and
-- Roblox's voxel surface. Set loose finds directly on the rendered slope.
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = {workspace.Terrain}
-- A low mat of overlapping cushions, with the dark wet side underneath.
local function moss(cf: CFrame, folder: Instance): BasePart
	local root = Instance.new("Part")
	root.Name, root.Shape, root.Material = "moss",Enum.PartType.Ball,Enum.Material.Grass
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true,false,false,false
	root.Size = Vector3.new(1.72,.34,1.19)
	root.Color = Color3.fromRGB(57,64,33)
	root.CFrame = cf * CFrame.new(0,.1,0)
	local tufts = {}
	for i=1,7 do
		local a = i*2.4
		local tuft = root:Clone()
		tuft.Name = "Cushion"
		tuft.Size = Vector3.new(.74,.22+.08*(i%3),.53)
		tuft.Color = Color3.fromRGB(75+9*(i%4),86+8*(i%4),38+i)
		tuft.CFrame = root.CFrame*CFrame.new(.61*math.cos(a),.12,.4*math.sin(a))*CFrame.Angles(0,a,0)
		table.insert(tufts,tuft)
	end
	for _, tuft in tufts do tuft.Parent = root end
	root.Parent = folder
	return root
end

local function visible(p: BasePart, value: number)
	p.Transparency = value
	if p.Name == "moss" then
		for _, child in p:GetChildren() do
			if child:IsA("BasePart") then child.Transparency = value end
		end
	end
end

local function place(kind: string, count: number, pos: Vector3, yaw: number, folder: Instance): boolean
	local from = Vector3.new(pos.X,Land.height(pos.X,pos.Z)+12,pos.Z)
	local hit = workspace:Raycast(from,Vector3.new(0,-24,0),ground)
	if not hit or hit.Material==Enum.Material.Water or hit.Normal.Y < .83 or hit.Position.Y < Land.WATER+.5 then return false end
	local up = hit.Normal
	local right = up:Cross(Vector3.zAxis).Unit
	local on = CFrame.fromMatrix(hit.Position,right,up,right:Cross(up))
	local cf = on * CFrame.Angles(0,yaw,0)
	local p = if kind == "moss" then moss(cf,folder) else Build.prop(kind,cf,1,folder)
	p.CanQuery = true
	p.CanCollide = false
	p.CastShadow = false
	p:SetAttribute("Use", "gather")
	p:SetAttribute("Item", kind)
	p:SetAttribute("Count", count)
	CollectionService:AddTag(p, "Use")
	table.insert(nodes, { part = p, readyAt = 0 })
	return true
end

function Forage.start(start: CFrame)
	local world = workspace:FindFirstChild("World")
	local plants = world and world:FindFirstChild("Plants")
	local items = world and world:FindFirstChild("Items")
	if not plants or not items then
		return
	end
	Logging.start()
	local rng = Random.new(4109)
	local stickAt, fibreAt: { Vector3 } = {}, {}
	local stickN, fibreN = 0, 0
	local stones: { Vector3 } = {}
	local patches: { Vector3 } = {}
	for _, trunk in Build.folders.Trunks:GetChildren() do
		if trunk:IsA("BasePart") and trunk.Name == "Log" then
			for _,side in {-1,1} do
				place("moss",3,trunk.CFrame*Vector3.new(6*side,0,1.85*side),side,items)
			end
		end
	end
	-- Damp stones on the road slide are in Dress, outside the plant scatter.
	for _,rock in Build.folders.Dress:GetChildren() do
		if rock:IsA("BasePart") and rock:GetAttribute("Resource") == "stone" then
			local at = rock.Position + rock.CFrame.LookVector * (rock.Size.Z*.5+1)
			place("moss",3,at,rock.Position.Z,items)
		end
	end
	-- On the verge opposite the crate, within sight of the starting road.
	local verge = start * Vector3.new(-8,0,-9)
	if place("stick",2,verge,.74,items) then
		table.insert(stickAt,verge)
		stickN += 1
	end
	-- The world is built one district at a time. Shuffle first so early
	-- districts do not exhaust every spawn before the far woods are visited.
	local candidates = plants:GetChildren()
	for i = #candidates, 2, -1 do
		local j = rng:NextInteger(1,i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	for _, c in candidates do
		if not c:IsA("BasePart") then
			continue
		end
		local name = c.Name
		local isTree = string.sub(name, 1, 4) == "pine" or string.sub(name, 1, 4) == "snag" or string.sub(name, 1, 6) == "spruce"
		local isPlant = name == "fern" or name == "tuft" or name == "thicket"
		if (name == "rock1" or name == "rock2") and #patches < 60 then
			local at = c.Position + c.CFrame.RightVector * (c.Size.X*.5 + .65)
			if farEnough(at,patches,22) and place("moss",3,at,c.Position.X,items) then
				table.insert(patches,at)
			end
		end
		-- Loose cobbles below outcrops, plus occasional finds among roots.
		if #stones < 76 and (name == "rock1" or (isTree and rng:NextNumber() < .14)) then
			local a = rng:NextNumber(0, math.pi*2)
			local r = if isTree then 4 else math.max(c.Size.X,c.Size.Z)*.5 + 1.5
			local at = c.Position + Vector3.new(math.cos(a)*r, 0, math.sin(a)*r)
			if farEnough(at,stones,28) and place("stone",2,at,a,items) then
				table.insert(stones, at)
			end
		end
		if isTree and stickN < MAX_STICKS then
			local ang = rng:NextNumber(0, math.pi * 2)
			local dist = rng:NextNumber(4.2, 6.2)
			local pos = Vector3.new(c.Position.X + math.cos(ang) * dist, 0, c.Position.Z + math.sin(ang) * dist)
			if farEnough(pos, stickAt, 30) and place("stick",2,pos,rng:NextNumber(0,math.pi*2),items) then
				table.insert(stickAt, pos)
				stickN += 1
			end
		elseif isPlant and fibreN < MAX_FIBRE then
			local ang = rng:NextNumber(0, math.pi * 2)
			local dist = rng:NextNumber(2.0, 3.8)
			local pos = Vector3.new(c.Position.X + math.cos(ang) * dist, 0, c.Position.Z + math.sin(ang) * dist)
			if farEnough(pos, fibreAt, 28) and place("fibre",3,pos,rng:NextNumber(0,math.pi*2),items) then
				table.insert(fibreAt, pos)
				fibreN += 1
			end
		end
		-- The fern itself can be stripped, even if there's no fallen bundle nearby.
		if name == "fern" then
			c:SetAttribute("Use", "gather")
			c:SetAttribute("Item", "fibre")
			c:SetAttribute("Count", 2)
			CollectionService:AddTag(c, "Use")
			table.insert(nodes, { part = c, readyAt = 0 })
		end
	end
end

function Forage.salvage(p:People.Person,part:BasePart)
	if not Mine.panels[part] or not p.alive or p.down or p.caught or (part.Position-p.eye).Magnitude>8
		or not Brain.clear(p.eye,part.Position) then return end
	local wrench=People.held(p).name=="wrench"
	local n=if wrench then 3 else 1
	if p.counts.metal+n>Items.limit("metal",p.counts) then
		Net.Tell:FireClient(p.player,"full","metal")
		return
	end
	local pos=part.Position
	Mine.strip(part)
	People.give(p,"metal",n)
	Net.Tell:FireClient(p.player,"took","metal",n)
	Noise.emit(pos,if wrench then 79 else 34,.28,p.player,"item")
end

function Forage.gather(p: People.Person, part: BasePart): boolean
	if not p.alive or p.down or not part.Parent or part:GetAttribute("Use") ~= "gather" or part:GetAttribute("Searched") then
		return false
	end
	if (p.pos - part.Position).Magnitude > 12 then
		return false
	end
	local itemName = part:GetAttribute("Item")
	if type(itemName) ~= "string" then
		return false
	end
	local def = Items.all[itemName]
	if not def then
		return false
	end
	local n = math.max(1, (part:GetAttribute("Count") or 1) :: number)
	local gave = People.give(p, itemName, n)
	local more = if gave == n and People.lucky(p, p.sk.yield) then People.give(p, itemName, 1) else 0
	if gave <= 0 then
		Net.Tell:FireClient(p.player, "full", itemName)
		return false
	end
	part:SetAttribute("Yield", part:GetAttribute("Yield") or n)
	if gave < n then
		part:SetAttribute("Count", n-gave)
	else
		part:SetAttribute("Searched", true)
		part.CanQuery = false
		visible(part,1)
		for _, node in nodes do
			if node.part == part then
				node.readyAt = clock + RESPAWN
				break
			end
		end
	end
	People.learn(p, "woods", 1.5)
	Net.Tell:FireClient(p.player, "took", itemName, gave + more)
	Noise.emit(part.Position, 38, 0.1, p.player, "twig")
	Recorder.note(p.player, "gather", string.format("%s x%d", itemName, gave))
	return true
end

-- Take accessible branches and surface stone without changing the collision
-- map underneath a chase. Depleted spots recover only when everyone has left.
function Forage.strike(p: People.Person, on: BasePart, at: Vector3, power: number): boolean
	local resource = on:GetAttribute("Resource")
	if (resource ~= "wood" and resource ~= "stone" and resource ~= "ore") or not on:IsDescendantOf(Build.world) then return false end
	if not p.alive or p.down or p.caught or clock - (lastSwing[p.player] or -1) < .42 then return false end
	local item, tool = People.held(p)
	local offset = on.CFrame:PointToObjectSpace(at):Abs() - on.Size*.5
	local delta = at - p.eye
	if math.max(offset.X,offset.Y,offset.Z) > .4 or delta.Magnitude > 6.5 or delta.Magnitude < .01 then return false end
	-- A blade can wrap around a square corner. If the ray reaches this
	-- marked trunk first, its near face is clear even on a side swing.
	local trunk = if resource == "wood" and on:GetAttribute("Cuts") then on else nil
	if not Brain.clear(p.eye, at - delta.Unit*.22, trunk) then return false end
	lastSwing[p.player] = clock
	local amount = Craft.yieldFor(resource,item.name)
	-- (any swing at all tells on a tree. A light one tells half as much)
	if not tool or amount == 0 or (power < .24 and not trunk) then
		local tip = if amount > 0 then "Hold the swing a little longer." elseif resource == "wood" then "An axe would take a limb off. Open CRAFT." else "You need a pickaxe. Open CRAFT."
		Net.Tell:FireClient(p.player,"note",tip)
		return false
	end
	local logging = Logging.chop(p,on,(if item.name=="axe" then 2 elseif Craft.axe(item.name) then 1 else .5)*(if power>1.25 then 1.7 elseif power>=.58 then 1 else .5)*p.sk.fell,at) -- (over your shoulder first, and it bites deeper)
	if logging==false then return false end
	if resource=="ore" then
		local s=Mine.seams[on]
		if not s or s.left<=0 or power<.58 then
			Net.Tell:FireClient(p.player,"note",if s and s.left>0 then "Put your back into it." else "Picked clean.")
			return false
		end
		local got=People.give(p,"ore",math.min(amount,s.left))
		if got==0 then Net.Tell:FireClient(p.player,"full","ore") return false end
		Mine.balance(s,s.left-got,Director.day)
		if People.lucky(p,p.sk.yield) then got+=People.give(p,"ore",1) end
		People.learn(p,"woods",2)
		Net.Tell:FireClient(p.player,"took","ore",got)
	elseif logging==nil then
		local seam = seams[on] or { left = if resource == "wood" then 8 else 12, ready = 0 }
		if seam.left == 0 then
			Net.Tell:FireClient(p.player,"note",if resource == "wood" then "No loose limbs left." else "Picked clean.")
			return false
		end
		local count = math.min(seam.left, if power >= .58 then amount else 1)
		local gave = People.give(p,resource,count)
		if gave <= 0 then
			Net.Tell:FireClient(p.player,"full",resource)
			return false
		end
		seam.left -= gave
		seam.ready = clock + RESPAWN
		seams[on] = seam
		on:SetAttribute("Remaining",seam.left)
		if People.lucky(p,p.sk.yield) then gave+=People.give(p,resource,1) end
		People.learn(p,"woods",1)
		Net.Tell:FireClient(p.player,"took",resource,gave)
	end
	tool.wear -= 1 / (item.break_ or 60)
	if tool.wear <= 0 then
		if item.made then
			Bench.off(p,item,delta)
		else
			p.slots[p.hand] = nil
			Net.Tell:FireClient(p.player,"broke",item.name)
		end
	end
	People.sendBag(p)
	return true
end

-- Validate the whole job before spending anything. A full bag never swaps
-- out the equipped tool and a partial stack never wastes materials.
function Forage.hand(p: People.Person, id: string): boolean
	if not p.alive or p.down or p.caught then return false end
	local now = os.clock()
	if now - (lastCraft[p.player] or -2) < 1.2 then return false end
	local found = Craft.plan(id,p.counts)
	if not found then return false end
	local free = People.free(p, found.gives) or 0
	local why = Craft.blocked(found,p.counts,free > 0,p.slots,false,found.bench and Workshop.near(p))
	if why then
		Net.Tell:FireClient(p.player,"note",why)
		return false
	end
	if id=="campfire" and not Campfires.build(p) then return false end
	for _, c in found.cost do Items.spend(p.counts, c.name, c.count) end
	People.saved(p, found.cost)
	People.learn(p, "hands", 3 + found.secs)
	if found.tool then
		p.slots[free] = People.tool(found.gives, found.wear, if id == "spear" then 4 else nil, Grades.first(found.gives, Skills.rank(p.known.xp.hands or 0), Workshop.near(p)))
		p.hand = free
	elseif Outfit.all[found.gives] then
		Wardrobe.got(p, found.gives, found.wear)
	elseif id~="campfire" then
		p.counts[found.gives] = (p.counts[found.gives] or 0) + found.count
	end
	lastCraft[p.player] = now
	People.sendBag(p)
	if id~="campfire" then Noise.emit(p.pos, if id=="pebbles" then 55 elseif id=="tripline" then 44 else 34, .05, p.player, "item") end
	local mine = if found.tool then p.slots[free] else nil
	Net.Tell:FireClient(p.player, "made", found.gives, "hand", found.count, if mine then mine.kit else nil)
	Recorder.note(p.player, "hand", found.id)
	return true
end

function Forage.step(dt: number)
	clock += dt
	scanIn -= dt
	if scanIn > 0 then
		return
	end
	scanIn = 5
	Logging.regrow(Director.day,clock)
	for rock,s in Mine.seams do
		if s.left==9 or Director.day-s.day<3 then continue end
		local hidden=true
		for _,p in People.list do
			local d=rock.Position-p.eye
			if p.alive and (d.Magnitude<100 or (d.Magnitude<450 and d:Dot(p.root.CFrame.LookVector)>0)) then hidden=false break end
		end
		if hidden then Mine.balance(s,9,0) end
	end
	for on, seam in seams do
		if not on.Parent or (clock >= seam.ready and People.clear(on.Position) > 40) then
			on:SetAttribute("Remaining",nil)
			seams[on] = nil
		end
	end
	for _, node in nodes do
		if node.readyAt > 0 and clock >= node.readyAt and node.part.Parent then
			if People.clear(node.part.Position) > 40 then
				node.readyAt = 0
				node.part:SetAttribute("Searched", nil)
				node.part:SetAttribute("Count",node.part:GetAttribute("Yield"))
				node.part.CanQuery = node.part.Name ~= "fern"
				visible(node.part,0)
			end
		end
	end
end

return Forage
