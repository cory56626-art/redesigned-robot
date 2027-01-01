-- Is the county standing up on a real server, and is anything complaining?
local w = workspace
if not w:GetAttribute("County") then w:SetAttribute("County", "coast") end -- (it's private, with nobody in it: it'd wait for somebody to say. See Which)
local t0 = os.clock()
while not w:GetAttribute("Raised") and os.clock() - t0 < 40 do task.wait(0.25) end
print("raised", w:GetAttribute("Raised"), string.format("%.1fs", os.clock() - t0), "place version", game.PlaceVersion)
local n, meshes = 0, 0
for _, d in w:GetDescendants() do
	if d:IsA("BasePart") then n += 1 if d:IsA("MeshPart") then meshes += 1 end end
end
print("parts", n, "meshes", meshes, "terrain cells", w.Terrain:CountCells())
local world = w:FindFirstChild("World")
for _, f in world:GetChildren() do print(" ", f.Name, #f:GetChildren()) end
local MS = game:GetService("MaterialService")
local laid, words, plain, lost = 0, 0, 0, {}
for _, d in w:GetDescendants() do
	if d:IsA("BasePart") and d.MaterialVariant ~= "" then
		laid += 1
		if not MS:FindFirstChild(d.MaterialVariant) then lost[d.MaterialVariant] = true end
	elseif d:IsA("Decal") and d.Name == "Words" then
		words += 1
	elseif d:IsA("SurfaceGui") then
		plain += 1
	end
end
for name in lost do print("LOG no such surface: " .. name) end
print("surfaces", #MS:GetChildren(), "asked for by", laid, "planks are", MS:GetBaseMaterialOverride(Enum.Material.WoodPlanks), "writing drawn", words, "typed", plain)
local ss = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
print("client scripts", #ss:GetDescendants(), "modules", #game:GetService("ReplicatedStorage").Client:GetDescendants(), "kit", game:GetService("ReplicatedStorage"):FindFirstChild("Kit") ~= nil)
task.wait(6)
local bad = 0
for _, l in game:GetService("LogService"):GetLogHistory() do
	if l.messageType ~= Enum.MessageType.MessageOutput and l.messageType ~= Enum.MessageType.MessageInfo then
		bad += 1
		print("LOG", l.messageType.Name, string.sub(l.message, 1, 300))
	end
end
print("complaints", bad, "heartbeat", string.format("%.0f/s", game:GetService("Stats").HeartbeatTimeMs > 0 and 1000 / math.max(game:GetService("Stats").HeartbeatTimeMs, 16.6) or 0))
