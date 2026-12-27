--!strict
-- The host county owns the cut, the two lengths of wood and the day the
-- stump went in. Nothing about a client animation awards timber.
local RS = game:GetService("ReplicatedStorage")
local Land = require(RS.Shared.Land)
local Nav = require(RS.Shared.Nav)
local Net = require(RS.Shared.Net)
local Build = require(script.Parent.Build)
local People = require(script.Parent.People)
local Director = require(script.Parent.Director)
local Brain = require(script.Parent.Brain)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)

type Tree = {
	key:string, root:Vector3, way:Vector3, length:number, width:number,
	trunk:BasePart, crown:BasePart, notch:BasePart, cut:number, limbs:number,
	day:number?, left:{number}, logs:{[number]:BasePart}, stump:BasePart?,
}
local Logging = { trees={} :: {[string]:Tree} }
local standing: {[BasePart]:Tree}={}
local lengths: {[BasePart]:{tree:Tree,index:number}}={}
local up,flat=Vector3.yAxis,Vector3.new(1,0,1)
local bark,heart=Color3.fromRGB(76,62,49),Color3.fromRGB(181,139,91)
local cuts=6

local function inLane(root:Vector3, way:Vector3, length:number, point:Vector3, gap:number): boolean
	local d=(point-root)*flat
	return (d-way*math.clamp(d:Dot(way),0,length)).Magnitude < gap
end

-- Check the entire run, including the crown, before marking the bark.
local function lane(root:Vector3, way:Vector3, length:number): boolean
	for i=0,math.ceil(length/4) do
		local p=root+way*(i*4)
		local x,z=p.X,p.Z
		if Land.outside(x,z)>0 or Land.toRoad(x,z)<16 or Land.near(Land.path,x,z)<7
			or Land.near(Land.creek,x,z)<10 or Land.yard(x,z)<.98 or Nav.close(x,z,12)
			or math.abs(Land.height(x,z)-root.Y)>2.2 then return false end
	end
	for _,other in Build.woodlot do
		if other.at~=root and inLane(root,way,length,other.at,4.8) then return false end
	end
	for _,t in Logging.trees do
		if (root-t.root).Magnitude<38 or inLane(root,way,length,t.root+t.way*8,24) then return false end
	end
	return true
end

local function mark(t:Tree)
	local wide=t.trunk.Size.X
	local k=t.cut/cuts
	t.notch.Size=Vector3.new(wide*(.46+.4*k),.11+.4*k,.13+.45*k)
	local cf=CFrame.lookAt(t.root+up*2.1,t.root+up*2.1+t.way)
	t.notch.CFrame=cf*CFrame.new(0,0,wide*(.48-.12*k))*CFrame.Angles(.15,0,-.11)
	t.trunk:SetAttribute("Notch",t.cut)
	t.trunk:SetAttribute("Remaining",if t.limbs==0 then nil else 8-t.limbs)
end

function Logging.start()
	local candidates=table.clone(Build.woodlot)
	local rng=Random.new(227)
	for i=#candidates,2,-1 do
		local j=rng:NextInteger(1,i)
		candidates[i],candidates[j]=candidates[j],candidates[i]
	end
	local n=0
	for _, b in candidates do
		local root=b.at
		local width=b.trunk.Size.X
		local length=b.crown.Size.Y+3
		if width<.85 or length<18 or length>65 or root.Y<3 then continue end
		local way:Vector3?=nil
		for i=1,16 do
			local a=i*math.pi/8
			local dir=Vector3.new(math.cos(a),0,math.sin(a))
			if lane(root,dir,length) then way=dir break end
		end
		if not way then continue end
		local key=string.format("%d.%d",math.round(root.X*10),math.round(root.Z*10))
		local notch=Build.part(b.trunk,Vector3.one,CFrame.new(root),Enum.Material.Wood,heart,{name="Cut",solid=false,shape="wedge"})
		local t:Tree={key=key,root=root,way=way,length=length,width=width,trunk=b.trunk,crown=b.crown,
			notch=notch,cut=0,limbs=0,day=nil,left={},logs={},stump=nil}
		Logging.trees[key],standing[b.trunk]=t,t
		b.trunk:SetAttribute("Felling",key)
		mark(t)
		n+=1
		if n==25 then break end
	end
end

-- Bark, a lighter end grain and a dark ring just inside the cut.
local function round(name:string, cf:CFrame, length:number, width:number): BasePart
	local part=Build.part(Build.folders.Dress,Vector3.new(length,width,width),cf,Enum.Material.Wood,bark,
		{shape="cylinder",solid=false,name=name,surface="wood"})
	for _,side in {-1,1} do
		for i,ratio in {.88,.61,.54} do
			local x=side*(length/2+.005*i)
			Build.part(part,Vector3.new(.02,width*ratio,width*ratio),cf*CFrame.new(x,0,0),Enum.Material.Wood,
				if i==2 then Color3.fromRGB(143,104,71) else heart,{shape="cylinder",solid=false,name="Grain"})
		end
	end
	return part
end

local function uproot(t:Tree)
	t.trunk.CanCollide,t.trunk.CanQuery=false,false
	t.trunk:SetAttribute("Resource",nil)
	t.notch.Transparency,t.crown.Transparency=1,1
	Footing.removeTree(t.trunk.Position)
	t.stump=round("Stump",CFrame.new(t.root+up*.32)*CFrame.Angles(0,0,math.pi/2),.78,t.width)
