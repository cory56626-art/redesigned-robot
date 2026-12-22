-- fighting where there's no room to swing: corners, the hall, a doorway, the smallest room
return function(P)
	local e, V = P.e, P.V
	local Body, Hands, Herd = P.client("Body"), P.client("Hands"), P.client("Herd")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	Director.calm = true
	local Openings = P.server("Openings")
	Openings.swing(Openings.by[117], 1, 1)
	P.run(0.5)
	local me = People.all[e.player]
	local world, flesh = 0, 0
	e.signal(e.unwrap(Hands.struck), "Event"):Connect(function(what) if what == "flesh" then flesh += 1 else world += 1 end end)
	local function fight(name, x, z, tx, tz, kind, tool)
		for _, w in Brain.all do Brain.remove(w) end
		me.slots = { { name = tool, wear = 1 } }
		me.hand = 1
		me.hp, me.bleed = 100, 0
		People.sendBag(me)
		People.sendBody(me, true)
		P.put(x, z)
		P.face(V.new(tx, 17.5, tz))
		P.run(0.7)
		local w = Brain.spawn(kind, "logger", V.new(tx, 13.6, tz), V.new(x - tx, 0, z - tz).Unit)
		world, flesh = 0, 0
		local swings, last, from = 0, -9, P.clock
		while not w.dead and P.clock - from < 14 do
			me.hp = math.max(me.hp, 40)
			local o = Herd.all[w.id]
			if o then P.face(o.pos + V.new(0, 4.4, 0)) end
			if o and o.dist < 6.4 and P.clock - last > 0.85 then
				last = P.clock
				swings += 1
				e:button(1, true) P.run(0.2) e:button(1, false)
			end
			P.run(1 / 15)
		end
		P.say(string.format("%-28s %-8s %-7s %s after %4.1f s: %2d swings, %2d into it, %2d into the house", name, kind, tool, if w.dead then "dead " else "ALIVE", P.clock - from, swings, flesh, world))
	end
	for _, tool in { "bat", "crowbar", "sledge" } do
		fight("bedroom corner", -6.3, -13.8, -8.9, -11.2, "fresh", tool)
		fight("the hall", 1.5, 6, 1.5, 0.5, "resident", tool)
		fight("bedroom doorway", -3.4, -4.2, -7.5, -4.3, "fresh", tool)
		fight("behind the front door", 3.6, 13.2, 0, 10.5, "resident", tool)
		fight("open yard", 12, 40, 12, 46, "fresh", tool)
	end
end
