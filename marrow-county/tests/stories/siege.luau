-- break the knot by hand, hold out, seal it
return function(P)
	local e = P.e
	local V = P.V
	local Body, Hands, Interact, Doors, Herd, Hud, Sky, Amb = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd"), P.client("Hud"), P.client("Sky"), P.client("Ambience")
	local People, Openings, Brain, Director, World = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("World")
	local me = People.all[e.player]
	local hour = tonumber(P.hour or "19")
	local function skip(to)
		local Day = e:require(e.game:GetService("ReplicatedStorage").Shared.Day, "server")
		local now = (e.now + 1000) - Director.began
		local s = Day.untilHour(now, to)
		Director.began -= s
		e.workspace:SetAttribute("Began", Director.began)
		P.run(0.6)
		P.say("skipped to", Director.hour, "day", Director.day, "dark", People.dark, "client hour", Sky.hour)
	end
	local function c() local x = Interact.active or Interact.choice return x and (x.verb .. " " .. x.label) or "nothing" end
	-- a clean house, for now
	for id, w in Brain.all do Brain.remove(w) end
	me.slots = { { name = "sledge", wear = 1 } }
	me.hand = 1
	me.torch = true
	People.sendBag(me)
	local k = World.knots[1].prop
	P.say("knot at", k.Position, "size", k.Size)
	P.put(-11.2, -7.4)
	P.face(k.Position)
	P.run(1.5)
	P.say("near the knot", Body.feet, "sees", c(), "leak", Amb.leak)
	P.shot("the knot", 130)
	skip(21)
	Body.light = true
	P.run(0.5)
	P.shot("by night", 130)
	local swings, from = 0, P.clock
	while Director.houses[1].state == "knot" and P.clock - from < 60 do
		P.face(k.Position + V.new(math.sin(swings) * 0.8, 1, 0))
		local d = (k.Position - Body.feet) * V.new(1, 0, 1)
		if d.Magnitude > 5.6 then
			e:key("W", true) P.run(0.2) e:key("W", false)
		end
		e:button(1, true)
		P.run(0.45)
		e:button(1, false)
		if swings == 1 then for i = 1, 4 do P.run(0.12) P.shot("strike " .. i, 130) end else P.run(1.1) end
		swings += 1
	end
	P.say("knot:", Director.houses[1].state, math.floor(Director.houses[1].knot), "after", swings, "swings,", string.format("%.0f s", P.clock - from))
	P.shot("broken", 130)
	P.run(4)
	P.say("heard:", P.herd())
	-- hold it: stand in the hall with a bat and hit what comes in
	me.slots = { { name = "bat", wear = 1 } }
	People.sendBag(me)
	local last, seen = -9, 0
	from = P.clock
	local mark = 0
	while Director.houses[1].state == "siege" and P.clock - from < 200 do
		me.hp = math.max(me.hp, 60)
		me.bleed = 0
		local best
		for _, o in Herd.all do
			if not o.dead and o.dist < 12 and (not best or o.dist < best.dist) then best = o end
		end
		if not best then
			-- go and look for the ones that got in
			for _, o in Herd.all do
				if not o.dead and Brain.all[o.id] and Brain.all[o.id].cell // 100 == 1 and (not best or o.dist < best.dist) then best = o end
			end
			if best and P.clock - from > 100 then P.put(best.pos.X + 3.4, best.pos.Z, 16.55) end
		end
		if best then
			P.face(best.pos + V.new(0, 4.6, 0))
			if best.dist < 6.8 and P.clock - last > 0.8 then
				last = P.clock
				local odd = P.clock - from > 108 and P.clock - from < 122
				e:button(1, true) P.run(0.2) e:button(1, false)
			end
		end
		P.run(1 / 15)
		if P.clock - mark > 25 then
			mark = P.clock
			local living = {}
			for id, w in Brain.all do if not w.dead then table.insert(living, string.format("%d %s %s@%.1f,%.1f c%d hp%.0f %.1f away", id, w.kind, w.state, w.pos.X, w.pos.Z, w.cell, w.hp, (w.pos - Body.feet).Magnitude)) end end
			P.say("siege", string.format("%.0f s", P.clock - from), string.format("me %.1f,%.1f c%d hp%.0f", Body.feet.X, Body.feet.Z, me.cell, me.hp), "living", #living, table.concat(living, " | "))
			P.shot("siege", 130)
		end
	end
	P.say("house:", Director.houses[1].state, "after", string.format("%.0f s", P.clock - from))
	Director.calm = true
	for id, w in Brain.all do Brain.remove(w) end
	P.put(-11.2, -7.4)
	P.face(k.Position)
	P.run(1)
	P.say("sees", c(), "house", Interact.house[1] and Interact.house[1].state)
	e:key("E", true)
	P.run(3.5)
	P.shot("sealing", 130)
	P.run(2)
	e:key("E", false)
	P.run(0.5)
	P.say("house:", Director.houses[1].state, "bed", People.beds[1] ~= nil)
end
