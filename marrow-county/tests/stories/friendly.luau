return function(P)
	local e,V=P.e,P.V
	local People,Brain,Dogs,Herd=P.server("People"),P.server("Brain"),P.server("Dogs"),P.client("Herd")
	local Archery,Gunfire=P.server("Archery"),P.server("Gunfire")
	local rs=e.game:GetService("ReplicatedStorage")
	local net=e:require(rs.Shared.Net,"server")
	local guns=e:require(rs.Shared.Guns,"server")
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local me=People.all[e.player]
	local mate=e:join2("Friend")
	e:say2(net.Report,"ready")
	P.run(.6)
	Brain.still=true
	local act=e.signal(e.unwrap(net.Act),"OnServerEvent")
	local function shoot(w,behind)
		local g=People.tool("gun38",1,guns.load(5,0,0,0))
		while guns.pull(guns.all.gun38,1,g.seed,0,g.load)~="fire" do g.seed+=1 end
		me.slots={g}
		local hits={{w.id,"chest",9,1}}
		if behind then table.insert(hits,{behind.id,"chest",1,1}) end
		Gunfire.shoot(me,-V.zAxis,hits,{}, {})
		return g
	end
	local function arrow(w)
		me.slots={People.tool("bow",1)}
		me.counts.arrows=4
		local at=w.pos+V.new(0,2,0)
		return Archery.shoot(me,me.eye,(at-me.eye).Unit,1,w.id,"chest",at)
	end
	for _,who in {"own","friend","wild","goat"} do
		local safe=who=="own" or who=="friend"
		local pos=me.pos-V.zAxis*4
		local d=if who=="goat" then nil else Dogs.spawn("hound","tan",pos,not safe,if safe then (if who=="own" then e.player else mate) else nil,203)
		local w=if d then d.w else Brain.spawn("goat","goat_ash",pos,V.zAxis)
		P.run(.6)
		local body=Herd.all[w.id]
		assert(body and (body.companion==true)==safe,who.." replication")
		local trust=d and d.trust
		local hp=500
		w.hp=hp
		me.hand,me.slots=1,{People.tool("hammer",1)}
		me.lastHit,me.lastShove=-10,-10
		act:Fire(e.player,"hit",w.id,"chest",1,-V.zAxis)
		assert((w.hp==hp)==safe and (not safe or me.slots[1].wear==1),who.." melee")
		w.state,w.slide="wander",V.zero
		act:Fire(e.player,"shove",{w.id},-V.zAxis,1)
		assert((w.slide.Magnitude==0 and w.state=="wander")==safe,who.." shove")
		w.state,me.lastHit,hp="down",-10,w.hp
		act:Fire(e.player,"stomp",w.id,"chest",1,-V.zAxis)
		assert((w.hp==hp)==safe,who.." stomp")
		hp=w.hp
		local g=shoot(w)
		assert((w.hp==hp)==safe and (g.wear==1)==safe,who.." gun")
		hp=w.hp
		assert(arrow(w)~=safe and (w.hp==hp)==safe and (me.counts.arrows==4)==safe,who.." arrow")
		if safe then
			assert(d.trust==trust)
			local z=Brain.spawn("resident","resident_farmer",me.pos-V.zAxis*9,V.zAxis)
			P.run(.55)
			local at=Herd.part(z.id,"chest")
			local from=at+V.zAxis*10
			local ray=Herd.shot(from,-V.zAxis,14)
			assert(ray[1] and ray[1].id==z.id,"clear line behind dog")
			local before=z.hp
			shoot(w,z)
			assert(z.hp<before and w.hp==hp,"pellet reaches infected")
			assert(arrow(z) and w.hp==hp,"arrow reaches infected")
			Brain.struck(w,"chest",5,V.zero,1,nil)
			assert(w.hp==hp-5,"infected can still bite")
			Brain.remove(z)
		end
		Brain.remove(w)
		P.say(who,"five attacks checked")
	end
	P.say("friendly ALL RIGHT")
end
