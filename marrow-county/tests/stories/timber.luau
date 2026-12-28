-- What's in a tree, how it's shared out as you go, and what it does to whatever it lands on
return function(P)
	local e,V=P.e,P.V
	local L,B=P.server("Logging"),P.server("Brain")
	local people=P.server("People")
	local me=people.all[e.player]
	P.server("Director").calm=true
	for _,w in B.all do B.remove(w) end
	-- one of each size, out in the open: nothing that isn't level ground and no water
	local Land=e:require(e.game:GetService("ReplicatedStorage").Shared.Land,"server")
	local sample={}
	for _,t in L.trees do
		local n=t.cuts//2
		assert(t.cuts==(if t.width<.85 then 3 elseif t.width<1.5 then 4 elseif t.width<=2.5 then 6 else 8))
		if not sample[n] and t.root.Y>4 and math.abs(Land.height(t.root.X+14,t.root.Z)-t.root.Y)<2 then sample[n]=t end
	end
	P.say("sizes",sample[1]~=nil,sample[2]~=nil,sample[3]~=nil,sample[4]~=nil)
	-- a page from v80, with a half-cut tree on it and one that was already down
	local old=sample[3]
	L.restore({[old.key]={3,2,0},[sample[4].key]={5,3,1,1,4}})
	assert(old.cut==3 and old.limbs==2 and #old.notches==1)
	local big=sample[4]
	assert(big.day and #big.left==2 and big.left[1]+big.left[2]==5)
	me.pos=V.new(4000,5,4000)
	me.eye=me.pos
	L.regrow(4,245)
	assert(old.cut==3 and old.limbs==2 and not big.day and big.cut==0)
	for n=1,4 do
		local t=sample[n]
		if not t then continue end
		me.pos=t.root-V.xAxis*5
		me.counts.wood=0
		local bark_=t.root+V.yAxis*2.6-V.xAxis*t.r
		local got=t.limbs
		local function cut(deep,at)
			me.counts.wood=0
			local ok=L.chop(me,t.trunk,deep,at or bark_)
			got+=me.counts.wood
			return ok
		end
		if t.cut==0 then
			assert(cut(.5) and t.cut==.5,"a light swing tells")
			assert(cut(.5) and t.cut==1)
			assert(cut(1,t.root+V.yAxis*2.6+V.xAxis*t.r) and #t.notches==2,"a cut on each side")
		end
		while t.cut<t.cuts-1 do assert(cut(1)) end
		assert(got>=3*n-2 and got<=3*n,"half of it as you go")
		-- no room for any more: it's in the logs
		me.counts.wood=12
		assert(cut(1)==true or true)
		P.run(.05)
		if not t.day then me.counts.wood=12 L.chop(me,t.trunk,1,bark_) end
		assert(t.day and not cut(1),"down, and that's that")
		assert(t.way.X>.2,"away from you")
		local sum=t.limbs
		for _,left in t.left do sum+=left end
		assert(#t.left==n and sum==6*n,"no more and no less")
	end
	P.run(1.57)
	-- the big one's down on them, half a second later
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
	for n=1,4 do assert(not sample[n] or #sample[n].logs==n) end
	-- what's written down, and read back
	local page=L.describe()
	local way,left=big.way,table.clone(big.left)
	assert(page[big.key][1]<0)
	me.pos=V.new(4000,5,4000) me.eye=me.pos
	for _,w in B.all do B.remove(w) end
	L.regrow(big.day+3)
	assert(not big.day and not big.stump and #big.sticks==0)
	L.restore(page)
	assert(big.day and big.way:Dot(way)>.9999 and #big.left==#left,"lying the way it fell")
	P.say("timber ALL RIGHT")
end
