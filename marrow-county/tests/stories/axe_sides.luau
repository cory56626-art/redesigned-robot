-- An axe can catch the bark on either side of the face nearest the eye.
-- Start from an uncut trunk each time so even the thinnest stays standing.
return function(P)
	local V=P.V
	local F,L=P.server("Forage"),P.server("Logging")
	local People,Build=P.server("People"),P.server("Build")
	local me=People.all[P.e.player]
	local total,count,missed=0,0,0
	local thin
	me.hand=1
	local function stand(t,angle)
		local out=t.trunk.CFrame:VectorToWorldSpace(V.new(math.cos(angle),0,math.sin(angle)))
		me.pos=t.root+out*(t.width/2+2.6)
		me.eye=me.pos+V.yAxis*5.1
		return t.root+V.yAxis*3+out:Cross(V.yAxis)*(t.width*.49)
	end
	local function swing(t,at)
		F.step(.5)
		return F.strike(me,t.trunk,at,1,true)
	end
	for _,t in L.trees do
		count+=1
		if not thin or t.width<thin.width then thin=t end
		me.slots[1]=People.tool("stoneaxe",1)
		for i=0,7 do
			local at=stand(t,i*math.pi/4)
			if not swing(t,at) or t.cut~=1 then missed+=1 end
			total+=1
			L.restore({[t.key]={0,0,0}})
		end
	end
	P.say("trees, swings, misses",count,total,missed)
	assert(count==25 and total==200 and missed==0)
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
