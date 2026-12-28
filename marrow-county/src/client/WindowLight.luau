--!strict
-- Old sash glass. Keep clear sight through the flat pane: a whole sheet
-- of refractive Glass would erase the rain, foam and distant haze behind it.
-- Only the fat drops clinging to the nearest window are little lenses.
local CollectionService = game:GetService("CollectionService")
local Hash = require(game:GetService("ReplicatedStorage").Shared.Hash)

local WindowLight = {}
local nearby: {[BasePart]: number} = {}
local drops: {Part} = {}
local count, scan = 0, 0
local LIMIT = {0, 5, 9, 14, 18}

local function lens(i: number): Part
	if drops[i] then return drops[i] end
	local p = Instance.new("Part")
	p.Name, p.Material, p.Shape = "Bead", Enum.Material.Glass, Enum.PartType.Ball
	p.Anchored, p.CastShadow, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false, false
	p.AudioCanCollide = false
	p.Color, p.Reflectance = Color3.fromRGB(177, 196, 196), 0.18
	drops[i] = p
	return p
end

local function beads(pane: BasePart?, eye: Vector3, wet: number, limit: number)
	local used = 0
	if pane and limit > 0 then
		local cf = pane.CFrame
		local localEye = cf:PointToObjectSpace(eye)
		local side = if localEye.Z < 0 then -1 else 1
		local seed = math.round(17 * cf.X + 37 * cf.Z + 5 * cf.Y)
		local size = pane.Size
		local near = math.clamp((8 - localEye.Magnitude) / 3, 0, 1)
		for i = 1, limit do
			local alpha = near * math.clamp(wet * 2.3 - Hash.at(seed, i, 0) * 1.2, 0, 1)
			if alpha < 0.04 then continue end
			used += 1
			local bead = lens(used)
			local x = (Hash.at(seed, i, 1) - 0.5) * (size.X - 0.24)
			local y = (Hash.at(seed, i, 2) - 0.5) * (size.Y - 0.24)
			local diameter = 0.031 + 0.049 * Hash.at(seed, i, 3) ^ 2
			bead.Size = Vector3.one * diameter
			bead.CFrame = cf * CFrame.new(x, y, side * (size.Z * 0.5 + diameter * 0.17))
			bead.Transparency = 1 - alpha * 0.36
			bead.Parent = workspace.CurrentCamera
		end
	end
	for i = used + 1, count do drops[i].Parent = nil end
	count = used
end

-- Called at the sky's cadence. The expensive search is only twice a second.
function WindowLight.step(time: number, view: CFrame, wet: number, dark: number, detail: number)
	local eye = view.Position
	if time >= scan then
		scan = time + 0.5
		for _, p in CollectionService:GetTagged("Pane") do
			if p:IsA("BasePart") and not nearby[p] and (p.Position - eye).Magnitude < 42 then
				nearby[p] = p.Reflectance
			end
		end
	end
	local chosen, best = nil :: BasePart?, 8
	for p, dry in nearby do
		if not p.Parent then nearby[p] = nil continue end
		local to = p.Position - eye
		local far = to.Magnitude
		if far > 44 then
			p.Reflectance = dry
			nearby[p] = nil
			continue
		end
		-- Schlick's grazing term. Even at its brightest a shape outside
		-- must still read through the window.
		local cosine = math.min(1, math.abs(to:Dot(p.CFrame.LookVector)) / math.max(0.01, far))
		local sheen = (0.032 + 0.036 * wet + (0.24 + 0.08 * wet) * (1 - cosine)^5) * (1 - 0.55 * dark)
		local weight = math.clamp((42 - far) / 12, 0, 1)
		local target = dry + (sheen - dry) * weight
		if math.abs(target - p.Reflectance) > 0.002 then p.Reflectance = target end
		if wet > 0.04 and far < best and to:Dot(view.LookVector) > 0.25 * far then
			chosen, best = p, far
		end
	end
	beads(chosen, eye, wet, LIMIT[detail])
end

return WindowLight
