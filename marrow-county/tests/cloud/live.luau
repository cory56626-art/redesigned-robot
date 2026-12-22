-- Is the county standing up on a real server, and is anything complaining?
local w = workspace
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
local ss = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
print("client scripts", #ss:GetDescendants(), "kit", game:GetService("ReplicatedStorage"):FindFirstChild("Kit") ~= nil)
task.wait(6)
local bad = 0
for _, l in game:GetService("LogService"):GetLogHistory() do
	if l.messageType ~= Enum.MessageType.MessageOutput and l.messageType ~= Enum.MessageType.MessageInfo then
		bad += 1
		print("LOG", l.messageType.Name, string.sub(l.message, 1, 300))
	end
end
print("complaints", bad, "heartbeat", string.format("%.0f/s", game:GetService("Stats").HeartbeatTimeMs > 0 and 1000 / math.max(game:GetService("Stats").HeartbeatTimeMs, 16.6) or 0))
