-- Fell a tree with nothing but the ordinary controls, then what a crew can and can't do to it. KIND: which sort. SIDE: from where (radians)
return function(P)
	local e,V=P.e,P.V
	local L,F,People,Brain=P.server("Logging"),P.server("Forage"),P.server("People"),P.server("Brain")
	local D,Footing,Build=P.server("Director"),P.server("Footing"),P.server("Build")
	local process=require("@lune/process")
	D.calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local kind,side=process.env.KIND or "pine1",tonumber(process.env.SIDE) or 0
	local Land=e:require(e.game:GetService("ReplicatedStorage").Shared.Land,"server")
	-- one with room to walk round it, on fairly level ground
	local t
	for _,o in L.trees do
		if o.crown.Name~=kind or o.root.Y<4 then continue end
		if t and o.key>=t.key then continue end
		local ok=true
		for i=0,7 do
			local a=i*math.pi/4
			local p=o.root+V.new(math.cos(a),0,math.sin(a))*5
			if math.abs(Land.height(p.X,p.Z)-o.root.Y)>1.6 or Footing.clear(p,V.new(1,0,0),0,1.2)~=p and (Footing.clear(p,V.new(1,0,0),0,1.2)-p).Magnitude>.3 then ok=false end
		end
		-- (nothing but the tree in the gap it'll leave)
		Footing.removeTree(o.trunk.Position)
		for i=0,7 do
			local d=V.new(math.cos(i*math.pi/4),0,math.sin(i*math.pi/4))
			for _,s in {-.25,.25} do
				local x=o.root+d:Cross(V.yAxis)*s
				if (Footing.clear(x,d,0,1.2)-x).Magnitude>.01 then ok=false end
			end
		end
		Footing.tree(o.trunk.Position,o.width/2)
		for _,b in Build.woodlot do if b.at~=o.root and (b.at-o.root).Magnitude<9 then ok=false end end
		if ok then t=o end
	end
	assert(t,"somewhere to stand by a "..kind)
	local me=People.all[e.player]
	local friend=e:join2("Friend")
	e:say2(e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server").Report,"ready")
	P.run(.5)
	local mate=People.all[friend]
	local I=P.client("Interact")
	local out=V.new(math.cos(side),0,math.sin(side))
	local pos=t.root+out*(t.r+2.5)
	P.put(pos.X,pos.Z)
	me.slots,me.hand,me.counts.wood={People.tool("axe",1)},1,0
	People.sendBag(me)
	P.run(.5)
	P.face(t.root+V.yAxis*3.2)
	P.run(.6)
	-- the trunk you see is the one you hit, and nothing has to be pressed first
	local at,verb,label=I.resource()
	P.say("offered",verb,label,at and at-t.root,I.choice and I.choice.verb)
	assert(verb=="CHOP" and label=="WOOD" and not I.choice)
	P.click(1,.3) -- (held till it catches, it's a heavy one, and bites deeper)
	P.run(1.5)
	at,verb,label=I.resource()
	P.say("one swing",t.cut,me.counts.wood,label)
	assert(t.cut==2 and me.counts.wood>=2 and #t.notches==1)
	local n=t.notches[1]
	P.say("the cut",n.part.Position-t.root,"trunk",t.r,"towards you",n.dir:Dot(out))
	local up=n.y/t.k-2
	local axis=t.crown.CFrame:VectorToWorldSpace(V.new(t.wood.lx,0,t.wood.lz)*up*t.k)
	local off=(n.part.Position-t.root-axis)*V.new(1,0,1)
	P.say("off",off.Magnitude/t.r,off.Unit:Dot(out))
	assert(off.Unit:Dot(out)>.6 and off.Magnitude>t.r*.6 and off.Magnitude<t.r*1.4,"on the bark, on your side")
	P.face(n.part.Position-V.yAxis*.4) P.run(.4)
	if not process.env.DEEP then P.shot("cut") end -- (the pictures only look at how big a thing is once)
	P.face(t.root+V.yAxis*3.2) P.run(.4)
	-- a quick tap on the button counts as well
	local before=t.cut
	if t.cuts>4 then
		P.click(1,.05)
		P.run(.85)
		P.say("a tap",t.cut-before)
		assert(t.cut>before and t.cut<=before+2)
	end
	local left=t.root+out:Cross(V.yAxis)*3
	local function ready(p,where)
		p.pos=where
		p.eye=p.pos+V.yAxis*4
		p.slots,p.hand={People.tool("axe",1)},1
		p.counts.wood=0
	end
	local function strike(p)
		F.step(.5)
		local d=((p.pos-t.root)*V.new(1,0,1)).Unit
		local face=t.trunk.CFrame:VectorToObjectSpace(d):Abs()
		return F.strike(p,t.trunk,t.root+V.yAxis*3+d*(t.width*.5/math.max(face.X,face.Z)),1)
	end
	while t.cut<t.cuts-2 do assert(strike(me),"notch") end
	P.face(n.part.Position-V.yAxis*.4) P.run(.4)
	P.shot("deep")
	assert(L.describe()[t.key][1]==t.cut)
	-- a dog on the far side, and a friend round the side: neither stops you, and it goes past them if there's room
	local dog=Brain.spawn("dog","dog_cur",t.root-out*6,out)
	ready(mate,t.root+(left-t.root).Unit*(t.r+2.5))
	local wood=me.counts.wood
	for _=1,2 do if not t.day then assert(strike(me)) end end
	assert(t.day and not strike(me) and not strike(mate),"down")
	P.say("fell",t.way:Dot(-out),"by the friend",t.way:Dot((left-t.root).Unit))
	assert(t.way:Dot(-out)>.25,"away from you")
	assert(t.stump and not t.trunk.CanQuery and not t.trunk.CanCollide)
	Brain.remove(dog)
	P.face(t.root-out*14+V.yAxis*5) P.run(.8) P.shot("falling")
	P.run(.4)
	local day=t.day
	local snapshot=L.describe()
	local total=0
	for i=4,#snapshot[t.key] do total+=snapshot[t.key][i] end
	assert(total==(t.cuts//2)*6-t.limbs)
	local across=t.way:Cross(V.yAxis)
	for _,radius in {.75,1.2} do
		local x=t.root+across*.25
		assert((Footing.clear(x,t.way,0,radius)-x).Magnitude<.05,"path through the gap")
	end
	assert(Brain.clear(t.root+V.yAxis*3-across*2,t.root+V.yAxis*3+across*2))
	P.run(1.8)
	P.shot("down")
	assert(t.logs[1])
	local function split(i)
		local log=t.logs[i]
		for _,way in {across*2,across*-2,V.yAxis} do -- (there may be a bush or a neighbour on one side of it)
			me.pos=log.Position+way
			me.eye=me.pos+V.yAxis*4
			F.step(.5)
			if F.strike(me,log,log.Position+V.yAxis*(log.Size.Y/2),1) then return true end
		end
		return false
	end
	local first=t.left[1]
	me.counts.wood=12
	assert(not split(1) and t.left[1]==first)
	me.counts.wood=10
	assert(split(1) and t.left[1]==math.max(first-2,0))
	local taken=first-t.left[1]
	local save=L.describe()
	me.pos,mate.pos=V.new(4000,5,4000),V.new(4000,5,4000)
	me.eye,mate.eye=me.pos+V.yAxis*4,mate.pos+V.yAxis*4
	L.regrow(day+2)
	assert(t.day)
	L.regrow(day+3)
	assert(not t.day and not t.stump and t.trunk.CanCollide)
	L.restore(save)
	assert(t.day and t.left[1]==first-taken)
	local got=0
	for i=1,#t.left do
		if t.left[i]==0 then continue end
		me.counts.wood=0
		assert(split(i))
		got+=me.counts.wood
	end
	assert(got==total-taken and not next(t.logs))
	P.say("last_cut ALL RIGHT")
end
