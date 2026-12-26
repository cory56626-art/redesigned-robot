-- Real routes and collision, with a second owner on the same patch of floor.
return function(P)
	local e,V,CF=P.e,P.V,P.CF
	local People,Dogs,Brain=P.server("People"),P.server("Dogs"),P.server("Brain")
	local Director,Sleep=P.server("Director"),P.server("Sleep")
	local rs=e.game:GetService("ReplicatedStorage")
	local Dog,Nav=e:require(rs.Shared.Dog,"server"),e:require(rs.Shared.Nav,"server")
	Director.calm=true
	local friend=e:join2("Finch")
	e:say2(e:require(rs.Shared.Net,"server").Report,"ready")
	P.run(.5)
	for _,w in Brain.all do Brain.remove(w) end
	local me,mate=People.all[e.player],People.all[friend]
	local flat=V.new(1,0,1)
	local function dist(a,b) return ((a-b)*flat).Magnitude end
	local function move(p,at)
		p.pos,p.eye,p.vel,p.cell=at,at+V.yAxis*5,V.zero,Nav.cell(at)
		p.root.CFrame=CF.new(at+V.yAxis*2.95)
	end
	local function dog(p,breed,at,seed)
		local d=Dogs.spawn(breed,"black",at,false,p.player,seed)
		Dogs.active[p.player],Dogs.kennel[p.player]=d,{}
		return d
	end
	local function run(seconds,during)
		for i=1,math.round(seconds*20) do
			if during then during(i) end
			e.now+=.05
			Brain.step(.05)
			Dogs.step(.05)
		end
	end
	local function check(d)
		assert(d.w.faults==0 and d.w.mood==Dog.SIT and not d.w.target, d.breed.." "..d.w.mood.." at "..tostring(d.w.pos).." wants "..tostring(d.trail and d.trail.spot))
	end
	e.cx="server"
	local home=me.pos
	assert(Director.keep(1))
	for i,breed in Dog.BREED_LIST do
		move(me,home)
		move(mate,home+V.xAxis*3)
		local d=dog(me,breed,home+V.new(-5,0,2),101)
		local other=dog(mate,Dog.BREED_LIST[i%4+1],mate.pos+V.zAxis*5,101)
		run(5)
		check(d)
		check(other)
		local first,second=d.w.pos,other.w.pos
		assert(dist(first,second)>2.2)
		assert(dist(me.pos,first)>=4 and dist(me.pos,first)<=6 and first.Z>=me.pos.Z)
		run(20,function(k)
			me.root.CFrame=CF.new(home)*CF.Angles(0,k*.037,0)
			mate.root.CFrame=CF.new(mate.pos)*CF.Angles(0,-k*.037,0)
			assert(dist(d.w.pos,first)<1 and dist(other.w.pos,second)<1,"camera moved a resting dog")
		end)
		move(me,home+V.xAxis*5)
		run(.6)
		assert(dist(d.w.pos,first)<1,"short step")
		move(me,home+V.xAxis*10)
		run(.5)
		assert(d.trail.spot and d.trail.spot.X<=me.pos.X+.01,"walk heading")
		run(5)
		check(d)
		assert(Dogs.order(me,"stay"))
		local post=d.orderAt
		move(me,post+V.xAxis*42)
		local foe=Brain.spawn("fresh","fresh_denim",me.pos+V.xAxis*2,-V.xAxis)
		Dogs.defend(me,foe)
		assert(not d.defending)
		move(me,post+V.new(0,0,11))
		Brain.place(foe,me.pos+V.xAxis*3)
		-- Use a single blow for this server-only run. guard covers live attacks.
		foe.hp,foe.think=1,math.huge
		d.hp,d.w.hp=.27*d.maxHp,.27*d.maxHp
		Dogs.defend(me,foe)
		assert(not d.defending,"an injured dog should not fight")
		d.hp,d.w.hp=d.maxHp,d.maxHp
		Brain.become(foe,"still","idle")
		me.bornAt,me.graced,me.bleed=-1e3,-1e3,0
		People.hurt(me,1,foe.pos,"claw")
		Dogs.defend(me,foe)
		assert(d.defending and d.targetId==foe.id)
		run(8,function() assert(d.order=="stay" and d.orderAt==post) end)
		assert(foe.dead and dist(post,d.w.pos)<3,"defend then return")
		check(d)
		Brain.remove(foe)
		local wen=Brain.spawn("wendigo","wendigo",post+V.xAxis*12,-V.xAxis)
		Brain.minds.dog(d.w,.07)
		assert(d.w.mood=="cower" and d.w.target and d.w.target.X<post.X and d.order=="stay","flee on stay")
		Brain.remove(wen)
		local bed
		for _,part in e.workspace.World.Dress:GetChildren() do
			if part.Name=="bed" and part:GetAttribute("Bed") and Nav.cell(part.CFrame.Position)//100==1 then
				bed=e.wrap(part)
				break
			end
		end
		assert(bed)
		move(me,V.new(-6,13.6,-8))
		move(mate,V.new(-8,13.6,-12))
		Brain.place(d.w,V.new(-10,13.6,-8))
		Brain.place(other.w,V.new(-10,13.6,-12))
		Dogs.order(me,"heel")
		run(6)
		check(d)
		check(other)
		assert(d.w.cell==me.cell and other.w.cell==mate.cell and dist(d.w.pos,other.w.pos)>2)
		local here,there=d.w.pos,other.w.pos
		run(20,function(k)
			me.root.CFrame=CF.new(me.pos)*CF.Angles(0,k*.04,0)
			assert(dist(d.w.pos,here)<1 and dist(other.w.pos,there)<1,"crowding in the bedroom")
		end)
		me.bleed=0
		assert(not Sleep.lie(me,bed))
		d.trust=.7
		run(5)
		check(d)
		assert(d.trail.door and d.w.look_==d.trail.door,"watch door")
		local line=(d.w.pos+V.yAxis*1.7-me.bed.at.Position).Unit
		assert(line:Dot(me.bed.at.LookVector)<.78,"out of bed view")
		d.trust=.3
		run(.4)
		assert(d.w.mood==Dog.SLEEP,"shy dog should sleep")
		d.trust=.7
		d.hp,d.w.hp=d.maxHp*.45,d.maxHp*.45
		local hp=d.hp
		run(1)
		assert(d.w.mood==Dog.SLEEP and d.hp>hp,"sleep and heal")
		local intruder=Brain.spawn("resident","resident_farmer",V.new(-4,13.6,-5),V.zAxis)
		run(.2)
		assert(d.alert==intruder.id and d.defending and d.w.mood~=Dog.SLEEP and d.noticedUntil>0,"wake and defend")
		Dogs.order(me,"heel")
		run(.25)
		assert(not d.defending,"HEEL calls off defense")
		Brain.remove(intruder)
		me.bed=nil
		Dogs.leave(e.player)
		Dogs.leave(friend)
	end
	P.say("settle ALL RIGHT")
end
