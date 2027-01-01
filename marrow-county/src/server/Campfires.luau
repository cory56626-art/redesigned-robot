--!strict
-- A ring of stones belongs to its builder. Anybody beside it can cook,
-- feed it, or put it out before a passing shape turns its head.
local Collection=game:GetService("CollectionService")
local Shared=game:GetService("ReplicatedStorage").Shared
local Land=require(Shared.Land)
local Nav=require(Shared.Nav)
local Net=require(Shared.Net)
local Build=require(script.Parent.Build)
local Brain=require(script.Parent.Brain)
local Footing=require(script.Parent.Footing)
local Noise=require(script.Parent.Noise)
local People=require(script.Parent.People)
local Kitchen=require(script.Parent.Kitchen)

type Ring={
	pit:BasePart, left:number, flame:Fire, lamp:PointLight, smoke:Smoke,
	clear:()->(), light:Brain.Light,
}
local Campfires={owned={} :: {[Player]:Ring}}
local rings:{[BasePart]:Ring}={}
local up=Vector3.yAxis
local palette=Color3.fromRGB(255,158,74)
local ground=RaycastParams.new()
ground.FilterType=Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances={workspace.Terrain,Build.world}

-- Check the whole ring against the rendered surface. Overhangs, bridges
-- and porches fail the same check as a roof.
local function site(p:People.Person):CFrame?
	if p.cell>0 or p.bed or p.caught or p.down or not p.alive then return nil end
	local forward=p.root.CFrame.LookVector*Vector3.new(1,0,1)
	if forward.Magnitude<.1 then return nil end
	local center=p.pos+forward.Unit*4.4
	if Nav.close(center.X,center.Z,4) or Land.outside(center.X,center.Z)>0 then return nil end
	for pit in rings do if (pit.Position-center).Magnitude<5 then return nil end end
	for _,mate in People.list do if mate~=p and (mate.pos-center).Magnitude<2.5 then return nil end end
	local at,normal=Vector3.zero,up
	for i=0,8 do
		local a=i*math.pi/4
		local offset=if i==0 then Vector3.zero else Vector3.new(math.cos(a),0,math.sin(a))*1.9
		local q=center+offset
		if Land.toRoad(q.X,q.Z)<8 or Land.near(Land.path,q.X,q.Z)<3 then return nil end
		local hit=workspace:Raycast(q+up*30,-up*36,ground)
		if not hit or hit.Instance~=workspace.Terrain or hit.Normal.Y<.94 or hit.Position.Y<Land.WATER+.4
			or hit.Material==Enum.Material.Water or hit.Material==Enum.Material.Asphalt or hit.Material==Enum.Material.Cobblestone then return nil end
		if i==0 then
			at,normal=hit.Position,hit.Normal
			if math.abs(at.Y-p.pos.Y)>1.6 or not Brain.clear(p.eye,at+up) then return nil end
		elseif math.abs((hit.Position-at):Dot(normal))>.42 then return nil end
	end
	local right=normal:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(at-normal*.045,right,normal,right:Cross(normal))
end

local function burn(r:Ring,seconds:number)
	local lit=seconds>0
	r.left=seconds
	r.flame.Enabled,r.smoke.Enabled,r.lamp.Enabled=lit,lit,lit
	r.pit:SetAttribute("Seconds",math.ceil(seconds))
	r.pit:SetAttribute("Gas",if lit then 1 else 0)
	if not lit then
		r.light.out=true
		Kitchen.stop(r.pit)
	end
end

function Campfires.leave(player:Player)
	local r=Campfires.owned[player]
	if not r then return end
	burn(r,0)
	r.clear()
	rings[r.pit],Campfires.owned[player]=nil,nil
	Collection:RemoveTag(r.pit,"Use")
	Collection:RemoveTag(r.pit,"Heat")
	Collection:RemoveTag(r.pit,"Campfire")
	r.pit:Destroy()
end

-- Called only after the server has priced the job and checked the bag.
function Campfires.build(p:People.Person):boolean
	local old=Campfires.owned[p.player]
	if old and old.left>0 then
		Net.Tell:FireClient(p.player,"note","Put your other fire out first.")
		return false
	end
	local cf=site(p)
	if not cf then
		Net.Tell:FireClient(p.player,"note","Face open, level ground away from roads and buildings.")
		return false
	end
	if old then Campfires.leave(p.player) end
	local pit=Build.prop("campfire",cf)
	pit.CanQuery,pit.CanCollide=true,false
	pit:SetAttribute("Use","campfire")
	pit:SetAttribute("Surface","stone")
	local flame=Instance.new("Fire")
	flame.Color,flame.SecondaryColor=palette,Color3.fromRGB(203,63,22)
	flame.Heat,flame.Size,flame.Parent=3,3.1,pit
	local smoke=Instance.new("Smoke")
	smoke.Size,smoke.Opacity,smoke.RiseVelocity=2.2,.085,3.8
	smoke.Color,smoke.Parent=Color3.fromRGB(117,111,104),pit
	local lamp=Instance.new("PointLight")
	lamp.Range,lamp.Color,lamp.Brightness,lamp.Shadows=17,palette,1.6,true
	lamp.Parent=pit
	local r:Ring={pit=pit,left=0,flame=flame,smoke=smoke,lamp=lamp,
		clear=Footing.block(cf*CFrame.new(0,1.6,0),Vector3.new(3.6,3.2,3.6)),
		light={at=pit.Position,by=nil,held=false,out=true}}
	Campfires.owned[p.player],rings[pit]=r,r
	burn(r,240)
	Collection:AddTag(pit,"Heat")
	Collection:AddTag(pit,"Use")
	Collection:AddTag(pit,"Campfire")
	return true
end

function Campfires.tend(p:People.Person,pit:BasePart,action:string)
	local r=rings[pit]
	if not r or not p.alive or p.down or p.caught or (p.pos-pit.Position).Magnitude>8
		or not Brain.clear(p.eye,pit.Position+up*.4) then return end
	if action=="out" then burn(r,0)
	elseif action=="feed" then
		if r.left>300 then Net.Tell:FireClient(p.player,"note","There's no room for another log yet.") return end
		if not People.use(p,"wood",1,true) then Net.Tell:FireClient(p.player,"note","Need one wood.") return end
		burn(r,r.left+60)
	end
end

local check=0
function Campfires.step(dt:number)
	check-=dt
	local night=People.dark>.35
	for pit,r in rings do
		if r.left<=0 then continue end
		local old=r.left
		r.left=math.max(0,r.left-dt*(if Noise.drops>.01 then 2 else 1))
		if r.left==0 then burn(r,0) continue end
		if math.ceil(old)~=math.ceil(r.left) then pit:SetAttribute("Seconds",math.ceil(r.left)) end
		if not night then r.light.out=true end
		if check>0 then continue end
		for _,p in People.list do
			if p.alive and (p.pos-pit.Position).Magnitude<=10 and Brain.clear(p.eye,pit.Position+up) then
				p.cold=math.max(0,p.cold-.032)
				p.wet=math.max(0,p.wet-.04)
			end
		end
		if night then
			if r.light.out then r.light={at=pit.Position,held=false,by=nil,out=false} end
			for _,w in Brain.all do
				if not w.k.tame and (w.pos-pit.Position).Magnitude<=60 then Brain.show(w,r.light,60) end
			end
		end
	end
	if check<=0 then check=1 end
end

return Campfires
