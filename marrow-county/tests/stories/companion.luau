return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs = P.server("People"), P.server("Brain"), P.server("Dogs")
	local Openings, Director = P.server("Openings"), P.server("Director")
	local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav,"server")
	local me = People.all[e.player]
	Director.calm = true
	Director.houses[1].state = "sealed"
	P.put(1.5,6)
	for _, w in Brain.all do Brain.remove(w) end
	local front = Openings.by[101]
	local outside = Nav.beside(front.way,0,9)
	local dog = Dogs.spawn("mastiff","tan",outside,false,e.player,338)
	Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
	local window = Openings.by[104]
	for _, mode in {"open","shut","braced","boarded"} do
		for _, s in Openings.all do
			if s.way.house ~= 1 or (s.way.a ~= 0 and s.way.b ~= 0) then continue end
			if s.o.kind ~= "door" then continue end
			s.brace[e.player] = if mode == "braced" then 1 else nil
			Openings.swing(s,if mode == "open" then 1 else 0,0)
			if mode == "boarded" then Openings.nailed(s,me.pos,2) end
		end
		Brain.place(dog.w,outside)
		local start = P.clock
		repeat P.run(.1) until dog.w.cell ~= 0 or P.clock-start >= 3
		P.say(mode,P.clock-start,dog.w.cell,me.cell,front.open,Openings.count(front))
		assert(dog.w.cell // 100 == 1 and P.clock-start <= 3.01,mode)
		assert(front.open == (if mode == "open" then 1 else 0))
		assert(mode ~= "boarded" or Openings.count(front) == 2)
		assert(mode ~= "braced" or front.brace[e.player] == 1)
	end

	local function hunter(kind, at)
		local w = Brain.spawn(kind,if kind == "fresh" then "fresh_denim" else "resident_farmer",at,(me.pos-at).Unit)
		Brain.become(w,"hunt","hunt")
		w.prey,w.interest,w.sure,w.seen = e.player,100,1,0
		Brain.go(w,me.pos)
		return w
	end
	me.bornAt, me.graced = -100,-100
	P.put(-7,6)
	P.run(1.3)
	Openings.smash(window,V.zero)
	local a = hunter("fresh",Nav.beside(window.way,0,3))
	local b = hunter("fresh",Nav.beside(window.way,0,7))
	a.siege,b.siege = true,true
	a.home,b.home = me.pos,me.pos
	local start = P.clock
	repeat P.run(.2) until a.dead and b.dead or P.clock-start > 21
	P.say("window",a.hp,b.hp,me.hp,dog.hp)
	assert(a.dead and b.dead and dog.hp>0 and me.alive,"hold the farmhouse")
	P.say("companion ALL RIGHT")
end
