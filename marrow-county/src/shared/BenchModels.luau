--!strict
-- Made to sit on the worn front lip of the existing bench kit. The book and
-- the bench use the same pieces. None of them can catch a ray or a sleeve.
local Fittings = require(script.Parent.Fittings)
local BenchModels = {}
local wood = Color3.fromRGB(120, 80, 48)
local cut = Color3.fromRGB(174, 132, 83)
local iron = Color3.fromRGB(74, 70, 64)
local edge = Color3.fromRGB(152, 145, 128)
local rust = Color3.fromRGB(112, 61, 37)
local black = Color3.fromRGB(31, 29, 27)
local V = Vector3.new
local up = CFrame.Angles(0, 0, math.pi/2)
local front = CFrame.Angles(0, math.pi/2, 0)

function BenchModels.seat(bench: BasePart, f: Fittings.Fitting): (CFrame, number)
	local k = bench.Size.X/3.44667
	return bench.CFrame * CFrame.new(f.x*k, -bench.Size.Y/2, (if f.id=="tray" then .055 else -.52)*k), k
end

function BenchModels.build(f: Fittings.Fitting, at: CFrame, k: number): Model
	local model = Instance.new("Model")
	model.Name = f.name
	local function piece(name: string, color: Color3, size: Vector3, pos: Vector3, turn: CFrame?, round: boolean?)
		local p = Instance.new("Part")
		p.Name, p.Color = name, color
		p.Material = if color == wood or color == cut then Enum.Material.Wood else Enum.Material.Metal
		if round then p.Shape = Enum.PartType.Cylinder end
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Size = size*k
		p.CFrame = at * CFrame.new(pos*k) * (turn or CFrame.identity)
		p.Parent = model
	end
	local function bolt(x: number, y: number, z: number)
		piece("Washer", iron, V(.024,.083,.083), V(x,y,z), up, true)
		piece("Head", edge, V(.035,.045,.045), V(x,y+.021,z), up, true)
	end
	if f.id=="tray" then
		piece("Oil pan",iron,V(1.02,.04,.46),V(0,.034,0))
		for _,s in {-1,1} do
			piece("Fold",rust,V(1.02,.09,.026),V(0,.081,.22*s))
			piece("End",rust,V(.028,.09,.42),V(.5*s,.08,0))
			bolt(.38*s,.059,-.114)
		end
		piece("Divider",edge,V(.02,.066,.42),V(.21,.08,0))
		piece("Oily rag",wood,V(.41,.044,.22),V(-.16,.073,.032),CFrame.Angles(0,.14,0))
		for i=1,3 do
			piece("Pin",edge,V(.17,.025,.025),V(.35,.068,.16-i*.055),nil,true)
		end
	elseif f.id == "guide" then
		piece("Bed", wood, V(.94,.08,.50), V(0,.04,0))
		for _, s in {-1,1} do
			-- A pair of kerfs line up across the trough.
			for _, d in {-1,1} do
				piece("Fence", cut, V(.451,.19,.074), V(.244*d,.17,.212*s))
				bolt(.38*d,.266,.212*s)
			end
		end
		for i = -3,3 do
			piece("Rule", black, V(.012,.012,if i%2==0 then .11 else .06), V(i*.1,.082,.113))
		end
	elseif f.id == "header" then
		piece("Foot", rust, V(.61,.09,.46), V(0,.045,0))
		piece("Waist", iron, V(.32,.18,.31), V(0,.17,0))
		piece("Die", iron, V(.55,.11,.39), V(0,.31,0))
		piece("Burnish", edge, V(.54,.024,.38), V(0,.374,0))
		for _, s in {-1,1} do
			bolt(.24*s,.09,-.13)
			for i=-1,1 do
				piece("Socket", black, V(.015,.083,.083), V(i*.16,.388,.09*s), up, true)
			end
		end
		piece("Shank", rust, V(.16,.04,.04), V(-.16,.46,.09), up, true)
		piece("Head", edge, V(.032,.084,.084), V(-.16,.54,.09), up, true)
	else
		piece("Foot", wood, V(.72,.11,.47), V(0,.055,0))
		piece("Plate", iron, V(.67,.36,.085), V(0,.29,.055))
		piece("Lip", rust, V(.68,.045,.105), V(0,.46,.055))
		for _,s in {-1,1} do
			piece("Brace", rust, V(.06,.25,.06), V(.29*s,.206,-.052), CFrame.Angles(.65,0,0))
			bolt(.29*s,.11,-.166)
		end
		for i=-2,2 do
			local d = .096 + i*.012
			piece("Rim", edge, V(.025,d,d), V(.119*i,.33,.008), front, true)
			piece("Bore", black, V(.018,d*.68,d*.68), V(.119*i,.33,-.009), front, true)
		end
		piece("Wire", edge, V(.28,.029,.029), V(0,.33,-.14), front, true)
	end
	return model
end

return BenchModels
