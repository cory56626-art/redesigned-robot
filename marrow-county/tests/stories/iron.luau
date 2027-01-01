return function(P)
	local V,e=P.V,P.e
	local People,M,F=P.server("People"),P.server("Mine"),P.server("Forage")
	local K,B,D=P.server("Kitchen"),P.server("Brain"),P.server("Director")
	local me=People.all[e.player]
	local shared=e.game:GetService("ReplicatedStorage").Shared
	local items=e:require(shared.Items,"server")
	local net=e:require(shared.Net,"server")
	D.calm=true
	for _,w in B.all do B.remove(w) end
	local friend=e:join2("Friend")
	e:say2(net.Report,"ready")
	P.run(.5)
	local mate=People.all[friend]
	local rocks,panels,near,cave={},{},0,0
	for p,s in M.seams do
		table.insert(rocks,s)
		if (p.Position-P.server("World").start.Position).Magnitude<200 then near+=1 end
		if math.abs(p.Position.X-530)<12 and math.abs(p.Position.Z+130)<12 then cave+=1 end
	end
	for p in M.panels do table.insert(panels,p) end
	P.say("seams, creek, cave, panels",#rocks,near,cave,#panels)
	assert(#rocks==10 and #panels==9 and near>=2 and cave==3)
	for _,p in panels do assert(B.clear(p.Position-p.CFrame.RightVector*3+V.yAxis*2,p.Position),"inaccessible panel "..tostring(p.Position)) end
	local feet=P.server("Footing")
	for _,kind in {"dog","fresh"} do
		local w=B.spawn(kind,if kind=="dog" then "dog_cur" else "fresh_denim",V.new(530,19,-105),-V.zAxis)
		for _,dir in {-1,1} do
			for i=1,27 do
				local nextAt=w.pos+V.zAxis*dir
				local test=feet.clear(nextAt,V.zAxis*dir,0,w.k.radius)
				assert((test-nextAt).Magnitude<.05,"clear drift")
				w.pos=nextAt
			end
		end
		B.remove(w)
	end
	local seam=rocks[1]
	for _,s in rocks do if s.rock.Position.X<0 then seam=s end end
	local rock=seam.rock
	local function hit(p,power)
		p.pos=rock.Position+V.zAxis*4
		p.eye=p.pos+V.yAxis*4
		F.step(.5)
		return F.strike(p,rock,rock.Position+V.yAxis*1.6+V.zAxis*1.6,power)
	end
	me.slots,me.hand={People.tool("pickaxe")},1
	me.counts.ore=12
	assert(not hit(me,1) and seam.left==9)
	me.counts.ore=0
	assert(not hit(me,.57))
	assert(hit(me,1) and me.counts.ore==1)
	me.counts.metal,me.counts.cord=2,1
	P.server("Bench").work(me,1,"ironpick",1)
	assert(me.slots[1].name=="ironpick" and me.counts.metal==0 and me.counts.cord==0)
	assert(hit(me,.58) and hit(me,1) and me.counts.ore==7)
	mate.hand,mate.slots=1,{People.tool("ironpick")}
	assert(hit(me,1) and not hit(mate,1) and me.counts.ore==9 and mate.counts.ore==0)
	assert(items.limit("ore",{wovenpack=1})==18 and items.limit("metal",{wovenpack=1})==12)
	for i=1,2 do
		local part=panels[i]
		for _,p in {me,mate} do
			p.pos=part.Position-part.CFrame.RightVector*3
			p.eye=p.pos+V.yAxis*2
		end
		me.slots=if i==1 then {} else {People.tool("wrench")}
		F.salvage(me,part)
		F.salvage(mate,part)
		assert(not part.Parent and mate.counts.metal==0)
	end
	assert(me.counts.metal==4)
	local page=M.describe()
	assert(page.ore[seam.id][1]==0)
	M.balance(seam,9,0)
	M.restore(page)
	assert(seam.left==0)
	D.day+=3
	me.eye=seam.rock.Position+V.yAxis*5
	F.step(6)
	assert(seam.left==0,"let the seam rest out of sight")
	me.eye,mate.eye=V.one*4000,V.one*4000
	F.step(6)
	assert(seam.left==9)
	local stove
	for _,p in P.server("Build").world:GetDescendants() do
		if p:GetAttribute("Use")=="stove" and p:GetAttribute("Gas")>0 then stove=p break end
	end
	me.pos=stove.Position
	me.counts.wood=1
	K.burner(me,stove,true,"metal")
	K.step(5.9)
	assert(not K.cook(me,stove))
	K.burner(me,stove,false)
	assert(me.counts.wood==1 and me.counts.ore==9)
	K.burner(me,stove,true,"metal")
	K.step(6.1)
	assert(K.cook(me,stove) and not K.cook(me,stove))
	assert(me.counts.ore==6 and me.counts.wood==0 and me.counts.metal==5)
	assert(not F.hand(me,"nails") and not F.hand(me,"ore") and not F.hand(me,"metal"))
	me.slots={People.tool("mallet")}
	assert(F.hand(me,"nails") and me.counts.nails==8 and me.counts.metal==4)
	P.say("iron ALL RIGHT")
end
