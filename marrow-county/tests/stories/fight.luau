-- one of each comes at you on the road; you fight back; then you let one win
return function(P)
	local e = P.e
	local V = P.V
	local Body, Hands, Interact, Herd = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Herd")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local me = People.all[e.player]
	Director.calm = true
	for id in Brain.all do Brain.remove(Brain.all[id]) end
	P.put(18, 330)
	P.run(4)
	local function bout(kind, look, tool, shots)
		me.slots = { { name = tool, wear = 1 } }
		me.hand = 1
		me.hp = 100 me.bleed = 0
		People.sendBag(me)
		Body.yaw, Body.pitch = 0, -0.05
		P.run(1)
		local at = Body.feet + V.new(0, 0, -26)
		local w = Brain.spawn(kind, look, V.new(at.X, P.Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "wander")
		Brain.become(w, "hunt", "hunt")
		w.interest, w.sure = 100, 1
		local from, swings, hits, hp = P.clock, 0, 0, w.hp
		local last = -9
		local n = 0
		while P.clock - from < 20 and not w.dead and me.alive do
			local o = Herd.all[w.id]
			if o then
				P.face(o.pos + V.new(0, 4.6, 0))
				if o.dist < 6.6 and P.clock - last > 0.9 then
					last = P.clock
					swings += 1
					e:button(1, true)
					P.run(0.2)
					e:button(1, false)
					if shots and n < shots then
						for k = 1, 6 do
							P.run(1 / 15)
							P.shot(string.format("%s %s %.2f", look, Hands.swing and Hands.swing.phase or "-", Hands.swing and Hands.swing.theta or 0), 60)
						end
						n += 1
					end
				end
			end
			P.run(1 / 30)
			if w.hp < hp then hits += 1 hp = w.hp end
		end
		P.say(kind, tool, "dead", w.dead, "after", string.format("%.1f", P.clock - from), "s; swings", swings, "hits", hits, "its hp", math.floor(w.hp), "mine", math.floor(me.hp), "bleed", me.bleed, "wear", me.slots[1] and me.slots[1].wear)
		P.run(1.2)
		P.shot("after", 60)
		P.run(1)
		Brain.remove(w)
		P.run(0.5)
	end
	bout("fresh", "fresh_denim", "crowbar", 2)
	bout("resident", "resident_logger", "hammer", 2)
	bout("resident", "resident_farmer", "machete", 0)
	bout("fresh", "fresh_nurse", "bat", 0)
	-- shoving
	do
		me.hp = 100
		local at = Body.feet + V.new(0, 0, -20)
		local w = Brain.spawn("resident", "resident_teacher", V.new(at.X, P.Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "wander")
		Brain.become(w, "hunt", "hunt")
		w.interest, w.sure = 100, 1
		local from = P.clock
		while P.clock - from < 12 do
			local o = Herd.all[w.id]
			if o then
				P.face(o.pos + V.new(0, 4.6, 0))
				if o.dist < 6.3 then
					e:button(2, true)
					P.run(0.1)
					e:button(2, false)
					P.shot("shove", 60)
					P.run(0.1)
					P.shot("shove 2", 60)
					P.run(0.3)
					P.shot("shove 3", 60)
					break
				end
			end
			P.run(1 / 30)
		end
		P.say("shoved; it's", w.state, "at", (w.pos - me.pos).Magnitude)
		-- and now stand there and take it
		from = P.clock
		while me.alive and P.clock - from < 60 do P.run(0.1) end
		P.say("died after", string.format("%.1f", P.clock - from), "alive", Body.alive)
		P.run(1.2)
		P.shot("down", 60)
		P.run(9)
		P.say("back:", Body.alive, Body.feet, "hp", Body.hp)
		P.shot("again", 100)
		P.say(P.herd())
	end
end
