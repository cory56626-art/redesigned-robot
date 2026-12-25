--!strict
-- A bent stave for the near view. The relaxed mesh has a baked string.
-- Keep a small reusable set of limbs, bindings and two runs of cord.
local Stave = {}
local pieces: {Part} = {}
local ash, hemp = Color3.fromRGB(104,74,47), Color3.fromRGB(161,139,98)
local bark, hide = Color3.fromRGB(67,47,32), Color3.fromRGB(60,43,34)
local used = 0

local function span(parent: Instance, a: Vector3, b: Vector3, width: number, depth: number, color: Color3)
	used += 1
	local part = pieces[used]
	if not part then
		part = Instance.new("Part")
		part.Name = "Stave"
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Material = if color == hemp then Enum.Material.Fabric else Enum.Material.Wood
		part.Color = color
		pieces[used] = part
	end
	part.Size = Vector3.new(width, depth, (b-a).Magnitude + .012)
	part.CFrame = CFrame.lookAt((a+b)*.5,b,Vector3.xAxis)
	part.Parent = parent
end

function Stave.show(parent: Instance, grip: CFrame?, pull: number)
	if not grip then
		if used > 0 then
			for _, piece in pieces do piece.Parent = nil end
			used = 0
		end
		return
	end
	used = 0
	local cf = grip
	local function point(y: number, z: number): Vector3
		return cf * Vector3.new(0,y,z)
	end
	local nock = cf * Vector3.new(-.096,.135,.57+pull*1.03)
	span(parent,point(-.24,0),point(.24,0),.17,.16,hide)
	for _, side in {-1,1} do
		local last = point(side*.21,0)
		for k = 1, 10 do
			local t = k/10
			local y = side*(.21 + t*(1.74-.22*pull))
			local z = (.62+.42*pull)*t*t - .08*math.sin(t*math.pi*2)
			local at = point(y,z)
			span(parent,last,at,.145-.082*t,.156-.082*t,if k%3==0 then bark else ash)
			if k == 1 or k == 9 then
				local dir = (at-last).Unit
				for j = 0,2 do
					local tie = at-dir*(j*.033)
					span(parent,tie,tie-dir*.022,.177-.08*t,.185-.08*t,hemp)
				end
			end
			last = at
		end
		span(parent,last,nock,.014,.014,hemp)
	end
end

return Stave
