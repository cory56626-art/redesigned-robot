--!strict
-- What people and animals are made of, for the light to catch on: cloth that hangs in folds, fur that lies one way, skin with
-- veins stood up in it. It goes over the picture they've always had and changes nothing about that. ReplicatedStorage.Hides has
-- one for every picture anybody wears, called by its number (tools/hides.py makes them). Everybody's a copy of somebody in
-- the kit, so that's where they're put; after that it's only whoever changes coats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Diagnostics = require(script.Parent.Diagnostics)
local Quality = require(script.Parent.Quality)

local lot = ReplicatedStorage:WaitForChild("Hides")
local Hides = { new = true }
local asked = false

-- Whatever goes with the picture it's got on. Again, after its picture's changed
function Hides.put(p: MeshPart)
	local id = string.match(p.TextureID, "%d+")
	local want = if Hides.new and id then lot:FindFirstChild(id) else nil
	local had = p:FindFirstChildOfClass("SurfaceAppearance")
	if had then
		if want and had.Name == want.Name then
			return
		elseif lot:FindFirstChild(had.Name) then
			had:Destroy()
		end
	end
	if want then
		want:Clone().Parent = p
	end
end

local function everybody(from: Instance)
	for _, p in from:GetDescendants() do
		if p:IsA("MeshPart") then
			Hides.put(p)
		end
	end
end

local kit: { Instance } = {}

-- by: somebody's said so, and it isn't to be changed back behind their back
function Hides.wear(new: boolean, by: boolean?)
	asked = asked or by == true
	Hides.new = new
	for _, from in kit do
		everybody(from)
	end
	everybody(workspace)
end

for _, from in { ReplicatedStorage:WaitForChild("Kit"):WaitForChild("People"), ReplicatedStorage:WaitForChild("Beasts"), ReplicatedStorage:WaitForChild("Folk") } do
	table.insert(kit, from)
	everybody(from)
	from.ChildAdded:Connect(function(p: Instance) -- (still on its way)
		if p:IsA("MeshPart") then
			Hides.put(p)
		end
	end)
end

-- Whatever can't keep up does without, and goes on doing without
Quality.changed.Event:Connect(function(i: number)
	if i == 1 and Hides.new and not asked then
		Diagnostics.note("bodies", "the plain ones")
		Hides.wear(false)
	end
end)

return Hides
