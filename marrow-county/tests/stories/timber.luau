return function(P)
	local e,V=P.e,P.V
	local L,F,B=P.server("Logging"),P.server("Forage"),P.server("Brain")
	local people=P.server("People")
	local me=people.all[e.player]
	P.server("Director").calm=true
	for _,w in B.all do B.remove(w) end
	local sample={}
	for _,t in L.trees do
		local n=if t.width<1.5 then 2 elseif t.width<=2.5 then 3 else 4
		assert(t.cuts==n*2)
		sample[n]=t
	end
	local old=sample[2]
	L.restore({[old.key]={3,2,0,0,0},[sample[4].key]={5,3,1,1,4}})
	assert(old.cut==3 and old.limbs==2)
	local big=sample[4]
	assert(big.day and #big.left==2 and big.left[1]+big.left[2]==5)
	me.pos=V.new(4000,5,4000)
	me.eye=me.pos
	L.regrow(4,245)
	assert(old.cut==3 and old.limbs==0 and not big.day)
	for n=2,4 do
		local t=sample[n]
		me.pos=t.root-t.way*5
		me.counts.wood=0
		local function cut(power,axe)
			return L.chop(me,t.trunk,2,true,power,axe)
		end
		local before=t.cut
		assert(not cut(.57,"axe") and t.cut==before)
		if before==0 then
			assert(cut(.58,"stoneaxe") and t.cut==1)
			assert(cut(1,"axe") and t.cut==3)
		end
		assert(L.chop(me,t.trunk,2,false))
		while t.cut<t.cuts-1 do assert(cut(1,"hatchet")) end
		local dog=B.spawn("dog","dog_cur",t.root+t.way*6,t.way)
		assert(not cut(1,"axe"))
		B.remove(dog)
		assert(cut(1,"axe") and not cut(1,"stoneaxe"))
		local sum=me.counts.wood
		for _,left in t.left do sum+=left end
		assert(#t.left==n and sum==6*n)
	end
	P.run(1.57)
	local pos=big.root+big.way*6
	local function spawn(kind,look)
		pos+=big.way*3
		return B.spawn(kind,look,pos,big.way,"still")
	end
	local dead=spawn("fresh","fresh_denim")
	local tough=spawn("crusted","crusted_pumps")
	local beast=spawn("wendigo","wendigo")
	local dog=spawn("dog","dog_cur")
	local hp=beast.hp
	P.run(.15)
	P.say("impact",dead.dead,tough.state,beast.hp,beast.state,dog.hp,dead.pos,tough.pos,B.all[dead.id]~=nil)
	assert(dead.dead and tough.state=="down")
	assert(beast.hp==hp and beast.state=="stagger")
	assert(dog.hp==dog.k.hp and not dog.dead)
	for n=2,4 do assert(#sample[n].logs==n) end
	P.say("timber ALL RIGHT")
end
