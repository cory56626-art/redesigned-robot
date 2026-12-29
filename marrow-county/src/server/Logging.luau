--!strict
-- The host county owns the cut, the lengths of wood and the day the
-- stump went in. Nothing about a client animation awards timber.
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Land = require(RS.Shared.Land)
local Nav = require(RS.Shared.Nav)
local Net = require(RS.Shared.Net)
local Trunks = require(RS.Shared.Trunks)
local Build = require(script.Parent.Build)
local People = require(script.Parent.People)
local Director = require(script.Parent.Director)
local Brain = require(script.Parent.Brain)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)

type Notch = { part:BasePart, gap:BasePart, dir:Vector3, y:number, deep:number }
export type Tree = {
	key:string, root:Vector3, way:Vector3, length:number, width:number, r:number, wood:Trunks.Trunk, k:number,
	trunk:BasePart, crown:BasePart, notches:{Notch}, cut:number, limbs:number, cuts:number, fresh:number,
	day:number?, left:{number}, logs:{[number]:BasePart}, sticks:{BasePart}, stump:BasePart?,
}
-- touched: the ones anybody's put an axe to, which is all there is to remember
local Logging = { trees={} :: {[string]:Tree}, touched={} :: {[Tree]:boolean} }
-- (for whatever's up it: an axe has gone in, and by whose hand; and it's going over)
Logging.chopped=nil :: ((Tree,People.Person)->())?
Logging.felled=nil :: ((Tree,People.Person)->())?
local standing: {[BasePart]:Tree}={}
local lengths: {[BasePart]:{tree:Tree,index:number}}={}
local up,flat=Vector3.yAxis,Vector3.new(1,0,1)
local bark,heart=Color3.fromRGB(76,62,49),Color3.fromRGB(181,139,91)
local clock=0

local function inLane(root:Vector3, way:Vector3, length:number, point:Vector3, gap:number): boolean
	local d=(point-root)*flat
	return (d-way*math.clamp(d:Dot(way),0,length)).Magnitude < gap
end

local function threatened(t:Tree, pos:Vector3):boolean
	return (pos-t.root):Dot(t.way) >= -t.width*.5 and inLane(t.root,t.way,t.length,pos,2.6)
end

-- How far it could come down that way before it met a house, or the edge of everything
local function run(root:Vector3, way:Vector3, length:number):number
	for d=3,length,3 do
		local p=root+way*d
		if Land.outside(p.X,p.Z)>0 or Nav.close(p.X,p.Z,3.5) then return d-3 end
	end
	return length
end

-- Which way it goes: away from whoever's cutting it, or as near to that as there's room for. Nobody has to walk round it first.
local function choose(t:Tree, from:Vector3)
	local d=(t.root-from)*flat
	local away=if d.Magnitude>.05 then d.Unit else t.way
	local best=1e9
	for i=0,23 do
		local turn=(i+1)//2 -- fifteen degrees at a time, one side and then the other
		local a=turn*math.pi/12*(if i%2==0 then 1 else -1)
		local way=CFrame.fromAxisAngle(up,a):VectorToWorldSpace(away)
		local short=t.length-run(t.root,way,t.length)
		local cost=turn+(if turn>6 then 8*(turn-6) else 0)+(if short>0 then 30+short else 0)
		if cost>=best then continue end
		for _,p in People.list do
			if p.alive and (p.pos-from).Magnitude>1 and inLane(t.root,way,t.length,p.pos,3.4) then cost+=4 end
		end
		for _,w in Brain.all do
			if w.k.tame and not w.dead and inLane(t.root,way,t.length,w.pos,3.4) then cost+=2 end
		end
		local mid=t.root+way*12
		if Land.height(mid.X,mid.Z)<Land.WATER+.4 then cost+=3 end -- (the logs would be at the bottom of it)
		if cost<best then best,t.way=cost,way end
	end
end

