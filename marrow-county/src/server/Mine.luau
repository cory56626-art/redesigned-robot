--!strict
-- A cut into the north ridge. Only outstanding balances are saved. A
-- stripped panel is identified by its vehicle, never by its search state.
local Collection = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Build = require(script.Parent.Build)
local Footing = require(script.Parent.Footing)

type Seam = {id:string, rock:BasePart, left:number, day:number}
local Mine = {
	seams={} :: {[BasePart]:Seam}, panels={} :: {[BasePart]:string},
	taken={} :: {[string]:boolean},
}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local iron, rust = Color3.fromRGB(88,83,79), Color3.fromRGB(161,68,34)
local M = Enum.Material
local dress = Build.folders.Dress

local function outcrop(x:number,z:number)
	local base=C(x,Land.height(x,z),z)*A(0,x*.7,0)
	local rock=Build.part(dress,V(5,4.5,4.6),base*C(0,1,0),M.Rock,iron,
		{name="Ironstone",surface="stone",shape="ball"})
	Footing.block(rock.CFrame,V(4.3,4,4.2))
	rock:SetAttribute("Resource","ore")
	rock:SetAttribute("Remaining",9)
	Mine.seams[rock]={id=x.."/"..z,rock=rock,left=9,day=0}
	-- Folded red seams running right round the grey rock.
	for i=1,3 do
		local offset=i-2
		local cf=rock.CFrame*A(.13,.17,-.37)*C(0,offset*.58,0)
		Build.part(rock,V(5.19,.19+i*.09,4.95),cf,M.Slate,rust,{solid=false,shape="ball",name="Oxide"})
	end
	for i=1,5 do
		local p=Build.prop("rock1",base*A(0,i*1.26,0)*C(0,-.74,1.8),1,rock)
		p.Size=V(1.6,1.5+.8*math.sin(i),1.65)
		p.CFrame=base*A(.15,i*1.26,0)*C(0,.36,1.78)
		p.CanQuery,p.CanCollide=false,false
	end
end

local function ridge()
	local frame=C(530,19,-130)
	local function wall(x:number,z:number,w:number,d:number)
		local size=V(w,15,d)
		local cf=frame*C(x,5,z)
		Build.part(Build.folders.Shell,size,cf,M.Slate,Color3.fromRGB(55,54,52),{surface="stone",name="Drift"})
		Footing.block(cf,size)
		Nav.addBlock(cf,size)
	end
	wall(0,-16,40,8)
	for _,s in {-1,1} do
		wall(s*16,0,8,24)
		wall(s*12.75,14,14.5,6)
	end
	Build.part(Build.folders.Shell,V(40,5,37),frame*C(0,11.5,-1.5),M.Rock,iron,{surface="stone",name="Overburden"})
	-- Split shale over the lintel, rough cheeks and a ragged skyline.
	local function shale(x:number,y:number,z:number,w:number,h:number,d:number,i:number)
		local p=Build.prop("boulder1",frame)
		p.Size=V(w,h,d)
		p.CFrame=frame*C(x,y,z)*A(.14*math.sin(i),i*2.17,.18*math.cos(i))
		p.CanQuery,p.CanCollide=false,false
	end
	for i=0,12 do
		for _,s in {-1,1} do
			shale(s*20,4,-19+i*3,12,17+4*math.sin(i),12,i+s)
		end
		shale(i*3-18,4,-19,12,19,12,i)
		shale(i*3-18,14,6*math.sin(i),21,11,22,i)
	end
	for _,s in {-1,1} do
		for i=1,4 do shale(s*(7.6+i*2.8),4,16,7,17,8,i) end
	end
	for i=1,8 do shale(i*5-22,12.3,15,10,6,10,i) end
	local oak=Color3.fromRGB(82,59,41)
	for _,z in {17,10,-3} do
		local span=if z<0 then 10.8 else 5.2
		for _,s in {-1,1} do
			local cf=frame*C(s*span,4,z)*A(0,0,s*.035)
			Build.part(dress,V(.67,9,.71),cf,M.Wood,oak,{surface="wood"})
			Footing.tree(cf.Position,.48)
			Build.part(dress,V(.45,3.2,.55),frame*C(s*(span-1),7.13,z)*A(0,0,s*.77),M.Wood,oak,{surface="wood"})
		end
		Build.part(dress,V(span*2+1.6,.82,.95),frame*C(0,8.55,z),M.Wood,oak,{surface="wood"})
	end
	for i=1,13 do
		Build.part(dress,V(5,.15,.54),frame*C(0,.1,i*2-6),M.Wood,oak,{solid=false})
	end
	for _,s in {-1,1} do
		Build.part(dress,V(.15,.19,26),frame*C(s*1.72,.23,8),M.CorrodedMetal,iron,{solid=false})
	end
end

local function panel(car:BasePart)
	local size=car.Size
	-- Dunmore's sedan is parked against the west wall.
	local facing=if car.Name=="sedan1" and car.Position.X<350 then car.CFrame*A(0,math.pi,0) else car.CFrame
	local anchor=facing*C(-size.X/2-.08,1.65-size.Y/2,-size.Z*.19)
	local p=Build.part(car,V(.12,1.24,2.65),anchor*A(.04,0,.08),M.CorrodedMetal,
		Color3.fromRGB(103,83,67),{name="LoosePanel",surface="metal",solid=false})
	p.CanQuery=true
	Build.part(p,V(.1,.54,2.64),anchor*C(-.18,.8,0)*A(0,0,.61),M.Metal,
		Color3.fromRGB(164,143,115),{name="Fold",solid=false})
	p:SetAttribute("Use","salvage")
	Mine.panels[p]=string.format("%d/%d",math.round(car.Position.X),math.round(car.Position.Z))
	Collection:AddTag(p,"Use")
end

function Mine.start()
	ridge()
	for _,xy in {{-41,235},{72,246},{99,212},{493,-107},{501,-144},{569,-140},{579,-104},
		{521,-126},{539,-129},{527,-139}} do outcrop(xy[1],xy[2]) end
	for _,p in Build.world:GetDescendants() do
		if not p:IsA("BasePart") or p.Position.X<300 or p.Position.Z>110 then continue end
		if p.Name=="sedan1" or p.Name=="sedan2" or p.Name=="pickup" or p.Name=="car" or p.Name=="bus" then panel(p) end
	end
end

function Mine.strip(p:BasePart)
	local id=Mine.panels[p]
	if not id then return end
	Mine.taken[id],Mine.panels[p]=true,nil
	Collection:RemoveTag(p,"Use")
	p:Destroy()
end

function Mine.balance(s:Seam,left:number,day:number)
	s.left,s.day=left,day
	s.rock:SetAttribute("Remaining",left)
	for _,p in s.rock:GetChildren() do
		if p:IsA("BasePart") and p.Name=="Oxide" then p.Transparency=if left>0 then 0 else 1 end
	end
end

function Mine.describe()
	local deposits={}
	for _,s in Mine.seams do
		if s.left<9 then deposits[s.id]={s.left,s.day} end
	end
	return {ore=deposits,panels=table.clone(Mine.taken)}
end

function Mine.restore(data:any)
	if not data then return end
	for _,s in Mine.seams do
		local saved=data.ore and data.ore[s.id]
		if saved then Mine.balance(s,saved[1],saved[2]) end
	end
	for p,id in Mine.panels do
		if data.panels and data.panels[id] then Mine.strip(p) end
	end
end

return Mine
