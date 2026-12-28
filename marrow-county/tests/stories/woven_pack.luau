return function(P)
	local e,V=P.e,P.V
	local People,Brain,Home=P.server("People"),P.server("Brain"),P.server("Home")
	local D=P.server("Director")
	D.calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local shared=e.game:GetService("ReplicatedStorage").Shared
	local Items,net=e:require(shared.Items,"server"),e:require(shared.Net,"server")
	local me=People.all[e.player]
	local bag=me.counts
	for i=1,4 do me.slots[i]=People.tool("bat",.5) end
	bag.stick,bag.cord=2,4
	assert(P.server("Forage").hand(me,"wovenpack"))
	assert(bag.stick==0 and bag.cord==0 and bag.wovenpack==1 and #me.slots==4)
	assert(People.give(me,"wovenpack",1)==0)
	for name,item in Items.all do
		if item.stack and name~="wovenpack" then
			assert(Items.limit(name,bag)==math.ceil(item.stack*1.5),name)
			assert(Items.limit(name,{})==item.stack,name)
		end
	end
	bag.wood=0
	assert(People.give(me,"wood",20)==18)
	assert(D.keep(1))
	me.pos=P.server("World").knots[1].chest.Position
	Home.put(me,"wovenpack",1)
	assert(bag.wovenpack==0 and bag.wood==18 and People.give(me,"wood",1)==0)
	Home.put(me,"wood",7)
	Home.fetch(me,"wood",7)
	assert(bag.wood==12)
	Home.fetch(me,"wovenpack",1)
	Home.fetch(me,"wood",6)
	assert(bag.wood==18 and bag.wovenpack==1)
	local mate=e:join2("Friend")
	e:say2(net.Report,"ready")
	P.run(.7)
	local q=People.all[mate]
	q.root.CFrame=me.root.CFrame
	P.run(.2)
	local function trade(other)
		local p=if other then q else me
		local give=if other then e.say2 else e.say
		give(e,net.Act,"discard","wovenpack",1,p.bagRevision)
		P.run(.25)
		local pile
		Home.lying(function(part,id)
			if id=="wovenpack" then assert(not pile) pile=part end
		end)
		assert(pile and p.counts.wovenpack==0)
		local take=if other then e.say else e.say2
		take(e,net.Act,"take",pile)
		P.run(.3)
	end
	trade(false)
	assert(q.counts.wovenpack==1 and bag.wood==18 and People.give(me,"wood",1)==0)
	trade(true)
	assert(bag.wovenpack==1 and q.counts.wovenpack==0)
	People.die(me,me.pos,"claw")
	P.run(6.2)
	local carrier
	for _,w in Brain.all do if w.carrying then carrier=w end end
	assert(carrier)
	Brain.struck(carrier,"chest",500,V.zero,1,mate)
	local counts={}
	P.server("Packs").each(function(item,n) counts[item]=(counts[item] or 0)+n end) -- (all in the one pack now)
	assert(counts.wovenpack==1 and counts.wood==18)
	P.say("woven_pack ALL RIGHT")
end
