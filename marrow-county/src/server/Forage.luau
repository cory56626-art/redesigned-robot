--!strict
-- Fallen deadwood sticks beneath the pines and tough damp plant fibre beside undergrowth. Gathered quietly, and back again
-- after a few minutes once nobody is standing over the spot. Also completes hand-crafting out in the woods (Craft.HAND).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Craft = require(ReplicatedStorage.Shared.Craft)
local Items = require(ReplicatedStorage.Shared.Items)
local Land = require(ReplicatedStorage.Shared.Land)
local Net = require(ReplicatedStorage.Shared.Net)
local Build = require(script.Parent.Build)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

local Forage = {}
local nodes: { { part: BasePart, readyAt: number } } = {}
local lastCraft: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local clock, scanIn = 0, 5
local RESPAWN = 240
local MAX_STICKS, MAX_FIBRE = 48, 48

local function farEnough(pos: Vector3, list: { Vector3 }, least: number): boolean
	for _, p in list do
		local dx, dz = p.X - pos.X, p.Z - pos.Z
		if dx * dx + dz * dz < least * least then
			return false
		end
	end
	return true
end

local function place(kind: string, count: number, pos: Vector3, yaw: number, folder: Instance): BasePart
	local groundY = Land.height(pos.X, pos.Z)
	local p = Build.prop(kind, CFrame.new(pos.X, groundY, pos.Z) * CFrame.Angles(0, yaw, 0), 1, folder)
	p.CanQuery = true
	p.CanCollide = false
	p.CastShadow = false
	p:SetAttribute("Use", "gather")
	p:SetAttribute("Item", kind)
	p:SetAttribute("Count", count)
	CollectionService:AddTag(p, "Use")
	table.insert(nodes, { part = p, readyAt = 0 })
	return p
end

function Forage.start()
	local world = workspace:FindFirstChild("World")
	local plants = world and world:FindFirstChild("Plants")
	local items = world and world:FindFirstChild("Items")
	if not plants or not items then
		return
	end
	local rng = Random.new(4109)
	local stickAt, fibreAt: { Vector3 } = {}, {}
	local stickN, fibreN = 0, 0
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
		if isTree and stickN < MAX_STICKS then
			local ang = rng:NextNumber(0, math.pi * 2)
			local dist = rng:NextNumber(4.2, 6.2)
			local pos = Vector3.new(c.Position.X + math.cos(ang) * dist, 0, c.Position.Z + math.sin(ang) * dist)
			if Land.height(pos.X, pos.Z) > Land.WATER + 0.5 and farEnough(pos, stickAt, 38) then
				table.insert(stickAt, pos)
				stickN += 1
				place("stick", 2, pos, rng:NextNumber(0, math.pi * 2), items)
			end
		elseif isPlant and fibreN < MAX_FIBRE then
			local ang = rng:NextNumber(0, math.pi * 2)
			local dist = rng:NextNumber(2.0, 3.8)
			local pos = Vector3.new(c.Position.X + math.cos(ang) * dist, 0, c.Position.Z + math.sin(ang) * dist)
			if Land.height(pos.X, pos.Z) > Land.WATER + 0.5 and farEnough(pos, fibreAt, 36) then
				table.insert(fibreAt, pos)
				fibreN += 1
				place("fibre", 3, pos, rng:NextNumber(0, math.pi * 2), items)
			end
		end
		if stickN >= MAX_STICKS and fibreN >= MAX_FIBRE then
			break
		end
	end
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
		part.Transparency = 1
		for _, node in nodes do
			if node.part == part then
				node.readyAt = clock + RESPAWN
				break
			end
		end
	end
	Net.Tell:FireClient(p.player, "took", itemName, gave)
	Noise.emit(part.Position, 38, 0.1, p.player, "twig")
	Recorder.note(p.player, "gather", string.format("%s x%d", itemName, gave))
	return true
end

-- Hand-crafting out in the woods (cord, rough field bow, arrows)
function Forage.hand(p: People.Person, id: string): boolean
	if not p.alive or p.down then
		return false
	end
	local now = os.clock()
	if now - (lastCraft[p.player] or 0) < 1.2 then
		return false
	end
	local found: Craft.HandJob? = nil
	for _, j in Craft.HAND do
		if j.id == id then
			found = j
			break
		end
	end
	if not found then
		return false
	end
	for _, c in found.cost do
		if (p.counts[c.name] or 0) < c.count then
			Net.Tell:FireClient(p.player, "made", "", id)
			return false
		end
	end
	if found.tool then
		local free = nil
		for i = 1, 4 do
			if not p.slots[i] then
				free = i
				break
			end
		end
		if not free then
			Net.Tell:FireClient(p.player, "full", found.gives)
			return false
		end
		for _, c in found.cost do
			People.use(p, c.name, c.count)
		end
		p.slots[free] = People.tool(found.gives, found.wear or 0.72)
		p.hand = free
		People.sendBag(p)
	else
		local def = Items.all[found.gives]
		local most = (def and def.stack) or 1
		if (p.counts[found.gives] or 0) + found.count > most then
			Net.Tell:FireClient(p.player, "full", found.gives)
			return false
		end
		for _, c in found.cost do
			People.use(p, c.name, c.count)
		end
		People.give(p, found.gives, found.count)
	end
	lastCraft[p.player] = now
	Noise.emit(p.pos, 34, 0.05, p.player, "item")
	Net.Tell:FireClient(p.player, "made", found.gives, "hand")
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
	for _, node in nodes do
		if node.readyAt > 0 and clock >= node.readyAt and node.part.Parent then
			if People.clear(node.part.Position) > 40 then
				node.readyAt = 0
				node.part:SetAttribute("Searched", nil)
				node.part:SetAttribute("Count",node.part:GetAttribute("Yield"))
				node.part.CanQuery = true
				node.part.Transparency = 0
			end
		end
	end
end

return Forage