end

local function ground(p:Vector3):Vector3
	return Vector3.new(p.X,Land.height(p.X,p.Z),p.Z)
end

local function layLogs(t:Tree)
	for i,remaining in t.left do
		if remaining<=0 or t.logs[i] then continue end
		local mid=t.root+t.way*(if i==1 then 5 else 12.4)
		local d=math.min(1.65,t.width*.8)*(if i==1 then 1 else .86)
		local a,b=ground(mid-t.way*3),ground(mid+t.way*3)
		local cf=CFrame.lookAt((a+b)*.5+up*(d*.47),b+up*(d*.47))*CFrame.Angles(0,math.pi/2,0)
		local log=round("Firewood",cf,6.35,d)
		t.logs[i]=log
		lengths[log]={tree=t,index=i}
		log.CanQuery=true
		log:SetAttribute("Resource","wood")
		log:SetAttribute("Split",true)
		log:SetAttribute("Remaining",remaining)
	end
end

-- A swing steps forward. Let the cutter stay against the back of the
-- trunk while keeping the sides and the full falling length clear.
local function threatened(t:Tree, pos:Vector3):boolean
	return (pos-t.root):Dot(t.way) >= -t.width*.5 and inLane(t.root,t.way,t.length,pos,2.6)
end

local function occupied(t:Tree):boolean
	for _,p in People.list do
		if p.alive and threatened(t,p.pos) then return true end
	end
	for _,w in Brain.all do
		if w.kind=="dog" and not w.dead and threatened(t,w.pos) then return true end
	end
	return false
end

function Logging.chop(p:People.Person, on:BasePart, amount:number, fell:boolean): boolean?
	local log=lengths[on]
	if log then
		local t,i=log.tree,log.index
		local n=People.give(p,"wood",t.left[i])
		if n<=0 then Net.Tell:FireClient(p.player,"full","wood") return false end
		t.left[i]-=n
		on:SetAttribute("Remaining",t.left[i])
		Net.Tell:FireClient(p.player,"took","wood",n)
		if t.left[i]==0 then
			t.logs[i],lengths[on]=nil,nil
			on:Destroy()
		end
		return true
	end
	local t=standing[on]
	if not t then return nil end
	if t.day then return false end
	if not fell then
		local n=math.min(8-t.limbs,amount)
		if n==0 then Net.Tell:FireClient(p.player,"note","No loose limbs left.") return false end
		local got=People.give(p,"wood",n)
		if got==0 then Net.Tell:FireClient(p.player,"full","wood") return false end
		t.limbs+=got
		mark(t)
		Net.Tell:FireClient(p.player,"took","wood",got)
		return true
	end
	if t.cut+1<cuts then
		t.cut+=1
		mark(t)
		return true
	end
	if occupied(t) then
		Net.Tell:FireClient(p.player,"note","Clear the far side of the tree. Watch for dogs.")
		return false
	end
	-- Commit before effects. A second swing can no longer reach this trunk.
	local wood=12-t.limbs
	t.day,t.left=Director.day,{math.ceil(wood/2),math.floor(wood/2)}
	uproot(t)
	Net.Tell:FireAllClients("timber",t.crown,t.root,t.way,t.length)
	task.delay(1.35,function()
		if not t.day then return end
		layLogs(t)
		Noise.emit(t.root+t.way*7,109,.92,nil,"item")
	end)
	return true
end

function Logging.describe(): {[string]:any}
	local out={}
	for key,t in Logging.trees do
		if t.day or t.cut>0 or t.limbs>0 then
			out[key]={t.cut,t.limbs,t.day or 0,t.left[1] or 0,t.left[2] or 0}
		end
	end
	return out
end

function Logging.restore(saved:{[string]:any}?)
	for key,v in saved or {} do
		local t=Logging.trees[key]
		if not t or t.day or type(v)~="table" then continue end
		t.cut,t.limbs=v[1],v[2]
		mark(t)
		if v[3]>0 then
			t.day,t.left=v[3],{v[4],v[5]}
			uproot(t)
			layLogs(t)
		end
	end
end

local function unseen(t:Tree):boolean
	for _,p in People.list do
		local d=t.root-p.eye
		if p.alive and (d.Magnitude<100 or (d.Magnitude<450 and d.Unit:Dot(p.root.CFrame.LookVector)>0)) then return false end
	end
	for _,w in Brain.all do if not w.dead and (w.pos-t.root).Magnitude<5 then return false end end
	return true
end

function Logging.regrow(day:number)
	for _,t in Logging.trees do
		if not t.day or day-t.day<3 or not unseen(t) then continue end
		if t.stump then t.stump:Destroy() t.stump=nil end
		for _,log in t.logs do lengths[log]=nil log:Destroy() end
		table.clear(t.logs)
		t.day,t.left,t.cut,t.limbs=nil,{},0,0
		Footing.tree(t.trunk.Position,t.width*.5)
		t.trunk.CanCollide,t.trunk.CanQuery=true,true
		t.trunk:SetAttribute("Resource","wood")
		t.notch.Transparency,t.crown.Transparency=0,0
		mark(t)
	end
end
return Logging
