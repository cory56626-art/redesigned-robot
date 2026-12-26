-- An actual tin from a meal, two jobs, then an infected climbing through.
return function(P)
	local e,V=P.e,P.V
	local People,Brain,Director=P.server("People"),P.server("Brain"),P.server("Director")
	local Forage,Openings=P.server("Forage"),P.server("Openings")
	local me=People.all[e.player]
	local rs=e.game:GetService("ReplicatedStorage")
	local Nav=e:require(rs.Shared.Nav,"server")
	local Net=e:require(rs.Shared.Net,"client")
	local I,Ear=P.client("Interact"),P.client("Ear")
	Director.calm,Director.houses[1].state=true,"sealed"
	for _,w in Brain.all do Brain.remove(w) end
	local bag=me.counts
	me.food,bag.food,bag.stone,bag.cord=.3,1,1,1
	assert(People.mend(me,"food")=="food" and bag.emptytin==1 and bag.food==0)
	assert(Forage.hand(me,"pebbles") and bag.pebbles==3)
	P.run(1.3)
	assert(Forage.hand(me,"tripline") and bag.tripline==1 and bag.cord+bag.pebbles+bag.emptytin==0)
	local window=Openings.by[104]
	local inside=math.max(window.o.a,window.o.b)
	local spot=Nav.beside(window.way,inside,4)
	e.cx="client"
	Net.Act:FireServer("hangLine",104)
	P.run(.2)
	assert(not window.line and bag.tripline==1,"remote placement")
	P.put(spot.X,spot.Z)
	P.face(window.o.cf*V.new(0,window.o.sill+.25,0))
	P.run(.4)
	assert(I.choice and I.choice.key=="hang",tostring(I.choice and I.choice.key).." cell "..me.cell.." need "..inside)
	P.tap("E",1.9)
	assert(window.line and bag.tripline==0,"install")
	local saved=Openings.describe(1)
	Openings.line(window,0)
	Openings.restore(1,saved,true)
	assert(window.line,"restored")
	bag.tripline=1
	Net.Act:FireServer("hangLine",104)
	P.run(.2)
	assert(bag.tripline==1,"occupied")
	local rings=0
	local play=Ear.play
	Ear.play=function(name,...)
		if name=="TinAlarm" then rings+=1 end
		return play(name,...)
	end
	Openings.smash(window,V.zero)
	assert(window.line,"broken glass does not spend line")
	Openings.bash(window,200,V.zero)
	assert(window.line and not Openings.shut(window),"breaking the board leaves the line")
	local function through(kind,look)
		local pos=Nav.beside(window.way,0,2)
		local w=Brain.spawn(kind,look,pos,(me.pos-pos).Unit)
		Brain.become(w,"stalk","hunt")
		w.legs,w.leg,w.target={{way=window.way,at=spot}},1,spot
		w.think,w.pace=9,6
		w.prey,w.interest,w.sure,w.seen=e.player,100,1,0
		Brain.step(.04)
		assert(w.passing,"crossing "..kind.." "..w.state.." cell "..w.cell.." to "..tostring(spot).." at "..tostring(w.pos).." errors "..w.faults)
		Brain.remove(w)
	end
	through("dog","dog_cur")
	assert(window.line,"dog leaves tin in place")
	local Sleep=P.server("Sleep")
	me.bed={shut=true,eyes=false}
	Sleep.night,Director.asleep={round=1,of=5,from=22},true
	through("fresh","fresh_denim")
	assert(not Sleep.night and me.bed.eyes,"wake the house")
	me.bed=nil
	through("fresh","fresh_denim")
	P.run(.3)
	assert(not window.line and rings==1,"one warning "..rings)
	P.say("tin_line ALL RIGHT")
end
