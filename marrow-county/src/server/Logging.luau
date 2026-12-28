--!strict
-- The host county owns the cut, the lengths of wood and the day the
-- stump went in. Nothing about a client animation awards timber.
local CollectionService = game:GetService("CollectionService")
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
	trunk:BasePart, crown:BasePart, notch:BasePart, cut:number, limbs:number, cuts:number, fresh:number,
	day:number?, left:{number}, logs:{[number]:BasePart}, stump:BasePart?,
}
local Logging = { trees={} :: {[string]:Tree} }
local standing: {[BasePart]:Tree}={}
local lengths: {[BasePart]:{tree:Tree,index:number}}={}
local up,flat=Vector3.yAxis,Vector3.new(1,0,1)
local bark,heart=Color3.fromRGB(76,62,49),Color3.fromRGB(181,139,91)
local clock=0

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
	local k=t.cut/t.cuts
	t.notch.Size=Vector3.new(wide*(.46+.4*k),.11+.4*k,.13+.45*k)
	local cf=CFrame.lookAt(t.root+up*2.1,t.root+up*2.1+t.way)
	t.notch.CFrame=cf*CFrame.new(0,0,wide*(.48-.12*k))*CFrame.Angles(.15,0,-.11)
	t.trunk:SetAttribute("Cuts",t.cuts)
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
			notch=notch,cut=0,limbs=0,fresh=0,cuts=if width<1.5 then 4 elseif width<=2.5 then 6 else 8,day=nil,left={},logs={},stump=nil}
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
		local spacing=math.min(7.4,(t.length-1.3)/#t.left)
		local mid=t.root+t.way*(1.3+(i-.5)*spacing)
		local d=math.min(1.65,t.width*.8)*(if i==1 then 1 else .86)
		local a,b=ground(mid-t.way*(spacing*.43)),ground(mid+t.way*(spacing*.43))
		local cf=CFrame.lookAt((a+b)*.5+up*(d*.47),b+up*(d*.47))*CFrame.Angles(0,math.pi/2,0)
		local log=round("Firewood",cf,spacing*.86,d)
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

local function aside(t: Tree, at: Vector3): Vector3
	local side=t.way:Cross(up)
	return if side:Dot(at-t.root)<0 then -side else side
end

-- Impact is sampled once, at landing, even when nobody is watching.
local function land(t:Tree)
	if not t.day then return end
	layLogs(t)
	for _,p in People.list do
		if p.alive and threatened(t,p.pos) then
			Net.Tell:FireClient(p.player,"timberPush",aside(t,p.pos))
		end
	end
	for _,w in Brain.all do
		if w.dead or not threatened(t,w.pos) then continue end
		if w.k.tame then
			w.slide+=aside(t,w.pos)*25
		elseif w.kind=="wendigo" or w.k.hp>=180 then
			Brain.topple(w,t.way)
		else
			local push=t.way*12
			local fate=Brain.struck(w,"chest",w.hp+50,push,100,nil,"timber")
			Net.Tell:FireAllClients("struck",w.id,"chest",push,1.2,fate,false,nil)
		end
	end
	for i=1,3 do
		local pos=ground(t.root+t.way*(2+i*3)+t.way:Cross(up)*(if i==2 then 2 else -2))
		local stick=Build.prop("stick",CFrame.new(pos)*CFrame.Angles(0,2.3*i,0),1,Build.folders.Items)
		stick.CanQuery,stick.CanCollide=true,false
		stick:SetAttribute("Use","gather")
		stick:SetAttribute("Item","stick")
		stick:SetAttribute("Count",1)
		CollectionService:AddTag(stick,"Use")
	end
	Noise.emit(t.root+t.way*7,109,.92,nil,"item")
end

function Logging.chop(p:People.Person, on:BasePart, amount:number, fell:boolean, power:number?, axe:string?): boolean?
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
		t.fresh=clock+240
		mark(t)
		Net.Tell:FireClient(p.player,"took","wood",got)
		return true
	end
	if (power or 1)<.58 then
		Net.Tell:FireClient(p.player,"bluntCut",t.root)
		return false
	end
	local depth=if axe=="axe" then 2 else 1
	if t.cut+depth<t.cuts then
		t.cut+=depth
		mark(t)
		return true
	end
	if occupied(t) then
		Net.Tell:FireClient(p.player,"note","Clear the far side of the tree. Watch for dogs.")
		return false
	end
	-- Commit before effects. A second swing can no longer reach this trunk.
	local logs=t.cuts//2
	local wood=6*logs-t.limbs
	t.day,t.left=Director.day,{}
	for i=1,logs do
		t.left[i]=wood//logs + (if i<=wood%logs then 1 else 0)
	end
	uproot(t)
	Net.Tell:FireAllClients("timber",t.crown,t.root,t.way,t.length)
	task.delay(1.65,land,t)
	return true
end

function Logging.describe(): {[string]:any}
	local out={}
	for key,t in Logging.trees do
		if t.day or t.cut>0 or t.limbs>0 then
			out[key]={t.cut,t.limbs,t.day or 0,table.unpack(t.left)}
		end
	end
	return out
end

function Logging.restore(saved:{[string]:any}?)
	for key,v in saved or {} do
		local t=Logging.trees[key]
		if not t or t.day or type(v)~="table" then continue end
		-- v77 kept two log balances at indices 4 and 5. Preserve both,
		-- including zeroes. Standing cuts never trigger a fall on load.
		t.cut,t.limbs=math.min(t.cuts-1,v[1]),v[2]
		t.fresh=clock+240
		mark(t)
		if v[3]>0 then
			t.day,t.left=v[3],{table.unpack(v,4)}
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

function Logging.regrow(day:number, now:number?)
	clock=now or clock
	for _,t in Logging.trees do
		if not t.day and t.limbs>0 and clock>=t.fresh and People.clear(t.root)>40 then
			t.limbs=0
			mark(t)
		end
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
