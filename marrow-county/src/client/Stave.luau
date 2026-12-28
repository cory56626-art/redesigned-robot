--!strict
-- A bent stave for the near view. The relaxed mesh has a baked string.
-- Keep a small reusable set of limbs, bindings and two runs of cord.
local Stave = {}
local arrow: BasePart? = nil
local pieces: {Part} = {}
local ash, hemp = Color3.fromRGB(104,74,47), Color3.fromRGB(161,139,98)
local bark, hide = Color3.fromRGB(67,47,32), Color3.fromRGB(60,43,34)
local backing = Color3.fromRGB(163,121,80)
local used = 0

local function span(parent: Instance, a: Vector3, b: Vector3, width: number, depth: number, color: Color3)
	used += 1
	local part = pieces[used]
	if not part then
		part = Instance.new("Part")
		part.Name = "Stave"
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		pieces[used] = part
	end
	if part.Color ~= color then
		part.Color = color
		part.Material = if color == hemp then Enum.Material.Fabric else Enum.Material.Wood
	end
	part.Size = Vector3.new(width, depth, (b-a).Magnitude + .012)
	part.CFrame = CFrame.lookAt((a+b)*.5,b,Vector3.xAxis)
	if part.Parent ~= parent then part.Parent = parent end
end

function Stave.nock(grip: CFrame, pull: number): CFrame
	return grip * CFrame.new(-.115,.23,.62+.92*pull)
end

function Stave.show(parent: Instance, grip: CFrame?, pull: number, backed: boolean, slung: boolean?, blunt: boolean?)
	if not grip then
		if arrow and arrow.Parent then arrow.Parent = nil end
		if used > 0 then
			for _, piece in pieces do piece.Parent = nil end
			used = 0
		end
		return
	end
	local previous = used
	used = 0
	local cf = grip
	local function point(y: number, z: number): Vector3
		return cf * Vector3.new(0,y,z)
	end
	local seat = Stave.nock(grip,pull)
	local nock = seat.Position
	if not arrow then
		local p = (game:GetService("ReplicatedStorage") :: any).Kit.Props.arrow:Clone() :: BasePart
		p.Name = "Nocked"
		p.Anchored, p.CanQuery, p.CanCollide, p.CanTouch, p.CastShadow = true,false,false,false,false
		arrow = p
	end
	local shaft = arrow :: BasePart
	shaft.CFrame = seat * CFrame.new(0,0,-shaft.Size.Z*.5)
	if shaft.Parent ~= parent then shaft.Parent = parent end
	if blunt then
		local tip = seat*CFrame.new(0,0,-shaft.Size.Z)
		span(parent,tip.Position,tip*Vector3.new(0,0,.13),.115,.115,hemp)
	end
	if slung then
		-- Keep the loose loop low, clear of the string and the sight line.
		local a=point(-.11,0)
		for i=1,8 do
			local t=i/8
			local b=point(-.11-.96*t,.22*t*t)+grip.RightVector*.29*math.sin(math.pi*t)
			span(parent,a,b,.065,.023,hemp)
			a=b
		end
	end
	span(parent,point(-.24,0),point(.24,0),.17,.16,hide)
	for _, side in {-1,1} do
		local last = point(side*.21,0)
		for k = 1, 10 do
			local t = k/10
			local y = side*(.21 + t*(1.74-.22*pull))
			local z = (.62+.42*pull)*t*t - .08*math.sin(t*math.pi*2)
			local at = point(y,z)
			span(parent,last,at,.145-.082*t,.156-.082*t,if k%3==0 then bark else ash)
			if backed then
				local layer = cf.LookVector*(.08-.042*t)
				span(parent,last+layer,at+layer,.03,.134-.065*t,backing)
			end
			if k == 1 or k == 9 or (backed and k == 5) then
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
	for i=used+1,previous do if pieces[i].Parent then pieces[i].Parent = nil end end
end

return Stave
