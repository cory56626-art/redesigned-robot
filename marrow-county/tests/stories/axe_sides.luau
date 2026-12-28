-- Every tree in the county can be cut, from whichever side you stand, where you can see it. An axe can catch the bark on
-- either side of the face nearest the eye.
return function(P)
	local V=P.V
	local F,L=P.server("Forage"),P.server("Logging")
	local People,Build=P.server("People"),P.server("Build")
	local me=People.all[P.e.player]
	local total,count,missed,apart=0,0,0,0
	local thin
	local kinds={}
	me.hand=1
	local function stand(t,angle)
		local out=t.trunk.CFrame:VectorToWorldSpace(V.new(math.cos(angle),0,math.sin(angle)))
		me.pos=t.root+out*(t.width/2+2.6)
		me.eye=me.pos+V.yAxis*5.1
		return t.root+V.yAxis*3+out:Cross(V.yAxis)*(t.width*.49)
	end
	local function swing(t,at)
		F.step(.5)
		return F.strike(me,t.trunk,at,1)
	end
	-- (the visible trunk, and the solid one inside it)
	local Trunks=P.e:require(P.e.game:GetService("ReplicatedStorage").Shared.Trunks,"server")
	for _,b in Build.woodlot do
		local w=Trunks[b.crown.Name]
		assert(w,b.crown.Name.." has no trunk")
		local k=b.k
		local foot=b.crown.CFrame*V.new(w.x*k,-b.crown.Size.Y/2,w.z*k)
		apart=math.max(apart,((foot-b.trunk.Position)*V.new(1,0,1)).Magnitude)
		kinds[b.crown.Name]=(kinds[b.crown.Name] or 0)+1
	end
	P.say("kinds",kinds,"furthest apart",apart)
	assert(apart<.1,"the solid part is where the trunk is")
	for _,t in L.trees do
		count+=1
		if t.width>1 and (not thin or t.width<thin.width) then thin=t end
		me.slots[1]=People.tool("stoneaxe",1)
		if count%8~=0 then continue end
		for i=0,7 do
			local at=stand(t,i*math.pi/4)
			local before=t.cut
			if not swing(t,at) or t.cut~=before+1 then missed+=1 end
			total+=1
			L.restore({[t.key]={0,0,0}})
		end
	end
	P.say("trees, swings, misses",count,total,missed)
	assert(count==#Build.woodlot and count>1000)
	-- (a neighbour in the way, or a fence, stops an axe, and should)
	assert(missed<total*.02,"most of them can be got at from every side")
	for _,t in L.trees do
		if t.width<1.3 or t.width>1.6 then continue end
		local clear=true
		for _,o in L.trees do if o~=t and (o.root-t.root).Magnitude<14 then clear=false break end end
		if clear then
			me.slots[1]=People.tool("stoneaxe",1)
			clear=swing(t,stand(t,0))
			L.restore({[t.key]={0,0,0}})
		end
		if clear then thin=t break end
	end
	local at=stand(thin,0)
	local wear=me.slots[1].wear
	for _,folder in {Build.folders.Shell,Build.folders.Trunks} do
		local wall=folder==Build.folders.Shell
		local obstacle=Build.part(folder,V.new(if wall then 7 else 1.5,9,1.5),
			P.CF.lookAt((me.pos+thin.root)*.5,thin.root),thin.trunk.Material,thin.trunk.Color,
			{name=if wall then "Wall" else "Trunk"})
		assert(not swing(thin,at),obstacle.Name.." must stop the axe")
		obstacle:Destroy()
	end
	me.eye+=V.yAxis*6
	assert(not swing(thin,at),"out of reach")
	me.eye-=V.yAxis*6
	assert(not swing(thin,at+V.zAxis*2),"outside the bark")
	assert(me.slots[1].wear==wear and thin.cut==0)
	assert(swing(thin,at) and thin.cut==1,"clear again")
	P.say("axe_sides ALL RIGHT")
end
