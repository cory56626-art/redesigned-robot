-- A real killing blow, including the seven-second wait for a fresh body.
return function(P)
	local e,V=P.e,P.V
	local People,Brain,W=P.server("People"),P.server("Brain"),P.server("Wendigos")
	local Director=P.server("Director")
	Director.calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local me=People.all[e.player]
	local at=me.pos+V.new(6,0,0)
	local g=assert(W.raise(at))
	P.run(.4) -- wait for the client to see the hunter
	me.bornAt,me.graced=-20,-20
	g.prey,g.w.prey=me,e.player
	Brain.hurt(e.player,g.w,1,at)
	assert(me.alive and g.plan~="flee")
	local died=e.now
	Brain.hurt(e.player,g.w,200,at,"drag")
	assert(not me.alive and not g.prey and not g.w.prey and g.plan=="flee")
	P.run(8)
	assert(not W.one() and not Brain.all[g.w.id] and People.all[e.player].alive)
	while e.now<died+239.99 do
		e.now=math.min(e.now+1,died+239.99)
		W.step(1)
		assert(not W.raise(at) and not W.one(),"back too soon")
	end
	e.now=died+240
	local again=assert(W.raise(at))
	local friend=e:join2("Friend")
	e:say2(e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server").Report,"ready")
	P.run(.5)
	assert(#People.list==2)
	local p=People.all[e.player]
	p.bornAt,p.graced=-20,-20
	p.down,p.left=true,1
	Brain.hurt(e.player,again.w,200,at)
	assert(not p.alive and again.plan~="flee","co-op unchanged")
	P.say("last_hunt ALL RIGHT")
end
