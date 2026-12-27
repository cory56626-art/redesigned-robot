-- A bad night for two people, and what is left behind after one goes home.
return function(P)
	local e,V=P.e,P.V
	local People,Brain,Dogs=P.server("People"),P.server("Brain"),P.server("Dogs")
	local W,Home,Save=P.server("Wendigos"),P.server("Home"),P.server("Save")
	local D=P.server("Director")
	local rs=e.game:GetService("ReplicatedStorage")
	local Guns=e:require(rs.Shared.Guns,"server")
	D.calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local friend=e:join2("Friend")
	e:say2(e:require(rs.Shared.Net,"server").Report,"ready")
	P.run(.5)
	local me,other=People.all[e.player],People.all[friend]
	local dog=Dogs.spawn("cur","tan",me.pos+V.xAxis*3,false,e.player,338)
	Dogs.active[e.player],Dogs.kennel[e.player]=dog,{}
	local enemy=Brain.spawn("fresh","fresh_denim",me.pos+V.xAxis*12,-V.xAxis)
	local clear=Brain.clear
	Brain.clear=function() return false end
	Dogs.defend(me,enemy)
	assert(not dog.defending,"through wall")
	Brain.clear=function() return true end
	me.hp=39
	Dogs.defend(me,enemy)
	assert(not dog.defending,"low owner")
	me.hp=100
	dog.w.hp=.45*dog.maxHp
	Dogs.defend(me,enemy)
	assert(not dog.defending,"hurt dog")
	dog.w.hp=dog.maxHp
	Dogs.defend(me,enemy)
	assert(dog.defending)
	Brain.clear=clear
	Brain.remove(enemy)
	local pistol=People.tool("gun38",.75,Guns.load(4,0,0,1))
	me.slots,me.hand={pistol},1
	me.counts.emptytin,me.counts.wire,me.counts.tape=2,1,1
	assert(Guns.report(Guns.all.gun38,pistol.suppressed)==119)
	P.server("Bench").work(me,1,"suppress",1)
	assert(pistol.suppressed and Guns.report(Guns.all.gun38,pistol.suppressed)==109)
	assert(me.counts.emptytin==0 and pistol.wear==.75)
	local Noise=P.server("Noise")
	local function heard(level,d,still)
		local origin=V.new(500,5,500)
		local w=Brain.spawn("fresh","fresh_denim",origin+V.xAxis*d,-V.xAxis,if still then "still" else "wander")
		w.interest=0
		Noise.source=level
		Brain.hear(w,"gun",origin,55,e.player)
		local heard=w.interest>0
		P.say("gun",level,d,still,w.state,heard)
		Brain.remove(w)
		return heard
	end
	assert(heard(109,69,false) and not heard(109,71,false))
	assert(heard(119,238,false))
	assert(heard(119,60,true) and not heard(109,60,true))
	D.strike(1,500,P.server("World").houses[1].Position)
	D.houses[1].state="open"
	assert(D.seal(1))
	P.run(.2)
	local at=P.server("World").knots[1].chest.Position
	me.pos=at
	Home.put(me,1,1)
	local page=Save.pages[e.player]
	assert(page.chest.tools[1][5])
	Home.fetch(me,1,1)
	assert(me.slots[1].suppressed and me.slots[1].load==pistol.load)
	me.slots={}
	local pile=Home.lay("gun38",at,1,pistol.wear,pistol.load,true,e.player)
	for i=1,8 do table.insert(page.chest.tools,{0,"hammer",1}) end
	local otherPile=Home.lay("stick",at,2,nil,nil,nil,friend)
	Home.fill(e.player,page,true)
	assert(not pile.Parent and otherPile.Parent and #page.chest.tools==9 and page.chest.tools[9][5])
	Home.fill(e.player,page,true)
	assert(#page.chest.tools==9)
	local g=assert(W.raise(at))
	me.alive=false
	W.mourn(me,g.w)
	assert(g.plan~="flee")
	other.down=true
	W.mourn(me,g.w)
	assert(g.plan=="flee")
	W.all[g.w.id]=nil
	assert(not W.canRise())
	e.now+=239
	assert(not W.canRise())
	e.now+=1
	assert(W.canRise())
	P.say("open_fixes ALL RIGHT")
end
