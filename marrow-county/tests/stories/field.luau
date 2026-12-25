-- Actual player input, tools and animal orders, with the county running.
return function(P)
	local e,V = P.e,P.V
	local People, Brain, Dogs = P.server("People"), P.server("Brain"), P.server("Dogs")
	P.server("Director").calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	local Bow, Hands = P.client("Bow"), P.client("Hands")
	me.slots[1], me.hand, me.counts.arrows = People.tool("bow",1), 1, 4
	People.sendBag(me)
	P.run(1)
	assert(Bow.active and Hands.item.bow, "equip bow")
	P.click(1,.06)
	assert(me.counts.arrows == 4, "a tap should let the string down")
	e:button(1,true)
	P.run(1)
	assert(Hands.bowGrip and Bow.draw > .95, "full draw")
	e:button(1,false)
	P.run(.5)
	assert(not Hands.bowGrip and me.counts.arrows == 3, "one arrow released")
	local dog = Dogs.spawn("hound","red",me.pos+V.new(3,0,1),false,e.player,338)
	Dogs.active[e.player] = dog
	Dogs.kennel[e.player] = {}
	local enemy = Brain.spawn("fresh","fresh_denim",me.pos+V.new(10,0,0),V.new(-1,0,0))
	assert(not Dogs.order(me,"attack",me.pos-V.new(20,0,0)), "no backwards attack")
	assert(Dogs.order(me,"attack",enemy.pos), "mark a visible target")
	assert(dog.noticedUntil == 0, "pointing at a target is silent")
	assert(Dogs.order(me,"draw",me.pos+V.new(18,0,0)))
	Brain.minds.dog(dog.w,.07)
	Brain.minds.dog(dog.w,.07)
	assert(dog.w.state == "stalk" and dog.w.target, "keep moving between path updates")
	assert(Dogs.order(me,"stay"))
	Brain.minds.dog(dog.w,.07)
	assert(not dog.w.target and dog.w.mood == "froze","stay clears the old route")
	dog.hp, dog.w.hp = 10,10
	assert(not Dogs.order(me,"attack",enemy.pos),"wounded dog refuses attack")
	me.counts.cooked = 1
	assert(Dogs.heal(me,dog.w.id) and dog.hp > 40 and me.counts.cooked == 0, "cooked meat heals")
	P.say("field ALL RIGHT")
end
