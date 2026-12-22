-- Runs in a real test server: does the county raise, and does a plain body stand, walk, take steps and crouch?
local RunService = game:GetService("RunService")
local t0 = os.clock()
while not workspace:GetAttribute("Raised") and os.clock() - t0 < 60 do task.wait(0.1) end
print("running", RunService:IsRunning(), "server", RunService:IsServer(), "raised", workspace:GetAttribute("Raised"), string.format("after %.1fs", os.clock() - t0), "players", #game:GetService("Players"):GetPlayers())
local W = workspace:FindFirstChild("World")
local n = 0
if W then for _, d in W:GetDescendants() do if d:IsA("BasePart") then n += 1 end end end
print("parts", n, "terrain cells", workspace.Terrain:CountCells(), "gravity", workspace.Gravity, "decoration", pcall(function() return workspace.Terrain.Decoration end))
for i, l in game:GetService("LogService"):GetLogHistory() do if i < 30 then print("log", l.messageType.Name, string.sub(l.message, 1, 300)) end end
-- a script sent from outside can't use the place's modules, so ask the ground itself
local look = RaycastParams.new() look.FilterType = Enum.RaycastFilterType.Include look.FilterDescendantsInstances = { workspace.Terrain }
local Land = { height = function(x, z) local r = workspace:Raycast(Vector3.new(x, 90, z), Vector3.new(0, -200, 0), look) return r and r.Position.Y or -99 end }

local function build(at)
	local m = Instance.new("Model") m.Name = "Person"
	local root = Instance.new("Part") root.Name = "HumanoidRootPart" root.Size = Vector3.new(1.6, 1.9, 1.2) root.CFrame = at * CFrame.new(0, 3.2, 0)
	root.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.1, 0, 100, 1) root.Parent = m
	local crown = Instance.new("Part") crown.Name = "Crown" crown.Size = Vector3.new(1.1, 1.5, 1.1) crown.CFrame = root.CFrame * CFrame.new(0, 1.7, 0) crown.Massless = true
	crown.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1) crown.Parent = m
	local weld = Instance.new("WeldConstraint") weld.Part0, weld.Part1 = root, crown weld.Parent = crown
	local h = Instance.new("Humanoid") h.RigType = Enum.HumanoidRigType.R15 h.RequiresNeck = false h.BreakJointsOnDeath = false h.AutomaticScalingEnabled = false h.HipHeight = 2
	h.WalkSpeed = 0 h.UseJumpPower = false h.JumpHeight = 0 h.AutoRotate = false h.AutoJumpEnabled = false h.MaxSlopeAngle = 58 h.MaxHealth, h.Health = 100, 100 h.Parent = m
	m.PrimaryPart = root
	return m, root, h
end
local function show(what, root, h, floor)
	local v = root.AssemblyLinearVelocity
	print(string.format("%-26s at %.2f,%.2f,%.2f above floor %.2f speed %.2f up %.2f state %s floor %s tilt %.1f", what, root.Position.X, root.Position.Y, root.Position.Z, root.Position.Y - (floor or 0), (v * Vector3.new(1, 0, 1)).Magnitude, v.Y, h:GetState().Name, h.FloorMaterial.Name, math.deg(math.acos(math.clamp(root.CFrame.UpVector.Y, -1, 1)))))
end
local function run(secs, f)
	local e = os.clock() + secs
	while os.clock() < e do local dt = RunService.Heartbeat:Wait() if f then f(dt) end end
end
-- the ground against the drawing of it: {x, z, height by the formula}
for _, c in CHECK or {} do
	local got = Land.height(c[1], c[2])
	print(string.format("ground at %d,%d: %.2f, drawn %.2f, off by %.2f", c[1], c[2], got, c[3], got - c[3]))
end
-- standing on the road
local x, z = 20, 344
local m, root, h = build(CFrame.new(x, Land.height(x, z), z))
m.Parent = workspace
pcall(function() root:SetNetworkOwner(nil) end)
for _, s in { "Climbing", "Swimming", "Seated", "FallingDown", "Ragdoll", "Flying", "Jumping", "PlatformStanding", "StrafingNoPhysics" } do
	print(s, pcall(function() h:SetStateEnabled(Enum.HumanoidStateType[s], false) end))
end
run(1.5)
show("standing", root, h, Land.height(x, z))
local ray = RaycastParams.new() ray.FilterDescendantsInstances = { m }
local function floorAt() local r = workspace:Raycast(root.Position, Vector3.new(0, -9, 0), ray) return r and r.Position.Y or 0, r and r.Material.Name, r and r.Instance.Name end
print("ground: Land says", Land.height(x, z), "ray says", floorAt())
-- walking
for _, v in { 3, 6.5, 11.5, 16.5 } do
	h.WalkSpeed = v
	run(1.2, function() h:Move(Vector3.new(0, 0, -1), false) end)
	show("walking " .. v, root, h, (floorAt()))
end
h:Move(Vector3.zero) h.WalkSpeed = 0
run(0.6)
show("stopped", root, h, (floorAt()))
-- crouched
h.HipHeight = 0.6
run(0.8)
show("crouched", root, h, (floorAt()))
h.HipHeight = 2
run(0.8)
show("up again", root, h, (floorAt()))
-- up the porch steps and in at the front door
root.CFrame = CFrame.new(1.5, Land.height(1.5, 34) + 3.2, 34)
run(0.6)
show("yard", root, h, (floorAt()))
h.WalkSpeed = 6.5
local log = {}
run(3.2, function() h:Move(Vector3.new(0, 0, -1), false) end)
show("up the steps", root, h, (floorAt()))
print("on", floorAt())
-- against a wall, sideways
root.CFrame = CFrame.new(-9, 13.6 + 3.2, 20)
run(0.6)
show("porch", root, h, (floorAt()))
run(1.5, function() h:Move(Vector3.new(0, 0, -1), false) end)
show("into the wall", root, h, (floorAt()))
-- stepping by CFrame turn, as the client does
for i = 1, 30 do root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, i * 0.2, 0) RunService.Heartbeat:Wait() end
show("turned", root, h, (floorAt()))
-- a fall
root.CFrame = CFrame.new(20, Land.height(20, 330) + 22, 330)
local low = 0
run(2, function() low = math.min(low, root.AssemblyLinearVelocity.Y) end)
show("fell 19", root, h, (floorAt()))
print("fastest fall", low)
-- the climb: physics state, moved by hand
h:SetStateEnabled(Enum.HumanoidStateType.Physics, true)
h:ChangeState(Enum.HumanoidStateType.Physics)
root.CanCollide = false
local a = root.Position
for i = 1, 40 do root.CFrame = CFrame.new(a + Vector3.new(0, i * 0.08, -i * 0.05)) root.AssemblyLinearVelocity = Vector3.zero RunService.Heartbeat:Wait() end
show("climbing", root, h, (floorAt()))
root.CanCollide = true
h:ChangeState(Enum.HumanoidStateType.Running)
h:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
run(1)
show("after climbing", root, h, (floorAt()))
m:Destroy()
return "ok"