-- One cut on each side anybody's been at, wider and taller where they've been at it most: an oval of pale wood lying on the
-- bark, and the dark of the cut itself along the middle of it.
local function carve(t:Tree, n:Notch)
	local w,k=t.wood,t.k
	local much=math.clamp(n.deep/t.cuts,0,1)
	local foot=t.crown.CFrame*CFrame.new(0,-t.crown.Size.Y/2,0)
	-- whichever of its sides is nearest to where you're hitting it
	local d=foot:VectorToObjectSpace(n.dir)
	local a=math.atan2(d.Z,d.X)
	if w.facet then
		local step=math.pi*2/7
		a=w.facet+math.round((a-w.facet)/step)*step
	end
	local out=Vector3.new(math.cos(a),0,math.sin(a))
	local function on(y:number):Vector3 -- the bark, that many studs up
		local h=y/k-2
		return foot*(Vector3.new(w.x+w.lx*h,y/k,w.z+w.lz*h)*k+out*((w.r-w.thin*h)*k*.901))
	end
	local at,tall=on(n.y),(on(n.y+1)-on(n.y)).Unit
	local face=foot:VectorToWorldSpace(out)
	local right=tall:Cross(face).Unit
	local cf=CFrame.fromMatrix(at,right,tall,right:Cross(tall))*CFrame.Angles(0,0,.08)
	local half=w.r*k*.434
	n.part.Size=Vector3.new(half*(1.3+.65*much),.3+.8*much,.16)
	n.part.CFrame=cf
	n.gap.Size=Vector3.new(half*(1.1+.7*much),.08+.34*much,.2)
	n.gap.CFrame=cf
end

local function egg(parent:Instance, color:Color3, name:string):BasePart
	local part=Build.part(parent,Vector3.one,CFrame.identity,Enum.Material.Wood,color,{name=name,solid=false,shadow=false})
	local mesh=Instance.new("SpecialMesh")
	mesh.MeshType=Enum.MeshType.Sphere
	mesh.Parent=part
	return part
end

