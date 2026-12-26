-- Three saved dogs, swapping and releasing through the live controls.
return function(P)
	local e,V=P.e,P.V
	local Dogs,People,Brain=P.server("Dogs"),P.server("People"),P.server("Brain")
	local Kennel,Hud,Settings=P.client("Kennel"),P.client("Hud"),P.client("Settings")
	local me=People.all[e.player]
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	table.clear(Dogs.all)
	local page={dogs={}}
	for i,name in {"Oak","Ranger","Ash"} do
		page.dogs[i]={uid=name,name=name,breed="cur",coat="tan",seed=i,active=i==2,hp=46+i,trust=.6,scar=.13}
	end
	Dogs.arrive(e.player,page)
	P.run(.5)
	local function dog() return Dogs.active[e.player] end
	assert(dog().uid=="Ranger" and Kennel.active.nextName=="Ash")
	local old=dog()
	Kennel.toggle()
	assert(P.press("SWAP · Ash"))
	P.run(1.2)
	assert(dog().uid=="Ash" and not Brain.all[old.w.id])
	assert(not Dogs.change(me,old.w.id,true))
	Kennel.toggle()
	P.press("RELEASE")
	assert(Kennel.panel.ConfirmRelease.Visible)
	P.press("KEEP")
	assert(not Kennel.panel.ConfirmRelease.Visible and #Dogs.kennel[e.player]==3)
	P.press("RELEASE")
	P.press("LET GO")
	P.run(1.2)
	assert(#Dogs.kennel[e.player]==2 and dog().uid=="Oak","released only Ash")
	Kennel.toggle()
	P.press("SWAP · Ranger")
	P.run(1.2)
	assert(dog().uid=="Ranger" and math.abs(dog().hp-47)<2 and dog().trust>=.59)
	Dogs.fill(e.player,page)
	assert(#page.dogs==2 and page.dogs[2].active and not page.dogs[1].active)
	Brain.struck(dog().w,"chest",9999,V.zero,50,nil)
	P.run(.5)
	assert(dog().uid=="Oak" and Kennel.active.name=="Oak","spare remains accessible")
	Kennel.toggle()
	P.press("RELEASE")
	P.press("LET GO")
	P.run(.5)
	assert(not Kennel.active and #Dogs.kennel[e.player]==0)
	P.say("pack ALL RIGHT")
end
