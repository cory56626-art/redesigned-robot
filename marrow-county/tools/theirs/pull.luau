local S = game:GetService("SerializationService")
local list, names = {}, {}
for _, n in { "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "ServerStorage", "StarterPlayer", "StarterGui", "StarterPack", "Lighting", "SoundService", "Workspace" } do
	local s = game:GetService(n)
	local f = Instance.new("Folder")
	f.Name = n
	if n == "StarterPlayer" then
		for _, c in s:GetChildren() do
			local g = Instance.new("Folder")
			g.Name = c.Name
			g:SetAttribute("Was", c.ClassName)
			for _, x in c:GetChildren() do pcall(function() x:Clone().Parent = g end) end
			g.Parent = f
		end
	else
		for _, x in s:GetChildren() do pcall(function() local c = x:Clone() if c then c.Parent = f end end) end
	end
	table.insert(list, f)
	names[n] = #f:GetDescendants()
end
return { BinaryOutput = S:SerializeInstancesAsync(list), ReturnValues = { { names = names, version = game.PlaceVersion } } }
