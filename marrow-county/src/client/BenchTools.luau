--!strict
-- The tools that stay in the shed. Pose the wrist against the work, then
-- take the actual grip from the solved arm, just as we do for fieldcraft.
local Hands = require(script.Parent.Hands)
local BenchTools = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local steel = Color3.fromRGB(140,134,119)
local oak = Color3.fromRGB(125,79,46)
local moving: ((grip: CFrame) -> ())?
local offset: CFrame?
local model: Model?

function BenchTools.clear()
	if model then model:Destroy() end
	model, moving, offset = nil, nil, nil
end

function BenchTools.start(how: string, spot: CFrame, props: Instance)
	local group = Instance.new("Model")
	group.Name = "Bench tools"
	model = group
	local function piece(name: string, size: Vector3, ink: Color3): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color = name, size, ink
		p.Material = if ink==oak then Enum.Material.Wood else Enum.Material.Metal
		p.Parent = group
		return p
	end
	if how=="nail" then
		local hammer = props:WaitForChild("hammer"):Clone() :: BasePart
		hammer.Size *= .71
		hammer.Parent = group
		moving = function(grip) hammer.CFrame = grip*C(0,.16,0) end
	elseif how=="saw" then
		local stock = piece("Billet",V(1.18,.13,.25),oak)
		stock.CFrame = spot*C(.18,.055,0)
		local blade = piece("Blade",V(.022,.19,1.08),steel)
		local teeth = piece("Edge",V(.025,.023,1.08),Color3.fromRGB(67,62,53))
		local handle = piece("Grip",V(.105,.32,.12),oak)
		moving = function(grip)
			handle.CFrame = grip
			blade.CFrame = grip*C(0,-.055,.59)
			teeth.CFrame = blade.CFrame*C(0,-.095,0)
		end
	else
		local wire = piece("Strand",V(.023,.023,.2),steel)
		local start = spot.Position
		moving = function(grip)
			local tip = grip.Position
			wire.Size = V(.023,.023,math.max(.02,(start-tip).Magnitude))
			wire.CFrame = CFrame.lookAt((start+tip)*.5,tip)
		end
	end
	for _, p in group:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		end
	end
end

function BenchTools.wrist(how: string, spot: CFrame, motion: Vector3): CFrame
	local grip
	if how=="nail" then
		local lift = motion.Y-.12
		grip = spot*C(0,.28+lift*.44,-.44)*A(1.83-lift*1.25,0,0)
	elseif how=="saw" then
		grip = spot*C(0,.28,-.59+motion.Z*.53)
	else
		grip = spot*C(0,.02,motion.Z-.24)
	end
	local wrist = Hands.grasp("R",grip.Position,grip.UpVector,grip.LookVector,.05)
	offset = wrist:ToObjectSpace(grip)
	return wrist
end

function BenchTools.step()
	if not model or not moving or not offset then return end
	if Hands.visible and Hands.reached("bench")>.5 then
		moving(Hands.wrist("R") * offset)
		if not model.Parent then model.Parent = workspace:FindFirstChild("Fx") or workspace end
	else
		model.Parent = nil
	end
end

return BenchTools
