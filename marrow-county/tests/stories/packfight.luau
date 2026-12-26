return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs = P.server("People"), P.server("Brain"), P.server("Dogs")
	local me = People.all[e.player]
	P.server("Director").calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local dog = Dogs.spawn("mastiff","tan",me.pos+V.new(3,0,1),false,e.player,338)
	Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
	me.bornAt, me.graced = -100,-100
	local attackers = {}
	for i, kind in {"fresh","fresh","resident"} do
		local w = Brain.spawn(kind,if kind == "fresh" then "fresh_denim" else "resident_farmer",me.pos+V.new(6*i-12,0,-20-i*2),V.zAxis)
		Brain.become(w,"hunt","hunt")
		w.prey,w.interest,w.sure,w.seen = e.player,100,1,0
		table.insert(attackers,w)
	end
	local start, hp = P.clock, me.hp
	local first = false
	repeat
		P.run(.1)
		local alive = 0
		for _, w in attackers do
			if not w.dead then alive += 1 end
			if not first and w.hp < w.k.hp then
				first = true
				P.say("first bite",P.clock-start,me.hp)
				assert(me.hp >= hp,"intercept before a hit")
			end
		end
		if alive == 0 then break end
	until P.clock-start > 23
	P.say("standing",me.hp,dog.hp)
	for _,w in attackers do assert(w.dead,"finish "..w.kind) end
	assert(first and me.alive and not dog.w.dead)
	P.say("packfight ALL RIGHT")
end
