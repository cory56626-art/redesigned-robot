return function(P)
	local e,V=P.e,P.V
	local L,F,People,Brain=P.server("Logging"),P.server("Forage"),P.server("People"),P.server("Brain")
	local D,Footing=P.server("Director"),P.server("Footing")
	D.calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local n=0
	for _ in L.trees do n+=1 end
	P.say("marked",n)
	assert(n==25)
	local _,t=next(L.trees)
	local me=People.all[e.player]
	local friend=e:join2("Friend")
	e:say2(e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server").Report,"ready")
	P.run(.5)
	local mate=People.all[friend]
	local at=t.root+V.yAxis*3
	local left=t.way:Cross(V.yAxis)
	local function ready(p)
		p.pos=t.root-t.way*4
		p.eye=p.pos+V.yAxis*4
		p.slots,p.hand={People.tool("axe",1)},1
		p.counts.wood=0
	end
	-- Use the ordinary input path for the first two swings.
	local I=P.client("Interact")
	local pos=t.root-t.way*(3.1+t.width*.5)
	P.put(pos.X,pos.Z)
	ready(me)
	People.sendBag(me)
	P.run(.5)
	P.face(t.root+V.yAxis*3.5)
	P.run(.6)
	assert(I.choice and I.choice.verb=="FELL")
	P.tap("E")
	P.run(.2)
	assert(I.felling==t.trunk)
	P.click(1,.95)
	P.run(.85)
	assert(t.cut==2 and me.counts.wood==0)
	P.tap("E")
	P.run(.2)
	P.click(1,.95)
	P.run(.85)
	assert(t.cut==2 and me.counts.wood==3,"CHOP still takes limbs")
	ready(mate)
	local dir=t.trunk.CFrame:VectorToObjectSpace(t.way):Abs()
	local point=at-t.way*(t.width*.5/math.max(dir.X,dir.Z))
	local function strike(p,fell)
		F.step(.5)
		return F.strike(p,t.trunk,point,1,fell)
	end
	for _=4,t.cuts-2,2 do assert(strike(me,true),"notch") end
	assert(t.cut==t.cuts-2 and L.describe()[t.key][1]==t.cut)
	mate.pos=t.root+t.way*5
	assert(not strike(me,true),"friend in the way")
	mate.pos=t.root-t.way*4
	local dog=Brain.spawn("dog","dog_cur",t.root+t.way*6,left)
	assert(not strike(me,true),"dog in the way")
	Brain.remove(dog)
	assert(strike(me,true) and not F.strike(mate,t.trunk,point,1,true))
	assert(t.stump and not t.trunk.CanQuery and not t.trunk.CanCollide)
	local day=t.day
	local snapshot=L.describe()
	local total=0
	for i=4,#snapshot[t.key] do total+=snapshot[t.key][i] end
	assert(total==t.cuts*3-3)
	for _,radius in {.75,1.2} do
		local x=t.root+left*.25
		assert((Footing.clear(x,t.way,0,radius)-x).Magnitude<.05,"path through the gap")
	end
	assert(Brain.clear(at-left*2,at+left*2))
	P.run(1.8)
	assert(t.logs[1] and t.logs[2])
	local function split(i)
		local log=t.logs[i]
		me.pos=log.Position+left*2
		me.eye=me.pos+V.yAxis*4
		F.step(.5)
		return F.strike(me,log,log.Position+V.yAxis*(log.Size.Y/2),1)
	end
	local first=t.left[1]
	me.counts.wood=12
	assert(not split(1) and t.left[1]==first)
	me.counts.wood=10
	assert(split(1) and t.left[1]==first-2)
	local save=L.describe()
	me.pos,mate.pos=V.new(4000,5,4000),V.new(4000,5,4000)
	me.eye,mate.eye=me.pos+V.yAxis*4,mate.pos+V.yAxis*4
	assert(t.day)
	L.regrow(day+2)
	assert(t.day)
	L.regrow(day+3)
	assert(not t.day and not t.stump and t.trunk.CanCollide)
	L.restore(save)
	assert(t.day and t.left[1]==first-2 and t.left[2]>0)
	me.counts.wood=0
	local got=0
	for i=1,#t.left do
		me.counts.wood=0
		assert(split(i))
		got+=me.counts.wood
	end
	assert(got==total-2 and not next(t.logs))
	P.say("last_cut ALL RIGHT")
end