local function mark(t:Tree, at:Vector3?, deep:number?)
	t.trunk:SetAttribute("Notch",t.cut)
	if t.cut<=0 then
		for _,n in t.notches do n.part:Destroy() end
		table.clear(t.notches)
		return
	end
	local mid=t.root
	if at then -- (they don't grow straight, so where the middle of it is depends on how high you hit it)
		local h=(at.Y-t.root.Y)/t.k-2
		mid+=t.crown.CFrame:VectorToWorldSpace(Vector3.new(t.wood.lx*h,0,t.wood.lz*h)*t.k)
	end
	local d=if at then (at-mid)*flat else -t.way
	local dir=if d.Magnitude>.05 then d.Unit else -t.way
	local it:Notch?=nil
	for _,n in t.notches do
		if n.dir:Dot(dir)>(if #t.notches>=3 then -1 else .45) and (not it or n.dir:Dot(dir)>it.dir:Dot(dir)) then it=n end
	end
	if not it then
		local part=egg(t.trunk,heart,"Cut")
		it={part=part,gap=egg(part,Color3.fromRGB(52,38,28),"Kerf"),
			dir=dir,y=math.clamp(if at then at.Y-t.root.Y else 2.6,1.8,3.4),deep=0}
		table.insert(t.notches,it)
	end
	local n=it :: Notch
	n.deep+=deep or t.cut
	carve(t,n)
end

function Logging.start()
	for _, b in Build.woodlot do
		local root=b.at
		local width=b.trunk.Size.X
		local wood=Trunks[b.crown.Name]
		local key=string.format("%d.%d",math.round(root.X*10),math.round(root.Z*10))
		local t:Tree={key=key,root=root,way=Vector3.xAxis,length=b.crown.Size.Y+3,width=width,r=wood.r*b.k,wood=wood,k=b.k,trunk=b.trunk,crown=b.crown,notches={},
			cut=0,limbs=0,fresh=0,cuts=if width<.85 then 3 elseif width<1.5 then 4 elseif width<=2.5 then 6 else 8,day=nil,left={},logs={},sticks={},stump=nil}
		Logging.trees[key],standing[b.trunk]=t,t
		b.trunk:SetAttribute("Cuts",t.cuts)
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
	t.crown.Transparency=1
	for _,n in t.notches do n.part:Destroy() end
	table.clear(t.notches)
	Footing.removeTree(t.trunk.Position)
	t.stump=round("Stump",CFrame.new(t.root+up*.32)*CFrame.Angles(0,0,math.pi/2),.78,t.r*2.1)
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
		if w.dead or w.aloft or not threatened(t,w.pos) then continue end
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
		table.insert(t.sticks,stick)
	end
	Noise.emit(t.root+t.way*7,109,.92,nil,"item")
end

-- One swing at a tree, or at a length of one that's down. deep: how far into it that axe goes with your weight behind it
function Logging.chop(p:People.Person, on:BasePart, deep:number, at:Vector3?): boolean?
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
	t.cut=math.min(t.cut+deep,t.cuts)
	Logging.touched[t]=true
	-- half of what's in it comes away as you go; the rest is in the lengths, and so is anything you'd no room for
	local logs=t.cuts//2
	local all=6*logs
	local owed=math.floor(all/2*t.cut/t.cuts)-t.limbs
	local got=if owed>0 then People.give(p,"wood",owed) else 0
	if got>0 then
		t.limbs+=got
		Net.Tell:FireClient(p.player,"took","wood",got)
	end
	if t.cut<t.cuts then
		mark(t,at,deep)
		if Logging.chopped then Logging.chopped(t,p) end
		return true
	end
	-- Commit before effects. A second swing can no longer reach this trunk.
	choose(t,p.pos)
	People.learn(p,"woods",10)
	local wood=all-t.limbs
	t.day,t.left=Director.day,{}
	for i=1,logs do
		t.left[i]=wood//logs + (if i<=wood%logs then 1 else 0)
	end
	uproot(t)
	Net.Tell:FireAllClients("timber",t.crown,t.root,t.way,t.length)
	if Logging.felled then Logging.felled(t,p) end
	task.delay(1.65,land,t)
	return true
end

function Logging.describe(): {[string]:any}
	local out={}
	for t in Logging.touched do
		if t.day or t.cut>0 or t.limbs>0 then
			-- (once it's down there's no cut left to speak of, and that's where the way it fell goes, in hundredths, below nothing)
			local turn=math.atan2(t.way.X,t.way.Z)%(math.pi*2)
			out[t.key]={if t.day then -1-math.round(turn*100) else t.cut,t.limbs,t.day or 0,table.unpack(t.left)}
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
		local cut:number=tonumber(v[1] :: any) or 0
		t.cut,t.limbs=math.clamp(cut,0,t.cuts-.5),v[2]
		t.fresh=clock+240
		Logging.touched[t]=true
		if v[3]<=0 then
			mark(t)
		else
			if cut<0 then
				local a=(-1-cut)/100
				t.way=Vector3.new(math.sin(a),0,math.cos(a))
			else -- from before they could fall any way but one
				choose(t,t.root-Vector3.xAxis)
			end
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
	for t in Logging.touched do
		if not t.day and t.cut==0 and t.limbs>0 and clock>=t.fresh and People.clear(t.root)>40 then
			t.limbs=0
		end
		if not t.day or day-t.day<3 or not unseen(t) then continue end
		if t.stump then t.stump:Destroy() t.stump=nil end
		for _,log in t.logs do lengths[log]=nil log:Destroy() end
		table.clear(t.logs)
		for _,stick in t.sticks do stick:Destroy() end
		table.clear(t.sticks)
		Logging.touched[t]=nil
		t.day,t.left,t.cut,t.limbs=nil,{},0,0
		Footing.tree(t.trunk.Position,t.width*.5)
		t.trunk.CanCollide,t.trunk.CanQuery=true,true
		t.trunk:SetAttribute("Resource","wood")
		t.crown.Transparency=0
		mark(t)
	end
end
return Logging
