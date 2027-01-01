--!strict
-- Keep a find identifiable in the hand, in the notebook and on the floor.
-- The Hedger uses the pump gun's grip animation under a patched, cord-bound
-- exterior. All additions are local to the mesh and have no collision.
local Guns = require(script.Parent.Guns)
local Look = {}
local rust = Color3.fromRGB(151,99,65)
local hemp = Color3.fromRGB(166,139,96)
local steel = Color3.fromRGB(82,79,71)
local V,C,A = Vector3.new,CFrame.new,CFrame.Angles

export type Trim = {part: BasePart, at: CFrame, loose: boolean, id: string?} -- (id: which part it's a bit of, if it's been bolted on)

function Look.finish(p: BasePart, name: string)
	local gun = Guns.all[name]
	if gun and gun.fault then
		p.Color=if gun.fault=="parts" then Color3.fromRGB(121,77,52) else rust
	elseif name=="hedger" then
		p.Color=Color3.fromRGB(171,148,113)
	elseif name=="blunts" or name=="mechanism" then
		p.Color=Color3.fromRGB(184,137,85)
	elseif name=="cloth" then
		p.Color=Color3.fromRGB(96,117,133)
	elseif name=="quiver" then
		p.Size *= V(.54,.89,.65)
		p.Color=Color3.fromRGB(141,156,132)
	end
end

function Look.trim(on: BasePart, name: string, center: Vector3): {Trim}
	local out: {Trim} = {}
	if name~="hedger" then return out end
	local function piece(size: Vector3, at: CFrame, color: Color3, material: Enum.Material, round: boolean?)
		local p=Instance.new("Part")
		p.Name="Hedger"
		p.Anchored,p.CanTouch,p.CanCollide,p.CanQuery,p.CastShadow=true,false,false,false,false
		if round then p.Shape=Enum.PartType.Cylinder end
		p.Size,p.Color,p.Material=size,color,material
		local rel=C(-center)*at
		p.CFrame=on.CFrame*rel
		p.Parent=on
		table.insert(out,{part=p,at=rel,loose=false})
	end
	for _,side in {-1,1} do
		piece(V(.028,.138,.33),C(.069*side,.121,-.245)*A(.05,0,0),rust,Enum.Material.CorrodedMetal)
		for _,z in {-.12,-.37} do
			piece(V(.023,.039,.039),C(.084*side,.12,z),steel,Enum.Material.Metal,true)
		end
	end
	for i=1,5 do
		piece(V(.056,.115,.115),C(0,.176,-1.85-i*.054)*A(0,math.pi*.5,.055),
			if i==2 or i==5 then steel else hemp,Enum.Material.Fabric,true)
	end
	return out
end

return Look
