return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs = P.server("People"), P.server("Brain"), P.server("Dogs")
	P.server("Director").calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	local dog = Dogs.spawn("mastiff","tan",me.pos+V.new(3,0,1),false,e.player,338)
	dog.easyTill = 1e9
	Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
	assert(dog.anchor and not dog.anchor.CanQuery, "invisible dog volume must not catch paw rays")
	local enemy = Brain.spawn("fresh","fresh_denim",me.pos+V.new(5,0,0),V.new(-1,0,0))
	P.run(.25) -- Let the client receive both actors before any hit events.
	local function hit()
		Brain.hurt(e.player, enemy, 1, enemy.pos)
		P.server("Guarding").now() -- (or it waits a moment, in case you've something up)
	end
	me.bornAt = 1e9
	hit()
	assert(not dog.defending, "no response to a grace period hit")
	me.bornAt, me.graced = -10, -10
	Dogs.order(me,"stay")
	hit()
	assert(dog.order == "stay" and dog.defending and dog.targetId == enemy.id, "defend without losing stay")
	Dogs.order(me,"heel")
	dog.easyTill = 1e9
	hit()
	assert(dog.defending and dog.targetId == enemy.id and dog.noticedUntil == 0, "protect owner before drawing attention")
	local hp = enemy.hp
	Brain.minds.dog(dog.w,.07)
	assert(enemy.hp < hp and dog.noticedUntil > 0, "defensive bite takes health and attracts attention")
	local after = enemy.hp
	Brain.minds.dog(dog.w,.07)
	assert(enemy.hp == after, "bite cooldown")
	P.say(string.format("first bite %.1f -> %.1f",hp,after))
	P.run(5)
	P.say(string.format("after pursuit %.1f dog %.1f order %s",enemy.hp, dog.hp, dog.order))
	assert(enemy.dead and dog.order == "heel", "finish attacker then return")
	-- Use the actual touch menu for an attack order against a second target.
	local target = Brain.spawn("fresh","fresh_denim",me.pos+V.new(14,0,0),V.new(-1,0,0))
	local start = target.hp
	P.face(target.pos + V.new(0,2,0))
	P.run(.2)
	local kennel = P.client("Kennel")
	kennel.toggle()
	assert(kennel.open and P.press("ATTACK"))
	P.run(.15)
	assert(not kennel.open and dog.targetId == target.id and not dog.defending, "attack button marks the aimed target")
	P.run(2.5)
	assert(target.hp < start, "companion closes distance and manual attack deals damage")
	-- Let the infected approach and attack on its own, with no injected damage.
	Brain.remove(target)
	Dogs.order(me, "heel")
	dog.easyTill = 1e9
	me.bleed = 0
	P.run(1)
	local attacker = Brain.spawn("fresh", "fresh_denim", me.pos + V.new(0,0,-12), V.zAxis)
	Brain.become(attacker, "hunt", "hunt")
	attacker.prey, attacker.interest, attacker.sure = e.player, 100, 1
	local life, victim = attacker.hp, me.hp
	for _ = 1, 80 do
		P.run(.1)
		if attacker.hp < life then break end
	end
	P.say("natural encounter", victim, me.hp, life, attacker.hp, dog.order)
	assert(me.hp < victim and attacker.hp < life and dog.defending, "retaliate against a real incoming attack")
	P.say("guard ALL RIGHT")
end
