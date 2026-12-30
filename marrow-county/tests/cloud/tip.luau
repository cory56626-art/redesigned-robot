-- Whether a chair that's been run into really goes over, and lies down, on the engine itself
local Kit = game:GetService("ReplicatedStorage"):WaitForChild("Kit").Props
local floor = Instance.new("Part")
floor.Anchored, floor.Size, floor.CFrame = true, Vector3.new(80, 1, 80), CFrame.new(2000, 499.5, 2000)
floor.Parent = workspace
local list, n = {}, 0
for _, name in { "chair", "chair2", "chair3", "stool", "barstool", "bucket", "wetfloor", "jerrycan", "suitcase", "wheelchair" } do
	local from = Kit:FindFirstChild(name)
	if from then
		n += 1
		local p = from:Clone()
		p.CanCollide, p.CanQuery, p.CanTouch, p.Anchored = true, false, false, false
		p.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.65, 0.12)
		p.CFrame = CFrame.new(1980 + n * 4, 500 + p.Size.Y / 2 + 0.05, 2000)
		p.Parent = workspace
		local way, speed = Vector3.zAxis, 9
		p.AssemblyLinearVelocity = way * speed * 0.62 + Vector3.yAxis * (1.2 + speed * 0.16)
		p.AssemblyAngularVelocity = Vector3.yAxis:Cross(way) * (speed * 0.42 * 0.45) + Vector3.yAxis * speed * 0.15
		table.insert(list, { p = p, at = p.Position, name = name, still = 0, t = 0 })
	end
end
local began = os.clock()
while os.clock() - began < 7 do
	local dt = task.wait()
	for _, q in list do
		if q.still < 0.5 then
			q.t += dt
			q.still = if q.p.AssemblyLinearVelocity.Magnitude < 0.35 and q.p.AssemblyAngularVelocity.Magnitude < 0.5 then q.still + dt else 0
		end
	end
end
for _, q in list do
	local p = q.p
	print(string.format("%-10s went %.1f, leans %3.0f degrees, middle %.2f up (stood at %.2f), still after %.1fs, %s", q.name, ((p.Position - q.at) * Vector3.new(1, 0, 1)).Magnitude, math.deg(math.acos(math.clamp(p.CFrame.UpVector.Y, -1, 1))), p.Position.Y - 500, p.Size.Y / 2, q.t, p.CollisionFidelity.Name))
end
return "done"
